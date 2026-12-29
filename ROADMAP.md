# Project_the_Game roadmap

Last reviewed 2026-12-29 against the ten-level build. This is the single list of outstanding work. The director chooses what to build. [Design decisions](AIProjectDocs/GameDesignDocument.md) explain the current game.

## Playable now

- **Campaign** — Learn movement, jump timing and spikes, climb above rising magma, cross crumbling platforms and escape the moving wall. All ten stages support replay after completion.
- **Heroic Pixel** — Daybreak sky on 1–5, Ember cave on 6–10, outlined hero, two-tone spikes and a bronze climb badge.
- **Development** — [Isolated playtests and checks](README.md#daily-commands) cover the campaign order, replay menu, all nine coin gates, resets, rejected destinations, palette changes and a full climb and chase. Automated routes mix player inputs and constructed test situations.
- **Integration** — The ten-level campaign and Heroic Pixel scenery share the same build. Check the [Linux validation runs on main](https://github.com/hubofaxel/project_the_game/actions/workflows/validate.yml?query=branch%3Amain) for the revision being shared.

**Local audit evidence · 2026-12-29** — Godot 4.7.2 passed the real-time suite and a clean import with fixed-step checks. The run covered 219 smoke assertions, 18 door scenarios and 132 tagged nodes. A windowed run unlocked Level 1 in a temporary file and removed it on exit. Physical controller input and a packaged build remain unverified.

## Next checks

| Priority | Work still open | Evidence that closes it |
| --- | --- | --- |
| 1 | **Keyboard menu focus.** In a fresh Level 1 run, simulated Escape paused the game with no focused control. Down and Enter left it paused with no selection. Opening Levels focuses Back and closing it restores focus to Levels. Button-signal tests bypass this gap. | Try Escape → Down → Enter without a pointer. For keyboard support, choose the initial focus on pause and completion, then test actual key events through Resume, Reset, Levels, Back and final replay. |
| 2 | **Scenery in motion.** At 1280 × 720 the Level 6 hold hint starts partly offscreen and becomes fully visible before the big step. A glowing crack crosses the earlier hop hint as the camera moves. | Run `python3 tools/dev.py playtest 6`, then 9 and 10. Check hint readability while moving and whether a player can tell a safe drip from a lethal tip or wall at speed. Bring any visual changes to the director. |
| 3 | **Controller coverage.** Movement and jump have pad bindings. Level 5's start action binds only E. | Record the device and first blocked action through movement, jumping, the climb switch and menus. Director decides whether a controller-only route is a goal and which button should start the climb. |

## Before extending these systems

- **Progress and menus** — Main owns stage changes, pause and unlocks. The older GameManager fields and unused Game UI script overlap that work. Before introducing new menus or lives, decide which behavior belongs in the game. Keep one owner and test a reset, replay and relaunch. A level file rename needs a plan for existing unlock keys.
- **Audio** — The autoload creates buses and players. No gameplay sounds are wired. If sound is chosen, start with one pickup and verify one cue per collected coin. Before using music, test that switching tracks stops the old player. The fade callback currently reads the mutable `current_music_player` after reassignment in [AudioManager](scripts/autoload/audio_manager.gd).
- **New levels** — No stage beyond Magma Run is approved here. If the director wants another, use the [authoring checklist](AIProjectDocs/GodotProjectStructure.md) and move the ending test with the final stage.

## Release work

No export target or release date is set. Once the director picks a platform, choose an icon, install matching standard templates, check in a portable `export_presets.cfg` and test a clean export outside the editor. Verify launch, level completion, replay after relaunch and settings persistence. Keep credentials under ignored `.godot/` and output in `build/`.

The current icon is a transparent placeholder. The old `create_icon.ps1` writes that placeholder to the icon path. It is unnecessary for setup.

## Maintaining this page

When priorities, blockers or verified behavior change, update the review date and the affected row in the same change. Move finished behavior to **Playable now** with a test or observable result. Remove resolved tasks. Record superseded decisions in the [design record](AIProjectDocs/GameDesignDocument.md). Keep proposals separate from approved work.
