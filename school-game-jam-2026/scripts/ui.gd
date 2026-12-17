extends CanvasLayer

@onready var title_screen: Control = $TitleScreen
@onready var screen_fader: ColorRect = $ScreenFader


func _ready() -> void:
	screen_fader.modulate.a = 0.0
	screen_fader.visible = false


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
