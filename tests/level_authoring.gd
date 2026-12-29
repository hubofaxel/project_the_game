extends SceneTree
## Check the configured replay roster and level bindings without entering gameplay.

const SPIKES := preload("res://scenes/hazards/spikes.tscn")

var issues := PackedStringArray()
var pending: Array[PackedScene] = []
var sources := {}

func _initialize() -> void:
	var main_path: String = ProjectSettings.get_setting("application/run/main_scene")
	var main_scene := load(main_path) as PackedScene
	if main_scene == null or not main_scene.can_instantiate():
		issues.append("application/run/main_scene: cannot instantiate %s" % main_path)
	else:
		var main := main_scene.instantiate()
		if main == null:
			issues.append("application/run/main_scene: instantiation failed for %s" % main_path)
		else:
			_check_roster(main)
			main.free()
	for issue in issues:
		push_error("Level authoring: " + issue)
	if issues.is_empty():
		print("PASS: configured level authoring")
	quit(0 if issues.is_empty() else 1)

func _check_roster(main: Node) -> void:
	var roster = main.get("REPLAY_LEVELS")
	if not roster is Array or roster.is_empty():
		issues.append("%s REPLAY_LEVELS: expected a nonempty replay roster" % main.scene_file_path)
		return
	var initial = main.get("initial_level")
	_queue_level(initial, "%s initial_level" % main.scene_file_path)
	if initial is PackedScene and roster[0] is PackedScene and initial.resource_path != roster[0].resource_path:
		issues.append("%s initial_level: expected REPLAY_LEVELS[0] %s, found %s" % [
				main.scene_file_path, roster[0].resource_path, initial.resource_path])
	_check_buttons(main, roster.size())

	# The campaign follows the menu order and ends at the last replay slot.
	var successors := {}
	for index in range(roster.size()):
		var slot := "%s REPLAY_LEVELS[%d]" % [main.scene_file_path, index]
		var scene = roster[index]
		_queue_level(scene, slot)
		if not scene is PackedScene:
			continue
		if successors.has(scene.resource_path):
			issues.append("%s: duplicate replay identity %s" % [slot, scene.resource_path])
			continue
		var next = roster[index + 1] if index + 1 < roster.size() else null
		successors[scene.resource_path] = _destination(next)

	while not pending.is_empty():
		var scene: PackedScene = pending.pop_back()
		var path := scene.resource_path
		if not successors.has(path):
			issues.append("%s: %s is missing from REPLAY_LEVELS" % [sources[path], path])
		var level := scene.instantiate()
		if level == null:
			issues.append("%s: instantiation failed for %s" % [sources[path], path])
			continue
		_check_level(level, main.get_script(), successors)
		level.free()

func _check_buttons(main: Node, count: int) -> void:
	var row := main.get_node_or_null("UI/LevelsPanel/LevelRow")
	var path := "%s UI/LevelsPanel/LevelRow" % main.scene_file_path
	if row == null:
		issues.append("%s: missing replay button row" % path)
		return
	if row.get_child_count() != count:
		issues.append("%s: expected %d replay buttons, found %d children" % [path, count, row.get_child_count()])
	for badge in ["Five/Skull", "Five/Crown"]:
		if not row.get_node_or_null(badge) is CanvasItem:
			issues.append("%s/%s: missing climb replay badge" % [path, badge])
	for index in range(mini(count, row.get_child_count())):
		var button := row.get_child(index) as Button
		if button == null:
			issues.append("%s[%d]: missing replay button" % [path, index])
		elif button.text != str(index + 1):
			issues.append("%s/%s: expected button text \"%d\", found \"%s\"" % [
					path, button.name, index + 1, button.text])

func _queue_level(value: Variant, source: String) -> void:
	if not value is PackedScene or value.resource_path.is_empty() or not value.can_instantiate():
		issues.append("%s: expected a saved, instantiable PackedScene" % source)
		return
	if not sources.has(value.resource_path):
		sources[value.resource_path] = source
		pending.append(value)

func _destination(scene: Variant) -> String:
	if scene == null:
		return "(terminal)"
	return scene.resource_path if scene is PackedScene else "(invalid scene)"

func _check_level(level: Node, main_script: Script, successors: Dictionary) -> void:
	var path := level.scene_file_path
	var contract_error: String = main_script.level_contract_error(level)
	if not contract_error.is_empty():
		issues.append("%s -> %s: %s" % [sources[path], path, contract_error])
		return
	# Each placed spike strip needs its own scene connection, including the ones on ledges.
	for area: Area2D in level.find_children("*", "Area2D", true, false):
		if area.scene_file_path == SPIKES.resource_path and not area.body_entered.is_connected(level._on_spikes_entered):
			issues.append("%s %s: connect body_entered to _on_spikes_entered" % [path, level.get_path_to(area)])
	var next = level.next_level
	if next != null:
		_queue_level(next, "%s next_level" % path)
	if not level.has_node("PlayerSpawn"):
		print("Level authoring: %s PlayerSpawn absent; Main uses the default spawn" % path)
	var actual := _destination(next)
	print("Level authoring: %s -> %s" % [path, actual])
	if successors.has(path) and successors[path] != actual:
		issues.append("%s next_level: REPLAY_LEVELS order expects %s, found %s" % [path, successors[path], actual])
