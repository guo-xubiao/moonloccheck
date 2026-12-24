# Independent synthetic corpus

Contributed by Muse (AI-assisted), with no personal, real-world or proprietary project data. Independently checks 3 structurally valid and 14 intentionally problematic localization spreadsheets. `invalid_not_utf8.csv` deliberately contains invalid UTF-8 bytes; it is a test fixture, not text to repair.

Run `moon build --target native` then `python3 tests/corpus.py` from the repository root. The runner asserts actual process exit codes and stable diagnostic pairs; two quality-only issues are warnings under the default policy, and the `valid_basic.csv` fixture deliberately demonstrates a fallback warning. Do not interpret successful Godot import as a successful localization validation.
