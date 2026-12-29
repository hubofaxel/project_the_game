extends SceneTree
## Exercises coin gates on the replay roster. Movement through the level is covered by smoke.gd.

const MAIN := preload("res://scenes/main.tscn")
const MAGMA_CLIMB := preload("res://scenes/levels/level_5.tscn")

var scenario: String
var completions: int
var replacements: int

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var main = MAIN.instantiate()
	var roster: Array = main.REPLAY_LEVELS
	main.free()
	for index in range(roster.size()):
		# Only Level 5 finishes by landing on a summit. A missing door elsewhere is a failure.
		if roster[index] == MAGMA_CLIMB:
			continue
		var successor: PackedScene = roster[index + 1] if index + 1 < roster.size() else null
		for held_overlap: bool in [false, true]:
			scenario = "Level %d / %s" % [index + 1, "held overlap" if held_overlap else "ordinary entry"]
			var game = MAIN.instantiate()
			game.initial_level = roster[index]
			game.progress_path = OS.get_temp_dir().path_join("gate-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()])
			root.add_child(game)
			var passed := await _exercise_gate(game, held_overlap, successor)
			if FileAccess.file_exists(game.progress_path):
				DirAccess.remove_absolute(game.progress_path)
			game.free()
			paused = false  # Completing the final level pauses the whole tree.
			if not passed:
				quit(1)
				return
	print("PASS: ordinary coin gate progression")
	quit(0)

func _fail(reason: String) -> bool:
	push_error("%s: %s" % [scenario, reason])
	return false

func _settle_overlaps() -> void:
	for tick in range(5):
		await physics_frame
	await process_frame

func _place_at_door(game: Node) -> void:
	game.player.global_position = game.current_level.get_node("Exit/CollisionShape2D").global_position

func _freeze_movement(game: Node) -> void:
	# Keep real area contacts, but don't start the magma chase by teleporting to the exit.
	game.player.set_physics_process(false)
	game.current_level.set_physics_process(false)

func _coins(level: Node) -> Array[Node]:
	return level.get_node("Collectibles").get_children().filter(func(node): return node.is_in_group("coins"))

func _closed_at(game: Node, level: Node, expected_count: int) -> bool:
	return is_instance_valid(level) and game.current_level == level and not level.completed \
			and level.coins_collected == expected_count and level.get_node("Exit").overlaps_body(game.player) \
			and level.get_node("Exit/ColorRect").color == Palette.of("exit_locked", level.palette)

func _check_locked_then_reset(game: Node) -> bool:
	var level: Node = game.current_level
	_freeze_movement(game)
	_place_at_door(game)
	await _settle_overlaps()
	if not _closed_at(game, level, 0):
		return _fail("expected a closed door during empty-handed entry")
	_coins(level)[0].collect()
	game.player.global_position = level.get_node("PlayerSpawn").global_position
	await _settle_overlaps()
	if not is_instance_valid(level) or level.get_node("Exit").overlaps_body(game.player):
		return _fail("expected to leave the door with one coin")
	_place_at_door(game)
	await _settle_overlaps()
	if not _closed_at(game, level, 1):
		return _fail("expected a closed door when re-entering with one coin")
	var old: WeakRef = weakref(level)
	game.restart_game()
	await _settle_overlaps()
	if old.get_ref() != null or game.current_level.coins_collected != 0:
		return _fail("reset did not discard the prior instance and its coin count")
	for coin in _coins(game.current_level):
		if coin.is_collected:
			return _fail("reset left %s collected" % coin.name)
	return true

func _exercise_gate(game: Node, held_overlap: bool, successor: PackedScene) -> bool:
	var level: Node = game.current_level
	if not is_instance_valid(level) or not level.has_node("Collectibles") or not level.has_node("Exit/CollisionShape2D"):
		return _fail("coin gate fixture requires a playable level with collectibles and an exit")
	var total := _coins(level).size()
	if total < 2 or level.coins_total != total:
		return _fail("fixture requires at least two authored coins and a matching runtime total")
	if level.next_level != successor:
		return _fail("the exit destination does not match the replay roster")
	if not held_overlap and not await _check_locked_then_reset(game):
		return false
	level = game.current_level
	var coins := _coins(level)
	if coins.size() != total or level.coins_total != total:
		return _fail("expected the original set of collectibles after reset")
	var source: String = level.scene_file_path
	var old: WeakRef = weakref(level)
	var container := game.get_node("LevelContainer")
	completions = 0
	replacements = 0
	level.level_completed.connect(func(): completions += 1)
	container.child_entered_tree.connect(func(_child): replacements += 1)
	_freeze_movement(game)
	for i in range(total - 1):
		coins[i].collect()

	var last: Collectible = coins.back()
	if held_overlap:
		_place_at_door(game)
		await _settle_overlaps()
		if not _closed_at(game, level, total - 1):
			return _fail("last coin should still be required while the player is inside")
		# Construct the overlap so the last real pickup happens without a second door entry.
		last.global_position = game.player.global_position
	else:
		last.collect()
		await _settle_overlaps()
		if not is_instance_valid(level) or game.current_level != level or level.completed \
				or level.get_node("Exit/ColorRect").color != Palette.of("exit_open", level.palette):
			return _fail("collecting all coins should open the door and wait for entry")
		_place_at_door(game)

	await _settle_overlaps()
	var saved := ConfigFile.new()
	if completions != 1 or container.get_child_count() != 1 or get_nodes_in_group("player") != [game.player]:
		return _fail("expected one completion, one active level and one player")
	if successor == null:
		if replacements != 0 or old.get_ref() == null or game.current_level != level or not level.completed:
			return _fail("the completed final level should stay in place with no replacement")
		var panel: Control = game.get_node("UI/GameOverPanel")
		if not paused or not panel.is_visible_in_tree() or panel.get_node("VBoxContainer/GameOverLabel").text != "All levels complete!" \
				or not panel.get_node("VBoxContainer/LevelsButton").is_visible_in_tree():
			return _fail("expected the paused completion panel with replay available")
	elif replacements != 1 or old.get_ref() != null or paused or game.current_level.scene_file_path != successor.resource_path:
		return _fail("expected one replacement and active play at %s" % successor.resource_path)
	if saved.load(game.progress_path) != OK or saved.get_section_keys("completed") != PackedStringArray([source]) \
			or saved.get_value("completed", source, false) != true:
		return _fail("expected only the completed source level to be unlocked")
	var destination := successor.resource_path if successor != null else "completion panel"
	print("%s: %d coins, one completion, replacements=%d -> %s" % [scenario, total, replacements, destination])
	return true
