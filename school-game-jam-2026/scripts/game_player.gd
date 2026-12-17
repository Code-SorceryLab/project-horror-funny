extends Node2D

@onready var environment: EnvironmentManager = $EnvironmentManager
@onready var ui: CanvasLayer = $UI

var is_transitioning: bool = false
var is_showing_message: bool = false


func _ready() -> void:
	SignalManager.start_game_requested.connect(_on_start_game_requested)
	SignalManager.transition_requested.connect(_on_transition_requested)
	SignalManager.message_requested.connect(_on_message_requested)


func _on_message_requested(message_text: String) -> void:
	if is_transitioning or is_showing_message:
		return
	
	is_showing_message = true
	environment.set_player_state(Player.State.NoInput)
	await ui.show_message(message_text)
	environment.set_player_state(Player.State.Main)
	is_showing_message = false

func _on_start_game_requested() -> void:
	if is_transitioning:
		return
	
	is_transitioning = true
	await ui.fade_out()
	ui.hide_title_screen()
	environment.start_game()
	environment.set_player_state(Player.State.NoInput)
	await ui.fade_in()
	environment.set_player_state(Player.State.Main)
	is_transitioning = false


func _on_transition_requested(target_room_path: String, target_spawn_id: StringName) -> void:
	if is_transitioning:
		return
	
	is_transitioning = true
	environment.set_player_state(Player.State.NoInput)
	await ui.fade_out()
	environment.load_room(target_room_path, target_spawn_id)
	await ui.fade_in()
	environment.set_player_state(Player.State.Main)
	is_transitioning = false
