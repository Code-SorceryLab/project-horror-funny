class_name ProtoCupKeeper
extends Node3D
## Holds a prop cup in a character's right hand: it follows the hand (under a BoneAttachment3D) but stays
## upright, and tips toward the face as the hand comes up to the mouth.

@export var palm_offset := Vector3(0.0, 0.075, 0.035)   # from the wrist joint into the palm, in hand space
var body: Node3D                                        # the character, for its facing
var rest_y := 0.0                                       # hand height with the cup low, relative to the body


func _process(_delta: float) -> void:
	var hand := get_parent() as Node3D
	if hand == null or body == null:
		return
	global_position = hand.global_transform * palm_offset
	var lift := clampf((global_position.y - body.global_position.y - rest_y) / 0.45, 0.0, 1.0)
	var face := body.global_basis.z.normalized()
	var side := face.cross(Vector3.UP).normalized()
	global_basis = Basis(side, deg_to_rad(-55.0 * lift * lift)) * Basis.looking_at(-face, Vector3.UP)
