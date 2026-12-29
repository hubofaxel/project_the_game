# Project_the_Game roadmap

Last reviewed 2026-12-29 against the ten-level build. This is the single list of outstanding work. The director chooses what to build. [Design decisions](AIProjectDocs/GameDesignDocument.md) explain the current game.

## Playable now

- **Campaign** — Learn movement, jump timing and spikes, climb above rising magma, cross crumbling platforms and escape the moving wall. All ten stages support replay after completion.
- **Keyboard menus** — Escape opens pause on Resume. Reset and replay work without a mouse. The picker skips locked levels and restores focus when leaving. [Smoke tests](tests/smoke.gd) send key presses and releases through pause, Game Over and campaign completion. See [controls](README.md#play).
- **Heroic Pixel** — Daybreak sky on 1–5, Ember cave on 6–10, outlined hero, two-tone spikes and a bronze climb badge.
- **Scenery in motion** — Both Level 6 jump hints stay in view from spawn through the pit. Larger hot tips distinguish spikes from dim amber cave cracks and drips. The red magma wall and hazard hitboxes are unchanged. [Palette checks](tests/palette.gd) cover scaled tips, peak glow and falling drops. [Smoke tests](tests/smoke.gd) check the hints at spawn and on approach to the big step.
- **Development** — [Isolated playtests and checks](README.md#daily-commands) cover the campaign order, replay menu, all nine coin gates, resets, rejected destinations, palette changes and a full climb and chase. Automated routes mix player inputs and constructed test situations.
- **Integration** — The ten-level campaign and Heroic Pixel scenery share the same build. Check the [Linux validation runs on main](https://github.com/hubofaxel/project_the_game/actions/workflows/validate.yml?query=branch%3Amain) for the revision being shared.

**Local verification · 2026-12-29** — Godot 4.7.2 passed the fixed-step and real-time suites with 245 smoke assertions, 18 door scenarios and 132 tagged nodes. Windowed playtests at 1280 × 720 used scripted jumps to collect all 14 coins across Levels 6, 9 and 10 and reach their exits. Both hints stayed clear of the cracks. The roof coin, small spikes and moving wall stood out through the glow cycle. Keyboard focus and mouse clicks were also checked in a window. Physical controller input and a packaged build remain unverified.

## Next checks

| Priority | Work still open | Evidence that closes it |
| --- | --- | --- |
| 1 | **Controller coverage.** Movement, jump and the Level 5 climb (X) have pad bindings, and [smoke tests](tests/smoke.gd) finish the climb with simulated pad buttons. Pause and menu selection have no pad button. No physical pad has been tried. | With a physical pad, run `python3 tools/dev.py playtest 5`. Record the device and first blocked action through movement, jumping, the climb switch and menus. Check that **Pad X** makes sense on a pad that isn't an Xbox one. The director decides whether pause and menus should work from a pad too. |

## Questions for the director

- **Keep the bigger spike tips?** The bright tips now fill the top half of each spike. The [Heroic Pixel](AIProjectDocs/GameDesignDocument.md#decisions-to-preserve) art plan called for only 2–3 bright pixels at each point. Bigger tips are easier to spot in the dark cave and are the recommended choice. Smaller tips leave the spikes darker and match the plan. The area that hurts is the same either way. To decide, run `python3 tools/dev.py playtest 6` for the cave and `python3 tools/dev.py playtest 3` for the sky. If smaller wins, change `Tips` in [spikes](scenes/hazards/spikes.tscn) and the minimum tip size in the [palette checks](tests/palette.gd).

## Seen but not decided

- **Faint doors and coins** — Palette values give the locked exit about 2:1 contrast against the cave on 6–10. On the pale part of the Daybreak sky the open exit and coins drop to about 1.1:1. Large shapes usually need about 3:1. Look at these in a playtest before choosing a fix.

## Before extending these systems

- **Progress and menus** — Main owns stage changes, pause and unlocks. The older GameManager fields and unused Game UI script overlap that work. Before introducing new menus or lives, decide which behavior belongs in the game. Keep one owner and test a reset, replay and relaunch. A level file rename needs a plan for existing unlock keys.
- **Audio** — The autoload creates buses and players. No gameplay sounds are wired. If sound is chosen, start with one pickup and verify one cue per collected coin. Before using music, test that switching tracks stops the old player. The fade callback currently reads the mutable `current_music_player` after reassignment in [AudioManager](scripts/autoload/audio_manager.gd).
- **New levels** — No stage beyond Magma Run is approved here. If the director wants another, use the [authoring checklist](AIProjectDocs/GodotProjectStructure.md) and move the ending test with the final stage.

## Release work

No export target or release date is set. Once the director picks a platform, choose an icon, install matching standard templates, check in a portable `export_presets.cfg` and test a clean export outside the editor. Verify launch, level completion, replay after relaunch and settings persistence. Keep credentials under ignored `.godot/` and output in `build/`.

The current icon is a transparent placeholder. The old `create_icon.ps1` writes that placeholder to the icon path. It is unnecessary for setup.

## Maintaining this page

When priorities, blockers or verified behavior change, update the review date and the affected row in the same change. Move finished behavior to **Playable now** with a test or observable result. Remove resolved tasks. Record superseded decisions in the [design record](AIProjectDocs/GameDesignDocument.md). Keep proposals separate from approved work.
