class_name Player
extends CharacterBody2D

enum State
{
	Main,		# Walking around state
	NoInput,	# Don't react to any input. Used for transitions
	
	Count,		# Number of states
}

var state: State

var walk_spd := 500.0


func _ready() -> void:
	# Start in main state by default
	state = State.Main
	
	# TODO: Move to transition target


func _physics_process(delta: float) -> void:
	match state:
		State.Main:
			_st_main(delta)
		State.NoInput:
			# Nothing
			pass


func switch_state(new_state: State):
	state = new_state


func _st_main(delta: float):
	var input_dir := Vector2(
	Input.get_axis("left", "right"),
	Input.get_axis("up", "down")).normalized()
	
	velocity = input_dir * walk_spd
	
	move_and_slide()
	