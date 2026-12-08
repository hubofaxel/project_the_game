# Crumble Platform
# A cracked ledge that shakes when stood on, drops away, then comes back.
# Like a magma ledge, it only holds the player by their feet.
extends "res://scripts/levels/magma_ledge.gd"

# Enums
enum State { SOLID, SHAKING, FALLEN }

# Constants
# How far the block sinks while it fades away
const FALL_DISTANCE = 80.0
# How long the drop and the return each take to fade
const FADE_TIME = 0.3
# How far the block rattles sideways just before it drops
const SHAKE_PIXELS = 3.0
# How far past the block's edge the outer foot still counts as standing on it
const FOOT_REACH = 12.0

# Exported variables
## How long the block holds the player before it drops away.
@export_range(0.1, 3.0, 0.05, "suffix:s") var shake_time: float = 0.5
## How long after dropping away the block comes back.
@export_range(0.5, 10.0, 0.1, "suffix:s") var return_time: float = 3.0

# Private variables
var _state: State = State.SOLID
var _timer: float = 0.0
var _fade_in: float = FADE_TIME

# Onready variables
@onready var _shape: CollisionShape2D = $CollisionShape2D
@onready var _visual: Node2D = $Visual
@onready var _half_width: float = (_shape.shape as RectangleShape2D).size.x / 2.0

# Built-in virtual methods
func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	var player := get_tree().get_first_node_in_group("player") as PlayerController
	match _state:
		State.SOLID:
			_fade_in = minf(_fade_in + delta, FADE_TIME)
			_visual.modulate.a = _fade_in / FADE_TIME
			if _is_stood_on(player):
				_state = State.SHAKING
				_timer = 0.0
		State.SHAKING:
			_timer += delta
			# The rattle grows as the drop gets closer
			var strength := SHAKE_PIXELS * _timer / shake_time
			_visual.position = Vector2(sin(_timer * 70.0) * strength, 0.0)
			if _timer >= shake_time:
				_drop()
		State.FALLEN:
			_timer += delta
			var fall := minf(_timer / FADE_TIME, 1.0)
			_visual.position = Vector2(0.0, FALL_DISTANCE * fall * fall)
			_visual.modulate.a = 1.0 - fall
			# Never pop back in around the player's body
			if _timer >= return_time and not _is_player_inside(player):
				_come_back()

# Public methods
func is_solid() -> bool:
	"""
	Whether the block is in place and can be stood on
	"""
	return _state != State.FALLEN

func is_shaking() -> bool:
	"""
	Whether the block is counting down to its drop
	"""
	return _state == State.SHAKING

# Private methods
func _is_stood_on(player: PlayerController) -> bool:
	# Only feet resting on top count; bumps from the side or below do not
	if player == null or not player.is_on_floor():
		return false
	if absf(player.get_feet_y() - global_position.y) > FEET_TOLERANCE:
		return false
	return absf(player.global_position.x - global_position.x) < _half_width + FOOT_REACH

func _is_player_inside(player: PlayerController) -> bool:
	if player == null:
		return false
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _shape.shape
	query.transform = _shape.global_transform
	query.exclude = [get_rid()]
	for hit in get_world_2d().direct_space_state.intersect_shape(query):
		if hit.collider == player:
			return true
	return false

func _drop() -> void:
	_state = State.FALLEN
	_timer = 0.0
	_shape.disabled = true

func _come_back() -> void:
	_state = State.SOLID
	_shape.disabled = false
	_visual.position = Vector2.ZERO
	_fade_in = 0.0
