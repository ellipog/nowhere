# Notes

## How it works

- **The level.** It's laid out of 36 pieces of 24 by 24 blocks. A piece's side comes in a few kinds, which follow from where it is, and there's a piece for each way the four can be, so any two next to each other fit. `tools/level.calx` makes the pieces on one sheet, `tools/build.calx` writes them to `plugin/level.bin` and `plugin/level.calx`, and the plugin's world generator fills the dimension from them. `plugin/pieces.calx` says which piece is where. `include/pieces.glsl` has to say the same.
- **Light.** `tools/bake.calx` works out the light for the pieces and puts it in `pack/assets/backrooms/textures/block/level.png`. `terrain.fsh` and `level.glsl` look it up by where the piece at a place is on the sheet, with the floor at y 64. Change a wall and the light is wrong until `build.calx` has run.
- **Furniture.** Every piece comes bare and in eight sets of furniture, by what its rooms could have been: three for anywhere, two for a ward, and one each for the pools, a hotel and a cellar. `tools/furnish.calx` places them.
- **Areas.** Places about 176 blocks apart are of another kind: dead lamps, standing water, tiles, a ward, a hotel or a cellar. `area_at` in `include/pieces.glsl` and `kind_at` in `plugin/pieces.calx` say what's where and have to agree. The rooms are the same ones. Only what they're made of, their furniture and their lamps differ. Where one begins, the paper and the carpet are torn, by a noise in `level.glsl`.
- **Two passes.** The game draws a side of a model after the walls, in a pass of its own, if the part of the texture on it has a see-through pixel. `terrain.fsh` is compiled for that pass by itself, so `level.glsl` has everything about furniture behind `const bool furniture`, and the walls don't pay for it. `tools/marks.calx` puts one such pixel on every side of the furniture. Without them the furniture is drawn by the walls' half and looks flat, so `package.calx` checks they're still there.
- **Shade.** The furniture is also in the texture as boxes, at `BOXES` in `tools/art.calx`. `solids.glsl` goes through those near a place, for the shade of the lamps, of what shines nearby and in reflections. `tools/solids.calx` picks which boxes are worth it.
- **What shines by itself.** Signs, screens, machines, sconces, windows and fans light what's around them, in `glow.glsl`. The texture says which four are nearest to each block. There are only four numbers for the kinds, so a hotel and a cellar use them for things of their own, which `glow_kind` in `signs.glsl` sorts out.
- **Light for players and items.** The level's air is full of light blocks, whose level follows the baked light. `entity.fsh` and `item.fsh` turn that back into the level's light.
- **What the plugin tells the shaders.** Only that the lamps are out, through the darkening of the sky that a boss bar can ask for. `lightmap.fsh` keeps how far that has gone in two pixels of the lightmap, which the others read.
- **Time.** The shaders have the game's time, which starts over every 1200 seconds, so what repeats does it a whole number of times in that. A lift moves in rounds of 64 ticks: the plugin changes its blocks just before one begins, and `lift.glsl` knows how far the doors are from the time alone.
- **Moving parts.** Cables, fans and cameras are moved by `terrain.vsh`. A part says how it moves by how far off a whole pixel its picture is across. `moves.glsl` and `tools/parts.calx` have the same numbers.
- **Screens, windows, paintings and maps.** They're drawn by the shader, not pictures: `terminal.glsl` runs the programs in `tools/programs.calx`, `outside.glsl` draws what's behind a window, and `stuff.glsl` and `hotel.glsl` the rest.
- **Reflections.** `rays.glsl` follows one ray through the plan of the level, with the furniture's boxes in it. What needs one asks for it, and it's followed in one place in `level.glsl`.
- **The lifts.** From a room, the car behind the doors is only drawn. The one people ride in is 136 blocks over it. `plugin/lifts.calx` moves whoever walks into the hole up there, with the same place and look, and out at another lift.
- **The mirror in the car.** For whoever is in the car the glass is a hole. Behind it is one side, which `terrain.vsh` moves further in and makes 12 times as big, and `lift.glsl` draws on it what one sees in the glass. `plugin/mirror.calx` has a mannequin stand in between, on the other side of the glass, with the player's skin and pose.
- **Things to read.** `plugin/papers.calx` writes them as pages of a book, in the pack's fonts. What a paper says is picked by where it is. The sheet, the stamps and the photographs are letters of a font too.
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
- A loop over boxes or cells is only quick if there's one of it. A second one, or a branch that's never taken but has a loop in it, slows down every pixel of that pass. `view.calx` with `timing` says by how much.
- The server checks a block of the plugin's against the vanilla state it's shown as: how hard it is, its outline and more have to be the same. For a wrong outline it only says `bad_argument`.
- A book's page has 14 lines of 114 pixels, and 9 pixels to a line. `tools/note.calx` says what doesn't fit.
- A font's picture may not have an ascent over its height, or the game refuses the font.
- The driver crashed once as the test client started, before the pack was on. It started the next time.
- A model can only reach from -16 to 32. The game drops the whole model if anything in it is further out, so `tools/parts.calx` stops the build. What's on a cupboard is in the upper block's model for that reason.
- The game cuts the dust of someone running, and of a broken block, out of the picture a model names as its `particle`. That has to be `dust.png`, which is empty. Out of `level.png` it's bits of everything.
- Chunks that were generated keep the level they were made with. Delete the dimension's folder in a test world after changing it.
- Mods that draw terrain with their own shaders, such as Sodium, don't use the ones in the pack. `view.calx` with `plain` draws what's left. It hasn't been tried with Sodium itself.
- The dimension uses the Nether's dimension type and the void's biome, as Calcite can't make a world with a plugin's own yet. Where the level hasn't loaded one sees the Nether's fog, which is blue here. Coming out of a lift is a fade from black for that reason.
- The wall someone came in through lets them out as soon as they step into it, also by accident.
- The recordings are real ones, CC0, listed in `pack/CREDITS.md`. No Mojang sounds.

## Tested

In the game, on NVIDIA and Windows with Vulkan: slipping in and out through a wall, all the kinds of areas, the computers, papers, a vending machine, the lamps going out, the figure, and a ride in a lift. The pack before the furniture was also on Linux, with Vulkan and OpenGL. The game's own code reads all of the models, block states and fonts. Not tested: AMD or Intel graphics, macOS, Sodium.

`tools/bot.calx` in the repo's folder is a player without a window. With it on a test server: two people in one lift, a lift that was open as the server stopped, slipping by command, by hidden spots and through other people's walls, the ways out, dying with `"stay"` and `"normal"`, turning the pack down, logging out in there, and `items` with full pockets and across a restart.

## The test client

`rig/` is a Fabric client that runs the scripts dropped in `in/` in its game folder: `shot`, `film`, `path`, `turn`, `tp` and others, all in `Rig.java`. Start it on the test server with `gradlew runClient -Phidden "-Pjoin=127.0.0.1:25996"`. `-Phidden` keeps its window off the screen. On Windows, start it through `rig/desk.calx`, which puts it on a desktop of its own, so it can't get at the mouse. `-Pplayer=<name>`, `-Prig=<folder>` and `-Pfolder=<folder>` run a second one, with its own name, script folder and game folder. `tools/look.sh` takes the views in `tools/views.txt`. On Linux, `rig/display.sh` and `rig/client.sh` run it on a hidden display with sway.

A script can also play someone: `act` starts it, and then `go`, `run`, `eyes`, `stare`, `fear`, `jolt`, `crouch` and `glance` say where they go, what they look at and how much they shake, all in `Act.java`. `films/lost.txt` is one. The sound goes to a file with OpenAL Soft's `wave` driver, set in a file that `ALSOFT_CONF` names. It starts over whenever the pack goes on or off.
