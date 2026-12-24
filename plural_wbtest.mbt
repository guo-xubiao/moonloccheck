///|
test "plural declaration accepts actual gettext conditional grammar without evaluation" {
  assert_eq(
    plural_count(
      "nplurals=3; plural=(n%10==1 && n%100!=11 ? 0 : n%10>=2 && n%10<=4 && (n%100<10 || n%100>=20) ? 1 : 2);",
    ),
    Some(3),
  )
  assert_eq(plural_count("nplurals = 2; plural = !(n == 1);"), Some(2))
}

///|
test "malformed or non-grammar plural expressions are rejected" {
  for
    rule in [
      "nplurals=2; plural=(n>=);", "nplurals=2; plural=(n != 1;", "nplurals=2; plural=unknown(n);",
      "nplurals=2; plural=n ? 1;", "nplurals=2; plural=n 1;", "nplurals=2; plural=n = 1;",
      "nplurals=2; plural=1; stray=1;", "nplurals=0; nplurals=2; plural=n;",
    ] {
    assert_eq(plural_count(rule), None)
  }
}

///|
test "plural expression depth is bounded" {
  assert_eq(
    plural_count(
      "nplurals=2; plural=" + "(".repeat(80) + "n" + ")".repeat(80) + ";",
    ),
    None,
  )
}
