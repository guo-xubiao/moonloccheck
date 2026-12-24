# Engine compatibility evidence

Verified in an isolated Linux cloud workspace on 2026-12-24, using the official unmodified Godot release binaries downloaded from `godotengine/godot-builds` and SHA-256 matched against GitHub release metadata. The repository contains only the synthetic fixture and verification script, no executable or user data.

| Release | Official binary SHA-256 | Engine readback |
|---|---|---|
| [4.6.3-stable](https://github.com/godotengine/godot-builds/releases/tag/4.6.3-stable) | `d0bc2113065e481c9c2c2b2c37daa4e8be3fe9e27f0ab9ab0b6096e9a37907f3` | 11/11, exit 0 |
| [4.7.2-stable](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable) | `cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4` | 11/11, exit 0 |

The two versions successfully imported `fixtures/godot/messages.csv` without error and the actual `TranslationServer` readback passed the exact expected values: two distinct French contexts, French custom plural 0/2, plain text and quoted comma, Russian 1/2/5/11, and Chinese 2. `bash tests/engine.sh <Godot executable>` creates a fresh temporary project, imports CSV then invokes the GDScript assertions and reports an actual exit status. The static linter reports zero errors and zero warnings for this positive fixture.

`locale_catalog.mbt` stores factual language identifiers and count-only data extracted through the public Godot `TranslationServer.get_all_languages()` / `get_plural_rules()` APIs. It does not copy engine source or evaluate plural expressions. On these releases, shared language plural rules matched; 4.6.3 had 615 language codes, 4.7.2 616 (`tok` was added). Known count mappings are 211 entries including selected region variants; missing rule information is treated as unknown rather than guessed. The tested legacy aliases `iw→he`, `in→id`, `no→nb`, and `en-US→en_US` are normalized for duplicate detection. Exact advanced locale variant and plural expression validation depends on the actual engine.

Local toolchain: MoonBit 0.1.20261218; 16 tests on native, JS and Wasm, 5 CLI process cases. No remote CI run is claimed here. Further negative-case runtime evidence and independent fixture review are in progress.
