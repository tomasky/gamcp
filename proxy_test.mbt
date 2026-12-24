///|
test "parse_proxy_url http and https" {
  match @gamcp.parse_proxy_url("http://127.0.0.1:7890") {
    Some(p) => {
      assert_eq(p.origin, "http://127.0.0.1:7890")
      assert_eq(p.auth, None)
    }
    None => assert_true(false)
  }
  match @gamcp.parse_proxy_url("https://proxy.example.com") {
    Some(p) => assert_eq(p.origin, "https://proxy.example.com:443")
    None => assert_true(false)
  }
  match @gamcp.parse_proxy_url("proxy.local:3128") {
    Some(p) => assert_eq(p.origin, "http://proxy.local:3128")
    None => assert_true(false)
  }
}

///|
test "parse_proxy_url credentials and trailing path" {
  match @gamcp.parse_proxy_url("http://user:pass@proxy:8080/") {
    Some(p) => {
      assert_eq(p.origin, "http://proxy:8080")
      // base64("user:pass")
      assert_eq(p.auth, Some("Basic dXNlcjpwYXNz"))
    }
    None => assert_true(false)
  }
}

///|
test "parse_proxy_url invalid" {
  assert_eq(@gamcp.parse_proxy_url(""), None)
  assert_eq(@gamcp.parse_proxy_url("   "), None)
  assert_eq(@gamcp.parse_proxy_url("socks5://127.0.0.1:1080"), None)
  assert_eq(@gamcp.parse_proxy_url("http://"), None)
}

///|
test "origin_host" {
  assert_eq(
    @gamcp.origin_host("https://oauth2.googleapis.com"),
    "oauth2.googleapis.com",
  )
  assert_eq(
    @gamcp.origin_host("https://analyticsdata.googleapis.com"),
    "analyticsdata.googleapis.com",
  )
  assert_eq(@gamcp.origin_host("http://127.0.0.1:8080"), "127.0.0.1")
  assert_eq(@gamcp.origin_host("http://[::1]:8080"), "[::1]")
}

///|
test "proxy_bypass" {
  assert_true(@gamcp.proxy_bypass("localhost,127.0.0.1", "localhost"))
  assert_true(@gamcp.proxy_bypass(".example.com", "api.example.com"))
  assert_true(@gamcp.proxy_bypass("example.com", "example.com"))
  assert_true(@gamcp.proxy_bypass("*", "anything.googleapis.com"))
  assert_false(@gamcp.proxy_bypass("example.com", "notexample.com"))
  assert_false(@gamcp.proxy_bypass("", "oauth2.googleapis.com"))
  assert_true(@gamcp.proxy_bypass(" localhost , .internal ", "svc.internal"))
}

///|
test "proxy URL percent-decodes credentials and accepts uppercase schemes" {
  match @gamcp.parse_proxy_url("HTTP://user:p%40ss@proxy:8080") {
    Some(p) => {
      assert_eq(p.origin, "http://proxy:8080")
      // base64("user:p@ss")
      assert_eq(p.auth, Some("Basic dXNlcjpwQHNz"))
    }
    None => assert_true(false)
  }
}

///|
test "proxy_bypass handles ports in NO_PROXY entries" {
  assert_true(@gamcp.proxy_bypass("example.com:8080", "example.com"))
  assert_false(@gamcp.proxy_bypass("example.com:8080", "other.org"))
  assert_true(@gamcp.proxy_bypass("[::1]:8080", "[::1]"))
}
