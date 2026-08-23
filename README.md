# CrystalGrow

A cosy idle game about growing crystals in your bedroom. Buy a kit, water it, wait — and
find out what grew. Built in **Godot 4** with GDScript.

> **Backend:** [luviein/crystal-grow-api](https://github.com/luviein/crystal-grow-api) —
> a containerised FastAPI + PostgreSQL service that replaces the local save file with a
> real server. Separate repo, separate deploy.

## The loop

**Buy a kit → water it N times → a crystal grows → collect it or sell it.**

Kits keep growing while the game is closed: one automatic watering per hour offline, applied
on next launch. There is also a geode you can crack on a cooldown for coins or a free kit.

## Tiers

| Tier | Kit price | Waterings | Sell multiplier | Crystals in pool |
|---|---|---|---|---|
| Basic | 100 | 3 | ×1.0 | Clear Quartz, Amethyst, Pyrite |
| Uncommon | 300 | 5 | ×1.2 | Fluorite, Labradorite, Celestite, Tiger's Eye |
| Rare | 800 | 8 | ×1.5 | Bismuth, Malachite, Obsidian |
| Epic | 2500 | 12 | ×2.0 | Autunite, Black Opal, Cavansite |
| Legendary | 10000 | 20 | ×3.0 | Painite, Taaffeite |

Players start on **500 coins**. Which crystal you get is rolled from the tier's pool when the
kit finishes, so a Legendary kit is a guaranteed tier, not a guaranteed crystal. Sell value is
`base_value × tier multiplier × random(0.85–1.15)`, and rarer tiers roll physically larger
crystals on the table.

## Running it

Open the project folder in **Godot 4** and press F5. `main.tscn` is the only scene — every
screen lives inside it and is shown or hidden by `ui_controller.gd`.

## Code layout

| File | Purpose |
|---|---|
| `autoloads/game_state.gd` | Singleton — coins, kits, collection, idle growth, save/load |
| `autoloads/crystal_data.gd` | Singleton — tier definitions, crystal pools, roll logic |
| `scripts/ui_controller.gd` | Root scene — navigation, header, crystal dragging |
| `scripts/shop_screen.gd` | Buy kits |
| `scripts/grow_screen.gd` | Water and harvest kits |
| `scripts/collection_screen.gd` | View and sell crystals |

Both autoloads are registered in Project Settings and communicate with the UI through
signals, so screens never poll state.

## Saving

Progress is written to `user://save_data.cfg` via Godot's `ConfigFile` — no accounts, no
network. On Windows that resolves to `%APPDATA%\Godot\app_userdata\`.

This is exactly what the API project exists to replace: a local file is trivially editable,
can't sync across devices, and is lost with the install.

## History

Originally an Android app in Kotlin — MVVM, Hilt, Firebase Auth and Firestore — ported to
Godot 4 to drop the Firebase dependency and target more platforms. The idle growth and geode
mechanics are new in the Godot version.
