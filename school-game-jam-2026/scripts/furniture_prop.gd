@tool
class_name FurnitureProp
extends StaticBody2D

signal prop_interacted(prop: FurnitureProp, player: Player)

@export var prop_data: PropData:
	set(value):
		if prop_data != null and prop_data.changed.is_connected(_apply_prop_data):
			prop_data.changed.disconnect(_apply_prop_data)
		prop_data = value
		if prop_data != null and not prop_data.changed.is_connected(_apply_prop_data):
			prop_data.changed.connect(_apply_prop_data)
		if is_node_ready():
			_apply_prop_data()

@export_group("Instance Overrides")
@export var interaction_enabled: bool = true:
	set(value):
		interaction_enabled = value
		if is_node_ready():
			_apply_prop_data()

@export var override_prompt_text: String = "":
	set(value):
		override_prompt_text = value
		if is_node_ready():
			_apply_prop_data()

@export_multiline var override_examine_text: String = ""

@onready var sprite: Sprite2D = $Sprite2D
@onready var body_collision: CollisionShape2D = $CollisionShape2D
@onready var interactable: Interactable = $Interactable
@onready var interact_collision: CollisionShape2D = $Interactable/CollisionShape2D


func _ready() -> void:
	_apply_prop_data()
	
	if not Engine.is_editor_hint():
		interactable.interacted.connect(_on_interactable_interacted)


func get_examine_text() -> String:
	if not override_examine_text.is_empty():
		return override_examine_text
	if prop_data != null:
		return prop_data.examine_text
	return ""


func _apply_prop_data() -> void:
	if prop_data == null:
		sprite.texture = null
		body_collision.shape = null
		interact_collision.shape = null
		interactable.is_enabled = false
		interact_collision.disabled = true
		return
	
	# Visuals
	sprite.texture = prop_data.texture
	sprite.offset = prop_data.sprite_offset
	
	# Solid body collision
	body_collision.shape = prop_data.collision_shape
	body_collision.position = prop_data.collision_offset
	body_collision.disabled = prop_data.collision_shape == null
	
	# Interaction zone (falls back to the solid footprint if no custom interact_shape is set)
	var can_use := prop_data.is_interactable and interaction_enabled
	interactable.is_enabled = can_use
	interactable.prompt_text = override_prompt_text if not override_prompt_text.is_empty() else prop_data.prompt_text
	
	if prop_data.interact_shape != null:
		interact_collision.shape = prop_data.interact_shape
		interact_collision.position = prop_data.interact_offset
	else:
		interact_collision.shape = prop_data.collision_shape
		interact_collision.position = prop_data.collision_offset
	
	interact_collision.disabled = (not can_use) or (interact_collision.shape == null)


func _on_interactable_interacted(player: Player) -> void:
	on_prop_interacted(player)
	prop_interacted.emit(self, player)


# Override in specialized subclasses (e.g., LockerProp, LabTerminalProp)
func on_prop_interacted(_player: Player) -> void:
	var text := get_examine_text()
	if not text.is_empty():
		SignalManager.message_requested.emit(text)
