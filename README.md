# Ashfall of the Last Vigil (working title)

A dark fantasy, turn-based tactical RPG prototype built on the Daggerheart rules, made with **Godot 4.7**.

## Play
Download **Ashfall.exe** from the [latest release](../../releases/latest) and double-click it. Nothing to install.
Windows may warn that the file is unsigned: click **More info**, then **Run anyway**.

## Open it in the Godot editor
1. Install Godot **4.7.x** (standard version, not .NET) from godotengine.org.
2. In the Project Manager choose **Import**, pick this folder's `project.godot`, then **Edit**.
3. Press **F5** to run.

## How it is built
Every push to `main` runs `.github/workflows/build.yml`: Godot imports the project, plays a screenshot tour of every screen
(it fails on any script error), exports `Ashfall.exe` and publishes it as the `latest` release.

## Layout
- `scenes/main.tscn`, `scripts/main.gd`: entry point, screen switching, overlays
- `scripts/game.gd`: autoload `Game` (rules data, settings, saves)
- `scripts/screens/`: title, main menu, load, options, credits, path, character creation, prologue
- `scripts/ui.gd`, `scripts/art.gd`: drawing helpers, ornaments and the procedural backdrop
- `scripts/mesh_builder.gd`, `scripts/character.gd`: procedural placeholder hero
- `shaders/`: sky, vignette, grain, stage and character shaders
- `assets/data/daggerheart.json`: ancestries, communities, classes, weapons, armor (Daggerheart SRD 1.0)

Daggerheart is a trademark of Critical Role, LLC; rules content used under the Darrington Press Community Gaming License.
