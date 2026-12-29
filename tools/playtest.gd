extends SceneTree
## Start the real game at a replay slot without reading or writing the player's unlocks.

var progress_path := OS.get_temp_dir().path_join("playtest-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()])

func _initialize() -> void:
	_start.call_deferred()

func _start() -> void:
	var args := OS.get_cmdline_user_args()
	var number := args[-1].to_int() if not args.is_empty() else 0
	var main := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	if main == null or not main.can_instantiate():
		push_error("Could not load the configured main scene for playtesting.")
		quit(1)
		return
	var game = main.instantiate()
	if number < 1 or number > game.REPLAY_LEVELS.size():
		push_error("Choose a level from 1 to %d." % game.REPLAY_LEVELS.size())
		game.free()
		quit(1)
		return
	game.progress_path = progress_path
	game.initial_level = game.REPLAY_LEVELS[number - 1]
	root.add_child(game)
	current_scene = game
	if not is_instance_valid(game.current_level) or not is_instance_valid(game.player):
		push_error("Could not start playtest at level %d." % number)
		quit(1)
		return
	print("Playtest: %s with temporary progress" % game.current_level.scene_file_path)

func _finalize() -> void:
	if FileAccess.file_exists(progress_path):
		DirAccess.remove_absolute(progress_path)
