# Notes

## How it works

- **Light.** `tools/bake.calx` works out the light for the rooms in `tools/level.calx` and puts it in `pack/assets/backrooms/textures/block/level.png`. `terrain.fsh` and `level.glsl` look it up by world position: x and z modulo 60, floor at y 64. Move the rooms or change a wall and the light is wrong until `build.calx` has run and the map is built again.
- **Blocks.** Walls and ceilings are mushroom stem states, the carpet is yellow wool, chairs are campfire states, fallen tiles and cables are iron trapdoor states, and lit lamps are froglights. With the pack on, these look like the Backrooms in every world.
- **Plain eyes.** `pack/assets/minecraft/post_effect/end_of_frame.json` is the lamp glow. The game runs `minecraft:end_of_frame` every frame by itself, so no command is needed.
- **Camcorder.** The effect is `camcorder:camcorder`. The map's data pack turns it on with `/posteffect add` while the item is held, and off with `/posteffect remove`. `camcorder/assets/minecraft/post_effect/end_of_frame.json` is the same file, which makes `Camcorder.zip` always on. Keep the two the same.
- **The item** is a `minecraft:trial_key` with `item_model="camcorder:camcorder"`.
- **Endless rooms.** The 60x60 level is placed 5 by 5 times, and `tick.mcfunction` moves a player 60 blocks back when they pass the edge.
- **Sounds.** The hum, the tape and the far noises are started by the data pack. The loops fade at both ends and overlap.

## What to look out for

- In a fragment shader, take `dFdx` and `dFdy` before any `if`. Inside one they gave dark dashes on far ceilings.
- `own` is a reserved word in Calx.
- The recordings are real ones, CC0, listed in `pack/CREDITS.md`. No Mojang sounds.
- The log line `Unable to play unknown or empty soundEvent: minecraft:music.game` is harmless.

## Tested

The pack: NVIDIA on Linux, with Vulkan and OpenGL. Not tested: AMD or Intel graphics, the game on Windows or macOS, and a server sending the pack.

The build steps: Linux and Windows, which give the same pack. The test client has only run on Linux.

## On a server

`dist/Backrooms.zip` has everything a player needs, effects too. The server has to do what `map/datapack` does: place the same rooms at y 64, give the camcorder, run `/posteffect` for whoever holds it, and start the sounds. Send the pack as a player enters and remove it as they leave, since it changes the HUD, the menus and the blocks above everywhere.

On Calcite, a plugin can host the pack with `publish_pack` (`docs/plugins/resource-packs.md`), run `/posteffect` with `command_run_console`, and would probably send the prompt itself as a raw packet.

## The test client

`rig/` is a Fabric client that runs the scripts dropped in `rig/in/`: `shot`, `film`, `path`, `turn`, `tp` and others, all in `Rig.java`. Put the map in `rig/run/saves/` and start it with `gradlew runClient "-Pworld=The Backrooms"`. `tools/look.sh` takes the views in `tools/views.txt`. `rig/display.sh` and `rig/client.sh` run it on a hidden display, on Linux with sway.
