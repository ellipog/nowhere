[![The Stitcher hangs from the ceiling behind a player](https://raw.githubusercontent.com/ellipog/nowhere/media/stitcher/behind.jpg)](https://github.com/ellipog/nowhere/blob/media/stitcher/stitcher.mp4)

[Video of the Stitcher, 34 seconds with sound](https://github.com/ellipog/nowhere/blob/media/stitcher/stitcher.mp4)

- **The Stitcher** has many legs and gets around on the floor, the walls and the ceiling. It stops while you look at it and comes nearer while you don't. If it gets hold of you it eats you, and everyone near sees that. It turns up about once in 24 minutes. `/nowhere stitcher [player]` sends it.
- **The furniture** turns wrong the longer someone stays and the further they go, where nobody sees it: into walls, into the floor, or into something that shouldn't be there.
- The plugin is no longer switched off after a restart when the server stopped while someone was on their way in.

Both are on after the update. In `plugins/nowhere/config.toml`, `stitcher_eats = false` has the Stitcher only frighten people, `stitcher_minutes = 0` leaves it out, and `cursed = "never"` keeps the furniture as it was. Marked blocks can have their own `cursed` and `cursed_minutes`.

`nowhere.calcite` is the one to use. It needs Calcite 1.2, or a nightly from 27 December 2026 or later. On Calcite 1.0 and 1.1, stay on [1.0.0](https://github.com/ellipog/nowhere/releases/tag/v1.0.0).

Native plugins run outside Calcite's sandbox. With `require-trusted-plugins=true`, add `nowhere` to `trusted-plugins`. `nowhere-wasm.calcite` is the same plugin in the sandbox.
