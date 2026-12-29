extends SceneTree
## Exercises the real main scene without a display or third-party test packages.

const DROP_HEIGHT := 150.0

var failures: Array[String] = []
var assertion_count := 0

func _initialize() -> void:
	_run.call_deferred()

func check(condition: bool, description: String) -> void:
	assertion_count += 1
	if not condition:
		failures.append(description)
		push_error(description)

# Send real key presses and releases through Godot's GUI, including while paused.
func tap_key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		# Main polls Escape in _process. Give the new panel time to lay out.
		await process_frame
		await process_frame

# Controller buttons go through the project's bindings, just like a real pad's.
func pad_button(button: JoyButton, down: bool) -> void:
	Input.parse_input_event(_pad_event(button, down))

func _pad_event(button: JoyButton, down: bool = true) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = down
	return event

func open_levels_with_keyboard() -> void:
	await tap_key(KEY_ESCAPE)
	await tap_key(KEY_DOWN)
	await tap_key(KEY_DOWN)
	await tap_key(KEY_ENTER)

func _run() -> void:
	var scene = load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	if scene == null:
		push_error("Main scene failed to load")
		quit(1)
		return
	var game = scene.instantiate()
	game.progress_path = OS.get_temp_dir().path_join("game-progress-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()])
	root.add_child(game)
	current_scene = game
	await process_frame
	if not is_instance_valid(game.current_level) or not is_instance_valid(game.player):
		push_error("Startup / Level 1: expected a playable level and player. Check Main.initial_level in scenes/main.tscn.")
		quit(1)
		return
	check(game.current_level.scene_file_path == "res://scenes/levels/level_1.tscn", "Startup opens Level 1")
	check(game.get_node("LevelContainer").get_child_count() == 1, "Startup creates one level")
	check(get_nodes_in_group("player") == [game.player], "Level 1 starts with one player receiving input")
	if not failures.is_empty():
		quit(1)
		return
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
	var left_key := InputEventKey.new()
	left_key.keycode = KEY_LEFT
	left_key.pressed = true
	Input.parse_input_event(left_key)
	Input.flush_buffered_events()
	for frame in range(10):
		await physics_frame
	var release_key := InputEventKey.new()
	release_key.keycode = KEY_LEFT
	Input.parse_input_event(release_key)
	Input.flush_buffered_events()
	check(game.player.position.x < start_x, "Level 1: Left input moves player (start x=%f, after 10 ticks x=%f)" % [start_x, game.player.position.x])
	await physics_frame
	check(is_zero_approx(game.player.velocity.x), "Letting go on the ground stops the player without sliding")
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
	Input.action_press("ui_right")
	for frame in range(6):
		await physics_frame
	Input.action_release("ui_right")
	await physics_frame
	check(not game.player.is_on_floor() and is_zero_approx(game.player.velocity.x), "Letting go in mid-air stops sideways drift")
	await check_forgiving_jump(game.player)

	var pause_menu: Control = game.get_node("UI/PauseMenu")
	var resume: Button = pause_menu.get_node("VBoxContainer/ResumeButton")
	var reset: Button = pause_menu.get_node("VBoxContainer/ResetButton")
	var open_levels: Button = pause_menu.get_node("VBoxContainer/LevelsButton")
	var levels: Control = game.get_node("UI/LevelsPanel")
	var back: Button = levels.get_node("Back")
	var one: Button = levels.get_node("LevelRow/One")
	var two: Button = levels.get_node("LevelRow/Two")
	await tap_key(KEY_ESCAPE)
	check(pause_menu.visible and resume.has_focus(), "Escape focuses Resume on first pause")
	check(paused, "Pause stops scene tree")
	check(not game.player.can_process(), "Player does not process while paused")
	check(game.get_node("UI").can_process(), "Pause menu remains interactive")
	check(game.can_process(), "Pause input handler remains active")
	await tap_key(KEY_ENTER)
	check(not paused and not pause_menu.visible and root.gui_get_focus_owner() == null, "Enter resumes and clears menu focus")
	await tap_key(KEY_ESCAPE)
	await tap_key(KEY_DOWN)
	check(reset.has_focus(), "Down from Resume focuses Reset")
	await tap_key(KEY_DOWN)
	check(open_levels.has_focus(), "Down from Reset focuses Levels")
	await tap_key(KEY_ENTER)
	check(levels.visible and one.disabled and two.disabled, "Unbeaten levels locked")
	await tap_key(KEY_UP)
	check(paused and back.has_focus(), "Back keeps focus when every replay is locked")
	await tap_key(KEY_TAB)
	check(back.has_focus(), "Tab cannot focus a locked replay")
	# Even an explicit activation outside keyboard navigation must respect the lock.
	one.pressed.emit()
	check(paused and levels.visible, "Locked selection cannot start a level")
	await tap_key(KEY_ESCAPE)
	check(paused and not levels.visible and open_levels.has_focus(), "Escape returns from Levels to its pause button")
	await tap_key(KEY_ESCAPE)
	check(not paused and not pause_menu.visible, "Another Escape resumes the game")
	if not failures.is_empty():
		quit(1)
		return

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
	await tap_key(KEY_ESCAPE)
	await tap_key(KEY_DOWN)
	await tap_key(KEY_ENTER)
	check(not paused and not pause_menu.visible and root.gui_get_focus_owner() == null, "Escape, Down, Enter resets and resumes play")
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
	check(game.get_node("UI/GameOverPanel/VBoxContainer/RestartButton").has_focus(), "Game Over focuses Restart")
	await tap_key(KEY_ENTER)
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
	await open_levels_with_keyboard()
	check(not one.disabled and two.disabled, "Only level one unlocked")
	await tap_key(KEY_UP)
	check(one.has_focus(), "Up from Back reaches the first completed level")
	await tap_key(KEY_RIGHT)
	check(one.has_focus(), "Right skips locked levels")
	await tap_key(KEY_DOWN)
	check(back.has_focus(), "Down from the replay row returns to Back")
	await tap_key(KEY_ENTER)
	check(paused and open_levels.has_focus(), "Back restores focus to the pause menu's Levels button")
	await tap_key(KEY_ESCAPE)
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
		if game.current_level.level_name == "Level 4":
			break
	Input.action_release("ui_up")
	Input.action_release("ui_right")
	check(game.current_level.level_name == "Level 4", "Third portal loads level four")
	game._toggle_pause()
	open_levels.pressed.emit()
	var four = levels.get_node("LevelRow/Four")
	check(four.disabled, "Level four replay locked before completion")
	levels.get_node("Back").pressed.emit()
	game._toggle_pause()
	for frame in range(20):
		await physics_frame
	Input.action_press("ui_right")
	var camera := root.get_camera_2d()
	check(camera != null and camera.get_screen_center_position().is_equal_approx(Vector2(640, 360)), "Camera frames left edge at spawn")
	var hud_start: Vector2 = coin_label.get_global_transform_with_canvas().origin
	# Sample the editor-authored placements so designers can rearrange this level.
	Input.action_release("ui_right")
	for coin in game.current_level.get_node("Collectibles").get_children():
		game.player.global_position = coin.global_position
		game.player.velocity = Vector2.ZERO
		for frame in range(4):
			await physics_frame
		check(is_equal_approx(camera.get_screen_center_position().y, 360), "Camera stays level")
	game.player.position = Vector2(2070, 648)
	for frame in range(100):
		await physics_frame
	check(camera.get_screen_center_position().is_equal_approx(Vector2(1600, 360)), "Camera stops at right wall")
	check(coin_label.text == "Coins: 6/6", "Fourth level coins collected")
	await touch_exit(game)
	check(coin_label.get_global_transform_with_canvas().origin.is_equal_approx(hud_start), "HUD stays pinned")
	check(game.current_level.level_name == "Level 5", "Fourth portal opens the magma climb")
	var five = levels.get_node("LevelRow/Five")
	game._toggle_pause()
	open_levels.pressed.emit()
	check(five.disabled and five.get_node("Skull").visible and not five.get_node("Crown").visible, "Unbeaten climb has bronze skull")
	levels.get_node("Back").pressed.emit()
	game._toggle_pause()
	var magma = game.current_level.get_node("Magma")
	var start_height: float = magma.position.y
	for frame in range(120):
		await physics_frame
	check(not coin_label.visible and magma.position.y == start_height, "Climb waits for button")
	game.current_level.get_node("StartButton").pressed.emit()
	for frame in range(30):
		await physics_frame
	var climb_camera := root.get_camera_2d()
	check(magma.position.y < start_height and absf(climb_camera.get_screen_center_position().y - (magma.position.y - 320)) < 2, "Camera tracks rising lava")
	game._toggle_pause()
	var paused_height: float = magma.position.y
	for frame in range(15):
		await physics_frame
	check(magma.position.y == paused_height, "Pause freezes magma")
	game._toggle_pause()
	for frame in range(200):
		await physics_frame
	check(not game.current_level.rising and game.current_level.get_node("Magma").position.y == start_height, "Magma death restores idle climb")
	await tap_key(KEY_E)
	await physics_frame
	check(game.current_level.rising, "E starts the climb")
	var tower = game.current_level
	var first_spikes = tower.get_node("Ledges/Ledge04/Spikes")
	game.player.position = first_spikes.global_position + Vector2(12, -16)
	for frame in range(6):
		await physics_frame
	check(game.current_level != tower and not game.current_level.rising, "Ledge spikes reset the climb and switch")
	# From here to the summit, only controller buttons drive the game.
	check(not InputMap.event_is_action(_pad_event(JOY_BUTTON_X), "ui_up") and not InputMap.event_is_action(_pad_event(JOY_BUTTON_X), "ui_cancel")
			and not InputMap.event_is_action(_pad_event(JOY_BUTTON_X), "ui_accept"), "Pad X is not also jump, pause or menu select")
	for button: JoyButton in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP]:
		pad_button(button, true)
		await physics_frame
		await physics_frame
		pad_button(button, false)
	await settle(game.player)
	check(not game.current_level.rising, "Moving and jumping on a pad does not start the climb")
	pad_button(JOY_BUTTON_X, true)
	for frame in range(3):
		await physics_frame
	pad_button(JOY_BUTTON_X, false)
	check(game.current_level.rising and not game.current_level.get_node("StartButton").visible, "Pad X starts the climb and hides the button")
	check(game.current_level.get_node("Floor/Surface").polygon[0].y - game.current_level.get_node("Ledges/Summit").position.y == 2880, "Summit is four screens above floor")
	var steps = game.current_level.get_node("Ledges").get_children()
	var landed := 0
	for frame in range(7000):
		if paused:
			break
		if not is_instance_valid(steps[0]):
			break
		var target = steps[mini(landed, steps.size() - 1)]
		var dx: float = target.position.x - game.player.position.x
		pad_button(JOY_BUTTON_DPAD_RIGHT, false)
		pad_button(JOY_BUTTON_DPAD_LEFT, false)
		if absf(dx) > 8:
			pad_button(JOY_BUTTON_DPAD_RIGHT if dx > 0 else JOY_BUTTON_DPAD_LEFT, true)
		# Hold jump until falling so each jump reaches full height. A press
		# lands on the next tick, so never release while still on the floor.
		if game.player.velocity.y >= 0.0 and not game.player.is_on_floor():
			pad_button(JOY_BUTTON_DPAD_UP, false)
		if game.player.is_on_floor():
			if absf(game.player.position.y + 32 - target.position.y) < 3:
				landed += 1
			elif absf(dx) < 300:
				pad_button(JOY_BUTTON_DPAD_UP, true)
		await physics_frame
	pad_button(JOY_BUTTON_DPAD_RIGHT, false)
	pad_button(JOY_BUTTON_DPAD_LEFT, false)
	pad_button(JOY_BUTTON_DPAD_UP, false)
	await process_frame
	check(landed >= steps.size() - 1 and game.current_level.level_name == "Level 6", "Full climb on a pad reaches summit and opens level six")
	await check_level_six(game)
	if game.current_level.level_name != "Level 7":
		await _finish(game)
		return
	await check_level_seven(game)
	await check_level_eight(game)
	var nine: Button = levels.get_node("LevelRow/Nine")
	game._toggle_pause()
	open_levels.pressed.emit()
	check(nine.disabled, "Level nine replay stays locked until completion")
	nine.pressed.emit()
	check(paused and levels.visible, "Locked level nine cannot be selected")
	game._close_levels()
	game._toggle_pause()
	await check_level_nine(game)
	var ten: Button = levels.get_node("LevelRow/Ten")
	game._toggle_pause()
	open_levels.pressed.emit()
	check(not nine.disabled and ten.disabled, "Level ten replay stays locked until completion")
	ten.pressed.emit()
	check(paused and levels.visible, "Locked level ten cannot be selected")
	game._close_levels()
	game._toggle_pause()
	await check_level_ten(game)
	var completion: Control = game.get_node("UI/GameOverPanel")
	var replay_button: Button = completion.get_node("VBoxContainer/LevelsButton")
	check(replay_button.is_visible_in_tree() and replay_button.has_focus(), "Completion focuses Levels")
	await tap_key(KEY_ENTER)
	check(paused and levels.visible and not completion.visible and back.has_focus(), "Levels opens over the paused final level")
	await tap_key(KEY_ENTER)
	check(paused and replay_button.has_focus() and not levels.visible and not pause_menu.visible,
			"Back restores focus to Levels on the completion panel")
	await tap_key(KEY_ENTER)
	await tap_key(KEY_ESCAPE)
	check(paused and replay_button.has_focus(), "Escape also returns to completion without resuming")
	await tap_key(KEY_ENTER)
	check(levels.visible and not completion.visible, "Levels reopens after Back")
	check(not five.disabled and five.get_node("Crown").visible and not five.get_node("Skull").visible, "Winning awards bronze crown")
	check(not levels.get_node("LevelRow/Six").disabled, "Completed level six unlocks")
	check(not levels.get_node("LevelRow/Seven").disabled, "Completed level seven unlocks")
	check(not levels.get_node("LevelRow/Eight").disabled, "Completed level eight unlocks")
	check(not nine.disabled, "Completed level nine unlocks")
	check(not ten.disabled, "Completed level ten unlocks")
	await tap_key(KEY_UP)
	for step in range(9):
		await tap_key(KEY_RIGHT)
	check(ten.has_focus(), "Right traverses the unlocked row to level ten")
	await tap_key(KEY_LEFT)
	check(nine.has_focus(), "Left selects level nine")
	await tap_key(KEY_ENTER)
	check(not paused and not levels.visible and not completion.visible and game.current_level.level_name == "Level 9",
			"Replaying level nine from completion closes the menus and resumes play")
	await open_levels_with_keyboard()
	await tap_key(KEY_UP)
	for step in range(9):
		await tap_key(KEY_RIGHT)
	await tap_key(KEY_ENTER)
	check(not paused and not levels.visible and root.gui_get_focus_owner() == null and game.current_level.level_name == "Level 10"
			and not game.current_level.running, "Keyboard replay from pause starts level ten with the magma waiting")
	game._toggle_pause()
	open_levels.pressed.emit()
	five.pressed.emit()
	check(not paused and not game.current_level.rising, "Climb replay starts with magma stopped")
	await check_ledge_landings(game)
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
	game._toggle_pause()
	open_levels.pressed.emit()
	check(not four.disabled, "Completed level four unlocks")
	four.pressed.emit()
	check(not paused and game.current_level.level_name == "Level 4", "Replays level four")
	var reopened = scene.instantiate()
	reopened.progress_path = game.progress_path
	root.add_child(reopened)
	check(reopened._has_beaten(0) and reopened._has_beaten(1) and reopened._has_beaten(2) and reopened._has_beaten(3) and reopened._has_beaten(4) and reopened._has_beaten(5) and reopened._has_beaten(6) and reopened._has_beaten(7) and reopened._has_beaten(8) and reopened._has_beaten(9), "Replay unlocks survive relaunch")
	reopened.queue_free()
	await _finish(game)

func _finish(game: Node) -> void:
	DirAccess.remove_absolute(game.progress_path)
	game.queue_free()
	await process_frame
	print("Gameplay smoke tests: %d assertions, %d failures" % [assertion_count, failures.size()])
	quit(0 if failures.is_empty() else 1)


## Tap vs hold, ledge grace, and early presses, on level one's open floor.
## Inputs are set right after a physics_frame await. A press made there is
## seen as just-pressed on the next physics tick; a release applies at once.
func check_forgiving_jump(player: PlayerController) -> void:
	var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
	var full_height := pow(PlayerController.JUMP_VELOCITY, 2) / (2.0 * gravity)
	await settle(player)
	var held: float = await jump_apex(player, 60)
	check(absf(held - full_height) < 8, "Held jump keeps full height (%.1f px)" % held)
	await settle(player)
	var tapped: float = await jump_apex(player, 1)
	check(tapped > 10 and tapped < held * 0.5, "Tapped jump is a short hop (%.1f px)" % tapped)

	# Lifting the player off the ground acts like walking off a ledge.
	for late in [3, 12]:
		await settle(player)
		player.position.y -= 200.0
		player.velocity = Vector2.ZERO
		for tick in range(late - 1):
			await physics_frame
		press_jump()
		await physics_frame
		await physics_frame
		var jumped := player.velocity.y < -400.0
		if late == 3:
			check(jumped, "Jump 0.05 s after leaving a ledge works")
		else:
			check(not jumped, "Jump 0.2 s after leaving a ledge does nothing")

	await settle(player)
	press_jump()
	for tick in range(3):
		await physics_frame
	Input.action_release("ui_up")
	await physics_frame
	var rising_speed := player.velocity.y
	press_jump()
	await physics_frame
	await physics_frame
	check(player.velocity.y > rising_speed, "No extra jump in mid-air")

	var fall_ticks: int = await drop_ticks(player)
	var speed: float = await early_press_speed(player, fall_ticks, 3, true)
	check(is_equal_approx(speed, PlayerController.JUMP_VELOCITY), "Jump pressed 0.05 s before landing fires on landing")
	speed = await early_press_speed(player, fall_ticks, 3, false)
	check(is_equal_approx(speed, PlayerController.JUMP_VELOCITY * player.jump_cut), "Early tap fires a short hop on landing")
	speed = await early_press_speed(player, fall_ticks, 12, true)
	check(speed >= 0.0, "Jump pressed 0.2 s before landing is forgotten")
	await settle(player)

func press_jump() -> void:
	var event := InputEventAction.new()
	event.action = "ui_up"
	event.pressed = true
	Input.parse_input_event(event)

func settle(player: PlayerController) -> void:
	Input.action_release("ui_up")
	var grounded := 0
	for tick in range(240):
		await physics_frame
		grounded = grounded + 1 if player.is_on_floor() else 0
		if grounded >= 5:
			return

func jump_apex(player: PlayerController, hold_ticks: int) -> float:
	var start_y := player.position.y
	var top := start_y
	press_jump()
	for tick in range(1, 120):
		await physics_frame
		if tick == hold_ticks:
			Input.action_release("ui_up")
		top = minf(top, player.position.y)
		if tick > 2 and player.is_on_floor():
			break
	Input.action_release("ui_up")
	return start_y - top

func drop_ticks(player: PlayerController) -> int:
	await settle(player)
	player.position.y -= DROP_HEIGHT
	player.velocity = Vector2.ZERO
	for tick in range(1, 240):
		await physics_frame
		if player.is_on_floor():
			return tick
	return -1

## Drops the player, presses jump `early` ticks before the measured landing,
## and returns vertical speed one tick after touchdown (negative = jumped).
func early_press_speed(player: PlayerController, fall_ticks: int, early: int, hold: bool) -> float:
	await settle(player)
	player.position.y -= DROP_HEIGHT
	player.velocity = Vector2.ZERO
	var landed := false
	for tick in range(1, 240):
		await physics_frame
		if landed:
			break
		landed = player.is_on_floor()
		if tick == fall_ticks - early - 1:
			press_jump()
		elif tick == fall_ticks - early and not hold:
			Input.action_release("ui_up")
	var speed := player.velocity.y
	Input.action_release("ui_up")
	return speed

func _check_jump_hints(level: Node, where: String) -> void:
	var bounds: Array[Rect2] = []
	for hint_name in ["HopHint", "HoldHint"]:
		var hint := level.find_child(hint_name, true, false) as Label
		if hint == null:
			check(false, "Level six needs " + hint_name)
			return
		var outline := hint.get_theme_constant("outline_size")
		var box := hint.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, hint.size)
		bounds.append(box.grow(outline))
		check(hint.is_visible_in_tree() and not hint.text.is_empty() and root.get_visible_rect().encloses(bounds.back()),
				"%s fits on screen %s" % [hint_name, where])
		check(outline > 0 and hint.get("outline_role") == "outline", "%s has a dark text outline %s" % [hint_name, where])
	check(not bounds[0].intersects(bounds[1]), "Jump hints stay separate " + where)

## Level six: tap under the low ceilings and hold for the big step and pit.
func check_level_six(game: Node) -> void:
	var level = game.current_level
	var coin_label = game.get_node("UI/CoinLabel")
	check(coin_label.visible and coin_label.text == "Coins: 0/4", "Level six has four coins")
	await settle(game.player)
	_check_jump_hints(level, "at spawn")

	var ceiling_coin: Node2D = level.get_node("Collectibles/CorridorCoin")
	game.player.global_position = Vector2(ceiling_coin.global_position.x, 640)
	game.player.velocity = Vector2.ZERO
	await settle(game.player)
	press_jump()
	for frame in range(40):
		await physics_frame
		if game.current_level != level:
			break
	Input.action_release("ui_up")
	check(game.current_level != level and game.current_level.level_name == "Level 6", "Full jump under the low ceiling hits the spikes")

	level = game.current_level
	await settle(game.player)
	var hazards: Node2D = level.get_node("Hazards")
	var step: Node2D = level.get_node("Platforms/BigStep")
	var corridor := [
		[hazards.get_node("SmallSpikes1").global_position.x - 60, 1],
		[hazards.get_node("SmallSpikes2").global_position.x - 60, 1],
	]
	var crossed := await run_jumps(game, corridor, left_of(step) - 160)
	check(crossed, "Tapped hops clear the first spiked corridor")
	if not crossed:
		return
	_check_jump_hints(level, "as the camera reaches the big step")
	var course := [
		[left_of(step) - 110, 60],
		[right_of(step) - 40, 1],
		[hazards.get_node("SmallSpikes3").global_position.x - 60, 1],
		[hazards.get_node("PitSpikes1").global_position.x - 70, 60],
	]
	crossed = await run_jumps(game, course, level.get_node("Exit").global_position.x - 100)
	check(crossed, "Held jumps clear the big step and pit")
	if not crossed:
		return
	check(coin_label.text == "Coins: 4/4", "All level six coins can be picked up")
	await _run_to_exit(game, "ui_right")
	check(not paused and game.current_level.level_name == "Level 7", "Level six exit leads to level seven")

## Level seven: cracked blocks hold the player for their shake time, drop away,
## and come back after their return time. Timings come from the blocks
## themselves, so they can be tuned in the Inspector without breaking this.
func check_level_seven(game: Node) -> void:
	var level = game.current_level
	var coin_label = game.get_node("UI/CoinLabel")
	check(coin_label.visible and coin_label.text == "Coins: 0/4", "Level seven has four coins")
	var block = level.get_node("Crumbles/TryIt")
	var shake_ticks := roundi(block.shake_time * Engine.physics_ticks_per_second)
	var return_ticks := roundi(block.return_time * Engine.physics_ticks_per_second)

	# Land on the Try It block and time the shake, then the return.
	game.player.global_position = block.global_position + Vector2(0, -52)
	game.player.velocity = Vector2.ZERO
	var shaking := 0
	for tick in range(shake_ticks + 60):
		await physics_frame
		if block.is_shaking():
			shaking += 1
		if not block.is_solid():
			break
	check(not block.is_solid() and absi(shaking - shake_ticks) <= 2, "Cracked block drops after its shake time (%d ticks)" % shaking)
	check(coin_label.text == "Coins: 1/4", "Try It coin sits on the cracked block")
	var gone := 0
	while not block.is_solid() and gone < return_ticks + 60:
		await physics_frame
		gone += 1
	check(block.is_solid() and absi(gone - return_ticks) <= 2, "Dropped block comes back after its return time (%d ticks)" % gone)

	# A hop from underneath pokes into the block without setting it off.
	await settle(game.player)
	var hop: float = await jump_apex(game.player, 1)
	for tick in range(5):
		await physics_frame
	var reach: float = (game.player.global_position.y - 56 - hop) - (block.global_position.y + 16)
	check(reach < 0 and block.is_solid() and not block.is_shaking(), "Bumping a block from below does not crack it")

	# Drop it again, then hold the player where it would come back.
	game.player.global_position = block.global_position + Vector2(0, -40)
	game.player.velocity = Vector2.ZERO
	for tick in range(shake_ticks + 30):
		await physics_frame
		if not block.is_solid():
			break
	game.player.set_physics_process(false)
	game.player.global_position = block.global_position + Vector2(0, 20)
	for tick in range(return_ticks + 30):
		await physics_frame
	check(not block.is_solid(), "Dropped block waits while the player is in its spot")
	game.player.global_position = Vector2(block.global_position.x - 200, 648)
	for tick in range(3):
		await physics_frame
	check(block.is_solid(), "Dropped block returns once its spot is clear")
	game.player.set_physics_process(true)

	# A full jump on the low bridge hits the spiked ceiling.
	game.player.global_position = level.get_node("Crumbles/LowBridge1").global_position + Vector2(0, -34)
	game.player.velocity = Vector2.ZERO
	await settle(game.player)
	press_jump()
	for frame in range(40):
		await physics_frame
		if game.current_level != level:
			break
	Input.action_release("ui_up")
	check(game.current_level != level and game.current_level.level_name == "Level 7", "Full jump on the low bridge hits the ceiling spikes")

	# Standing still on the bridge drops the player into the spikes.
	level = game.current_level
	game.player.global_position = level.get_node("Crumbles/Bridge2").global_position + Vector2(0, -34)
	game.player.velocity = Vector2.ZERO
	for frame in range(shake_ticks + 90):
		await physics_frame
		if game.current_level != level:
			break
	check(game.current_level != level and game.current_level.level_name == "Level 7", "Standing still on the bridge drops the player into the spikes")
	level = game.current_level
	var all_back := true
	for crumble in level.get_node("Crumbles").get_children():
		all_back = all_back and crumble.is_solid() and not crumble.is_shaking()
	check(all_back and coin_label.text == "Coins: 0/4", "Spike restart brings back every block and coin")

	# Hop across the bridge without stopping, then wait for it to come back.
	var bridge: Array = []
	for index in range(1, 6):
		bridge.append(level.get_node("Crumbles/Bridge%d" % index))
	var takeoffs: Array = [bridge[0].global_position.x - 142]
	for crumble in bridge:
		takeoffs.append(crumble.global_position.x)
	game.player.global_position = Vector2(bridge[0].global_position.x - 248, 648)
	game.player.velocity = Vector2.ZERO
	await settle(game.player)
	var rest_x: float = level.get_node("Ground/RestGround").global_position.x
	check(await hop_across(game, takeoffs, rest_x - 60), "Quick hops cross the bridge to the rest stop")
	check(coin_label.text == "Coins: 1/4", "Hopping the bridge picks up its coin")
	check(not bridge[0].is_solid(), "Bridge blocks drop behind a running player")
	for tick in range(return_ticks + 10):
		await physics_frame
	var bridge_back := true
	for crumble in bridge:
		bridge_back = bridge_back and crumble.is_solid()
	check(bridge_back, "Waiting at the rest stop brings the bridge back")

	# Tapped hops cross the low bridge under the spikes.
	takeoffs = [rest_x + 114]
	for index in range(1, 6):
		takeoffs.append(level.get_node("Crumbles/LowBridge%d" % index).global_position.x)
	var landing_x: float = level.get_node("Ground/LandingGround").global_position.x
	check(await hop_across(game, takeoffs, landing_x - 60), "Tapped hops cross the low bridge")
	check(coin_label.text == "Coins: 2/4", "Hopping the low bridge picks up its coin")

	# Held jumps climb the cracked stairs to the exit tower.
	var tower: Node2D = level.get_node("Platforms/ExitTower")
	var steps: Array = []
	for name in ["Stair1", "Stair2", "Stair3"]:
		steps.append(level.get_node("Crumbles/" + name).global_position)
	steps.append(Vector2(tower.global_position.x - 50, tower.global_position.y - 200))
	var climbed: int = await climb_steps(game, steps)
	check(game.current_level == level and climbed == steps.size(), "Held jumps climb the cracked stairs to the tower (%d of %d)" % [climbed, steps.size()])
	check(coin_label.text == "Coins: 3/4", "Top stair coin collected")

	game.player.global_position = level.get_node("Collectibles/TryItCoin").global_position
	game.player.velocity = Vector2.ZERO
	for frame in range(4):
		await physics_frame
	check(coin_label.text == "Coins: 4/4", "All level seven coins can be picked up")
	await touch_exit(game)
	check(not paused and game.current_level.level_name == "Level 8", "Level seven exit leads to level eight")

## Level eight: a tower with no magma. Falls cost height, not lives; only the
## spikes kill. Positions are read from the scene so the tower can be reshaped.
func check_level_eight(game: Node) -> void:
	var level = game.current_level
	var coin_label = game.get_node("UI/CoinLabel")
	check(coin_label.visible and coin_label.text == "Coins: 0/4", "Level eight has four coins")
	var shake_ticks := roundi(level.get_node("Crumbles/Stair2").shake_time * Engine.physics_ticks_per_second)

	# Falling off a stair or the Duck drops the player lower, alive.
	for spot in ["Crumbles/Stair2", "Crumbles/Duck3"]:
		var block: Node2D = level.get_node(spot)
		game.player.global_position = block.global_position + Vector2(0, -34)
		game.player.velocity = Vector2.ZERO
		for frame in range(shake_ticks * 3 + 120):
			await physics_frame
			if game.current_level != level:
				break
			if game.player.is_on_floor() and game.player.global_position.y > block.global_position.y + 60:
				break
		check(game.current_level == level and game.player.health > 0 and game.player.is_on_floor() and game.player.global_position.y > block.global_position.y + 60, "Dropping through %s lands lower in the tower, alive" % spot)

	# A full jump on the Duck hits the ceiling spikes.
	game.player.global_position = level.get_node("Crumbles/Duck2").global_position + Vector2(0, -34)
	game.player.velocity = Vector2.ZERO
	await settle(game.player)
	press_jump()
	for frame in range(40):
		await physics_frame
		if game.current_level != level:
			break
	Input.action_release("ui_up")
	check(game.current_level != level and game.current_level.level_name == "Level 8", "Full jump on the Duck hits the ceiling spikes")

	# Two hops in a row at the Leap: the second can't reach the high landing.
	level = game.current_level
	var arrival: Node2D = level.get_node("Platforms/LeapArrival")
	var stone: Node2D = level.get_node("Crumbles/Stone")
	game.player.global_position = top_of(arrival) + Vector2(0, -34)
	game.player.velocity = Vector2.ZERO
	await settle(game.player)
	var hopped: bool = await hop_across(game, [arrival.global_position.x - 50, stone.global_position.x], 0.0, -1)
	check(not hopped and game.current_level != level, "A hop off the stepping stone falls into the spikes")

	# The full climb from the floor, using normal controls. Each warm-up
	# ledge has spikes in the middle: land beside them and hop over. On the
	# third ledge, hop over and back for the coin above its spikes. On the
	# crumbling stairs the player has to jump straight away.
	level = game.current_level
	arrival = level.get_node("Platforms/LeapArrival")
	stone = level.get_node("Crumbles/Stone")
	var camera := root.get_camera_2d()
	for frame in range(30):
		await physics_frame
	var floor_view: float = camera.get_screen_center_position().y
	check(is_equal_approx(floor_view + 360, camera.limit_bottom), "Tower view starts with the floor along the bottom edge")
	var warm_up: Array = [
		beside_spikes(level, "Warm1", -1), beside_spikes(level, "Warm1", 1),
		beside_spikes(level, "Warm2", -1), beside_spikes(level, "Warm2", 1),
		beside_spikes(level, "Warm3", -1), beside_spikes(level, "Warm3", 1),
		beside_spikes(level, "Warm3", -1),
	]
	var stairs: Array = []
	for path in ["Crumbles/Stair1", "Crumbles/Stair2", "Crumbles/Stair3", "Crumbles/Stair4"]:
		stairs.append(level.get_node(path).global_position)
	stairs.append(beside_spikes(level, "DuckStart", 1))
	var climbed: int = await climb_steps(game, warm_up, 150.0, 24.0)
	check(coin_label.text == "Coins: 1/4", "Hopping the third warm-up spikes grabs the coin above them")
	climbed += await climb_steps(game, stairs)
	check(game.current_level == level and climbed == warm_up.size() + stairs.size(), "Held jumps climb the warm-up and crumble stairs (%d of %d)" % [climbed, warm_up.size() + stairs.size()])
	for frame in range(60):
		await physics_frame
	var view: Vector2 = camera.get_screen_center_position()
	check(is_equal_approx(view.x, 640) and view.y < floor_view - 500, "Camera climbs with the player and stays inside the tower")

	var duck_start: Node2D = level.get_node("Ledges/DuckStart")
	var takeoffs: Array = [duck_start.global_position.x + 75]
	for index in range(1, 5):
		takeoffs.append(level.get_node("Crumbles/Duck%d" % index).global_position.x)
	var last_duck: Node2D = level.get_node("Crumbles/Duck5")
	check(await hop_across(game, takeoffs, last_duck.global_position.x - 60), "Tapped hops cross the Duck under the spikes")

	var reached: int = await climb_steps(game, [beside_spikes(level, "DuckExit1", -1), beside_spikes(level, "DuckExit2", -1)], 20.0)
	reached += await climb_steps(game, [top_of(arrival)])
	check(game.current_level == level and reached == 3, "The gap past the Duck leads up to the Leap (%d of 3)" % reached)
	check(await hop_across(game, [arrival.global_position.x - 50], stone.global_position.x + 40, -1), "A hop reaches the stepping stone")
	reached = await climb_steps(game, [beside_spikes(level, "LeapLanding", 1), beside_spikes(level, "LeapLanding", -1)], INF, 24.0)
	reached += await climb_steps(game, [top_of(level.get_node("Platforms/Summit"))])
	check(game.current_level == level and reached == 3, "A held jump off the stone lands beside the far spikes, hops them, then reaches the summit (%d of 3)" % reached)
	for frame in range(60):
		await physics_frame
	check(is_equal_approx(camera.get_screen_center_position().y - 360, camera.limit_top), "Summit view stops at the top of the tower")
	check(coin_label.text == "Coins: 4/4", "Climbing the tower collects every coin")
	await touch_exit(game)
	check(not paused and game.current_level.level_name == "Level 9", "Level eight exit leads to level nine")

## Top-center of a solid block, read from its collision shape.
func top_of(body: Node2D) -> Vector2:
	var shape: RectangleShape2D = body.get_node("CollisionShape2D").shape
	return body.global_position - Vector2(0, shape.size.y / 2.0)

## Left and right edges of a solid block, read from its collision shape.
func left_of(body: Node2D) -> float:
	return body.global_position.x - (body.get_node("CollisionShape2D").shape as RectangleShape2D).size.x / 2.0

func right_of(body: Node2D) -> float:
	return body.global_position.x + (body.get_node("CollisionShape2D").shape as RectangleShape2D).size.x / 2.0

## Right edge of a set of spikes, whatever its scale.
func spikes_end(spikes: Node2D) -> float:
	return spikes.global_position.x + 96.0 * spikes.scale.x

## Every spike in the level restarts it. Ceiling spikes are touched head first
## from below, clear of the ceiling block.
func check_every_spike(game: Node, label: String) -> void:
	var level = game.current_level
	var hazard_names: Array[StringName] = []
	for hazard in level.get_node("Hazards").get_children():
		hazard_names.append(hazard.name)
	var missed := PackedStringArray()
	for hazard_name in hazard_names:
		var hazard: Node2D = level.get_node("Hazards").get_node(NodePath(hazard_name))
		var spike_point: Vector2 = hazard.to_global(Vector2(12, -12))
		if absf(hazard.global_rotation) > 1.0:
			spike_point.y += 56
		game.player.global_position = spike_point
		game.player.velocity = Vector2.ZERO
		for frame in range(6):
			await physics_frame
			if game.current_level != level:
				break
		if game.current_level == level:
			missed.append(hazard_name)
		level = game.current_level
	check(missed.is_empty(), "%s: every spike restarts the level (missed %s)" % [label, ", ".join(missed)])

## Holding jump on a spot under spiked ceiling hits the spikes.
func check_full_jump_hits_ceiling(game: Node, spot: Vector2, description: String) -> void:
	var level = game.current_level
	var level_name: String = level.level_name
	game.player.global_position = spot + Vector2(0, -34)
	game.player.velocity = Vector2.ZERO
	await settle(game.player)
	press_jump()
	for frame in range(40):
		await physics_frame
		if game.current_level != level:
			break
	Input.action_release("ui_up")
	check(game.current_level != level and game.current_level.level_name == level_name, description)

func check_coins(game: Node, count: int, total: int, description: String) -> void:
	var text: String = game.get_node("UI/CoinLabel").text
	check(text == "Coins: %d/%d" % [count, total], "%s (%s)" % [description, text])

## Level nine, "Over and Under": hop out under the spiked roof, climb at the
## far end, then run back over the roof to the exit above the start. There is
## no text: the coins and the skylight show the way. Positions are read from
## the scene so the course can be reshaped.
func check_level_nine(game: Node) -> void:
	var level = game.current_level
	check_coins(game, 0, 5, "Level nine starts with five coins")
	check(level.find_children("*", "Label", true, false).is_empty(), "Level nine has no text")
	var spawn: Vector2 = level.get_node("PlayerSpawn").global_position
	var exit: Node2D = level.get_node("Exit")
	check(absf(exit.global_position.x - spawn.x) < 400 and exit.global_position.y < spawn.y - 120, "Level nine's exit sits on the roof right above the start")
	await touch_exit(game)
	check(not paused and game.current_level == level, "Level nine exit stays locked before collecting its coins")
	await check_every_spike(game, "Level nine")

	level = game.current_level
	var shake_ticks := roundi(level.get_node("Crumbles/Bridge2").shake_time * Engine.physics_ticks_per_second)
	await check_full_jump_hits_ceiling(game, level.get_node("Crumbles/Bridge2").global_position, "Full jump on the bridge hits the spiked roof")

	# There is no safe floor under the bridge.
	level = game.current_level
	game.player.global_position = level.get_node("Crumbles/Bridge2").global_position + Vector2(0, -34)
	game.player.velocity = Vector2.ZERO
	for frame in range(shake_ticks + 90):
		await physics_frame
		if game.current_level != level:
			break
	check(game.current_level != level and game.current_level.level_name == "Level 9", "Standing still on the bridge drops the player into the spikes")

	# Falling through the skylight from the roof costs the loop, not a life.
	level = game.current_level
	var rest_top := top_of(level.get_node("Ground/RestGround"))
	game.player.global_position = level.get_node("Crumbles/SkylightStep").global_position + Vector2(0, -34)
	game.player.velocity = Vector2.ZERO
	for frame in range(shake_ticks + 120):
		await physics_frame
		if game.current_level != level or game.player.is_on_floor() and absf(game.player.get_feet_y() - rest_top.y) < 3:
			break
	check(game.current_level == level and game.player.is_on_floor() and absf(game.player.get_feet_y() - rest_top.y) < 3, "Dropping through the skylight lands on the rest stop, alive")

	# The whole loop with normal controls.
	game.restart_game()
	level = game.current_level
	await settle(game.player)
	var crumbles: Node2D = level.get_node("Crumbles")
	var ground: Node2D = level.get_node("Ground")
	var bridge := [[right_of(ground.get_node("StartGround")) - 40, 1]]
	for block in ["Bridge1", "Bridge2", "Bridge3"]:
		bridge.append([crumbles.get_node(block).global_position.x, 1])
	check(await run_jumps(game, bridge, left_of(ground.get_node("RestGround")) + 60), "Tapped hops cross the bridge under the spiked roof")
	check_coins(game, 1, 5, "Hopping the bridge picks up its coin")

	var skylight_coin: Node2D = level.get_node("Collectibles/SkylightCoin")
	await walk_to(game, skylight_coin.global_position.x)
	await jump_apex(game.player, 60)
	check_coins(game, 2, 5, "A held jump under the skylight grabs its coin")

	var squeeze := [
		[right_of(ground.get_node("RestGround")) - 40, 1],
		[crumbles.get_node("Squeeze1").global_position.x, 1],
		[crumbles.get_node("Squeeze2").global_position.x, 1],
		[level.get_node("Hazards/StepSpikes").global_position.x - 40, 1],
		[right_of(ground.get_node("SqueezeStep")) - 40, 1],
		[crumbles.get_node("Squeeze3").global_position.x, 1],
	]
	check(await run_jumps(game, squeeze, left_of(ground.get_node("ClimbGround")) + 40), "Tapped hops cross the squeeze and its small spikes")
	check_coins(game, 3, 5, "Hopping the small spikes picks up their coin")

	var roof_edge: Node2D = level.get_node("Ledges/RoofEdge")
	check(await climb_steps(game, [crumbles.get_node("ClimbStep").global_position, roof_edge.global_position], 150.0) == 2, "Held jumps climb the cracked step onto the roof")
	check_coins(game, 4, 5, "The climb onto the roof grabs its coin")

	# Back along the roof, right to left: held jumps over spikes and the chimney,
	# a hop onto the cracked block in the skylight, and a held jump off it.
	var hazards: Node2D = level.get_node("Hazards")
	var platforms: Node2D = level.get_node("Platforms")
	var roof := [
		[spikes_end(hazards.get_node("RoofSpikes1")) + 70, 60],
		[spikes_end(hazards.get_node("RoofSpikes3")) + 70, 60],
		[right_of(platforms.get_node("RoofChimney")) + 86, 60],
		[left_of(platforms.get_node("Rooftop")) + 32, 1],
		[crumbles.get_node("SkylightStep").global_position.x, 60],
		[spikes_end(hazards.get_node("RoofSpikes4")) + 70, 60],
	]
	check(await run_jumps(game, roof, level.get_node("Exit").global_position.x + 120, -1), "Held jumps cross the roof back to the exit")
	check_coins(game, 5, 5, "Jumping the double spikes on the roof grabs the last coin")
	await _run_to_exit(game, "ui_left")
	check(not paused and game.current_level.level_name == "Level 10", "Level nine's rooftop exit leads to level ten")

func _run_to_exit(game: Node, action: String) -> void:
	var level = game.current_level
	Input.action_press(action)
	for frame in range(60):
		await physics_frame
		if game.current_level != level:
			break
	Input.action_release(action)

## Level ten, "Magma Run": the magma waits until the player sets off, then
## slides right and never stops. Touching it restarts the level. The course
## remixes earlier levels: a warm-up, a spiked squeeze, a big step, a pit row,
## a chimney and the clifftops. Positions are read from the scene.
func check_level_ten(game: Node) -> void:
	var level = game.current_level
	var panel: Control = game.get_node("UI/GameOverPanel")
	check_coins(game, 0, 5, "Level ten starts with five coins")
	check(level.find_children("*", "Label", true, false).is_empty(), "Level ten has no text")
	var magma: Node2D = level.get_node("Magma")
	var start_x: float = magma.position.x
	for frame in range(90):
		await physics_frame
	check(not level.running and magma.position.x == start_x, "The magma waits while the player stands at the start")
	var spawn: Vector2 = level.get_node("PlayerSpawn").global_position
	game.player.global_position = Vector2(start_x - 40, spawn.y)
	for frame in range(5):
		await physics_frame
	check(game.current_level == level, "The magma is harmless before it sets off")
	game.player.global_position = spawn
	await settle(game.player)
	Input.action_press("ui_right")
	for frame in range(20):
		await physics_frame
	Input.action_release("ui_right")
	for frame in range(10):
		await physics_frame
	check(level.running and magma.position.x > start_x, "Walking away from the start sets the magma off")
	game._toggle_pause()
	var paused_x: float = magma.position.x
	for frame in range(15):
		await physics_frame
	check(magma.position.x == paused_x, "Pause freezes the magma")
	game._toggle_pause()
	for frame in range(600):
		await physics_frame
		if game.current_level != level:
			break
	check(game.current_level != level and game.current_level.level_name == "Level 10", "Standing still lets the magma catch the player and restart the level")
	level = game.current_level
	check(not level.running and level.get_node("Magma").position.x == start_x, "A restart puts the magma back at the start, waiting")

	await check_every_spike(game, "Level ten")
	level = game.current_level
	await check_full_jump_hits_ceiling(game, Vector2(level.get_node("Hazards/SmallSpikes1").global_position.x - 80, top_of(level.get_node("Ground/SqueezeGround1")).y), "Full jump in the squeeze hits the spiked ceiling")

	# The whole run with normal controls, ahead of the magma.
	game.restart_game()
	level = game.current_level
	await settle(game.player)
	var ground: Node2D = level.get_node("Ground")
	var platforms: Node2D = level.get_node("Platforms")
	var crumbles: Node2D = level.get_node("Crumbles")
	var hazards: Node2D = level.get_node("Hazards")
	var course := [
		[right_of(ground.get_node("StartGround")) - 36, 1],
		[right_of(ground.get_node("WarmGround")) - 34, 60],
		[hazards.get_node("SmallSpikes1").global_position.x - 40, 1],
		[right_of(ground.get_node("SqueezeGround1")) - 40, 1],
		[crumbles.get_node("Squeeze1").global_position.x, 1],
		[crumbles.get_node("Squeeze2").global_position.x, 1],
		[hazards.get_node("SmallSpikes2").global_position.x - 40, 1],
		[left_of(platforms.get_node("BigStep")) - 164, 60],
		[right_of(platforms.get_node("BigStep")) - 36, 1],
		[crumbles.get_node("Row1").global_position.x + 24, 60],
		[right_of(platforms.get_node("RowPillar")) - 22, 1],
		[crumbles.get_node("Row3").global_position.x + 28, 60],
		[crumbles.get_node("Row4").global_position.x + 36, 1],
	]
	var chimney: Node2D = platforms.get_node("ChimneyFloor")
	check(await run_jumps(game, course, chimney.global_position.x), "Hops and held jumps cross the course to the chimney")
	check_coins(game, 3, 5, "The course's three coins sit on the path")
	var steps := []
	for ledge in ["Chimney1", "Chimney2", "Chimney3"]:
		steps.append(level.get_node("Ledges/" + ledge).global_position)
	var cliff: Node2D = platforms.get_node("Cliff1")
	steps.append(Vector2(left_of(cliff) + 96, top_of(cliff).y))
	check(await climb_steps(game, steps) == steps.size(), "Held jumps climb the chimney ahead of the magma")
	check_coins(game, 4, 5, "The chimney coin sits on the climb")
	var home := [
		[right_of(cliff) - 56, 60],
		[right_of(platforms.get_node("Cliff2")) - 20, 1],
		[crumbles.get_node("Cliff3").global_position.x, 1],
		[crumbles.get_node("Cliff4").global_position.x, 1],
	]
	await run_jumps(game, home, level.get_node("Exit").global_position.x)
	for frame in range(5):
		await process_frame
	check(paused and panel.visible and game.get_node("UI/GameOverPanel/VBoxContainer/GameOverLabel").text == "All levels complete!", "Crossing the clifftops with every coin finishes the game")

## Runs right (direction 1) or left (-1) and jumps at each takeoff mark in
## plan, given as [x, hold ticks]: 1 is a tapped hop, 60 a full held jump.
## True once standing past goal_x without the level restarting.
func run_jumps(game: Node, plan: Array, goal_x: float, direction: int = 1) -> bool:
	var level = game.current_level
	var action := "ui_right" if direction > 0 else "ui_left"
	var next := 0
	var held := 0
	Input.action_press(action)
	for tick in range(1800):
		if held > 0:
			held -= 1
			if held == 0:
				Input.action_release("ui_up")
		if next < plan.size() and held == 0 and game.player.is_on_floor() and (game.player.global_position.x - plan[next][0]) * direction >= 0:
			press_jump()
			held = plan[next][1]
			next += 1
		await physics_frame
		if game.current_level != level or paused:
			break
		if next >= plan.size() and game.player.is_on_floor() and (game.player.global_position.x - goal_x) * direction >= 0:
			break
	Input.action_release(action)
	Input.action_release("ui_up")
	return game.current_level == level and (game.player.global_position.x - goal_x) * direction >= 0

func walk_to(game: Node, x: float) -> void:
	for tick in range(600):
		var dx: float = x - game.player.global_position.x
		Input.action_release("ui_right")
		Input.action_release("ui_left")
		if absf(dx) < 4 and game.player.is_on_floor():
			break
		if absf(dx) >= 4:
			Input.action_press("ui_right" if dx > 0 else "ui_left")
		await physics_frame
	Input.action_release("ui_right")
	Input.action_release("ui_left")

## Runs (right for direction 1, left for -1) and taps a hop at each takeoff
## mark, like a player in a hurry. True once standing past goal_x without the
## level restarting.
func hop_across(game: Node, takeoffs: Array, goal_x: float, direction: int = 1) -> bool:
	var level = game.current_level
	var action := "ui_right" if direction > 0 else "ui_left"
	var next := 0
	Input.action_press(action)
	for tick in range(600):
		Input.action_release("ui_up")
		if next < takeoffs.size() and game.player.is_on_floor() and (game.player.global_position.x - takeoffs[next]) * direction >= 0:
			press_jump()
			next += 1
		await physics_frame
		if game.current_level != level:
			break
		if game.player.is_on_floor() and (game.player.global_position.x - goal_x) * direction >= 0:
			break
	Input.action_release(action)
	Input.action_release("ui_up")
	return game.current_level == level and (game.player.global_position.x - goal_x) * direction >= 0

## Middle of the bare ledge on one side (-1 left, 1 right) of the spikes
## sitting on it. Each set of ledge spikes is named after its ledge.
func beside_spikes(level: Node, ledge_name: String, side: int) -> Vector2:
	var ledge: Node2D = level.get_node("Ledges/" + ledge_name)
	var spikes: Node2D = level.get_node("Hazards/%sSpikes" % ledge_name)
	var half_ledge: float = ledge.get_node("CollisionShape2D").shape.size.x / 2.0
	var spike_width := 0.0
	for point in spikes.get_node("Hitbox").polygon:
		spike_width = maxf(spike_width, point.x)
	var x: float
	if side < 0:
		x = (ledge.global_position.x - half_ledge + spikes.global_position.x) / 2.0
	else:
		x = (spikes.global_position.x + spike_width + ledge.global_position.x + half_ledge) / 2.0
	return Vector2(x, ledge.global_position.y)

## Steers onto each target top in turn with full held jumps, jumping again
## right after each landing (or once within jump_within of the target's x).
## A landing counts once the feet are at the target's height and the player
## is within land_within of its x, so two spots on one ledge can be targets.
## Returns how many targets were reached.
func climb_steps(game: Node, targets: Array, jump_within: float = INF, land_within: float = INF) -> int:
	var level = game.current_level
	var landed := 0
	for tick in range(900):
		if landed >= targets.size() or game.current_level != level:
			break
		var target: Vector2 = targets[landed]
		var dx: float = target.x - game.player.global_position.x
		Input.action_release("ui_right")
		Input.action_release("ui_left")
		if absf(dx) > 8:
			Input.action_press("ui_right" if dx > 0 else "ui_left")
		if game.player.velocity.y >= 0.0 and not game.player.is_on_floor():
			Input.action_release("ui_up")
		if game.player.is_on_floor():
			if absf(game.player.get_feet_y() - target.y) < 3 and absf(dx) <= land_within:
				landed += 1
			elif absf(dx) < jump_within and not Input.is_action_pressed("ui_up"):
				press_jump()
		await physics_frame
	Input.action_release("ui_right")
	Input.action_release("ui_left")
	Input.action_release("ui_up")
	return landed

## Magma ledges hold the player only by the feet: a short jump that gets the
## hips (or one arm) over a ledge falls back down instead of sticking.
func check_ledge_landings(game: Node) -> void:
	var ledge: Node2D = game.current_level.get_node("Ledges/Ledge02")
	var top := ledge.global_position.y
	var cases := [
		["Feet that clear a ledge land on top", Vector2(0, -36), true],
		["Hips over a ledge, feet below, falls through", Vector2(0, -20), false],
		["One arm over a ledge edge does not hold the player", Vector2(-110, -36), false],
	]
	for entry in cases:
		game.player.global_position = ledge.global_position + entry[1]
		game.player.velocity = Vector2.ZERO
		for frame in range(40):
			await physics_frame
		var feet_below_top: float = game.player.global_position.y + 32 - top
		if entry[2]:
			check(game.player.is_on_floor() and absf(feet_below_top) < 1.5, "%s (feet %.1f px below top)" % [entry[0], feet_below_top])
		else:
			check(feet_below_top > 60, "%s (feet %.1f px below top)" % [entry[0], feet_below_top])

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
