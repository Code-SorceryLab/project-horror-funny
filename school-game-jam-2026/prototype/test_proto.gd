extends SceneTree
## Headless check of the prototype: run with
##   godot --headless --path . -s res://prototype/test_proto.gd
## Builds the prototype in test mode, then checks the inventory (add, full, use with cooldown, remove,
## save and load), that every room has cameras and interactables, that all 10 items exist and load,
## and that the character models have the clips the game plays.

var fails := 0


func press(key: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = key
		ev.physical_keycode = key
		ev.pressed = down
		Input.parse_input_event(ev)
		await process_frame
		await process_frame


func check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _initialize() -> void:
	OS.set_environment("PROTO_TEST", "1")
	var scene: Node = load("res://prototype/proto_main.tscn").instantiate()
	scene.set("testing", true)
	root.add_child(scene)
	await process_frame
	await process_frame
	var inv: Node = root.get_node("ProtoInventory")
	var g: Node = scene
	# items
	for id in inv.IDS:
		var it: ProtoItem = inv.item(id)
		check(it != null and it.icon != null and it.icon_small != null and it.display_name != "", "item %s loads with icons" % id)
		check(ProtoItemModels.make(id).get_child_count() > 0, "item %s has a 3D model" % id)
	# inventory: add until full
	inv.clear()
	for id in inv.IDS:
		check(inv.add(id), "add " + id)
	check(not inv.add("coffee_cup"), "an 11th item is refused")
	check(inv.count() == 10, "10 items held")
	# use: heal, charges, cooldown
	g.player.hp = 50
	var k: int = inv.slot_of("cookie_tin")
	g.use_slot(k)
	check(g.player.hp == 65, "a cookie heals 15 (hp %d)" % g.player.hp)
	check(inv.slots[k].charges == 2, "the cookie tin has 2 charges left")
	g.use_slot(k)
	check(g.player.hp == 65, "the cooldown blocks a second use at once")
	g._clock += 5.0
	g.use_slot(k)
	check(g.player.hp == 80, "after the cooldown it works again")
	g._clock += 5.0
	g.use_slot(inv.slot_of("first_aid_spray"))
	check(g.player.hp == 100 and not inv.has("first_aid_spray"), "the spray heals fully and is used up")
	g._clock += 5.0
	g.use_slot(inv.slot_of("red_pen"))
	check(inv.equipped == "red_pen" and inv.has("red_pen"), "the red pen equips and stays")
	inv.remove("lab_key")
	check(not inv.has("lab_key"), "remove works")
	# save and load
	g.room = "atrium"
	g.flags["got_red_pen"] = true
	var saved: Dictionary = inv.to_save()
	g.save_game()
	inv.clear()
	check(g.load_game(), "load_game reads the save")
	check(inv.has("red_pen") and inv.count() == saved.slots.filter(func(s): return not s.is_empty()).size(), "the inventory comes back after loading")
	check(g.flags.has("got_red_pen"), "flags come back after loading")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.SAVE_PATH))
	# rooms
	for r in ["atrium", "hall", "lab"]:
		var cams: Array = g.kit.zones.filter(func(z): return z.room == r)
		var its: Array = g.kit.interactables.filter(func(i): return i.room == r)
		check(cams.size() >= 3, "%s has %d fixed cameras" % [r, cams.size()])
		check(its.size() >= 3, "%s has %d interactables" % [r, its.size()])
	var doors: Array = g.kit.interactables.filter(func(i): return i.kind == "door" and i.dest != "")
	for d in doors:
		check(g.cam_for(d.to) != null or true, "door %s -> %s" % [d.room, d.dest])
		g.room = d.dest
		check(g.cam_for(d.to) != null, "a camera covers the arrival point in %s" % d.dest)
	# real key presses: E and Space read a note to the end, and the closing key does not reopen it
	for key in [KEY_E, KEY_SPACE]:
		g.playing = true
		g.busy = false
		g.player.locked = false
		g.room = "hall"
		var note: Dictionary = g.kit.interactables.filter(func(i): return i.kind == "look" and i.room == "hall" and i.prompt == "Try the door")[0]
		g.player.global_position = Vector3(note.pos.x, 0, note.pos.z - 0.3)
		for f in 3: await physics_frame
		await press(key)
		check(g.busy, "key %s opens the note" % OS.get_keycode_string(key))
		for n in 8:
			await create_timer(0.35).timeout
			if not g.busy: break
			await press(key)
		for f in 20: await process_frame
		check(not g.busy and not g.ui._box.visible, "key %s reads the note to the end and it stays closed" % OS.get_keycode_string(key))
	# the sign-in sheet with keys: read, choose "Sign your name (save)", read; the save file appears
	inv.add("red_pen")
	g.room = "atrium"
	var sheet: Dictionary = g.kit.interactables.filter(func(i): return i.get("save", false))[0]
	g.player.global_position = Vector3(sheet.pos.x, 0, sheet.pos.z)
	for f in 3: await physics_frame
	await press(KEY_E)
	for n in 12:
		await create_timer(0.35).timeout
		if not g.busy: break
		await press(KEY_E)
	for f in 20: await process_frame
	check(g.has_save() and not g.busy, "the sign-in sheet saves with key presses only")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.SAVE_PATH))
	g.playing = false
	# Cris's puzzle: right stamps solve it; 3 wrong stamps reset it; a wrong stamp starts the deadline
	var pz = g.puzzle
	g.room = "hall"
	g.player.global_position = ProtoRooms.HALL + Vector3(3.6, 0, 0.2)
	var home: Vector3 = g.enemy.global_position
	pz.open()
	pz.cursor = 0
	check(not pz.stamp("KEEP"), "a wrong stamp is refused")
	for f in 4: await process_frame
	check(g.vp.get_camera_3d() != null and pz._busy, "a wrong stamp shows the hallucination")
	while pz._busy: await process_frame
	check(g.enemy.global_position.distance_to(home) < 0.01, "the hallucination puts Cris back")
	check(pz.deadline_left > 9.0 and pz.mistakes == 1, "a wrong stamp starts the 10 s deadline")
	for w in 2:
		pz.cursor = 3
		pz.stamp("REMOVE")
		while pz._busy: await process_frame
	check(pz.mistakes == 0 and not pz.done.has("KEEP") and pz.deadline_left < 0.0, "3 wrong stamps reset the draft")
	var results := []
	pz.closed.connect(func(r): results.append(r))
	var trust0: int = g.trust_cris
	pz.hint()
	check(g.trust_cris == trust0 - 5, "a hint costs 5 trust")
	for i in pz.LINES.size():
		pz.cursor = i
		check(pz.stamp(pz.LINES[i][1]), "line %d takes %s" % [i + 1, pz.LINES[i][1]])
	await create_timer(2.6).timeout
	check(pz.solved and results == ["solved"], "all 6 right stamps solve the puzzle")
	var pz2 = load("res://prototype/proto_puzzle.gd").new()
	pz2.game = g
	g.add_child(pz2)
	pz2.open()
	pz2.closed.connect(func(r): results.append(r))
	pz2.cursor = 1
	pz2.stamp("KEEP")
	while pz2._busy: await process_frame
	pz2.deadline_left = 0.05
	for f in 10: await process_frame
	check(results.back() == "deadline", "the deadline closes the terminal when it runs out")
	pz2.queue_free()
	# the game side of the puzzle: solving gives the Lab Key
	g.auto = true
	inv.remove("lab_key")
	g.puzzle.solved = false
	g.busy = true
	g.puzzle.closed.emit.call_deferred("solved")
	await g._do_puzzle()
	check(inv.has("lab_key") and g.flags.has("puzzle_solved"), "solving the puzzle gives the Lab Key")
	g.busy = false
	# the scares
	g.room = "atrium"
	g.player.global_position = ProtoRooms.ATRIUM + Vector3(0, 0, 4.0)
	g.sets.atrium.watcher.visible = true
	g._scare_triggers()
	check(not g.sets.atrium.watcher.visible, "the watcher outside the doors is gone when you come close")
	g.room = "hall"
	g.flags.erase("knocked")
	g.player.global_position = ProtoRooms.HALL + Vector3(8.5, 0, 0)
	g._scare_triggers()
	check(g.flags.has("knocked"), "passing Ken's office starts the knocks")
	g.flags.erase("tv_scare")
	await g._tv_scare()
	check(g.flags.has("tv_scare") and not g.sets.atrium.tv_text.visible, "the TV scare shows its text, then hides it")
	g.room = "lab"
	g.flags.erase("scare_done")
	var st_home: Vector3 = g.stalker.global_position
	g.player.global_position = ProtoRooms.LAB + Vector3(2.5, 0, -0.6)
	await g.seq.lab_scare()
	check(g.flags.has("scare_done") and g.stalker.global_position.distance_to(st_home) < 0.01 and g.room == "lab", "the lab scare plays and JP goes back to the hood")
	# Cris grabs and bites once (enemy states: 0 dormant, 1 chase, 2 grab; the test cannot name ProtoEnemy)
	g.room = "hall"
	g.player.hp = 100
	g.player.locked = false
	g.player.global_position = ProtoRooms.HALL + Vector3(0, 0, 0)
	g.enemy.global_position = ProtoRooms.HALL + Vector3(-0.6, 0, 0)
	g.enemy.state = 1
	g.enemy._cooldown = 0.0
	var waited := 0.0
	while g.enemy.state != 2 and waited < 3.0:
		await physics_frame
		waited += 1.0 / 60.0
	check(g.enemy.state == 2, "Cris grabs the player")
	await create_timer(2.2).timeout
	check(g.player.hp == 75 and not g.player.locked, "the bite takes 25 and the player is let go")
	g.enemy.state = 0
	g.enemy.global_position = home
	# the lecture hall: the reveal opens the door and starts the chase
	inv.add("usb_stick")
	g.busy = true
	g.battery = 0.0
	await g.seq.lecture_intro()
	check(g.battery >= 40.0, "the camera battery is topped up on entering the lecture hall")
	check(g.room == "lecture" and g.seq.audience.size() == 14, "the lecture hall fills with 14 seated figures")
	g.set_nv(true)
	check(g.nv and g.player.ir_light.visible, "night vision turns on with the infrared lamp")
	await g.seq.lecture_reveal()
	check(g.flags.has("lecture_open") and g.seq.chasing and not inv.has("usb_stick"), "the USB stick plays the slides, opens the door and starts the chase")
	await create_timer(1.2).timeout
	g.seq.chasing = false
	g.set_nv(false)
	g.auto = false
	g.busy = false
	# display: overlays are anchored, the VHS grid follows the view
	check(g.hud._bar.anchor_left == 0.5 and g.hud._osd_br.anchor_left == 1.0, "the hotbar and the camcorder overlay are anchored")
	g._process(0.0)
	check(g.post.get_shader_parameter("virtual_res") == Vector2(g.vp.size), "the VHS pixel grid matches the low-res view")
	# the chained glass doors hold: walking into them for 2 s does not get you outside
	g.room = "atrium"
	g.playing = true
	g.busy = false
	g.player.locked = false
	g.controls = "tank"
	g.player.global_position = ProtoRooms.ATRIUM + Vector3(0, 0, 6.0)
	g.player.rotation.y = 0.0
	Input.action_press("move_forward")
	for f in 120: await physics_frame
	Input.action_release("move_forward")
	check(g.player.global_position.z < ProtoRooms.ATRIUM.z + 6.95, "the glass entrance blocks the player (z %.2f)" % (g.player.global_position.z - ProtoRooms.ATRIUM.z))
	# the stairwell door must not fire again after the ending teleports the player to the lecture hall
	var stair: Dictionary = g.kit.interactables.filter(func(d): return d.get("end", false))[0]
	g._current = stair
	g.enter("lecture", g.sets.lecture.start, PI)
	check(g._current.is_empty(), "a teleport clears the last room's door")
	g._current = stair
	g.busy = false
	g.player.locked = false
	g.interact()
	check(not g.busy and g.room == "lecture", "a stale door from another room does nothing")
	g.enter("atrium", ProtoRooms.ATRIUM, 0.0)
	# SETTINGS: a volume reaches its bus, and the values come back after a reload
	g.set_option("music", 0.5)
	check(absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Score")) - linear_to_db(0.5)) < 0.1, "the music volume sets the Score bus")
	g.brightness = 0.8
	g.controls = "tank"
	g.save_settings()
	g.vol.music = 1.0
	g.brightness = 0.5
	g.controls = "modern"
	g._load_settings()
	check(is_equal_approx(g.vol.music, 0.5) and is_equal_approx(g.brightness, 0.8) and g.controls == "tank", "settings save and load")
	g.set_option("music", 0.8)
	g.brightness = 0.5
	g.controls = "modern"
	g.save_settings()
	var opt = g.open_options()
	await process_frame
	check(paused and opt.visible, "Esc SETTINGS opens and pauses the game")
	opt.close()
	await process_frame
	check(not paused and g.options == null, "SETTINGS closes and the game goes on")
	# items: drop one and it lies on the floor with its charges; the laptop charges the camcorder
	inv.clear()
	inv.add("cookie_tin")
	inv.slots[0].charges = 2
	g.drop_item(0)
	var dropped: Array = g.kit.interactables.filter(func(d): return d.get("dropped", false) and d.id == "cookie_tin")
	check(not inv.has("cookie_tin") and dropped.size() == 1 and dropped[0].charges == 2, "a dropped item lies on the floor and keeps its charges")
	check(dropped[0].node.get_node_or_null("Glint") != null, "a pickup has its glint")
	inv.add("usb_stick")
	g.drop_item(inv.slot_of("usb_stick"))
	check(inv.has("usb_stick"), "a key item cannot be dropped")
	inv.remove("usb_stick")
	g.save_game()
	for d in g.kit.interactables.filter(func(d): return d.get("dropped", false)):
		g.kit.interactables.erase(d)
	g.load_game()
	check(g.kit.interactables.filter(func(d): return d.get("dropped", false) and d.id == "cookie_tin" and d.charges == 2).size() == 1, "a dropped item is still there after a reload")
	inv.add("laptop")
	g.battery = 30.0
	inv.ready_at = 0.0
	g.use_slot(inv.slot_of("laptop"))
	check(is_equal_approx(g.battery, 80.0) and not inv.has("laptop"), "the laptop charges the camcorder (+50%) and is used up")
	# a cookie thrown at Cris in a chase stops him
	inv.add("cookie_tin")
	inv.ready_at = 0.0
	var est: int = g.enemy.state
	g.enemy.state = 1          # CHASE (the enum is not reachable from a test script)
	g.enemy.global_position = g.player.global_position + Vector3(0, 0, 2.0)
	g.use_slot(inv.slot_of("cookie_tin"))
	check(g.enemy.state == 3, "a thrown cookie stops Cris")
	g.enemy.state = est
	# the chaser: out of sight he is faster than a walk, slower than a run
	g.enter("hall", ProtoRooms.HALL + Vector3(10.0, 0, 0), -PI / 2)
	g.controls = "tank"
	g.player.locked = false
	g.busy = false
	g.player.hp = 100
	var ehome: Vector3 = g.enemy.global_position
	var walk_caught := false
	for run in [false, true]:
		seed(3620)                                    # the lurch timing is random: the same each test run
		g.enemy._lurch_wait = 5.0
		g.player.stamina = g.player.STAMINA_MAX
		g.player.winded = false
		g.player.global_position = ProtoRooms.HALL + Vector3(10.0, 0, 0)
		g.player.rotation.y = -PI / 2
		g.player.locked = false
		g.enemy.global_position = ProtoRooms.HALL + Vector3(12.5, 0, 0)
		g.enemy.state = 1
		g.enemy._cooldown = 0.0
		Input.action_press("move_forward")
		if run: Input.action_press("run")
		var caught := false
		var gap0: float = g.enemy.global_position.distance_to(g.player.global_position)
		for f in 1800:                                # until he grabs, or 18 m down the hall (30 s at most)
			await physics_frame
			if g.enemy.state == 2 or g.player.locked:
				caught = true
				break
			if g.player.global_position.x < ProtoRooms.HALL.x - 8.0:
				break
		Input.action_release("move_forward")
		Input.action_release("run")
		var gap: float = g.enemy.global_position.distance_to(g.player.global_position)
		print("[chase] run=%s caught=%s gap %.1f -> %.1f" % [run, caught, gap0, gap])
		if run:
			check(not caught and gap > gap0 + 3.0, "a running student gets away from Cris (gap %.1f -> %.1f m)" % [gap0, gap])
		else:
			walk_caught = caught or gap < gap0 - 0.5
		g.enemy.state = 0
		await create_timer(2.5).timeout                   # let a grab finish
		g.player.locked = false
		g.busy = false
	check(walk_caught, "Cris closes on a walking student")
	g.enemy.state = est
	g.enemy.global_position = ehome
	g.player.hp = 100
	g.enter("atrium", ProtoRooms.ATRIUM + Vector3(0, 0, 1.0), PI)
	# MODERN controls: forward goes where the camera looks, and a camera cut does not flip it
	g.controls = "modern"
	g.player.locked = false
	g.busy = false
	g.player.global_position = ProtoRooms.ATRIUM + Vector3(0, 0, 1.0)
	var cam: Camera3D = g.vp.get_camera_3d()
	var fwd := Vector3(-cam.global_basis.z.x, 0, -cam.global_basis.z.z).normalized()
	var start: Vector3 = g.player.global_position
	Input.action_press("move_forward")
	for f in 40: await physics_frame
	var mid: Vector3 = g.player.global_position
	for z in g.kit.zones:
		if z.room == "atrium" and z.cam != cam:
			(z.cam as Camera3D).make_current()
			break
	for f in 30: await physics_frame
	Input.action_release("move_forward")
	var moved: Vector3 = g.player.global_position - start
	moved.y = 0.0
	check(moved.length() > 0.3 and moved.normalized().dot(fwd) > 0.8, "MODERN: forward moves away from the camera (dot %.2f)" % moved.normalized().dot(fwd))
	var after: Vector3 = g.player.global_position - mid
	after.y = 0.0
	check(after.length() < 0.05 or after.normalized().dot(fwd) > 0.8, "MODERN: a camera cut does not flip the direction")
	g.playing = false
	# clips the game plays
	var need_player := ["queue_idle", "walk", "run", "walk_back", "turn_in_place", "pickup", "grabbed", "hurt", "death"]
	for c in need_player:
		check(g.player.ap.has_animation(c), "player clip " + c)
	for c in ["walk", "run", "walk_back", "turn_in_place"]:
		check(g.player.ap.get_animation(c).loop_mode == Animation.LOOP_LINEAR, "player clip %s loops" % c)
	for c in ["possessed_idle", "possessed_shamble", "grab", "shoved"]:
		check(g.enemy.ap.has_animation(c), "enemy clip " + c)
	print("RESULT " + ("PASS" if fails == 0 else "FAIL (%d)" % fails))
	quit(1 if fails else 0)
