// Entry point for the Google Analytics MCP server (stdio transport).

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
    "Usage: gamcp [--allow-write] [--transport stdio]\n\nGoogle Analytics MCP Server (stdio transport).\n\n  --allow-write      Enable tools that create or modify Google Analytics resources.\n                     Defaults to ANALYTICS_MCP_ALLOW_WRITE.\n  --transport VALUE  Transport protocol: 'stdio' (default). HTTP is not supported.\n  --help             Show this help.",
  )
}

///|
fn println_error(message : String) -> Unit {
  println("Error: " + message)
}

///|
async fn run_stdio_server(allow_write : Bool) -> Unit {
  let provider = TokenProvider::new()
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
  if transport != "stdio" {
    println_error(
      "transport '" +
      transport +
      "' is not supported by this build. Use --transport stdio.",
    )
    @env.exit(2)
  }
  run_stdio_server(allow_write)
}
