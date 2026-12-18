extends SceneTree
## Frames of the JP walk-up scare in the lab, to check it by eye: the student walks up behind him,
## he asks you closer, the dead air, the cut to his face. Every 8th frame goes to <out>/jp_NNN.png.
## Run windowed: godot --path . --resolution 1280x720 -s res://prototype/tools/scare_shots.gd -- <out dir>

func _initialize() -> void:
	OS.set_environment("PROTO_TEST", "1")
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://shots"
	DirAccess.make_dir_recursive_absolute(out)
	var g: Node = load("res://prototype/proto_main.tscn").instantiate()
	root.add_child(g)
	for k in 5: await process_frame
	g.hud.osd("play")
	g.flags["tutorial_done"] = true
	g.controls = "tank"
	var spot: Vector3 = g.stalker.global_position
	g.enter("lab", Vector3(spot.x, 0, spot.z + 2.3), PI)       # behind him, facing him
	g.playing = true
	g.busy = false
	g.player.locked = false
	g.auto = true                                                # the text boxes go on by themselves
	Input.action_press("move_forward")
	var n := 0
	for f in 600:
		await process_frame
		if f == 100:
			Input.action_release("move_forward")
		if f % 8 == 0:
			root.get_texture().get_image().save_png("%s/jp_%03d.png" % [out, n])
			n += 1
	print("[scare_shots] scare_done=", g.flags.has("scare_done"))
	quit()
