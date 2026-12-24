///|
test "header is ignored and context-qualified duplicate keys are valid" {
  let r = @moonloccheck.lint_string(
    "Source,?context,fr,_notes\nLetter,Alphabet,Lettre,Note\nLetter,Message,Courrier,Other",
  )
  assert_eq(r.length(), 0)
}

///|
test "same key and context is an error at second record" {
  let r = @moonloccheck.lint_string(
    "keys,?context,fr\nLetter,Alphabet,Lettre\nLetter,Alphabet,Autre",
  )
  assert_eq(r.length(), 1)
  assert_eq(r[0].code, "GODOT_DUPLICATE_KEY")
  assert_eq(r[0].line, 3)
  assert_eq(r[0].column, 1)
}

///|
test "special header repeated and duplicates locales are errors" {
  let r = @moonloccheck.lint_string("keys,?context,?context,en,en\nA,a,a,Hi,Hi")
  assert_true(
    r.iter().any(fn(d) { d.code == "GODOT_DUPLICATE_HEADER" && d.column == 3 }),
  )
  assert_true(
    r.iter().any(fn(d) { d.code == "GODOT_DUPLICATE_HEADER" && d.column == 5 }),
  )
}

///|
test "plural continuation is valid and custom rule not treated as a message" {
  let r = @moonloccheck.lint_string(
    "en,?plural,?context,fr,ru,zh\n?pluralrule,,,nplurals=2; plural=(n >= 2);,,\nThere is %d coin,There are %d coins,Shop,Une pièce %d,Монета %d,有%d枚硬币\n,,,Des pièces %d,Монеты %d,\n,,,,Монет %d,",
  )
  assert_eq(r.length(), 0)
}

///|
test "orphan plural continuation and special fields in continuation flagged" {
  let r = @moonloccheck.lint_string(
    "keys,?plural,?context,fr\n,,,Oops\nAPPLE,APPLES,Shop,Pomme\n,,Shop,Pommes",
  )
  assert_true(
    r.iter().any(fn(d) { d.code == "GODOT_ORPHAN_CONTINUATION" && d.line == 2 }),
  )
  assert_true(
    r
    .iter()
    .any(fn(d) { d.code == "GODOT_CONTINUATION_SPECIAL" && d.line == 4 }),
  )
}

///|
test "row shape and empty normal translations are reported" {
  let r = @moonloccheck.lint_string("ignored,en,fr\nA,Hello\nB,Hi,")
  assert_true(
    r.iter().any(fn(d) { d.code == "GODOT_ROW_WIDTH" && d.line == 2 }),
  )
  assert_true(
    r
    .iter()
    .any(fn(d) {
      d.code == "GODOT_MISSING_TRANSLATION" &&
      d.line == 3 &&
      d.column == 3 &&
      d.severity == "warning"
    }),
  )
}

///|
test "placeholder parity compares actual source formatting, not symbolic keys" {
  let r = @moonloccheck.lint_string(
    "en,fr,ja\nCoins: %d,Pièces,コイン：%d\nHELLO,Bonjour,こんにちは",
  )
  assert_true(
    r
    .iter()
    .any(fn(d) {
      d.code == "GODOT_PLACEHOLDER_MISMATCH" && d.line == 2 && d.column == 2
    }),
  )
  assert_true(!r.iter().any(fn(d) { d.line == 3 }))
}

///|
test "supported language catalog and equivalent locale aliases" {
  let r = @moonloccheck.lint_string(
    "keys,en-US,en_US,iw,he,zz,nonsense,zh_Hans_CN\nA,a,b,c,d,e,f,g",
  )
  assert_true(
    r.iter().any(fn(d) { d.code == "GODOT_DUPLICATE_HEADER" && d.column == 3 }),
  )
  assert_true(
    r.iter().any(fn(d) { d.code == "GODOT_DUPLICATE_HEADER" && d.column == 5 }),
  )
  assert_true(
    r.iter().any(fn(d) { d.code == "GODOT_LOCALE_HEADER" && d.column == 6 }),
  )
  assert_true(
    r.iter().any(fn(d) { d.code == "GODOT_LOCALE_HEADER" && d.column == 7 }),
  )
  assert_true(!r.iter().any(fn(d) { d.column == 8 }))
}

///|
test "missing Russian plural form is flagged, Chinese trailing blanks are normal" {
  let r = @moonloccheck.lint_string(
    "en,?plural,ru,zh\n%d coin,%d coins,%d монета,%d枚硬币\n,,%d монеты,",
  )
  assert_true(
    r
    .iter()
    .any(fn(d) {
      d.code == "GODOT_PLURAL_COUNT" &&
      d.line == 2 &&
      d.column == 3 &&
      d.severity == "error"
    }),
  )
  assert_true(!r.iter().any(fn(d) { d.column == 4 }))
}

///|
test "valid custom plural count with spaces overrides defaults" {
  let r = @moonloccheck.lint_string(
    "en,?plural,fr\n?pluralrule,,nplurals = 1; plural = 0;\nOne coin,Many coins,Pièce",
  )
  assert_eq(r.length(), 0)
}

///|
test "missing intermediate plural slot is a distinct error" {
  let r = @moonloccheck.lint_string(
    "en,?plural,ru\n%d coin,%d coins,%d монета\n,,\n,,%d монет",
  )
  assert_true(
    r
    .iter()
    .any(fn(d) { d.code == "GODOT_PLURAL_GAP" && d.line == 4 && d.column == 3 }),
  )
}

///|
test "named format placeholders may reorder but not disappear" {
  let r = @moonloccheck.lint_string(
    "en,fr,ja\n{name} has {count} coins,{count} pièces pour {name},{name}のコイン",
  )
  assert_true(!r.iter().any(fn(d) { d.column == 2 }))
  assert_true(
    r
    .iter()
    .any(fn(d) { d.code == "GODOT_PLACEHOLDER_MISMATCH" && d.column == 3 }),
  )
}

///|
test "special columns cannot replace the message-key column" {
  for first in ["?plural", "?context"] {
    let r = @moonloccheck.lint_string(first + ",fr\nA,Bonjour")
    assert_true(
      r
      .iter()
      .any(fn(d) {
        d.code == "GODOT_SPECIAL_FIRST_COLUMN" &&
        d.severity == "error" &&
        d.line == 1 &&
        d.column == 1
      }),
    )
  }
}

///|
test "strict quality policy promotes warnings without changing codes or coordinates" {
  let data = "keys,en,fr\nA,Hi,"
  let normal = @moonloccheck.lint_string(data)
  let strict = @moonloccheck.lint_string(data, strict=true)
  assert_eq(normal[0].severity, "warning")
  assert_eq(strict[0].severity, "error")
  assert_eq(strict[0].code, normal[0].code)
  assert_eq(strict[0].line, 2)
  assert_eq(strict[0].column, 3)
}

///|
test "explicit source locale checks missing source and extra placeholders independent of column order" {
  let r = @moonloccheck.lint_string(
    "keys,fr,en\nA,Bonjour,\nB,Bonjour {name},Hello",
    source_locale="en",
  )
  assert_true(
    r
    .iter()
    .any(fn(d) {
      d.code == "GODOT_EMPTY_SOURCE" && d.line == 2 && d.column == 3
    }),
  )
  assert_true(
    r
    .iter()
    .any(fn(d) {
      d.code == "GODOT_PLACEHOLDER_MISMATCH" && d.line == 3 && d.column == 2
    }),
  )
}

///|
test "source locale can be key header and absent source fails explicitly" {
  let r = @moonloccheck.lint_string(
    "en,?context,fr\nLetter,Alphabet,Lettre",
    source_locale="en",
  )
  assert_eq(r.length(), 0)
  let missing = @moonloccheck.lint_string(
    "keys,fr\nA,Lettre",
    source_locale="en",
  )
  assert_true(missing.iter().any(fn(d) { d.code == "GODOT_SOURCE_LOCALE" }))
}

///|
test "version-aware locale catalog and tested script and country names" {
  let data = "keys,tok,zh_Hans_CN,pt_BR,fr_XX\nA,toki,你好,Olá,Bonjour"
  let a = @moonloccheck.lint_string(data, godot_version="4.6")
  assert_true(
    a.iter().any(fn(d) { d.code == "GODOT_LOCALE_HEADER" && d.column == 2 }),
  )
  assert_true(
    a
    .iter()
    .any(fn(d) {
      d.code == "GODOT_LOCALE_SUFFIX" &&
      d.column == 5 &&
      d.severity == "warning"
    }),
  )
  assert_true(!a.iter().any(fn(d) { d.column == 3 || d.column == 4 }))
  let b = @moonloccheck.lint_string(data, godot_version="4.7")
  assert_true(!b.iter().any(fn(d) { d.column == 2 }))
  assert_eq(
    @moonloccheck.lint_string(data, godot_version="4.0")[0].code,
    "GODOT_VERSION",
  )
}
