// Helpers for working with MoonBit core JSON values.

///|
pub fn json_object(entries : Array[(String, Json)]) -> Json {
  let m : Map[String, Json] = Map([])
  for entry in entries {
    match entry.1 {
      Json::Null => ()
      _ => m.set(entry.0, entry.1)
    }
  }
  Json::object(m)
}

///|
pub fn json_string_array(values : Array[String]) -> Json {
  let out : Array[Json] = []
  for v in values {
    out.push(Json::string(v))
  }
  Json::array(out)
}

///|
pub fn json_array(values : Array[Json]) -> Json {
  Json::array(values)
}

///|
pub fn object_get(json : Json, key : String) -> Json? {
  match json {
    Json::Object(m) => m.get(key)
    _ => None
  }
}

///|
pub fn object_get_string(json : Json, key : String) -> String? {
  match object_get(json, key) {
    Some(Json::String(s)) => Some(s)
    _ => None
  }
}

///|
pub fn object_get_array(json : Json, key : String) -> Array[Json]? {
  match object_get(json, key) {
    Some(Json::Array(a)) => Some(a)
    _ => None
  }
}

///|
pub fn object_get_object(json : Json, key : String) -> Map[String, Json]? {
  match object_get(json, key) {
    Some(Json::Object(o)) => Some(o)
    _ => None
  }
}

///|
pub fn is_null_json(json : Json?) -> Bool {
  match json {
    Some(Json::Null) | None => true
    _ => false
  }
}

///|
pub fn is_empty_json(json : Json?) -> Bool {
  match json {
    None | Some(Json::Null) => true
    Some(Json::Object(m)) => m.is_empty()
    Some(Json::Array(a)) => a.is_empty()
    Some(Json::String(s)) => s.is_empty()
    _ => false
  }
}

///|
pub fn deep_transform_keys(json : Json, f : (String) -> String) -> Json {
  match json {
    Json::Object(m) => {
      let out : Map[String, Json] = Map([])
      for k, v in m {
        out.set(f(k), deep_transform_keys(v, f))
      }
      Json::object(out)
    }
    Json::Array(a) => {
      let out : Array[Json] = []
      for item in a {
        out.push(deep_transform_keys(item, f))
      }
      Json::array(out)
    }
    other => other
  }
}

///|
pub fn strip_nulls(json : Json) -> Json {
  match json {
    Json::Object(m) => {
      let out : Map[String, Json] = Map([])
      for k, v in m {
        match v {
          Json::Null => ()
          _ => out.set(k, strip_nulls(v))
        }
      }
      Json::object(out)
    }
    Json::Array(a) => {
      let out : Array[Json] = []
      for item in a {
        out.push(strip_nulls(item))
      }
      Json::array(out)
    }
    other => other
  }
}

///|
/// Converts snake_case JSON object keys to camelCase. Other keys are kept.
pub fn snake_to_camel_key(key : String) -> String {
  if !key.contains("_") {
    return key
  }
  let sb = StringBuilder()
  let mut upper_next = false
  for c in key {
    if c == '_' {
      upper_next = true
    } else if upper_next {
      sb.write_char(c.to_ascii_uppercase())
      upper_next = false
    } else {
      sb.write_char(c)
    }
  }
  sb.to_string()
}

///|
/// Converts camelCase JSON object keys to snake_case.
pub fn camel_to_snake_key(key : String) -> String {
  let sb = StringBuilder()
  let mut prev_lower_or_digit = false
  for c in key {
    if c.is_ascii_uppercase() {
      if prev_lower_or_digit {
        sb.write_char('_')
      }
      sb.write_char(c.to_ascii_lowercase())
    } else {
      sb.write_char(c)
    }
    prev_lower_or_digit = c.is_ascii_lowercase() || c.is_ascii_digit()
  }
  sb.to_string()
}

///|
/// Converts request arguments (snake_case keys) to Google REST API JSON.
pub fn to_api_json(json : Json) -> Json {
  strip_nulls(deep_transform_keys(json, snake_to_camel_key))
}

///|
/// Converts a Google REST API JSON response to the proto dict shape.
pub fn from_api_json(json : Json) -> Json {
  deep_transform_keys(json, camel_to_snake_key)
}

///|
pub fn url_encode(value : String) -> String {
  let sb = StringBuilder()
  let hex : Array[Char] = [
    '0', '1', '2', '3', '4', '5', '6', '7', '8', '9', 'A', 'B', 'C', 'D', 'E', 'F',
  ]
  for b in @utf8.encode(value) {
    let code = b.to_int()
    let safe = (code >= 48 && code <= 57) ||
      (code >= 65 && code <= 90) ||
      (code >= 97 && code <= 122) ||
      code == 45 ||
      code == 95 ||
      code == 46 ||
      code == 126
    if safe {
      sb.write_char(code.unsafe_to_char())
    } else {
      sb.write_char('%')
      sb.write_char(hex[code / 16])
      sb.write_char(hex[code % 16])
    }
  }
  sb.to_string()
}
