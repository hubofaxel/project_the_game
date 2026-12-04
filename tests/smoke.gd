extends SceneTree
## Exercises the real main scene without a display or third-party test packages.

var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func check(condition: bool, description: String) -> void:
	if not condition:
		failures.append(description)
		push_error(description)

func _run() -> void:
	var scene = load("res://scenes/main.tscn") as PackedScene
	if scene == null:
		push_error("Main scene failed to load")
		quit(1)
		return
	var game = scene.instantiate()
	game.progress_path = OS.get_temp_dir().path_join("game-progress-%d.cfg" % Time.get_ticks_usec())
	root.add_child(game)
	current_scene = game
	await process_frame
	check(is_instance_valid(game.player), "Player spawned")
	check(game.player.is_in_group("player"), "Player belongs to player group")
	check(not game.has_node("UI/HealthBar"), "Health bar removed")

	# Allow physics to settle, then exercise actual movement and jump inputs.
	for frame in range(120):
		await physics_frame
	check(game.player.is_on_floor(), "Player lands on a platform")
	var probe := PhysicsPointQueryParameters2D.new()
	for sample in [Vector2(0,-54), Vector2(21,-25), Vector2(-8,30), Vector2(8,30), Vector2(0,0)]:
		probe.position = game.player.to_global(sample)
		check(not game.player.get_world_2d().direct_space_state.intersect_point(probe).is_empty(), "Hitbox covers body at %s" % sample)
	for sample in [Vector2(18,-50), Vector2(21,20), Vector2(0,26)]:
		probe.position = game.player.to_global(sample)
		check(game.player.get_world_2d().direct_space_state.intersect_point(probe).is_empty(), "Hitbox excludes empty space at %s" % sample)
	var start_x: float = game.player.position.x
	Input.action_press("ui_left")
	for frame in range(10):
		await physics_frame
	Input.action_release("ui_left")
	check(game.player.position.x < start_x, "Left input moves player")
	# Inject an input event between physics ticks, as the window normally does.
	await process_frame
	var jump_event = InputEventAction.new()
	jump_event.action = "ui_up"
	jump_event.pressed = true
	Input.parse_input_event(jump_event)
	await physics_frame
	await physics_frame
	Input.action_release("ui_up")
	check(game.player.velocity.y < 0, "Jump input launches player")

	game._toggle_pause()
	await process_frame
	check(paused, "Pause stops scene tree")
	check(not game.player.can_process(), "Player does not process while paused")
	check(game.get_node("UI").can_process(), "Pause menu remains interactive")
	check(game.can_process(), "Pause input handler remains active")
	var levels = game.get_node("UI/LevelsPanel")
	var one = levels.get_node("LevelRow/One")
	var two = levels.get_node("LevelRow/Two")
	var open_levels = game.get_node("UI/PauseMenu/VBoxContainer/LevelsButton")
	open_levels.pressed.emit()
	check(levels.visible and one.disabled and two.disabled, "Unbeaten levels locked")
	one.pressed.emit()
	check(paused and levels.visible, "Locked selection cannot start a level")
	levels.get_node("Back").pressed.emit()
	game.get_node("UI/PauseMenu/VBoxContainer/ResumeButton").pressed.emit()
	check(not paused, "Resume button unpauses game")

	check(not game.has_node("UI/ScoreLabel"), "No score in HUD")
	await touch_exit(game)
	check(game.current_level.level_name == "Level 1", "Empty-handed exit stays locked")
	var coins = game.current_level.get_node("Collectibles").get_children()
	var coin_label = game.get_node("UI/CoinLabel")
	check(coins.size() == 3, "Three tutorial coins spawn")
	check(coin_label.text == "Coins: 0/3", "Coins start at zero")
	for index in range(coins.size()):
		var coin = coins[index]
		game.player.global_position = coin.global_position
		game.player.velocity = Vector2.ZERO
		for frame in range(4):
			await physics_frame
		check(not coin.get_node("Sprite2D").visible, "Touched coin disappears")
		coin.collect()
		check(coin_label.text == "Coins: %d/3" % (index + 1), "Each coin counts once")
	game.player.take_damage(25)
	var old_player = weakref(game.player)
	game._toggle_pause()
	game.get_node("UI/PauseMenu/VBoxContainer/ResetButton").pressed.emit()
	check(not paused, "Reset resumes play")
	await process_frame
	await process_frame
	check(old_player.get_ref() == null, "Restart frees previous player")
	check(game.get_node("LevelContainer").get_child_count() == 1, "Restart leaves one level")

	check(coin_label.text == "Coins: 0/3", "Restart clears coins")
	for coin in game.current_level.get_node("Collectibles").get_children():
		check(not coin.is_collected and coin.get_node("Sprite2D").visible, "Restart restores coin")

	game.player.take_damage(100)
	await create_timer(1.1).timeout
	check(game.get_node("UI/GameOverPanel").visible, "Death shows game over")
	game.get_node("UI/GameOverPanel/VBoxContainer/RestartButton").pressed.emit()
	await process_frame
	check(not game.get_node("UI/GameOverPanel").visible, "Restart hides game over")
	check(game.player.health == 100, "Restart restores player health")
	await check_walls(game)
	game.restart_game()
	Input.action_press("ui_right")
	for frame in range(300):
		await physics_frame
		if game.current_level.level_name == "Level 2":
			break
	Input.action_release("ui_right")
	check(game.current_level.level_name == "Level 2", "Walking right collects three coins and reaches level two")
	game._toggle_pause()
	open_levels.pressed.emit()
	check(not one.disabled and two.disabled, "Only level one unlocked")
	levels.get_node("Back").pressed.emit()
	game._toggle_pause()
	await check_walls(game)
	game.restart_game()
	game._toggle_pause()
	game.get_node("UI/PauseMenu/VBoxContainer/ResetButton").pressed.emit()
	check(game.current_level.level_name == "Level 2" and coin_label.text == "Coins: 0/4", "Reset restores level two")
	var pickups = game.current_level.get_node("Collectibles").get_children()
	for index in range(pickups.size() - 1):
		pickups[index].collect()
	await touch_exit(game)
	check(game.current_level.level_name == "Level 2", "Missing coin keeps exit locked")
	game.player.global_position = pickups.back().global_position
	game.player.velocity = Vector2.ZERO
	for frame in range(5):
		await physics_frame
	check(coin_label.text == "Coins: %d/%d" % [pickups.size(), pickups.size()], "All coins collected")
	await touch_exit(game)
	check(game.current_level.level_name == "Level 3", "Level two leads to level three")
	await touch_exit(game)
	check(not paused and not game.current_level.completed, "Third portal starts locked")
	game.restart_game()
	var positions := {}
	for coin in game.current_level.get_node("Collectibles").get_children():
		positions[coin.name] = coin.global_position
	for hazard in ["Spikes", "Spikes2", "Spikes3", "Spikes4"]:
		for coin in game.current_level.get_node("Collectibles").get_children():
			coin.collect()
		game.player.is_invulnerable = true
		game.player.global_position = game.current_level.get_node(hazard).global_position + Vector2(12, -35)
		for frame in range(5):
			await physics_frame
		check(game.current_level.level_name == "Level 3", "Death restarts the same level")
		check(game.player.position.distance_to(game.current_level.get_node("PlayerSpawn").position) < 10, "Spike death returns to spawn")
		check(coin_label.text == "Coins: 0/4", "Spike death clears coin counter")
		for coin in game.current_level.get_node("Collectibles").get_children():
			check(not coin.is_collected and coin.get_node("Sprite2D").visible and coin.global_position == positions[coin.name], "Coins respawn at their placed positions")
	var strip = game.current_level.get_node("Spikes")
	for coin in game.current_level.get_node("Collectibles").get_children():
		game.player.global_position = coin.global_position
		for frame in range(4):
			await physics_frame
	check(coin_label.text == "Coins: 4/4", "All edited third-level coins can be picked up")
	game.player.global_position = strip.global_position + Vector2(-80, -32)
	for frame in range(5):
		await physics_frame
	Input.action_press("ui_right")
	var spike_jump := InputEventAction.new()
	spike_jump.action = "ui_up"
	spike_jump.pressed = true
	Input.parse_input_event(spike_jump)
	for frame in range(120):
		await physics_frame
		if paused:
			break
	Input.action_release("ui_up")
	Input.action_release("ui_right")
	check(paused and game.get_node("UI/GameOverPanel").visible, "Final exit shows completion")
	game.get_node("UI/GameOverPanel/VBoxContainer/RestartButton").pressed.emit()
	check(not paused and coin_label.text == "Coins: 0/4", "Can replay after winning")
	game._toggle_pause()
	open_levels.pressed.emit()
	check(not one.disabled and not two.disabled and not levels.get_node("LevelRow/Three").disabled, "All completed levels unlocked")
	one.pressed.emit()
	check(not paused and game.current_level.level_name == "Level 1", "Replays level one")
	game._toggle_pause()
	open_levels.pressed.emit()
	two.pressed.emit()
	check(not paused and game.current_level.level_name == "Level 2", "Replays level two")
	game._toggle_pause()
	open_levels.pressed.emit()
	levels.get_node("LevelRow/Three").pressed.emit()
	check(not paused and game.current_level.level_name == "Level 3", "Replays level three")
	var reopened = scene.instantiate()
	reopened.progress_path = game.progress_path
	root.add_child(reopened)
	check(reopened._has_beaten(0) and reopened._has_beaten(1) and reopened._has_beaten(2), "Replay unlocks survive relaunch")
	reopened.queue_free()
	DirAccess.remove_absolute(game.progress_path)
	game.queue_free()
	await process_frame
	print("Gameplay smoke tests: ", failures.size(), " failures")
	quit(0 if failures.is_empty() else 1)


func touch_exit(game: Node) -> void:
	game.player.global_position = game.current_level.get_node("Exit").global_position
	game.player.velocity = Vector2.ZERO
	for frame in range(5):
		await physics_frame

func check_walls(game: Node) -> void:
	for direction in [-1, 1]:
		var action := "ui_left" if direction == -1 else "ui_right"
		var edge_x := 64 if direction == -1 else 1216
		game.player.position = Vector2(edge_x, 648)
		game.player.velocity = Vector2.ZERO
		Input.action_press(action)
		for frame in range(35):
			await physics_frame
		Input.action_release(action)
		check(game.player.is_on_wall() and game.player.is_on_floor(), "Side wall stops player on solid ground")
		check(game.player.position.x > 12 and game.player.position.x < 1268, "Player stays inside level")
