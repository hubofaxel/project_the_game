extends Node2D

signal coin_count_changed(count: int, total: int)
signal spike_death
signal level_completed

@export var level_name: String = "Level"
@export var next_level: PackedScene
@export var time_limit: float = 0.0
## Which named color set this level uses. The palettes live in scripts/classes/palette.gd.
@export_enum("ember", "daybreak", "classic") var palette: String = "ember"

var coins_collected := 0
var coins_total := 0
var completed := false
var restarting := false
var _time_remaining: float

# An untyped signal argument can carry a compatible value at runtime.
static func signal_error(source: Node, event: StringName, types: Array = []) -> String:
	for definition in source.get_signal_list():
		if definition.name != event:
			continue
		var args: Array = definition.args
		if args.size() != types.size():
			return "signal %s expects %d arguments, found %d" % [event, types.size(), args.size()]
		for index in range(types.size()):
			if args[index].type not in [TYPE_NIL, types[index]]:
				return "signal %s argument %d must be %s" % [event, index + 1, type_string(types[index])]
		return ""
	return "is missing signal %s" % event

# Check required children before Main replaces the playable level.
func binding_error(player: PlayerController) -> String:
	var coins := get_node_or_null("Collectibles")
	if coins == null:
		return "Collectibles: expected a node"
	for coin in coins.get_children():
		if coin is Collectible and not coin.is_in_group("coins"):
			return "%s: collectible is missing the coins group" % get_path_to(coin)
		if coin.is_in_group("coins"):
			var problem := signal_error(coin, &"collected")
			if not problem.is_empty():
				return "%s: %s" % [get_path_to(coin), problem]
		if coin is Collectible and coin.auto_collect:
			var pickup_error := _contact_error(get_path_to(coin), &"Area2D", player)
			if not pickup_error.is_empty():
				return pickup_error
	var exit_error := _contact_error("Exit", &"Area2D", player)
	if not exit_error.is_empty():
		return exit_error
	if not get_node_or_null("Exit/ColorRect") is ColorRect:
		return "Exit/ColorRect: expected ColorRect"
	if not get_node_or_null("Exit/ColorRect/Rim") is ColorRect or not get_node_or_null("Exit/ColorRect/Padlock") is CanvasItem:
		return "Exit/ColorRect: expected the Rim and Padlock from exit_door.tscn"
	return ""

func _contact_error(path: NodePath, kind: StringName, player: PlayerController) -> String:
	var contact := get_node_or_null(path)
	if contact == null or not contact.is_class(kind):
		return "%s: expected %s" % [path, kind]
	if contact is Area2D and (not contact.monitoring or (contact.collision_mask & player.collision_layer) == 0):
		return "%s: expected an area that can detect the player" % path
	if contact is PhysicsBody2D and (contact.collision_layer & player.collision_mask) == 0:
		return "%s: expected a surface the player can land on" % path
	for child in contact.get_children():
		if child is CollisionShape2D and not child.disabled and child.shape != null:
			return ""
		if child is CollisionPolygon2D and not child.disabled and child.polygon.size() >= 3:
			return ""
	return "%s: missing enabled collision shape or polygon" % path

func _enter_tree() -> void:
	# Shared pieces such as spikes, walls and the player take this level's colors.
	Palette.use(palette, get_tree())

func _ready() -> void:
	for coin in $Collectibles.get_children():
		if coin.is_in_group("coins"):
			coins_total += 1
			coin.collected.connect(_on_coin_collected)
	_time_remaining = time_limit
	$Exit.body_entered.connect(_on_exit_entered)
	_update_exit()

func _process(delta: float) -> void:
	if _time_remaining > 0 and not completed:
		_time_remaining -= delta
		if _time_remaining <= 0:
			var player := get_tree().get_first_node_in_group("player") as PlayerController
			if player:
				player.take_damage(999)

func _on_coin_collected() -> void:
	coins_collected += 1
	coin_count_changed.emit(coins_collected, coins_total)
	_update_exit()
	if _has_all_coins():
		_check_open_exit.call_deferred()

func _has_all_coins() -> bool:
	return coins_collected == coins_total

func _check_open_exit() -> void:
	if is_inside_tree():
		for body in $Exit.get_overlapping_bodies():
			_on_exit_entered(body)

func _update_exit() -> void:
	var role := "exit_open" if _has_all_coins() else "exit_locked"
	$Exit/ColorRect.color = Palette.of(role, palette)
	$Exit/ColorRect/Rim.color = Palette.of(role + "_rim", palette)
	$Exit/ColorRect/Padlock.visible = not _has_all_coins()

func _on_exit_entered(body: Node2D) -> void:
	if restarting or completed or not _has_all_coins():
		return
	if body is PlayerController and body.health > 0:
		completed = true
		level_completed.emit()

func _on_spikes_entered(body: Node2D) -> void:
	if body is PlayerController and not restarting:
		restarting = true
		spike_death.emit()
