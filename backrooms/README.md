# Backrooms

The resource pack for the Backrooms, for Minecraft 26.4.1, and the tools that make it and the level.

| Folder | What's in it |
| --- | --- |
| `pack/` | the resource pack: textures, models, shaders, sounds |
| `tools/` | what makes the rooms, the light, the textures, the models and the sounds |
| `source/` | what it's made from: the carpet scan and the sound recordings, all CC0, and the pictures of the furniture |
| `rig/` | the test client that takes the screenshots |
| `shots/` | new screenshots, not in git. The finished ones and a clip are on the [`media` branch](https://github.com/ellipog/nowhere/tree/media/screenshots/backrooms) |

## Changing it

`tools/serve.calx` in the repo's folder zips `pack/` for the plugin and starts a server with it, which is enough after editing a shader, a texture, a model or a sound.

From this folder:

- `calx run --release tools/build.calx` makes the level, its blocks, their models and the light. The rooms are in `tools/level.calx`, what's in them in `tools/furnish.calx`, the furniture itself in `tools/things.calx` and what's wrong with some of it in `tools/cursed.calx`. With `-- furniture` at the end it leaves the light as it is, which is quicker, and with `-- models` the whole texture.
- `calx run --release tools/look.calx -- desk phone` draws furniture by itself, eight variations of each, into `shots/look.png`. `-- all` draws everything, and `-- cursed` all of the furniture that isn't right.
- `calx run --release tools/view.calx` draws the rooms as they are in the pack, from the places in `tools/views.txt`. `-- near desk shelf:2` finds the first desk and the second shelf and draws those, into `shots/near.png`, and `-- at X Y Z YAW PITCH` draws a place, or several after each other. What else it can do is at the top of the file: film, put the lamps out, move a lift, say how long the graphics card takes, and draw it as it looks without the pack's shaders.
- `calx run --release tools/compile.calx` builds every shader with the game's own compiler, for each set of features the game does. It takes two seconds and finds what the game would refuse.
- `calx run --release tools/find.calx -- desk 20 30` lists the nearest desks to a place in the level.
- `calx run --release tools/swatches.calx -- rust drum` draws some of the furniture's materials, three times as big. `tools/laid.calx` writes commands that ask a server whether the level is laid as it should be.
- `calx run --release tools/paper.calx` makes the sheets people read, what's stamped on them and the fonts, and `tools/screen_font.calx` the letters on a computer's screen. `calx run --release print_papers.calx -- papers 20` in `plugin/` writes what papers say, and `tools/note.calx` draws that the way the game lays it out. It says which don't fit or have letters the fonts lack.
- `calx run --release tools/font.calx` makes the camcorder's letters.
- `calx run --release tools/stitcher.calx` makes the Stitcher's skin and the ten models its skeleton moves. `tools/shade.calx` makes what gets dark before the eyes of whoever it eats.
- `tools/sounds.sh` cuts the sounds. It needs ffmpeg and bash.
- `calx run --release tools/synth.calx` makes the sounds there are no recordings of.
- `calx run --release tools/package.calx` only zips the pack, into `plugin/pack.zip`.

The camcorder's picture is 4:3. To make it 16:9, set `VIDEO` in `pack/assets/camcorder/shaders/include/camera.glsl` to `854.0, 480.0` and change the widths in `pack/assets/minecraft/post_effect/end_of_frame.json` to match (640 to 854, 320 to 427, 160 to 213, 80 to 107, 40 to 54).

[`NOTES.md`](NOTES.md) says how it works and what to look out for.
