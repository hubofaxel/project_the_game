extends "res://scripts/levels/level_base.gd"

@export var rise_speed := 52.0
var rising := false

func binding_error(player: PlayerController) -> String:
	if not get_node_or_null("StartButton") is BaseButton:
		return "StartButton: expected BaseButton"
	if not has_node("Ledges/Ledge01"):
		return "Ledges/Ledge01: expected a node"
	var problem := _contact_error("Ledges/Summit", &"PhysicsBody2D", player)
	if not problem.is_empty():
		return problem
	return _contact_error("Magma", &"Area2D", player)

func _ready() -> void:
	# The first foothold opens with the switch, so every climb starts at the floor.
	$Ledges/Ledge01.process_mode = Node.PROCESS_MODE_DISABLED
	$StartButton.pressed.connect(_start_climb)
	$Magma.body_entered.connect(_on_magma_entered)

func _start_climb() -> void:
	if rising:
		return
	rising = true
	$Ledges/Ledge01.process_mode = Node.PROCESS_MODE_INHERIT
	$StartButton.hide()

func _physics_process(delta: float) -> void:
	if completed or restarting:
		return
	if not rising:
		if Input.is_action_just_pressed("start_climb"):
			_start_climb()
		return
	var player := get_node_or_null("Player") as PlayerController
	if not player:
		return
	# A fast climber pulls the magma along, keeping upcoming landings in view.
	var gap: float = $Magma.position.y - player.position.y
	var speed := rise_speed + maxf(0, gap - 430) * 2.0
	$Magma.position.y -= speed * delta
	if player.is_on_floor():
		for index in range(player.get_slide_collision_count()):
			if player.get_slide_collision(index).get_collider() == $Ledges/Summit:
				completed = true
				level_completed.emit()
				return

func _on_magma_entered(body: Node2D) -> void:
	if rising and not completed and body is PlayerController and not restarting:
		restarting = true
		spike_death.emit()
