# Ashfall of the Last Vigil (working title)

A dark fantasy, turn-based tactical RPG prototype built on the Daggerheart rules, made with **Godot 4.7**.

## Play
Download **[AshfallLauncher.exe](../../releases/download/launcher/AshfallLauncher.exe)** and double-click it.
The launcher installs the game, keeps it up to date, shows the update posts and lets you go back to any earlier version.
Windows may warn that the file is unsigned: click **More info**, then **Run anyway**.

Without the launcher: download **Ashfall.exe** from the [newest version](../../releases/latest) and double-click it.

## Versions and update posts
The version number is `config/version` in `project.godot`. Every push to `main` that carries a new number publishes
release `v<number>` with its update post from `changelog/v<number>.md` (see [changelog/README.md](changelog/README.md)).
The launcher lives in `launcher/` (a separate Godot project) and is published as the `launcher` release.

## Open it in the Godot editor
1. Install Godot **4.7.x** (standard version, not .NET) from godotengine.org.
2. In the Project Manager choose **Import**, pick this folder's `project.godot`, then **Edit**.
3. Press **F5** to run.

## How it is built
Every push to `main` runs `.github/workflows/build.yml`: Godot imports the project, plays a screenshot tour of every screen
(it fails on any script error), exports `Ashfall.exe`, publishes it as the rolling `latest` release and, when the version number is new, as release `v<number>`.
`.github/workflows/launcher.yml` builds, tests and publishes `AshfallLauncher.exe` when `launcher/` changes.

## Layout
- `scenes/main.tscn`, `scripts/main.gd`: entry point, screen switching, overlays
- `scripts/game.gd`: autoload `Game` (rules data, settings, saves)
- `scripts/screens/`: title, main menu, load, options, credits, path, character creation, prologue
- `scripts/ui.gd`, `scripts/art.gd`: drawing helpers and ornaments
- `scripts/chapters.gd`, `scripts/backdrop.gd`: the place behind the menus, by the newest save. Pictures in `assets/ui/menu/`; a looping `{chapter}.ogv` there takes over from the picture
- `scripts/world/hud.gd`, `scripts/world/book.gd`: compass and gauge; the pack, map, journal and character pages
- `scripts/items.gd` + `assets/data/items.json`, `scripts/quests.gd` + `assets/data/quests*.json`, `assets/data/maps.json`: things, quests and map sheets
- `tools/stills.tscn` + `pack_stills.py`, `tools/map_dump.tscn` + `make_maps.py`: photograph the menu pictures and redraw the maps after the places change
- `scripts/mesh_builder.gd`, `scripts/character.gd`: procedural placeholder hero
- `shaders/`: menu scene, vignette, grain, stage and character shaders
- `assets/data/daggerheart.json`: ancestries, communities, classes, weapons, armor (Daggerheart SRD 1.0)

Daggerheart is a trademark of Critical Role, LLC; rules content used under the Darrington Press Community Gaming License.
