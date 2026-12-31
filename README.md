# Freestyle for IW4x

A movement mod for Modern Warfare 2 on [IW4x](https://github.com/iw4x/iw4x-client). Record a route, race it against its best run, and link moves for a flow score. It is inspired by [Freestyle](https://hyperline.gg/mods/freestyle), the Deadlock mod by Daniel Kapadia.

## Features

- **Routes.** Record any path as a route, with optional checkpoints. Everyone on the server can race it. Each route keeps its ten best times.
- **Ghost and path line.** The best run plays along with you, and a green line shows the original recording.
- **Route map.** All routes on a map of the level, in three lists: Official, Server and Mine. Hover a number to watch a flyover of the route, click it to race.
- **Author times.** Every route keeps the time of its first recording as a time to beat. Checkpoints and finishes count when you land and stay up on them.
- **Flow score.** Strafes, bounces, RPG jumps, shotgun jumps and knife lunges add points. Linking different moves raises the multiplier.
- **Classes.** Pick any class of the game, your own ones too. A route keeps the whole class of its author, and everyone who races it gets that class.
- **Fair runs.** A time only counts if your `com_maxfps` never was above that of the author, and a route without a bounce can't be done with one. Other runs go on as usual, without being saved.
- **Bots.** Place enemy bots to lunge at, and shotgun jump bots that push you when you shoot them. They take no player slots, except on maps without care packages.
- **Keys and speed** on screen.
- Bounces and rocket jumps are on, falls don't hurt, ammo doesn't run out, and you spawn as soon as you pick a team.

## Install

You need the 64-bit version of IW4x.

1. Get `z_freestyle.iwd` and `mod.ff`: run `python3 build.py` (any Python 3), which puts both in `build/freestyle/`.
2. Copy that `freestyle` folder into the `mods` folder of your IW4x install.
3. Load the mod from the Mods menu, or start the game with `+set fs_game mods/freestyle`.

## Controls

| Key | What it does |
| --- | --- |
| Action slot 1 (N) | Menu |
| Action slot 2 (5) | Back to the last checkpoint, or to the start without one |
| Action slot 3 (3) | Save this place: a checkpoint while recording, a practice spot when you're not on a route |
| Action slot 4 (4) | Back to the start, or to the practice spot |

The keys in brackets are the game's defaults, and you can change them under Options > Freestyle. With a grenade launcher or a shotgun under your weapon, action slot 3 switches to that instead, but the menu can save the place too.

You can only set checkpoints while you stand on the ground. To finish a recording, open the menu on the ground too. The clock stops, and you can save the route, start over, discard the recording or close the menu to go on.

Going back to a checkpoint puts you there standing still, looking the way you did, like a fresh spawn. The clock keeps running, and each time is saved with its number of respawns. The line and the ghost only show the sections that worked.

Under Options > Freestyle, or with 5 in the menu, you can also:

- turn off the ghost, the path line, and the keys and speed
- set how solid the path line is, from 10 to 100%
- show your speed as a number, or also as a graph of the last 6 seconds
- hide the game's own HUD except the minimap ("Clean screen", on by default)

On the route map, 1, 2 and 3 switch lists and 0 deletes a route (you can delete your own, the host can delete any). The host can press F to make a route official.

## Server settings

| Dvar | Default | What it does |
| --- | --- | --- |
| `fs_weapons` | `rpg beretta_tactical` | Weapons of players who didn't pick a class, the last one in hand |
| `fs_classes` | `1` | Players can pick a class; `0` leaves everyone with `fs_weapons` outside of routes |
| `fs_shotgun` | `spas12` | Shotgun for routes and bots with shotgun jumps |
| `fs_bounces` | `1` | Turns bounces on (`bg_bounces`); `0` leaves them alone |
| `fs_rocketjump` | `1` | Turns rocket jumps on (`bg_rocketJump`); `0` leaves them alone |
| `fs_collision` | `0` | Players go through each other (`bg_playerCollision`, `bg_playerEjection`); `1` leaves that alone |
| `fs_respawn` | `1` | Going back is a fresh spawn, without the slowdown of the last jump or fall; `0` only moves the player |
| `fs_record` | `2` | Who can record routes: `0` nobody, `1` the host, `2` everyone |
| `fs_bots_max` | `10` | How many bots a map can have |

## Route files

Routes are text files in `mods/freestyle/scriptdata/freestyle/`:

- `<map>_<number>.txt`: the server's own routes
- `official/`: official routes, which you can share with the mod; racing never changes them
- `official_times/`: this server's times on the official routes
- `players/`: each player's options and class

## Source

- `src/`: the scripts and menus that go into `z_freestyle.iwd`
- `tools/`: Python scripts that write `fs.menu`, `fs_bots.menu`, `fs_class.menu`, `fs_rec.menu`, `fs_fps.menu`, `fs_map.menu` and the HUD menus; edit these instead of the menus
- `effects/`: the green line, built into `mod.ff`

`effects/mod.ff` is already built. You only need this to change the line:

1. Clone [iw4x-x64/oat](https://github.com/iw4x-x64/oat) with its submodules, apply `effects/oat-build.patch` and build the Linker.
2. Run `python3 effects/make_line.py`.
3. In `effects/`, run `Linker -b . --load <game>/zone/english/code_post_gfx_mp.ff --load <game>/zone/english/common_mp.ff mod`, then copy `zone_out/mod/mod.ff` over `mod.ff`.

## License

Do whatever you want with it: the mod is in the public domain under the [Unlicense](LICENSE).

Five files are based on other projects and stay under their license, [GPL-3.0](LICENSES/GPL-3.0.txt): `src/ui_mp/main_options.menu`, `src/ui_mp/scriptmenus/fs_options.menu`, `src/ui_mp/dpad_hd.menu` and `src/ui_mp/hud_fullscreen.menu` ([iw4x-rawfiles](https://github.com/iw4x/iw4x-rawfiles)), and `effects/oat-build.patch` ([OpenAssetTools](https://github.com/Laupetin/OpenAssetTools)).

The other HUD menus (`weaponbar`, `scorebar`, `xpbar`, `perks_info`, `dpad_sd` and `hold_breath_hint` in `src/ui_mp/`) are Modern Warfare 2's own with one condition added. They belong to the game's owners, and the Unlicense doesn't cover them.

---

Made with AI assistance.
