# VS Code and Godot

VS Code is optional. Start with the [pinned engine and Python setup](../README.md#development-environment). Godot includes a script editor.

## Open the project

On macOS, `brew bundle --file=Brewfile` installs VS Code. If the `code` launcher is available, run these from the repo root.

```sh
code --install-extension geequlim.godot-tools
code project_the_game.code-workspace
python3 tools/dev.py editor
```

Alternatively, open the [workspace](../project_the_game.code-workspace) and install the recommended [Godot Tools extension](https://github.com/godotengine/godot-vscode-plugin). Keep this project open in Godot for language-server completion and diagnostics.

- **Engine path** — Godot Tools defaults to `godot`. If the editor cannot find the pinned build, set `godotTools.editorPath.godot4` in your VS Code user settings to the local executable. The Python helper uses `GODOT` independently. Keep machine-specific paths out of the shared workspace.
- **Run** — F5 starts the [main scene debug profile](../.vscode/launch.json) with real progress. For temporary progress use **Terminal → Run Task → Godot: playtest** and enter the level number.
- **Check** — Run **Godot: check-levels** while editing and **Godot: check** for the full suite. The [tasks](../.vscode/tasks.json) require `python3` on PATH. On Windows with only the Python launcher use `py -3 tools/dev.py check` in the terminal.
- **Format** — The [workspace settings](../.vscode/settings.json) use Godot Tools for GDScript formatting on save and tabs of width four.

If diagnostics are missing, check that the intended Godot editor owns local LSP port 6008. Debugging uses port 6007. For optional Godot → VS Code navigation, enable the external text editor in Godot's Editor Settings, choose your local `code` executable and set its flags to `{project} --goto {file}:{line}:{col}`.
