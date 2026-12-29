<p>
  <img alt="Nowhere" src="assets/logo/nowhere-banner.jpg" width="100%">
</p>

A plugin for [Calcite](https://calcitemc.com) Minecraft servers. It adds strange places players can slip into. The only one so far is the Backrooms: one endless level in its own dimension, which everyone on the server shares unless you give groups [their own](#private-levels).

It works with Minecraft 26.4.1 and nothing to install for players. The Backrooms need a resource pack, which the server sends. It stays on, so nobody waits for it later, and everything outside the Backrooms looks as it always does. A player who turns it down can't slip.

![The Backrooms](https://raw.githubusercontent.com/ellipog/nowhere/media/screenshots/backrooms/eyes-first.png)

## Installing it

It needs Calcite 1.2, or a nightly from 27 December 2026 or later. On Calcite 1.0 and 1.1, use [Nowhere 1.0.0](https://github.com/ellipog/nowhere/releases/tag/v1.0.0).

Download `nowhere.calcite` from the [newest release](https://github.com/ellipog/nowhere/releases/latest), put it in the server's `plugins/` folder and restart, or run `/plugin install nowhere` once it's in Calcite's plugin store.

It's a native library for Linux and Windows on x64 and ARM64, and for macOS on ARM64. Native plugins run outside Calcite's sandbox. With `require-trusted-plugins=true` in `calcite.properties`, add `nowhere` to `trusted-plugins`. To keep it in the sandbox, use `nowhere-wasm.calcite` from the same release instead, which takes about half as much again of each tick.

Players download the resource pack from the server itself, about 30 MB. Behind Velocity or another proxy, set `plugin-resource-pack-url` in `calcite.properties`, or nobody can get it.

To try it, run `/nowhere in` as an operator.

With many players it does less for each of them, so it stays within the 10 ms a tick Calcite gives a plugin. That was tried with 80 players spread out in the level. On a slow machine, or with more than that, give it more time in `plugins/capabilities.toml`, or Calcite turns it off when it takes too long too often:

```toml
[plugins.nowhere]
tick-budget-ms = 20
```

## Getting in and out

Every place in a world belongs to a slip, and each slip always comes out at the same spot in the level. People who slip at the same place meet, and everyone else in there can be walked to.

The settings are in `plugins/nowhere/config.toml`:

| Setting | Default | |
| --- | --- | --- |
| `stuck_in_a_block` | `true` | getting stuck inside a block makes you slip |
| `at_random_hours` | `0.0` | slip for no reason, about once in this many hours |
| `hidden_spots` | `0` | one spot to slip on in every square of this many blocks |
| `never_from` | `[]` | worlds nobody slips out of |
| `back_through_the_wall` | `true` | the wall you came in through takes you back |
| `other_peoples_walls` | `true` | so do other people's, to where they came from |
| `exits_to_find` | `true` | some walls without skirting are ways out |
| `private` | `"nobody"` | who gets a [private level](#private-levels) when they slip: `"nobody"`, `"each"` or `"group"` |
| `group_seconds` | `15` | with `"group"`, how long others can follow the first one for |
| `private_minutes` | `5` | how long a private level is kept for when everyone in it has quit |
| `time_limit` | `0` | minutes until you're back by yourself |
| `dying` | `"stay"` | `"stay"` puts you back where you came in, `"leave"` takes you out, `"normal"` is a death |
| `items` | `"keep"` | `"wait"` has you come in with nothing on you, and gives it all back when you're out |
| `building` | `false` | everyone can break and place blocks in there, not only admins after `/nowhere build` |
| `lights_out_minutes` | `40.0` | the lamps go out for up to 75 seconds, about once in this many minutes |
| `figure_minutes` | `15.0` | someone stands far off, about once in this many minutes |
| `stitcher_minutes` | `24.0` | the Stitcher turns up near someone about once in this many minutes, or never with `0` |
| `stitcher_eats` | `true` | the Stitcher eats whoever it catches, and they die as `dying` says. With `false` it only frightens people |
| `cursed` | `"grows"` | the furniture is right when you come in, and with `"grows"` more and more of it turns wrong the longer you stay and the further you go, where nobody sees it. With `"always"` all has turned from the start, and with `"never"` nothing does |
| `cursed_minutes` | `20.0` | minutes until everything has turned that can, or down to half of that for those who go far |
| `almond_water` | `true` | the machines sell a bottle to each player every five minutes |
| `computers` | `true` | people can use the computers that are on |
| `papers` | `true` | papers, boards, drawers and beds have something to read |
| `lifts` | `true` | people can call the lifts and ride them |
| `doors` | `true` | some doors open, onto a place somewhere else in the level |
| `highlights` | `true` | what you can use lights up while you look at it |
| `transitions` | `["through_the_ground", "power_cut"]` | how people get in and out, one of them at random: `"collapse"`, `"through_the_ground"`, `"backwards"`, `"blink"`, `"dropped_camera"`, `"eaten_tape"`, `"power_cut"`, `"tunnel"`, `"wallpaper"`, `"flicker"`. With none there's just static |
| `ask_at_join` | `true` | send the resource pack at join, not at the first slip |
| `sodium_hint` | `true` | tell players once that there's `/sodium` |
| `question` | | what the question says |

| Command | Who | |
| --- | --- | --- |
| `/nowhere in [player] [spot]` | `nowhere.admin` | sends someone in |
| `/nowhere out [player]` | `nowhere.admin` | takes them out |
| `/nowhere private <group> [player] [spot]` | `nowhere.admin` | sends someone into a group's [private level](#private-levels) |
| `/nowhere close <group>` | `nowhere.admin` | takes everyone out of it and deletes it |
| `/nowhere who` | `nowhere.admin` | who's in there, where, and for how long |
| `/nowhere mark [spot] [x y z]` | `nowhere.admin` | makes a block, or the one you look at, one that people slip through |
| `/nowhere unmark [x y z]`, `/nowhere marks` | `nowhere.admin` | takes that away again, and lists the marked blocks around you |
| `/nowhere set <setting> <value> [x y z]` | `nowhere.admin` | gives a marked block a [setting of its own](#marked-blocks) |
| `/nowhere build` | `nowhere.admin` | lets you break and place blocks in the level, until you run it again |
| `/nowhere spot <name>` | `nowhere.admin` | names the wall you stand in front of in the level |
| `/nowhere spots`, `/nowhere unspot <name>` | `nowhere.admin` | lists the names, and takes one away |
| `/nowhere dark [seconds]` | `nowhere.admin` | puts the lamps out everywhere in there, or on again with 0 |
| `/nowhere figure [player]` | `nowhere.admin` | has the figure turn up for someone |
| `/nowhere stitcher [player]` | `nowhere.admin` | has the Stitcher come for someone |
| `/nowhere wipe` | `nowhere.admin` | empties the message board on the computers |
| `/nowhere try <transition> [player]` | `nowhere.admin` | has someone get in and out in one of the `transitions`, until they quit |
| `/mywalls <true\|false>` | everyone | whether others can use the walls you came in through |
| `/sodium <true\|false>` | everyone | draws the rooms right in a game with [Sodium](#sodium) |

Operators have `nowhere.admin`. The console can run `in`, `out`, `private`, `close`, `who`, `spots`, `unspot`, `dark`, `figure`, `stitcher`, `wipe` and `try`.

### Marked blocks

Marked blocks with the same spot lead to the same place in the level. That's the wall somebody named, or one of its own if nobody did.

A marked block can have settings of its own, which go before those in the file for whoever slips there, until they're out: `private`, `group_seconds`, `time_limit`, `dying`, `items`, `back_through_the_wall`, `other_peoples_walls`, `exits_to_find`, `building`, `cursed` and `cursed_minutes`. All blocks around with the same spot get them too, and so does one that's marked later. `default` takes a setting away.

So a pad in a lobby can send each group into a level of its own for 20 minutes, while the rest of the server shares one:

```
/nowhere mark pad1
/nowhere set private group
/nowhere set time_limit 20
/nowhere set back_through_the_wall false
/nowhere set dying normal
```

Give each pad its own spot, or groups on two pads close together become one. If nobody named that spot in the level, a private level begins somewhere new every time.

## Private levels

One player or a group can have a level to themselves, for an extraction game for example. Nobody else gets in. Once they've all left, it's deleted with everything in it, and the next ones get a new one that begins somewhere else.

With `private = "each"` everyone who slips gets their own. With `"group"` those who slip at the same place within `group_seconds` of the first share one, so a group can walk onto a marked block together.

Or leave the setting at `"nobody"` and send people in with a command. It takes any word for the group, and makes the level if that group has none:

```
/nowhere private red Ada
/nowhere private red Bo
execute as @a[team=red] run nowhere private red @s
```

- Someone who leaves can't go back unless they're sent in again. Someone who quits can, as long as the level is there: for as long as others are in it, and `private_minutes` after that. After a restart they have as long.
- Players with `nowhere.admin` can teleport into any of them.
- The board, the telephones and the lamps are each level's own.
- There can be 64 at a time. Past that nobody gets a new one until another is deleted, which is about ten seconds after the last one left.

### From another plugin

The service `levels` does the same for other plugins, and there are events for who comes and goes. Declare what you use, as [Calcite's docs](https://calcitemc.com/docs/services) describe:

```calx
@service_fn(service: "levels", version: "1.0.0", index: 0, answer: "bool")
pub struct LetIn {
    pub player: Uuid = Uuid {}
    pub group: String = ""
    pub spot: String = ""
}

@service_fn(service: "levels", version: "1.0.0", index: 1, answer: "bool")
pub struct Take {
    pub player: Uuid = Uuid {}
}

@service_fn(service: "levels", version: "1.0.0", index: 2, answer: "bool")
pub struct Close {
    pub group: String = ""
}

@service_fn(service: "levels", version: "1.0.0", index: 3, answer: "Level")
pub struct Find {
    pub group: String = ""
}

@nbt
pub struct Level {
    pub world: String = ""
    pub open: bool = false
    pub x: i32 = 0
    pub y: i32 = 0
    pub z: i32 = 0
    pub players: List<Uuid> = []
}
```

Call them with a `GlobalCtx`. They answer `false` when there was nothing to do, or when someone can't be let in. `Find` gives the world, and where in it they start.

| Event | Fields | |
| --- | --- | --- |
| `nowhere:slip` | `player`, `group` | someone is about to slip, and cancelling it keeps them where they are |
| `nowhere:entered` | `player`, `world`, `group` | they're in a level |
| `nowhere:left` | `player`, `world`, `group`, `how` | they're out of it, by `"exit"`, `"wall"`, `"death"`, `"time"`, `"command"`, `"closed"`, or `""` for anything else |
| `nowhere:opened` | `world`, `group`, `x`, `y`, `z` | a private level is there and still empty, so it can be filled |
| `nowhere:closed` | `world`, `group` | it's deleted |

`group` is empty in the shared level and in those the setting makes. The first three come with a `RegionCtx`, the others with a `GlobalCtx`.

## What's in there

The level is offices for the most part. Some way in there are places with dead lamps, standing water, pools, hospital wards, a hotel and a cellar.

- **Computers** can be used. One that's off goes on with a click, and stays on. The next click takes you up to the screen. The wheel picks, a click opens, sneaking goes back and gets you up again, and what you write in the chat is typed in. There's a map of the walls around, the nearest way out, files, telephones to ring, a message board that everyone in there shares, and the lamps.
- **Papers, boards, drawers and beds** have something to read: memos, time sheets, letters, photographs and maps. You hold it up in front of you until you click again or walk off. The same one always says the same.
- **Lifts** come when someone presses the button beside them. Inside there's a button for the hotel, the ward, the pools, the offices and the cellar, and the doors open on another lift of that kind somewhere else in the level.
- **Doors** are locked, but for one in four. Through one of those you see another part of the level, mostly of a different kind, and you can walk there. There's only a wall behind you then. A door shuts by itself after 13 seconds.
- **Phones, machines, fuse boxes and valves** answer a click.
- **The furniture** turns while nobody looks: into walls, into the floor, or into something that shouldn't be there. If there are others near, the one who has been in there for longest decides how much of it has.
- **The Stitcher** gets around on the floor, the walls and the ceiling. It stops while you look at it and comes nearer while you don't. If it gets hold of you it eats you, and everyone near sees that.

[![The Stitcher hangs from the ceiling behind a player](https://raw.githubusercontent.com/ellipog/nowhere/media/stitcher/behind.jpg)](https://github.com/ellipog/nowhere/blob/media/stitcher/stitcher.mp4)

[Video of the Stitcher, 34 seconds with sound](https://github.com/ellipog/nowhere/blob/media/stitcher/stitcher.mp4)

### Sodium

The pack draws the level with its own terrain shaders. Mods that draw terrain themselves, such as Sodium, don't use those, and everything looks like plain yellow rooms. A player who has one runs `/sodium true` once. The rooms, the light, the water and the reflections are right then. They have the resource pack only while they're in the Backrooms, which takes a loading screen on the way in and out. Furniture is simpler: clocks have no hands, windows no view, and there are small nicks in door frames.

## Building it

You need [Calx](https://calxlang.com). From this folder:

1. `calx run --release tools/setup.calx` gets the newest Calcite and its plugin SDK, into `run/`.
2. `calx run --release tools/serve.calx` builds the resource pack and the plugin, and starts a test server with them on `127.0.0.1:25996`. The first time, it stops until you've agreed to Minecraft's EULA in `run/test/eula.txt`.

To only build it, run `calx run --release tools/bundle.calx`. That makes `run/plugin/nowhere.calcite` for the system you're on, which goes in a server's `plugins/` folder. With `-- wasm` it makes `nowhere-wasm.calcite`, which needs `wasm-ld` from LLVM on your `PATH`. `calx run --release tools/try.calx` then starts a new server with the first and has a player go in and out.

`plugin/` is the plugin, and [`backrooms/`](backrooms/README.md) is the resource pack with the tools that make it.

## License

[MIT](LICENSE). The recordings and the carpet scan are CC0, listed in the [credits](backrooms/pack/CREDITS.md).

Nowhere is not affiliated with Mojang, Microsoft or the makers of any Backrooms film or game.
