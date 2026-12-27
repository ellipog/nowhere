- It's a native library now, for Linux and Windows on x64 and ARM64 and for macOS on ARM64. With 60 players going in and out it takes about a third less of each tick than 1.0.0.
- It holds far less memory, as the resource pack is no longer in its code.

`nowhere.calcite` is the one to use. It needs Calcite 1.2, or a nightly from 27 December 2026 or later. On Calcite 1.0 and 1.1, stay on [1.0.0](https://github.com/ellipog/nowhere/releases/tag/v1.0.0).

Native plugins run outside Calcite's sandbox. With `require-trusted-plugins=true`, add `nowhere` to `trusted-plugins`. `nowhere-wasm.calcite` is the same plugin in the sandbox.
