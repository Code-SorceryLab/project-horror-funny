extends SceneTree
## Screenshots of the game's overlays at the current window size: the hallway with the hotbar, a message
## and the camcorder overlay, then the status screen, then the puzzle terminal. Checks layouts at any resolution.
## Run windowed: godot --path . --resolution 1024x768 -s res://prototype/tools/ui_shots.gd -- <out dir> <tag>

func _initialize() -> void:
	OS.set_environment("PROTO_TEST", "1")
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var tag: String = args[1] if args.size() > 1 else "shot"
	DirAccess.make_dir_recursive_absolute(out)
	var g: Node = load("res://prototype/proto_main.tscn").instantiate()
	root.add_child(g)
	for k in 5: await process_frame
	var inv: Node = root.get_node("ProtoInventory")
	for id in ["red_pen", "coffee_cup", "cookie_tin", "paper_draft"]:
		inv.add(id)
	g.enter("hall", ProtoRooms.HALL + Vector3(6.0, 0, 0), -PI / 2)
	g.hud.osd("play")
	g.hud.show_bar(10.0)
	g.hud.toast("You put the Cookie Tin down.")
	g.hud.set_place("OFFICE HALLWAY\nLevel 3. Faculty offices. The lights hum.")
	g.hud.set_hint("YOUR ITEMS", "Tab opens your items: use, examine or drop them.  Keys 1 to 0 use a slot at once.")
	g.ui.say("", "The door is locked. Someone inside is laughing.", "", true)
	for k in 40: await process_frame
	print(tag, " window ", DisplayServer.window_get_size(), " canvas ", root.get_visible_rect().size, " view ", g.vp.size)
	root.get_texture().get_image().save_png("%s/%s_hud.png" % [out, tag])
	g.status.toggle()
	for k in 6: await process_frame
	root.get_texture().get_image().save_png("%s/%s_status.png" % [out, tag])
	g.status._menu_open = true
	g.status.cursor = 2
	g.status.refresh()
	for k in 30: await process_frame
	root.get_texture().get_image().save_png("%s/%s_status_menu.png" % [out, tag])
	g.status.toggle()
	g.puzzle.open()
	for k in 6: await process_frame
	root.get_texture().get_image().save_png("%s/%s_puzzle.png" % [out, tag])
	g.puzzle.visible = false
	var opt = g.open_options()
	for k in 6: await process_frame
	root.get_texture().get_image().save_png("%s/%s_settings.png" % [out, tag])
	opt.close()
	quit()
