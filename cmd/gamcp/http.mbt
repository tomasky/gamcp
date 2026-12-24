// Streamable HTTP transport for the MCP server.
//
// This server is stateless: each POST to `/mcp` carries one JSON-RPC message
// (or a batch) and gets a JSON response. Notifications get HTTP 202. There is
// no session id and no server-initiated SSE stream, so GET returns 405.

///|
async fn send_http_body(
  conn : @http.ServerConnection,
  status : Int32,
  reason : String,
  content_type : String,
  body : String,
) -> Unit {
  let bytes = @utf8.encode(body)
  let headers : Map[@http.CaseInsensitiveString, String] = Map([])
  headers.set(@http.CaseInsensitiveString("Content-Type"), content_type)
  headers.set(
    @http.CaseInsensitiveString("Content-Length"),
    bytes.length().to_string(),
  )
  conn.send_response(status, reason, extra_headers=headers)
  conn.write(bytes)
  conn.end_response()
}

///|
async fn send_http_status(
  conn : @http.ServerConnection,
  status : Int32,
  reason : String,
) -> Unit {
  let headers : Map[@http.CaseInsensitiveString, String] = Map([])
  headers.set(@http.CaseInsensitiveString("Content-Length"), "0")
  conn.send_response(status, reason, extra_headers=headers)
  conn.end_response()
}

///|
async fn handle_rpc_json(
  server : @lib.Server,
  value : Json,
) -> Result[Json?, String] {
  match value {
    Json::Array(items) => {
      let out : Array[Json] = []
      for item in items {
        match server.handle_message(item) {
          Some(resp) => out.push(resp)
          None => ()
        }
      }
      if out.is_empty() {
        Ok(None)
      } else {
        Ok(Some(Json::array(out)))
      }
    }
    Json::Object(_) =>
      match server.handle_message(value) {
        Some(resp) => Ok(Some(resp))
        None => Ok(None)
      }
    _ => Err("Invalid Request")
  }
}

///|

///|
let max_request_body_bytes : Int32 = 4 * 1024 * 1024

///|
async fn read_limited_body(
  reader : &@io.Reader,
  limit : Int32,
) -> Result[String, String] {
  let bytes : Array[Byte] = []
  let mut too_large = false
  let result : Result[Unit, String] = try {
    while true {
      match reader.read_some(max_len=65536) {
        Some(chunk) => {
          if bytes.length() + chunk.length() > limit {
            too_large = true
            break
          }
          for b in chunk {
            bytes.push(b)
          }
        }
        None => break
      }
    }
    Ok(())
  } catch {
    _ => Err("Could not read request body")
  }
  match result {
    Err(e) => Err(e)
    Ok(_) =>
      if too_large {
        Err("payload too large")
      } else {
        Ok(@utf8.decode_lossy(Bytes::from_array(bytes[:])))
      }
  }
}

///|
async fn handle_mcp_post(
  server : @lib.Server,
  reader : &@io.Reader,
  conn : @http.ServerConnection,
) -> Unit {
  let text = match read_limited_body(reader, max_request_body_bytes) {
    Ok(t) => t
    Err("payload too large") => {
      send_http_body(
        conn, 413, "Payload Too Large", "text/plain", "Request body too large",
      )
      return
    }
    Err(e) => {
      send_http_body(conn, 400, "Bad Request", "text/plain", e)
      return
    }
  }
  let parsed = Some(@json.parse(text)) catch { _ => None }
  let message = match parsed {
    Some(v) => v
    None => {
      let body = "{\"jsonrpc\":\"2.0\",\"id\":null,\"error\":{\"code\":-32700,\"message\":\"Parse error\"}}"
      send_http_body(conn, 400, "Bad Request", "application/json", body)
      return
    }
  }
  match handle_rpc_json(server, message) {
    Ok(Some(response)) =>
      send_http_body(conn, 200, "OK", "application/json", response.stringify())
    Ok(None) => send_http_status(conn, 202, "Accepted")
    Err(message) => {
      let body = "{\"jsonrpc\":\"2.0\",\"id\":null,\"error\":{\"code\":-32600,\"message\":\"" +
        message +
        "\"}}"
      send_http_body(conn, 400, "Bad Request", "application/json", body)
    }
  }
}

///|
async fn handle_http_request(
  server : @lib.Server,
  request : @http.Request,
  reader : &@io.Reader,
  conn : @http.ServerConnection,
) -> Unit {
  let path = match request.path.find("?") {
    Some(i) => request.path[:i].to_owned()
    None => request.path
  }
  if path != "/mcp" {
    send_http_body(conn, 404, "Not Found", "text/plain", "Not Found")
    return
  }
  match request.meth {
    @http.Post => handle_mcp_post(server, reader, conn)
    _ =>
      send_http_body(
        conn, 405, "Method Not Allowed", "text/plain", "Streamable HTTP endpoint: use POST /mcp",
      )
  }
}

///|
async fn run_http_server(
  allow_write : Bool,
  host : String,
  port : Int32,
) -> Unit {
  let bind_host = if host == "localhost" { "127.0.0.1" } else { host }
  let addr = @socket.Addr::parse("\{bind_host}:\{port}") catch {
    e => {
      println_error("invalid listen address '\{host}:\{port}': \{e}")
      @env.exit(2)
    }
  }
  let provider = TokenProvider::new(allow_write)
  let transport = NativeTransport::new(provider)
  let server = @lib.Server::new(transport, allow_write~)
  let http_server = @http.Server(addr)
  let actual_port = http_server.addr.port()
  @stdio.stderr.write(
    "Starting MCP Streamable HTTP Server: Google Analytics MCP Server\nListening on http://\{host}:\{actual_port}/mcp\n",
  )
  http_server.run_forever((request, reader, conn) => {
    handle_http_request(server, request, reader, conn)
  })
}
