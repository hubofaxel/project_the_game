# Main Game Scene
# Entry point for the game, handles scene management and game state
extends Node2D

# Constants
const PLAYER_SCENE = preload("res://scenes/characters/player.tscn")
const LEVEL_BASE = preload("res://scripts/levels/level_base.gd")

const REPLAY_LEVELS = [
	preload("res://scenes/levels/level_1.tscn"),
	preload("res://scenes/levels/level_2.tscn"),
	preload("res://scenes/levels/level_3.tscn"),
	preload("res://scenes/levels/level_4.tscn"),
	preload("res://scenes/levels/level_5.tscn"),
	preload("res://scenes/levels/level_6.tscn"),
	preload("res://scenes/levels/level_7.tscn"),
	preload("res://scenes/levels/level_8.tscn"),
	preload("res://scenes/levels/level_9.tscn"),
	preload("res://scenes/levels/level_10.tscn"),
]

# Exported variables
@export var initial_level: PackedScene

# Public variables
var current_level: Node
var player: PlayerController

# Private variables
var progress_path := "user://completed_levels.cfg"
var _progress := ConfigFile.new()
var _level_scene: PackedScene
var _game_paused: bool = false

# Onready variables
@onready var _ui = $UI
@onready var _pause_menu = $UI/PauseMenu
@onready var _level_container = $LevelContainer

# Built-in virtual methods
func _ready() -> void:
	# Initialize the game
	_pause_menu.visible = false
	
	if FileAccess.file_exists(progress_path):
		if _progress.load(progress_path) != OK:
			push_warning("Could not read completed levels")
	for index in range(REPLAY_LEVELS.size()):
		var button: Button = $UI/LevelsPanel/LevelRow.get_child(index)
		button.pressed.connect(_replay_level.bind(index))
	load_level(initial_level)

func _process(_delta: float) -> void:
	# Handle pause input
	if current_level and Input.is_action_just_pressed("ui_cancel"):
		if $UI/LevelsPanel.visible:
			_close_levels()
		elif not _ui.game_over_panel.visible:
			_toggle_pause()

# Public methods
func restart_game() -> void:
	if not load_level(_level_scene):
		return
	_ui.hide_game_over()
	if _game_paused:
		_toggle_pause()

func load_level(level_scene: PackedScene) -> bool:
	var replacement := _prepare_level(level_scene)
	if replacement == null:
		return false
	_activate_level(level_scene, replacement)
	return true

static func level_contract_error(level: Node) -> String:
	var signals := {
		&"coin_count_changed": [TYPE_INT, TYPE_INT],
		&"spike_death": [],
		&"level_completed": [],
	}
	for event in signals:
		var problem := LEVEL_BASE.signal_error(level, event, signals[event])
		if not problem.is_empty():
			return "root " + problem
	for field in [&"coins_total", &"restarting", &"completed", &"next_level"]:
		if field not in level:
			return "root is missing property %s" % field
	if not level.coins_total is int or level.coins_total < 0:
		return "coins_total must be a nonnegative integer"
	if not level.completed is bool or not level.restarting is bool:
		return "completed and restarting must be booleans"
	if level.next_level != null and not level.next_level is PackedScene:
		return "next_level must be a PackedScene or null"
	# A null destination is a valid ending, but its declaration must also allow a scene.
	for property in level.get_property_list():
		if property.name != "next_level" or property.class_name == &"":
			continue
		if not ClassDB.is_parent_class(&"PackedScene", property.class_name):
			return "next_level cannot hold a PackedScene"
	var spawn := level.get_node_or_null("PlayerSpawn")
	if spawn != null and not spawn is Node2D:
		return "PlayerSpawn must be a Node2D"
	if level is LEVEL_BASE:
		# Use the authored player layers even during the off-tree authoring check.
		var body := PLAYER_SCENE.instantiate() as PlayerController
		var problem: String = level.binding_error(body)
		body.free()
		return problem
	return ""

func _prepare_level(level_scene: PackedScene) -> Node:
	if level_scene == null:
		push_warning("Main.load_level rejected a missing level scene. Assign Main.initial_level for startup.")
		return null
	if not level_scene.can_instantiate():
		push_warning("Main.load_level rejected an empty PackedScene.")
		return null
	var replacement := level_scene.instantiate()
	if replacement == null:
		push_warning("Main.load_level could not instantiate %s." % level_scene.resource_path)
		return null
	var problem := level_contract_error(replacement)
	if not problem.is_empty():
		var path := level_scene.resource_path if not level_scene.resource_path.is_empty() else "<unsaved scene>"
		push_warning("Main.load_level rejected %s: %s." % [path, problem])
		replacement.free()
		return null
	return replacement

func _activate_level(level_scene: PackedScene, replacement: Node) -> void:
	$UI/GameOverPanel/VBoxContainer/LevelsButton.hide()
	if current_level:
		# Detached nodes can still emit until queue_free runs at frame end.
		current_level.coin_count_changed.disconnect(_ui.update_coins)
		player.player_died.disconnect(_on_player_died)
		_level_container.remove_child(current_level)
		current_level.queue_free()
	_level_scene = level_scene
	current_level = replacement
	_level_container.add_child(current_level)
	current_level.coin_count_changed.connect(_ui.update_coins)
	current_level.spike_death.connect(_restart_after_spikes.bind(current_level), CONNECT_DEFERRED)
	current_level.level_completed.connect(_finish_level.bind(current_level), CONNECT_DEFERRED)
	_ui.get_node("CoinLabel").visible = current_level.coins_total > 0
	_ui.update_coins(0, current_level.coins_total)
	_spawn_player()

func _restart_after_spikes(level: Node) -> void:
	if level == current_level:
		restart_game()

func _finish_level(level: Node) -> void:
	if level != current_level or level.restarting:
		return
	var successor: PackedScene = level.next_level
	var replacement: Node
	if successor:
		replacement = _prepare_level(successor)
		if replacement == null:
			level.completed = false
			return
	_progress.set_value("completed", _level_scene.resource_path, true)
	if _progress.save(progress_path) != OK:
		push_warning("Could not save completed levels")
	if replacement:
		_activate_level(successor, replacement)
	else:
		get_tree().paused = true
		_game_paused = true
		_ui.show_game_over("All levels complete!")
		$UI/GameOverPanel/VBoxContainer/LevelsButton.show()
		$UI/GameOverPanel/VBoxContainer/LevelsButton.grab_focus()

func _spawn_player() -> void:
	# Find spawn point in current level
	var spawn_point = current_level.get_node_or_null("PlayerSpawn")
	if spawn_point == null:
		push_warning("No PlayerSpawn node found in level, using default position")
	
	# Instantiate player
	player = PLAYER_SCENE.instantiate()
	
	player.player_died.connect(_on_player_died)
	current_level.add_child(player)
	if spawn_point != null:
		player.global_position = spawn_point.global_position
	var camera := current_level.get_node_or_null("FollowCamera") as Camera2D
	if camera:
		camera.reparent(player, false)
		camera.position = Vector2.ZERO
		camera.reset_smoothing()
		camera.force_update_scroll()

func _toggle_pause() -> void:
	"""
	Toggle game pause state
	"""
	_game_paused = !_game_paused
	get_tree().paused = _game_paused
	_pause_menu.visible = _game_paused
	if _game_paused:
		$UI/PauseMenu/VBoxContainer/ResumeButton.grab_focus()

# Signal handlers
func _on_player_died() -> void:
	"""
	Handle player death
	"""
	# Show game over screen after a short delay
	var dead_player = weakref(player)
	await get_tree().create_timer(1.0, false).timeout
	if dead_player.get_ref() == player and is_instance_valid(player):
		_ui.show_game_over()
		$UI/GameOverPanel/VBoxContainer/RestartButton.grab_focus()

func _on_pause_menu_resume() -> void:
	"""
	Handle resume button pressed in pause menu
	"""
	_toggle_pause()

func _on_pause_menu_quit() -> void:
	"""
	Handle quit button pressed in pause menu
	"""
	get_tree().quit()

func _open_levels() -> void:
	var back: Button = $UI/LevelsPanel/Back
	var previous: Button
	back.focus_neighbor_top = ^"."
	for index in range(REPLAY_LEVELS.size()):
		var button: Button = $UI/LevelsPanel/LevelRow.get_child(index)
		button.disabled = not _has_beaten(index)
		# Disabled buttons still accept arrow and Tab focus unless explicitly skipped.
		button.focus_mode = Control.FOCUS_NONE if button.disabled else Control.FOCUS_ALL
		button.tooltip_text = "Beat this level to unlock replay." if button.disabled else "Replay level %d" % (index + 1)
		if button.disabled:
			continue
		# Keep horizontal navigation in the row, even with gaps in the saved unlocks.
		button.focus_neighbor_bottom = button.get_path_to(back)
		button.focus_neighbor_left = button.get_path_to(previous) if previous else ^"."
		button.focus_neighbor_right = ^"."
		if previous:
			previous.focus_neighbor_right = previous.get_path_to(button)
		else:
			back.focus_neighbor_top = back.get_path_to(button)
		previous = button
	var five := $UI/LevelsPanel/LevelRow/Five
	five.get_node("Skull").visible = five.disabled
	five.get_node("Crown").visible = not five.disabled
	_pause_menu.hide()
	_ui.game_over_panel.hide()
	$UI/LevelsPanel.show()
	back.grab_focus()

func _has_beaten(index: int) -> bool:
	var saved: Variant = _progress.get_value("completed", REPLAY_LEVELS[index].resource_path, false)
	return saved is bool and saved

func _close_levels() -> void:
	$UI/LevelsPanel.hide()
	var menu: Control = _ui.game_over_panel if current_level.completed else _pause_menu
	menu.show()
	menu.get_node("VBoxContainer/LevelsButton").grab_focus()

func _replay_level(index: int) -> void:
	if not $UI/LevelsPanel.visible or not _has_beaten(index):
		return
	if not load_level(REPLAY_LEVELS[index]):
		return
	$UI/LevelsPanel.hide()
	_game_paused = false
	get_tree().paused = false
