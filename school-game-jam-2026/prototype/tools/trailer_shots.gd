extends Node
## Records the trailer's in-game shots in one run, with scripted cameras and no text boxes.
## Record with Movie Maker at 30 fps:
##   godot --path . --write-movie shots.avi --fixed-fps 30 res://prototype/tools/trailer_shots.tscn -- <shots.json>
## Each shot's first and last frame go to the JSON, so the editor can cut by frame.

const FPS := 30.0
var g: Node
var seq: ProtoSequences
var log_rows: Array = []
var out_path := "user://trailer_shots.json"
var _cast: Array[Node3D] = []


func _ready() -> void:
	OS.set_environment("PROTO_TEST", "1")
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_path = args[0]
	g = load("res://prototype/proto_main.tscn").instantiate()
	add_child(g)
	await get_tree().process_frame
	seq = g.seq
	g.hud.visible = false
	g.enemy.set_process(false)
	g.enemy.set_physics_process(false)
	g.ui.black()
	await frames(10)
	await run()


func frames(n: int) -> void:
	for k in n:
		await get_tree().process_frame


func secs(s: float) -> void:
	await frames(int(round(s * FPS)))


func shot(name: String, body: Callable) -> void:
	var start := Engine.get_process_frames()
	await body.call()
	log_rows.append({"name": name, "start": start, "end": Engine.get_process_frames()})
	print("[shot] %s %d %d" % [name, start, Engine.get_process_frames()])


func cam(fov := 50.0) -> Camera3D:
	var c := Camera3D.new()
	c.fov = fov
	c.near = 0.05
	g.world.add_child(c)
	c.make_current()
	return c


## Moves a camera from p0 to p1 while it looks from l0 to l1, eased, over s seconds.
func dolly(c: Camera3D, p0: Vector3, p1: Vector3, l0: Vector3, l1: Vector3, s: float, each := Callable()) -> void:
	var n := int(round(s * FPS))
	for k in n:
		var t := ease(float(k) / maxf(n - 1, 1), -1.6)
		var p := p0.lerp(p1, t)
		c.global_transform = Transform3D(Basis.looking_at(l0.lerp(l1, t) - p, Vector3.UP), p)
		if each.is_valid():
			each.call(float(k) / FPS)
		await get_tree().process_frame


func spawn(who: String, file: String, pos: Vector3, rot: float, clip: String, possession := 0.0) -> Node3D:
	var m := ProtoLook.spawn("res://assets/characters/%s/%s.fbx" % [who, file], g.world, pos, rot, clip)
	ProtoLook.set_param(m, "possession", possession)
	var tw := NpcTwitch.new()
	tw.name = "Twitch"
	ProtoLook.skeleton(m).add_child(tw)
	_cast.append(m)
	return m


func twitch(m: Node3D) -> NpcTwitch:
	return ProtoLook.skeleton(m).get_node("Twitch")


func clear_cast() -> void:
	for m in _cast:
		m.queue_free()
	_cast.clear()


func run() -> void:
	var A := ProtoRooms.ATRIUM
	var H := ProtoRooms.HALL
	var L := ProtoRooms.LAB
	var C := ProtoRooms.LECTURE
	g.player.visible = false
	g.player.set_physics_process(false)      # the scripted shots drive his clips; his own control would reset them to idle
	g.room = "atrium"

	# 1-4: the open house, the professors' coffee break, through the camcorder
	g.hud.osd("rec")
	seq._day_lights(true)
	var table := seq.coffee_table()
	var cast := [["Mariana", "SM_Mariana", Vector3(0.6, 0, 0.5), 0.15, "talk_gesture", false],
		["Ken", "SM_Ken", Vector3(-1.5, 0, -1.3), 0.7, "drink_coffee", true],
		["Cris", "SM_Cris", Vector3(1.9, 0, -1.4), -0.6, "drink_coffee", true],
		["Ali", "SM_Ali", Vector3(-0.6, 0, -1.6), 0.2, "drink_coffee", true],
		["Annie-Lee", "SM_Annie", Vector3(1.0, 0, -1.75), -0.25, "drink_coffee", true],
		["JP", "SM_JP", Vector3(-2.3, 0, -0.5), 1.1, "drink_coffee", true],
		["Usman", "SM_Usman", Vector3(2.8, 0, -0.4), -1.1, "drink_coffee", true]]
	var cups: Array[Node3D] = []
	for c in cast:
		var m := spawn(c[0], c[1], c[2], c[3], c[4])
		if c[5]:
			ProtoLook.anim(m).seek(randf_range(0.0, 3.5), true)
			cups.append(seq._give_cup(m))
	var visitors := seq._visitors()
	var c1 := cam(58.0)
	g.ui.fade(0.0, 0.3)
	await shot("open_tour", func():
		await dolly(c1, Vector3(0.3, 1.6, 2.6), Vector3(0.3, 1.6, 2.1), Vector3(0.4, 1.35, -1.0), Vector3(0.3, 1.4, -1.2), 5.0,
			func(t): c1.rotation.z = sin(t * 0.9) * 0.025))
	await shot("coffee_close", func():
		var ken: Node3D = _cast[1]
		ProtoLook.anim(ken).seek(0.2, true)
		var fwd := ken.global_basis.z
		var head: Vector3 = ken.global_position + Vector3(0, 1.52, 0)
		await dolly(c1, head + fwd * 1.05 + Vector3(0.15, 0.05, 0), head + fwd * 0.8 + Vector3(0.1, 0.02, 0), head + Vector3(0, -0.12, 0), head, 3.2))
	await shot("open_faculty", func():
		for m in _cast.slice(1):
			ProtoLook.anim(m).seek(0.6, true)            # they drink in step
		await dolly(c1, Vector3(-2.4, 1.55, 0.6), Vector3(1.8, 1.55, 0.4), Vector3(-1.4, 1.5, -1.4), Vector3(2.2, 1.5, -1.2), 4.0))
	await shot("turn", func():
		c1.global_transform = Transform3D(Basis.looking_at(Vector3(0.3, 1.45, -1.0) - Vector3(0.3, 1.6, 2.0)), Vector3(0.3, 1.6, 2.0))
		for m in _cast:
			ProtoLook.anim(m).speed_scale = 0.0
		await secs(0.6)
		for cup in cups:
			var pos := cup.global_position
			var holder := cup.get_parent()
			holder.remove_child(cup)
			g.world.add_child(cup)
			cup.global_position = pos
			var tt := g.create_tween().set_parallel()
			tt.tween_property(cup, "global_position:y", 0.04, 0.42).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			tt.tween_property(cup, "rotation", Vector3(randf_range(1.2, 1.7), randf() * TAU, 0.2), 0.42)
		await secs(0.42)
		g.sfx("cups_shatter", 0.0)
		await secs(0.8)
		for m in _cast:
			var to: Vector3 = c1.global_position - m.global_position
			twitch(m).head_yaw_degrees = clampf(rad_to_deg(angle_difference(m.rotation.y, atan2(to.x, to.z))), -175.0, 175.0)
			twitch(m).head_tilt_degrees = randf_range(-25.0, 25.0)
			twitch(m).strength = 0.9
			ProtoLook.set_param(m, "possession", 1.0)
			ProtoLook.set_param(m, "jitter", 0.6)
		g.sfx("neck_creak_01", 2.0, 0.8); g.sfx("alien_possess", 0.0, 0.7)
		seq._day.visible = false
		g.env.ambient_light_energy = 0.12
		var red := OmniLight3D.new(); red.light_color = Color(1.0, 0.1, 0.05); red.light_energy = 1.4; red.omni_range = 9.0
		red.position = Vector3(0.4, 3.0, -0.5); g.world.add_child(red)
		g.set_filter_param("tracking", 0.6)
		g.shake(0.4)
		await secs(0.5)
		g.set_filter_param("tracking", 0.0)
		await secs(1.6))
	await shot("snap_close", func():
		var cris: Node3D = _cast[2]
		var fwd := cris.global_basis.z
		var head: Vector3 = cris.global_position + Vector3(0, 1.55, 0)
		twitch(cris).head_yaw_degrees = 0.0
		twitch(cris).head_tilt_degrees = 14.0
		twitch(cris).strength = 0.8
		var fill := OmniLight3D.new(); fill.light_color = Color(0.5, 1.0, 0.55); fill.light_energy = 0.9; fill.omni_range = 2.0
		g.world.add_child(fill); fill.global_position = head + fwd * 0.6
		g.cris_say("cris_is_resting_i_do_his_reviews_now", cris, 4.0)
		var cc := cam(38.0)
		await dolly(cc, head + fwd * 1.1 + Vector3(0, 0.02, 0), head + fwd * 0.65, head, head + Vector3(0, 0.02, 0), 3.4)
		fill.queue_free()
		cc.queue_free()
		c1.make_current())
	await shot("drop", func():
		var guide: Node3D = _cast[0]
		guide.global_position = c1.global_position + (-c1.global_basis.z) * 0.55 - Vector3(0, 1.5, 0)
		guide.look_at(Vector3(c1.global_position.x, guide.global_position.y, c1.global_position.z), Vector3.UP, true)
		twitch(guide).head_yaw_degrees = 0.0
		twitch(guide).head_tilt_degrees = 22.0
		c1.global_transform = Transform3D(Basis.looking_at(guide.global_position + Vector3(0, 1.5, 0) - c1.global_position, Vector3.UP), c1.global_position)
		g.scare(3)
		var t := g.create_tween().set_parallel()
		t.tween_property(c1, "position", c1.position + Vector3(0.2, -1.45, 0.3), 0.45).set_delay(0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		t.tween_property(c1, "rotation", Vector3(-0.3, 0.2, 1.35), 0.45).set_delay(0.35)
		await secs(0.85)
		g.shake(0.4)
		g.set_filter_param("tracking", 1.0)
		g.create_tween().tween_method(func(v): g.set_filter_param("fade_to_noise", v), 0.0, 1.0, 1.0)
		await secs(1.4))
	g.set_filter_param("fade_to_noise", 0.0)
	g.set_filter_param("tracking", 0.0)
	clear_cast()
	for v in visitors: v.queue_free()
	for c in cups: c.queue_free()
	table.queue_free()
	c1.queue_free()
	seq._day_lights(false)
	g.env.ambient_light_energy = 0.32
	for l in g.world.get_children():
		if l is OmniLight3D and (l as OmniLight3D).light_color == Color(1.0, 0.1, 0.05): l.queue_free()

	# 5: the atrium at night; someone stands outside the chained doors
	g.hud.osd("play")
	g.enter("atrium", A + Vector3(-0.6, 0, 4.3), 0.0)
	g.player.visible = true
	g.player.play("queue_idle")
	var outside := OmniLight3D.new(); outside.light_color = Color(0.6, 0.75, 1.0); outside.light_energy = 1.6; outside.omni_range = 3.2
	g.world.add_child(outside); outside.global_position = A + Vector3(1.0, 2.0, 8.6)
	var c5 := cam(55.0)
	await shot("atrium_watcher", func():
		await dolly(c5, A + Vector3(-1.6, 1.25, 1.6), A + Vector3(-1.3, 1.3, 2.5), A + Vector3(0.6, 1.3, 7.0), A + Vector3(0.8, 1.35, 7.0), 5.0))
	outside.queue_free()
	await shot("atrium_wide", func():
		await dolly(c5, A + Vector3(6.4, 5.4, 6.2), A + Vector3(5.6, 5.0, 5.4), A + Vector3(-0.5, 0.0, 0.0), A + Vector3(-1.5, 0.3, -1.5), 4.0))
	g.player.visible = false

	# 6-9: the office hallway
	g.room = "hall"
	g.env.fog_density = 0.07
	g.enemy.global_position = H + Vector3(-10.6, 0, 0.2)
	g.enemy.rotation.y = -PI / 2
	g.enemy.ap.play("possessed_idle")
	var etw: NpcTwitch
	for ch in ProtoLook.skeleton(g.enemy.model).get_children():
		if ch is NpcTwitch: etw = ch
	var c6 := cam(50.0)
	await shot("hall_window", func():
		await dolly(c6, H + Vector3(-6.4, 1.55, 0.45), H + Vector3(-8.6, 1.55, 0.3), H + Vector3(-10.6, 1.5, 0.2), H + Vector3(-10.6, 1.6, 0.2), 5.0,
			func(t):
				if t > 2.6 and etw.head_yaw_degrees == 0.0:
					g.sfx("neck_creak_02", -2.0, 0.8)
					g.create_tween().tween_property(etw, "head_yaw_degrees", 165.0, 0.7)
					etw.head_tilt_degrees = 15.0))
	etw.head_yaw_degrees = 0.0
	etw.head_tilt_degrees = 0.0
	await shot("hall_approach", func():
		var lights: Array = g.world.find_children("*", "OmniLight3D", true, false).filter(func(l): return l.get_meta("room", "") == "hall")
		var ch := cam(52.0)
		ch.global_transform = Transform3D(Basis.looking_at(Vector3(-1, -0.05, 0), Vector3.UP), H + Vector3(11.5, 1.6, 0.2))
		g.enemy.ap.play("possessed_idle")
		g.enemy.rotation.y = PI / 2
		var xs := [-9.0, -5.0, -1.0, 3.5, 8.0, 10.3]
		for k in xs.size():
			for l in lights: (l as Light3D).visible = false
			g.sfx("puzzle_lock_click", -6.0, 0.5)
			await secs(0.32)
			g.enemy.global_position = H + Vector3(xs[k], 0, 0.15)
			for l in lights: (l as Light3D).visible = true
			if k == xs.size() - 1:
				g.scare(1)
			await secs(0.5 if k < xs.size() - 1 else 1.0)
		ch.queue_free()
		c6.make_current())
	await shot("hall_knock", func():
		c6.fov = 45.0
		c6.global_transform = Transform3D(Basis.looking_at(Vector3(0, 0.05, 1), Vector3.UP), H + Vector3(8.0, 1.45, -0.7))
		for k in 3:
			await secs(0.32)
			g.sfx3d("knock_02", H + Vector3(8.0, 1.3, 1.2), 4.0)
			g.shake(0.15)
		await secs(0.4)
		g.sfx3d("door_rattle", H + Vector3(8.0, 1.0, 1.2), 2.0)
		for k in 10:
			g.shake(0.1)
			await secs(0.1)
		await secs(0.3))
	await shot("puzzle_scare", func():
		g.player.visible = true
		g.player.global_position = H + Vector3(3.6, 0, 0.2)
		g.player.rotation.y = 0.0
		var cp := cam(50.0)
		cp.global_transform = Transform3D(Basis.looking_at(H + Vector3(3.9, 1.3, 1.2) - (H + Vector3(2.2, 1.7, -0.9)), Vector3.UP), H + Vector3(2.2, 1.7, -0.9))
		await secs(1.0)
		g.puzzle.open()
		await secs(1.8)
		g.puzzle.cursor = 0
		g.puzzle._refresh()
		await secs(0.5)
		g.puzzle.stamp("KEEP")
		while g.puzzle._busy:
			await frames(1)
		await secs(0.5)
		g.puzzle._close("left")
		cp.queue_free()
		c6.make_current()
		g.player.visible = false)
	await shot("hall_chase", func():
		c6.fov = 55.0
		g.enemy.global_position = H + Vector3(-5.0, 0, 0.1)
		g.enemy.rotation.y = PI / 2
		g.enemy.ap.play("possessed_shamble", 0.1, 1.7)
		var growl := AudioStreamPlayer3D.new()
		growl.stream = load("res://assets/sounds/sfx/enemy_growl.wav")
		growl.unit_size = 3.0
		g.enemy.add_child(growl)
		growl.position.y = 1.6
		growl.play()
		var p0: Vector3 = g.enemy.global_position
		await dolly(c6, H + Vector3(0.6, 0.55, 0.35), H + Vector3(0.9, 0.5, 0.35), H + Vector3(-5.0, 1.3, 0.0), H + Vector3(-2.0, 1.5, 0.0), 4.0,
			func(t):
				g.enemy.global_position = p0 + Vector3(t * 0.95, 0, 0)
				g.set_filter_param("tracking", clampf(t / 4.0, 0.0, 0.9))
				g.post.set_shader_parameter("stress", clampf(t / 4.0, 0.0, 0.8)))
		growl.queue_free()
		g.set_filter_param("tracking", 0.0)
		g.post.set_shader_parameter("stress", 0.0))
	await shot("student_run", func():
		g.player.visible = true
		g.player.global_position = H + Vector3(2.0, 0, 0.0)
		g.player.rotation.y = PI / 2
		g.player.play("run", 0.05)
		g.enemy.global_position = H + Vector3(-2.2, 0, 0.1)
		var q0: Vector3 = g.player.global_position
		var e0: Vector3 = g.enemy.global_position
		await dolly(c6, H + Vector3(10.5, 0.7, -0.4), H + Vector3(10.8, 0.75, -0.4), H + Vector3(2.0, 1.2, 0.1), H + Vector3(7.0, 1.2, 0.1), 3.5,
			func(t):
				g.player.global_position = q0 + Vector3(t * 2.3, 0, 0)
				g.enemy.global_position = e0 + Vector3(t * 0.9, 0, 0)
				if int(t * FPS) % 10 == 0: g.sfx("step_soft_%02d" % (int(t * 3) % 4 + 1), -8.0))
		g.player.visible = false
		g.player.play("queue_idle"))
	await shot("cris_grab", func():
		g.player.visible = true
		g.player.global_position = H + Vector3(2.62, 0, 0.0)
		g.player.rotation.y = -PI / 2
		g.enemy.global_position = H + Vector3(2.0, 0, 0.0)
		g.enemy.rotation.y = PI / 2
		var cg := cam(46.0)
		cg.global_transform = Transform3D(Basis.looking_at(H + Vector3(2.3, 1.45, 0.0) - (H + Vector3(2.9, 1.0, -1.05)), Vector3.UP), H + Vector3(2.9, 1.0, -1.05))
		g.enemy.ap.play("grab", 0.05)
		g.player.play("grabbed", 0.05)
		g.scare(2)
		g.cris_say("please_sit_i_read_your_draft", g.enemy)
		for k in 3:
			await secs(0.4)
			g.sfx("hit_%02d" % (k + 1), 2.0, 0.8)
		await secs(0.6)
		cg.queue_free()
		c6.make_current())
	await shot("pen_stab", func():
		ProtoInventory.add("red_pen")
		ProtoInventory.equipped = "red_pen"
		g.player.global_position = H + Vector3(3.1, 0, 0.0)
		g.player.rotation.y = -PI / 2
		g.enemy.global_position = H + Vector3(2.05, 0, 0.0)
		g.enemy.rotation.y = PI / 2
		g.enemy.ap.play("possessed_shamble", 0.1)
		var cp := cam(44.0)
		cp.global_transform = Transform3D(Basis.looking_at(H + Vector3(2.6, 1.35, 0.0) - (H + Vector3(2.6, 1.25, -1.15)), Vector3.UP), H + Vector3(2.6, 1.25, -1.15))
		await secs(0.4)
		g.player.ap.play("stab", 0.05)
		g.sfx("attack_swing_01", 0.0)
		await secs(0.28)
		g.sfx("hit_02", 2.0, 0.8)
		g.sfx("alien_possess", -2.0, 1.4)
		g.cris_say("careful_son", g.enemy)
		g.enemy.ap.play("shoved", 0.05)
		g.create_tween().tween_property(g.enemy, "global_position", g.enemy.global_position + Vector3(-0.8, 0, 0), 0.3)
		g.shake(0.3)
		await secs(1.4)
		ProtoInventory.equipped = ""
		g.player.visible = false
		cp.queue_free()
		c6.make_current())
	g.enemy.global_position = H + Vector3(-10.6, 0, 0.2)
	g.enemy.ap.play("possessed_idle")

	# 10-11: the chemistry lab
	g.room = "lab"
	g.env.fog_density = 0.05
	var st: Node3D = g.stalker
	var stw: NpcTwitch = ProtoLook.skeleton(st).get_node("Twitch")
	var c10 := cam(48.0)
	await shot("lab_stare", func():
		await dolly(c10, L + Vector3(1.0, 1.65, -0.6), L + Vector3(1.2, 1.62, -1.5), L + Vector3(1.4, 1.55, -3.45), L + Vector3(1.4, 1.6, -3.45), 4.2,
			func(t):
				if t > 2.0 and stw.head_yaw_degrees < 1.0:
					g.sfx("neck_creak_04", -2.0, 0.7)
					g.create_tween().tween_property(stw, "head_yaw_degrees", 168.0, 0.8)
					stw.head_tilt_degrees = 18.0))
	await shot("lab_scare", func():
		var home := st.global_transform
		st.global_position = L + Vector3(-1.0, 0, 2.6)
		st.rotation.y = PI
		stw.head_yaw_degrees = 0.0
		stw.head_tilt_degrees = 8.0
		c10.fov = 42.0
		c10.global_transform = Transform3D(Basis.looking_at(Vector3(0, 0.02, 1)), L + Vector3(-1.0, 1.62, 1.95))
		g.scare(1)
		await secs(1.4)
		st.global_transform = home)
	stw.head_yaw_degrees = 0.0
	stw.head_tilt_degrees = 0.0

	# 12-16: the lecture hall in the dark
	var s: Dictionary = g.sets.lecture
	var seats: Array = s.seats.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1350
	seq.audience.clear()
	for i in 14:
		var seat: Vector3 = seats.pop_at(rng.randi_range(0, seats.size() - 1))
		var who: Array = ProtoSequences.AUDIENCE[i % ProtoSequences.AUDIENCE.size()]
		var m := spawn(who[0], who[1], seat, PI, "sit_idle", 0.3)
		twitch(m).strength = 0.15
		seq.audience.append(m)
	g.enter("lecture", s.start, PI)
	g.stop_ambience(0.1)
	g.player.visible = false
	var c12 := cam(60.0)
	var ir := OmniLight3D.new()                 # the camcorder's infrared lamp, on the camera (the player is hidden)
	ir.light_color = Color(0.85, 1.0, 0.85)
	ir.light_energy = 2.2
	ir.omni_range = 13.0
	ir.visible = false
	c12.add_child(ir)
	await shot("nv_on", func():
		await dolly(c12, C + Vector3(0.0, 5.0, 8.6), C + Vector3(0.0, 4.8, 7.6), C + Vector3(0, 1.2, -4.0), C + Vector3(0, 1.0, -4.5), 5.0,
			func(t):
				g.player.global_position = c12.global_position - Vector3(0, 1.6, 0)
				if t > 1.4 and not g.nv:
					g.set_nv(true)
					ir.visible = true))
	await shot("nv_heads", func():
		await dolly(c12, C + Vector3(0.0, 2.0, -2.5), C + Vector3(0.0, 2.6, 1.5), C + Vector3(-4.5, 1.2, -1.0), C + Vector3(-4.5, 1.8, 2.5), 4.5,
			func(t):
				g.player.global_position = c12.global_position - Vector3(0, 1.4, 0)
				seq.update_audience()))
	await shot("projector", func():
		var slide: Label3D = s.slide
		slide.text = "YOU LEFT\nTHE GROUP"
		slide.modulate = Color(1.0, 0.15, 0.1)
		(s.screen_light as OmniLight3D).light_energy = 1.4
		g.set_filter_param("tracking", 0.7)
		g.shake(0.6)
		await dolly(c12, C + Vector3(0.0, 1.8, -3.5), C + Vector3(0.0, 1.9, -4.6), C + Vector3(0, 4.0, -8.9), C + Vector3(0, 4.1, -8.9), 2.6)
		g.set_filter_param("tracking", 0.0))
	await shot("stand", func():
		for m in seq.audience:
			var to: Vector3 = Vector3(140, 1, -6) - m.global_position
			twitch(m).head_yaw_degrees = clampf(rad_to_deg(angle_difference(m.rotation.y, atan2(to.x, to.z))), -170.0, 170.0)
			twitch(m).strength = 0.7
		g.create_tween().tween_method(func(v: float):
			for m in seq.audience: ProtoLook.set_param(m, "possession", v), 0.3, 1.0, 0.8)
		for m in seq.audience:
			ProtoLook.anim(m).play("stand_up", 0.1)
		g.sfx("desk_slam", -2.0, 0.6)
		await dolly(c12, C + Vector3(5.5, 2.2, -7.8), C + Vector3(5.0, 2.0, -7.4), C + Vector3(-1.0, 2.0, 0.5), C + Vector3(-1.0, 2.2, 1.0), 3.2)
		for m in seq.audience:
			ProtoLook.anim(m).speed_scale = 0.0)
	await shot("strobe", func():
		var eye: Vector3 = C + Vector3(0.0, ProtoRooms.lecture_floor(6.5) + 1.6, 6.5)
		c12.global_transform = Transform3D(Basis.looking_at(C + Vector3(0, 1.2, -3.0) - eye, Vector3.UP), eye)
		g.player.global_position = eye - Vector3(0, 1.6, 0)
		var strobes: Array[OmniLight3D] = []
		for p in [Vector3(-4, 5.5, 0), Vector3(4, 5.5, 4), Vector3(0, 4.5, -6)]:
			strobes.append(g.kit.light(C + p, Color(1.0, 0.1, 0.05), 2.2, 14.0))
		for beat in 9:
			var dark := beat % 2 == 1
			for l in strobes: l.visible = not dark
			if dark:
				for m in seq.audience:
					var to: Vector3 = g.player.global_position - m.global_position
					to.y = 0.0
					if to.length() > 1.6:
						var p: Vector3 = m.global_position + to.normalized() * minf(1.1, to.length() - 1.5)
						p.y = C.y + ProtoRooms.lecture_floor(p.z - C.z)
						m.global_position = p
						m.rotation.y = atan2(to.x, to.z)
						twitch(m).head_yaw_degrees = 0.0
			await secs(0.45 if dark else 0.4)
		for l in strobes: l.queue_free())
	await shot("chase_ots", func():
		g.player.visible = true
		var z0 := -3.5
		g.player.global_position = C + Vector3(0.0, ProtoRooms.lecture_floor(z0), z0)
		g.player.rotation.y = 0.0
		g.player.play("run", 0.05)
		var strobes: Array[OmniLight3D] = []
		for p in [Vector3(-4, 5.5, 0), Vector3(4, 5.5, 4), Vector3(0, 4.5, -6)]:
			strobes.append(g.kit.light(C + p, Color(1.0, 0.1, 0.05), 2.2, 14.0))
		var cr := cam(58.0)
		var beat := 0
		var tt := 0.0
		while tt < 3.9:
			var z: float = z0 + tt * 2.2
			g.player.global_position = C + Vector3(0.0, ProtoRooms.lecture_floor(z), z)
			var eye := C + Vector3(0.35, ProtoRooms.lecture_floor(z + 2.6) + 1.9, z + 2.6)
			cr.global_transform = Transform3D(Basis.looking_at(g.player.global_position + Vector3(0, 1.0, -1.0) - eye, Vector3.UP), eye)
			if int(tt / 0.42) != beat:
				beat = int(tt / 0.42)
				var dark := beat % 2 == 1
				for l in strobes: l.visible = not dark
				if dark:
					for m in seq.audience:
						var to: Vector3 = g.player.global_position - m.global_position
						to.y = 0.0
						if to.length() > 1.4:
							var q: Vector3 = m.global_position + to.normalized() * minf(1.3, to.length() - 1.3)
							q.y = C.y + ProtoRooms.lecture_floor(q.z - C.z)
							m.global_position = q
							m.rotation.y = atan2(to.x, to.z)
			tt += 1.0 / FPS
			await get_tree().process_frame
		for l in strobes: l.queue_free()
		g.player.visible = false
		cr.queue_free())
	g.set_nv(false)
	clear_cast()
	seq.audience.clear()

	# 17: the stairwell
	var sw: Dictionary = g.sets.stairs
	g.room = "stairs"
	g.enter("stairs", sw.bottom, PI)
	g.stop_ambience(0.1)
	g.player.visible = false
	var guide := spawn("Mariana", "SM_Mariana", sw.top, 0.0, "queue_idle", 1.0)
	ProtoLook.anim(guide).speed_scale = 0.0
	(sw.cam as Camera3D).make_current()
	var top_light := OmniLight3D.new(); top_light.light_color = Color(0.5, 1.0, 0.6); top_light.light_energy = 1.6; top_light.omni_range = 3.0
	g.world.add_child(top_light); top_light.global_position = sw.top + Vector3(0.2, 1.4, 1.0)
	await shot("stairs", func():
		await secs(1.0)
		g.sfx("neck_creak_02", -2.0, 0.8)
		g.create_tween().tween_property(twitch(guide), "head_yaw_degrees", 170.0, 0.8)
		twitch(guide).strength = 0.8
		await secs(1.6))
	await shot("close_face", func():
		twitch(guide).head_yaw_degrees = 0.0
		twitch(guide).strength = 0.35
		guide.global_position = ProtoRooms.STAIRS + Vector3(0.6, 0, 2.0)
		var cf := cam(38.0)
		var head: Vector3 = guide.global_position + Vector3(0, 1.48, 0)
		await dolly(cf, head + Vector3(0.05, 0.02, 0.95), head + Vector3(0.0, 0.0, 0.6), head, head + Vector3(0, -0.02, 0), 3.5)
		cf.queue_free())
	clear_cast()

	# 18: the title background
	g.room = "atrium"
	g.enter("atrium", A + Vector3(0, 0, 1.5), 0.0)
	g.stop_ambience(0.1)
	g.hud.osd("")
	var fig := spawn("Mariana", "SM_Mariana", A + Vector3(-0.9, 0, -5.4), 0.15, "queue_idle", 1.0)
	ProtoLook.anim(fig).speed_scale = 0.0
	top_light.queue_free()
	var spot := SpotLight3D.new(); spot.light_color = Color(0.6, 0.8, 1.0); spot.light_energy = 7.0; spot.spot_range = 9.0; spot.spot_angle = 18.0
	g.world.add_child(spot); spot.global_transform = Transform3D(Basis.looking_at(Vector3(0, -1, 0.1), Vector3.FORWARD), A + Vector3(-0.9, 5.5, -5.2))
	var ct := cam(58.0)
	await shot("title_bg", func():
		await dolly(ct, A + Vector3(1.2, 1.25, 5.6), A + Vector3(1.0, 1.3, 4.4), A + Vector3(-1.6, 3.0, -6.0), A + Vector3(-1.4, 2.8, -6.0), 7.0))
	clear_cast()
	g.ui.black()
	await frames(5)
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"fps": FPS, "shots": log_rows}, "  "))
	f.close()
	print("[shot] wrote ", out_path)
	get_tree().quit()


func _day_dim() -> void:
	if seq._day:
		var t := g.create_tween()
		for l in seq._day.get_children():
			t.parallel().tween_property(l, "light_energy", 0.05, 1.8)
		g.env.ambient_light_energy = 0.3
