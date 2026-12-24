// Blackbox tests for the Google Analytics MCP server.

///|
struct FakeTransport {
  calls : Array[(String, String, String?)]
  status : Int32
  body : String
  bodies : Array[String]
}

///|
fn FakeTransport::new(
  body~ : String = "{}",
  status~ : Int32 = 200,
  bodies~ : Array[String] = [],
) -> FakeTransport {
  { calls: [], status, body, bodies, }
}

///|
impl @gamcp.ApiTransport for FakeTransport with fn send(
  self,
  http_method : String,
  url : String,
  headers : Map[String, String],
  body : String?,
) -> Result[@gamcp.ApiResponse, String] {
  let _ = headers
  let index = self.calls.length()
  self.calls.push((http_method, url, body))
  let response_body = if index < self.bodies.length() {
    self.bodies[index]
  } else {
    self.body
  }
  Ok(@gamcp.make_response(self.status, response_body))
}

///|
async fn rpc(server : @gamcp.Server, line : String) -> Json {
  match server.handle_line(line) {
    Some(resp) => @json.parse(resp) catch { _ => Json::null() }
    None => Json::null()
  }
}

///|
fn get(obj : Json, key : String) -> Json? {
  match obj {
    Json::Object(m) => m.get(key)
    _ => None
  }
}

///|
fn get_string(obj : Json, key : String) -> String {
  match get(obj, key) {
    Some(Json::String(s)) => s
    _ => ""
  }
}

///|
fn get_array(obj : Json, key : String) -> Array[Json] {
  match get(obj, key) {
    Some(Json::Array(a)) => a
    _ => []
  }
}

///|
fn tool_text(resp : Json) -> String {
  let result = get(resp, "result").unwrap()
  let content = get_array(result, "content")
  match content.get(0) {
    Some(item) => get_string(item, "text")
    None => ""
  }
}

///|
fn tool_is_error(resp : Json) -> Bool {
  let result = get(resp, "result").unwrap()
  match get(result, "isError") {
    Some(Json::True) => true
    _ => false
  }
}

///|
async fn call_tool(
  server : @gamcp.Server,
  name : String,
  args_json : String,
) -> Json {
  let line = "{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"tools/call\",\"params\":{\"name\":\"" +
    name +
    "\",\"arguments\":" +
    args_json +
    "}}"
  rpc(server, line)
}

///|
fn parse_text(resp : Json) -> Json {
  @json.parse(tool_text(resp)) catch {
    _ => Json::null()
  }
}

///|
async test "initialize returns server info" {
  let transport = FakeTransport::new()
  let server = @gamcp.Server::new(transport)
  let resp = rpc(
    server, "{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"initialize\",\"params\":{\"protocolVersion\":\"2025-03-26\"}}",
  )
  assert_eq(get_string(resp, "jsonrpc"), "2.0")
  let result = get(resp, "result").unwrap()
  assert_eq(get_string(result, "protocolVersion"), "2025-03-26")
  let info = get(result, "serverInfo").unwrap()
  assert_eq(get_string(info, "name"), "Google Analytics MCP Server")
  assert_eq(get_string(info, "version"), "1.1.1")
}

///|
async test "notifications get no response" {
  let transport = FakeTransport::new()
  let server = @gamcp.Server::new(transport)
  let result = server.handle_line(
    "{\"jsonrpc\":\"2.0\",\"method\":\"notifications/initialized\"}",
  )
  assert_true(result is None)
}

///|
async test "tools/list exposes read-only tools only by default" {
  let transport = FakeTransport::new()
  let server = @gamcp.Server::new(transport)
  let resp = rpc(
    server, "{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"tools/list\"}",
  )
  let result = get(resp, "result").unwrap()
  let tools = get_array(result, "tools")
  assert_eq(tools.length(), 10)
  let names : Array[String] = []
  for t in tools {
    names.push(get_string(t, "name"))
  }
  assert_true(names.contains("run_report"))
  assert_true(names.contains("get_account_summaries"))
  assert_false(names.contains("create_key_event"))
  let run_report = tools[5]
  assert_true(run_report is Json::Object(_))
  for t in tools {
    if get_string(t, "name") == "run_report" {
      let schema = get(t, "inputSchema").unwrap()
      let required = get_array(schema, "required")
      assert_true(required.length() == 4)
      let annotations = get(t, "annotations").unwrap()
      assert_eq(get(annotations, "readOnlyHint"), Some(Json::boolean(true)))
    }
  }
}

///|
async test "tools/list includes write tools with allow_write" {
  let transport = FakeTransport::new()
  let server = @gamcp.Server::new(transport, allow_write=true)
  let resp = rpc(
    server, "{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"tools/list\"}",
  )
  let tools = get_array(get(resp, "result").unwrap(), "tools")
  assert_eq(tools.length(), 13)
}

///|
async test "disabled write tools return an error" {
  let transport = FakeTransport::new()
  let server = @gamcp.Server::new(transport)
  let resp = call_tool(server, "create_key_event", "{\"property_id\":\"1\"}")
  assert_true(tool_is_error(resp))
  let text = parse_text(resp)
  assert_eq(
    get_string(text, "error"),
    "Tool 'create_key_event' is a write tool and is disabled by default. Start the server with the --allow-write flag to enable write tools.",
  )
  assert_eq(transport.calls.length(), 0)
}

///|
async test "unknown tool returns an error" {
  let transport = FakeTransport::new()
  let server = @gamcp.Server::new(transport)
  let resp = call_tool(server, "no_such_tool", "{}")
  assert_true(tool_is_error(resp))
  assert_eq(
    get_string(parse_text(resp), "error"),
    "Tool 'no_such_tool' not implemented by this server.",
  )
}

///|
async test "run_report builds the REST request and converts the response" {
  let transport = FakeTransport::new(
    body="{\"dimensionHeaders\":[{\"name\":\"eventName\"}],\"rows\":[{\"dimensionValues\":[{\"value\":\"page_view\"}]}]}",
  )
  let server = @gamcp.Server::new(transport)
  let resp = call_tool(
    server, "run_report", "{\"property_id\":\"12345\",\"date_ranges\":[{\"start_date\":\"2025-01-01\",\"end_date\":\"2025-01-31\"}],\"dimensions\":[\"eventName\"],\"metrics\":[\"eventCount\"],\"dimension_filter\":{\"filter\":{\"field_name\":\"eventName\",\"string_filter\":{\"match_type\":\"BEGINS_WITH\",\"value\":\"add\"}}},\"limit\":10}",
  )
  assert_false(tool_is_error(resp))
  assert_eq(transport.calls.length(), 1)
  let (http_method, url, body) = transport.calls[0]
  assert_eq(http_method, "POST")
  assert_eq(
    url, "https://analyticsdata.googleapis.com/v1beta/properties/12345:runReport",
  )
  let sent = @json.parse(body.unwrap())
  assert_eq(get_string(sent, "currencyCode"), "")
  let ranges = get_array(sent, "dateRanges")
  assert_eq(get_string(ranges[0], "startDate"), "2025-01-01")
  assert_eq(get_string(ranges[0], "endDate"), "2025-01-31")
  let filter = get(sent, "dimensionFilter").unwrap()
  let inner = get(filter, "filter").unwrap()
  assert_eq(get_string(inner, "fieldName"), "eventName")
  assert_eq(get(sent, "limit"), Some(Json::string("10")))
  let parsed = parse_text(resp)
  let rows = get_array(parsed, "rows")
  assert_eq(rows.length(), 1)
  let headers = get_array(parsed, "dimension_headers")
  assert_eq(get_string(headers[0], "name"), "eventName")
}

///|
async test "run_report validates arguments" {
  let transport = FakeTransport::new()
  let server = @gamcp.Server::new(transport)
  let resp = call_tool(
    server, "run_report", "{\"property_id\":\"abc\",\"date_ranges\":[],\"dimensions\":[],\"metrics\":[]}",
  )
  assert_true(tool_is_error(resp))
  let message = get_string(parse_text(resp), "error")
  assert_true(
    message.contains(
      "Invalid property ID: abc. A valid property value is either a number or a string starting with 'properties/' and followed by a number.",
    ),
  )
  let resp2 = call_tool(server, "run_report", "{\"property_id\":\"1\"}")
  assert_true(tool_is_error(resp2))
  assert_true(
    get_string(parse_text(resp2), "error").contains(
      "missing required argument 'dimensions'",
    ),
  )
  assert_eq(transport.calls.length(), 0)
}

///|
async test "list_account_summaries follows pagination" {
  let transport = FakeTransport::new(bodies=[
    "{\"accountSummaries\":[{\"name\":\"accountSummaries/1\"}],\"nextPageToken\":\"tok en\"}",
    "{\"accountSummaries\":[{\"name\":\"accountSummaries/2\"}]}",
  ])
  let server = @gamcp.Server::new(transport)
  let resp = call_tool(server, "get_account_summaries", "{}")
  assert_false(tool_is_error(resp))
  assert_eq(transport.calls.length(), 2)
  let (_, url1, _) = transport.calls[0]
  assert_eq(
    url1, "https://analyticsadmin.googleapis.com/v1beta/accountSummaries",
  )
  let (_, url2, _) = transport.calls[1]
  assert_true(url2.has_suffix("?pageToken=tok%20en"))
  let parsed = parse_text(resp)
  match parsed {
    Json::Array(pages) => assert_eq(pages.length(), 2)
    _ => assert_true(false)
  }
}

///|
async test "get_custom_dimensions_and_metrics filters custom definitions" {
  let transport = FakeTransport::new(
    body="{\"dimensions\":[{\"apiName\":\"pagePath\",\"uiName\":\"Page path\"},{\"apiName\":\"customEvent:plan\",\"uiName\":\"Plan\",\"customDefinition\":true}],\"metrics\":[{\"apiName\":\"customEvent:score\",\"uiName\":\"Score\",\"customDefinition\":true}]}",
  )
  let server = @gamcp.Server::new(transport)
  let resp = call_tool(
    server, "get_custom_dimensions_and_metrics", "{\"property_id\":12345}",
  )
  assert_false(tool_is_error(resp))
  let (_, url, _) = transport.calls[0]
  assert_eq(
    url, "https://analyticsdata.googleapis.com/v1beta/properties/12345/metadata",
  )
  let parsed = parse_text(resp)
  let dims = get_array(parsed, "custom_dimensions")
  assert_eq(dims.length(), 1)
  assert_eq(get_string(dims[0], "api_name"), "customEvent:plan")
  let metrics = get_array(parsed, "custom_metrics")
  assert_eq(metrics.length(), 1)
}

///|
async test "run_realtime_report and run_conversions_report build requests" {
  let transport = FakeTransport::new()
  let server = @gamcp.Server::new(transport)
  let resp = call_tool(
    server, "run_realtime_report", "{\"property_id\":\"properties/99\",\"dimensions\":[\"country\"],\"metrics\":[\"activeUsers\"],\"minute_ranges\":[{\"name\":\"last5\",\"start_minutes_ago\":4}]}",
  )
  assert_false(tool_is_error(resp))
  let (_, url, body) = transport.calls[0]
  assert_eq(
    url, "https://analyticsdata.googleapis.com/v1beta/properties/99:runRealtimeReport",
  )
  let sent = @json.parse(body.unwrap())
  let ranges = get_array(sent, "minuteRanges")
  assert_eq(get_string(ranges[0], "name"), "last5")
  let resp2 = call_tool(
    server, "run_conversions_report", "{\"property_id\":\"99\",\"date_ranges\":[{\"start_date\":\"yesterday\",\"end_date\":\"today\"}],\"dimensions\":[\"country\"],\"metrics\":[\"advertiserAdCost\"],\"conversion_spec\":{\"conversion_actions\":[],\"attribution_model\":\"DATA_DRIVEN\"}}",
  )
  assert_false(tool_is_error(resp2))
  let (_, url2, body2) = transport.calls[1]
  assert_eq(
    url2, "https://analyticsdata.googleapis.com/v1alpha/properties/99:runReport",
  )
  let sent2 = @json.parse(body2.unwrap())
  let spec = get(sent2, "conversionSpec").unwrap()
  assert_eq(get_string(spec, "attributionModel"), "DATA_DRIVEN")
}

///|
async test "run_funnel_report builds steps from event and filter_expression" {
  let transport = FakeTransport::new()
  let server = @gamcp.Server::new(transport)
  let resp = call_tool(
    server, "run_funnel_report", "{\"property_id\":\"1\",\"funnel_steps\":[{\"name\":\"Step A\",\"event\":\"session_start\"},{\"filter_expression\":{\"funnel_field_filter\":{\"field_name\":\"country\",\"string_filter\":{\"match_type\":\"EXACT\",\"value\":\"US\"}}}}],\"funnel_breakdown\":{\"breakdown_dimension\":\"deviceCategory\"},\"funnel_next_action\":{\"next_action_dimension\":\"eventName\",\"limit\":5}}",
  )
  assert_false(tool_is_error(resp))
  let (_, url, body) = transport.calls[0]
  assert_eq(
    url, "https://analyticsdata.googleapis.com/v1alpha/properties/1:runFunnelReport",
  )
  let sent = @json.parse(body.unwrap())
  let funnel = get(sent, "funnel").unwrap()
  let steps = get_array(funnel, "steps")
  assert_eq(steps.length(), 2)
  assert_eq(get_string(steps[0], "name"), "Step A")
  let step0_filter = get(steps[0], "filterExpression").unwrap()
  let event_filter = get(step0_filter, "funnelEventFilter").unwrap()
  assert_eq(get_string(event_filter, "eventName"), "session_start")
  assert_eq(get_string(steps[1], "name"), "Step 2")
  let breakdown = get(sent, "funnelBreakdown").unwrap()
  let dim = get(breakdown, "breakdownDimension").unwrap()
  assert_eq(get_string(dim, "name"), "deviceCategory")
  let next_action = get(sent, "funnelNextAction").unwrap()
  assert_eq(get(next_action, "limit"), Some(Json::string("5")))
}

///|
async test "run_funnel_report validates funnel_steps" {
  let transport = FakeTransport::new()
  let server = @gamcp.Server::new(transport)
  let resp = call_tool(
    server, "run_funnel_report", "{\"property_id\":\"1\",\"funnel_steps\":[]}",
  )
  assert_true(tool_is_error(resp))
  assert_true(
    get_string(parse_text(resp), "error").contains(
      "funnel_steps must contain at least one step",
    ),
  )
  let resp2 = call_tool(
    server, "run_funnel_report", "{\"property_id\":\"1\",\"funnel_steps\":[{\"name\":\"x\"}]}",
  )
  assert_true(
    get_string(parse_text(resp2), "error").contains(
      "Step 1 must contain either 'filter_expression' or 'event' key",
    ),
  )
  assert_eq(transport.calls.length(), 0)
}

///|
async test "create_property_annotation validates and builds dates" {
  let transport = FakeTransport::new()
  let server = @gamcp.Server::new(transport, allow_write=true)
  let resp = call_tool(
    server, "create_property_annotation", "{\"property_id\":\"123\",\"title\":\"Launch\",\"start_date\":\"2026-10-21\",\"end_date\":\"2026-10-23\",\"color\":\"green\"}",
  )
  assert_false(tool_is_error(resp))
  let (http_method, url, body) = transport.calls[0]
  assert_eq(http_method, "POST")
  assert_eq(
    url, "https://analyticsadmin.googleapis.com/v1alpha/properties/123/reportingDataAnnotations",
  )
  let sent = @json.parse(body.unwrap())
  assert_eq(get_string(sent, "color"), "GREEN")
  let range = get(sent, "annotationDateRange").unwrap()
  let start = get(range, "startDate").unwrap()
  assert_eq(get(start, "year"), Some(Json::number(2026)))
  assert_eq(get(start, "month"), Some(Json::number(10)))
  assert_eq(get(start, "day"), Some(Json::number(21)))
  let single = call_tool(
    server, "create_property_annotation", "{\"property_id\":\"123\",\"title\":\"Launch\",\"start_date\":\"2026-10-21\"}",
  )
  assert_false(tool_is_error(single))
  let sent_single = @json.parse(transport.calls[1].2.unwrap())
  assert_true(sent_single is Json::Object(_))
  assert_true(get(sent_single, "annotationDate") is Some(Json::Object(_)))
  let bad_color = call_tool(
    server, "create_property_annotation", "{\"property_id\":\"123\",\"title\":\"Launch\",\"start_date\":\"2026-10-21\",\"color\":\"ORANGE\"}",
  )
  assert_true(tool_is_error(bad_color))
  assert_true(
    get_string(parse_text(bad_color), "error").contains(
      "Invalid color 'ORANGE'. Valid colors are: PURPLE, BROWN, BLUE, GREEN, RED, CYAN.",
    ),
  )
  let bad_range = call_tool(
    server, "create_property_annotation", "{\"property_id\":\"123\",\"title\":\"Launch\",\"start_date\":\"2026-10-21\",\"end_date\":\"2026-10-20\"}",
  )
  assert_true(
    get_string(parse_text(bad_range), "error").contains(
      "end_date (2026-10-20) must be greater than or equal to start_date (2026-10-21).",
    ),
  )
  let bad_date = call_tool(
    server, "create_property_annotation", "{\"property_id\":\"123\",\"title\":\"Launch\",\"start_date\":\"2026-02-30\"}",
  )
  assert_true(
    get_string(parse_text(bad_date), "error").contains(
      "Invalid date '2026-02-30'. Expected YYYY-MM-DD format.",
    ),
  )
}

///|
async test "create_custom_dimension validates arguments" {
  let transport = FakeTransport::new()
  let server = @gamcp.Server::new(transport, allow_write=true)
  let resp = call_tool(
    server, "create_custom_dimension", "{\"property_id\":\"123\",\"parameter_name\":\"plan_tier\",\"scope\":\"EVENT\"}",
  )
  assert_false(tool_is_error(resp))
  let (_, url, body) = transport.calls[0]
  assert_eq(
    url, "https://analyticsadmin.googleapis.com/v1beta/properties/123/customDimensions",
  )
  let sent = @json.parse(body.unwrap())
  assert_eq(get_string(sent, "parameterName"), "plan_tier")
  assert_eq(get_string(sent, "displayName"), "plan_tier")
  assert_eq(get_string(sent, "scope"), "EVENT")
  let bad_scope = call_tool(
    server, "create_custom_dimension", "{\"property_id\":\"123\",\"parameter_name\":\"plan_tier\",\"scope\":\"SESSION\"}",
  )
  assert_true(
    get_string(parse_text(bad_scope), "error").contains(
      "Invalid scope 'SESSION'. Valid scopes are: EVENT, USER, ITEM.",
    ),
  )
  let bad_name = call_tool(
    server, "create_custom_dimension", "{\"property_id\":\"123\",\"parameter_name\":\"1bad\",\"scope\":\"USER\"}",
  )
  assert_true(
    get_string(parse_text(bad_name), "error").contains(
      "parameter_name must be letters, digits and underscores, start with a letter and be at most 24 characters.",
    ),
  )
  let bad_ads = call_tool(
    server, "create_custom_dimension", "{\"property_id\":\"123\",\"parameter_name\":\"plan_tier\",\"disallow_ads_personalization\":true}",
  )
  assert_true(
    get_string(parse_text(bad_ads), "error").contains(
      "disallow_ads_personalization is only valid for USER scope.",
    ),
  )
}

///|
async test "create_key_event validates arguments" {
  let transport = FakeTransport::new()
  let server = @gamcp.Server::new(transport, allow_write=true)
  let resp = call_tool(
    server, "create_key_event", "{\"property_id\":\"123\",\"event_name\":\"referral_click\",\"counting_method\":\"ONCE_PER_SESSION\",\"default_value\":5,\"default_currency_code\":\"EUR\"}",
  )
  assert_false(tool_is_error(resp))
  let (_, url, body) = transport.calls[0]
  assert_eq(
    url, "https://analyticsadmin.googleapis.com/v1beta/properties/123/keyEvents",
  )
  let sent = @json.parse(body.unwrap())
  assert_eq(get_string(sent, "countingMethod"), "ONCE_PER_SESSION")
  let default_value = get(sent, "defaultValue").unwrap()
  assert_eq(get_string(default_value, "currencyCode"), "EUR")
  let bad = call_tool(
    server, "create_key_event", "{\"property_id\":\"123\",\"event_name\":\"referral_click\",\"default_value\":5}",
  )
  assert_true(
    get_string(parse_text(bad), "error").contains(
      "default_value and default_currency_code must be given together.",
    ),
  )
  let bad_method = call_tool(
    server, "create_key_event", "{\"property_id\":\"123\",\"event_name\":\"referral_click\",\"counting_method\":\"ALWAYS\"}",
  )
  assert_true(
    get_string(parse_text(bad_method), "error").contains(
      "Invalid counting_method 'ALWAYS'. Valid counting methods are: ONCE_PER_EVENT, ONCE_PER_SESSION.",
    ),
  )
}

///|
async test "forbidden write tool errors add a permission hint" {
  let transport = FakeTransport::new(
    body="{\"error\":{\"code\":403,\"message\":\"The caller does not have permission\"}}",
    status=403,
  )
  let server = @gamcp.Server::new(transport, allow_write=true)
  let resp = call_tool(
    server, "create_key_event", "{\"property_id\":\"123\",\"event_name\":\"referral_click\"}",
  )
  assert_true(tool_is_error(resp))
  let message = get_string(parse_text(resp), "error")
  assert_true(message.contains("HTTP 403: The caller does not have permission"))
  assert_true(
    message.contains(
      "Hint: Write tools require the 'https://www.googleapis.com/auth/analytics.edit' OAuth scope",
    ),
  )
}

///|
async test "read tools report API errors without the write hint" {
  let transport = FakeTransport::new(
    body="{\"error\":{\"code\":500,\"message\":\"backend error\"}}",
    status=500,
  )
  let server = @gamcp.Server::new(transport)
  let resp = call_tool(
    server, "get_property_details", "{\"property_id\":\"1\"}",
  )
  assert_true(tool_is_error(resp))
  let message = get_string(parse_text(resp), "error")
  assert_true(message.contains("HTTP 500: backend error"))
  assert_false(message.contains("Hint: Write tools"))
}

///|
async test "unknown methods and bad JSON return JSON-RPC errors" {
  let transport = FakeTransport::new()
  let server = @gamcp.Server::new(transport)
  let resp = rpc(
    server, "{\"jsonrpc\":\"2.0\",\"id\":7,\"method\":\"resources/list\"}",
  )
  let error = get(resp, "error").unwrap()
  assert_eq(get_string(error, "message"), "Method not found: resources/list")
  let bad = rpc(server, "{not json")
  assert_eq(get_string(get(bad, "error").unwrap(), "message"), "Parse error")
}

///|
async test "list_google_ads_links and list_key_events use admin endpoints" {
  let transport = FakeTransport::new(body="{\"googleAdsLinks\":[]}")
  let server = @gamcp.Server::new(transport)
  let resp = call_tool(
    server, "list_google_ads_links", "{\"property_id\":\"42\"}",
  )
  assert_false(tool_is_error(resp))
  assert_eq(
    transport.calls[0].1,
    "https://analyticsadmin.googleapis.com/v1beta/properties/42/googleAdsLinks",
  )
  let resp2 = call_tool(server, "list_key_events", "{\"property_id\":\"42\"}")
  assert_false(tool_is_error(resp2))
  assert_eq(
    transport.calls[1].1,
    "https://analyticsadmin.googleapis.com/v1beta/properties/42/keyEvents",
  )
  let resp3 = call_tool(
    server, "list_property_annotations", "{\"property_id\":\"42\"}",
  )
  assert_false(tool_is_error(resp3))
  assert_eq(
    transport.calls[2].1,
    "https://analyticsadmin.googleapis.com/v1alpha/properties/42/reportingDataAnnotations",
  )
}
