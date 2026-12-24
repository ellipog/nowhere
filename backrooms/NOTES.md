# Notes

## How it works

- **The level.** It's laid out of 36 pieces of 24 by 24 blocks. A piece's side comes in a few kinds, which follow from where it is, and there's a piece for each way the four can be, so any two next to each other fit. `tools/level.calx` makes the pieces on one sheet, `tools/build.calx` writes them to `plugin/level.bin` and `plugin/level.calx`, and the plugin's world generator fills the dimension from them. `plugin/pieces.calx` says which piece is where. `include/pieces.glsl` has to say the same.
- **Light.** `tools/bake.calx` works out the light for the pieces and puts it in `pack/assets/backrooms/textures/block/level.png`. `terrain.fsh` and `level.glsl` look it up by where the piece at a place is on the sheet, with the floor at y 64. Change a wall and the light is wrong until `build.calx` has run.
- **Furniture.** Every piece comes bare and in three sets of furniture, by what its rooms could have been: offices, stores, a meeting room. `tools/furnish.calx` places them. `level.png` also has the shade each thing throws on the carpet.
- **Variations.** Most things are made from seeds, in `tools/things.calx`, so there are a few of each: a shelf's four boards have 11, 13, 9 and 7 things that can be on them, a clock 13 times. Each of those is a layer with models of its own, and the block state lists them. The game picks one of every layer by where the block is, the same for everyone. All layers of a block get the same random number and take its remainder, so their counts can't share a divisor, or their picks go together. `tools/picks.calx` picks as the game does.
- **Blocks.** The level is built of the plugin's own blocks, `nowhere:*`. A client only knows vanilla's, so it's shown each as a vanilla state that hardly ever occurs, such as mushroom blocks with odd faces, campfires with a signal fire but no flame, leaves about to fall, turtle eggs, end portal frames and tripwires that are attached, disarmed and powered at once. The pack draws those and leaves every other state as it is. They're set in `blocks()` in `tools/models.calx` and in `tools/furniture.calx`.
- **The furniture's light.** It's worked out per corner when the models are made, and hidden in their texture coordinates: a coordinate ends a quarter of a pixel in, plus some 256ths that hold three bits of light for each of two corners. `hide` in `tools/parts.calx` puts it there and `hidden_light` in `terrain.vsh` takes it out.
- **The pack is only on in the level.** The plugin offers it when someone joins, so the client has the file, and takes it off again at once. It's put on as they slip and taken off as they leave.
- **The camcorder.** `pack/assets/minecraft/post_effect/end_of_frame.json` is the lamp glow, the lens, the sensor and the tape. The game runs `minecraft:end_of_frame` every frame by itself, so it's on for as long as the pack is.
- **The shaders.** `terrain.vsh` and `terrain.fsh` replace the game's own for all terrain, and draw everything but the level the way the game does. They include the game's shared shader files and contain none of its code.
- **Sounds.** The plugin plays the hum, the tape, the lamps that flicker and the far noises. The loops fade at both ends and overlap.
- **Size.** `tools/squeeze.calx` rounds off the grain in `level.png` before it's zipped, with no difference one can see. The file in `pack/` stays as it was made.

## What to look out for

- In a fragment shader, take `dFdx` and `dFdy` before any `if`. Inside one they gave dark dashes on far ceilings.
- The level is drawn only where neither `OIT` nor `OIT_ALPHA_ONLY` is defined, as it has nothing see-through.
- `own` is a reserved word in Calx.
- A model can only reach from -16 to 32. The game drops the whole model if anything in it is further out, so `tools/parts.calx` stops the build. What's on a cupboard is in the upper block's model for that reason.
- The game cuts the dust of someone running, and of a broken block, out of the picture a model names as its `particle`. That has to be `dust.png`, which is empty. Out of `level.png` it's bits of everything.
- Chunks that were generated keep the level they were made with. Delete the dimension's folder in a test world after changing it.
- A mod that draws terrain with its own shaders, such as Sodium, probably won't use the ones in the pack. Not tested.
- The dimension uses the Nether's dimension type and the void's biome, as Calcite can't make a world with a plugin's own yet.
- The recordings are real ones, CC0, listed in `pack/CREDITS.md`. No Mojang sounds.

## Tested

In the game, with the furniture: NVIDIA on Windows. The pack before the furniture was also on Linux, with Vulkan and OpenGL. The game's own code reads all of the models and block states. Not tested: AMD or Intel graphics, macOS.

`tools/bot.calx` in the repo's folder is a player without a window. With it on a test server: slipping by command, by hidden spots and through other people's walls, the ways out, dying with `"stay"` and `"normal"`, turning the pack down, logging out in there, and `items` with full pockets and across a restart.

## The test client

`rig/` is a Fabric client that runs the scripts dropped in `in/` in its game folder: `shot`, `film`, `path`, `turn`, `tp` and others, all in `Rig.java`. Start it on the test server with `gradlew runClient -Phidden "-Pjoin=127.0.0.1:25996"`. `-Phidden` keeps its window off the screen. On Windows, start it through `rig/desk.calx`, which puts it on a desktop of its own, so it can't get at the mouse. `-Pplayer=<name>`, `-Prig=<folder>` and `-Pfolder=<folder>` run a second one, with its own name, script folder and game folder. `tools/look.sh` takes the views in `tools/views.txt`. On Linux, `rig/display.sh` and `rig/client.sh` run it on a hidden display with sway.

A script can also play someone: `act` starts it, and then `go`, `run`, `eyes`, `stare`, `fear`, `jolt`, `crouch` and `glance` say where they go, what they look at and how much they shake, all in `Act.java`. `films/lost.txt` is one. The sound goes to a file with OpenAL Soft's `wave` driver, set in a file that `ALSOFT_CONF` names. It starts over whenever the pack goes on or off.
