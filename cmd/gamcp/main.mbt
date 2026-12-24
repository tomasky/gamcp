// Entry point for the Google Analytics MCP server.

///|
fn env_flag(name : String) -> Bool {
  match @env.get_env_var(name) {
    None => false
    Some(raw) =>
      match raw.trim().to_owned().to_lower() {
        "1" | "true" | "yes" | "on" => true
        _ => false
      }
  }
}

///|
fn print_usage() -> Unit {
  println(
    "Usage: gamcp [--allow-write] [--transport stdio|http] [--host HOST] [--port PORT]\n\nGoogle Analytics MCP Server.\n\n  --allow-write      Enable tools that create or modify Google Analytics resources.\n                     Defaults to ANALYTICS_MCP_ALLOW_WRITE.\n  --transport VALUE  Transport protocol: 'stdio' (default) or 'http' (Streamable HTTP).\n  --host VALUE       Host to bind with --transport http (default: 127.0.0.1).\n  --port VALUE       Port to bind with --transport http (default: PORT or 8000).\n  --stateless-http   Accepted for compatibility; HTTP mode is always stateless.\n  --help             Show this help.",
  )
}

///|
async fn println_error(message : String) -> Unit {
  @stdio.stderr.write("Error: " + message + "\n")
}

///|
fn parse_port(raw : String) -> Int32? {
  let trimmed = raw.trim()
  if trimmed.is_empty() {
    return None
  }
  for c in trimmed {
    if !c.is_ascii_digit() {
      return None
    }
  }
  let value = @string.parse_int(trimmed) catch { _ => return None }
  if value < 0 || value > 65535 {
    None
  } else {
    Some(value)
  }
}

///|
fn default_http_port() -> Int32 {
  match @env.get_env_var("PORT") {
    Some(raw) =>
      match parse_port(raw) {
        Some(port) if port > 0 => port
        _ => 8000
      }
    None => 8000
  }
}

///|
async fn run_stdio_server(allow_write : Bool) -> Unit {
  let provider = TokenProvider::new(allow_write)
  let transport = NativeTransport::new(provider)
  let server = @lib.Server::new(transport, allow_write~)
  @stdio.stderr.write(
    "Starting MCP Stdio Server: Google Analytics MCP Server\n",
  )
  while @stdio.stdin.read_until("\n") is Some(line) {
    let trimmed = line.trim().to_owned()
    if trimmed.is_empty() {
      continue
    }
    match server.handle_line(trimmed) {
      Some(response) => {
        @stdio.stdout.write(response)
        @stdio.stdout.write("\n")
      }
      None => ()
    }
  }
  @stdio.stderr.write("MCP Server process exiting.\n")
}

///|
async fn main {
  let args = @env.args()
  let mut allow_write = env_flag("ANALYTICS_MCP_ALLOW_WRITE")
  let mut transport = "stdio"
  let mut host = "127.0.0.1"
  let mut port = default_http_port()
  let mut index = 1
  while index < args.length() {
    let arg = args[index]
    if arg == "--allow-write" {
      allow_write = true
    } else if arg == "--transport" {
      index += 1
      if index < args.length() {
        transport = args[index]
      } else {
        println_error("--transport requires a value")
        @env.exit(2)
      }
    } else if arg == "--host" {
      index += 1
      if index < args.length() {
        host = args[index]
      } else {
        println_error("--host requires a value")
        @env.exit(2)
      }
    } else if arg == "--port" {
      index += 1
      if index < args.length() {
        match parse_port(args[index]) {
          Some(value) => port = value
          None => {
            println_error("invalid port '" + args[index] + "'")
            @env.exit(2)
          }
        }
      } else {
        println_error("--port requires a value")
        @env.exit(2)
      }
    } else if arg == "--stateless-http" {
      // HTTP mode is always stateless; the flag exists for CLI compatibility.
      ()
    } else if arg == "--help" || arg == "-h" {
      print_usage()
      return
    } else {
      println_error("unknown argument '" + arg + "'")
      print_usage()
      @env.exit(2)
    }
    index += 1
  }
  match transport {
    "stdio" => run_stdio_server(allow_write)
    "http" => run_http_server(allow_write, host, port)
    other => {
      println_error(
        "transport '" +
        other +
        "' is not supported. Use --transport stdio or --transport http.",
      )
      @env.exit(2)
    }
  }
}
