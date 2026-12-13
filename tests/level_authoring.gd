extends SceneTree
## Check the configured replay roster and level bindings without entering gameplay.

const LEVEL_BASE := preload("res://scripts/levels/level_base.gd")
const MAGMA_CLIMB := preload("res://scripts/levels/magma_climb.gd")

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
	_queue_level(main.get("initial_level"), "%s initial_level" % main.scene_file_path)
	var row := main.get_node_or_null("UI/LevelsPanel/LevelRow")
	var replay_paths := {}
	for index in range(roster.size()):
		if row == null or index >= row.get_child_count() or not row.get_child(index) is Button:
			issues.append("%s UI/LevelsPanel/LevelRow[%d]: missing replay button" % [main.scene_file_path, index])
		var slot := "%s REPLAY_LEVELS[%d]" % [main.scene_file_path, index]
		var scene := roster[index] as PackedScene
		if scene != null:
			if replay_paths.has(scene.resource_path):
				issues.append("%s: duplicate replay identity %s" % [slot, scene.resource_path])
			replay_paths[scene.resource_path] = true
		_queue_level(scene, slot)

	while not pending.is_empty():
		var scene: PackedScene = pending.pop_back()
		var level := scene.instantiate()
		if level == null:
			issues.append("%s: instantiation failed for %s" % [sources[scene.resource_path], scene.resource_path])
			continue
		_check_level(level, main.get_script())
		level.free()

func _queue_level(value: Variant, source: String) -> void:
	if not value is PackedScene or value.resource_path.is_empty() or not value.can_instantiate():
		issues.append("%s: expected a saved, instantiable PackedScene" % source)
		return
	if not sources.has(value.resource_path):
		sources[value.resource_path] = source
		pending.append(value)

func _check_level(level: Node, main_script: Script) -> void:
	var path := level.scene_file_path
	var contract_error: String = main_script.level_contract_error(level)
	if not contract_error.is_empty():
		issues.append("%s -> %s: %s" % [sources[path], path, contract_error])
		return
	var next = level.next_level
	if next != null:
		_queue_level(next, "%s next_level" % path)
	if not level.has_node("PlayerSpawn"):
		print("Level authoring: %s PlayerSpawn absent; Main uses the default spawn" % path)
	if level.get_script() == MAGMA_CLIMB:
		_require_node(level, "StartButton", &"BaseButton")
		_require_node(level, "Ledges/Ledge01", &"Node")
		_require_contact(level, "Ledges/Summit", &"PhysicsBody2D")
		_require_contact(level, "Magma", &"Area2D")
	elif level.get_script() == LEVEL_BASE:
		var coins := _require_node(level, "Collectibles", &"Node")
		if coins:
			for coin in coins.get_children():
				if coin is Collectible and not coin.is_in_group("coins"):
					issues.append("%s %s: collectible is missing the coins group" % [path, level.get_path_to(coin)])
				if coin.is_in_group("coins") and not coin.has_signal("collected"):
					issues.append("%s %s: coins group member is missing the collected signal" % [path, level.get_path_to(coin)])
		_require_contact(level, "Exit", &"Area2D")
		_require_node(level, "Exit/ColorRect", &"ColorRect")
	else:
		print("Level authoring: %s uses a custom level script; checked shared level bindings" % path)
	if next == null:
		print("Level authoring: %s -> (terminal)" % path)
	elif next is PackedScene:
		print("Level authoring: %s -> %s" % [path, next.resource_path])

func _require_node(level: Node, path: NodePath, kind: StringName) -> Node:
	var node := level.get_node_or_null(path)
	if node == null or not node.is_class(kind):
		issues.append("%s %s: expected %s" % [level.scene_file_path, path, kind])
		return null
	return node

func _require_contact(level: Node, path: NodePath, kind: StringName) -> void:
	var contact := _require_node(level, path, kind)
	if contact == null:
		return
	for child in contact.get_children():
		if child is CollisionShape2D and child.shape != null:
			return
		if child is CollisionPolygon2D and child.polygon.size() >= 3:
			return
	issues.append("%s %s: missing collision shape or polygon" % [level.scene_file_path, path])
