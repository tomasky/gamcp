// MCP JSON-RPC 2.0 protocol handling.

///|
let write_permission_denied_hint : String = " Hint: Write tools require the 'https://www.googleapis.com/auth/analytics.edit' OAuth scope and at least the Marketer or Editor role on the Google Analytics property. If using Application Default Credentials (ADC), re-authenticate with: gcloud auth application-default login --scopes=https://www.googleapis.com/auth/analytics.readonly,https://www.googleapis.com/auth/analytics.edit,https://www.googleapis.com/auth/cloud-platform --client-id-file=YOUR_CLIENT_JSON_FILE"

///|
fn array_contains(values : Array[String], target : String) -> Bool {
  for v in values {
    if v == target {
      return true
    }
  }
  false
}

///|
fn error_response(id : Json, code : Int32, message : String) -> Json {
  json_object([
    ("jsonrpc", Json::string("2.0")),
    ("id", id),
    (
      "error",
      json_object([
        ("code", Json::number(code.to_double())),
        ("message", Json::string(message)),
      ]),
    ),
  ])
}

///|
fn result_response(id : Json, result : Json) -> Json {
  json_object([("jsonrpc", Json::string("2.0")), ("id", id), ("result", result)])
}

///|
fn tool_error_result(message : String) -> Json {
  let text = json_object([("error", Json::string(message))]).stringify()
  json_object([
    (
      "content",
      Json::array([
        json_object([
          ("type", Json::string("text")),
          ("text", Json::string(text)),
        ]),
      ]),
    ),
    ("isError", Json::boolean(true)),
  ])
}

///|
/// Handles one JSON-RPC message line and returns the response line, if any.
pub async fn Server::handle_line(self : Server, line : String) -> String? {
  let parsed = Some(@json.parse(line)) catch { _ => None }
  match parsed {
    None =>
      Some(error_response(Json::null(), -32700, "Parse error").stringify())
    Some(Json::Array(items)) => {
      if items.is_empty() {
        return Some(
          error_response(Json::null(), -32600, "Invalid Request").stringify(),
        )
      }
      let out : Array[Json] = []
      for item in items {
        match self.handle_message(item) {
          Some(resp) => out.push(resp)
          None => ()
        }
      }
      if out.is_empty() {
        None
      } else {
        Some(Json::array(out).stringify())
      }
    }
    Some(msg) =>
      match self.handle_message(msg) {
        Some(resp) => Some(resp.stringify())
        None => None
      }
  }
}

///|
/// Handles one decoded JSON-RPC message. Returns None for notifications.
pub async fn Server::handle_message(self : Server, msg : Json) -> Json? {
  let m = match msg {
    Json::Object(m) => m
    _ => return Some(error_response(Json::null(), -32600, "Invalid Request"))
  }
  let id = m.get("id")
  let rpc_method = match m.get("method") {
    Some(Json::String(s)) => s
    _ =>
      match id {
        None => return None
        Some(idv) => return Some(error_response(idv, -32600, "Invalid Request"))
      }
  }
  let params = match m.get("params") {
    Some(Json::Object(p)) => Some(p)
    _ => None
  }
  let idv = match id {
    None => return None
    Some(v) => v
  }
  match rpc_method {
    "initialize" => {
      let default_protocol = "2025-06-18"
      let supported = ["2024-11-05", "2025-03-26", default_protocol]
      let requested = match params {
        Some(p) =>
          match p.get("protocolVersion") {
            Some(Json::String(s)) => s
            _ => default_protocol
          }
        None => default_protocol
      }
      // Negotiate: echo the client's version only when it is supported;
      // otherwise advertise the server's latest supported version.
      let protocol = if array_contains(supported, requested) {
        requested
      } else {
        default_protocol
      }
      Some(
        result_response(
          idv,
          json_object([
            ("protocolVersion", Json::string(protocol)),
            ("capabilities", json_object([("tools", json_object([]))])),
            (
              "serverInfo",
              json_object([
                ("name", Json::string(server_name)),
                ("version", Json::string(server_version)),
              ]),
            ),
          ]),
        ),
      )
    }
    "ping" => Some(result_response(idv, json_object([])))
    "tools/list" =>
      Some(result_response(idv, json_object([("tools", self.tools_json())])))
    "tools/call" => {
      let name = match params {
        Some(p) =>
          match p.get("name") {
            Some(Json::String(s)) => s
            _ => ""
          }
        None => ""
      }
      let args = match params {
        Some(p) =>
          match p.get("arguments") {
            Some(Json::Object(a)) => a
            _ => Map([])
          }
        None => Map([])
      }
      let result = self.call_tool(name, args)
      Some(result_response(idv, result))
    }
    other => Some(error_response(idv, -32601, "Method not found: \{other}"))
  }
}

///|
/// Calls a tool and wraps the outcome in an MCP CallToolResult.
pub async fn Server::call_tool(
  self : Server,
  name : String,
  args : Map[String, Json],
) -> Json {
  let is_read = array_contains(read_tool_names(), name)
  let is_write = array_contains(write_tool_names(), name)
  if is_read || (is_write && self.allow_write()) {
    match self.execute_tool(name, args) {
      Ok(result) => {
        let text = result.stringify(indent=2)
        let content = json_object([
          ("type", Json::string("text")),
          ("text", Json::string(text)),
        ])
        json_object([("content", Json::array([content]))])
      }
      Err(e) => {
        let mut message = "Failed to execute tool '\{name}': \{e.message}"
        if is_write && e.forbidden {
          message = message + write_permission_denied_hint
        }
        tool_error_result(message)
      }
    }
  } else if is_write {
    tool_error_result(
      "Tool '\{name}' is a write tool and is disabled by default. Start the server with the --allow-write flag to enable write tools.",
    )
  } else {
    tool_error_result("Tool '\{name}' not implemented by this server.")
  }
}
