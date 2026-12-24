///|
#derive(Eq, Debug, ToJson)
pub(all) struct Diagnostic {
  severity : String
  code : String
  line : Int32
  column : Int32
  message : String
}

///|
priv struct CsvRecord {
  line : Int32
  fields : Array[String]
}

///|
priv struct ParsedCsv {
  rows : Array[CsvRecord]
  diagnostics : Array[Diagnostic]
}

///|
fn parse_error(
  code : String,
  line : Int32,
  column : Int32,
  message : String,
) -> ParsedCsv {
  {
    rows: [],
    diagnostics: [{ severity: "error", code, line, column, message, }],
  }
}

///|
fn parse_bytes(input : Bytes, delimiter : Char) -> ParsedCsv {
  if delimiter != ',' && delimiter != ';' && delimiter != '\t' {
    return parse_error(
      "CSV_DELIMITER", 1, 1, "Only comma, semicolon and tab are supported",
    )
  }
  let source = @utf8.decode(input) catch {
    _ => return parse_error("CSV_UTF8", 1, 1, "Input is not valid UTF-8")
  }
  let chars = source.to_array()
  if chars.length() > 0 && chars[0] == '\uFEFF' {
    return parse_error("CSV_BOM", 1, 1, "Godot CSV requires UTF-8 without BOM")
  }
  let starts : Array[Int32] = []
  let mut index = 0
  let mut line = 1
  let mut column = 1
  let mut record_start = 1
  let mut has_data = false
  // 0: start of field; 1: unquoted; 2: quoted; 3: closed quote.
  let mut state = 0
  while index < chars.length() {
    let c = chars[index]
    if c == '\r' || c == '\n' {
      if state != 2 {
        if has_data {
          starts.push(record_start)
        }
        state = 0
        has_data = false
        record_start = line + 1
      }
      if c == '\r' && index + 1 < chars.length() && chars[index + 1] == '\n' {
        index = index + 1
      }
      line = line + 1
      column = 1
    } else {
      has_data = true
      if state == 2 {
        if c == '"' {
          if index + 1 < chars.length() && chars[index + 1] == '"' {
            index = index + 1
            column = column + 1
          } else {
            state = 3
          }
        }
      } else if c == delimiter {
        state = 0
      } else if c == '"' {
        if state != 0 {
          return parse_error(
            "CSV_QUOTE", line, column, "Unexpected quote in CSV field",
          )
        }
        state = 2
      } else if state == 3 {
        return parse_error(
          "CSV_QUOTE", line, column, "Unexpected character after closing quote",
        )
      } else {
        state = 1
      }
      column = column + 1
    }
    index = index + 1
  }
  if state == 2 {
    return parse_error(
      "CSV_UNCLOSED_QUOTE", line, column, "Quoted field is not closed",
    )
  }
  if has_data {
    starts.push(record_start)
  }
  if starts.length() == 0 {
    return { rows: [], diagnostics: [], }
  }
  let csv = @csv.CSV::parse_string(source, options={
    delimiter,
    quote_char: '"',
    allow_newlines_in_quotes: true,
    skip_empty_lines: true,
    trim_spaces: false,
  })
  let data = csv.data()
  if data.length() + 1 != starts.length() {
    return parse_error(
      "CSV_PARSER_MISMATCH", 1, 1, "CSV parser record count disagrees with validation",
    )
  }
  let rows : Array[CsvRecord] = [{ line: starts[0], fields: csv.header(), }]
  for i in 0..<data.length() {
    rows.push({ line: starts[i + 1], fields: data[i], })
  }
  { rows, diagnostics: [], }
}
