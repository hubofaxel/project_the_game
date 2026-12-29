# Magma Run
# A wall of magma slides in from the left once the player sets off, and never stops.
# Touching it restarts the level, like spikes. The exit still needs every coin.
extends "res://scripts/levels/level_base.gd"

# Constants
# Extra speed, per pixel past the lead limit, that pulls the magma back into view
const CATCH_UP = 2.0
# How far the visible ripples reach past the deadly edge, in each direction
const RIPPLE = 10.0
# The magma's top and bottom, in world pixels. It is taller than the level.
const TOP = -600.0
const BOTTOM = 900.0

# Exported variables
## How fast the magma slides right. The player runs at 300.
@export_range(0.0, 300.0, 5.0, "suffix:px/s") var magma_speed: float = 170.0
## How far ahead the player can get before the magma hurries to catch up.
## Smaller keeps the magma close and on screen; larger leaves more room to stop and think.
@export_range(200.0, 2000.0, 10.0, "suffix:px") var lead_limit: float = 950.0
## How far the player walks from the start before the magma sets off.
@export_range(0.0, 400.0, 1.0, "suffix:px") var start_distance: float = 48.0

# Public variables
var running := false

# Private variables
var _start_x := 0.0
var _time := 0.0

# Built-in virtual methods
func binding_error(player: PlayerController) -> String:
	var problem := super.binding_error(player)
	if not problem.is_empty():
		return problem
	# The chase measures its start distance from the authored spawn.
	if not get_node_or_null("PlayerSpawn") is Node2D:
		return "PlayerSpawn: expected Node2D for the magma start distance"
	if not get_node_or_null("Magma/Mass") is Polygon2D:
		return "Magma/Mass: expected Polygon2D"
	return _contact_error("Magma", &"Area2D", player)

func _ready() -> void:
	super._ready()
	_start_x = $PlayerSpawn.global_position.x
	$Magma.body_entered.connect(_on_magma_entered)
	_ripple()

func _physics_process(delta: float) -> void:
	_time += delta
	_ripple()
	if completed or restarting:
		return
	var player := get_node_or_null("Player") as PlayerController
	if player == null:
		return
	if not running:
		# The magma waits until the player steps away from the start.
		running = player.global_position.x > _start_x + start_distance
		if not running:
			return
	var lead: float = player.global_position.x - $Magma.position.x
	$Magma.position.x += (magma_speed + maxf(0.0, lead - lead_limit) * CATCH_UP) * delta

# Private methods
func _ripple() -> void:
	# The deadly edge is the Magma node's x. The drawn edge wobbles around it.
	var points := PackedVector2Array([Vector2(-4000.0, TOP)])
	var y := TOP
	while y <= BOTTOM:
		var wave := sin(y * 0.031 + _time * 4.0) * 0.6 + sin(y * 0.013 - _time * 2.3) * 0.4
		points.append(Vector2(wave * RIPPLE, y))
		y += 24.0
	points.append(Vector2(-4000.0, BOTTOM))
	$Magma/Mass.polygon = points

# Signal handlers
func _on_magma_entered(body: Node2D) -> void:
	# Before the magma sets off it is harmless: a new player is briefly made at the
	# level's origin, inside the magma, before it moves to the spawn point.
	if running and body is PlayerController and not restarting and not completed:
		restarting = true
		spike_death.emit()
