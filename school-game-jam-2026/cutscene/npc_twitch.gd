class_name NpcTwitch
extends SkeletonModifier3D
## Twitching neck/head and an unnatural head turn, applied on top of whatever clip is playing.
## Cutscene adds it for you (twitch(), head_turn()); you can also add it under any NPC's Skeleton3D by hand.

## 0 = still, 1 = strong jerks.
@export_range(0.0, 2.0) var strength := 0.0
## Head turn around the vertical, in degrees (past 90 it looks wrong, on purpose).
@export_range(-180.0, 180.0) var head_yaw_degrees := 0.0
## Head roll to one side while it is turned, in degrees.
@export_range(-60.0, 60.0) var head_tilt_degrees := 0.0

var _jerk := Quaternion.IDENTITY
var _goal := Quaternion.IDENTITY
var _next := 0.0
var _clock := 0.0


func _process(delta: float) -> void:
	_clock += delta
	if strength > 0.0 and _clock >= _next:
		_next = _clock + randf_range(0.25, 1.1) / maxf(strength, 0.2)
		var axis := Vector3(randf_range(-1, 1), randf_range(-0.4, 0.4), randf_range(-1, 1)).normalized()
		_goal = Quaternion(axis, deg_to_rad(randf_range(6.0, 22.0) * strength))
	_goal = _goal.slerp(Quaternion.IDENTITY, clampf(delta * 4.0, 0.0, 1.0))   # each jerk fades
	_jerk = _jerk.slerp(_goal, clampf(delta * 25.0, 0.0, 1.0))                  # and snaps in fast


func _process_modification_with_delta(_delta: float) -> void:
	_apply()


func _process_modification() -> void:
	_apply()


func _apply() -> void:
	var sk := get_skeleton()
	if sk == null: return
	# the vertical and the model front (+Z), in skeleton space
	var root: Node3D = sk.owner if sk.owner is Node3D else sk
	var to_sk := (root.global_transform.affine_inverse() * sk.global_transform).basis.orthonormalized().inverse()
	var up := (to_sk * Vector3.UP).normalized()
	var front := (to_sk * Vector3.BACK).normalized()
	var yaw := deg_to_rad(head_yaw_degrees)
	_rotate(sk, "Neck", Basis(up, yaw * 0.3) * Basis(_jerk))   # the neck takes part of the twist
	var i := sk.find_bone("Head")
	if i < 0: return
	var g := sk.get_bone_global_pose(i)
	var q := Quaternion(g.basis.orthonormalized())
	var w := smoothstep(10.0, 80.0, absf(head_yaw_degrees))
	if w > 0.0:
		# a turned head straightens up (rest pose), so the face looks at the player and not at the floor
		var target := Basis(up, yaw) * Basis(front, deg_to_rad(head_tilt_degrees)) * sk.get_bone_global_rest(i).basis.orthonormalized()
		q = q.slerp(Quaternion(target), w)
	var b := Basis(Quaternion.IDENTITY.slerp(_jerk, 0.6) * q).scaled(g.basis.get_scale())
	sk.set_bone_global_pose(i, Transform3D(b, g.origin))


func _rotate(sk: Skeleton3D, bone: String, r: Basis) -> void:
	var i := sk.find_bone(bone)
	if i < 0: return
	var g := sk.get_bone_global_pose(i)
	sk.set_bone_global_pose(i, Transform3D(r * g.basis, g.origin))
