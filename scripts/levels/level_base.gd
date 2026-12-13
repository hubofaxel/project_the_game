extends Node2D

signal coin_count_changed(count: int, total: int)
signal spike_death
signal level_completed

@export var level_name: String = "Level"
@export var next_level: PackedScene
@export var time_limit: float = 0.0

var coins_collected := 0
var coins_total := 0
var completed := false
var restarting := false
var _time_remaining: float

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
	$Exit/ColorRect.color = Color.LIME_GREEN if _has_all_coins() else Color.DIM_GRAY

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
