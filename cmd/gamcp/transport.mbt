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
fn data_to_text(data : &@io.Data) -> String {
  data.text() catch {
    _ => ""
  }
}

///|
/// Provides Google OAuth access tokens from GOOGLE_ACCESS_TOKEN or ADC.
struct TokenProvider {
  mut token : String?
  // Expiry time in ms since the Unix epoch. 0 means the token does not expire
  // (a token supplied directly through GOOGLE_ACCESS_TOKEN).
  mut expires_at_ms : UInt64
}

///|
fn TokenProvider::new() -> TokenProvider {
  { token: None, expires_at_ms: 0UL, }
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
async fn fetch_adc_token() -> Result[(String, UInt64), String] {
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
  let cred_type = match creds.get("type") {
    Some(Json::String(s)) => s
    _ => ""
  }
  if cred_type == "service_account" {
    return Err(
      "Service account credentials are not supported. Use user credentials (authorized_user ADC from 'gcloud auth application-default login') or set GOOGLE_ACCESS_TOKEN.",
    )
  }
  if cred_type != "authorized_user" {
    return Err(
      "Unsupported credentials type '" +
      cred_type +
      "'. Use user credentials (authorized_user ADC) or set GOOGLE_ACCESS_TOKEN.",
    )
  }
  let field = fn(creds : Map[String, Json], key : String) -> String {
    match creds.get(key) {
      Some(Json::String(s)) => s
      _ => ""
    }
  }
  let client_id = field(creds, "client_id")
  let client_secret = field(creds, "client_secret")
  let refresh_token = field(creds, "refresh_token")
  let token_uri = match creds.get("token_uri") {
    Some(Json::String(s)) if !s.is_empty() => s
    _ => @lib.token_url_default
  }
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
  let headers = ci_headers([
    ("Content-Type", "application/x-www-form-urlencoded"),
    ("User-Agent", "analytics-mcp/1.1.1"),
  ])
  let response = try {
    let (resp, data) = @http.post(token_uri, form, headers~)
    Some((resp, data_to_text(data)))
  } catch {
    _ => None
  }
  match response {
    None => Err("Failed to contact the Google OAuth token endpoint.")
    Some((resp, body)) =>
      if resp.code < 200 || resp.code >= 300 {
        Err("Failed to refresh Google access token: HTTP \{resp.code}: \{body}")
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
          match fetch_adc_token() {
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
pub impl @lib.ApiTransport for NativeTransport with fn send(
  self,
  http_method : String,
  url : String,
  headers : Map[String, String],
  body : String?,
) -> Result[@lib.ApiResponse, String] {
  let token = match self.provider.get() {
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
  try {
    let (resp, data) = @http.request(
      url,
      http_req_method,
      ci_headers(pairs),
      payload,
    )
    Ok(@lib.make_response(resp.code.to_int(), data_to_text(data)))
  } catch {
    _ => Err("HTTP request failed")
  }
}
