extends SceneTree
## Renders every fixed camera of the prototype to PNG (with the VHS pass), to check the rooms by eye.
## Run windowed: godot --path . -s res://prototype/tools/cam_shots.gd -- <out dir> [room]

func _initialize() -> void:
	OS.set_environment("PROTO_TEST", "1")
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://shots"
	var only: String = args[1] if args.size() > 1 else ""
	DirAccess.make_dir_recursive_absolute(out)
	var g: Node = load("res://prototype/proto_main.tscn").instantiate()
	root.add_child(g)
	for k in 5: await process_frame
	g.hud.osd("play")
	if "--pen" in args:
		g.get_node("/root/ProtoInventory").add("red_pen")
		g.get_node("/root/ProtoInventory").equipped = "red_pen"
	var n := 0
	for z in g.kit.zones:
		if only != "" and z.room != only:
			continue
		g.room = z.room
		var box: AABB = z.box
		g.player.global_position = Vector3(box.get_center().x, 0, box.get_center().z)
		(z.cam as Camera3D).make_current()
		for k in 6: await process_frame
		var img := root.get_texture().get_image()
		img.save_png("%s/%s_%02d.png" % [out, z.room, n])
		n += 1
	for c in ["logo", "door"]:
		(g.sets[c].cam as Camera3D).make_current()
		for k in 4: await process_frame
		root.get_texture().get_image().save_png("%s/set_%s.png" % [out, c])
	(g.sets.stairs.cam as Camera3D).make_current()
	for k in 4: await process_frame
	root.get_texture().get_image().save_png("%s/set_stairs.png" % out)
	print("shots: ", n)
	quit()
