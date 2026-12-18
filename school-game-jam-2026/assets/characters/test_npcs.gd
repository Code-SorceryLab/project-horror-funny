extends SceneTree
# Run from the project folder:  godot --headless --path . -s res://assets/characters/test_npcs.gd   (prints RESULT PASS or the failures)
# Plays the NPC clips in Godot and measures bones in world space (metres, Y up, model front +Z).
const PEOPLE = ["Cris/SM_Cris", "Ken/SM_Ken", "Annie-Lee/SM_Annie", "Ali/SM_Ali", "Usman/SM_Usman", "Mariana/SM_Mariana", "Wilson/SM_Wilson", "JP/SM_JP"]
var fails := []

func _initialize():
	call_deferred("_run")

func bone_pos(sk: Skeleton3D, b: String) -> Vector3:
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b)).origin

func at(ap: AnimationPlayer, clip: String, t: float):
	ap.play(clip); ap.seek(t, true); ap.advance(0)

func check(ok: bool, msg: String):
	if not ok: fails.append(msg)
	return ok

func load_npc(c: String) -> Node:
	var root = (load("res://assets/characters/%s.fbx" % c) as PackedScene).instantiate()
	get_root().add_child(root)
	return root

func _run():
	await process_frame
	for c in PEOPLE + ["Axolotl/SM_Axolotl"]:
		var root = load_npc(c); await process_frame
		var sk: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
		var ap: AnimationPlayer = root.find_children("*", "AnimationPlayer", true, false)[0]
		var meshes = []; var colours = 0; var black = 0
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			meshes.append(mi.name)
			for s in mi.mesh.get_surface_count():
				var m = mi.get_active_material(s)
				if m is BaseMaterial3D and m.albedo_texture == null:
					if m.albedo_color.get_luminance() < 0.005: black += 1
					else: colours += 1
		var anims = []
		for a in ap.get_animation_list(): anims.append("%s%s" % [a, "*" if ap.get_animation(a).loop_mode != Animation.LOOP_NONE else ""])
		print("== ", c, "  meshes ", meshes, "  flat colours ", colours, " black ", black)
		print("   clips (* = loops) ", anims)
		check(black == 0, c + ": black materials")
		check(not meshes.any(func(n): return n.ends_with("LOD1") or n.ends_with("LOD2")), c + ": LOD1/LOD2 still there")
		if c in PEOPLE:
			var need := ["talk_gesture", "queue_idle", "look_tablet", "use_terminal", "sit_down", "sit_idle", "stand_up"]
			if c.begins_with("Cris"): need += ["red_pen_note", "careful_son", "possessed_idle", "possessed_shamble", "lurch"]
			for n in need: check(ap.has_animation(n), c + ": missing clip " + n)
			check(anims.size() >= 9, c + ": expected the 7 shared clips plus 2 of its own")
			for n in ["carry_walk", "push_cart_walk", "lean_rail", "sit_eat", "work_crouch"]:   # cycles from the clip pipeline
				if ap.has_animation(n): check(ap.get_animation(n).loop_mode != Animation.LOOP_NONE, c + ": " + n + " should loop")
			var rest_hips = bone_pos(sk, "Hips").y
			at(ap, "queue_idle", 1.0)
			var lf = bone_pos(sk, "LeftFoot"); var rf = bone_pos(sk, "RightFoot")
			at(ap, "sit_idle", 2.0)
			var sit_hips = bone_pos(sk, "Hips").y; var sit_lf = bone_pos(sk, "LeftFoot").y
			at(ap, "talk_gesture", 0.5); var h1 = bone_pos(sk, "RightHand")
			at(ap, "talk_gesture", 2.5); var h2 = bone_pos(sk, "RightHand")
			at(ap, "use_terminal", 1.0); var th = (bone_pos(sk, "LeftHand") + bone_pos(sk, "RightHand")) / 2
			print("   rest hips y %.2f | queue_idle feet y %.2f %.2f | sit_idle hips y %.2f feet y %.2f | talk hand moves %.2f m | terminal hands z %.2f y %.2f" % [rest_hips, lf.y, rf.y, sit_hips, sit_lf, h1.distance_to(h2), th.z, th.y])
			check(lf.y < 0.15 and rf.y < 0.15 and lf.y > -0.02, c + ": standing feet off the floor")
			check(sit_hips < rest_hips - 0.2 and sit_hips > 0.3, c + ": sit_idle hips not at seat height")
			check(sit_lf < 0.15, c + ": sitting feet off the floor")
			check(h1.distance_to(h2) > 0.05, c + ": talk_gesture hand does not move")
			check(th.z > 0.15, c + ": use_terminal hands not in front")
		else:
			check(anims.size() == 4, c + ": expected 4 clips")
			at(ap, "happy", 0.0); var r0 = bone_pos(sk, "Hips").y
			at(ap, "happy", 0.333); var r1 = bone_pos(sk, "Hips").y
			at(ap, "waddle", 0.0); var w0 = sk.get_bone_pose_rotation(sk.find_bone("Hips"))
			at(ap, "waddle", 0.667); var w1 = sk.get_bone_pose_rotation(sk.find_bone("Hips"))
			print("   happy hop %.3f m | waddle hips turn %.1f deg" % [r1 - r0, rad_to_deg(w0.angle_to(w1))])
			check(r1 - r0 > 0.02, c + ": happy does not hop")
			check(rad_to_deg(w0.angle_to(w1)) > 10, c + ": waddle does not roll")
		root.queue_free(); await process_frame
	print("RESULT ", "PASS" if fails.is_empty() else "FAIL " + str(fails))
	quit()
