Players who get stuck inside a block slip out of the world and into the Backrooms: one endless level in its own dimension, which everyone on the server shares. Every place in the world leads to the same spot in there each time, so people who slip at the same place meet.

The level is offices for the most part. Some way in there are dead lamps, standing water, pools, hospital wards, a hotel and a cellar. It's seen through a camcorder.

- **Lifts** go to the kind of place you press the button for.
- **Doors** are locked, but for one in four. You walk through those into another part of the level.
- **Computers** can be used. They have a map, the nearest way out, files, telephones to ring and a message board.
- **Papers, boards, drawers and beds** have something to read.
- **The furniture** turns wrong the longer you stay: into walls, into the floor, or into something that shouldn't be there.
- **The Stitcher** has many legs and gets around on the floor, the walls and the ceiling. It stops while you look at it and comes nearer while you don't. If it gets hold of you, it eats you.
- The lamps go out now and then, and at times someone stands far off.

You get out by the wall you came in through, or by one of the ways out that are hidden in there.

## For server owners

- Players install nothing. The server offers them a resource pack when they join, about 30 MB. Whoever turns it down can't slip, and outside the Backrooms everything looks as it always does.
- Mark any block as a way in with `/nowhere mark`, such as a pad in a lobby, and give it settings of its own.
- A group can have a private level of its own, which is deleted once they've left. Other plugins can make those too.
- Whether people keep their items, what dying does, a time limit, building and each thing in there, the Stitcher too, are settings in `plugins/nowhere/config.toml`.
- Players with Sodium run `/sodium true` once.
- It's a native plugin, so it runs outside Calcite's sandbox. With `require-trusted-plugins=true`, add `nowhere` to `trusted-plugins`. There's a WebAssembly build that stays in the sandbox on [GitHub](https://github.com/ellipog/nowhere/releases/latest).

All settings and commands are in the [README](https://github.com/ellipog/nowhere#getting-in-and-out).

Nowhere is not affiliated with Mojang, Microsoft or the makers of any Backrooms film or game.
