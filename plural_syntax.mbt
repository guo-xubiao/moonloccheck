///|
priv struct RuleTokens {
  tokens : Array[String]
  mut pos : Int32
}

///|
fn rule_peek(p : RuleTokens) -> String {
  if p.pos < p.tokens.length() {
    p.tokens[p.pos]
  } else {
    ""
  }
}

///|
fn rule_take(p : RuleTokens, wanted : String) -> Bool {
  if rule_peek(p) != wanted {
    return false
  }
  p.pos = p.pos + 1
  true
}

///|
fn rule_tokens(value : String) -> Array[String]? {
  if value.length() > 4096 {
    return None
  }
  let chars = value.to_array()
  let tokens : Array[String] = []
  let mut i = 0
  while i < chars.length() {
    let c = chars[i]
    if c.is_ascii_whitespace() {
      i = i + 1
      continue
    }
    if c.is_ascii_digit() {
      let digits = StringBuilder()
      while i < chars.length() && chars[i].is_ascii_digit() {
        digits.write_char(chars[i])
        i = i + 1
      }
      tokens.push(digits.to_string())
      continue
    }
    let first = c.to_string()
    if i + 1 < chars.length() {
      let pair = first + chars[i + 1].to_string()
      if ["||", "&&", "==", "!=", "<=", ">="].contains(pair) {
        tokens.push(pair)
        i = i + 2
        continue
      }
    }
    if ["n", "(", ")", "?", ":", "!", "<", ">", "+", "-", "*", "/", "%"].contains(
        first,
      ) {
      tokens.push(first)
    } else {
      return None
    }
    i = i + 1
  }
  Some(tokens)
}

///|
fn rule_primary(p : RuleTokens, depth : Int32) -> Bool {
  if depth > 64 {
    return false
  }
  let token = rule_peek(p)
  if ["!", "-", "+"].contains(token) {
    p.pos = p.pos + 1
    return rule_primary(p, depth + 1)
  }
  if rule_take(p, "(") {
    return rule_expression(p, 1, depth + 1) && rule_take(p, ")")
  }
  if token == "n" ||
    (token != "" && token.to_array().iter().all(fn(c) { c.is_ascii_digit() })) {
    p.pos = p.pos + 1
    return true
  }
  false
}

///|
fn rule_precedence(t : String) -> Int32 {
  match t {
    "||" => 2
    "&&" => 3
    "==" | "!=" => 4
    "<" | "<=" | ">" | ">=" => 5
    "+" | "-" => 6
    "*" | "/" | "%" => 7
    _ => 0
  }
}

///|
// Only recognizes syntax; never evaluates expressions or calls a runtime.
fn rule_expression(p : RuleTokens, min_prec : Int32, depth : Int32) -> Bool {
  if depth > 64 || !rule_primary(p, depth) {
    return false
  }
  while true {
    let token = rule_peek(p)
    if token == "?" && min_prec <= 1 {
      p.pos = p.pos + 1
      if !rule_expression(p, 1, depth + 1) ||
        !rule_take(p, ":") ||
        !rule_expression(p, 1, depth + 1) {
        return false
      }
    } else {
      let prec = rule_precedence(token)
      if prec < min_prec {
        return true
      }
      p.pos = p.pos + 1
      if !rule_expression(p, prec + 1, depth + 1) {
        return false
      }
    }
  }
  true
}

///|
fn valid_plural_expression(value : String) -> Bool {
  guard rule_tokens(value) is Some(tokens) else { return false }
  let parser : RuleTokens = { tokens, pos: 0, }
  rule_expression(parser, 1, 0) && parser.pos == tokens.length()
}
