class_name Interactable
extends Area2D

signal interacted(player: Player)

@export var prompt_text: String = "Examine"
@export var is_enabled: bool = true


func can_interact() -> bool:
	return is_enabled


func set_highlighted(active: bool) -> void:
	on_highlighted(active and is_enabled)


func interact(player: Player) -> void:
	if not can_interact():
		return
	on_interact(player)
	interacted.emit(player)


# Override in subclasses for optional visual feedback (e.g., outline shader)
func on_highlighted(_active: bool) -> void:
	pass


# Override in subclasses (e.g., ItemPickup, ProfessorConfrontation)
func on_interact(_player: Player) -> void:
	print("Interacted with '%s' (%s)" % [name, prompt_text])
