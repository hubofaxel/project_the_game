# Runtime map

Start with [project.godot](../project.godot) for the main scene, autoloads, input and viewport. The [level checklist](GodotProjectStructure.md) covers editing. The [design record](GameDesignDocument.md) covers intent.

## Who owns what

| Owner | Responsibility |
| --- | --- |
| [Main scene](../scenes/main.tscn) and [Main script](../scripts/main.gd) | Start at `initial_level`, replace the active stage under `LevelContainer`, spawn one player, coordinate pause, completion and replay. The order in `REPLAY_LEVELS` corresponds to children of `UI/LevelsPanel/LevelRow`. |
| [Player](../scenes/characters/player.tscn) and [PlayerController](../scripts/classes/player_controller.gd) | Read movement and jump inputs, apply gravity and jump forgiveness, and move the body. The animated shapes under `PlayerVisual` draw the hero. The `BodyOutline` collision polygon defines the feet. |
| [LevelBase](../scripts/levels/level_base.gd) | Select the palette on entry, count this attempt's coins, open the exit, and emit restart or completion signals. [Magma Climb](../scripts/levels/magma_climb.gd) substitutes a summit for the door. [Magma Run](../scripts/levels/magma_run.gd) extends the door logic with a chase. |
| [Main UI](../scripts/ui/main_ui.gd) | Update `UI/CoinLabel` and show the Game Over or completion message. Pause, reset and quit buttons use scene connections. Main handles the Levels panel. |
| [GameManager](../scripts/autoload/game_manager.gd) | Read settings from `user://save_data.json` and save on window close. Separate level, pause and lives helpers are dormant in this campaign. |
| [AudioManager](../scripts/autoload/audio_manager.gd) | Create audio buses and players and listen for settings changes. Gameplay has no registered soundtrack or sound cues. |

The separate [game_ui.gd](../scripts/ui/game_ui.gd) has an old health-bar interface and is unattached. The active damage path is `PlayerController.take_damage` → `player_died` → Main's delayed Game Over. No campaign level sets a positive time limit. Ordinary spike and magma hits take the immediate restart path below.

## Follow a pickup through replay

1. In [Level 1](../scenes/levels/level_1.tscn), walk right. A [coin](../scenes/collectibles/coin.tscn) detects the player. [Collectible.collect](../scripts/classes/collectible.gd) guards against duplicate pickups, hides the sprite, defers disabling its shape and emits `collected`.
2. LevelBase counts direct children in the `coins` group under `Collectibles`. Each pickup emits `coin_count_changed(count, total)`. Main connects this to `Main UI.update_coins`. The third pickup turns the door and its rim from `exit_locked` to `exit_open`, hides the padlock and schedules a check for a player already inside.
3. A living player in an open exit triggers `level_completed` once. Main handles the signal after the physics callback. It prepares the successor and checks its contract off the scene tree. Rejection clears the completion flag for a retry and leaves the original attempt and progress intact.
4. On success Main marks the **source** scene complete. It disconnects outgoing HUD and death handlers, detaches the old stage, queues it for deletion and adds the new one. The player spawns at `PlayerSpawn`. When present, `FollowCamera` moves under the new player. Level 5 instead keeps `Magma/ClimbCamera` on the rising hazard.
5. Pause and open Levels. Only Level 1 is enabled after this first win on fresh progress. Main checks a boolean `true` in section `completed` of `user://completed_levels.cfg`, keyed by scene resource path. Selecting it loads a fresh Level 1. Moving or renaming a scene changes that key.

## Interruptions and endings

- **Spike or active magma** — The level sets `restarting` and emits `spike_death`. Main ignores stale requests from outgoing stages and reloads the same scene. Reset also reloads it. Coins, platform timers and the player belong to that instance.
- **Pause** — Main and UI keep processing while the stage is paused. Escape opens pause on Resume. Main gives focus to Restart after a Game Over.
- **Levels** — Each time Main opens the panel it excludes locked buttons from keyboard focus and connects the remaining buttons in roster order. Back starts focused and stays reachable with Down. Back or Escape restores focus to the Levels button on the previous panel.
- **Final exit** — A null `next_level` ends the campaign. Main saves the completion, leaves the stage in place, pauses, and shows **All levels complete!** with Levels focused. A replay dismisses the panels and resumes play.

See the [verification matrix](../README.md#validation-and-version-control) for the test that exercises each boundary.
