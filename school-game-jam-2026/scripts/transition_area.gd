class_name TransitionArea
extends Area2D

@export_file("*.tscn") var target_room_path: String = ""
@export var target_spawn_id: StringName = &"Default"


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		if target_room_path.is_empty():
			push_warning("TransitionArea '%s' has no target_room_path assigned." % name)
			return
		# Defer emission so scene swaps never happen mid-physics flush
		SignalManager.transition_requested.emit.call_deferred(target_room_path, target_spawn_id)
