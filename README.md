# Project_the_Game

A hobby 2D platformer with a retro aesthetic and plans for some 3D elements.
Three tutorial levels teach movement, jumping, and avoiding spikes. Collect every
coin to open the exit. Spike deaths and resets return you to the current level’s
spawn and restore its coins. Replay completed levels from the pause menu.

## Development environment

Tested with **Godot 4.7.2 standard (GDScript)**, **VS Code 1.149.0**, and
**Godot Tools 2.7.1** on Apple Silicon macOS. The required engine version is
recorded in `.godot-version` and checked by the development commands.
Python 3.9+ runs the validation helper; there are no pip, npm, .NET, or third-party
Godot dependencies to install. VS Code is optional; Godot includes a script editor.

### macOS setup

```sh
brew bundle --file=Brewfile
code --install-extension geequlim.godot-tools
python3 tools/dev.py check
code project_the_game.code-workspace
python3 tools/dev.py editor
```

Homebrew installs its current stable version. If that is newer than the tested
version, install 4.7.2 from the [official archive](https://godotengine.org/download/archive/4.7.2-stable/)
and set `GODOT` to that executable, or validate an intentional engine upgrade and
update `.godot-version`, the project feature version, and CI together.
Do not bypass macOS security prompts; use the signed official build.

On Windows/Linux, install the same standard engine build and Python 3.9+.
Put Godot on PATH as `godot`, or set `GODOT` to its executable for the helper.
Set `godotTools.editorPath.godot4` in your VS Code **user settings** if needed;
do not commit your machine's path to this repository. Windows may use `py -3`
in place of `python3`.

## Daily commands

Run these from the repository root:

| Command | Purpose |
| --- | --- |
| `python3 tools/dev.py editor` | Open the Godot editor |
| `python3 tools/dev.py run` | Play the game |
| `python3 tools/dev.py check-levels` | Import assets, inspect configured levels, and test loads and coin gates |
| `python3 tools/dev.py check` | Import assets, parse every script, run gameplay tests |
| `code project_the_game.code-workspace` | Open the VS Code workspace |

In VS Code, F5 runs the main scene with debugging. **Terminal → Run Task** offers
Godot check/editor/run tasks. Keep the project open in Godot for language-server
completion and diagnostics. Godot Tools supplies formatting; GDScript uses tabs.

Controls: A/D or Left/Right to move, W or Up to jump (tap for a hop, hold for full
height), E to start the magma climb, Escape to pause/resume.
The existing controller bindings use the D-pad/left stick. Controller behavior
still needs a manual hardware check.

## Validation and version control

`tools/dev.py check` fails on engine errors even if Godot exits with status zero.
Its smoke tests cover spawning, landing, movement, jumping, pause/resume, coin
pickups, spike deaths, level transitions, resets, and saved replay unlocks. GitHub Actions runs the same checks when the
workflow is pushed. Local checks do not replace visual playtesting.

### Following a level change

| Player action | Where the decision lives | How to verify it |
| --- | --- | --- |
| Pick up a coin | `Collectible.collect` marks that coin once. `LevelBase` in `scripts/levels/level_base.gd` counts pickups for the active attempt and signals the HUD. | `tests/progression.gd` checks partial collection and the fresh coin set after reset. |
| Enter a coin-gated exit | The level checks its coin count, the entering player, and its completion/restart flags. The final pickup also schedules a check for a player already inside the exit. | `tests/progression.gd` exercises ordinary entry and a constructed last-coin overlap on eight levels. |
| Advance or replay | `scripts/main.gd` checks the destination’s signals and fields. Each level’s `binding_error()` checks its required children before Main saves completion and swaps the stage. | `tests/level_load.gd` checks rejected destinations, replay flags, a successful retry, and late pickups or deaths from the outgoing level. `tests/smoke.gd` drives the replay menu. |
| Finish the magma climb | `scripts/levels/magma_climb.gd` detects the summit landing. Main handles its completion signal. | `tests/level_authoring.gd` checks the summit binding. `tests/smoke.gd` exercises the climb. |
| Outrun the magma wall | `scripts/levels/magma_run.gd` sets Level 10's magma off when the player leaves the start, moves it right each physics tick, and restarts the level on contact. Its Magma Speed and Lead Limit settings tune the chase. | `tests/level_authoring.gd` checks the magma binding. `tests/smoke.gd` checks the waiting magma, pause, a catch, and a full run. |

Run `check-levels` while editing a level and `check` before handing off a shared gameplay change. Include the scene, expected player action, observed result and test command in the handoff.

For a lifecycle change, collect a coin, reset, then replay a completed level twice. Check the HUD against the live coins, verify one active player, and confirm that a delayed event from the previous attempt cannot trigger Game Over or change the count.

For a special-stage change, start at the authored spawn. On Level 5, try waiting, starting with E, losing to magma, and reaching the summit. On Level 8, check both a hit and a clean jump past the two DuckExit spikes. On Level 9, collect all five coins, and drop through the skylight once to confirm the fall is safe. On Level 10, wait at the start to confirm the magma waits, let it catch you once, then finish, open Levels, go Back, and replay. Record the first contact, number of transitions, recovered coins, and visible menu. Use isolated progress for each run.

Keep `.gd.uid` and asset `.import` sidecars in Git; `.godot/` is generated and
ignored. The development helper requires no extra Python packages. Export templates
are not needed to edit or play; install matching 4.7.2 templates in Godot's template
manager when preparing downloadable builds. Export presets are not configured yet.

## Project layout

- `scenes/`: main scene, player, coins, spikes, and tutorial levels.
- `scripts/`: gameplay, UI, and audio/game-manager autoloads.
- `assets/`: images and their import settings.
- `tests/`: headless gameplay regression checks.
- `tools/`: portable development commands.
- `AIProjectDocs/`: design and development notes.

See [the design document](AIProjectDocs/GameDesignDocument.md) for the broader
vision and [editor setup](AIProjectDocs/VSCodeGodotSetup.md) for editor integration.
Older design documents describe planned systems as well as the current prototype.
