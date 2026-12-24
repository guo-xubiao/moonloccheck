///|
let usage : String = "Usage: moonloccheck [--json] [--strict] [--source-locale LOCALE] [--godot-version 4.6|4.7] [--delimiter comma|semicolon|tab] <file>... | -\n"

///|
#derive(ToJson)
priv struct FileReport {
  path : String
  diagnostics : Array[@lib.Diagnostic]
  io_error : String
}

///|
async fn main {
  let args = @env.args()
  let mut i = 1
  let mut as_json = false
  let mut strict = false
  let mut source_locale = ""
  let mut godot_version = "4.7"
  let mut delimiter = ','
  let paths : Array[String] = []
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
        if other.has_prefix("-") && other != "-" {
          @stdio.stderr.text.write(usage)
          @env.exit(2)
        }
        paths.push(other)
      }
    }
    i = i + 1
  }
  if paths.length() == 0 || (paths.length() > 1 && paths.contains("-")) {
    @stdio.stderr.text.write(usage)
    @env.exit(2)
  }
  let batch = paths.length() > 1
  let reports : Array[FileReport] = []
  let mut errors = 0
  let mut warnings = 0
  let mut unreadable = 0
  for name in paths {
    let report : FileReport = try {
      let input = if name == "-" {
        @stdio.stdin.read_all()
      } else {
        let file = @fs.open(name, mode=ReadOnly)
        defer file.close()
        file.read_all()
      }
      {
        path: name,
        diagnostics: @lib.lint_bytes(
          input,
          delimiter~,
          strict~,
          source_locale~,
          godot_version~,
        ),
        io_error: "",
      }
    } catch {
      err => { path: name, diagnostics: [], io_error: err.to_string(), }
    }
    reports.push(report)
    if report.io_error != "" {
      unreadable = unreadable + 1
      @stdio.stderr.text.write(
        "Cannot read input " + name + ": " + report.io_error + "\n",
      )
      if !batch {
        @env.exit(2)
      }
      continue
    }
    if batch && !as_json {
      @stdio.stdout.text.write("== " + name + " ==\n")
    }
    for d in report.diagnostics {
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
  }
  if as_json {
    if batch {
      @stdio.stdout.text.write(ToJson::to_json(reports).stringify() + "\n")
    } else {
      @stdio.stdout.text.write(
        ToJson::to_json(reports[0].diagnostics).stringify() + "\n",
      )
    }
  } else {
    let status = errors.to_string() +
      " error(s), " +
      warnings.to_string() +
      " warning(s)"
    @stdio.stdout.text.write(
      if batch {
        status +
        ", " +
        unreadable.to_string() +
        " unreadable file(s) across " +
        paths.length().to_string() +
        " file(s)\n"
      } else {
        status + "\n"
      },
    )
  }
  if unreadable > 0 {
    @env.exit(2)
  }
  if errors > 0 {
    @env.exit(1)
  }
}
