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

name = "kupas/gamcp"

version = "0.1.6"

readme = "README.mbt.md"

repository = "https://github.com/tomasky/gamcp"

license = "Apache-2.0"

keywords = [ ]

preferred_target = "native"

description = "Google Analytics MCP server written in MoonBit, with stdio and Streamable HTTP transports."

import {
  "moonbitlang/async@0.22.11",
}
