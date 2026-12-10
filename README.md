# Clicker

Idle clicker engine in Godot 4.5 (GDScript). All gameplay works with placeholder shapes; drop your own art and sound into `assets/` and it replaces them automatically.

![screenshot](docs/screenshot.png)

## Features

- Click target with squash animation, floating numbers, combo multiplier (decays when idle)
- 8 generator tiers with exponential cost scaling, buy x1 / x10 / x100 / Max
- Visual actors per generator (up to 6 each) that orbit the target and strike on their own interval
- Upgrades: click multipliers, combo cap, "synergy" (clicks scale with /s), per-generator boosts, global multipliers
- Prestige layer (+10% everything per point)
- JSON save, autosave every 30s, save on quit, offline earnings (50%, capped at 8h)
- Number formatting (K, M, B, T, Qa ... then scientific)
- Optional Steam achievements via GodotSteam (no-op without it)
- F11 fullscreen, Space = click

## Run

Open the folder in Godot 4.5+, press F5.

## Art and audio (drop-in)

Put files in `assets/`. Missing files fall back to placeholders.

| Key | Static | Animated (preferred) | Animations |
|---|---|---|---|
| Target | `target.png` | `target.tres` (SpriteFrames) | `idle`, `hit` |
| Actor per tier | `actor_g1.png` ... `actor_g8.png` | `actor_g1.tres` ... | `idle`, `strike` |
| Background | `background.png` | | |

- Actor art must face **right** (+x). Each actor is rotated to point at the target.
- Target art is fit to 280 px, actor art to 72 px (constants in `target.gd` / `actor.gd`).
- Sounds: `assets/sfx/hit*.ogg|wav|mp3`, one is picked at random per click with slight pitch variation.
- `webp` and `jpg` also work for static art.

## Tuning

Everything is in `scripts/defs.gd`: generator names, costs, rates, growth, strike intervals, upgrade list, boost tiers.
Economy constants (combo, offline, prestige) are at the top of `scripts/game_state.gd`.

## Structure

```
scenes/main.tscn          root scene (UI is built in code)
scripts/main.gd           layout, shop, upgrades, prestige, stats, dialogs
scripts/game_state.gd     autoload "Game": economy, save/load, offline, prestige
scripts/defs.gd           all data
scripts/target.gd         clickable target + hit animation + sfx
scripts/actor.gd          generator visuals
scripts/art.gd            asset loader with fallbacks
scripts/fmt.gd            number/duration formatting
scripts/float_text.gd     "+123" popups
scripts/steam_bridge.gd   autoload "SteamBridge": init, callbacks, achievements
```

## Steam

1. Steamworks partner account + Steam Direct fee, create the app, note the **App ID**.
2. Install **GodotSteam** (GDExtension version) from the Godot Asset Library into `addons/godotsteam`.
3. Set `APP_ID` in `scripts/steam_bridge.gd`. For local testing also put a `steam_appid.txt` with the ID next to the editor/exported binary (gitignored).
4. Create achievements in Steamworks with the API names used in `steam_bridge.gd` (`ACH_FIRST_CLICK`, `ACH_CLICKS_1000`, ...), or change them there.
5. Steam Cloud: enable Auto-Cloud for the save path. Godot's `user://` on Windows is `%APPDATA%/Godot/app_userdata/Clicker/` (set a custom user dir in Project Settings > Application > Config if you rename the project).
6. Export: Project > Export, add Windows/Linux/macOS presets, upload the builds to a depot with SteamPipe.

GodotSteam's API changes between versions. If init fails, check `steamInitEx` in their docs for your version.
