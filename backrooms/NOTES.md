# Notes

## How it works

- **The level.** `tools/level.calx` makes one floor plan of 60 by 60 blocks, which repeats in every direction. `tools/build.calx` writes it to `plugin/level.bin` and `plugin/level.calx`, and the plugin's world generator fills the dimension from them.
- **Light.** `tools/bake.calx` works out the light for the rooms and puts it in `pack/assets/backrooms/textures/block/level.png`. `terrain.fsh` and `level.glsl` look it up by world position: x and z modulo 60, floor at y 64. Move the rooms or change a wall and the light is wrong until `build.calx` has run.
- **Blocks.** The level is built of the plugin's own blocks, `nowhere:*`. A client only knows vanilla's, so it's shown each as a vanilla state that hardly ever occurs: mushroom stems with odd faces, campfires with a signal fire but no flame, powered iron trapdoors that are closed, and a tripwire that's attached, disarmed and powered at once. The pack draws those and leaves every other state as it is. They're set in `blocks()` in `tools/build.calx`.
- **The pack is only on in the level.** The plugin offers it when someone joins, so the client has the file, and takes it off again at once. It's put on as they slip and taken off as they leave.
- **The camcorder.** `pack/assets/minecraft/post_effect/end_of_frame.json` is the lamp glow, the lens, the sensor and the tape. The game runs `minecraft:end_of_frame` every frame by itself, so it's on for as long as the pack is.
- **The shaders.** `terrain.vsh` and `terrain.fsh` replace the game's own for all terrain, and draw everything but the level the way the game does. They include the game's shared shader files and contain none of its code.
- **Sounds.** The plugin plays the hum, the tape, the lamps that flicker and the far noises. The loops fade at both ends and overlap.
- **Size.** `tools/squeeze.calx` rounds off the grain in `level.png` before it's zipped, which halves it with no difference one can see. The file in `pack/` stays as it was made.

## What to look out for

- In a fragment shader, take `dFdx` and `dFdy` before any `if`. Inside one they gave dark dashes on far ceilings.
- The level is drawn only where neither `OIT` nor `OIT_ALPHA_ONLY` is defined, as it has nothing see-through.
- `own` is a reserved word in Calx.
- A mod that draws terrain with its own shaders, such as Sodium, probably won't use the ones in the pack. Not tested.
- The dimension uses the Nether's dimension type and the void's biome, as Calcite can't make a world with a plugin's own yet.
- The recordings are real ones, CC0, listed in `pack/CREDITS.md`. No Mojang sounds.

## Tested

The pack: NVIDIA on Windows and Linux, with Vulkan and OpenGL. Not tested: AMD or Intel graphics, macOS.

## The test client

`rig/` is a Fabric client that runs the scripts dropped in `in/` in its game folder: `shot`, `film`, `path`, `turn`, `tp` and others, all in `Rig.java`. Start it on the test server with `gradlew runClient -Phidden "-Pjoin=127.0.0.1:25996"`. `-Phidden` keeps its window off the screen and leaves the mouse alone. `-Pplayer=<name>`, `-Prig=<folder>` and `-Pfolder=<folder>` run a second one, with its own name, script folder and game folder. `tools/look.sh` takes the views in `tools/views.txt`. On Linux, `rig/display.sh` and `rig/client.sh` run it on a hidden display with sway.
