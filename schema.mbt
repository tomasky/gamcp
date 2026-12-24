// MCP tool definitions (names, descriptions, input schemas, annotations).

///|
let read_tool_names_data : Array[String] = [
  "get_account_summaries", "list_google_ads_links", "get_property_details", "list_property_annotations",
  "list_key_events", "get_custom_dimensions_and_metrics", "run_report", "run_realtime_report",
  "run_funnel_report", "run_conversions_report",
]

///|
pub fn read_tool_names() -> Array[String] {
  read_tool_names_data
}

///|
let write_tool_names_data : Array[String] = [
  "create_property_annotation", "create_custom_dimension", "create_key_event",
]

///|
pub fn write_tool_names() -> Array[String] {
  write_tool_names_data
}

///|
fn prop_property_id() -> Json {
  json_object([
    (
      "anyOf",
      Json::array([
        json_object([("type", Json::string("integer"))]),
        json_object([("type", Json::string("string"))]),
      ]),
    ),
    ("title", Json::string("Property Id")),
  ])
}

///|
fn prop_string(title : String) -> Json {
  json_object([("type", Json::string("string")), ("title", Json::string(title))])
}

///|
fn prop_integer(title : String) -> Json {
  json_object([
    ("type", Json::string("integer")),
    ("title", Json::string(title)),
  ])
}

///|
fn prop_number(title : String) -> Json {
  json_object([("type", Json::string("number")), ("title", Json::string(title))])
}

///|
fn prop_boolean(title : String) -> Json {
  json_object([
    ("type", Json::string("boolean")),
    ("title", Json::string(title)),
    ("default", Json::boolean(false)),
  ])
}

///|
fn prop_object(title : String) -> Json {
  json_object([
    ("type", Json::string("object")),
    ("additionalProperties", Json::boolean(true)),
    ("title", Json::string(title)),
  ])
}

///|
fn prop_string_array(title : String) -> Json {
  json_object([
    ("type", Json::string("array")),
    ("items", json_object([("type", Json::string("string"))])),
    ("title", Json::string(title)),
  ])
}

///|
fn prop_object_array(title : String) -> Json {
  json_object([
    ("type", Json::string("array")),
    (
      "items",
      json_object([
        ("type", Json::string("object")),
        ("additionalProperties", Json::boolean(true)),
      ]),
    ),
    ("title", Json::string(title)),
  ])
}

///|
fn tool_json(
  name : String,
  description : String,
  properties : Array[(String, Json)],
  required : Array[String],
  read_only : Bool,
) -> Json {
  let props : Map[String, Json] = Map([])
  for entry in properties {
    props.set(entry.0, entry.1)
  }
  let schema = json_object([
    ("type", Json::string("object")),
    ("properties", Json::object(props)),
    ("required", json_string_array(required)),
    ("additionalProperties", Json::boolean(false)),
  ])
  let annotations = if read_only {
    json_object([
      ("readOnlyHint", Json::boolean(true)),
      ("destructiveHint", Json::boolean(false)),
      ("openWorldHint", Json::boolean(true)),
    ])
  } else {
    json_object([
      ("readOnlyHint", Json::boolean(false)),
      ("destructiveHint", Json::boolean(false)),
      ("idempotentHint", Json::boolean(false)),
      ("openWorldHint", Json::boolean(true)),
    ])
  }
  json_object([
    ("name", Json::string(name)),
    ("description", Json::string(description)),
    ("inputSchema", schema),
    ("annotations", annotations),
  ])
}

///|
fn report_properties() -> Array[(String, Json)] {
  [
    ("property_id", prop_property_id()),
    ("date_ranges", prop_object_array("Date Ranges")),
    ("dimensions", prop_string_array("Dimensions")),
    ("metrics", prop_string_array("Metrics")),
    ("dimension_filter", prop_object("Dimension Filter")),
    ("metric_filter", prop_object("Metric Filter")),
    ("order_bys", prop_object_array("Order Bys")),
    ("limit", prop_integer("Limit")),
    ("offset", prop_integer("Offset")),
    ("currency_code", prop_string("Currency Code")),
    ("return_property_quota", prop_boolean("Return Property Quota")),
  ]
}

///|
pub fn read_only_tools() -> Array[Json] {
  [
    tool_json(
      "get_account_summaries",
      doc_get_account_summaries(),
      [],
      [],
      true,
    ),
    tool_json(
      "list_google_ads_links",
      doc_list_google_ads_links(),
      [("property_id", prop_property_id())],
      ["property_id"],
      true,
    ),
    tool_json(
      "get_property_details",
      doc_get_property_details(),
      [("property_id", prop_property_id())],
      ["property_id"],
      true,
    ),
    tool_json(
      "list_property_annotations",
      doc_list_property_annotations(),
      [("property_id", prop_property_id())],
      ["property_id"],
      true,
    ),
    tool_json(
      "list_key_events",
      doc_list_key_events(),
      [("property_id", prop_property_id())],
      ["property_id"],
      true,
    ),
    tool_json(
      "get_custom_dimensions_and_metrics",
      doc_get_custom_dimensions_and_metrics(),
      [("property_id", prop_property_id())],
      ["property_id"],
      true,
    ),
    tool_json(
      "run_report",
      desc_run_report(),
      report_properties(),
      ["property_id", "date_ranges", "dimensions", "metrics"],
      true,
    ),
    tool_json(
      "run_realtime_report",
      desc_run_realtime_report(),
      [
        ("property_id", prop_property_id()),
        ("dimensions", prop_string_array("Dimensions")),
        ("metrics", prop_string_array("Metrics")),
        ("dimension_filter", prop_object("Dimension Filter")),
        ("metric_filter", prop_object("Metric Filter")),
        ("order_bys", prop_object_array("Order Bys")),
        ("limit", prop_integer("Limit")),
        ("offset", prop_integer("Offset")),
        ("return_property_quota", prop_boolean("Return Property Quota")),
        ("minute_ranges", prop_object_array("Minute Ranges")),
      ],
      ["property_id", "dimensions", "metrics"],
      true,
    ),
    tool_json(
      "run_funnel_report",
      desc_run_funnel_report(),
      [
        ("property_id", prop_property_id()),
        ("funnel_steps", prop_object_array("Funnel Steps")),
        ("date_ranges", prop_object_array("Date Ranges")),
        ("funnel_breakdown", prop_object("Funnel Breakdown")),
        ("funnel_next_action", prop_object("Funnel Next Action")),
        ("segments", prop_object_array("Segments")),
        ("return_property_quota", prop_boolean("Return Property Quota")),
      ],
      ["property_id", "funnel_steps"],
      true,
    ),
    tool_json(
      "run_conversions_report",
      desc_run_conversions_report(),
      [
        ("property_id", prop_property_id()),
        ("date_ranges", prop_object_array("Date Ranges")),
        ("dimensions", prop_string_array("Dimensions")),
        ("metrics", prop_string_array("Metrics")),
        ("conversion_spec", prop_object("Conversion Spec")),
        ("dimension_filter", prop_object("Dimension Filter")),
        ("metric_filter", prop_object("Metric Filter")),
        ("order_bys", prop_object_array("Order Bys")),
        ("limit", prop_integer("Limit")),
        ("offset", prop_integer("Offset")),
        ("currency_code", prop_string("Currency Code")),
        ("return_property_quota", prop_boolean("Return Property Quota")),
      ],
      ["property_id", "date_ranges", "dimensions", "metrics", "conversion_spec"],
      true,
    ),
  ]
}

///|
pub fn write_tools() -> Array[Json] {
  [
    tool_json(
      "create_property_annotation",
      doc_create_property_annotation(),
      [
        ("property_id", prop_property_id()),
        ("title", prop_string("Title")),
        ("start_date", prop_string("Start Date")),
        ("color", prop_string("Color")),
        ("description", prop_string("Description")),
        ("end_date", prop_string("End Date")),
      ],
      ["property_id", "title", "start_date"],
      false,
    ),
    tool_json(
      "create_custom_dimension",
      doc_create_custom_dimension(),
      [
        ("property_id", prop_property_id()),
        ("parameter_name", prop_string("Parameter Name")),
        ("display_name", prop_string("Display Name")),
        ("scope", prop_string("Scope")),
        ("description", prop_string("Description")),
        (
          "disallow_ads_personalization",
          prop_boolean("Disallow Ads Personalization"),
        ),
      ],
      ["property_id", "parameter_name"],
      false,
    ),
    tool_json(
      "create_key_event",
      doc_create_key_event(),
      [
        ("property_id", prop_property_id()),
        ("event_name", prop_string("Event Name")),
        ("counting_method", prop_string("Counting Method")),
        ("default_value", prop_number("Default Value")),
        ("default_currency_code", prop_string("Default Currency Code")),
      ],
      ["property_id", "event_name"],
      false,
    ),
  ]
}

///|
pub fn Server::tools_json(self : Server) -> Json {
  match self.tools_cache {
    Some(tools) => tools
    None => {
      let tools = read_only_tools()
      if self.allow_write() {
        for t in write_tools() {
          tools.push(t)
        }
      }
      let json = json_array(tools)
      self.tools_cache = Some(json)
      json
    }
  }
}
