///|
fn diagnostic(
  severity : String,
  code : String,
  line : Int32,
  column : Int32,
  message : String,
) -> Diagnostic {
  { severity, code, line, column, message, }
}

///|
fn has_prefix(value : String, prefix : Char) -> Bool {
  let chars = value.to_array()
  chars.length() > 0 && chars[0] == prefix
}

///|
fn language_alias(code : String) -> String {
  match code {
    "iw" => "he"
    "in" => "id"
    "no" => "nb"
    _ => code
  }
}

///|
fn locale_key(value : String) -> String {
  let normalized = value.replace_all(old="-", new="_")
  match normalized.split_once("_") {
    Some((primary, suffix)) =>
      language_alias(primary.to_owned()) + "_" + suffix.to_owned()
    None => language_alias(normalized)
  }
}

///|
fn locale_shape(value : String, godot_version~ : String = "4.7") -> Bool {
  let normalized = locale_key(value)
  let primary = match normalized.split_once("_") {
    Some((part, _)) => part.to_owned()
    None => normalized
  }
  !(godot_version == "4.6" && primary == "tok") &&
  godot_languages.contains(primary) &&
  normalized
  .to_array()
  .iter()
  .all(fn(c) { c.is_ascii_alphabetic() || c.is_ascii_digit() || c == '_' }) &&
  !normalized.contains("__") &&
  !normalized.has_suffix("_")
}

///|
fn locale_suffix_warning(value : String) -> Bool {
  let parts = locale_key(value)
    .split("_")
    .map(fn(p) { p.to_owned() })
    .to_array()
  let mut i = 1
  // Canonically cased script slot. Longer variant labels are not exhaustively validated.
  if i < parts.length() &&
    parts[i].length() == 4 &&
    parts[i].to_array().iter().all(fn(c) { c.is_ascii_alphabetic() }) {
    if godot_scripts.contains(parts[i]) {
      i = i + 1
    } else if parts[i].to_array()[0].is_ascii_uppercase() &&
      parts[i].to_array()[1].is_ascii_lowercase() {
      return true
    }
  }
  if i < parts.length() &&
    parts[i].length() == 2 &&
    parts[i].to_array().iter().all(fn(c) { c.is_ascii_alphabetic() }) {
    if !godot_countries.contains(parts[i]) {
      return true
    }
  }
  false
}

///|
fn placeholders(value : String) -> Array[String] {
  let chars = value.to_array()
  let tokens : Array[String] = []
  let named : Array[String] = []
  let mut i = 0
  while i < chars.length() {
    if chars[i] == '%' && i + 1 < chars.length() {
      if chars[i + 1] == '%' {
        i = i + 2
        continue
      }
      let mut j = i + 1
      while j < chars.length() &&
            (
              chars[j].is_ascii_digit() ||
              chars[j] == '.' ||
              chars[j] == '-' ||
              chars[j] == '+' ||
              chars[j] == '#' ||
              chars[j] == '0' ||
              chars[j] == '*'
            ) {
        j = j + 1
      }
      if j < chars.length() &&
        ['s', 'd', 'f', 'v', 'x', 'X', 'o', 'c'].contains(chars[j]) {
        tokens.push("%" + chars[j].to_string())
        i = j + 1
        continue
      }
    }
    if chars[i] == '{' && i + 1 < chars.length() {
      if chars[i + 1] == '{' {
        i = i + 2
        continue
      }
      let name = StringBuilder()
      let mut j = i + 1
      while j < chars.length() &&
            (
              chars[j].is_ascii_alphabetic() ||
              chars[j].is_ascii_digit() ||
              chars[j] == '_'
            ) {
        name.write_char(chars[j])
        j = j + 1
      }
      if j < chars.length() && chars[j] == '}' && j > i + 1 {
        named.push("{" + name.to_string() + "}")
        i = j + 1
        continue
      }
    }
    i = i + 1
  }
  named.sort()
  for value in named {
    tokens.push(value)
  }
  tokens
}

///|
fn plural_count(rule : String) -> Int32? {
  let mut count = 0
  let mut have_expression = false
  let mut have_count = false
  for clause in rule.split(";") {
    if clause.to_owned().trim().to_owned() == "" {
      continue
    }
    if clause.to_owned().split_once("=") is Some((left, right)) {
      let name = left.to_owned().trim().to_owned()
      let value = right.to_owned().trim().to_owned()
      if name == "nplurals" {
        if have_count || value == "" {
          return None
        }
        have_count = true
        for c in value.to_array() {
          if !c.is_ascii_digit() || count > 100000 {
            return None
          }
          count = count * 10 + c.to_int() - '0'.to_int()
        }
      } else if name == "plural" {
        if have_expression || !valid_plural_expression(value) {
          return None
        }
        have_expression = true
      } else {
        return None
      }
    } else {
      return None
    }
  }
  if have_count && count > 0 && have_expression {
    Some(count)
  } else {
    None
  }
}

///|
fn default_plural_count(locale : String) -> Int32? {
  let canonical = locale_key(locale)
  if godot_plural_counts.get(canonical) is Some(n) {
    return Some(n)
  }
  match canonical.split_once("_") {
    Some((lang, _)) => godot_plural_counts.get(lang.to_owned())
    None => None
  }
}

///|
fn check_plural_group(
  group : Array[CsvRecord],
  header : CsvRecord,
  columns : Array[Int32],
  custom : Map[Int32, Int32],
  out : Array[Diagnostic],
) -> Unit {
  if group.length() == 0 {
    return
  }
  for col in columns {
    let mut count = 0
    let mut seen_empty = false
    for row in group {
      if row.fields[col] == "" {
        seen_empty = true
      } else {
        count = count + 1
        if seen_empty {
          out.push(
            diagnostic(
              "error",
              "GODOT_PLURAL_GAP",
              row.line,
              col + 1,
              "Nonempty plural form after an empty form",
            ),
          )
        }
      }
    }
    let expected = match custom.get(col) {
      Some(n) => Some(n)
      None => default_plural_count(header.fields[col])
    }
    if expected is Some(n) && count != n {
      out.push(
        diagnostic(
          "error",
          "GODOT_PLURAL_COUNT",
          group[0].line,
          col + 1,
          "Expected " +
          n.to_string() +
          " nonempty plural forms, got " +
          count.to_string(),
        ),
      )
    }
  }
}

///|
fn lint_default(
  input : Bytes,
  delimiter~ : Char = ',',
  source_locale~ : String = "",
  godot_version~ : String = "4.7",
) -> Array[Diagnostic] {
  if godot_version != "4.6" && godot_version != "4.7" {
    return [
      diagnostic(
        "error", "GODOT_VERSION", 1, 1, "Supported Godot versions are 4.6 and 4.7",
      ),
    ]
  }
  let parsed = parse_bytes(input, delimiter)
  if parsed.diagnostics.length() > 0 {
    return parsed.diagnostics
  }
  let result : Array[Diagnostic] = []
  if parsed.rows.length() == 0 {
    result.push(diagnostic("error", "GODOT_EMPTY_FILE", 1, 1, "No CSV header"))
    return result
  }
  let header = parsed.rows[0]
  if header.fields[0] == "?plural" || header.fields[0] == "?context" {
    result.push(
      diagnostic(
        "error",
        "GODOT_SPECIAL_FIRST_COLUMN",
        header.line,
        1,
        "The first column is reserved for message keys; move special columns to the right",
      ),
    )
  }
  let mut context_col = -1
  let mut plural_col = -1
  let locale_cols : Array[Int32] = []
  let headers : Map[String, Int32] = Map([])
  for i in 1..<header.fields.length() {
    let value = header.fields[i]
    if has_prefix(value, '_') {
      continue
    }
    let header_identity = if has_prefix(value, '?') {
      value
    } else {
      locale_key(value)
    }
    if headers.get(header_identity) is Some(first) {
      result.push(
        diagnostic(
          "error",
          "GODOT_DUPLICATE_HEADER",
          header.line,
          i + 1,
          "Header already appears at column " + (first + 1).to_string(),
        ),
      )
      continue
    }
    headers.set(header_identity, i)
    if value == "?context" {
      context_col = i
    } else if value == "?plural" {
      plural_col = i
    } else if !locale_shape(value, godot_version~) {
      result.push(
        diagnostic(
          "error",
          "GODOT_LOCALE_HEADER",
          header.line,
          i + 1,
          "Invalid locale or unknown special column",
        ),
      )
    } else {
      locale_cols.push(i)
      if locale_suffix_warning(value) {
        result.push(
          diagnostic(
            "warning",
            "GODOT_LOCALE_SUFFIX",
            header.line,
            i + 1,
            "Locale script or region suffix is not listed in the tested Godot versions",
          ),
        )
      }
    }
  }
  if locale_cols.length() == 0 {
    result.push(
      diagnostic(
        "error",
        "GODOT_NO_LOCALES",
        header.line,
        1,
        "At least one locale column is required",
      ),
    )
  }
  let mut source_col = -1
  if source_locale != "" {
    let wanted = locale_key(source_locale)
    if locale_shape(header.fields[0], godot_version~) &&
      locale_key(header.fields[0]) == wanted {
      source_col = 0
    } else {
      for col in locale_cols {
        if locale_key(header.fields[col]) == wanted {
          source_col = col
        }
      }
    }
    if source_col < 0 {
      result.push(
        diagnostic(
          "error",
          "GODOT_SOURCE_LOCALE",
          header.line,
          1,
          "Requested source locale is not present in the header: " +
          source_locale,
        ),
      )
    }
  }
  let seen : Map[(String, String), Int32] = Map([])
  let mut active_plural = ""
  let mut rule_seen = false
  let custom : Map[Int32, Int32] = Map([])
  let group : Array[CsvRecord] = []
  for i in 1..<parsed.rows.length() {
    let row = parsed.rows[i]
    let fields = row.fields
    if fields.length() != header.fields.length() {
      check_plural_group(group, header, locale_cols, custom, result)
      group.clear()
      result.push(
        diagnostic(
          "error",
          "GODOT_ROW_WIDTH",
          row.line,
          1,
          "Expected " +
          header.fields.length().to_string() +
          " fields, got " +
          fields.length().to_string(),
        ),
      )
      active_plural = ""
      continue
    }
    let key = fields[0]
    let context = if context_col >= 0 { fields[context_col] } else { "" }
    let plural = if plural_col >= 0 { fields[plural_col] } else { "" }
    if key != "" {
      check_plural_group(group, header, locale_cols, custom, result)
      group.clear()
    }
    if key == "?pluralrule" {
      if rule_seen ||
        plural_col < 0 ||
        context != "" ||
        plural != "" ||
        seen.length() > 0 {
        result.push(
          diagnostic(
            "error",
            "GODOT_PLURAL_RULE_STRUCTURE",
            row.line,
            1,
            "Plural rule row must occur once before messages, with a plural column and empty special fields",
          ),
        )
      }
      rule_seen = true
      active_plural = ""
      for j in locale_cols {
        let value = fields[j]
        if value != "" {
          match plural_count(value) {
            Some(count) => custom.set(j, count)
            None =>
              result.push(
                diagnostic(
                  "error",
                  "GODOT_PLURAL_RULE_STRUCTURE",
                  row.line,
                  j + 1,
                  "Expected positive nplurals and valid gettext-style plural syntax; expression is not evaluated",
                ),
              )
          }
        }
      }
      continue
    }
    if key == "" {
      if active_plural == "" {
        result.push(
          diagnostic(
            "error",
            "GODOT_ORPHAN_CONTINUATION",
            row.line,
            1,
            "Empty key without a preceding plural message",
          ),
        )
        continue
      }
      if context != "" || plural != "" {
        result.push(
          diagnostic(
            "error",
            "GODOT_CONTINUATION_SPECIAL",
            row.line,
            if context != "" {
              context_col + 1
            } else {
              plural_col + 1
            },
            "Plural continuation special fields must be empty",
          ),
        )
      }
    } else {
      if seen.get((key, context)) is Some(first) {
        result.push(
          diagnostic(
            "error",
            "GODOT_DUPLICATE_KEY",
            row.line,
            1,
            "Key and context already appear on line " + first.to_string(),
          ),
        )
      } else {
        seen.set((key, context), row.line)
      }
      active_plural = plural
    }
    if active_plural != "" {
      group.push(row)
    }
    let reference = if key == "" { active_plural } else { key }
    let mut expected = placeholders(reference)
    let mut comparable = expected.length() > 0
    if source_col >= 0 {
      let text = if source_col == 0 { reference } else { fields[source_col] }
      expected = placeholders(text)
      comparable = text != ""
    } else if expected.length() == 0 && key != "" && locale_cols.length() > 0 {
      expected = placeholders(fields[locale_cols[0]])
      comparable = expected.length() > 0
    }
    for j in locale_cols {
      let translation = fields[j]
      if translation == "" && key != "" && j == source_col {
        result.push(
          diagnostic(
            "error",
            "GODOT_EMPTY_SOURCE",
            row.line,
            j + 1,
            "The chosen source locale has no translation",
          ),
        )
      } else if translation == "" && key != "" {
        result.push(
          diagnostic(
            "warning",
            "GODOT_MISSING_TRANSLATION",
            row.line,
            j + 1,
            "Empty translation",
          ),
        )
      } else if translation != "" &&
        comparable &&
        j != source_col &&
        placeholders(translation) != expected {
        result.push(
          diagnostic(
            "warning",
            "GODOT_PLACEHOLDER_MISMATCH",
            row.line,
            j + 1,
            "Recognized printf or named format placeholders differ from source",
          ),
        )
      }
    }
  }
  check_plural_group(group, header, locale_cols, custom, result)
  result
}

///|
pub fn lint_bytes(
  input : Bytes,
  delimiter~ : Char = ',',
  strict~ : Bool = false,
  source_locale~ : String = "",
  godot_version~ : String = "4.7",
) -> Array[Diagnostic] {
  let diagnostics = lint_default(
    input,
    delimiter~,
    source_locale~,
    godot_version~,
  )
  if !strict {
    return diagnostics
  }
  diagnostics.map(fn(d) {
    if d.severity == "warning" {
      diagnostic("error", d.code, d.line, d.column, d.message)
    } else {
      d
    }
  })
}

///|
pub fn lint_string(
  input : String,
  delimiter~ : Char = ',',
  strict~ : Bool = false,
  source_locale~ : String = "",
  godot_version~ : String = "4.7",
) -> Array[Diagnostic] {
  lint_bytes(
    @utf8.encode(input),
    delimiter~,
    strict~,
    source_locale~,
    godot_version~,
  )
}
