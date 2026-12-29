# Project_the_Game

A ten-level 2D platformer. Collect every coin to open the exit, dodge spikes and outrun magma. Level 5 swaps coins for a race to the summit. Finish Level 10 to see **All levels complete!** Beat a level to unlock it in **Levels**. A new launch starts at Level 1 with those replay choices saved.

[Roadmap](ROADMAP.md) · [Game design and decisions](AIProjectDocs/GameDesignDocument.md) · [Runtime map](AIProjectDocs/ProjectStructureExplanation.md) · [Agent guide](AGENTS.md)

## Play

| Action | Control |
| --- | --- |
| Move | A / D or Left / Right |
| Jump | W or Up. Tap to hop, hold to jump high. |
| Start the Level 5 climb | E, controller X (the left face button) or click **Start magma climb** |
| Pause or resume | Escape. Pause starts on **Resume**, so Enter also returns to play. |
| Reset the current attempt | Escape → Down → Enter. Spikes and active magma also restart the attempt and restore its coins. |
| Choose a replay | Escape → Down twice → Enter opens **Levels** on **Back**. Press Up to reach the first completed level, Left or Right to choose, then Enter to play. Locked levels are skipped. |
| Leave Levels | Press Escape to return to the previous menu. You can also press Down from a level and Enter on **Back**. |

Use the arrows to move the highlight and Enter to select. The completion screen starts on **Levels** and Game Over starts on **Restart**. Mouse controls still work. On a controller, the D-pad or left stick moves and jumps, and X starts the Level 5 climb. Pause and the menus still need a keyboard or mouse. Play on a physical controller is untested.

## Development environment

Use **Godot 4.7.2 stable, standard edition** and **Python 3.9+**. The helper checks [the engine pin](.godot-version). No pip packages, .NET or Godot add-ons are required.

1. Install the matching executable from the [official archive](https://godotengine.org/download/archive/4.7.2-stable/). On macOS the [Homebrew Godot cask](https://formulae.brew.sh/cask/godot) follows newer releases. The [Brewfile](Brewfile) installs only optional VS Code.
2. Put `godot` or `godot4` on PATH, or set `GODOT` to the absolute executable path. On macOS the helper also checks `/Applications/Godot.app/Contents/MacOS/Godot` if neither command exists. Windows can use `py -3` for `python3`.
3. From the repo root, run `python3 tools/dev.py check` to import and validate before opening the project. Use Godot's editor or the [optional VS Code setup](AIProjectDocs/VSCodeGodotSetup.md).

## Daily commands

| Run from the repo root | Purpose |
| --- | --- |
| `python3 tools/dev.py editor` | Open the pinned editor |
| `python3 tools/dev.py run` | Play normally with the player's saves |
| `python3 tools/dev.py playtest 9` | Import and start at replay slot 9 with fresh temporary progress and default settings. Omit the number for Level 1. |
| `python3 tools/dev.py check-levels` | Import, check the campaign and run all five test scripts with a fixed 60 fps simulation |
| `python3 tools/dev.py check` | Import, parse every GDScript, check playtest startup and run the same suites in real time |

Use **playtest** to try a stage directly. It goes through Main, preserves the authored spawn and follows normal progression. Unlocks last for that run. The helper passes `--no-settings` to playtests and test scripts so they never load or save personal settings. Normal Run and VS Code F5 use real progress and settings.

## Validation and version control

[GitHub Actions](.github/workflows/validate.yml) runs `check` on Linux for pull requests, pushes to main, tags and manual dispatch. A feature branch push alone does not trigger it. The helper rejects invalid asset import metadata, engine errors even on exit code zero, timeouts and missing test completion messages. The warnings about rejected scenes in `level_load.gd` are deliberate.

| Suite | What it verifies |
| --- | --- |
| [Authoring](tests/level_authoring.gd) | Initial scene, replay order and badges, successor chain, terminal stage, spike connections and required bindings |
| [Palette](tests/palette.gd) | Stored colors, roles, coin gradient, spike tip sizes, cave glow and drip motion, scenery and live Daybreak → Ember → Daybreak switches |
| [Loading](tests/level_load.gd) | Rejected replacements preserve the active attempt, retry works and old signals cannot affect the new stage |
| [Progression](tests/progression.gd) | All nine coin gates, partial pickup and reset, entry after opening, final pickup inside the door, one completion and the correct saved unlock |
| [Smoke](tests/smoke.gd) | Movement, jump timing, hazards, routes, Level 6 hint visibility, saved unlocks and keyboard navigation through pause, reset, Game Over, completion and replay |

The keyboard regressions send key presses and releases through Godot and check focus and gameplay outcomes. The full Level 5 climb sends only controller button events. Other checks also use direct pickups, repositioning and button signals. Use a windowed playtest to judge visibility.

### Following a level change

Read the [level checklist](AIProjectDocs/GodotProjectStructure.md) for files to update and the [runtime map](AIProjectDocs/ProjectStructureExplanation.md) for ownership. Start at the authored spawn with `playtest`. Check the changed action and the nearest failure case.

- **Reset and replay** — Pick up a coin, reset, finish and replay twice. Look for one active player, a fresh coin set, a matching HUD and no delayed Game Over.
- **Level 5** — Wait, start with E, lose to magma, then try the button or controller X and land on the summit. Look for the crown after the win.
- **Level 6** — Read both hints at spawn. Tap over the small spikes, hold to climb the step and repeat through the second corridor and pit. Both lines should stay clear of the cracks as the camera moves.
- **Level 8** — Hit the DuckExit spikes, then clear them cleanly.
- **Level 9** — Drop through the skylight onto safe ground. Collect all five coins and return along the roof.
- **Level 10** — Wait, leave the start, let the wall catch you, then finish. Open Levels → Back → Levels and replay. The wall should wait again.

In the cave, check that the dim amber drips fall and fade behind the course. Hot spike tips, coins and the red wall should stand out even at the brightest point of the pulse.

Record the scene, player action, expected and observed first contact, transition count, restored coins or visible menu as relevant. Include commands run and gaps.

### Files and upgrades

Track `.gd.uid` and source asset `.import` sidecars. Follow [Godot's version control guidance](https://docs.godotengine.org/en/4.7/tutorials/best_practices/version_control_systems.html) and keep generated imports, caches and export credentials in ignored `.godot/`. Keep local builds under `build/`. There is no export preset yet. See [release work](ROADMAP.md#release-work).

For an intentional engine change, update `.godot-version`, the feature series in [project.godot](project.godot) if needed, the Linux archive checksum in CI and the setup links together. Validate from a fresh checkout and playtest before adopting it.
