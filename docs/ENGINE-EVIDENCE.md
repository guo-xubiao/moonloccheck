# Engine compatibility evidence

Verified in an isolated Linux cloud workspace on 2026-12-24, using the official unmodified Godot release binaries downloaded from `godotengine/godot-builds` and SHA-256 matched against GitHub release metadata. The repository contains only the synthetic fixture and verification script, no executable or user data.

| Release | Official binary SHA-256 | Engine readback |
|---|---|---|
| [4.6.3-stable](https://github.com/godotengine/godot-builds/releases/tag/4.6.3-stable) | `d0bc2113065e481c9c2c2b2c37daa4e8be3fe9e27f0ab9ab0b6096e9a37907f3` | 11/11, exit 0 |
| [4.7.2-stable](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable) | `cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4` | 11/11, exit 0 |

The two versions successfully imported `fixtures/godot/messages.csv` without error and the actual `TranslationServer` readback passed the exact expected values: two distinct French contexts, French custom plural 0/2, plain text and quoted comma, Russian 1/2/5/11, and Chinese 2. `bash tests/engine.sh <Godot executable>` creates a fresh temporary project, imports CSV then invokes the GDScript assertions and reports an actual exit status. The static linter reports zero errors and zero warnings for this positive fixture.

`locale_catalog.mbt` stores factual language identifiers and count-only data extracted through the public Godot `TranslationServer.get_all_languages()` / `get_plural_rules()` APIs. It does not copy engine source or evaluate plural expressions. On these releases, shared language plural rules matched; 4.6.3 had 615 language codes, 4.7.2 616 (`tok` was added). Known count mappings are 211 entries including selected region variants; missing rule information is treated as unknown rather than guessed. The tested legacy aliases `iw→he`, `in→id`, `no→nb`, and `en-US→en_US` are normalized for duplicate detection. Exact advanced locale variant and plural expression validation depends on the actual engine.

Local toolchain: MoonBit 0.1.20261218; 16 tests on native, JS and Wasm, 5 CLI process cases. No remote CI run is claimed here. Further negative-case runtime evidence and independent fixture review are in progress.

## Independent corpus extension (2026-12-24)

Muse supplied the synthetic `fixtures/independent` corpus and a separate TranslationServer assertion script. The original ZIP SHA-256 was `6d7fdc87b9fe52a5a1069e2d808116fb4b6b7575214eca18ff8a06d389a658e5`; the extracted corpus checksums matched its manifest. The independent script is preserved in `fixtures/independent_engine/run_acceptance.gd` with attribution here. The runner `tests/engine_matrix.py` reports import and runtime exit statuses separately and uses fresh temporary user data and project directories.

| Engine | Sequential import of three valid CSVs | Runtime exact checks | Original simultaneous import |
|---|---|---|---|
| 4.6.3 | 3/3 exit 0, no errors | 13/13, exit 0 | exit 0 |
| 4.7.2 | 3/3 exit 0, no errors | 13/13, exit 0 | signal 4 / exit 134 on retry; 13/13 readback nevertheless passed |

The 4.7.2 simultaneous import failure was observed twice in the isolated Linux environment: fatal index out-of-bounds / caller thread notification errors in the engine itself after generating translations. It is not a passing import. Sequential import of the same unchanged synthetic files worked, with no errors. This is an observed engine/environment interaction, not a confirmed upstream diagnosis; the existing single-table engine acceptance remains separate. `python3 tests/engine_matrix.py --batch-import <godot>` explicitly probes simultaneous behavior and exits nonzero on import failure; the default sequential mode checks every import and all readbacks.

The 14 malformed or quality-deficient CSVs each returned engine import exit 0 under both versions, even when values were undesirable. In particular, invalid UTF-8 produced replacement-character warnings, and an empty `en` cell triggered a 4.6.3 bucket-table error but no corresponding 4.7.2 `en.translation` resource. A valid basic table's empty translation fell back to the English text at runtime. The static linter's normal mode catches all 14 through diagnostics, while default warning-only quality issues can be elevated with `--strict` and an explicit source locale. These probes are observations, not claims that every engine behavior is a lint rule. Run `python3 tests/engine_matrix.py --negative-probes <godot>` to reproduce and inspect them.

As of this extension: 24 MoonBit tests on each native, JS and Wasm target; 7 CLI process checks; 17 independent static corpus checks. Real GitHub Actions run 6 passed on the plural grammar commit. Test code is AI-assisted (Dot and Muse) and fixture strings are synthetic.


## Exploratory Godot 4.8 batch-import stress (2026-12-26; not a support claim)

Godot 4.8 is **outside** the current MoonLocCheck 4.6/4.7 catalog and compatibility scope. This optional engine-only diagnostic generates 40 independent synthetic CSVs, each with 12 keys and two language columns (en and zh), imports them into a fresh scratch project, then reads **all 960 exact values** from their translation resources. It does not invoke the MoonLocCheck linter or edit any existing project.

On official Godot 4.8 stable Linux x86_64 (`4.8.stable.official.6b1d9928d`, binary SHA-256 `282e94c68452b889e85f8ce42bc08ddc3bab8fce0633c567ddd4856c02e1942a`), observed results with this probe:

| Import mode | Trial | Import exit (Python subprocess) | Resources / 80 | Exact values / 960 | Runtime exit |
|---|---|---:|---:|---:|---:|
| Engine default | 1 | -6 (signal) | 76 | 912 | 1 |
| Engine default | 2 | 0 | 80 | 960 | 0 |
| Single-threaded import | 1 | 0 | 80 | 960 | 0 |
| Single-threaded import | 2 | 0 | 80 | 960 | 0 |
| Single-threaded import (separate invocation) | 1 | 0 | 80 | 960 | 0 |

A previous, smaller readback probe of the same 40-file shape separately observed default-import failures (-6 and -11) and two successful single-threaded imports. The full-value probe above gives a stronger check and shows intermittent rather than universal failure. The only project setting changed between the full-value modes was `[editor]
import/use_multiple_threads=false`, documented in [Godot 4.8 ProjectSettings](https://docs.godotengine.org/en/4.8/classes/class_projectsettings.html). This is an observed mitigation **in these synthetic runs**, not a confirmed engine root cause, a guarantee for other projects, or an endorsement of Godot 4.8 compatibility. Do not hide nonzero import exits even when some or all resources can be read. A separate [closed/archived upstream report](https://github.com/godotengine/godot/issues/125712) is not a maintainer-confirmed diagnosis.

Reproduce with Python 3.11+ and a user-selected Godot executable:

```sh
python3 tests/engine_batch_probe.py /path/to/godot --mode both --trials 2 --output ./batch-probe
python3 tests/engine_batch_probe.py /path/to/godot --mode single --trials 1 --output ./batch-probe-single
```

Output directory must be new. The script saves independent import/runtime logs, binary hash, and JSON results. Its exit is nonzero for any failed trial, including a signaled import even if the runtime check passes. This diagnostic is deliberately not a required CI pass gate; default import may fail intermittently. The reported results are for Linux only (no editor UI, macOS, Windows or production data). Machine-readable observed summaries: [two trials each](engine-batch-4.8-observed.json) and [separate single-threaded trial](engine-batch-4.8-single-observed.json).
