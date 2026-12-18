class_name ProtoCupKeeper
extends Node3D
## Holds a prop cup in a character's right hand: it follows the hand (under a BoneAttachment3D) but stays
## upright, and tips its rim toward the mouth as the hand comes up to it.

@export var palm_offset := Vector3(0.0, 0.075, 0.035)   # y: from the wrist along the hand; z: toward the body midline (body space)
var body: Node3D                                        # the character, for its facing
var rest_y := 0.0                                       # hand height with the cup low, relative to the body


func _process(_delta: float) -> void:
	var hand := get_parent() as Node3D
	if hand == null or body == null:
		return
	var face := body.global_basis.z.normalized()
	var side := face.cross(Vector3.UP).normalized()       # the body's right
	# the cup sits on the inner side of the right fist, whatever the hand's roll: the fingers wrap it from outside
	global_position = hand.global_transform * Vector3(0.0, palm_offset.y, 0.0) - side * palm_offset.z
	var lift := clampf((global_position.y - body.global_position.y - rest_y) / 0.45, 0.0, 1.0)
	var tip := smoothstep(0.5, 0.9, lift)                  # level on the way up, tipped only at the mouth
	# + tips the rim back toward the drinker's mouth and the base up and away (- tipped it away, like a microphone)
	global_basis = Basis(side, deg_to_rad(55.0 * tip)) * Basis.looking_at(-face, Vector3.UP)
