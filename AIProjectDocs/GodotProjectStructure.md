# Level authoring checklist

Use this when changing the [campaign](GameDesignDocument.md#what-the-player-does). For ownership, see the [runtime map](ProjectStructureExplanation.md).

## Edit a stage

1. Start with its scene in [scenes/levels](../scenes/levels). Keep the existing path to preserve replay keys. Inspect the root script, `PlayerSpawn`, camera limits and `next_level`. Use Main to play the scene because Main creates the player.
2. For a coin stage, use [LevelBase](../scripts/levels/level_base.gd), direct [coin](../scenes/collectibles/coin.tscn) instances under `Collectibles` in the `coins` group, and an `Exit` Area2D with a collision shape and an [exit door](../scenes/levels/exit_door.tscn) instance named `ColorRect`. Keep pickups automatic and non-respawning. Collecting the same coin again would increment the attempt count again. Current partial-pickup tests assume at least two coins.
3. Use the shared [spikes](../scenes/hazards/spikes.tscn) and connect each `body_entered` to the level's `_on_spikes_entered`. Check the hitbox against the drawn points. For jump-through or falling footholds, reuse [magma ledges](../scenes/levels/magma_ledge.tscn) or [crumble platforms](../scenes/levels/crumble_platform.tscn). Verify landings with the player's feet.
4. A new required child belongs in the appropriate `binding_error(player)` so a broken replacement is rejected before progress is saved. Check enabled shapes and compatible collision layers. A root `FollowCamera` follows the player when Main activates the stage.

| Special stage | Bindings to preserve |
| --- | --- |
| [5 · Magma Climb](../scenes/levels/level_5.tscn) | `StartButton`, `Ledges/Ledge01`, `Ledges/Summit`, `Magma` and its climb camera. No coin door. The first foothold activates with the switch. |
| [10 · Magma Run](../scenes/levels/level_10.tscn) | Ordinary coin gate plus `PlayerSpawn`, `Magma` and `Magma/Mass`. The wall measures the player's head start from the spawn. |

## Match the scenery

- Levels 1–5 use `daybreak` and [sky](../scenes/backgrounds/daybreak_sky.tscn). New levels use `ember` and [cave](../scenes/backgrounds/ember_cave.tscn). Instance the matching scene as `Background`, a negative-layer CanvasLayer without collision.
- Use [PaletteColor](../scripts/classes/palette_color.gd) for colored shapes, lines and styled labels. Pick a role from [Palette](../scripts/classes/palette.gd). Save level-local colors in that level's palette and shared pieces in the default palette. They repaint during play. Add new roles across all themes, including the legacy `classic` set.
- Keep spike bodies and tips distinct from `hazard` magma. Only the player's body uses the `outline` role. Coins and doors use a rim in their own shade, and the pair must reach 3:1 against the scenery. Labels can use `outline_role` with an outline size. The coin gradient has its own test. Level 5's existing `ForkStep` tint uses instance modulation, which the stored shape-color check does not cover.

## Change the campaign order

- Keep [Main.initial_level](../scenes/main.tscn), each stage's `next_level`, [REPLAY_LEVELS](../scripts/main.gd) and the numbered `UI/LevelsPanel/LevelRow` buttons aligned. Only the final stage has an empty successor. The `Five` button has a specific Skull and Crown binding.
- For a new stage, add a route, a failure and a replay check in [smoke.gd](../tests/smoke.gd). Move the terminal assertions when the ending moves. [Progression](../tests/progression.gd) tests every roster entry except the summit. Update that fixture for a new completion rule.
- Run `python3 tools/dev.py check-levels`, then follow the [playtest and handoff steps](../README.md#following-a-level-change). Update the campaign table and [roadmap](../ROADMAP.md) when the playable scope changes.
