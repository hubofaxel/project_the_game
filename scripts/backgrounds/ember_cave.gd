extends CanvasLayer
## Ember scenery for Levels 6–10: the back wall of a dark cave with rock along the
## top and bottom. Cracks in the wall glow and pulse, and now and then a small glob
## of magma drips from one, falls and fades out behind the near rock.
## It is all decoration: no collision, drawn behind the level, and the globs are
## small, slow and amber so nobody mistakes them for the real red-orange magma.

const ROLES := ["cave_rock", "cave_rock_near", "magma_glow", "magma_glow_core"]

## Seconds for one slow glow of the cracks, dim to bright and back.
@export_range(0.5, 10.0, 0.1, "suffix:s") var pulse_time: float = 3.0
## Shortest and longest wait between two drips, in seconds.
@export var drip_wait := Vector2(1.5, 4.0)
## How quickly a glob speeds up as it falls. Real gravity in the game is much stronger.
@export_range(10.0, 600.0, 10.0, "suffix:px/s²") var glob_gravity: float = 160.0
## Seconds a glob takes to fade away completely.
@export_range(0.2, 5.0, 0.1, "suffix:s") var glob_life: float = 1.6
## Keep the amber drops and cracks dimmer than the hot spike tips and coins.
const GLOB_ALPHA := 0.4
const GLOB_SIZE := 8.0

var _time := 0.0
var _wait := 0.0
var _rng := RandomNumberGenerator.new()
var _globs: Array[Dictionary] = []

func _ready() -> void:
	_rng.randomize()
	_wait = _rng.randf_range(drip_wait.x, drip_wait.y)

func _process(delta: float) -> void:
	_time += delta
	var glow := 0.4 + 0.1 * sin(_time * TAU / pulse_time)
	$Cracks.modulate = Color(glow, glow, glow, 1.0)
	_wait -= delta
	if _wait <= 0.0:
		_wait = _rng.randf_range(drip_wait.x, drip_wait.y)
		_drip()
	for glob in _globs.duplicate():
		var rect: ColorRect = glob.node
		glob.age += delta
		# Round only the displayed position so slow drops keep moving at high frame rates.
		rect.position.y = roundf(glob.start_y + 0.5 * glob_gravity * glob.age * glob.age)
		rect.modulate.a = GLOB_ALPHA * clampf(1.0 - glob.age / glob_life, 0.0, 1.0)
		if glob.age >= glob_life:
			rect.queue_free()
			_globs.erase(glob)

# A glob starts at the lowest point of a random crack.
func _drip() -> void:
	var cracks := $Cracks.get_children()
	if cracks.is_empty():
		return
	var crack: Node2D = cracks[_rng.randi() % cracks.size()]
	var line: Line2D = crack.get_node("Glow")
	var lowest := line.points[0]
	for point in line.points:
		if point.y > lowest.y:
			lowest = point
	var rect := ColorRect.new()
	rect.size = Vector2(GLOB_SIZE, GLOB_SIZE)
	rect.color = Palette.of("magma_glow")
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.position = (crack.position + lowest - rect.size / 2.0).round()
	rect.modulate.a = GLOB_ALPHA
	$Globs.add_child(rect)
	_globs.append({"node": rect, "start_y": rect.position.y, "age": 0.0})
