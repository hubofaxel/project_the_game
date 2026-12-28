extends CanvasLayer
## Daybreak scenery for Levels 1–5: a blue sky, a sun that stays put and a few
## chunky clouds that drift slowly and wrap around. It is drawn behind the level
## and has no collision, so it can never hurt the player.

const ROLES := ["sun", "sun_halo", "cloud", "cloud_shade"]

## How fast the clouds drift right, in pixels per second.
@export_range(0.0, 20.0, 1.0, "suffix:px/s") var drift_speed: float = 6.0
## How much the clouds slide against the camera; 0 keeps them fixed on screen.
@export_range(0.0, 0.5, 0.01) var parallax: float = 0.05

const SCREEN_WIDTH := 1280.0
# Room off each edge so a cloud slides fully out before it wraps.
const MARGIN := 200.0

var _starts: Dictionary = {}
var _time := 0.0

func _ready() -> void:
	for cloud: Node2D in $Clouds.get_children():
		_starts[cloud] = cloud.position.x

func _process(delta: float) -> void:
	_time += delta
	var camera_x := -get_viewport().get_canvas_transform().origin.x
	for cloud: Node2D in _starts:
		# Clouds move in whole pixels so they stay crisp.
		var x: float = _starts[cloud] + _time * drift_speed - camera_x * parallax
		cloud.position.x = roundf(fposmod(x + MARGIN, SCREEN_WIDTH + MARGIN * 2) - MARGIN)
