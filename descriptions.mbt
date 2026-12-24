// Tool descriptions and argument hints, ported from the Python server.

///|
pub fn hint_date_ranges() -> String {
  let text =
    #|Example date_range arguments:
    #|      1. A single date range:
    #|
    #|        [ {"start_date":"2025-01-01","end_date":"2025-01-31","name":"Jan2025"} ]
    #|
    #|      2. A relative date range using 'yesterday' and 'today':
    #|        [ {"start_date":"yesterday","end_date":"today","name":"YesterdayAndToday"} ]
    #|
    #|      3. A relative date range using 'NdaysAgo' and 'today':
    #|        [ {"start_date":"30daysAgo","end_date":"yesterday","name":"Previous30Days"}]
    #|
    #|      4. Multiple date ranges:
    #|        [ {"start_date":"2025-01-01","end_date":"2025-01-31","name":"Jan2025"}, {"start_date":"2025-02-01","end_date":"2025-02-28","name":"Feb2025"} ]
    #|    
  text
}

///|
pub fn hint_minute_ranges() -> String {
  let text =
    #|Example minute_ranges arguments:
    #|      1. The last 5 minutes:
    #|        [ {"start_minutes_ago":4,"name":"Last5Minutes"} ]
    #|
    #|      2. The last 5 minutes compared with the last 30 minutes:
    #|        [ {"start_minutes_ago":4,"name":"Last5Minutes"}, {"start_minutes_ago":29,"name":"Last30Minutes"} ]
    #|
    #|      3. A window that ends before now (15 to 29 minutes ago):
    #|        [ {"start_minutes_ago":29,"end_minutes_ago":15,"name":"Earlier15Minutes"} ]
    #|
    #|      Notes:
    #|        - At most 2 minute ranges are allowed.
    #|        - `start_minutes_ago` can be at most 29 for standard properties.
    #|        - Each range counts unique users within that window, so use a minute
    #|          range instead of summing rows of the `minutesAgo` dimension.
    #|        - When 2 ranges are given, the response includes a `dateRange`
    #|          dimension with each range's `name`.
    #|        - Omit `minute_ranges` to report on the last 30 minutes.
  text
}

///|
pub fn hint_funnel_steps() -> String {
  let text =
    #|Example funnel_steps configurations:
    #|
    #|    1. Simple event-based step (first open/visit):
    #|        {"name":"First open/visit","filter_expression":{"or_group":{"expressions":[{"funnel_event_filter":{"event_name":"first_open"}},{"funnel_event_filter":{"event_name":"first_visit"}}]}}}
    #|
    #|    2. Field filter for organic traffic:
    #|        {"name":"Organic visitors","filter_expression":{"funnel_field_filter":{"field_name":"firstUserMedium","string_filter":{"match_type":"CONTAINS","value":"organic"}}}}
    #|
    #|    3. Simple event filter:
    #|        {"name":"Session start","filter_expression":{"funnel_event_filter":{"event_name":"session_start"}}}
    #|
    #|    4. Multiple events with OR condition:
    #|        {"name":"Screen/Page view","filter_expression":{"or_group":{"expressions":[{"funnel_event_filter":{"event_name":"screen_view"}},{"funnel_event_filter":{"event_name":"page_view"}}]}}}
    #|
    #|    5. Purchase events (multiple event types):
    #|        {"name":"Purchase","filter_expression":{"or_group":{"expressions":[{"funnel_event_filter":{"event_name":"purchase"}},{"funnel_event_filter":{"event_name":"in_app_purchase"}}]}}}
    #|
    #|    6. Event with parameter filter (value > 50):
    #|        {"name":"Add to cart (value > 50)","filter_expression":{"funnel_event_filter":{"event_name":"add_to_cart","funnel_parameter_filter_expression":{"funnel_parameter_filter":{"event_parameter_name":"value","numeric_filter":{"operation":"GREATER_THAN","value":{"double_value":50}}}}}}}
    #|
    #|    7. Complex AND condition (page view + specific path):
    #|        {"name":"Home page view","filter_expression":{"and_group":{"expressions":[{"funnel_event_filter":{"event_name":"page_view"}},{"funnel_field_filter":{"field_name":"pageLocation","string_filter":{"match_type":"CONTAINS","value":"/"}}}]}}}
    #|
    #|
    #|    ## Complete Funnel Example
    #|
    #|    A typical e-commerce funnel with 5 steps:
    #|    [
    #|        {"name":"First open/visit","filter_expression":{"or_group":{"expressions":[{"funnel_event_filter":{"event_name":"first_open"}},{"funnel_event_filter":{"event_name":"first_visit"}}]}}},
    #|        {"name":"Organic visitors","filter_expression":{"funnel_field_filter":{"field_name":"firstUserMedium","string_filter":{"match_type":"CONTAINS","value":"organic"}}}},
    #|        {"name":"Session start","filter_expression":{"funnel_event_filter":{"event_name":"session_start"}}},
    #|        {"name":"Screen/Page view","filter_expression":{"or_group":{"expressions":[{"funnel_event_filter":{"event_name":"screen_view"}},{"funnel_event_filter":{"event_name":"page_view"}}]}}},
    #|        {"name":"Purchase","filter_expression":{"or_group":{"expressions":[{"funnel_event_filter":{"event_name":"purchase"}},{"funnel_event_filter":{"event_name":"in_app_purchase"}}]}}}
    #|    ]
    #|
    #|    
  text
}

///|
let filter_notes : String =
  #|
  #|  Notes:
  #|    The API applies the `dimension_filter` and `metric_filter`
  #|    independently. As a result, some complex combinations of dimension and
  #|    metric filters are not possible in a single report request.
  #|
  #|    For example, you can't create a `dimension_filter` and `metric_filter`
  #|    combination for the following condition:
  #|
  #|    (
  #|      (eventName = "page_view" AND eventCount > 100)
  #|      OR
  #|      (eventName = "join_group" AND eventCount < 50)
  #|    )
  #|
  #|    This isn't possible because there's no way to apply the condition
  #|    "eventCount > 100" only to the data with eventName of "page_view", and
  #|    the condition "eventCount < 50" only to the data with eventName of
  #|    "join_group".
  #|
  #|    More generally, you can't define a `dimension_filter` and `metric_filter`
  #|    for:
  #|
  #|    (
  #|      ((dimension condition D1) AND (metric condition M1))
  #|      OR
  #|      ((dimension condition D2) AND (metric condition M2))
  #|    )
  #|
  #|    If you have complex conditions like this, either:
  #|
  #|    a)  Run a single report that applies a subset of the conditions that
  #|        the API supports as well as the data needed to perform filtering of the
  #|        API response on the client side. For example, for the condition:
  #|        (
  #|          (eventName = "page_view" AND eventCount > 100)
  #|          OR
  #|          (eventName = "join_group" AND eventCount < 50)
  #|        )
  #|        You could run a report that filters only on:
  #|        eventName one of "page_view" or "join_group"
  #|        and include the eventCount metric, then filter the API response on the
  #|        client side to apply the different metric filters for the different
  #|        events.
  #|
  #|    or
  #|
  #|    b)  Run a separate report for each combination of dimension condition and
  #|        metric condition. For the example above, you'd run one report for the
  #|        combination of (D1 AND M1), and another report for the combination of
  #|        (D2 AND M2).
  #|
  #|    Try to run fewer reports (option a) if possible. However, if running
  #|    fewer reports results in excessive quota usage for the API, use option
  #|    b. More information on quota usage is at
  #|    https://developers.google.com/analytics/blog/2023/data-api-quota-management.
  #|

///|
let event_count_gt_10_filter : String =
  #|{"filter":{"field_name":"eventCount","numeric_filter":{"operation":"GREATER_THAN","value":{"int64_value":"10"}}}}

///|
let revenue_between_filter : String =
  #|{"filter":{"field_name":"purchaseRevenue","between_filter":{"from_value":{"double_value":10},"to_value":{"double_value":25}}}}

///|
pub fn hint_metric_filter() -> String {
  let examples = "Example metric_filter arguments:\n" +
    "      1. A simple filter:\n" +
    "        " +
    event_count_gt_10_filter +
    "\n\n" +
    "      2. A NOT filter:\n" +
    "        {\"not_expression\":" +
    event_count_gt_10_filter +
    "}\n\n" +
    "      3. An empty value filter:\n" +
    "        {\"filter\":{\"field_name\":\"purchaseRevenue\",\"empty_filter\":{}}}\n\n" +
    "      4. An AND group filter:\n" +
    "        {\"and_group\":{\"expressions\":[" +
    event_count_gt_10_filter +
    "," +
    revenue_between_filter +
    "]}}\n\n" +
    "      5. An OR group filter:\n" +
    "        {\"or_group\":{\"expressions\":[" +
    event_count_gt_10_filter +
    "," +
    revenue_between_filter +
    "]}}\n\n"
  examples + filter_notes
}

///|
let source_medium_filter : String =
  #|{"filter":{"field_name":"sourceMedium","string_filter":{"match_type":"EXACT","value":"google / cpc"}}}

///|
let event_list_filter : String =
  #|{"filter":{"field_name":"eventName","in_list_filter":{"case_sensitive":true,"values":["first_visit","purchase","add_to_cart"]}}}

///|
pub fn hint_dimension_filter() -> String {
  let examples = "Example dimension_filter arguments:\n" +
    "      1. A simple filter:\n" +
    "        {\"filter\":{\"field_name\":\"eventName\",\"string_filter\":{\"match_type\":\"BEGINS_WITH\",\"value\":\"add\"}}}\n\n" +
    "      2. A NOT filter:\n" +
    "        {\"not_expression\":{\"filter\":{\"field_name\":\"eventName\",\"string_filter\":{\"match_type\":\"BEGINS_WITH\",\"value\":\"add\"}}}}\n\n" +
    "      3. An empty value filter:\n" +
    "        {\"filter\":{\"field_name\":\"source\",\"empty_filter\":{}}}\n\n" +
    "      4. An AND group filter:\n" +
    "        {\"and_group\":{\"expressions\":[" +
    source_medium_filter +
    "," +
    event_list_filter +
    "]}}\n\n" +
    "      5. An OR group filter:\n" +
    "        {\"or_group\":{\"expressions\":[" +
    source_medium_filter +
    "," +
    event_list_filter +
    "]}}\n\n"
  examples + filter_notes
}

///|
let order_by_dim_alphanumeric_ascending : String =
  #|{"dimension":{"dimension_name":"eventName","order_type":"ALPHANUMERIC"}}

///|
let order_by_dim_alphanumeric_descending : String =
  #|{"dimension":{"dimension_name":"campaignName","order_type":"CASE_INSENSITIVE_ALPHANUMERIC"},"desc":true}

///|
let order_by_dim_numeric_ascending : String =
  #|{"dimension":{"dimension_name":"audienceId","order_type":"NUMERIC"}}

///|
let order_by_metric_ascending : String =
  #|{"metric":{"metric_name":"eventCount"}}

///|
let order_by_metric_descending : String =
  #|{"metric":{"metric_name":"eventValue"},"desc":true}

///|
pub fn hint_order_bys() -> String {
  "Example order_bys arguments:\n\n" +
  "    1.  Order by ascending 'eventName':\n" +
  "        [ " +
  order_by_dim_alphanumeric_ascending +
  " ]\n\n" +
  "    2.  Order by descending 'eventName', ignoring case:\n" +
  "        [ " +
  order_by_dim_alphanumeric_descending +
  " ]\n\n" +
  "    3.  Order by ascending 'audienceId':\n" +
  "        [ " +
  order_by_dim_numeric_ascending +
  " ]\n\n" +
  "    4.  Order by descending 'eventCount':\n" +
  "        [ " +
  order_by_metric_descending +
  " ]\n\n" +
  "    5.  Order by ascending 'eventCount':\n" +
  "        [ " +
  order_by_metric_ascending +
  " ]\n\n" +
  "    6.  Combination of dimension and metric order bys:\n" +
  "        [\n" +
  "          " +
  order_by_dim_alphanumeric_ascending +
  ",\n" +
  "          " +
  order_by_metric_descending +
  ",\n" +
  "        ]\n\n" +
  "    7.  Order by multiple dimensions and metrics:\n" +
  "        [\n" +
  "          " +
  order_by_dim_alphanumeric_ascending +
  ",\n" +
  "          " +
  order_by_dim_numeric_ascending +
  ",\n" +
  "          " +
  order_by_metric_descending +
  ",\n" +
  "        ]\n\n" +
  "    The dimensions and metrics in order_bys must also be present in the report\n" +
  "    request's \"dimensions\" and \"metrics\" arguments, respectively.\n\n"
}

///|
pub fn desc_run_report() -> String {
  let doc =
    #|Runs a Google Analytics Data API report.
    #|
    #|    Note that the reference docs at
    #|    https://developers.google.com/analytics/devguides/reporting/data/v1/rest/v1beta
    #|    all use camelCase field names, but field names passed to this method should
    #|    be in snake_case since the tool is using the protocol buffers (protobuf)
    #|    format. The protocol buffers for the Data API are available at
    #|    https://github.com/googleapis/googleapis/tree/master/google/analytics/data/v1beta.
    #|
    #|    Args:
    #|        property_id: The Google Analytics property ID. Accepted formats are:
    #|          - A number
    #|          - A string consisting of 'properties/' followed by a number
    #|        date_ranges: A list of date ranges
    #|          (https://developers.google.com/analytics/devguides/reporting/data/v1/rest/v1beta/DateRange)
    #|          to include in the report.
    #|        dimensions: A list of dimensions to include in the report.
    #|        metrics: A list of metrics to include in the report.
    #|        dimension_filter: A Data API FilterExpression
    #|          (https://developers.google.com/analytics/devguides/reporting/data/v1/rest/v1beta/FilterExpression)
    #|          to apply to the dimensions.  Don't use this for filtering metrics. Use
    #|          metric_filter instead. The `field_name` in a `dimension_filter` must
    #|          be a dimension, as defined in the `get_standard_dimensions` and
    #|          `get_dimensions` tools.
    #|        metric_filter: A Data API FilterExpression
    #|          (https://developers.google.com/analytics/devguides/reporting/data/v1/rest/v1beta/FilterExpression)
    #|          to apply to the metrics.  Don't use this for filtering dimensions. Use
    #|          dimension_filter instead. The `field_name` in a `metric_filter` must
    #|          be a metric, as defined in the `get_standard_metrics` and
    #|          `get_metrics` tools.
    #|        order_bys: A list of Data API OrderBy
    #|          (https://developers.google.com/analytics/devguides/reporting/data/v1/rest/v1beta/OrderBy)
    #|          objects to apply to the dimensions and metrics.
    #|        limit: The maximum number of rows to return in each response. Value must
    #|          be a positive integer <= 250,000. Used to paginate through large
    #|          reports, following the guide at
    #|          https://developers.google.com/analytics/devguides/reporting/data/v1/basics#pagination.
    #|        offset: The row count of the start row. The first row is counted as row
    #|          0. Used to paginate through large
    #|          reports, following the guide at
    #|          https://developers.google.com/analytics/devguides/reporting/data/v1/basics#pagination.
    #|        currency_code: The currency code to use for currency values. Must be in
    #|          ISO4217 format, such as "AED", "USD", "JPY". If the field is empty, the
    #|          report uses the property's default currency.
    #|        return_property_quota: Whether to return property quota in the response.
    #|    
  "\n          " +
  doc +
  "\n          ## Hints for arguments\n\n          Here are some hints that outline the expected format and requirements\n          for arguments.\n\n          ### Hints for `dimensions`\n\n          The `dimensions` list must consist solely of either of the following:\n\n          1.  Standard dimensions defined in the HTML table at\n              https://developers.google.com/analytics/devguides/reporting/data/v1/api-schema#dimensions.\n              These dimensions are available to *every* property.\n          2.  Custom dimensions for the `property_id`. Use the\n              `get_custom_dimensions_and_metrics` tool to retrieve the list of\n              custom dimensions for a property.\n\n          ### Hints for `metrics`\n\n          The `metrics` list must consist solely of either of the following:\n\n          1.  Standard metrics defined in the HTML table at\n              https://developers.google.com/analytics/devguides/reporting/data/v1/api-schema#metrics.\n              These metrics are available to *every* property.\n          2.  Custom metrics for the `property_id`. Use the\n              `get_custom_dimensions_and_metrics` tool to retrieve the list of\n              custom metrics for a property.\n\n          ### Hints for `date_ranges`:\n          " +
  hint_date_ranges() +
  "\n\n          ### Hints for `dimension_filter`:\n          " +
  hint_dimension_filter() +
  "\n\n          ### Hints for `metric_filter`:\n          " +
  hint_metric_filter() +
  "\n\n          ### Hints for `order_bys`:\n          " +
  hint_order_bys() +
  "\n\n          "
}

///|
pub fn desc_run_realtime_report() -> String {
  let doc =
    #|Runs a Google Analytics Data API realtime report.
    #|
    #|    See
    #|    https://developers.google.com/analytics/devguides/reporting/data/v1/realtime-basics
    #|    for more information.
    #|
    #|    Args:
    #|        property_id: The Google Analytics property ID. Accepted formats are:
    #|          - A number
    #|          - A string consisting of 'properties/' followed by a number
    #|        dimensions: A list of dimensions to include in the report. Dimensions must be realtime dimensions.
    #|        metrics: A list of metrics to include in the report. Metrics must be realtime metrics.
    #|        dimension_filter: A Data API FilterExpression
    #|          (https://developers.google.com/analytics/devguides/reporting/data/v1/rest/v1beta/FilterExpression)
    #|          to apply to the dimensions.  Don't use this for filtering metrics. Use
    #|          metric_filter instead. The `field_name` in a `dimension_filter` must
    #|          be a dimension, as defined in the `get_standard_dimensions` and
    #|          `get_dimensions` tools.
    #|          For more information about the expected format of this argument, see
    #|          the `run_report_dimension_filter_hints` tool.
    #|        metric_filter: A Data API FilterExpression
    #|          (https://developers.google.com/analytics/devguides/reporting/data/v1/rest/v1beta/FilterExpression)
    #|          to apply to the metrics.  Don't use this for filtering dimensions. Use
    #|          dimension_filter instead. The `field_name` in a `metric_filter` must
    #|          be a metric, as defined in the `get_standard_metrics` and
    #|          `get_metrics` tools.
    #|          For more information about the expected format of this argument, see
    #|          the `run_report_metric_filter_hints` tool.
    #|        order_bys: A list of Data API OrderBy
    #|          (https://developers.google.com/analytics/devguides/reporting/data/v1/rest/v1beta/OrderBy)
    #|          objects to apply to the dimensions and metrics.
    #|          For more information about the expected format of this argument, see
    #|          the `run_report_order_bys_hints` tool.
    #|        limit: The maximum number of rows to return in each response. Value must
    #|          be a positive integer <= 250,000. Used to paginate through large
    #|          reports, following the guide at
    #|          https://developers.google.com/analytics/devguides/reporting/data/v1/basics#pagination.
    #|        offset: The row count of the start row. The first row is counted as row
    #|          0. Used to paginate through large
    #|          reports, following the guide at
    #|          https://developers.google.com/analytics/devguides/reporting/data/v1/basics#pagination.
    #|        return_property_quota: Whether to return realtime property quota in the response.
    #|        minute_ranges: Optional minute ranges (max 2), e.g.
    #|          [{"name": "last5", "start_minutes_ago": 4, "end_minutes_ago": 0}].
    #|          start_minutes_ago can be at most 29. Omit for the last 30 minutes.
    #|    
  "\n          " +
  doc +
  "\n          ## Hints for arguments\n\n          Here are some hints that outline the expected format and requirements\n          for arguments.\n\n          ### Hints for `dimensions`\n\n          The `dimensions` list must consist solely of either of the following:\n\n          1.  Realtime standard dimensions defined in the HTML table at\n              https://developers.google.com/analytics/devguides/reporting/data/v1/realtime-api-schema#dimensions.\n              These dimensions are available to *every* property.\n          2.  User-scoped custom dimensions for the `property_id`. Use the\n              `get_custom_dimensions_and_metrics` tool to retrieve the list of\n              custom dimensions for a property, and look for the custom\n              dimensions with an `apiName` that begins with \"customUser:\".\n\n          ### Hints for `metrics`\n\n          The `metrics` list must consist solely of the Realtime standard\n          metrics defined in the HTML table at\n          https://developers.google.com/analytics/devguides/reporting/data/v1/realtime-api-schema#metrics.\n          These metrics are available to *every* property.\n\n          Realtime reports can't use custom metrics.\n\n          ### Hints for `date_ranges`:\n          " +
  hint_date_ranges() +
  "\n\n          ### Hints for `minute_ranges`:\n          " +
  hint_minute_ranges() +
  "\n\n          ### Hints for `dimension_filter`:\n          " +
  hint_dimension_filter() +
  "\n\n          ### Hints for `metric_filter`:\n          " +
  hint_metric_filter() +
  "\n\n          ### Hints for `order_bys`:\n          " +
  hint_order_bys() +
  "\n\n          "
}

///|
pub fn desc_run_funnel_report() -> String {
  let doc =
    #|Run a Google Analytics Data API funnel report.
    #|
    #|    See the funnel report guide at
    #|    https://developers.google.com/analytics/devguides/reporting/data/v1/funnels
    #|    for details and examples.
    #|
    #|    Args:
    #|        property_id: The Google Analytics property ID. Accepted formats are:
    #|          - A number
    #|          - A string consisting of 'properties/' followed by a number
    #|        funnel_steps: A list of funnel steps. Each step should be a dictionary
    #|          containing:
    #|          - 'name': (str) Display name for the step
    #|          - 'filter_expression': (Dict) Complete filter expression for the step
    #|          OR for simple event-based steps:
    #|          - 'name': (str) Display name for the step
    #|          - 'event': (str) Event name to filter on
    #|        date_ranges: A list of date ranges
    #|          (https://developers.google.com/analytics/devguides/reporting/data/v1/rest/v1beta/DateRange)
    #|          to include in the report.
    #|        funnel_breakdown: Optional breakdown dimension to segment the funnel.
    #|          This creates separate funnel results for each value of the dimension.
    #|          Example: {"breakdown_dimension": "deviceCategory"}
    #|        funnel_next_action: Optional next action analysis configuration.
    #|          This analyzes what users do after completing or dropping off from
    #|          the funnel.
    #|          Example: {"next_action_dimension": "eventName", "limit": 5}
    #|        segments: Optional list of segments to apply to the funnel.
    #|        return_property_quota: Whether to return current property quota
    #|          information.
    #|
    #|    Returns:
    #|        Dict containing the funnel report response with funnel results
    #|        including:
    #|        - funnel_table: Table showing progression through funnel steps
    #|        - funnel_visualization: Data for visualizing the funnel
    #|        - property_quota: (if requested) Current quota usage information
    #|
    #|    Raises:
    #|        ValueError: If funnel_steps is empty or contains invalid configurations
    #|        Exception: If the API request fails
    #|    
  "\n        " +
  doc +
  "\n        ## Hints for arguments\n\n        Here are some hints that outline the expected format and requirements\n        for arguments.\n\n        ### Hints for `funnel_breakdown`\n\n        The `funnel_breakdown` parameter allows you to segment funnel results by a dimension:\n        ```json\n        {\n            \"breakdown_dimension\": \"deviceCategory\"\n        }\n        ```\n        Common breakdown dimensions include:\n        - `deviceCategory` - Desktop, Mobile, Tablet\n        - `country` - User's country\n        - `operatingSystem` - User's operating system\n        - `browser` - User's browser\n\n        ### Hints for `funnel_next_action`\n\n        The `funnel_next_action` parameter analyzes what users do after completing or dropping off from the funnel:\n        ```json\n        {\n            \"next_action_dimension\": \"eventName\",\n            \"limit\": 5\n        }\n        ```\n        Common next action dimensions include:\n        - `eventName` - Next events users trigger\n        - `pagePath` - Next pages users visit\n\n        ### Hints for `segments`\n\n        The `segments` parameter allows you to segment funnel results by user criteria.\n        Each segment is a dictionary passed directly to `data_v1alpha.Segment()`.\n        See https://developers.google.com/analytics/devguides/reporting/data/v1/funnels#segments\n        for details and examples.\n\n        ### Hints for `date_ranges`:\n        " +
  hint_date_ranges() +
  "\n\n        ### Hints for `funnel_steps`\n        " +
  hint_funnel_steps() +
  "\n\n        "
}

///|
pub fn desc_run_conversions_report() -> String {
  let doc =
    #|Runs a Google Analytics Data API conversions report.
    #|
    #|    USE THIS TOOL INSTEAD OF `run_report` WHEN:
    #|    - You need to report specifically on conversions, ad performance, return on ad spend (ROAS), or attribution.
    #|    - You need to query specific conversion metrics (e.g., advertiserAdCost, returnOnAdSpendByInteractionDate, allConversionsByConversionDate, etc.).
    #|    - You need to apply a specific attribution model (e.g., DATA_DRIVEN or LAST_CLICK) to your data.
    #|    - The user's query explicitly asks about conversions, ad clicks, ad costs, or campaigns related to conversions.
    #|
    #|    See the conversions report guide at
    #|    https://developers.google.com/analytics/devguides/reporting/data/v1/conversions-api-basics
    #|    for details and examples.
    #|
    #|    Args:
    #|        property_id: The Google Analytics property ID. Accepted formats are:
    #|          - A number
    #|          - A string consisting of 'properties/' followed by a number
    #|        date_ranges: A list of date ranges
    #|          (https://developers.google.com/analytics/devguides/reporting/data/v1/rest/v1alpha/DateRange)
    #|          to include in the report.
    #|        dimensions: A list of dimensions to include in the report.
    #|        metrics: A list of metrics to include in the report.
    #|        conversion_spec: The specification for conversions reporting.
    #|          Should include 'conversion_actions' (list of resource names) and
    #|          'attribution_model'.
    #|        dimension_filter: A Data API FilterExpression
    #|          (https://developers.google.com/analytics/devguides/reporting/data/v1/rest/v1alpha/FilterExpression)
    #|          to apply to the dimensions.
    #|        metric_filter: A Data API FilterExpression
    #|          (https://developers.google.com/analytics/devguides/reporting/data/v1/rest/v1alpha/FilterExpression)
    #|          to apply to the metrics.
    #|        order_bys: A list of Data API OrderBy
    #|          (https://developers.google.com/analytics/devguides/reporting/data/v1/rest/v1alpha/OrderBy)
    #|          objects to apply to the dimensions and metrics.
    #|        limit: The maximum number of rows to return in each response. Value must
    #|          be a positive integer <= 250,000.
    #|        offset: The row count of the start row. The first row is counted as row 0.
    #|        currency_code: The currency code to use for currency values.
    #|        return_property_quota: Whether to return property quota in the response.
    #|    
  "\n          " +
  doc +
  "\n          ## Hints for arguments\n\n          Here are some hints that outline the expected format and requirements\n          for arguments.\n\n          ### Hints for `dimensions`\n\n          The `dimensions` list must consist solely of the following allowed standard dimensions:\n          - campaignName\n          - continent\n          - country\n          - defaultChannelGroup\n          - deviceCategory\n          - medium\n          - platform\n          - primaryChannelGroup\n          - source\n          - sourceMedium\n          - sourcePlatform\n          - subcontinent\n\n          ### Hints for `metrics`\n\n          The `metrics` list must consist solely of the following allowed standard metrics:\n          - advertiserAdClicks\n          - advertiserAdCost\n          - advertiserAdCostPerAllConversionsByConversionDate\n          - advertiserAdCostPerAllConversionsByInteractionDate\n          - advertiserAdCostPerClick\n          - advertiserAdImpressions\n          - allConversionsByConversionDate\n          - allConversionsByInteractionDate\n          - returnOnAdSpendByConversionDate\n          - returnOnAdSpendByInteractionDate\n          - totalRevenueByConversionDate\n          - totalRevenueByInteractionDate\n\n          ### Hints for `conversion_spec`\n\n          The `conversion_spec` argument is required for conversions reporting.\n          You can pass an empty list for `conversion_actions` if you want all conversion events.\n          Example:\n          {\n              \"conversion_actions\": [\"conversionActions/12345\"], # Or [] for all actions\n              \"attribution_model\": \"DATA_DRIVEN\"  # Or \"LAST_CLICK\"\n          }\n\n          ### Hints for `date_ranges`:\n          " +
  hint_date_ranges() +
  "\n\n          ### Hints for `dimension_filter`:\n          " +
  hint_dimension_filter() +
  "\n\n          ### Hints for `metric_filter`:\n          " +
  hint_metric_filter() +
  "\n\n          ### Hints for `order_bys`:\n          " +
  hint_order_bys() +
  "\n\n          "
}

///|
pub fn doc_get_account_summaries() -> String {
  let text =
    #|Retrieves information about the user's Google Analytics accounts and properties.
  text
}

///|
pub fn doc_list_google_ads_links() -> String {
  let text =
    #|Returns a list of links to Google Ads accounts for a property.
    #|
    #|    Args:
    #|        property_id: The Google Analytics property ID. Accepted formats are:
    #|          - A number
    #|          - A string consisting of 'properties/' followed by a number
    #|    
  text
}

///|
pub fn doc_get_property_details() -> String {
  let text =
    #|Returns details about a property.
    #|    Args:
    #|        property_id: The Google Analytics property ID. Accepted formats are:
    #|          - A number
    #|          - A string consisting of 'properties/' followed by a number
    #|    
  text
}

///|
pub fn doc_list_property_annotations() -> String {
  let text =
    #|Returns annotations for a property.
    #|
    #|    Annotations are a feature that allows you to leave notes on Google Analytics for specific dates or periods.
    #|    They are typically used to record service releases, marketing campaign launches or changes,
    #|    and rapid traffic increases or decreases due to external factors.
    #|
    #|    Args:
    #|        property_id: The Google Analytics property ID. Accepted formats are:
    #|          - A number
    #|          - A string consisting of 'properties/' followed by a number
    #|    
  text
}

///|
pub fn doc_create_property_annotation() -> String {
  let text =
    #|Creates a reporting data annotation for a property.
    #|
    #|    Annotations allow you to leave notes on Google Analytics for specific dates
    #|    or date ranges to record service releases, GTM container publishes,
    #|    marketing campaign launches, or traffic anomalies.
    #|
    #|    Args:
    #|        property_id: The Google Analytics property ID. Accepted formats are:
    #|          - A number
    #|          - A string consisting of 'properties/' followed by a number
    #|        title: Human-readable title for the annotation (maximum 60 characters).
    #|        start_date: The date (or start date of a range) in YYYY-MM-DD format
    #|          (inclusive, e.g. '2026-10-21').
    #|        color: Color used for displaying the annotation. Valid values are:
    #|          'PURPLE', 'BROWN', 'BLUE', 'GREEN', 'RED', 'CYAN' ('ORANGE' is
    #|          reserved by Google Analytics for system-generated annotations).
    #|          Defaults to 'BLUE'.
    #|        description: Optional description or notes for the annotation (maximum
    #|          150 characters).
    #|        end_date: Optional end date in YYYY-MM-DD format (inclusive) when
    #|          creating a date-range annotation. Must be greater than or equal to
    #|          start_date. If omitted, a single-date annotation is created on
    #|          start_date.
    #|    
  text
}

///|
pub fn doc_list_key_events() -> String {
  let text =
    #|Returns the key events (formerly conversions) defined on a property.
    #|
    #|    Each key event has its event name, counting method, default value, and
    #|    whether it is custom and deletable. Use this for key event definitions;
    #|    use run_conversions_report for key event numbers.
    #|
    #|    Args:
    #|        property_id: The Google Analytics property ID. Accepted formats are:
    #|          - A number
    #|          - A string consisting of 'properties/' followed by a number
    #|    
  text
}

///|
pub fn doc_create_custom_dimension() -> String {
  let text =
    #|Creates a custom dimension on a property.
    #|
    #|    Requires the Editor role on the property.
    #|
    #|    Args:
    #|        property_id: The Google Analytics property ID. Accepted formats are:
    #|          - A number
    #|          - A string consisting of 'properties/' followed by a number
    #|        parameter_name: The event parameter name (EVENT scope), user property
    #|          name (USER scope) or items-array parameter name (ITEM scope). Letters,
    #|          digits and underscores, starting with a letter; at most 40
    #|          characters (24 for USER scope). Immutable after creation. Example:
    #|          plan_tier.
    #|        display_name: The name shown in the Google Analytics UI. Defaults to
    #|          parameter_name. At most 82 characters.
    #|        scope: Valid values are 'EVENT', 'USER' and 'ITEM'. Defaults to
    #|          'EVENT'. Immutable after creation.
    #|        description: Optional description (maximum 150 characters).
    #|        disallow_ads_personalization: Only valid for USER scope.
    #|    
  text
}

///|
pub fn doc_create_key_event() -> String {
  let text =
    #|Marks an event as a key event (formerly conversion) on a property.
    #|
    #|    Requires the Marketer or Editor role on the property.
    #|
    #|    Args:
    #|        property_id: The Google Analytics property ID. Accepted formats are:
    #|          - A number
    #|          - A string consisting of 'properties/' followed by a number
    #|        event_name: The event to mark as a key event, for example
    #|          referral_click. Immutable after creation. The event does not need to
    #|          have been collected yet.
    #|        counting_method: Valid values are 'ONCE_PER_EVENT' and
    #|          'ONCE_PER_SESSION'. Defaults to 'ONCE_PER_EVENT'.
    #|        default_value: Optional value used when the event has no 'value'
    #|          parameter. Must be given together with default_currency_code.
    #|        default_currency_code: ISO 4217 currency code, for example EUR. Must be
    #|          given together with default_value.
    #|    
  text
}

///|
pub fn doc_get_custom_dimensions_and_metrics() -> String {
  let text =
    #|Returns the property's custom dimensions and metrics.
    #|
    #|    Args:
    #|        property_id: The Google Analytics property ID. Accepted formats are:
    #|          - A number
    #|          - A string consisting of 'properties/' followed by a number
    #|    
  text
}
