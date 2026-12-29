# GDScript conventions

Follow the project's [.editorconfig](../.editorconfig) and the [Godot 4.7 style guide](https://docs.godotengine.org/en/4.7/tutorials/scripting/gdscript/gdscript_styleguide.html). Keep changes local to the feature.

- Indent GDScript with tabs, displayed four spaces wide. Use UTF-8 and LF.
- Use `snake_case` for files, functions, signals and variables, `PascalCase` for classes and scene nodes, and `ALL_CAPS` for constants. Prefix internal helpers and state with `_`. Keep existing node paths stable.
- Type parameters and return values. Use `:=` when the expression has a clear static type. Document exported tuning values with what changing them feels like and their units.
- Follow the surrounding script's order. Put declarations above engine callbacks, public methods, private helpers and signal handlers. Explain timing, ownership or a design choice when it might be surprising.
- Inspect the scene's saved connections before adding code connections. Fixed buttons and spikes are wired in scenes. Main connects runtime players, stages and replay slots in code. Avoid double connections.
- Use `@onready` for live child references and `get_node_or_null` for off-tree checks. Validate required bindings before activation. Guard deferred callbacks against a replaced stage or player.
- Keep attempt state on its owner. See the [runtime map](ProjectStructureExplanation.md) and [level checklist](GodotProjectStructure.md) before adding another global, a color, or a new gameplay signal.

Run the [development checks](../README.md#daily-commands) and add a regression case for changed behavior. Preserve generated script UIDs when moving a script.
