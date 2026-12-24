// Native HTTP transport for the Google Analytics MCP server.

///|
fn ci_headers(
  pairs : Array[(String, String)],
) -> Map[@http.CaseInsensitiveString, String] {
  let m : Map[@http.CaseInsensitiveString, String] = Map([])
  for entry in pairs {
    m.set(@http.CaseInsensitiveString(entry.0), entry.1)
  }
  m
}

///|
fn split_origin_path(url : String) -> (String, String) {
  match url.find("://") {
    Some(scheme_end) => {
      let rest_start = scheme_end + 3
      let rest = url[rest_start:]
      match rest.find("/") {
        Some(path_start) =>
          (
            url[:rest_start + path_start].to_owned(),
            rest[path_start:].to_owned(),
          )
        None => (url, "/")
      }
    }
    None => (url, "/")
  }
}

///|
fn data_to_text(data : &@io.Data) -> String {
  data.text() catch {
    _ => ""
  }
}

///|
/// Provides Google OAuth access tokens from GOOGLE_ACCESS_TOKEN, user ADC or
/// service account credentials.
struct TokenProvider {
  mut token : String?
  // Expiry time in ms since the Unix epoch. 0 means the token does not expire
  // (a token supplied directly through GOOGLE_ACCESS_TOKEN).
  mut expires_at_ms : UInt64
  allow_write : Bool
}

///|
fn TokenProvider::new(allow_write : Bool) -> TokenProvider {
  { token: None, expires_at_ms: 0UL, allow_write, }
}

///|
fn creds_path() -> String? {
  match @env.get_env_var("GOOGLE_APPLICATION_CREDENTIALS") {
    Some(p) if !p.trim().to_owned().is_empty() => Some(p.trim().to_owned())
    _ => {
      let home = match @env.get_env_var("HOME") {
        Some(h) if !h.is_empty() => Some(h)
        _ => @env.get_env_var("USERPROFILE")
      }
      match home {
        Some(h) =>
          Some(h + "/.config/gcloud/application_default_credentials.json")
        None => None
      }
    }
  }
}

///|
fn first_nonempty_env(names : Array[String]) -> String? {
  for name in names {
    match @env.get_env_var(name) {
      Some(v) if !v.trim().to_owned().is_empty() =>
        return Some(v.trim().to_owned())
      _ => ()
    }
  }
  None
}

///|
/// Proxy settings from the environment: HTTPS_PROXY (or ALL_PROXY) with
/// optional NO_PROXY bypass. Returned as a config for a single request.
fn proxy_config_for(host : String) -> @lib.ProxyConfig? {
  let no_proxy = match first_nonempty_env(["NO_PROXY", "no_proxy"]) {
    Some(v) => v
    None => ""
  }
  if @lib.proxy_bypass(no_proxy, host) {
    return None
  }
  match
    first_nonempty_env(["HTTPS_PROXY", "https_proxy", "ALL_PROXY", "all_proxy"]) {
    Some(v) => @lib.parse_proxy_url(v)
    None => None
  }
}

///|
async fn open_http_client(origin : String) -> @http.Client {
  match proxy_config_for(@lib.origin_host(origin)) {
    Some(proxy) => {
      let proxy_headers = match proxy.auth {
        Some(auth) => ci_headers([("Proxy-Authorization", auth)])
        None => ci_headers([])
      }
      let proxy_client = @http.Client::Client(
        proxy.origin,
        headers=proxy_headers,
      )
      @http.Client::Client(origin, proxy=proxy_client)
    }
    None => @http.Client::Client(origin)
  }
}

///|
async fn post_token_form(
  token_uri : String,
  form : String,
) -> Result[(String, UInt64), String] {
  let headers = ci_headers([
    ("Content-Type", "application/x-www-form-urlencoded"),
    ("User-Agent", "analytics-mcp/1.1.1"),
  ])
  let form_bytes = @utf8.encode(form)
  headers.set(
    @http.CaseInsensitiveString("Content-Length"),
    form_bytes.length().to_string(),
  )
  let (origin, path) = split_origin_path(token_uri)
  let token_host = @lib.origin_host(origin)
  let response = try {
    let (resp, data) = @async.with_timeout(10_000, () => {
      let client = open_http_client(origin)
      defer client.close()
      let resp = client
        ..request(@http.Post, path, extra_headers=headers)
        ..write(form_bytes)
        .end_request()
      let data = client.read_all()
      (resp, data_to_text(data))
    })
    Ok((resp, data))
  } catch {
    e =>
      Err(
        "Failed to contact the OAuth token endpoint at " +
        token_host +
        " (network error or timeout after 10s): " +
        e.to_string(),
      )
  }
  match response {
    Err(msg) => Err(msg)
    Ok((resp, body)) =>
      if resp.code < 200 || resp.code >= 300 {
        Err("Failed to obtain Google access token: HTTP \{resp.code}: \{body}")
      } else {
        let parsed = Some(@json.parse(body)) catch { _ => None }
        match parsed {
          Some(Json::Object(obj)) =>
            match obj.get("access_token") {
              Some(Json::String(s)) => {
                let expires_in = match obj.get("expires_in") {
                  Some(Json::Number(n, ..)) if n > 0.0 && n < 86400.0 =>
                    n.to_uint64()
                  _ => 3600UL
                }
                Ok((s, expires_in))
              }
              _ => Err("Token response did not include an access_token.")
            }
          _ => Err("Invalid response from the Google OAuth token endpoint.")
        }
      }
  }
}

///|
async fn fetch_adc_token(
  allow_write : Bool,
) -> Result[(String, UInt64), String] {
  let path = match creds_path() {
    Some(p) => p
    None =>
      return Err(
        "Could not find Google Analytics credentials. Set GOOGLE_APPLICATION_CREDENTIALS to an Application Default Credentials file, or set GOOGLE_ACCESS_TOKEN.",
      )
  }
  let content = Some(@fs.read_file(path).text()) catch { _ => None }
  let text = match content {
    Some(t) => t
    None =>
      return Err(
        "Could not read Google credentials file '" +
        path +
        "'. Run 'gcloud auth application-default login' or set GOOGLE_ACCESS_TOKEN.",
      )
  }
  let json = Some(@json.parse(text)) catch { _ => None }
  let creds = match json {
    Some(Json::Object(m)) => m
    _ => return Err("Invalid credentials file '" + path + "'.")
  }
  let type_of = fn(creds : Map[String, Json], key : String) -> String {
    match creds.get(key) {
      Some(Json::String(s)) => s
      _ => ""
    }
  }
  let cred_type = type_of(creds, "type")
  let token_uri = match creds.get("token_uri") {
    Some(Json::String(s)) if !s.is_empty() => s
    _ => @lib.token_url_default
  }
  if cred_type == "authorized_user" {
    let client_id = type_of(creds, "client_id")
    let client_secret = type_of(creds, "client_secret")
    let refresh_token = type_of(creds, "refresh_token")
    if client_id.is_empty() ||
      client_secret.is_empty() ||
      refresh_token.is_empty() {
      return Err(
        "Credentials file '" +
        path +
        "' is missing client_id, client_secret or refresh_token.",
      )
    }
    let form = "grant_type=refresh_token&client_id=" +
      @lib.url_encode(client_id) +
      "&client_secret=" +
      @lib.url_encode(client_secret) +
      "&refresh_token=" +
      @lib.url_encode(refresh_token)
    return post_token_form(token_uri, form)
  }
  if cred_type == "service_account" {
    let client_email = type_of(creds, "client_email")
    let private_key = type_of(creds, "private_key")
    if client_email.is_empty() || private_key.is_empty() {
      return Err(
        "Service account credentials file '" +
        path +
        "' is missing client_email or private_key.",
      )
    }
    let scope = if allow_write {
      @lib.read_only_scope + " " + @lib.edit_scope
    } else {
      @lib.read_only_scope
    }
    let now_sec = @env.now() / 1000UL
    let assertion = match
      @lib.sign_service_account_jwt(
        client_email,
        private_key,
        token_uri,
        scope,
        now_sec,
        now_sec + 3600UL,
      ) {
      Ok(jwt) => jwt
      Err(e) => return Err("Failed to sign service account assertion: " + e)
    }
    let form = "grant_type=" +
      @lib.url_encode("urn:ietf:params:oauth:grant-type:jwt-bearer") +
      "&assertion=" +
      @lib.url_encode(assertion)
    return post_token_form(token_uri, form)
  }
  Err(
    "Unsupported credentials type '" +
    cred_type +
    "'. Use authorized_user or service_account credentials, or set GOOGLE_ACCESS_TOKEN.",
  )
}

///|
async fn TokenProvider::get(self : TokenProvider) -> Result[String, String] {
  let now = @env.now()
  match self.token {
    Some(t) if self.expires_at_ms == 0UL || now < self.expires_at_ms => Ok(t)
    _ =>
      match @env.get_env_var("GOOGLE_ACCESS_TOKEN") {
        Some(t) if !t.trim().to_owned().is_empty() => {
          let token = t.trim().to_owned()
          self.token = Some(token)
          self.expires_at_ms = 0UL
          Ok(token)
        }
        _ =>
          match fetch_adc_token(self.allow_write) {
            Ok((t, expires_in)) => {
              self.token = Some(t)
              // Refresh one minute before the token actually expires.
              self.expires_at_ms = if expires_in > 60UL {
                now + (expires_in - 60UL) * 1000UL
              } else {
                now
              }
              Ok(t)
            }
            Err(e) => Err(e)
          }
      }
  }
}

///|
struct NativeTransport {
  provider : TokenProvider
}

///|
fn NativeTransport::new(provider : TokenProvider) -> NativeTransport {
  { provider, }
}

///|
fn TokenProvider::invalidate(self : TokenProvider) -> Unit {
  self.token = None
  self.expires_at_ms = 0UL
}

///|
async fn send_http_request(
  provider : TokenProvider,
  http_method : String,
  url : String,
  headers : Map[String, String],
  body : String?,
) -> Result[@lib.ApiResponse, String] {
  let token = match provider.get() {
    Ok(t) => t
    Err(e) => return Err(e)
  }
  let pairs : Array[(String, String)] = [
    ("Authorization", "Bearer " + token),
    ("User-Agent", @lib.user_agent),
  ]
  match @env.get_env_var("GOOGLE_CLOUD_PROJECT") {
    Some(p) if !p.trim().to_owned().is_empty() =>
      pairs.push(("x-goog-user-project", p.trim().to_owned()))
    _ => ()
  }
  for k, v in headers {
    pairs.push((k, v))
  }
  let http_req_method = match http_method {
    "GET" => @http.RequestMethod::Get
    "POST" => @http.RequestMethod::Post
    "PUT" => @http.RequestMethod::Put
    "DELETE" => @http.RequestMethod::Delete
    "PATCH" => @http.RequestMethod::Patch
    _ => @http.RequestMethod::Get
  }
  let payload = match body {
    Some(b) => b
    None => ""
  }
  let (origin, path) = split_origin_path(url)
  let api_host = @lib.origin_host(origin)
  try {
    let (resp, data) = @async.with_timeout(20_000, () => {
      let req_headers = ci_headers(pairs)
      let client = open_http_client(origin)
      defer client.close()
      let response = if payload.is_empty() {
        client
        ..request(http_req_method, path, extra_headers=req_headers)
        .end_request()
      } else {
        let payload_bytes = @utf8.encode(payload)
        req_headers.set(
          @http.CaseInsensitiveString("Content-Length"),
          payload_bytes.length().to_string(),
        )
        client
        ..request(http_req_method, path, extra_headers=req_headers)
        ..write(payload_bytes)
        .end_request()
      }
      let response_data = client.read_all()
      (response, data_to_text(response_data))
    })
    Ok(@lib.make_response(resp.code.to_int(), data))
  } catch {
    e =>
      Err(
        "HTTP request to " +
        api_host +
        " failed or timed out after 20s: " +
        e.to_string(),
      )
  }
}

///|
pub impl @lib.ApiTransport for NativeTransport with fn send(
  self,
  http_method : String,
  url : String,
  headers : Map[String, String],
  body : String?,
) -> Result[@lib.ApiResponse, String] {
  let mut attempt = 0
  while attempt < 2 {
    let result = send_http_request(
      self.provider,
      http_method,
      url,
      headers,
      body,
    )
    match result {
      Ok(resp) =>
        if resp.status == 401 && attempt == 0 {
          // The cached token may have been revoked or expired early.
          self.provider.invalidate()
          attempt += 1
          continue
        } else {
          return Ok(resp)
        }
      Err(e) => return Err(e)
    }
  }
  Err("HTTP request failed after refreshing the access token.")
}
