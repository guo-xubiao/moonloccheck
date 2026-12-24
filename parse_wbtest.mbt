///|
test "strict input reports BOM and malformed UTF8" {
  assert_eq(
    parse_bytes(b"\xEF\xBB\xBFkeys,en\nA,ok", ',').diagnostics[0].code,
    "CSV_BOM",
  )
  assert_eq(
    parse_bytes(b"keys,en\nA,\xFF", ',').diagnostics[0].code,
    "CSV_UTF8",
  )
}

///|
test "strict quoting rejects malformed input before NyaCSV parses it" {
  assert_eq(
    parse_bytes(b"keys,en\nA,\"oops", ',').diagnostics[0].code,
    "CSV_UNCLOSED_QUOTE",
  )
  assert_eq(
    parse_bytes(b"keys,en\nA,ab\"cd", ',').diagnostics[0].code,
    "CSV_QUOTE",
  )
  assert_eq(
    parse_bytes(b"keys,en\nA,\"abc\"def", ',').diagnostics[0].code,
    "CSV_QUOTE",
  )
}

///|
test "preserves quoted data and physical start lines including blank lines" {
  let report = parse_bytes(
    b"keys,en\r\nA,\"first, test\r\n\"\"second\"\"\"\r\n\r\nB,  spaced  \r\n", ',',
  )
  assert_eq(report.diagnostics.length(), 0)
  assert_eq(report.rows.length(), 3)
  assert_eq(report.rows[0].line, 1)
  assert_eq(report.rows[1].line, 2)
  assert_eq(report.rows[1].fields[1], "first, test\r\n\"second\"")
  assert_eq(report.rows[2].line, 5)
  assert_eq(report.rows[2].fields[1], "  spaced  ")
}

///|
test "supports tab and empty last field" {
  let report = parse_bytes(b"keys\ten\tfr\nA\tHi\t", '\t')
  assert_eq(report.diagnostics.length(), 0)
  assert_eq(report.rows[1].fields, ["A", "Hi", ""])
}
