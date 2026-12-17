class_name EnvironmentManager
extends Node2D

@export var player_scene: PackedScene
@export_file("*.tscn") var starting_room_path: String = ""
@export var starting_spawn_id: StringName = &"default"

var current_room: Room
var player: Player


func _ready() -> void:
	pass


func start_game() -> void:
	if player == null:
		assert(player_scene != null, "Environment requires a player_scene assigned in the Inspector.")
		player = player_scene.instantiate() as Player
	
	assert(not starting_room_path.is_empty(), "Environment requires a starting_room_path assigned in the Inspector.")
	load_room(starting_room_path, starting_spawn_id)


func load_room(room_path: String, spawn_id: StringName = &"default") -> void:
	assert(ResourceLoader.exists(room_path), "Room scene not found at path: %s" % room_path)
	
	if current_room != null:
		current_room.on_room_exited()
		current_room.unmount_player(player)
		current_room.queue_free()
	
	var room_scene := load(room_path) as PackedScene
	current_room = room_scene.instantiate() as Room
	assert(current_room != null, "Root node of '%s' must extend Room." % room_path)
	
	add_child(current_room)
	current_room.mount_player(player, spawn_id)
	current_room.on_room_entered()


func set_player_state(new_state: Player.State) -> void:
	if player != null:
		player.switch_state(new_state)
