// Learn more about moon.mod configuration:
// https://docs.moonbitlang.com/en/latest/toolchain/moon/module.html
//
// To add a dependency, run this command in your terminal:
//   moon add moonbitlang/x
//
// Or manually declare it in `import`, for example:
// import {
//   "moonbitlang/x@0.4.6",
// }

name = "guo-xubiao/moonloccheck"

version = "0.1.0"

readme = "README.mbt.md"

repository = "https://github.com/guo-xubiao/moonloccheck"

license = "Apache-2.0"

keywords = [ "godot", "localization", "csv", "qa" ]

preferred_target = "native"

description = "Offline quality checks for Godot 4.6+ localization CSV files"

import {
  "moonbit-community/NyaCSV@0.3.4",
}
