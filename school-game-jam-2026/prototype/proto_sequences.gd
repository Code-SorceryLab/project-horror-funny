class_name ProtoSequences
extends RefCounted
## The scripted parts of the prototype: studio logo sting, warning card, title screen and menu,
## the open-house intro, the door transition, the lab scare, the stairwell ending, and the
## hands-free attract run (--auto) that plays the whole slice for videos.

const MENU_ICONS := "res://assets/ui/menu_%s_64.png"
const TITLE := "OTU CLOSED HOUSE"
const LOGO := preload("res://assets/ui/otu_logo.png")

var g: Node                     # proto_game.gd
var _skip := false
var _intro_cast: Array[Node3D] = []
var _day: Node3D
var _title_layer: CanvasLayer
var _title_cam: Camera3D
var _title_t := 0.0
var _hand: Camera3D


func _init(game: Node) -> void:
	g = game


func tree() -> SceneTree:
	return g.get_tree()


func wait(s: float) -> void:
	if _skip:
		return
	await tree().create_timer(s).timeout


## Puts a cup model into a character's right hand (the cup is already a child of a RightHand BoneAttachment3D).
func cup_in_hand(cup: Node3D) -> void:
	var keeper := ProtoCupKeeper.new()
	var hand := cup.get_parent()
	hand.remove_child(cup)
	hand.add_child(keeper)
	keeper.add_child(cup)
	cup.position = Vector3(0, -0.06, 0)
	var n: Node = hand
	while n and not (n is Node3D and n.get_parent() == g.world):
		n = n.get_parent()
	keeper.body = n as Node3D
	keeper.rest_y = 1.0


func boot(from: String) -> void:
	g.ui.black()
	match from:
		"title":
			await title()
		"intro":
			await intro()
		"play":
			await start_play()
		_:
			await logo()
			await warning()
			await otu_sting()
			await title()


# ---------------- logo sting ----------------

func logo() -> void:
	var s: Dictionary = g.sets.logo
	(s.cam as Camera3D).make_current()
	var bars := _pillarbox()
	var emblem: Node3D = s.emblem
	var word: Label3D = s.word
	var sub: Label3D = s.sub
	var eyes: Label3D = s.eyes
	emblem.scale = Vector3.ONE * 0.01
	word.modulate.a = 0.0
	g.set_filter_param("tracking", 0.8)
	g.ui.fade(0.0, 0.25)
	g.sfx("logo_sting", -3.0)
	var t := 0.0
	var colours := [Color(0.3, 1.0, 0.5), Color(0.95, 0.7, 0.2), Color(0.6, 0.4, 1.0), Color(0.95, 0.95, 1.0)]
	var note := -1
	while true:
		await tree().process_frame
		t += g.get_process_delta_time()             # game time: matches the sound in recordings
		if t > 7.4:
			break
		(s.grid as Node3D).position.z = fmod(t * 3.0, 2.0)
		g.set_filter_param("tracking", 0.8 if t < 0.45 else (0.0 if t < 6.5 else 1.0))
		var grow := clampf((t - 0.2) / 1.6, 0.0, 1.0)
		emblem.scale = Vector3.ONE * maxf(ease(grow, 0.4), 0.01)
		emblem.rotation.y = (1.0 - grow) * TAU * 1.5 + sin(t * 1.3) * 0.12
		var k := int((t - 1.9) / 0.24)
		if t >= 1.9 and k < 12 and k != note:
			note = k
			word.modulate = colours[k % 4]
			(s.braces as Label3D).modulate = colours[(k + 2) % 4]
		if t > 1.9:
			word.position.z = -3.0 + minf((t - 1.9) * 1.6, 1.2)
			sub.position = word.position + Vector3(0, -0.47, 0.01)
		if t > 4.78 and note < 12:
			note = 12
			word.modulate = Color(0.95, 0.95, 1.0)
			g.shake(0.5)
		sub.modulate.a = clampf((t - 4.9) / 0.5, 0.0, 1.0)
		eyes.modulate.a = 1.0 if t > 5.7 and t < 6.4 and fmod(t, 0.2) < 0.15 else 0.0
		(s.cam as Camera3D).position.z = 3.0 - t * 0.12
		g.set_filter_param("fade_to_noise", clampf((t - 6.6) / 0.5, 0.0, 1.0))
	g.ui.black()
	g.set_filter_param("fade_to_noise", 0.0)
	g.set_filter_param("tracking", 0.0)
	bars.queue_free()
	await tree().create_timer(0.4).timeout


func _pillarbox() -> CanvasLayer:
	# the sting plays in 4:3, like an old tape
	var l := CanvasLayer.new()
	l.layer = 3
	g.add_child(l)
	var view: Vector2 = g.get_viewport().get_visible_rect().size
	var bar := maxf((view.x - view.y * 4.0 / 3.0) / 2.0, 0.0)
	for x in [0.0, view.x - bar]:
		var r := ColorRect.new()
		r.color = Color.BLACK
		r.position = Vector2(x, 0)
		r.size = Vector2(bar, view.y)
		l.add_child(r)
	return l


# ---------------- warning card ----------------

func warning() -> void:
	var l := CanvasLayer.new()
	l.layer = 15
	g.add_child(l)
	var lab := Label.new()
	lab.text = "WARNING\n\nThis game has flashing lights, loud sounds and jump scares.\n\nPlay with headphones, in the dark."
	lab.add_theme_font_override("font", ProtoKit.FONT)
	lab.add_theme_font_size_override("font_size", 40)
	lab.add_theme_color_override("font_color", Color(0.85, 0.82, 0.78))
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lab.set_anchors_preset(Control.PRESET_FULL_RECT)
	lab.modulate.a = 0.0
	l.add_child(lab)
	var t := g.create_tween()
	t.tween_property(lab, "modulate:a", 1.0, 0.6)
	t.tween_interval(3.0)
	t.tween_property(lab, "modulate:a", 0.0, 0.6)
	await t.finished
	l.queue_free()


## The game's own logo, after the warning: a hit, the tape tears, OTU CLOSED HOUSE, gone (3.4 s).
func otu_sting() -> void:
	var l := CanvasLayer.new()
	l.layer = 15
	g.add_child(l)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.add_child(bg)
	var img := TextureRect.new()
	img.texture = LOGO
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.set_anchors_preset(Control.PRESET_FULL_RECT)
	img.offset_left = 160; img.offset_right = -160; img.offset_top = 200; img.offset_bottom = -200
	img.modulate.a = 0.0
	l.add_child(img)
	await tree().create_timer(0.5).timeout
	g.sfx("sting_whoosh_hit", -2.0, 1.0, g.MUSIC)
	g.set_filter_param("tracking", 0.9)
	img.modulate.a = 1.0
	await tree().create_timer(0.25).timeout
	g.set_filter_param("tracking", 0.0)
	await tree().create_timer(2.1).timeout
	g.sfx("sting_tape_tear", -8.0, 1.0, g.MUSIC)
	g.create_tween().tween_method(func(v): g.set_filter_param("fade_to_noise", v), 0.0, 1.0, 0.4)
	await tree().create_timer(0.45).timeout
	img.modulate.a = 0.0
	g.set_filter_param("fade_to_noise", 0.0)
	await tree().create_timer(0.1).timeout
	l.queue_free()


# ---------------- title screen ----------------

func title() -> void:
	g.playing = false
	g.hud.osd("")
	g.room = "atrium"
	_title_cam = Camera3D.new()
	_title_cam.fov = 58.0
	g.world.add_child(_title_cam)
	_title_cam.make_current()
	g.player.visible = false
	var figure := ProtoLook.spawn("res://assets/characters/Mariana/SM_Mariana.fbx", g.world, Vector3(-0.9, 0, -5.4), 0.15, "queue_idle")
	ProtoLook.set_param(figure, "possession", 1.0)
	var ap := ProtoLook.anim(figure)
	if ap: ap.speed_scale = 0.0                                   # perfectly still
	g.music("mus_title", -4.0, 2.0)
	_title_layer = CanvasLayer.new()
	_title_layer.layer = 12
	g.add_child(_title_layer)
	var logo_img := TextureRect.new()
	logo_img.texture = LOGO
	logo_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo_img.position = Vector2(60, 100)
	logo_img.size = Vector2(900, 383)
	logo_img.name = "Logo"
	_title_layer.add_child(logo_img)
	var subtitle := _big_label("the open house is over. nobody left.", 34, Vector2(150, 495), Color(0.86, 0.72, 0.42))
	var keys := _big_label("F11  full screen", 22, Vector2(140, 970), Color(0.4, 0.4, 0.42))
	_title_layer.add_child(keys)
	_title_layer.add_child(subtitle)
	var menu := VBoxContainer.new()
	menu.position = Vector2(140, 580)
	menu.add_theme_constant_override("separation", 14)
	_title_layer.add_child(menu)
	var foot := _big_label("CODE & SORCERY LAB  -  GAME JAM 2026 PROTOTYPE", 22, Vector2(140, 1010), Color(0.45, 0.45, 0.47))
	_title_layer.add_child(foot)
	var choice := {"v": ""}
	var add := func(text: String, icon: String, id: String, enabled := true) -> Button:
		var b := Button.new()
		b.text = "  " + text
		b.icon = load(MENU_ICONS % icon)
		b.flat = true
		b.disabled = not enabled
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_override("font", ProtoKit.FONT)
		b.add_theme_font_size_override("font_size", 44)
		b.add_theme_color_override("font_color", Color(0.75, 0.72, 0.68))
		b.add_theme_color_override("font_focus_color", Color(1.0, 0.85, 0.5))
		b.add_theme_color_override("font_hover_color", Color(1.0, 0.85, 0.5))
		b.add_theme_color_override("font_disabled_color", Color(0.3, 0.3, 0.32))
		b.focus_entered.connect(func():
			g.sfx("menu_move", -12.0)
			g.sfx("blip_ghost_whisper", -16.0, randf_range(0.55, 0.75))   # something whispers along
			_idle = 0.0)
		b.pressed.connect(func(): choice.v = id)
		if id == "exit":
			b.focus_entered.connect(func(): if is_instance_valid(b): b.text = "  STAY")
			b.focus_exited.connect(func(): if is_instance_valid(b): b.text = "  EXIT")
		menu.add_child(b)
		return b
	var start_b: Button = add.call("NEW GAME", "start", "new")
	add.call("CONTINUE", "continue", "continue", g.has_save())
	var settings_b: Button = add.call("SETTINGS", "settings", "settings")
	add.call("EXIT", "exit", "exit")
	start_b.grab_focus()
	var face_cam := Camera3D.new()
	face_cam.fov = 40.0
	g.world.add_child(face_cam)
	var heart := AudioStreamPlayer.new()
	heart.stream = load("res://assets/sounds/sfx/heartbeat.wav")
	heart.volume_db = -22.0
	heart.finished.connect(heart.play)
	g.add_child(heart)
	heart.play()
	await g.ui.fade(0.0, 2.0)
	_title_t = 0.0
	_idle = 0.0
	var next_flash := 12.0
	while choice.v in ["", "settings"]:
		if not is_instance_valid(_title_layer) or _title_layer.is_queued_for_deletion():
			return                                   # the menu was taken down from outside (tests)
		if choice.v == "settings":
			choice.v = ""
			await g.open_options().closed
			_idle = 0.0
			settings_b.grab_focus()
		if g.options:
			await tree().process_frame
			continue
		_title_drift(figure)
		# a frame or two of her face, now and then, too short to be sure
		if _title_t > next_flash:
			next_flash = _title_t + randf_range(11.0, 17.0)
			await _subliminal(figure, face_cam)
		# leave the menu alone too long and she is right there
		_idle += g.get_process_delta_time()
		if not g.auto and _idle > 40.0:
			await _idle_scare(figure)
		await tree().process_frame
		if g.auto and _title_t > 6.0:
			start_b.grab_focus()
			await tree().create_timer(0.6).timeout
			choice.v = "new"
	g.sfx("menu_select", -6.0)
	match choice.v:
		"exit":
			tree().quit()
			return
		_:
			g.music("", -60.0, 1.5)
			heart.queue_free()
			await g.ui.fade(1.0, 1.5)
			face_cam.queue_free()
			_title_layer.queue_free()
			figure.queue_free()
			_title_cam.queue_free()
			g.set_filter_param("tracking", 0.0)
			if choice.v == "continue" and g.load_game():
				g.player.visible = true
				g.hud.osd("play")
				await g.ui.fade(0.0, 1.0)
				g.playing = true
				if g.auto: await autoplay()
			else:
				await intro()


var _idle := 0.0


func _subliminal(figure: Node3D, cam: Camera3D) -> void:
	var head: Vector3 = figure.global_position + Vector3(0, 1.5, 0)
	var fwd: Vector3 = figure.global_basis.z
	cam.global_transform = Transform3D(Basis.looking_at(-fwd, Vector3.UP), head + fwd * 0.55)
	ProtoLook.set_param(figure, "possession", 1.0)
	cam.make_current()
	_title_layer.visible = false
	g.sfx("blip_glitch", -10.0, 0.6)
	g.set_filter_param("tracking", 1.0)
	for k in 3: await tree().process_frame
	_title_cam.make_current()
	_title_layer.visible = true
	g.set_filter_param("tracking", 0.0)


func _idle_scare(figure: Node3D) -> void:
	_idle = 0.0
	var keep := figure.global_transform
	var eye := _title_cam.global_position
	var fwd := -_title_cam.global_basis.z
	figure.global_position = Vector3(eye.x, 0, eye.z) + Vector3(fwd.x, 0, fwd.z).normalized() * 1.1
	figure.look_at(Vector3(eye.x, 0, eye.z), Vector3.UP, true)
	_title_layer.visible = false
	g.scare(3, 0.0, figure)
	await tree().create_timer(1.1).timeout
	g.ui.black()
	await tree().create_timer(0.4).timeout
	figure.global_transform = keep
	g.set_filter_param("tracking", 0.0)
	_title_layer.visible = true
	await g.ui.fade(0.0, 1.2)


func _title_drift(figure: Node3D) -> void:
	_title_t += tree().root.get_process_delta_time()
	var t := _title_t
	# a slow push-in from the welcome desk toward the wood wall, the figure above stays still
	var pos := Vector3(1.2 + sin(t * 0.07) * 0.6, 1.25 + sin(t * 0.05) * 0.1, 5.6 - fmod(t * 0.04, 2.5))
	_title_cam.global_transform = Transform3D(Basis.looking_at(Vector3(-1.6, 3.0, -6.0) - pos, Vector3.UP), pos)
	# every few seconds the picture tears; when it settles, the figure stands one step closer
	var phase := fmod(t, 8.0)
	g.set_filter_param("tracking", 0.9 if phase > 7.6 else 0.0)
	var lg := _title_layer.get_node_or_null("Logo") if is_instance_valid(_title_layer) else null
	if lg:
		lg.position.x = 60.0 + (randf_range(-8.0, 8.0) if phase > 7.6 else 0.0)   # the logo tears with the tape
	if phase < 0.04 and t > 1.0:
		g.sfx("tension_sting", -16.0, 0.7)
		figure.position.z = -5.4 + (int(t / 8.0) % 4) * 1.3


func _big_label(text: String, size: int, pos: Vector2, color := Color(0.9, 0.88, 0.84)) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_override("font", ProtoKit.FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("shadow_offset_x", 3)
	l.add_theme_constant_override("shadow_offset_y", 3)
	return l


# ---------------- intro: the open-house tour ----------------

func intro() -> void:
	if "--stop-at-intro" in OS.get_cmdline_user_args():      # recording in parts
		tree().quit()
		return
	_skip = false
	g.player.visible = false                                   # the intro is seen through the player's camcorder
	var on_skip := func(): _skip = true
	g.ui.skip_requested.connect(on_skip)
	g.room = "atrium"
	ProtoInventory.clear()
	g.hud.show_bar(0.0)
	g.flags.clear()
	g.hud.osd("rec")
	_day_lights(true)
	g.music("", -60.0, 0.5)
	g.ambience("hz_atrium", -18.0)
	# the faculty's coffee break by the wood wall: a table with an urn, everyone with a cup
	var table := coffee_table()
	var cast := [["Mariana", "SM_Mariana", Vector3(0.6, 0, 0.5), 0.15, "present", false],
		["Ken", "SM_Ken", Vector3(-1.5, 0, -1.3), 0.7, "drink_coffee", true],
		["Cris", "SM_Cris", Vector3(1.9, 0, -1.4), -0.6, "drink_coffee", true],
		["Ali", "SM_Ali", Vector3(-0.6, 0, -1.6), 0.2, "drink_coffee", true],
		["Annie-Lee", "SM_Annie", Vector3(1.0, 0, -1.75), -0.25, "drink_coffee", true],
		["JP", "SM_JP", Vector3(-2.3, 0, -0.5), 1.1, "drink_coffee", true],
		["Usman", "SM_Usman", Vector3(2.8, 0, -0.4), -1.1, "drink_coffee", true]]
	_intro_cast.clear()
	var cups: Array[Node3D] = []
	for c in cast:
		var path := "res://assets/characters/%s/%s.fbx" % [c[0], c[1]]
		var m := ProtoLook.spawn(path, g.world, c[2], c[3], c[4])
		var ap := ProtoLook.anim(m)
		if c[5] and ap.has_animation("drink_coffee"):
			ap.seek(randf_range(0.0, 3.5), true)
			cups.append(_give_cup(m))
		elif c[5]:
			ap.play("talk_gesture")
		var tw := NpcTwitch.new()
		tw.name = "Twitch"
		ProtoLook.skeleton(m).add_child(tw)
		_intro_cast.append(m)
	var visitors := _visitors()
	_hand = Camera3D.new()
	_hand.fov = 58.0
	g.world.add_child(_hand)
	_hand.make_current()
	var hand_on := {"v": true}
	var base := {"v": Vector3(0.3, 1.6, 2.3)}
	var look := {"v": Vector3(0.4, 1.35, -1.0)}
	var sway := func():
		var t := 0.0
		while hand_on.v:
			t += g.get_process_delta_time()
			var p: Vector3 = base.v + Vector3(sin(t * 1.3) * 0.03 + sin(t * 3.1) * 0.008, sin(t * 2.1) * 0.02, 0)
			_hand.global_transform = Transform3D(Basis.looking_at(look.v - p, Vector3.UP), p)
			_hand.rotation.z = sin(t * 0.9) * 0.03
			await tree().process_frame
	sway.call()
	g.sfx("rec_beep", -8.0)
	await g.ui.fade(0.0, 1.2)
	await wait(0.6)
	var guide: Node3D = _intro_cast[0]
	if not _skip:
		g.voice("mariana_welcome")
		await g.ui.say("Mariana", "Okay, so this is the science atrium. Labs are upstairs, offices are on three.", "", g.auto)
	ProtoLook.anim(guide).play("talk_gesture", 0.3)
	if not _skip:
		g.voice("mariana_coffee")
		await g.ui.say("Mariana", "And these are some of our profs, on their coffee break. Say hi, guys.", "", g.auto)
	if not _skip:
		g.cris_say("servers_run_hot_i_turned_off_the_heat", null, -2.0)
		AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("Possessed"), 0, false)   # his own voice, for now
		AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("Possessed"), 1, false)
		await wait(3.6)
	if not _skip:
		g.voice("mariana_stay_group")
		await g.ui.say("Mariana", "Grab a coffee if you want. Just stay close, okay? People get lost in here.", "", g.auto)
	# the dread: the light goes grey, a hum comes up, and they start to drink at the same moment
	g.music("mus_explore", -10.0, 4.0)
	g.create_tween().tween_property(g.env, "ambient_light_energy", 0.45, 6.0)
	for l in _day.get_children():
		g.create_tween().tween_property(l, "light_energy", l.light_energy * 0.35, 6.0)
	await wait(1.5)
	for m in _intro_cast.slice(1):
		var ap := ProtoLook.anim(m)
		if ap.current_animation == "drink_coffee":
			ap.seek(0.6, true)                     # all in step now
	look.v = Vector3(0.2, 1.5, -1.6)
	g.create_tween().tween_method(func(v: Vector3): base.v = v, base.v, Vector3(0.25, 1.58, 1.3), 5.0)   # a slow push toward them
	if not _skip: await g.ui.say("You", "(None of them are talking.)", "whisper", g.auto)
	await wait(1.6)
	# they stop with the cups at their lips. Dead air. Then the cups fall.
	for m in _intro_cast.slice(1):
		ProtoLook.anim(m).speed_scale = 0.0
	ProtoLook.anim(guide).speed_scale = 0.0
	await g.hush(1.4)
	g.voice("chorus_break_over", null, -3.0, true)
	await wait(1.6)
	for cup in cups:
		var pos := cup.global_position
		var holder := cup.get_parent()
		holder.remove_child(cup)
		g.world.add_child(cup)
		cup.global_position = pos
		var t := g.create_tween().set_parallel()
		t.tween_property(cup, "global_position:y", 0.04, 0.42).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		t.tween_property(cup, "rotation", Vector3(randf_range(1.2, 1.7), randf() * TAU, randf_range(-0.4, 0.4)), 0.42)
	await tree().create_timer(0.42).timeout
	g.sfx("cups_shatter", 0.0)
	await wait(1.2)
	# every head snaps to the camera; the green floods in; Cris speaks with something else's voice
	for i in _intro_cast.size():
		var m := _intro_cast[i]
		var tw: NpcTwitch = ProtoLook.skeleton(m).get_node("Twitch")
		var to: Vector3 = _hand.global_position - m.global_position
		tw.head_yaw_degrees = clampf(rad_to_deg(angle_difference(m.rotation.y, atan2(to.x, to.z))), -175.0, 175.0)
		tw.head_tilt_degrees = randf_range(-25.0, 25.0)
		tw.strength = 0.9
	g.sfx("neck_creak_01", 2.0, 0.8); g.sfx("neck_creak_03", 0.0, 0.7); g.sfx("alien_possess", 0.0, 0.7)
	g.set_filter_param("tracking", 0.7)
	g.shake(0.5)
	for m in _intro_cast:
		ProtoLook.set_param(m, "possession", 1.0)
		ProtoLook.set_param(m, "jitter", 0.6)
	_day.visible = false
	g.env.ambient_light_energy = 0.12
	var red := OmniLight3D.new(); red.light_color = Color(1.0, 0.1, 0.05); red.light_energy = 1.4; red.omni_range = 9.0
	red.position = Vector3(0.4, 3.0, -0.5); g.world.add_child(red)
	await wait(0.5)
	g.set_filter_param("tracking", 0.0)
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("Possessed"), 0, true)
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("Possessed"), 1, true)
	g.cris_say("cris_is_resting_i_do_his_reviews_now", _intro_cast[2], 4.0)
	await wait(4.0)
	if not _skip:
		g.voice("chorus_stay", null, -6.0)
		g.voice("mariana_stay_slow", null, 0.0, true)
		await g.ui.say("Mariana", "Stay with the group.", "possessed", g.auto)
	# she is right there
	await g.hush(0.9)
	guide.global_position = _hand.global_position + (-_hand.global_basis.z) * 0.55 - Vector3(0, 1.5, 0)
	guide.look_at(Vector3(_hand.global_position.x, guide.global_position.y, _hand.global_position.z), Vector3.UP, true)
	var gt: NpcTwitch = ProtoLook.skeleton(guide).get_node("Twitch")
	gt.head_yaw_degrees = 0.0
	gt.head_tilt_degrees = 22.0
	hand_on.v = false
	look.v = guide.global_position + Vector3(0, 1.5, 0)
	_hand.global_transform = Transform3D(Basis.looking_at(look.v - _hand.global_position, Vector3.UP), _hand.global_position)
	g.scare(3)
	var drop := g.create_tween().set_parallel()
	drop.tween_property(_hand, "position", _hand.position + Vector3(0.2, -1.45, 0.3), 0.45).set_delay(0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	drop.tween_property(_hand, "rotation", Vector3(-0.3, 0.2, 1.35), 0.45).set_delay(0.35)
	await drop.finished
	g.sfx("desk_slam", 0.0, 1.3)
	g.set_filter_param("tracking", 1.0)
	g.create_tween().tween_method(func(v): g.set_filter_param("fade_to_noise", v), 0.0, 1.0, 1.0)
	await tree().create_timer(1.4).timeout
	g.sfx("sting_tape_tear", -2.0, 1.0, g.MUSIC)
	g.ui.black()
	g.set_filter_param("fade_to_noise", 0.0)
	g.set_filter_param("tracking", 0.0)
	g.ui.skip_requested.disconnect(on_skip)
	_skip = false
	for m in _intro_cast:
		m.queue_free()
	_intro_cast.clear()
	for v in visitors:
		v.queue_free()
	for c in cups:
		c.queue_free()
	table.queue_free()
	red.queue_free()
	_hand.queue_free()
	_day_lights(false)
	g.stop_ambience(0.5)
	g.music("", -60.0, 0.2)
	await tree().create_timer(1.6).timeout
	await g.ui.caption("11:58 PM", 2.6)
	if "--stop-after-intro" in OS.get_cmdline_user_args():   # recording in parts
		tree().quit()
		return
	await start_play()


## The coffee break table by the wood wall: a cloth, an urn and spare cups.
func coffee_table() -> Node3D:
	var table := Node3D.new()
	g.world.add_child(table)
	var top := MeshInstance3D.new(); var tm := BoxMesh.new(); tm.size = Vector3(1.8, 0.05, 0.7); top.mesh = tm
	top.material_override = g.kit.mat("cabinet", Color(0.9, 0.85, 0.8), 0.8); top.position = Vector3(0.2, 0.74, -2.2); table.add_child(top)
	var cloth := MeshInstance3D.new(); var cm := BoxMesh.new(); cm.size = Vector3(1.82, 0.7, 0.72); cloth.mesh = cm
	cloth.material_override = g.kit.mat("", Color(0.12, 0.22, 0.45)); cloth.position = Vector3(0.2, 0.37, -2.2); table.add_child(cloth)
	var urn := MeshInstance3D.new(); var um := CylinderMesh.new(); um.top_radius = 0.13; um.bottom_radius = 0.15; um.height = 0.45; um.radial_segments = 10; urn.mesh = um
	urn.material_override = g.kit.mat("metal"); urn.position = Vector3(-0.3, 0.99, -2.25); table.add_child(urn)
	for k in 5:
		var spare := ProtoItemModels.make("coffee_cup"); spare.position = Vector3(0.25 + k * 0.12, 0.765, -2.1 - (k % 2) * 0.12); table.add_child(spare)
	return table


## A coffee cup in the character's right hand (it stays upright and tips at the lips).
func _give_cup(m: Node3D) -> Node3D:
	var hand := BoneAttachment3D.new()
	hand.bone_name = "RightHand"
	ProtoLook.skeleton(m).add_child(hand)
	var cup := ProtoItemModels.make("coffee_cup")
	hand.add_child(cup)
	cup_in_hand(cup)
	return cup


func start_play() -> void:
	g.player.visible = true
	g.hud.osd("play")
	g.enter("atrium", Vector3(0.6, 0, 1.6), PI)
	g.player.play("queue_idle")
	await g.ui.fade(0.0, 1.6)
	await g.msg("Nobody is here. The cups are still on the floor.")
	await g.msg("Somebody taped CLOSED over the OPEN HOUSE banner. The front doors are chained.")
	g.playing = true
	if g.auto:
		await autoplay()


func _day_lights(on: bool) -> void:
	if on:
		_day = Node3D.new()
		g.world.add_child(_day)
		var sun := DirectionalLight3D.new()
		sun.light_color = Color(1.0, 0.72, 0.45)
		sun.light_energy = 0.9
		sun.rotation_degrees = Vector3(-20, 170, 0)
		_day.add_child(sun)
		for p in [Vector3(-3, 5.5, 0), Vector3(3, 5.5, 0), Vector3(0, 5.5, -4)]:
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.9, 0.75)
			l.light_energy = 1.4
			l.omni_range = 11.0
			l.position = p
			_day.add_child(l)
		g.env.ambient_light_energy = 1.1
		g.env.fog_density = 0.02
	else:
		if _day: _day.queue_free()
		_day = null
		g.env.ambient_light_energy = 0.55
		g.env.fog_density = 0.06


func _visitors() -> Array[Node3D]:
	# the backs of 3 other prospective students, close to the camera: simple dark shapes
	var out: Array[Node3D] = []
	var cols := [Color(0.12, 0.14, 0.2), Color(0.3, 0.12, 0.1), Color(0.15, 0.2, 0.15)]
	for i in 3:
		var n := Node3D.new()
		n.position = Vector3([-1.7, 2.0, -2.3][i], 0, [1.5, 1.2, 0.9][i])
		g.world.add_child(n)
		var body := MeshInstance3D.new()
		var cap := CapsuleMesh.new(); cap.radius = 0.24; cap.height = 1.5; cap.radial_segments = 8; cap.rings = 2
		body.mesh = cap; body.position.y = 0.78; body.material_override = g.kit.mat("", cols[i]); n.add_child(body)
		var head := MeshInstance3D.new()
		var sp := SphereMesh.new(); sp.radius = 0.12; sp.height = 0.26; sp.radial_segments = 8; sp.rings = 4
		head.mesh = sp; head.position.y = 1.65; head.material_override = g.kit.mat("", Color(0.08, 0.06, 0.05)); n.add_child(head)
		var bag := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(0.34, 0.42, 0.16)
		bag.mesh = bm; bag.position = Vector3(0, 1.1, 0.24); bag.material_override = g.kit.mat("", Color(0.1, 0.12, 0.28)); n.add_child(bag)
		out.append(n)
	return out


# ---------------- door transition ----------------

func door_transition() -> void:
	var s: Dictionary = g.sets.door
	var was_playing: bool = g.playing
	g.playing = false
	await g.ui.fade(1.0, 0.3)
	(s.hinge as Node3D).rotation.y = 0.0
	(s.cam as Camera3D).global_transform = s.start
	(s.cam as Camera3D).make_current()
	await g.ui.fade(0.0, 0.25)
	g.sfx("door_creak", -6.0)
	var t := g.create_tween().set_parallel()
	t.tween_property(s.hinge, "rotation:y", -1.75, 1.5).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	t.tween_property(s.cam, "position", (s.start as Transform3D).origin + Vector3(0, -0.05, -1.3), 1.7).set_ease(Tween.EASE_IN)
	for k in 3:
		g.sfx("step_soft_%02d" % (k + 1), -14.0)
		await tree().create_timer(0.5).timeout
	await g.ui.fade(1.0, 0.3)
	g.playing = was_playing


# ---------------- the lab scare ----------------

## approach: the player walked right up to JP at the fume hood (he asks you closer, then turns);
## else the player took the H200 card from the bench and he is suddenly behind them.
func lab_scare(approach := false) -> void:
	if g.flags.has("scare_done"):
		return
	g.flags["scare_done"] = true
	var lights: Array = g.world.find_children("*", "Light3D", true, false).filter(func(l): return l.get_meta("room", "") == "lab")
	g.player.locked = true
	if approach:
		g.busy = true
		g.voice("jp_closer", g.stalker)
		if g.subtitles:
			g.hud.subtitle("JP", "Closer. I need to check your goggles.", 2.6)
		await tree().create_timer(2.8).timeout
	else:
		await tree().create_timer(0.8).timeout
	g.sfx("puzzle_lock_click", -4.0, 0.6)
	for l: Light3D in lights:
		l.visible = false
	g.env.ambient_light_energy = 0.03
	g.player.stress = minf(g.player.stress + 30.0, 100.0)
	await g.hush(1.6)
	var st: Node3D = g.stalker
	var home := st.global_transform
	if approach:
		var front: Vector3 = g.player.global_position + g.player.global_basis.z * 0.6
		st.global_position = Vector3(front.x, 0, front.z)
		st.rotation.y = g.player.rotation.y + PI      # he has turned round, all at once
	else:
		var behind: Vector3 = g.player.global_position - g.player.global_basis.z * 0.75
		st.global_position = Vector3(behind.x, 0, behind.z)
		st.rotation.y = g.player.rotation.y
		g.player.rotation.y += PI                      # the player turns round
	var tw: NpcTwitch = ProtoLook.skeleton(st).get_node("Twitch")
	tw.head_yaw_degrees = 0.0
	g.room = "lab_scare"                           # stops the head tracking for a moment
	var close := Camera3D.new()
	close.fov = 50.0
	g.world.add_child(close)
	var eye: Vector3 = g.player.global_position + Vector3(0, 1.55, 0) - g.player.global_basis.z * -0.15
	close.global_transform = Transform3D(Basis.looking_at(st.global_position + Vector3(0, 1.6, 0) - eye, Vector3.UP), eye)
	close.make_current()
	for l: Light3D in lights:
		l.visible = true
	g.env.ambient_light_energy = 0.55
	g.scare(1, 0.0, st)
	g.set_filter_param("tracking", 0.8)
	await tree().create_timer(0.5).timeout
	g.set_filter_param("tracking", 0.0)
	g.voice("jp_goggles", st, 2.0, true)
	await g.ui.say("JP", "Goggles. On. Now.", "possessed", g.auto)
	for l: Light3D in lights:
		l.visible = false
	await tree().create_timer(0.7).timeout
	st.global_transform = home
	for l: Light3D in lights:
		l.visible = true
	close.queue_free()
	g.room = "lab"
	var c: Camera3D = g.cam_for(g.player.global_position)
	if c: c.make_current()
	g.player.locked = false
	await g.msg("He is back at the fume hood, facing the wall.")
	if approach:
		await tree().process_frame
		g.busy = false
		g.player.locked = false


# ---------------- ending ----------------

func ending() -> void:
	g.playing = false
	print("[proto] ending, hp %d" % g.player.hp)
	await door_transition()
	var s: Dictionary = g.sets.stairs
	g.room = "stairs"
	g.hud.set_prompt("")
	g.stop_ambience(1.0)
	g.player.global_position = s.bottom
	g.player.rotation.y = PI
	(s.cam as Camera3D).make_current()
	var guide := ProtoLook.spawn("res://assets/characters/Mariana/SM_Mariana.fbx", g.world, s.top, 0.0, "queue_idle")
	ProtoLook.set_param(guide, "possession", 1.0)
	ProtoLook.anim(guide).speed_scale = 0.0
	var tw := NpcTwitch.new()
	ProtoLook.skeleton(guide).add_child(tw)
	await g.ui.fade(0.0, 0.8)
	g.player.play("walk")
	var up := g.create_tween()
	up.tween_property(g.player, "global_position", s.bottom + Vector3(0.05, 0, -0.55), 1.4)
	await up.finished
	g.player.play("queue_idle")
	await tree().create_timer(0.8).timeout
	g.sfx("neck_creak_02", -4.0, 0.8)
	g.create_tween().tween_property(tw, "head_yaw_degrees", 170.0, 0.9)
	tw.strength = 0.8
	await tree().create_timer(1.2).timeout
	g.voice("mariana_you_left", null, 0.0, true)
	await g.ui.say("Mariana", "You left the group.", "possessed", g.auto)
	await g.hush(1.1)
	guide.global_position = g.player.global_position + Vector3(0, 0, -0.55)
	guide.rotation.y = 0.0
	tw.head_yaw_degrees = 0.0
	var close := Camera3D.new()
	g.world.add_child(close)
	close.global_transform = Transform3D(Basis.looking_at(Vector3(0, 0.05, -1), Vector3.UP), guide.global_position + Vector3(0, 1.5, 0.6))
	close.make_current()
	g.scare(2)
	await tree().create_timer(0.6).timeout
	g.ui.black()
	g.set_filter_param("tracking", 0.0)
	guide.queue_free()
	close.queue_free()
	await tree().create_timer(1.2).timeout
	await lecture_intro()


# ---------------- level 2: the lecture hall in the dark ----------------

var audience: Array[Node3D] = []
var chasing := false
const AUDIENCE := [["Ken", "SM_Ken"], ["Ali", "SM_Ali"], ["Annie-Lee", "SM_Annie"], ["JP", "SM_JP"], ["Usman", "SM_Usman"],
	["Mariana", "SM_Mariana"], ["Cris", "SM_Cris"]]


func lecture_intro() -> void:
	var s: Dictionary = g.sets.lecture
	# a full house, seated, facing the stage; pale, not yet glowing (they only show in night vision)
	var seats: Array = s.seats.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1350
	audience.clear()
	for i in 14:
		var seat: Vector3 = seats.pop_at(rng.randi_range(0, seats.size() - 1))
		var who: Array = AUDIENCE[i % AUDIENCE.size()]
		var m := ProtoLook.spawn("res://assets/characters/%s/%s.fbx" % who, g.world, seat, PI, "sit_idle")
		ProtoLook.set_param(m, "possession", 0.3)
		var tw := NpcTwitch.new()
		tw.name = "Twitch"
		tw.strength = 0.15
		ProtoLook.skeleton(m).add_child(tw)
		audience.append(m)
	g.enter("lecture", s.start, PI)
	g.battery = maxf(g.battery, 40.0)            # never arrive in the dark hall with a dead camera
	g.player.visible = true
	g.hud.osd("play")
	await g.ui.caption("SCI 1350  -  12:13 AM", 2.6)
	await g.ui.fade(0.0, 1.2)
	await g.msg("You wake up in the back row of SCI 1350. The door behind you is locked.")
	await g.msg("It is pitch dark. Press N for night vision. The battery is low.")
	g.hud.toast("Find the podium.")
	g.playing = true
	g.busy = false
	g.player.locked = false


## Each frame (from the game): the audience's heads follow you, as long as they have not stood up.
func update_audience() -> void:
	if g.room != "lecture" or chasing:
		return
	# they notice you only when you are loud: running, or the camcorder's lamp on (horror-video research)
	var loud: bool = g.nv or g.player.velocity.length() > 1.5
	for m in audience:
		var tw: NpcTwitch = ProtoLook.skeleton(m).get_node("Twitch")
		var to: Vector3 = g.player.global_position - m.global_position
		var near := to.length() < 7.5 and loud
		var ang := rad_to_deg(angle_difference(m.rotation.y, atan2(to.x, to.z))) if near else 0.0
		tw.head_yaw_degrees = lerpf(tw.head_yaw_degrees, clampf(ang, -160.0, 160.0), 0.04)


func lecture_reveal() -> void:
	var s: Dictionary = g.sets.lecture
	g.player.locked = true
	ProtoInventory.remove("usb_stick")
	g.sfx("puzzle_lock_click", -6.0)
	await g.msg("You plug in the USB stick. The projector wakes up.")
	var slide: Label3D = s.slide
	var light: OmniLight3D = s.screen_light
	g.create_tween().tween_property(light, "light_energy", 1.4, 0.6)
	for step in [["OPEN HOUSE 2026\nWELCOME, FUTURE STUDENTS", 2.2, Color(0.85, 0.95, 1.0), "rec_beep"],
			["FINAL_final_\nv3_REAL.pptx", 1.4, Color(0.85, 0.95, 1.0), "menu_move"],
			["PLEASE STAY\nWITH THE GROUP", 1.8, Color(0.5, 1.0, 0.55), "tension_sting"],
			["YOU LEFT\nTHE GROUP", 1.2, Color(1.0, 0.15, 0.1), "alien_scream"]]:
		slide.text = step[0]
		slide.modulate = step[2]
		g.sfx(step[3], -4.0)
		if step[3] == "alien_scream":
			g.set_filter_param("tracking", 0.9)
			g.shake(0.8)
		await tree().create_timer(step[1]).timeout
	# every head snaps round, the green comes up, and they stand
	for m in audience:
		var tw: NpcTwitch = ProtoLook.skeleton(m).get_node("Twitch")
		var to: Vector3 = g.player.global_position - m.global_position
		tw.head_yaw_degrees = clampf(rad_to_deg(angle_difference(m.rotation.y, atan2(to.x, to.z))), -170.0, 170.0)
		tw.strength = 0.7
	g.sfx("neck_creak_03", 0.0, 0.7)
	g.create_tween().tween_method(func(v: float):
		for m in audience: ProtoLook.set_param(m, "possession", v), 0.3, 1.0, 1.0)
	await tree().create_timer(0.8).timeout
	for m in audience:
		ProtoLook.anim(m).play("stand_up", 0.1)
	g.sfx("desk_slam", -2.0, 0.6)
	await tree().create_timer(1.7).timeout
	for m in audience:
		ProtoLook.anim(m).speed_scale = 0.0
	g.set_filter_param("tracking", 0.0)
	g.flags["lecture_open"] = true
	g.sfx3d("puzzle_unlock", s.start + Vector3(0, 1.0, 0.6), 4.0)
	await g.msg("Something unlocks at the top of the hall. RUN.")
	g.player.locked = false
	_chase()


## The chase: red strobes; in every dark beat the whole room steps closer.
func _chase() -> void:
	chasing = true
	var s: Dictionary = g.sets.lecture
	var strobes: Array[OmniLight3D] = []
	for p in [Vector3(-4, 5.5, 0), Vector3(4, 5.5, 4), Vector3(0, 4.5, -6)]:
		strobes.append(g.kit.light(ProtoRooms.LECTURE + p, Color(1.0, 0.1, 0.05), 2.2, 14.0))
	g.music("mus_chase", 0.0, 0.3)
	g.stop_ambience(0.5)
	var beat := 0
	while chasing and g.player.hp > 0:
		var dark := beat % 2 == 1
		for l in strobes: l.visible = not dark
		if dark:
			for m in audience:
				var to: Vector3 = g.player.global_position - m.global_position
				to.y = 0.0
				var d := to.length()
				if d > 0.9:
					var step := minf(0.75, d - 0.85)
					var p: Vector3 = m.global_position + to.normalized() * step
					p.y = ProtoRooms.LECTURE.y + ProtoRooms.lecture_floor(p.z - ProtoRooms.LECTURE.z)
					m.global_position = p
					m.rotation.y = atan2(to.x, to.z)
		else:
			for m in audience:
				if m.global_position.distance_to(g.player.global_position) < 1.0 and not g.player.locked:
					g.flinch()
					g.player.damage(30)
					var back: Vector3 = (m.global_position - g.player.global_position).normalized() * 2.5
					m.global_position += Vector3(back.x, 0, back.z)
					break
		beat += 1
		await tree().create_timer(0.55 if dark else 0.4).timeout
	for l in strobes: l.queue_free()


func final_ending() -> void:
	chasing = false
	g.playing = false
	g.set_nv(false)
	g.sfx("door_creak", -4.0)
	g.music("", -60.0, 0.4)
	await door_transition()
	g.ui.black()
	g.hud.osd("")
	g.music("mus_title", -6.0, 3.0)
	await tree().create_timer(1.0).timeout
	await g.ui.caption("END OF THE PROTOTYPE", 3.0)
	await credits()
	if g.auto:
		tree().quit()
	else:
		tree().reload_current_scene()


func credits() -> void:
	var lines := ["%s\na Code & Sorcery Lab game jam project" % TITLE,
		"Design\nSaffron   Anushka", "Programming\nCharon   Matt", "Assets\nAl Shifan   Kevin Chua",
		"QA\nSebastian", "Documentation\nDan", "Emotional support\nAnnie", "Pays the pizza\nCristiano",
		"Your application status:\nUNDER REVIEW"]
	for l in lines:
		await g.ui.caption(l, 2.4 if not l.begins_with("Your") else 3.5)


# ---------------- hands-free attract run ----------------

class Pilot:
	var target := Vector3.INF
	var run := false
	var face_only := false

	func axes(p: ProtoPlayer) -> Vector3:
		if target == Vector3.INF:
			return Vector3.ZERO
		var to := target - p.global_position
		to.y = 0.0
		var diff := angle_difference(p.rotation.y, atan2(to.x, to.z))
		if face_only:
			if absf(diff) < 0.08:
				target = Vector3.INF
				return Vector3.ZERO
			return Vector3(0, clampf(diff * 3.0, -1.0, 1.0), 0)
		if to.length() < 0.25:
			target = Vector3.INF
			return Vector3.ZERO
		return Vector3(1.0 if absf(diff) < 0.4 else 0.0, clampf(diff * 2.5, -1.0, 1.0), 1.0 if run else 0.0)


var pilot: Pilot


func _go(points: Array, run := false) -> void:
	for p: Vector3 in points:
		pilot.target = p
		pilot.run = run
		pilot.face_only = false
		while pilot.target != Vector3.INF:
			await tree().physics_frame


func _face(p: Vector3) -> void:
	pilot.target = p
	pilot.face_only = true
	while pilot.target != Vector3.INF:
		await tree().physics_frame


func _use() -> void:
	await tree().create_timer(0.3).timeout
	g._current = g._closest()
	g.interact()
	await tree().physics_frame
	while g.busy:
		await tree().physics_frame
	while g.player.locked:
		await tree().physics_frame


func autoplay() -> void:
	if "--from-lecture" in OS.get_cmdline_user_args():                # recording in parts: start at the lecture hall
		pilot = Pilot.new()
		g.player.driver = pilot
		ProtoInventory.add("usb_stick")
		g.busy = true
		await lecture_intro()
		await lecture_route()
		return
	pilot = Pilot.new()
	g.player.driver = pilot
	var A := ProtoRooms.ATRIUM
	var H := ProtoRooms.HALL
	var L := ProtoRooms.LAB
	await wait(0.6)
	# the welcome desk: the red pen, the status screen (examine and equip), the sign-in sheet (save)
	await _go([A + Vector3(-1.5, 0, 2.6), A + Vector3(-2.9, 0, 3.25)])
	await _face(A + Vector3(-2.9, 0, 4.2))
	await _use()
	await status_show("red_pen", "EQUIP")
	await _go([A + Vector3(-3.6, 0, 3.0), A + Vector3(-4.2, 0, 3.25)])
	await _face(A + Vector3(-4.2, 0, 4.2))
	await _use()
	# the coffee on the cafe table, the green trail by the office door
	await _go([A + Vector3(-5.6, 0, 3.0), A + Vector3(-7.2, 0, 3.0)])
	await _face(A + Vector3(-7.2, 0, 3.85))
	await _use()
	await _go([A + Vector3(-7.1, 0, 0.6), A + Vector3(-7.1, 0, -0.9)])
	await _use()
	await _go([A + Vector3(-8.0, 0, -1.0)])
	await _use()                                                       # to the office hallway
	await wait(0.5)
	await _go([H + Vector3(11.2, 0, -0.3)])
	await _face(H + Vector3(11.6, 0, -0.95))
	await _use()                                                       # the paper bin
	await _go([H + Vector3(6.0, 0, 0.0), H + Vector3(3.6, 0, 0.15)])
	await _face(H + Vector3(3.9, 0, 1.3))
	await _use()                                                       # Cris's archive terminal: the puzzle, the Lab Key
	await _go([H + Vector3(-0.8, 0, -0.35)])
	await _face(H + Vector3(-0.8, 0, -1.0))
	await _use()                                                       # the cookie tin: he wakes
	await _face(H + Vector3(-8.0, 0, 0.0))
	# let him come; he grabs once, then the red pen
	while g.enemy.state != ProtoEnemy.State.GRAB:
		await tree().physics_frame
	while g.player.locked:
		await tree().physics_frame
	await wait(0.3)
	g.use_slot(ProtoInventory.slot_of("cookie_tin"))
	while g.enemy.global_position.distance_to(g.player.global_position) > 1.15 or g.enemy.state != ProtoEnemy.State.CHASE:
		var to: Vector3 = g.enemy.global_position
		pilot.target = to
		pilot.face_only = true
		await tree().physics_frame
	pilot.target = Vector3.INF
	await _face(g.enemy.global_position)
	g.attack()
	await wait(1.2)
	await _go([H + Vector3(6.0, 0, 0.0), H + Vector3(12.0, 0, 0.0)], true)
	await _use()                                                       # back to the atrium
	await _go([A + Vector3(-4.0, 0, -1.0), A + Vector3(8.0, 0, -1.0)])
	await _use()                                                       # the lab door: the key
	await wait(0.5)
	# the lab: the energy drink, the access card (the scare), the first aid spray
	await _go([L + Vector3(-4.5, 0, 1.7), L + Vector3(-2.6, 0, 1.7)])
	await _face(L + Vector3(-2.6, 0, 0.6))
	await _use()
	g.use_slot(ProtoInventory.slot_of("energy_drink"))
	await _go([L + Vector3(0.0, 0, 1.7), L + Vector3(0.0, 0, -0.7), L + Vector3(2.5, 0, -0.65)])
	await _face(L + Vector3(2.5, 0, 0.0))
	await _use()                                                       # the card, and the scare
	await _go([L + Vector3(4.2, 0, -0.65), L + Vector3(4.6, 0, 2.2)])
	await _face(L + Vector3(5.6, 0, 2.2))
	await _use()
	await status_show("h200_access_card", "")
	await _go([L + Vector3(4.2, 0, -0.65), L + Vector3(0.0, 0, -0.7), L + Vector3(-4.4, 0, -0.7), L + Vector3(-5.0, 0, 1.6), L + Vector3(-5.0, 0, 2.55)])
	await _face(L + Vector3(-5.0, 0, 3.3))
	await _use()                                                       # the USB stick
	await _go([L + Vector3(-5.1, 0, 1.0), L + Vector3(-5.1, 0, -1.0)], true)
	await _use()                                                       # back to the atrium
	await _go([A + Vector3(7.6, 0, -4.4), A + Vector3(6.3, 0, -5.9)])
	await _use()                                                       # the card reader: the stairwell, then the lecture hall
	await lecture_route()


func lecture_route() -> void:
	var C := ProtoRooms.LECTURE
	await wait(0.8)
	g.set_nv(true)
	await wait(1.0)
	await _go([C + Vector3(0, 0, 5.5), C + Vector3(0, 0, 0.0)])
	await wait(0.8)                                                    # the heads turn as you pass
	await _go([C + Vector3(0, 0, -4.8), C + Vector3(1.0, 0, -6.0), C + Vector3(1.8, 0, -6.3)])
	await _face(C + Vector3(1.8, 0, -7.4))
	await _use()                                                       # the USB stick in the podium laptop
	await _go([C + Vector3(0.6, 0, -4.8), C + Vector3(0, 0, 0.0), C + Vector3(0, 0, 7.9)], true)
	await _use()                                                       # the door at the top: the end


func status_show(id: String, then: String) -> void:
	await g.status.auto_show(id, then)
