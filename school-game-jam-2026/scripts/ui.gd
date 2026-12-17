extends CanvasLayer

signal _message_dismissed

@onready var title_screen: Control = $TitleScreen
@onready var screen_fader: ColorRect = $ScreenFader
@onready var message_panel: PanelContainer = $PanelContainer
@export var interact_prompt: RichTextLabel

var is_showing_message: bool = false


func _ready() -> void:
	screen_fader.modulate.a = 0.0
	screen_fader.visible = false
	message_panel.visible = false
	SignalManager.interact_prompt_changed.connect(_on_interact_prompt_changed)


func _unhandled_input(event: InputEvent) -> void:
	if is_showing_message and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_message_dismissed.emit()


func _on_interact_prompt_changed(prompt_text: String) -> void:
	if is_showing_message:
		return
	interact_prompt.text = prompt_text
	message_panel.visible = not prompt_text.is_empty()


func show_message(message_text: String) -> void:
	is_showing_message = true
	interact_prompt.text = message_text
	message_panel.visible = true
	await _message_dismissed
	is_showing_message = false
	message_panel.visible = false


func hide_title_screen() -> void:
	title_screen.visible = false


func show_title_screen() -> void:
	title_screen.visible = true


func fade_out(duration: float = 0.35) -> void:
	screen_fader.visible = true
	var tween := create_tween()
	tween.tween_property(screen_fader, "modulate:a", 1.0, duration)
	await tween.finished


func fade_in(duration: float = 0.35) -> void:
	var tween := create_tween()
	tween.tween_property(screen_fader, "modulate:a", 0.0, duration)
	await tween.finished
	screen_fader.visible = false


func _on_start_button_button_up() -> void:
	SignalManager.start_game_requested.emit()


func _on_settings_button_button_up() -> void:
	pass # Replace with function body.


func _on_exit_button_button_up() -> void:
	get_tree().quit()
