# Backrooms

The resource pack for the Backrooms, for Minecraft 26.4.1, and the tools that make it and the level.

| Folder | What's in it |
| --- | --- |
| `pack/` | the resource pack: textures, models, shaders, sounds |
| `tools/` | what makes the rooms, the light, the textures, the models and the sounds |
| `source/` | the carpet scan and the sound recordings it's made from, all CC0 |
| `rig/` | the test client that takes the screenshots |
| `shots/` | new screenshots, not in git. The finished ones and a clip are on the [`media` branch](https://github.com/ellipog/nowhere/tree/media/screenshots/backrooms) |

## Changing it

`tools/serve.calx` in the repo's folder zips `pack/` into the plugin and starts a server with it, which is enough after editing a shader, a texture, a model or a sound.

From this folder:

- `calx run --release tools/build.calx` makes the level, its blocks, their models and the light. The rooms are in `tools/level.calx`, and `plan.txt` shows them from above. With `-- models` at the end it leaves the light as it is, which is quicker.
- `calx run --release tools/hud.calx` makes the empty HUD pictures, and `tools/font.calx` the camcorder's letters.
- `tools/sounds.sh` cuts the sounds. It needs ffmpeg and bash.
- `calx run --release tools/package.calx` only zips the pack, into `plugin/pack.zip`.

The camcorder's picture is 4:3. To make it 16:9, set `VIDEO` in `pack/assets/camcorder/shaders/include/camera.glsl` to `854.0, 480.0` and change the widths in `pack/assets/minecraft/post_effect/end_of_frame.json` to match (640 to 854, 320 to 427, 160 to 213, 80 to 107, 40 to 54).

[`NOTES.md`](NOTES.md) says how it works and what to look out for.
