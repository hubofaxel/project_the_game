# VS Code and Godot setup

Use Godot **4.7.2 standard**, VS Code, and **geequlim.godot-tools** (verified with
2.7.1). See the root README for installation and validation commands.

Open `project_the_game.code-workspace`. The project settings now use the supported
`godotTools.editorPath.godot4` key and resolve `godot` from PATH. The old Windows
paths and deprecated `godot_tools.*` settings have been removed.

If your installation is elsewhere, override the executable path in VS Code user
settings. The Python helper separately accepts a `GODOT` environment variable.
On this Mac, Homebrew provides `/opt/homebrew/bin/godot` and `/opt/homebrew/bin/code`.

## Editing and debugging

1. Run `python3 tools/dev.py check` once to import assets and verify the checkout.
2. Open Godot with `python3 tools/dev.py editor` and keep this project open for LSP.
3. Edit scenes in Godot and scripts in either editor.
4. Use VS Code F5 for the **Run game** debug profile (main scene, port 6007).
5. Run **Godot: check** from Terminal → Run Task before sharing changes.

The language server uses Godot's default local port 6008. Debugging uses 6007;
these serve different purposes. Godot Tools provides formatting, so a separate
GDScript formatter extension is unnecessary. GDScript indentation is tabs with
width four, matching the existing source and `.editorconfig`.

For Godot → VS Code navigation, set Editor Settings → Text Editor → External:

- Use External Editor: on
- Exec Path: `/opt/homebrew/bin/code` on this Mac (your local path elsewhere)
- Exec Flags: `{project} --goto {file}:{line}:{col}`

This is an optional personal editor preference, not a shared project setting.

## Troubleshooting

- **Wrong engine version:** check `godot --version` against `.godot-version`.
- **Missing completion:** open this project in Godot; ensure another Godot project
  is not occupying port 6008, then reconnect the language server in VS Code.
- **Debugger fails:** check the executable path and ensure port 6007 is available.
- **Import or script errors:** run `python3 tools/dev.py check` and fix the first error.
- **macOS app prompt:** approve the official signed app through normal macOS UI.

References: [Godot Tools](https://github.com/godotengine/godot-vscode-plugin),
[Godot command line](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html).
