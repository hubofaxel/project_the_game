extends SceneTree
## Exercises a rejected level load through Main, with a disposable progress file.

const MAIN := preload("res://scenes/main.tscn")
const LEVEL_ONE := preload("res://scenes/levels/level_1.tscn")
const LEVEL_TWO := preload("res://scenes/levels/level_2.tscn")

var progress_path := OS.get_temp_dir().path_join("level-load-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()])

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	create_timer(15.0).timeout.connect(_timeout)
	var passed := await _exercise_loads()
	_finish(passed)

func _timeout() -> void:
	push_error("Level load rejection and recovery timed out before completion")
	_finish(false)

func _finish(passed: bool) -> void:
	if FileAccess.file_exists(progress_path):
		DirAccess.remove_absolute(progress_path)
	if passed:
		print("PASS: level load rejection and recovery")
	quit(0 if passed else 1)

func _fail(message: String) -> bool:
	push_error("Level load rejection and recovery: " + message)
	return false

func _exercise_loads() -> bool:
	var progress := ConfigFile.new()
	progress.set_value("completed", LEVEL_TWO.resource_path, true)
	if progress.save(progress_path) != OK:
		return _fail("could not create isolated replay progress")
	var saved_bytes := FileAccess.get_file_as_bytes(progress_path)

	var cold = MAIN.instantiate()
	cold.initial_level = null
	cold.progress_path = progress_path
	root.add_child(cold)
	await process_frame
	if cold.current_level != null or cold.player != null or cold.get_node("LevelContainer").get_child_count() != 0:
		return _fail("clearing Main.initial_level on startup left a partial level or player")
	cold.free()

	var game = MAIN.instantiate()
	game.progress_path = progress_path
	root.add_child(game)
	var level = game.current_level
	var player: PlayerController = game.player
	if not is_instance_valid(level) or level.scene_file_path != LEVEL_ONE.resource_path or not is_instance_valid(player):
		return _fail("healthy startup did not produce Level 1 and its player")
	var coin: Collectible = level.get_node("Collectibles/Coin1")
	var hud: Label = game.get_node("UI/CoinLabel")
	player.global_position = coin.global_position
	for tick in range(8):
		await physics_frame
	if not coin.is_collected or level.coins_collected != 1 or hud.text != "Coins: 1/3":
		return _fail("Level 1 fixture did not collect exactly the first coin")

	# A real paused game makes any accidental unpause or dismissal observable.
	game._toggle_pause()
	var menu: Control = game.get_node("UI/PauseMenu")
	var container: Node = game.get_node("LevelContainer")
	if game.load_level(null) != false:
		return _fail("a missing live Level 1 replacement was not explicitly rejected")
	if game.load_level(PackedScene.new()) != false:
		return _fail("an empty PackedScene was accepted as a replacement level")
	if level.is_queued_for_deletion() or player.is_queued_for_deletion() or level.get_parent() != container:
		return _fail("rejection removed or queued the active Level 1 or its player")
	await process_frame
	await process_frame
	if not is_instance_valid(level) or not is_instance_valid(player) or game.current_level != level or game.player != player:
		return _fail("rejection replaced the active Level 1 or its player after deferred work")
	if game._level_scene != LEVEL_ONE or container.get_child_count() != 1 or get_nodes_in_group("player") != [player]:
		return _fail("rejection changed Level 1 ownership or the number of active players")
	if not paused or not game._game_paused or not menu.visible or not hud.visible:
		return _fail("rejection changed the Level 1 pause menu or HUD")
	if not coin.is_collected or level.coins_collected != 1 or hud.text != "Coins: 1/3":
		return _fail("rejection changed the collected coin or its HUD count")
	if game._progress.encode_to_text() != progress.encode_to_text() or FileAccess.get_file_as_bytes(progress_path) != saved_bytes:
		return _fail("rejection changed saved or in-memory replay progress")

	menu.get_node("VBoxContainer/ResumeButton").pressed.emit()
	var start_x := player.global_position.x
	Input.action_press("ui_right")
	for tick in range(12):
		await physics_frame
	Input.action_release("ui_right")
	if paused or player.global_position.x <= start_x + 1.0:
		return _fail("the original Level 1 player did not move right after resuming")

	var previous_level: WeakRef = weakref(level)
	var previous_player: WeakRef = weakref(player)
	# A PackedScene can resolve successfully yet point to a coin instead of a level.
	# Exercise the actual completion signal and deferred Main handler on both attempts.
	level.next_level = preload("res://scenes/collectibles/coin.tscn")
	for collectible in level.get_node("Collectibles").get_children():
		collectible.collect()
	level.get_node("Exit").body_entered.emit(player)
	await process_frame
	await process_frame
	if not is_instance_valid(level) or game.current_level != level or game.player != player:
		return _fail("a bad exit destination displaced the playable Level 1")
	if level.completed or game._has_beaten(0) or FileAccess.get_file_as_bytes(progress_path) != saved_bytes:
		return _fail("a rejected exit locked the door against retry or wrote replay progress")
	level.next_level = LEVEL_TWO
	level.get_node("Exit").body_entered.emit(player)
	await process_frame
	await process_frame
	if previous_level.get_ref() != null or previous_player.get_ref() != null:
		return _fail("Level 1 or its player survived the valid replacement")
	if not is_instance_valid(game.current_level) or game.current_level.scene_file_path != LEVEL_TWO.resource_path:
		return _fail("valid recovery did not activate Level 2")
	if not game._has_beaten(0):
		return _fail("the successful retry did not unlock Level 1 for replay")
	if container.get_child_count() != 1 or get_nodes_in_group("player") != [game.player] or game.player.get_parent() != game.current_level:
		return _fail("Level 2 did not take over with exactly one stage and one player")
	return true
