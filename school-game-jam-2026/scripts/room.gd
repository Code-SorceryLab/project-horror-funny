class_name Room
extends Node2D

@export var room_id: StringName = &""
@export var y_sort_root: Node2D
@export var spawn_points_container: Node2D


func mount_player(player: Player, spawn_id: StringName) -> void:
	var mount_parent := _get_mount_parent()
	mount_parent.add_child(player)
	player.move_to_spawn(get_spawn_position(spawn_id))


func unmount_player(player: Player) -> void:
	if player != null and player.get_parent() != null:
		player.get_parent().remove_child(player)


func get_spawn_position(spawn_id: StringName) -> Vector2:
	var container := _get_spawn_points_container()
	if container != null:
		var target_marker := container.get_node_or_null(NodePath(spawn_id)) as Marker2D
		if target_marker != null:
			return target_marker.global_position
	
	push_warning("Spawn point '%s' not found in room '%s'. Defaulting to Vector2.ZERO." % [spawn_id, name])
	return Vector2.ZERO


# Virtual hooks: override in room-specific subclasses (e.g., professor offices, combat halls)
func on_room_entered() -> void:
	pass


func on_room_exited() -> void:
	pass


func _get_mount_parent() -> Node:
	if y_sort_root != null:
		return y_sort_root
	var fallback := get_node_or_null("YSortRoot")
	return fallback if fallback != null else self


func _get_spawn_points_container() -> Node:
	if spawn_points_container != null:
		return spawn_points_container
	return get_node_or_null("SpawnPoints")
