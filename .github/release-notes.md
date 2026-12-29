Fixes to how the Stitcher and the furniture that turns wrong look:

- The Stitcher throws real shade on the floor and the walls, in the shape of its body and legs. It had round blobs under it, on the ceiling too.
- Furniture that has turned wrong throws the shade of what it is now. It had that of the furniture it was before, or none.
- Furniture is lit by what stands around it, also once some of that has turned.
- Wet floors mirror furniture as it is. It was see-through in there, and showed what it was before it turned.
- Stains on the carpet no longer end in a straight line where a flooded area begins.

Rooms full of furniture in flooded areas take the graphics card a little longer, about 1 ms a frame.

`nowhere.calcite` is the one to use. It needs Calcite 1.2, or a nightly from 27 December 2026 or later. On Calcite 1.0 and 1.1, stay on [1.0.0](https://github.com/ellipog/nowhere/releases/tag/v1.0.0).

Native plugins run outside Calcite's sandbox. With `require-trusted-plugins=true`, add `nowhere` to `trusted-plugins`. `nowhere-wasm.calcite` is the same plugin in the sandbox.
