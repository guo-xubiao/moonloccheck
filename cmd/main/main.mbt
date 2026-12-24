///|
let usage : String = "Usage: moonloccheck [--json] [--strict] [--source-locale LOCALE] [--godot-version 4.6|4.7] [--delimiter comma|semicolon|tab] <file|->\n"

///|
async fn main {
  let args = @env.args()
  let mut i = 1
  let mut as_json = false
  let mut strict = false
  let mut source_locale = ""
  let mut godot_version = "4.7"
  let mut delimiter = ','
  let mut path : String? = None
  while i < args.length() {
    match args[i] {
      "--help" | "-h" => {
        @stdio.stdout.text.write(usage)
        return
      }
      "--json" => as_json = true
      "--strict" => strict = true
      "--godot-version" => {
        i = i + 1
        if i >= args.length() || (args[i] != "4.6" && args[i] != "4.7") {
          @stdio.stderr.text.write(usage)
          @env.exit(2)
        }
        godot_version = args[i]
      }
      "--source-locale" => {
        i = i + 1
        if i >= args.length() || args[i].has_prefix("-") || args[i] == "" {
          @stdio.stderr.text.write(usage)
          @env.exit(2)
        }
        source_locale = args[i]
      }
      "--delimiter" => {
        i = i + 1
        if i >= args.length() {
          @stdio.stderr.text.write(usage)
          @env.exit(2)
        }
        delimiter = match args[i] {
          "comma" => ','
          "semicolon" => ';'
          "tab" => '\t'
          _ => {
            @stdio.stderr.text.write(usage)
            @env.exit(2)
          }
        }
      }
      other => {
        if (other.has_prefix("-") && other != "-") || path is Some(_) {
          @stdio.stderr.text.write(usage)
          @env.exit(2)
        }
        path = Some(other)
      }
    }
    i = i + 1
  }
  guard path is Some(name) else {
    @stdio.stderr.text.write(usage)
    @env.exit(2)
  }
  let input = try {
    if name == "-" {
      @stdio.stdin.read_all()
    } else {
      let file = @fs.open(name, mode=ReadOnly)
      defer file.close()
      file.read_all()
    }
  } catch {
    err => {
      @stdio.stderr.text.write("Cannot read input: " + err.to_string() + "\n")
      @env.exit(2)
    }
  }
  let results = @lib.lint_bytes(
    input,
    delimiter~,
    strict~,
    source_locale~,
    godot_version~,
  )
  let mut errors = 0
  let mut warnings = 0
  for d in results {
    if d.severity == "error" {
      errors = errors + 1
    } else {
      warnings = warnings + 1
    }
    if !as_json {
      @stdio.stdout.text.write(
        d.line.to_string() +
        ":" +
        d.column.to_string() +
        " " +
        d.severity +
        " " +
        d.code +
        ": " +
        d.message +
        "\n",
      )
    }
  }
  if as_json {
    @stdio.stdout.text.write(ToJson::to_json(results).stringify() + "\n")
  } else {
    @stdio.stdout.text.write(
      errors.to_string() +
      " error(s), " +
      warnings.to_string() +
      " warning(s)\n",
    )
  }
  if errors > 0 {
    @env.exit(1)
  }
}
