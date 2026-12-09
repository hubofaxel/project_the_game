# Player Controller
# Handles player movement and physics interactions
class_name PlayerController
extends CharacterBody2D

# Signals
signal health_changed(new_health)
signal player_died

# Constants
const SPEED = 300.0
const JUMP_VELOCITY = -530.0
const MAX_HEALTH = 100

# Exported variables
@export var acceleration = 0.25
## How fast the player stops on the ground after letting go of left/right.
## 1.0 stops dead; lower values slide (0.1 was the old icy feel).
@export_range(0.0, 1.0, 0.05) var friction: float = 1.0
## How fast sideways drift stops in mid-air after letting go of left/right.
## 1.0 drops straight down; lower values keep drifting.
@export_range(0.0, 1.0, 0.05) var air_friction: float = 1.0
## How much upward speed is kept when jump is released while still rising.
## Lower makes taps shorter hops; 1.0 makes every jump full height.
@export_range(0.0, 1.0, 0.05) var jump_cut: float = 0.5
## How long after leaving a ledge a jump still works. 0 turns it off.
@export_range(0.0, 0.3, 0.01, "suffix:s") var coyote_time: float = 0.1
## How long before landing a jump press is remembered. 0 turns it off.
@export_range(0.0, 0.3, 0.01, "suffix:s") var jump_buffer_time: float = 0.1

# Public variables
var health: int = MAX_HEALTH
var is_invulnerable: bool = false

# Private variables
var _gravity = ProjectSettings.get_setting("physics/2d/default_gravity")
var _input_vector = Vector2.ZERO
var _invulnerability_timer: float = 0.0
var _time_since_floor: float = INF
var _time_since_jump_press: float = INF
var _jump_held: bool = false
var _feet_offset: float = 0.0

# Onready variables
@onready var _player_visual = $PlayerVisual
@onready var _animation_player = $AnimationPlayer

# Built-in virtual methods
func _ready() -> void:
	# Initialize the player
	_player_visual.modulate = Color(1, 1, 1, 1)
	health_changed.emit(health)
	# The lowest point of the collision outline is the soles of the feet
	for point in $BodyOutline.polygon:
		_feet_offset = maxf(_feet_offset, point.y)

func _physics_process(delta: float) -> void:
	# Apply gravity and track how long since the player last stood on something
	if is_on_floor():
		_time_since_floor = 0.0
	else:
		velocity.y += _gravity * delta
		_time_since_floor += delta

	# Handle jump, forgiving a press slightly after leaving a ledge or before landing
	if Input.is_action_just_pressed("ui_up"):
		_time_since_jump_press = 0.0
	else:
		_time_since_jump_press += delta
	if _time_since_jump_press <= jump_buffer_time and _time_since_floor <= coyote_time:
		_jump()

	# Letting go of jump while still rising turns it into a short hop
	if _jump_held and (velocity.y >= 0.0 or not Input.is_action_pressed("ui_up")):
		if velocity.y < 0.0:
			velocity.y *= jump_cut
		_jump_held = false

	# Get input direction
	_input_vector.x = Input.get_axis("ui_left", "ui_right")
	
	# Handle horizontal movement
	if _input_vector.x != 0:
		velocity.x = lerp(velocity.x, _input_vector.x * SPEED, acceleration * delta * 60.0)
		_flip_sprite(_input_vector.x)
		
		if is_on_floor():
			_play_animation("run")
	else:
		# Apply friction (capped at a full stop so it never overshoots backwards)
		var friction_to_apply = friction if is_on_floor() else air_friction
		velocity.x = lerp(velocity.x, 0.0, minf(friction_to_apply * delta * 60.0, 1.0))
		
		if is_on_floor():
			_play_animation("idle")
	
	# Handle invulnerability timer
	if is_invulnerable:
		_invulnerability_timer -= delta
		if _invulnerability_timer <= 0:
			_end_invulnerability()
	
	# Move the character
	move_and_slide()

# Public methods
func take_damage(amount: int) -> void:
	"""
	Reduce player health by the specified amount
	"""
	if is_invulnerable:
		return
	
	health = max(0, health - amount)
	health_changed.emit(health)
	
	if health <= 0:
		_die()
	else:
		_start_invulnerability(1.0)
		_play_animation("hurt")

func get_feet_y() -> float:
	"""
	World height of the soles of the player's feet
	"""
	return global_position.y + _feet_offset

func heal(amount: int) -> void:
	"""
	Increase player health by the specified amount
	"""
	health = min(MAX_HEALTH, health + amount)
	health_changed.emit(health)
	_play_animation("heal")

# Private methods
func _jump() -> void:
	"""
	Launch a jump, using up the remembered press and the ledge grace
	"""
	velocity.y = JUMP_VELOCITY
	_jump_held = true
	_time_since_jump_press = INF
	_time_since_floor = INF
	_play_animation("jump")

func _flip_sprite(direction: float) -> void:
	"""
	Flip the sprite based on movement direction
	"""
	if direction < 0:
		_player_visual.scale.x = -1
	else:
		_player_visual.scale.x = 1

func _play_animation(anim_name: String) -> void:
	"""
	Play the specified animation if it's not already playing
	"""
	if _animation_player.has_animation(anim_name) and _animation_player.current_animation != anim_name:
		_animation_player.play(anim_name)

func _start_invulnerability(duration: float) -> void:
	"""
	Make the player invulnerable for the specified duration
	"""
	is_invulnerable = true
	_invulnerability_timer = duration
	# Visual feedback for invulnerability
	_player_visual.modulate = Color(1, 1, 1, 0.5)

func _end_invulnerability() -> void:
	"""
	End the player's invulnerability state
	"""
	is_invulnerable = false
	_invulnerability_timer = 0.0
	_player_visual.modulate = Color(1, 1, 1, 1)

func _die() -> void:
	"""
	Handle player death
	"""
	_play_animation("die")
	player_died.emit()
	# Disable player input
	set_physics_process(false)
	# You might want to add a respawn mechanism or game over logic here
