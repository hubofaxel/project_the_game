# Game design and prior decisions

**Project_the_Game** is a personal 2D platformer for desktop. The player learns a jump by feel, uses it under pressure and gets another attempt immediately after hitting a hazard. The director owns the next experiment. See the [roadmap](../ROADMAP.md) for unfinished work.

## What the player does

Move and vary jump height with the [current controls](../README.md#play). A pickup disappears and adds one to the coin counter. On coin stages every coin is required, even when the player is already standing in the exit. Spikes, active magma and Reset restore the current attempt. A completed stage stays unlocked in Levels. Relaunching starts the campaign at Level 1.

| Stage | Coins | What to notice |
| --- | ---: | --- |
| 1 | 3 | Walk right through the coins to open the door. |
| 2 | 4 | Jump to reach the pickups. |
| 3 | 4 | Clear the spikes. A hit returns every coin to its starting position. |
| 4 | 6 | Traverse a scrolling course while the counter stays put. |
| 5 · Magma Climb | — | Start the rise with E or the button, then land on the summit. The counter hides. The replay skull becomes a crown. |
| 6 · Hop and Hold | 4 | Both jump hints stay in view for the two corridors. Tap under the low ceilings, hold to clear the tall step and pit. |
| 7 · Crumble Bridge | 4 | Move before cracked platforms shake loose. Wait for them to return. |
| 8 · The Crumbling Tower | 4 | Climb past ledge spikes and crumbling footholds without a magma chase. |
| 9 · Over and Under | 5 | Go out below the roof and back over it. Falling through the skylight lands at a safe rest stop. |
| 10 · Magma Run | 5 | The wall waits until the player moves right from spawn. Escape with every coin to reach the completion panel and replay menu. |

Stage names here are design shorthand. The [replay menu](../scenes/main.tscn) uses numbers. [Main](../scripts/main.gd) defines their order.

## Decisions to preserve

| Prior decision | What it means for the next change | Evidence |
| --- | --- | --- |
| Forgiving jumps and precise stops | At the default physics rate, releasing left or right stops horizontal drift on ground and in air. A jump just after leaving an edge or pressed shortly before landing still works. Only the feet should catch jump-through ledges. | `de7b004`, `0726ce7`, [controller](../scripts/classes/player_controller.gd), [ledge](../scripts/levels/magma_ledge.gd) |
| One attempt at a time | A failed destination must leave the current player, HUD and unlocks intact. Late signals from a discarded attempt must have no effect. Save the completed stage, including the last one. | `48b9051`, `0435167`, [load test](../tests/level_load.gd) |
| Menus work from the keyboard | Pause starts on Resume, a win offers Levels and Game Over offers Restart. Keep the highlight on usable buttons. Back returns to the control that opened the picker. | [Keyboard controls](../README.md#play), [key-event tests](../tests/smoke.gd) |
| The route teaches the late stages | Over and Under replaced Trapdoor Run. Level 9 leads into 10. Both use the course and coins for guidance without in-level labels. Earlier endings are historical. | `b7a2ecc`, [route tests](../tests/smoke.gd) |
| Heroic Pixel separates danger from decoration | Daybreak sky on 1–5 replaced the early Classic look. Ember cave on 6–10 is the starting point for new stages. The hero keeps the only dark outline. On 2026-12-29 the older rule that nothing else gets an edge was relaxed: coins and doors carry a rim in their own shade so they show on both the pale sky and the dark cave. A locked door has a padlock. Dark spikes have hot tips at least 6 × 8 pixels at 1280 × 720. Magma uses the hazard color. Cave cracks and falling drops stay dimmer than the tips. Drips and clouds never collide. | `f3970d5`, `bf9c5c5`, [palette](../scripts/classes/palette.gd), [visual checks](../tests/palette.gd) |

## Useful tuning experiments

- **Jump height** — In [PlayerController](../scripts/classes/player_controller.gd), `jump_cut` keeps 0.5 of the upward speed when released early. Lower it for a shorter tap. Try Level 6 and compare a tap with a held jump. The default ledge grace and early input buffer are each 0.1 seconds.
- **Pressure** — In [Magma Run](../scripts/levels/magma_run.gd), a smaller `lead_limit` keeps the wall closer. Test whether there is still room to read the next jump. Increase [crumble](../scripts/levels/crumble_platform.gd) `shake_time` to give more warning before a drop.

## Earlier ideas

The original notes proposed 3D elements, a title screen, options, rebinding and sound. These remain ideas. The live HUD shows coins where applicable. The health and damage code has a separate Game Over path, while current stage hazards restart immediately. There is no active score or lives loop. Check the [runtime map](ProjectStructureExplanation.md) before extending a dormant system.
