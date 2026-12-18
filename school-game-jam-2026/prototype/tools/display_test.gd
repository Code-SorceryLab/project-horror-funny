extends SceneTree
## Real-window check of the display controls (not the test mode): on the title, F11 and Alt+Enter switch
## full screen without starting a game; SETTINGS > DISPLAY and WINDOW SIZE work; in play, F11 does not advance an open message.
## Run windowed: godot --path . --resolution 1280x720 -s res://prototype/tools/display_test.gd -- --from=title

var fails := 0


func check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok: fails += 1


func key(code: Key, alt := false) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.alt_pressed = alt
		ev.pressed = down
		Input.parse_input_event(ev)
		await process_frame


func settle() -> void:
	await create_timer(2.6).timeout                 # macOS animates the switch to and from full screen (slower on a second display)


func _initialize() -> void:
	var g: Node = load("res://prototype/proto_main.tscn").instantiate()
	root.add_child(g)
	g.set("fullscreen", false)
	await create_timer(4.0).timeout                 # the title menu is up
	var mode := DisplayServer.window_get_mode
	check(not g.playing and g.seq._title_layer != null, "the title menu is waiting")
	await key(KEY_F11)
	await settle()
	check(mode.call() == DisplayServer.WINDOW_MODE_FULLSCREEN, "F11 on the title: full screen")
	await key(KEY_F11)
	await settle()
	check(mode.call() == DisplayServer.WINDOW_MODE_WINDOWED, "F11 again: back to a window")
	await key(KEY_ENTER, true)
	await settle()
	check(mode.call() == DisplayServer.WINDOW_MODE_FULLSCREEN, "Alt+Enter on the title: full screen")
	check(is_instance_valid(g.seq._title_layer) and g.hud._osd_mode == "", "Alt+Enter did not press NEW GAME")
	await key(KEY_ENTER, true)
	await settle()
	check(mode.call() == DisplayServer.WINDOW_MODE_WINDOWED, "Alt+Enter again: back to a window")
	# the title menu's SETTINGS screen: the DISPLAY and WINDOW SIZE rows
	var buttons: Array = g.seq._title_layer.find_children("*", "Button", true, false)
	var settings_b: Button = buttons.filter(func(b): return b.text.contains("SETTINGS"))[0]
	settings_b.pressed.emit()
	await settle()
	check(g.options != null, "SETTINGS opens from the title menu")
	var rows: Array = g.options.find_children("*", "Button", true, false)
	var display_b: Button = rows.filter(func(b): return b.text.contains("WINDOW") or b.text.contains("FULL SCREEN"))[0]
	var size_b: Button = rows.filter(func(b): return b.text.contains(" x "))[0]
	display_b.pressed.emit()
	await settle()
	check(mode.call() == DisplayServer.WINDOW_MODE_FULLSCREEN and display_b.text.contains("FULL SCREEN"), "DISPLAY switches to full screen and says so")
	display_b.pressed.emit()
	await settle()
	check(mode.call() == DisplayServer.WINDOW_MODE_WINDOWED, "DISPLAY switches back to a window")
	var before := DisplayServer.window_get_size()
	size_b.pressed.emit()
	await create_timer(0.6).timeout
	var after := DisplayServer.window_get_size()
	print("size ", before, " -> ", after, " (", size_b.text, ")")
	check(after != before and size_b.text.contains("%d x %d" % [g.window_size.x, g.window_size.y]), "SIZE changes the window size")
	g.options.close()
	await settle()
	check(g.options == null and not paused, "SETTINGS closes back to the title")
	# in play: F11 with a message open toggles full screen and leaves the message open
	g.seq._title_layer.queue_free()
	g.playing = true
	g.enter("atrium", ProtoRooms.ATRIUM + Vector3(0, 0, 1.5), PI)
	g.ui.say("", "A message that must stay open.", "", false)
	await create_timer(1.5).timeout
	await key(KEY_F11)
	await settle()
	check(mode.call() == DisplayServer.WINDOW_MODE_FULLSCREEN and g.ui._box.visible, "F11 in play: full screen, and the message stays open")
	await key(KEY_F11)
	await settle()
	g.set_window_size(Vector2i(1280, 720))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://proto_settings.cfg"))
	print("RESULT " + ("PASS" if fails == 0 else "FAIL (%d)" % fails))
	quit(1 if fails else 0)
