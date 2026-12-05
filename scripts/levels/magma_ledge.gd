# Magma Ledge
# A jump-through ledge that only holds the player by their feet
extends StaticBody2D

# Constants
# How far the feet may sit below the top and still count as standing on it
const FEET_TOLERANCE = 2.0

# Private variables
var _letting_through: PlayerController

# Built-in virtual methods
func _physics_process(_delta: float) -> void:
	# Ledges run before the player each tick, so this decides the player's next move.
	# Until the feet are above the top, the whole body passes through. Without this,
	# the hips or an arm could land on the ledge while the legs hung through it.
	var player := get_tree().get_first_node_in_group("player") as PlayerController
	if player == null:
		return
	var feet_below_top := player.get_feet_y() > global_position.y + FEET_TOLERANCE
	if feet_below_top and _letting_through != player:
		player.add_collision_exception_with(self)
		_letting_through = player
	elif not feet_below_top and _letting_through == player:
		player.remove_collision_exception_with(self)
		_letting_through = null
