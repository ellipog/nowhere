# Backrooms

A resource pack and a map for Minecraft 26.4.1. No mods, no server.

`dist/` isn't in git. The steps under "To build everything again" make it:

- `dist/The Backrooms/`: the map, with the pack inside. Put it in `saves/`.
- `dist/Backrooms.zip`: the pack on its own.
- `dist/Camcorder.zip`: only the camcorder, always on, for any world.

In the map, hotbar slot 1 is the camcorder. Any other slot is your own eyes.

## Changing it

| Folder | What's in it |
| --- | --- |
| `pack/` | the Backrooms pack: textures, models, the lighting shader, sounds |
| `camcorder/` | the camcorder effect |
| `map/` | the map's data pack |
| `tools/` | what makes the texture, the light, the models, the rooms and the map |
| `source/` | the carpet scan and the sound recordings it's made from, all CC0 |
| `rig/` | the test client that takes the screenshots |
| `shots/` | new screenshots, not in git. The finished ones and a clip are on the [`media` branch](https://github.com/ellipog/nowhere/tree/media/screenshots/backrooms) |

Shaders, textures, sounds and models can be edited in `pack/` and `camcorder/` as they are. To see changes in the game with F3+T:

1. Link both folders into the game's `resourcepacks/`. On Windows, in that folder in `cmd`:
   ```
   mklink /J backrooms C:\path\to\backrooms\pack
   mklink /J camcorder C:\path\to\backrooms\camcorder
   ```
2. Turn both on, with backrooms above camcorder. The other way round, the camcorder is always on.
3. Put a copy of the map in `saves/` and delete its `resourcepacks` folder. Otherwise the pack inside the map wins.

To build everything again, from this folder, on Windows or Linux:

1. `calx run --release tools/build.calx` makes the texture, models and plan. The rooms are in `tools/level.calx`.
2. `calx run --release tools/map.calx` builds the world with a vanilla server. It needs Java 25. The first time, it downloads the server from Mojang and accepts its EULA.
3. `calx run --release tools/package.calx` puts everything in `dist/`.

Step 1 is only for the rooms, blocks and lamp light, and step 2 only for the rooms and the data pack. After editing a shader or a sound, step 3 is enough, but it needs a map from step 2.

`tools/hud.calx`, `tools/font.calx` and `tools/camera.calx` make the hidden HUD, the camcorder's letters and the camcorder item. `tools/sounds.sh` cuts the sounds, and needs ffmpeg and bash.

The camcorder's picture is 4:3. To make it 16:9, set `VIDEO` in `camcorder/assets/camcorder/shaders/include/camera.glsl` to `854.0, 480.0` and change the widths in both post effect files to match (640 to 854, 320 to 427, 160 to 213, 80 to 107, 40 to 54).

`NOTES.md` says how it works and what to look out for.
