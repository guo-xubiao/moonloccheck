# MoonLocCheck

Offline localization CSV quality gate for Godot 4.6/4.7, implemented in MoonBit. MoonLocCheck validates the spreadsheet before it reaches the engine, reports the physical start line and column of each record, and returns CI-friendly exit codes. It does not translate or modify your input.

## Design and scope

- Strict UTF-8 without BOM, well-formed quoting, quoted lines and fields; uses [NyaCSV 0.3.4](https://mooncakes.io/docs/moonbit-community/NyaCSV@0.3.4) for field parsing.
- Godot-specific checks: locale columns, `?context`, `?plural`, `?pluralrule`, `_` comments, duplicate `(key, context)`, row width, missing translations and plural counts/gaps.
- Warning-only heuristic for common printf and named `{placeholders}`. No assertion of translation quality, custom plural expression semantic correctness, or game/UI behavior.
- Custom plural expressions are parsed against a bounded gettext-style syntax grammar without evaluating them. Default plural counts come from the tested Godot versions; unknown counts are not guessed. Language catalog supports Godot 4.6.3/4.7.2 explicitly (4.6.3 lacks `tok`), with warnings for unrecognized canonical script/region suffixes. Normalization covers hyphens and tested legacy aliases, not every variant or script/region combination.

## Quick start

Install the [MoonBit toolchain](https://www.moonbitlang.com/download/) (compiler `moonc` 1.0.0-rc3 or later; 1.0.0-rc3 was verified). From the repository root:

```sh
moon update
moon check --deny-warn
moon test
moon run --target native cmd/main -- fixtures/godot/messages.csv
moon run --target native cmd/main -- --json fixtures/godot/messages.csv
```

The CLI accepts one or more files. For multiple files, every file is checked even if an earlier file is missing or has lint errors. Batch JSON returns an ordered array of `{path, diagnostics, io_error}` objects; nonempty `io_error` means that file could not be read. The single-file JSON array remains unchanged. `-` (stdin) is allowed only by itself. Exit 2 takes precedence over 1 for a batch with read/usage errors.

After `moon build --target native`, run the generated `cmd/main/main.exe` binary (path reported by MoonBit). Use `--delimiter comma|semicolon|tab` to select a delimiter, `--json` for machine-readable diagnostics, `--strict` to promote all warnings to errors, `--source-locale en` to explicitly select the source language column, `--godot-version 4.6|4.7` to select the tested language catalog (default 4.7), and `-` for stdin. Exit statuses: 0 no errors (warnings may remain unless `--strict` is set), 1 lint errors, 2 usage/I/O failure. JSON diagnostics contain `severity`, `code`, `line`, `column`, and `message`; line numbers are one-based physical record starts for semantic diagnostics, and physical character positions for CSV syntax diagnostics.

**Source language:** With `--source-locale`, a missing source cell is an error and placeholder comparisons use that exact locale, even when the source has no placeholders. If the top-left heading matches the source locale, the source text is the key/plural key. Without this flag, base behavior uses placeholders in the key or first locale as a heuristic.

Library API:

```mbt check
///|
test "library quick start" {
  let clean = @moonloccheck.lint_string("keys,en,fr\nA,Hi,Salut")
  assert_eq(clean.length(), 0)
  let results = @moonloccheck.lint_string("keys,en\nA,Hi\nA,Hello")
  assert_eq(results[0].code, "GODOT_DUPLICATE_KEY")
  assert_eq(results[0].line, 3)
}
```

The published release is [MoonLocCheck 0.1.0 on Mooncakes](https://mooncakes.io/docs/guo-xubiao/moonloccheck@0.1.0). In an existing MoonBit module, run `moon add guo-xubiao/moonloccheck@0.1.0` and add the root package to its `moon.pkg` imports (for example, `"guo-xubiao/moonloccheck" @moonloccheck`). A separate consumer module was tested against the public registry release on native, JavaScript and Wasm, with clean CSV and duplicate-key assertions.

### Install the published CLI

From a directory where you want a local binary (Linux example):

```sh
moon install guo-xubiao/moonloccheck/cmd/main@0.1.0 --bin ./bin
./bin/main --help
./bin/main --strict path/to/translations.csv
```

These commands use the published version, not a source checkout. The executable is currently named `main`. Anonymous installation and both successful and failing lint cases were verified on Linux. Published-package installation on Windows and macOS has not yet been tested; the source checkout's native CLI is independently verified on both platforms below. Final competition acceptance is separate from publication.

## Reproduce the tests

**Cross-platform verification:** [GitHub Actions run 52074665012](https://github.com/guo-xubiao/moonloccheck/actions/runs/52074665012) passed on Linux, Windows and macOS for source check, native tests, native build, real CLI execution and large-CSV diagnostics. Linux additionally checks JavaScript and Wasm targets and formatting. Godot runtime import evidence is collected separately on Linux; cross-platform CLI checks do not demonstrate cross-platform Godot runtime compatibility.

- `moon test --target native`, `moon test --target js`, `moon test --target wasm`
- `bash tests/cli.sh` (Linux, Bash and Python 3)
- `bash tests/engine.sh /path/to/Godot` (official Godot 4.6.3/4.7.2 Linux builds; scratch import with exact TranslationServer values, no production project data).
- `python3 tests/scale_regression.py` after native build: generate synthetic 10,000- and 50,000-row three-language CSV files and verify clean scans and three precisely located defects after multiline cells. Timings are observations only, not pass/fail speed thresholds. A published CLI can be used by passing its executable path.
- `python3 tests/corpus.py` after native build: additional independent CSV static checks. `python3 tests/engine_matrix.py /path/to/Godot` independently verifies the three-file engine corpus, with `--negative-probes` and `--batch-import` available to observe other engine behavior.

See [engine evidence](docs/ENGINE-EVIDENCE.md), including version provenance and known limitations. Language semantics follow the [Godot spreadsheet localization guide](https://docs.godotengine.org/en/4.7/tutorials/i18n/localization_using_spreadsheets.html) and [CSV importer documentation](https://docs.godotengine.org/en/4.7/classes/class_resourceimportercsvtranslation.html).

## 中文简介

MoonLocCheck 是 Godot 游戏本地化 CSV 的 MoonBit 静态质检工具。它在引擎导入之前发现编码、上下文重复、复数行结构、缺失翻译与占位符差异，通过 JSON 或文本报告提供定位，并可在 CI 中作为质量门禁。它不修改原表、不自动翻译，也不替代真实游戏验收。

## License and provenance

Apache-2.0. Project developed with disclosed AI assistance (design, code, tests and documentation); project owner reviews and is responsible for the submission. The shipped fixtures are synthetic and contain no personal or proprietary project data. NyaCSV is an external Apache-2.0 dependency; the Godot engine is only used for optional runtime verification (not bundled). Not affiliated with Godot or MoonBit.
