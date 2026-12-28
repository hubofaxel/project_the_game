@tool
extends Node2D
## Fills the screen with a sky that steps from one palette role at the top to another
## at the bottom, in flat bands like big pixels instead of a smooth blend.

## Every role this background draws with, so tests can check the palettes have them.
const ROLES := ["backdrop", "sky_low"]

@export var top_role: String = "backdrop"
@export var bottom_role: String = "sky_low"
## How tall each flat band is, in pixels.
@export var band: int = 4
@export var size: Vector2 = Vector2(1280, 720)

func _enter_tree() -> void:
	if not Engine.is_editor_hint():
		add_to_group(Palette.GROUP)

## Called when a level switches palettes.
func paint() -> void:
	queue_redraw()

func _draw() -> void:
	var top := Palette.of(top_role)
	var bottom := Palette.of(bottom_role)
	var bands := ceili(size.y / band)
	for index in range(bands):
		var weight := float(index) / maxf(bands - 1, 1)
		draw_rect(Rect2(0, index * band, size.x, band), top.lerp(bottom, weight))
