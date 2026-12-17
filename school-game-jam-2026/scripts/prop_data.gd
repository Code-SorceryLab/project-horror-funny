@tool
class_name PropData
extends Resource

@export var prop_id: StringName = &""

@export_group("Visuals")
@export var texture: Texture2D:
	set(value):
		texture = value
		emit_changed()

# Shift the sprite so the furniture's floor contact line sits at Y = 0 for Y-sorting
@export var sprite_offset: Vector2 = Vector2.ZERO:
	set(value):
		sprite_offset = value
		emit_changed()

@export_group("Collision")
# Footprint the player collides with (usually just the lower base in semi-top-down view)
@export var collision_shape: Shape2D:
	set(value):
		collision_shape = value
		emit_changed()

@export var collision_offset: Vector2 = Vector2.ZERO:
	set(value):
		collision_offset = value
		emit_changed()

@export_group("Interaction")
@export var is_interactable: bool = true:
	set(value):
		is_interactable = value
		emit_changed()

@export var prompt_text: String = "Examine":
	set(value):
		prompt_text = value
		emit_changed()

@export_multiline var examine_text: String = ""

# Optional: leave empty to reuse collision_shape (Player's InteractionFinder radius handles reach)
@export var interact_shape: Shape2D:
	set(value):
		interact_shape = value
		emit_changed()

@export var interact_offset: Vector2 = Vector2.ZERO:
	set(value):
		interact_offset = value
		emit_changed()
