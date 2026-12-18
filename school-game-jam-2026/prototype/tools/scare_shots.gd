extends SceneTree
## Frames of the JP walk-up scare in the lab, to check it by eye: the student walks up behind him,
## he asks you closer, the dead air, the cut to his face. Frames go to <out>/<mode>_NNN.png.
## Modes: jp (the JP walk-up), apparition, inventory (the glitch), grab (Cris's first grab).
## Run windowed: godot --path . --resolution 1280x720 -s res://prototype/tools/scare_shots.gd -- <out dir> [mode]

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
	var mode: String = args[1] if args.size() > 1 else "jp"
	var n := 0
	var shoot := func(frames: int, every: int):
		for f in frames:
			await process_frame
			if f % every == 0:
				root.get_texture().get_image().save_png("%s/%s_%03d.png" % [out, mode, n])
				n += 1
	match mode:
		"jp":
			var spot: Vector3 = g.stalker.global_position
			g.enter("lab", Vector3(spot.x, 0, spot.z + 2.3), PI)       # behind him, facing him
			g.playing = true; g.busy = false; g.player.locked = false
			g.auto = true                                                # the text boxes go on by themselves
			Input.action_press("move_forward")
			get_tree_timer(self, 1.6).timeout.connect(func(): Input.action_release("move_forward"))
			await shoot.call(600, 8)
		"apparition":
			g.enter("atrium", ProtoRooms.ATRIUM + Vector3(0.6, 0, 1.6), PI)
			g.playing = true; g.busy = false; g.player.locked = false
			g._apparition()
			await shoot.call(240, 6)
		"inventory":
			g.enter("hall", ProtoRooms.HALL + Vector3(6.0, 0, 0), -PI / 2)
			var inv: Node = root.get_node("ProtoInventory")
			for id in ["red_pen", "coffee_cup", "cookie_tin", "paper_draft"]:
				inv.add(id)
			g.flags["got_cookie_tin"] = true
			g.playing = true; g.busy = false; g.player.locked = false
			g.status.toggle()
			await shoot.call(180, 6)
		"grab":
			g.enter("hall", ProtoRooms.HALL + Vector3(4.0, 0, 0), -PI / 2)
			g.playing = true; g.busy = false; g.player.locked = false
			g.enemy.global_position = ProtoRooms.HALL + Vector3(5.6, 0, 0)
			g.enemy.state = 1
			g.auto = true
			await shoot.call(300, 5)
	print("[scare_shots] ", mode, " frames ", n)
	quit()


func get_tree_timer(tree: SceneTree, s: float) -> SceneTreeTimer:
	return tree.create_timer(s)
