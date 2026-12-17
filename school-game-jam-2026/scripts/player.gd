class_name Player
extends CharacterBody2D

enum State
{
	Main,		# Walking around state
	NoInput,	# Don't react to any input. Used for transitions
	
	Count,		# Number of states
}

const UNBOUNDED_LIMIT := 10000000

@onready var camera: Camera2D = $Camera2D
@onready var interaction_finder: Area2D = $InteractionFinder

var state: State

var walk_spd := 500.0
var nearby_interactables: Array[Interactable] = []
var current_interactable: Interactable = null


func _ready() -> void:
	# Start in main state by default
	state = State.Main
	
	interaction_finder.area_entered.connect(_on_interaction_area_entered)
	interaction_finder.area_exited.connect(_on_interaction_area_exited)


func _physics_process(delta: float) -> void:
	match state:
		State.Main:
			_st_main(delta)
		State.NoInput:
			# Nothing
			pass


func _unhandled_input(event: InputEvent) -> void:
	if state != State.Main:
		return
	
	if event.is_action_pressed("interact") and current_interactable != null:
		get_viewport().set_input_as_handled()
		current_interactable.interact(self)


func switch_state(new_state: State) -> void:
	state = new_state
	if state == State.NoInput:
		velocity = Vector2.ZERO
		_set_current_interactable(null)


func move_to_spawn(target_position: Vector2) -> void:
	global_position = target_position
	velocity = Vector2.ZERO
	nearby_interactables.clear()
	_set_current_interactable(null)
	if camera != null:
		camera.force_update_scroll()
		camera.reset_smoothing()


func set_camera_limits(bounds: Rect2) -> void:
	if camera == null:
		return
	
	if bounds.size == Vector2.ZERO:
		camera.limit_left = -UNBOUNDED_LIMIT
		camera.limit_top = -UNBOUNDED_LIMIT
		camera.limit_right = UNBOUNDED_LIMIT
		camera.limit_bottom = UNBOUNDED_LIMIT
	else:
		var viewport_size := get_viewport_rect().size / camera.zoom
		var left := bounds.position.x
		var right := bounds.end.x
		var top := bounds.position.y
		var bottom := bounds.end.y
		
		# Center the room if it is narrower or shorter than the camera view
		if bounds.size.x < viewport_size.x:
			var pad_x := (viewport_size.x - bounds.size.x) * 0.5
			left -= pad_x
			right += pad_x
		if bounds.size.y < viewport_size.y:
			var pad_y := (viewport_size.y - bounds.size.y) * 0.5
			top -= pad_y
			bottom += pad_y
		
		camera.limit_left = int(floor(left))
		camera.limit_right = int(ceil(right))
		camera.limit_top = int(floor(top))
		camera.limit_bottom = int(ceil(bottom))
	
	camera.force_update_scroll()
	camera.reset_smoothing()


func _st_main(delta: float) -> void:
	var input_dir := Vector2(
		Input.get_axis("left", "right"),
		Input.get_axis("up", "down")).normalized()
	
	velocity = input_dir * walk_spd
	
	move_and_slide()
	_update_closest_interactable()


func _update_closest_interactable() -> void:
	var closest: Interactable = null
	var closest_dist_sq := INF
	
	# Prune freed nodes (e.g., picked-up items) while finding the nearest valid target
	for i in range(nearby_interactables.size() - 1, -1, -1):
		var candidate := nearby_interactables[i]
		if not is_instance_valid(candidate):
			nearby_interactables.remove_at(i)
			continue
		if not candidate.can_interact():
			continue
		
		var dist_sq := global_position.distance_squared_to(candidate.global_position)
		if dist_sq < closest_dist_sq:
			closest_dist_sq = dist_sq
			closest = candidate
	
	_set_current_interactable(closest)


func _set_current_interactable(next: Interactable) -> void:
	if current_interactable == next:
		return
	if is_instance_valid(current_interactable):
		current_interactable.set_highlighted(false)
	current_interactable = next
	if is_instance_valid(current_interactable):
		current_interactable.set_highlighted(true)
		SignalManager.interact_prompt_changed.emit(current_interactable.prompt_text)
	else:
		SignalManager.interact_prompt_changed.emit("")


func _on_interaction_area_entered(area: Area2D) -> void:
	if area is Interactable and not nearby_interactables.has(area):
		nearby_interactables.append(area)


func _on_interaction_area_exited(area: Area2D) -> void:
	if area is Interactable:
		nearby_interactables.erase(area)
		if current_interactable == area:
			_set_current_interactable(null)
