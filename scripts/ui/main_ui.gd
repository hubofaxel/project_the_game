# Main UI
# Handles the main game UI elements
extends CanvasLayer

# Onready variables
@onready var pause_menu = $PauseMenu
@onready var game_over_panel = $GameOverPanel

# Signals
signal resume_pressed
signal restart_pressed
signal quit_pressed

# Built-in virtual methods
func _ready() -> void:
	# Initialize UI elements
	pause_menu.visible = false
	game_over_panel.visible = false

# Public methods
func update_coins(count: int, total: int) -> void:
	$CoinLabel.text = "Coins: %d/%d" % [count, total]

func show_game_over(message: String = "Game Over") -> void:
	$GameOverPanel/VBoxContainer/GameOverLabel.text = message
	if game_over_panel:
		game_over_panel.visible = true

func hide_game_over() -> void:
	"""
	Hide the game over screen
	"""
	if game_over_panel:
		game_over_panel.visible = false

func show_pause_menu() -> void:
	"""
	Display the pause menu
	"""
	if pause_menu:
		pause_menu.visible = true

func hide_pause_menu() -> void:
	"""
	Hide the pause menu
	"""
	if pause_menu:
		pause_menu.visible = false

# Signal handlers
func _on_restart_button_pressed() -> void:
	"""
	Handle restart button press on game over screen
	"""
	hide_game_over()
	restart_pressed.emit()

func _on_quit_button_pressed() -> void:
	"""
	Handle quit button press
	"""
	quit_pressed.emit()

func _on_resume_button_pressed() -> void:
	"""
	Handle resume button press on pause menu
	"""
	hide_pause_menu()
	resume_pressed.emit()
