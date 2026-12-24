// Parsing and matching helpers for HTTPS_PROXY / NO_PROXY environment
// variables. Pure logic only; the network side lives in cmd/gamcp.

///|
/// A proxy server taken from the environment.
#derive(Eq, Debug)
pub(all) struct ProxyConfig {
  /// Origin of the proxy, for example "http://127.0.0.1:7890".
  origin : String
  /// Value for the Proxy-Authorization header, when the URL has credentials.
  auth : String?
}

///|
/// Parse a proxy URL such as "http://user:pass@host:8080".
/// A URL without a scheme is treated as "http://".
pub fn parse_proxy_url(raw : String) -> ProxyConfig? {
  let text = raw.trim().to_owned()
  if text.is_empty() {
    return None
  }
  let full = if text.contains("://") { text } else { "http://" + text }
  let scheme_end = match full.find("://") {
    Some(i) => i
    None => return None
  }
  let scheme = full[:scheme_end]
  if scheme != "http" && scheme != "https" {
    return None
  }
  let after = full[scheme_end + 3:]
  let authority = match after.find("/") {
    Some(i) => after[:i]
    None => after
  }
  if authority.is_empty() {
    return None
  }
  let (userinfo, host_port) = match authority.rev_find("@") {
    Some(i) => (Some(authority[:i].to_owned()), authority[i + 1:].to_owned())
    None => (None, authority.to_owned())
  }
  if host_port.is_empty() {
    return None
  }
  let host_port = if has_port(host_port) {
    host_port
  } else if scheme == "https" {
    host_port + ":443"
  } else {
    host_port + ":80"
  }
  let auth = match userinfo {
    Some(u) if !u.is_empty() =>
      Some("Basic " + encode_base64(@utf8.encode(u)[:]))
    _ => None
  }
  Some({ origin: scheme.to_owned() + "://" + host_port, auth, })
}

///|
fn lower_ascii(s : String) -> String {
  let bytes = @utf8.encode(s)
  @utf8.decode_lossy(
    Bytes::makei(bytes.length(), fn(i) {
      let b = bytes[i].to_int()
      if b >= 65 && b <= 90 {
        (b + 32).to_byte()
      } else {
        bytes[i]
      }
    }),
  )
}

///|
fn has_port(host_port : String) -> Bool {
  // IPv6 literals are written as [::1], optionally followed by :port.
  if host_port.has_prefix("[") {
    match host_port.find("]") {
      Some(end) => end + 1 < host_port.length()
      None => false
    }
  } else {
    match host_port.rev_find(":") {
      Some(i) => i > 0
      None => false
    }
  }
}

///|
fn encode_base64(bytes : BytesView) -> String {
  @base64.encode(bytes)
}

///|
/// Split an origin URL into its host name (without port or brackets).
pub fn origin_host(origin : String) -> String {
  let after = match origin.find("://") {
    Some(i) => origin[i + 3:]
    None => origin
  }
  let authority = match after.find("/") {
    Some(i) => after[:i]
    None => after
  }
  if authority.has_prefix("[") {
    match authority.find("]") {
      Some(end) => authority[:end + 1].to_owned()
      None => authority.to_owned()
    }
  } else {
    match authority.rev_find(":") {
      Some(i) => authority[:i].to_owned()
      None => authority.to_owned()
    }
  }
}

///|
/// True when `host` matches one of the entries in a NO_PROXY value.
pub fn proxy_bypass(no_proxy : String, host : String) -> Bool {
  let h = lower_ascii(host)
  if h.is_empty() {
    return false
  }
  for entry in no_proxy.split(",") {
    let e = entry.trim().to_owned()
    if e.is_empty() {
      continue
    }
    if e == "*" {
      return true
    }
    let e = lower_ascii(e)
    let e = if e.has_prefix(".") { e[1:].to_owned() } else { e }
    if h == e || h.has_suffix("." + e) {
      return true
    }
  }
  false
}
