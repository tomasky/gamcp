// Argument validation helpers shared by the tool implementations.

///|
pub fn arg_string(
  args : Map[String, Json],
  key : String,
) -> Result[String, String] {
  match args.get(key) {
    None | Some(Json::Null) => Ok("")
    Some(Json::String(s)) => Ok(s)
    Some(other) => Ok(json_scalar_to_string(other))
  }
}

///|
pub fn json_scalar_to_string(json : Json) -> String {
  match json {
    Json::String(s) => s
    Json::Number(n, ..) => {
      let s = n.to_string()
      if s.has_suffix(".0") {
        s[0:s.length() - 2].to_owned()
      } else {
        s
      }
    }
    Json::True => "true"
    Json::False => "false"
    _ => ""
  }
}

///|
pub fn require_string(
  args : Map[String, Json],
  key : String,
) -> Result[String, String] {
  match args.get(key) {
    None | Some(Json::Null) => Err("missing required argument '\{key}'")
    Some(Json::String(s)) => Ok(s)
    Some(other) => Ok(json_scalar_to_string(other))
  }
}

///|
pub fn arg_opt_string(args : Map[String, Json], key : String) -> String? {
  match args.get(key) {
    Some(Json::String(s)) => Some(s)
    Some(Json::Null) | None => None
    Some(other) => Some(json_scalar_to_string(other))
  }
}

///|
pub fn arg_bool(args : Map[String, Json], key : String) -> Bool {
  match args.get(key) {
    Some(Json::True) => true
    Some(Json::String(s)) => s.trim().to_owned().to_lower() == "true"
    _ => false
  }
}

///|
pub fn arg_number_string(args : Map[String, Json], key : String) -> String? {
  match args.get(key) {
    None | Some(Json::Null) => None
    Some(Json::Number(n, ..)) => Some(json_scalar_to_string(Json::number(n)))
    Some(Json::String(s)) => Some(s)
    _ => None
  }
}

///|
fn is_all_digits(s : String) -> Bool {
  if s.is_empty() {
    return false
  }
  for c in s {
    if !c.is_ascii_digit() {
      return false
    }
  }
  true
}

///|
/// Returns a property resource name "properties/<number>".
pub fn property_rn_from_value(value : Json) -> Result[String, String] {
  let raw = match value {
    Json::String(s) => s
    Json::Number(n, ..) => json_scalar_to_string(Json::number(n))
    _ => ""
  }
  let trimmed = raw.trim().to_owned()
  if is_all_digits(trimmed) {
    return Ok("properties/\{trimmed}")
  }
  if trimmed.has_prefix("properties/") {
    let numeric = match trimmed.rev_find("/") {
      Some(_) => {
        let parts = trimmed.split("/")
        let mut last = ""
        for p in parts {
          last = p.to_owned()
        }
        last
      }
      None => ""
    }
    if is_all_digits(numeric) {
      return Ok("properties/\{numeric}")
    }
  }
  Err(
    "Invalid property ID: \{raw}. A valid property value is either a number or a string starting with 'properties/' and followed by a number.",
  )
}

///|
pub fn property_rn(args : Map[String, Json]) -> Result[String, String] {
  match args.get("property_id") {
    None | Some(Json::Null) => Err("missing required argument 'property_id'")
    Some(v) => property_rn_from_value(v)
  }
}

///|
/// A calendar date parsed from a YYYY-MM-DD string.
pub(all) struct SimpleDate {
  year : Int32
  month : Int32
  day : Int32
}

///|
pub fn SimpleDate::to_json(self : SimpleDate) -> Json {
  json_object([
    ("year", Json::number(self.year.to_double())),
    ("month", Json::number(self.month.to_double())),
    ("day", Json::number(self.day.to_double())),
  ])
}

///|
fn is_leap_year(year : Int32) -> Bool {
  (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
}

///|
fn days_in_month(year : Int32, month : Int32) -> Int32 {
  match month {
    1 | 3 | 5 | 7 | 8 | 10 | 12 => 31
    4 | 6 | 9 | 11 => 30
    2 => if is_leap_year(year) { 29 } else { 28 }
    _ => 0
  }
}

///|
fn parse_small_int(s : String, start : Int32, len : Int32) -> Int32? {
  let mut value = 0
  let mut i = start
  while i < start + len {
    match s.get_char(i) {
      Some(c) if c.is_ascii_digit() => value = value * 10 + (c.to_int() - 48)
      _ => return None
    }
    i += 1
  }
  Some(value)
}

///|
/// Parses a YYYY-MM-DD date string. Returns an error message on failure.
pub fn parse_iso_date(raw : String) -> Result[SimpleDate, String] {
  let trimmed = raw.trim().to_owned()
  if trimmed.is_empty() {
    return Err(
      "Invalid date: '\{raw}'. Expected a string in YYYY-MM-DD format.",
    )
  }
  if trimmed.length() != 10 {
    return Err("Invalid date '\{raw}'. Expected YYYY-MM-DD format.")
  }
  if trimmed.get_char(4) != Some('-') || trimmed.get_char(7) != Some('-') {
    return Err("Invalid date '\{raw}'. Expected YYYY-MM-DD format.")
  }
  let year = match parse_small_int(trimmed, 0, 4) {
    Some(v) => v
    None => return Err("Invalid date '\{raw}'. Expected YYYY-MM-DD format.")
  }
  let month = match parse_small_int(trimmed, 5, 2) {
    Some(v) => v
    None => return Err("Invalid date '\{raw}'. Expected YYYY-MM-DD format.")
  }
  let day = match parse_small_int(trimmed, 8, 2) {
    Some(v) => v
    None => return Err("Invalid date '\{raw}'. Expected YYYY-MM-DD format.")
  }
  if month < 1 || month > 12 || day < 1 || day > days_in_month(year, month) {
    return Err("Invalid date '\{raw}'. Expected YYYY-MM-DD format.")
  }
  Ok({ year, month, day, })
}

///|
pub fn compare_dates(a : SimpleDate, b : SimpleDate) -> Int32 {
  if a.year != b.year {
    return a.year - b.year
  }
  if a.month != b.month {
    return a.month - b.month
  }
  a.day - b.day
}

///|
/// Checks ^[A-Za-z][A-Za-z0-9_]*$ and a maximum length.
pub fn is_valid_name(value : String, max_len : Int32) -> Bool {
  if value.is_empty() || value.char_length() > max_len {
    return false
  }
  for i, c in value {
    if i == 0 {
      if !c.is_ascii_alphabetic() {
        return false
      }
    } else if !(c.is_ascii_alphabetic() || c.is_ascii_digit() || c == '_') {
      return false
    }
  }
  true
}
