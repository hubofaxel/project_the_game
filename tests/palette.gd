extends SceneTree
## Check the palettes, the colors scenes store for the editor, and the switch between
## palettes when the game moves between a daybreak level and an ember level.

const PALETTE_COLOR := preload("res://scripts/classes/palette_color.gd")
const COIN_SCENE := "res://scenes/collectibles/coin.tscn"
const DOOR_SCENE := "res://scenes/levels/exit_door.tscn"
## The large scenery shapes a coin or door can be seen against in each palette.
const SCENERY := {
	"daybreak": ["backdrop", "sky_low", "sun", "sun_halo", "cloud", "cloud_shade"],
	"ember": ["backdrop", "cave_rock", "cave_rock_near"],
}
## Each fill and its rim. One of the pair must reach MIN_CONTRAST on every scenery color.
const RIMMED := {"coin": "coin_rim", "exit_open": "exit_open_rim", "exit_locked": "exit_locked_rim"}
const MIN_CONTRAST := 3.0
const MAIN := preload("res://scenes/main.tscn")
## Heroic Pixel: only the hero wears an outline.
const OUTLINED_SCENE := "res://scenes/characters/player.tscn"
## Each palette's scenery background, and the scripts that draw with roles in code.
const BACKGROUNDS := {
	"daybreak": "res://scenes/backgrounds/daybreak_sky.tscn",
	"ember": "res://scenes/backgrounds/ember_cave.tscn",
}
const ROLE_SCRIPTS := [
	preload("res://scripts/backgrounds/stepped_sky.gd"),
	preload("res://scripts/backgrounds/daybreak_sky.gd"),
	preload("res://scripts/backgrounds/ember_cave.gd"),
]

var issues := PackedStringArray()
var tagged := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_check_palettes()
	for path in _scene_paths("res://scenes"):
		_check_scene(path)
	_check_coin()
	_check_contrast()
	_check_door()
	var game = MAIN.instantiate()
	_check_level_visuals(game.REPLAY_LEVELS)
	await _check_switching(game)
	game.free()
	for issue in issues:
		push_error("Palette: " + issue)
	if issues.is_empty():
		print("PASS: palette colors in %d tagged nodes" % tagged)
	quit(0 if issues.is_empty() else 1)

func _check_palettes() -> void:
	var roles: Array = Palette.THEMES[Palette.DEFAULT].keys()
	for palette in Palette.THEMES:
		var keys: Array = Palette.THEMES[palette].keys()
		if keys.size() != roles.size() or keys.any(func(role): return role not in roles):
			issues.append("palette \"%s\" should have the same roles as \"%s\"" % [palette, Palette.DEFAULT])

func _scene_paths(folder: String) -> PackedStringArray:
	var found := PackedStringArray()
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".tscn"):
			found.append(folder.path_join(file))
	for sub in DirAccess.get_directories_at(folder):
		found.append_array(_scene_paths(folder.path_join(sub)))
	return found

func _saved(state: SceneState, node: int) -> Dictionary:
	var saved := {}
	for index in range(state.get_node_property_count(node)):
		saved[state.get_node_property_name(node, index)] = state.get_node_property_value(node, index)
	return saved

# A level's own tagged nodes store its palette; shared pieces store the default.
func _check_scene(path: String) -> void:
	var state := (load(path) as PackedScene).get_state()
	var palette: String = _saved(state, 0).get("palette", Palette.DEFAULT)
	if not Palette.has_palette(palette):
		issues.append("%s: unknown palette \"%s\"" % [path, palette])
		return
	for node in range(state.get_node_count()):
		var saved := _saved(state, node)
		var where := "%s %s" % [path, state.get_node_path(node)]
		var type := state.get_node_type(node)
		if saved.get("script") != PALETTE_COLOR:
			if type in [&"ColorRect", &"Polygon2D", &"Line2D"] or (type == &"Label" and (
					saved.has("theme_override_colors/font_color") or saved.has("theme_override_colors/font_outline_color"))):
				issues.append("%s: assign PaletteColor and a role" % where)
			continue
		tagged += 1
		var role: String = saved.get("role", "")
		if not Palette.has_role(role):
			issues.append("%s: unknown role \"%s\"" % [where, role])
			continue
		var key := _color_property(type)
		var stored: Variant = saved.get(key, ClassDB.class_get_property_default_value(type, key))
		var expected := Palette.of(role, palette)
		if stored != expected:
			issues.append("%s: saved %s %s, but role \"%s\" in %s is %s" % [where, key, stored, role, palette, expected])
		if role == "outline" and path != OUTLINED_SCENE:
			issues.append("%s: only the hero has an outline" % where)
		if "Magma" in str(state.get_node_path(node)) and role != "hazard":
			issues.append("%s: magma should use role \"hazard\", not \"%s\"" % [where, role])
		var outline_role: String = saved.get("outline_role", "")
		if saved.has("theme_override_colors/font_outline_color") and outline_role.is_empty():
			issues.append("%s: choose an outline_role for the text outline" % where)
		if not outline_role.is_empty():
			if not Palette.has_role(outline_role) or not ClassDB.is_parent_class(type, &"Label"):
				issues.append("%s: outline_role \"%s\" needs a known role on a Label" % [where, outline_role])
				continue
			var outline: Variant = saved.get("theme_override_colors/font_outline_color")
			if outline != Palette.of(outline_role, palette):
				issues.append("%s: saved font_outline_color %s, but role \"%s\" in %s is %s" % [where, outline, outline_role, palette, Palette.of(outline_role, palette)])

func _color_property(type: StringName) -> String:
	if ClassDB.is_parent_class(type, &"Line2D"):
		return "default_color"
	if ClassDB.is_parent_class(type, &"Label"):
		return "theme_override_colors/font_color"
	return "color"

func _check_coin() -> void:
	var coin := (load(COIN_SCENE) as PackedScene).instantiate()
	var texture := (coin.get_node("Sprite2D") as Sprite2D).texture as GradientTexture2D
	var colors := texture.gradient.colors if texture and texture.gradient else PackedColorArray()
	var rim_fade := Palette.of("coin_rim", Palette.DEFAULT)
	rim_fade.a = 0.0
	var expected := PackedColorArray([Palette.of("coin", Palette.DEFAULT), Palette.of("coin", Palette.DEFAULT),
			Palette.of("coin_rim", Palette.DEFAULT), Palette.of("coin_rim", Palette.DEFAULT), rim_fade])
	if colors != expected:
		issues.append("%s Sprite2D: gradient should be coin, coin, coin_rim, coin_rim, faded coin_rim" % COIN_SCENE)
	elif (texture.gradient.offsets[3] - texture.gradient.offsets[2]) * texture.width / 2.0 < 2.0:
		issues.append("%s Sprite2D: the solid rim should be at least 2 pixels wide" % COIN_SCENE)
	coin.free()

# WCAG contrast ratio: 1 is identical, 21 is black on white. Large shapes need about 3.
func _contrast(a: Color, b: Color) -> float:
	var lights := [a, b].map(func(color: Color) -> float:
		var linear := color.srgb_to_linear()
		return 0.2126 * linear.r + 0.7152 * linear.g + 0.0722 * linear.b)
	return (lights.max() + 0.05) / (lights.min() + 0.05)

func _check_contrast() -> void:
	for palette: String in SCENERY:
		for fill: String in RIMMED:
			var fill_color := Palette.of(fill, palette)
			var rim_color := Palette.of(RIMMED[fill], palette)
			if _contrast(fill_color, rim_color) < MIN_CONTRAST:
				issues.append("%s: %s and its rim blend together" % [palette, fill])
			for scenery: String in SCENERY[palette]:
				var behind := Palette.of(scenery, palette)
				var best := maxf(_contrast(fill_color, behind), _contrast(rim_color, behind))
				if best < MIN_CONTRAST:
					issues.append("%s: %s reaches only %.1f:1 against %s" % [palette, fill, best, scenery])

# The rim must stay wide enough to see, inside the door's original 64 × 40 pixels.
func _check_door() -> void:
	var door := (load(DOOR_SCENE) as PackedScene).instantiate() as ColorRect
	var rim: ColorRect = door.get_node("Rim")
	var outer := Rect2(door.position + rim.position, rim.size)
	if outer != Rect2(-32, -40, 64, 40) or outer.grow(-4.0) != Rect2(door.position, door.size) or not rim.show_behind_parent:
		issues.append("%s: expected a 64 × 40 door with a 4 pixel rim behind it" % DOOR_SCENE)
	door.free()

# The level repaints the whole door when its last coin is collected.
func _check_door_state(level: Node, state: String, where: String) -> void:
	var door: ColorRect = level.get_node("Exit/ColorRect")
	if door.color != Palette.of(state, level.palette) or door.get_node("Rim").color != Palette.of(state + "_rim", level.palette):
		issues.append("%s: door should show %s with its rim" % [where, state])
	if door.get_node("Padlock").visible != (state == "exit_locked"):
		issues.append("%s: only a locked door shows its padlock" % where)

# Every level keeps its scenery behind the course and its spike tips visible.
func _check_level_visuals(roster: Array) -> void:
	for script: GDScript in ROLE_SCRIPTS:
		for role in script.get_script_constant_map().get("ROLES", []):
			if not Palette.has_role(role):
				issues.append("%s draws with unknown role \"%s\"" % [script.resource_path, role])
	for index in range(roster.size()):
		var scene: PackedScene = roster[index]
		var path := scene.resource_path
		var level := scene.instantiate()
		var expected_palette := "daybreak" if index < 5 else "ember"
		if level.palette != expected_palette:
			issues.append("%s: expected %s in slot %d, found %s" % [path, expected_palette, index + 1, level.palette])
		var background := level.get_node_or_null("Background")
		var wanted: String = BACKGROUNDS.get(level.palette, "")
		if wanted.is_empty() or background == null or background.scene_file_path != wanted:
			issues.append("%s: needs the %s background %s" % [path, level.palette, wanted])
		elif not background is CanvasLayer or background.layer >= 0:
			issues.append("%s: background should be a CanvasLayer behind the level" % path)
		elif not background.find_children("*", "CollisionObject2D", true, false).is_empty():
			issues.append("%s: background scenery must not collide or hurt" % path)
		var door := level.get_node_or_null("Exit/ColorRect")
		if door != null and door.scene_file_path != DOOR_SCENE:
			issues.append("%s: the exit should use %s" % [path, DOOR_SCENE])
		for spikes in level.find_children("*", "Area2D", true, false):
			if spikes.scene_file_path == "res://scenes/hazards/spikes.tscn":
				_check_spike_tips(spikes, path)
		level.free()

# Check the colored points at the scale used in the course, including the tiny floor spikes.
func _check_spike_tips(spikes: Area2D, path: String) -> void:
	var tips := spikes.get_node_or_null("Tips") as Polygon2D
	if not tips or tips.get("role") != "spike_tip" or not tips.visible or tips.polygons.size() != 4:
		issues.append("%s: %s needs four visible spike tips" % [path, spikes.name])
		return
	for triangle in tips.polygons:
		if triangle.size() != 3:
			issues.append("%s: %s needs triangular spike tips" % [path, spikes.name])
			return
		var bounds := Rect2(tips.polygon[triangle[0]], Vector2.ZERO)
		for point in triangle:
			bounds = bounds.expand(tips.polygon[point])
		var size := (tips.global_transform * bounds).size.round()
		if size.x < 6 or size.y < 8:
			issues.append("%s: %s tip smaller than 6 × 8 pixels" % [path, spikes.name])
			return

func _check_cave(background: CanvasLayer) -> void:
	# Sample peak glow and a new drop without waiting for a random drip.
	background._process(background.pulse_time / 4.0)
	var cracks: Node2D = background.get_node("Cracks")
	if cracks.modulate.v <= 0.0 or cracks.modulate.v > 0.55:
		issues.append("Decorative cracks should stay visible and dimmer than spike tips at peak glow")
	var globs := background.get_node("Globs")
	var count := globs.get_child_count()
	background._drip()
	if globs.get_child_count() != count + 1:
		issues.append("Expected one decorative drip")
		return
	var drip: ColorRect = globs.get_child(-1)
	var opacity := drip.modulate.a
	if drip.color != Palette.of("magma_glow") or opacity <= 0.0 or opacity > 0.5 or drip.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		issues.append("Cave drips should be translucent amber scenery that ignores input")
	# Tiny movements must accumulate even if each frame advances less than half a pixel.
	var start_y := drip.position.y
	for frame in range(60):
		background._process(1.0 / 240.0)
	if drip.position.y <= start_y or drip.modulate.a >= opacity:
		issues.append("Cave drips should fall and fade even at 240 fps")

# Play a daybreak level, then an ember one, then the daybreak one again in the same game.
func _check_switching(game: Node) -> void:
	game.progress_path = OS.get_temp_dir().path_join("palette-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()])
	game.initial_level = game.REPLAY_LEVELS[2]
	root.add_child(game)
	await process_frame
	for number: int in [3, 7, 3]:
		if game.current_level.scene_file_path != game.REPLAY_LEVELS[number - 1].resource_path:
			if not game.load_level(game.REPLAY_LEVELS[number - 1]):
				issues.append("Could not switch to level %d" % number)
				break
		await process_frame
		var palette: String = game.current_level.palette
		if palette == "ember":
			_check_cave(game.current_level.get_node("Background"))
		var checks := {
			"spikes": [_first_with_role(game.current_level, "spike"), "spike"],
			"spike tips": [_first_with_role(game.current_level, "spike_tip"), "spike_tip"],
			"player": [game.player.get_node("PlayerVisual/Body"), "player"],
			"player outline": [game.player.get_node("PlayerVisual/Outline/Body"), "outline"],
			"coin counter": [game.get_node("UI/CoinLabel"), "text"],
		}
		for what in checks:
			var node: CanvasItem = checks[what][0]
			var expected := Palette.of(checks[what][1], palette)
			var shown: Variant = null
			if node is Label:
				shown = node.get_theme_color("font_color")
			elif node != null:
				shown = node.get("color")
			if shown != expected:
				issues.append("Level %d (%s): %s shows %s, expected %s" % [number, palette, what, shown, expected])
		var level: Node = game.current_level
		_check_door_state(level, "exit_locked", "Level %d before its coins" % number)
		for coin in level.get_node("Collectibles").get_children():
			coin.collect()
		_check_door_state(level, "exit_open", "Level %d after its coins" % number)
	if FileAccess.file_exists(game.progress_path):
		DirAccess.remove_absolute(game.progress_path)

func _first_with_role(from: Node, role: String) -> CanvasItem:
	for node in from.find_children("*", "CanvasItem", true, false):
		if node.get_script() == PALETTE_COLOR and node.role == role:
			return node
	return null
