// Google Analytics REST API calls and tool implementations.

///|
fn api_headers() -> Map[String, String] {
  let h : Map[String, String] = Map([])
  h.set("Content-Type", "application/json")
  h.set("Accept", "application/json")
  h.set("User-Agent", user_agent)
  h
}

///|
fn response_error(resp : ApiResponse) -> ToolError {
  let parsed = Some(@json.parse(resp.body)) catch { _ => None }
  let message = match parsed {
    Some(json) =>
      match object_get(json, "error") {
        Some(Json::Object(err)) =>
          match err.get("message") {
            Some(Json::String(s)) => s
            _ => resp.body
          }
        Some(Json::String(s)) => s
        _ => resp.body
      }
    None => resp.body
  }
  let forbidden = resp.status == 403 || message.contains("PERMISSION_DENIED")
  { message: "HTTP \{resp.status}: \{message}", forbidden, }
}

///|
async fn Server::api_request(
  self : Server,
  http_method : String,
  url : String,
  body : Json?,
) -> Result[Json, ToolError] {
  let body_str = match body {
    Some(b) => Some(b.stringify())
    None => None
  }
  let result = self.transport.send(http_method, url, api_headers(), body_str)
  match result {
    Err(msg) => Err({ message: msg, forbidden: false, })
    Ok(resp) =>
      if resp.status >= 200 && resp.status < 300 {
        let parsed = Some(@json.parse(resp.body)) catch { _ => None }
        match parsed {
          Some(json) => Ok(json)
          None =>
            Err({
              message: "Invalid JSON response from the Google Analytics API",
              forbidden: false,
            })
        }
      } else {
        Err(response_error(resp))
      }
  }
}

///|
/// Lists all pages of a paginated Admin or Data API collection.
async fn Server::list_pages(
  self : Server,
  base_url : String,
) -> Result[Json, ToolError] {
  let pages : Array[Json] = []
  let mut page_token : String? = None
  let mut first = true
  let mut loop_count = 0
  while first || page_token is Some(_) {
    first = false
    loop_count += 1
    if loop_count > 1000 {
      break
    }
    let url = match page_token {
      Some(t) => base_url + "?pageToken=" + url_encode(t)
      None => base_url
    }
    let page = match self.api_request("GET", url, None) {
      Ok(p) => p
      Err(e) => return Err(e)
    }
    pages.push(from_api_json(page))
    page_token = match object_get(page, "nextPageToken") {
      Some(Json::String(s)) if !s.is_empty() => Some(s)
      _ => None
    }
  }
  Ok(Json::array(pages))
}

///|
fn named_items(args : Map[String, Json], key : String) -> Result[Json, String] {
  match args.get(key) {
    None | Some(Json::Null) => Err("missing required argument '\{key}'")
    Some(Json::Array(a)) => {
      let out : Array[Json] = []
      for item in a {
        match item {
          Json::String(s) => out.push(json_object([("name", Json::string(s))]))
          _ => return Err("argument '\{key}' must be a list of strings")
        }
      }
      Ok(Json::array(out))
    }
    _ => Err("argument '\{key}' must be a list of strings")
  }
}

///|
fn optional_object_list(
  args : Map[String, Json],
  key : String,
) -> Result[Array[Json]?, String] {
  match args.get(key) {
    None | Some(Json::Null) => Ok(None)
    Some(Json::Array(a)) => Ok(Some(a))
    _ => Err("argument '\{key}' must be a list of objects")
  }
}

///|
fn required_object_list(
  args : Map[String, Json],
  key : String,
) -> Result[Array[Json], String] {
  match optional_object_list(args, key) {
    Ok(Some(a)) => Ok(a)
    Ok(None) => Err("missing required argument '\{key}'")
    Err(e) => Err(e)
  }
}

///|
fn converted_array(items : Array[Json]) -> Json {
  let out : Array[Json] = []
  for item in items {
    out.push(to_api_json(item))
  }
  Json::array(out)
}

///|
fn push_optional_object_arg(
  entries : Array[(String, Json)],
  args : Map[String, Json],
  arg_key : String,
  body_key : String,
) -> Unit {
  match args.get(arg_key) {
    Some(Json::Object(m)) if !m.is_empty() =>
      entries.push((body_key, to_api_json(Json::object(m))))
    _ => ()
  }
}

///|
fn push_optional_object_list_arg(
  entries : Array[(String, Json)],
  args : Map[String, Json],
  arg_key : String,
  body_key : String,
) -> Result[Unit, String] {
  match optional_object_list(args, arg_key) {
    Ok(Some(a)) if !a.is_empty() => {
      entries.push((body_key, converted_array(a)))
      Ok(())
    }
    Ok(_) => Ok(())
    Err(e) => Err(e)
  }
}

///|
fn build_report_body(
  args : Map[String, Json],
  conversion_spec : Json?,
) -> Result[Json, String] {
  let dimensions = match named_items(args, "dimensions") {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let metrics = match named_items(args, "metrics") {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let date_ranges = match required_object_list(args, "date_ranges") {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let entries : Array[(String, Json)] = [
    ("dimensions", dimensions),
    ("metrics", metrics),
    ("dateRanges", converted_array(date_ranges)),
  ]
  match conversion_spec {
    Some(spec) => entries.push(("conversionSpec", to_api_json(spec)))
    None => ()
  }
  if arg_bool(args, "return_property_quota") {
    entries.push(("returnPropertyQuota", Json::boolean(true)))
  }
  push_optional_object_arg(entries, args, "dimension_filter", "dimensionFilter")
  push_optional_object_arg(entries, args, "metric_filter", "metricFilter")
  match push_optional_object_list_arg(entries, args, "order_bys", "orderBys") {
    Ok(_) => ()
    Err(e) => return Err(e)
  }
  match arg_number_string(args, "limit") {
    Some(s) if s != "" && s != "0" => entries.push(("limit", Json::string(s)))
    _ => ()
  }
  match arg_number_string(args, "offset") {
    Some(s) if s != "" && s != "0" => entries.push(("offset", Json::string(s)))
    _ => ()
  }
  match arg_opt_string(args, "currency_code") {
    Some(s) if s != "" => entries.push(("currencyCode", Json::string(s)))
    _ => ()
  }
  Ok(json_object(entries))
}

///|
async fn Server::run_report_tool(
  self : Server,
  args : Map[String, Json],
) -> Result[Json, ToolError] {
  let property = match property_rn(args) {
    Ok(p) => p
    Err(e) => return tool_error(e)
  }
  let body = match build_report_body(args, None) {
    Ok(b) => b
    Err(e) => return tool_error(e)
  }
  let response = match
    self.api_request(
      "POST",
      data_v1beta_url + "/" + property + ":runReport",
      Some(body),
    ) {
    Ok(r) => r
    Err(e) => return Err(e)
  }
  Ok(from_api_json(response))
}

///|
async fn Server::run_conversions_report_tool(
  self : Server,
  args : Map[String, Json],
) -> Result[Json, ToolError] {
  let property = match property_rn(args) {
    Ok(p) => p
    Err(e) => return tool_error(e)
  }
  let conversion_spec = match args.get("conversion_spec") {
    None | Some(Json::Null) =>
      return tool_error("missing required argument 'conversion_spec'")
    Some(Json::Object(m)) => Some(Json::object(m))
    Some(_) => return tool_error("argument 'conversion_spec' must be an object")
  }
  let body = match build_report_body(args, conversion_spec) {
    Ok(b) => b
    Err(e) => return tool_error(e)
  }
  let response = match
    self.api_request(
      "POST",
      data_v1alpha_url + "/" + property + ":runReport",
      Some(body),
    ) {
    Ok(r) => r
    Err(e) => return Err(e)
  }
  Ok(from_api_json(response))
}

///|
async fn Server::run_realtime_report_tool(
  self : Server,
  args : Map[String, Json],
) -> Result[Json, ToolError] {
  let property = match property_rn(args) {
    Ok(p) => p
    Err(e) => return tool_error(e)
  }
  let dimensions = match named_items(args, "dimensions") {
    Ok(v) => v
    Err(e) => return tool_error(e)
  }
  let metrics = match named_items(args, "metrics") {
    Ok(v) => v
    Err(e) => return tool_error(e)
  }
  let entries : Array[(String, Json)] = [
    ("dimensions", dimensions),
    ("metrics", metrics),
  ]
  if arg_bool(args, "return_property_quota") {
    entries.push(("returnPropertyQuota", Json::boolean(true)))
  }
  push_optional_object_arg(entries, args, "dimension_filter", "dimensionFilter")
  push_optional_object_arg(entries, args, "metric_filter", "metricFilter")
  match push_optional_object_list_arg(entries, args, "order_bys", "orderBys") {
    Ok(_) => ()
    Err(e) => return tool_error(e)
  }
  match
    push_optional_object_list_arg(
      entries, args, "minute_ranges", "minuteRanges",
    ) {
    Ok(_) => ()
    Err(e) => return tool_error(e)
  }
  match arg_number_string(args, "limit") {
    Some(s) if s != "" && s != "0" => entries.push(("limit", Json::string(s)))
    _ => ()
  }
  match arg_number_string(args, "offset") {
    Some(s) if s != "" && s != "0" => entries.push(("offset", Json::string(s)))
    _ => ()
  }
  let body = json_object(entries)
  let response = match
    self.api_request(
      "POST",
      data_v1beta_url + "/" + property + ":runRealtimeReport",
      Some(body),
    ) {
    Ok(r) => r
    Err(e) => return Err(e)
  }
  Ok(from_api_json(response))
}

///|
async fn Server::run_funnel_report_tool(
  self : Server,
  args : Map[String, Json],
) -> Result[Json, ToolError] {
  let property = match property_rn(args) {
    Ok(p) => p
    Err(e) => return tool_error(e)
  }
  let raw_steps = match required_object_list(args, "funnel_steps") {
    Ok(v) => v
    Err(e) => return tool_error(e)
  }
  if raw_steps.is_empty() {
    return tool_error("funnel_steps must contain at least one step")
  }
  let steps : Array[Json] = []
  for i, raw_step in raw_steps {
    let step_map = match raw_step {
      Json::Object(m) => m
      _ => return tool_error("Step \{i + 1} must be a dictionary")
    }
    let step_name = match step_map.get("name") {
      Some(Json::String(s)) => s
      _ => "Step \{i + 1}"
    }
    let filter_expr = match step_map.get("filter_expression") {
      Some(fe) => to_api_json(fe)
      None =>
        match step_map.get("event") {
          Some(ev) =>
            json_object([
              ("funnelEventFilter", json_object([("eventName", ev)])),
            ])
          None =>
            return tool_error(
              "Step \{i + 1} must contain either 'filter_expression' or 'event' key",
            )
        }
    }
    steps.push(
      json_object([
        ("name", Json::string(step_name)),
        ("filterExpression", filter_expr),
      ]),
    )
  }
  let date_ranges = match optional_object_list(args, "date_ranges") {
    Ok(Some(a)) => converted_array(a)
    Ok(None) => Json::array([])
    Err(e) => return tool_error(e)
  }
  let entries : Array[(String, Json)] = [
    ("funnel", json_object([("steps", Json::array(steps))])),
    ("dateRanges", date_ranges),
  ]
  if arg_bool(args, "return_property_quota") {
    entries.push(("returnPropertyQuota", Json::boolean(true)))
  }
  match args.get("funnel_breakdown") {
    Some(Json::Object(m)) =>
      match m.get("breakdown_dimension") {
        Some(dim) =>
          entries.push(
            (
              "funnelBreakdown",
              json_object([("breakdownDimension", json_object([("name", dim)]))]),
            ),
          )
        None => ()
      }
    _ => ()
  }
  match args.get("funnel_next_action") {
    Some(Json::Object(m)) =>
      match m.get("next_action_dimension") {
        Some(dim) => {
          let na_entries : Array[(String, Json)] = [
            ("nextActionDimension", json_object([("name", dim)])),
          ]
          match m.get("limit") {
            Some(limit) =>
              na_entries.push(
                ("limit", Json::string(json_scalar_to_string(limit))),
              )
            None => ()
          }
          entries.push(("funnelNextAction", json_object(na_entries)))
        }
        None => ()
      }
    _ => ()
  }
  match optional_object_list(args, "segments") {
    Ok(Some(a)) if !a.is_empty() =>
      entries.push(("segments", converted_array(a)))
    Ok(_) => ()
    Err(e) => return tool_error(e)
  }
  let body = json_object(entries)
  let response = match
    self.api_request(
      "POST",
      data_v1alpha_url + "/" + property + ":runFunnelReport",
      Some(body),
    ) {
    Ok(r) => r
    Err(e) => return Err(e)
  }
  Ok(from_api_json(response))
}

///|
async fn Server::get_custom_dimensions_and_metrics_tool(
  self : Server,
  args : Map[String, Json],
) -> Result[Json, ToolError] {
  let property = match property_rn(args) {
    Ok(p) => p
    Err(e) => return tool_error(e)
  }
  let metadata = match
    self.api_request(
      "GET",
      data_v1beta_url + "/" + property + "/metadata",
      None,
    ) {
    Ok(r) => r
    Err(e) => return Err(e)
  }
  let custom_dimensions : Array[Json] = []
  let custom_metrics : Array[Json] = []
  match object_get(metadata, "dimensions") {
    Some(Json::Array(a)) =>
      for d in a {
        if is_truthy_custom_definition(d) {
          custom_dimensions.push(from_api_json(d))
        }
      }
    _ => ()
  }
  match object_get(metadata, "metrics") {
    Some(Json::Array(a)) =>
      for m in a {
        if is_truthy_custom_definition(m) {
          custom_metrics.push(from_api_json(m))
        }
      }
    _ => ()
  }
  Ok(
    json_object([
      ("custom_dimensions", Json::array(custom_dimensions)),
      ("custom_metrics", Json::array(custom_metrics)),
    ]),
  )
}

///|
fn is_truthy_custom_definition(json : Json) -> Bool {
  match object_get(json, "customDefinition") {
    Some(Json::True) => true
    Some(Json::String(s)) => s == "true"
    _ => false
  }
}

///|
async fn Server::create_property_annotation_tool(
  self : Server,
  args : Map[String, Json],
) -> Result[Json, ToolError] {
  let property = match property_rn(args) {
    Ok(p) => p
    Err(e) => return tool_error(e)
  }
  let title = match require_string(args, "title") {
    Ok(v) => v
    Err(e) => return tool_error(e)
  }
  let stripped_title = title.trim().to_owned()
  if stripped_title.is_empty() {
    return tool_error("title must be a non-empty string.")
  }
  if stripped_title.char_length() > 60 {
    return tool_error(
      "title must be at most 60 characters (got \{stripped_title.char_length()}).",
    )
  }
  let description = match args.get("description") {
    None | Some(Json::Null) => None
    Some(Json::String(s)) => Some(s)
    Some(other) => Some(json_scalar_to_string(other))
  }
  match description {
    Some(d) if d.char_length() > 150 =>
      return tool_error(
        "description must be at most 150 characters (got \{d.char_length()}).",
      )
    _ => ()
  }
  let color = match args.get("color") {
    None | Some(Json::Null) => "BLUE"
    Some(Json::String(s)) => s.trim().to_owned().to_upper()
    Some(other) => json_scalar_to_string(other).trim().to_owned().to_upper()
  }
  let valid_colors = ["PURPLE", "BROWN", "BLUE", "GREEN", "RED", "CYAN"]
  let mut color_ok = false
  for c in valid_colors {
    if c == color {
      color_ok = true
    }
  }
  if !color_ok {
    return tool_error(
      "Invalid color '\{color}'. Valid colors are: PURPLE, BROWN, BLUE, GREEN, RED, CYAN.",
    )
  }
  let start_date_raw = match require_string(args, "start_date") {
    Ok(v) => v
    Err(e) => return tool_error(e)
  }
  let start_date = match parse_iso_date(start_date_raw) {
    Ok(d) => d
    Err(e) => return tool_error(e)
  }
  let entries : Array[(String, Json)] = [
    ("title", Json::string(stripped_title)),
    ("color", Json::string(color)),
  ]
  match description {
    Some(d) => entries.push(("description", Json::string(d)))
    None => ()
  }
  let end_date_raw = arg_opt_string(args, "end_date")
  match end_date_raw {
    Some(raw) if !raw.trim().to_owned().is_empty() => {
      let end_date = match parse_iso_date(raw) {
        Ok(d) => d
        Err(e) => return tool_error(e)
      }
      if compare_dates(end_date, start_date) < 0 {
        return tool_error(
          "end_date (\{raw}) must be greater than or equal to start_date (\{start_date_raw}).",
        )
      }
      entries.push(
        (
          "annotationDateRange",
          json_object([
            ("startDate", start_date.to_json()),
            ("endDate", end_date.to_json()),
          ]),
        ),
      )
    }
    _ => entries.push(("annotationDate", start_date.to_json()))
  }
  let body = json_object(entries)
  let response = match
    self.api_request(
      "POST",
      admin_v1alpha_url + "/" + property + "/reportingDataAnnotations",
      Some(body),
    ) {
    Ok(r) => r
    Err(e) => return Err(e)
  }
  Ok(from_api_json(response))
}

///|
async fn Server::create_custom_dimension_tool(
  self : Server,
  args : Map[String, Json],
) -> Result[Json, ToolError] {
  let property = match property_rn(args) {
    Ok(p) => p
    Err(e) => return tool_error(e)
  }
  let parameter_name = match require_string(args, "parameter_name") {
    Ok(v) => v
    Err(e) => return tool_error(e)
  }
  let raw_scope = match args.get("scope") {
    None | Some(Json::Null) => "EVENT"
    Some(Json::String(s)) => s.trim().to_owned().to_upper()
    Some(other) => json_scalar_to_string(other).trim().to_owned().to_upper()
  }
  let normalized_scope = raw_scope
  let mut scope_ok = false
  for s in ["EVENT", "USER", "ITEM"] {
    if s == normalized_scope {
      scope_ok = true
    }
  }
  if !scope_ok {
    return tool_error(
      "Invalid scope '\{normalized_scope}'. Valid scopes are: EVENT, USER, ITEM.",
    )
  }
  let max_len = if normalized_scope == "USER" { 24 } else { 40 }
  if !is_valid_name(parameter_name, max_len) {
    return tool_error(
      "parameter_name must be letters, digits and underscores, start with a letter and be at most \{max_len} characters.",
    )
  }
  let display_name = match args.get("display_name") {
    None | Some(Json::Null) => parameter_name
    Some(Json::String(s)) =>
      if s.trim().to_owned().is_empty() {
        return tool_error("display_name must be a non-empty string.")
      } else {
        s
      }
    Some(other) => json_scalar_to_string(other)
  }
  if display_name.char_length() > 82 {
    return tool_error(
      "display_name must be at most 82 characters (got \{display_name.char_length()}).",
    )
  }
  let description = match args.get("description") {
    None | Some(Json::Null) => None
    Some(Json::String(s)) => Some(s)
    Some(other) => Some(json_scalar_to_string(other))
  }
  match description {
    Some(d) if d.char_length() > 150 =>
      return tool_error(
        "description must be at most 150 characters (got \{d.char_length()}).",
      )
    _ => ()
  }
  let disallow_ads_personalization = arg_bool(
    args, "disallow_ads_personalization",
  )
  if disallow_ads_personalization && normalized_scope != "USER" {
    return tool_error(
      "disallow_ads_personalization is only valid for USER scope.",
    )
  }
  let entries : Array[(String, Json)] = [
    ("parameterName", Json::string(parameter_name)),
    ("displayName", Json::string(display_name)),
    ("scope", Json::string(normalized_scope)),
  ]
  match description {
    Some(d) => entries.push(("description", Json::string(d)))
    None => ()
  }
  if disallow_ads_personalization {
    entries.push(("disallowAdsPersonalization", Json::boolean(true)))
  }
  let body = json_object(entries)
  let response = match
    self.api_request(
      "POST",
      admin_v1beta_url + "/" + property + "/customDimensions",
      Some(body),
    ) {
    Ok(r) => r
    Err(e) => return Err(e)
  }
  Ok(from_api_json(response))
}

///|
async fn Server::create_key_event_tool(
  self : Server,
  args : Map[String, Json],
) -> Result[Json, ToolError] {
  let property = match property_rn(args) {
    Ok(p) => p
    Err(e) => return tool_error(e)
  }
  let event_name = match require_string(args, "event_name") {
    Ok(v) => v
    Err(e) => return tool_error(e)
  }
  if !is_valid_name(event_name, 40) {
    return tool_error(
      "event_name must be letters, digits and underscores, start with a letter and be at most 40 characters.",
    )
  }
  let counting_method = match args.get("counting_method") {
    None | Some(Json::Null) => "ONCE_PER_EVENT"
    Some(Json::String(s)) => s.trim().to_owned().to_upper()
    Some(other) => json_scalar_to_string(other).trim().to_owned().to_upper()
  }
  let mut method_ok = false
  for m in ["ONCE_PER_EVENT", "ONCE_PER_SESSION"] {
    if m == counting_method {
      method_ok = true
    }
  }
  if !method_ok {
    return tool_error(
      "Invalid counting_method '\{counting_method}'. Valid counting methods are: ONCE_PER_EVENT, ONCE_PER_SESSION.",
    )
  }
  let default_value = match args.get("default_value") {
    None | Some(Json::Null) => None
    Some(Json::Number(_, ..) as v) => Some(v)
    Some(_) => return tool_error("default_value must be a number.")
  }
  let currency_code = match arg_opt_string(args, "default_currency_code") {
    Some(s) if !s.is_empty() => Some(s)
    _ => None
  }
  let has_value = default_value is Some(_)
  let has_currency = currency_code is Some(_)
  if has_value != has_currency {
    return tool_error(
      "default_value and default_currency_code must be given together.",
    )
  }
  let entries : Array[(String, Json)] = [
    ("eventName", Json::string(event_name)),
    ("countingMethod", Json::string(counting_method)),
  ]
  match (default_value, currency_code) {
    (Some(v), Some(c)) =>
      entries.push(
        (
          "defaultValue",
          json_object([("numericValue", v), ("currencyCode", Json::string(c))]),
        ),
      )
    _ => ()
  }
  let body = json_object(entries)
  let response = match
    self.api_request(
      "POST",
      admin_v1beta_url + "/" + property + "/keyEvents",
      Some(body),
    ) {
    Ok(r) => r
    Err(e) => return Err(e)
  }
  Ok(from_api_json(response))
}

///|
async fn Server::execute_tool(
  self : Server,
  name : String,
  args : Map[String, Json],
) -> Result[Json, ToolError] {
  match name {
    "get_account_summaries" =>
      self.list_pages(admin_v1beta_url + "/accountSummaries")
    "list_google_ads_links" => {
      let property = match property_rn(args) {
        Ok(p) => p
        Err(e) => return tool_error(e)
      }
      self.list_pages(admin_v1beta_url + "/" + property + "/googleAdsLinks")
    }
    "get_property_details" => {
      let property = match property_rn(args) {
        Ok(p) => p
        Err(e) => return tool_error(e)
      }
      let response = match
        self.api_request("GET", admin_v1beta_url + "/" + property, None) {
        Ok(r) => r
        Err(e) => return Err(e)
      }
      Ok(from_api_json(response))
    }
    "list_property_annotations" => {
      let property = match property_rn(args) {
        Ok(p) => p
        Err(e) => return tool_error(e)
      }
      self.list_pages(
        admin_v1alpha_url + "/" + property + "/reportingDataAnnotations",
      )
    }
    "list_key_events" => {
      let property = match property_rn(args) {
        Ok(p) => p
        Err(e) => return tool_error(e)
      }
      self.list_pages(admin_v1beta_url + "/" + property + "/keyEvents")
    }
    "get_custom_dimensions_and_metrics" =>
      self.get_custom_dimensions_and_metrics_tool(args)
    "run_report" => self.run_report_tool(args)
    "run_realtime_report" => self.run_realtime_report_tool(args)
    "run_funnel_report" => self.run_funnel_report_tool(args)
    "run_conversions_report" => self.run_conversions_report_tool(args)
    "create_property_annotation" => self.create_property_annotation_tool(args)
    "create_custom_dimension" => self.create_custom_dimension_tool(args)
    "create_key_event" => self.create_key_event_tool(args)
    _ => tool_error("Tool '\{name}' not implemented by this server.")
  }
}
