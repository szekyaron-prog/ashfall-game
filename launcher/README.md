# Ashfall Launcher

A separate Godot 4.7 project (open `launcher/project.godot` in the editor). The `.gdignore` keeps the game project from importing it.

- Reads the GitHub releases tagged `v<number>` and shows their notes as update posts.
- Installs each version side by side in `%LOCALAPPDATA%\Ashfall Launcher\versions\<tag>\Ashfall.exe`, checks size and SHA-256,
  keeps the 3 newest versions it has used, and starts the chosen one. Saves are shared by all versions.
- Auto-update installs a new version on start; picking an older version pauses auto-update.
- Updates itself from the `launcher` release when its name carries a higher number than `config/version` here.

To release a new launcher, raise `config/version` in `launcher/project.godot` and push to `main`.
`art/ui.gd`, `art/art.gd` and `fonts/` are copies from the game.
