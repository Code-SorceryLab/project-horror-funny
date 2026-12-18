extends SceneTree
## Renders one NPC clip at a few moments, from the front and the side, with an optional prop in the right hand.
## godot --path . --resolution 960x540 -s res://prototype/tools/clip_shots.gd -- <out dir> <Folder/SM_Name> <clip> [cup]

func _initialize() -> void:
	OS.set_environment("PROTO_TEST", "1")
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	var g: Node = load("res://prototype/proto_main.tscn").instantiate()
	root.add_child(g)
	for k in 3: await process_frame
	g.hud.osd("")
	g.set_filter_param("bleed", 0.0)
	var m := ProtoLook.spawn("res://assets/characters/%s.fbx" % a[1], g.world, Vector3(0, 0, 3.0), 0.0, a[2])
	var ap := ProtoLook.anim(m)
	ap.play(a[2]); ap.seek(0.0, true)
	if a.size() > 3:
		var hand := BoneAttachment3D.new()
		hand.bone_name = "RightHand"
		ProtoLook.skeleton(m).add_child(hand)
		var cup := ProtoItemModels.make("coffee_cup")
		cup.name = "Cup"
		hand.add_child(cup)
		g.seq.cup_in_hand(cup)
	var key := OmniLight3D.new()
	key.light_energy = 2.5
	key.omni_range = 6.0
	key.position = Vector3(0.6, 2.2, 4.4)
	g.world.add_child(key)
	g.env.ambient_light_energy = 1.4
	var cam := Camera3D.new()
	cam.fov = 30.0
	g.world.add_child(cam)
	cam.make_current()
	var len := ap.current_animation_length
	var n := 0
	for view in [Vector3(0.3, 1.1, 6.6), Vector3(3.4, 1.1, 3.0)]:
		cam.global_transform = Transform3D(Basis.looking_at(Vector3(0, 0.95, 3.0) - view, Vector3.UP), view)
		for f in [0.0, 0.25, 0.38, 0.5, 0.7, 0.85]:
			ap.seek(f * len, true)
			for k in 3: await process_frame
			root.get_texture().get_image().save_png("%s/%02d.png" % [out, n])
			n += 1
	quit()
