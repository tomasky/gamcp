// Whitebox tests for validation and JSON helpers.

///|
test "property resource names" {
  assert_eq(
    property_rn_from_value(Json::string("12345")),
    Ok("properties/12345"),
  )
  assert_eq(
    property_rn_from_value(Json::number(12345.0)),
    Ok("properties/12345"),
  )
  assert_eq(
    property_rn_from_value(Json::string("properties/777")),
    Ok("properties/777"),
  )
  assert_true(property_rn_from_value(Json::string("abc")) is Err(_))
  assert_true(property_rn_from_value(Json::string("properties/abc")) is Err(_))
}

///|
test "snake and camel key conversion" {
  assert_eq(snake_to_camel_key("start_date"), "startDate")
  assert_eq(snake_to_camel_key("field_name"), "fieldName")
  assert_eq(snake_to_camel_key("funnel_field_filter"), "funnelFieldFilter")
  assert_eq(snake_to_camel_key("name"), "name")
  assert_eq(camel_to_snake_key("startDate"), "start_date")
  assert_eq(camel_to_snake_key("customDefinition"), "custom_definition")
  assert_eq(
    camel_to_snake_key("returnOnAdSpendByConversionDate"),
    "return_on_ad_spend_by_conversion_date",
  )
}

///|
test "ISO date parsing" {
  match parse_iso_date("2026-10-21") {
    Ok(d) => {
      assert_eq(d.year, 2026)
      assert_eq(d.month, 10)
      assert_eq(d.day, 21)
    }
    Err(_) => assert_true(false)
  }
  assert_true(parse_iso_date("2024-02-29") is Ok(_))
  assert_true(parse_iso_date("2026-02-29") is Err(_))
  assert_true(parse_iso_date("2026-13-01") is Err(_))
  assert_true(parse_iso_date("2026/10/21") is Err(_))
  assert_true(parse_iso_date("") is Err(_))
}

///|
test "name validation" {
  assert_true(is_valid_name("plan_tier", 40))
  assert_true(is_valid_name("a1", 40))
  assert_false(is_valid_name("1abc", 40))
  assert_false(is_valid_name("plan-tier", 40))
  assert_false(is_valid_name("", 40))
  assert_false(is_valid_name("abcdefghijk", 10))
}

///|
test "property resource names reject malformed paths" {
  assert_true(
    property_rn_from_value(Json::string("properties/foo/123")) is Err(_),
  )
  assert_true(property_rn_from_value(Json::string("properties//123")) is Err(_))
  assert_true(property_rn_from_value(Json::string("properties/")) is Err(_))
  assert_eq(
    property_rn_from_value(Json::string(" properties/456 ")),
    Ok("properties/456"),
  )
}

///|
test "url encoding handles UTF-8 bytes" {
  assert_eq(url_encode("a b"), "a%20b")
  assert_eq(url_encode("中文"), "%E4%B8%AD%E6%96%87")
  assert_eq(url_encode("é"), "%C3%A9")
  assert_eq(url_encode("a-_.~"), "a-_.~")
}
