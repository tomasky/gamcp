// Core types for the Google Analytics MCP server.

///|
pub let server_name : String = "Google Analytics MCP Server"

///|
pub let server_version : String = "1.1.1"

///|
pub let analytics_base_url : String = "https://analytics.googleapis.com"

///|
pub let admin_v1beta_url : String = "https://analyticsadmin.googleapis.com/v1beta"

///|
pub let admin_v1alpha_url : String = "https://analyticsadmin.googleapis.com/v1alpha"

///|
pub let data_v1beta_url : String = "https://analyticsdata.googleapis.com/v1beta"

///|
pub let data_v1alpha_url : String = "https://analyticsdata.googleapis.com/v1alpha"

///|
pub let token_url_default : String = "https://oauth2.googleapis.com/token"

///|
pub let read_only_scope : String = "https://www.googleapis.com/auth/analytics.readonly"

///|
pub let edit_scope : String = "https://www.googleapis.com/auth/analytics.edit"

///|
pub let user_agent : String = "analytics-mcp/1.1.1"

///|
pub(all) struct ApiResponse {
  status : Int32
  body : String
}

///|
/// A transport sends one HTTP request to a Google Analytics API endpoint.
pub(open) trait ApiTransport {
  async fn send(
    Self,
    http_method : String,
    url : String,
    headers : Map[String, String],
    body : String?,
  ) -> Result[ApiResponse, String]
}

///|
pub(all) struct ToolError {
  message : String
  forbidden : Bool
}

///|
pub fn make_response(status : Int32, body : String) -> ApiResponse {
  { status, body, }
}

///|
pub fn tool_error(message : String) -> Result[Json, ToolError] {
  Err({ message, forbidden: false, })
}

///|
pub fn forbidden_error(message : String) -> Result[Json, ToolError] {
  Err({ message, forbidden: true, })
}

///|
pub struct Server {
  transport : &ApiTransport
  allow_write : Bool
  mut tools_cache : Json?
}

///|
pub fn Server::new(
  transport : &ApiTransport,
  allow_write~ : Bool = false,
) -> Server {
  { transport, allow_write, tools_cache: None, }
}

///|
pub fn Server::allow_write(self : Server) -> Bool {
  self.allow_write
}
