# Update posts

Each file here is the update post for one game version. The Ashfall Launcher shows them under
**Chronicle of Updates**, and they become the GitHub release notes.

To publish a new version:
1. Set `config/version` in `project.godot` to the new number, e.g. `"0.5"` (use `0.5.1` for a small fix).
2. Add `changelog/v0.5.md`. Its first line is the version's name, e.g. `# The Ashen Road`.
   The rest is Markdown: `## headings`, `- bullets`, `**bold**`, `*italic*`, `[links](https://...)`.
3. Push to `main`. The build publishes release `v0.5` with `Ashfall.exe`, and every launcher offers the update.

Pushing to `main` without changing the version only refreshes the rolling `latest` build and the text of the
current version's post; the files in a published version are never replaced.
