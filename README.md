<p>
  <img alt="Nowhere" src="assets/logo/nowhere-banner.jpg" width="100%">
</p>

A plugin for [Calcite](https://calcitemc.com) Minecraft servers. It adds strange places players can slip into. The only one so far is the Backrooms: one endless level in its own dimension, shared by everyone on the server.

It works with Minecraft 26.4.1 and nothing to install for players. The Backrooms need a resource pack, which the server sends. A player who turns it down can't slip.

![The Backrooms](https://raw.githubusercontent.com/ellipog/nowhere/media/screenshots/backrooms/eyes-first.png)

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
| `time_limit` | `0` | minutes until you're back by yourself |
| `dying` | `"stay"` | `"stay"` puts you back where you came in, `"leave"` takes you out, `"normal"` is a death |
| `items` | `"keep"` | `"wait"` has you come in with nothing on you, and gives it all back when you're out |
| `building` | `false` | everyone can break and place blocks in there |
| `ask_at_join` | `true` | ask for the resource pack at join, not at the first slip |
| `question` | | what the question says |

| Command | Who | |
| --- | --- | --- |
| `/nowhere in [player] [spot]` | `nowhere.admin` | sends someone in |
| `/nowhere out [player]` | `nowhere.admin` | takes them out |
| `/nowhere who` | `nowhere.admin` | who's in there, where, and for how long |
| `/nowhere mark [spot] [x y z]` | `nowhere.admin` | makes a block, or the one you look at, one that people slip through |
| `/nowhere unmark [x y z]`, `/nowhere marks` | `nowhere.admin` | takes that away again, and lists the marked blocks around you |
| `/nowhere spot <name>` | `nowhere.admin` | names the wall you stand in front of in the level |
| `/nowhere spots`, `/nowhere unspot <name>` | `nowhere.admin` | lists the names, and takes one away |
| `/mywalls <true\|false>` | everyone | whether others can use the walls you came in through |

Operators have `nowhere.admin`. The console can run `in`, `out`, `who`, `spots` and `unspot`.

Marked blocks with the same spot lead to the same place in the level. That's the wall somebody named, or one of its own if nobody did.

`stuck_in_a_block` and `dying` need a Calcite nightly from 2026-12-24 or later. Older ones don't tell plugins about damage.

## Building it

You need [Calx](https://calxlang.com), and `wasm-ld` from LLVM on your `PATH`. From this folder:

1. `calx run --release tools/setup.calx` gets a Calcite nightly and its plugin SDK, into `run/`.
2. `calx run --release tools/serve.calx` builds the resource pack and the plugin, and starts a test server with them on `127.0.0.1:25996`. The first time, it stops until you've agreed to Minecraft's EULA in `run/test/eula.txt`.

To only build it, run `calx run --release tools/serve.calx -- build`. That makes `run/plugin/nowhere.wasm` and `nowhere.toml`, which go in a server's `plugins/` folder.

`plugin/` is the plugin, and [`backrooms/`](backrooms/README.md) is the resource pack with the tools that make it.

## License

[MIT](LICENSE). The recordings and the carpet scan are CC0, listed in the [credits](backrooms/pack/CREDITS.md).

Nowhere is not affiliated with Mojang, Microsoft or the makers of any Backrooms film or game.
