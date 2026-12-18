extends Node
## RE1-style 3D prototype of the game jam design: fixed cameras with hard cuts, tank controls,
## a PS1/VHS look, the 10 design-document items with a status screen and a 1-0 hotbar,
## the Code & Sorcery Lab logo sting, a title screen, the open-house intro and a short slice
## (atrium, office hallway, chemistry lab, stairwell).
##
## Command line (after --): --auto  hands-free attract run (for videos), --from=title|intro|play,
## --test  build only (for the headless test).

const SFX := "res://assets/sounds/sfx/"
const MUSIC := "res://assets/sounds/music/"
const VOICE := "res://cutscenes/possessed_cris/voice/"
## Cris's recorded lines (his cloned voice) and their subtitles.
const CRIS_LINES := {
	"where_is_everyone": "Where is everyone.",
	"what_happened_and_why_so_late": "What happened. And why so late.",
	"your_draft_was_due_friday": "Your draft was due Friday.",
	"only_for_people_who_finish_on_time": "Only for people who finish on time.",
	"its_paper_season_no_time": "It's paper season. No time.",
	"please_sit_i_read_your_draft": "Please sit. I read your draft.",
	"now_i_do_everything": "Now I do everything.",
	"careful_son": "Careful, son.",
	"cris_let_me_do_his_reviews_to_save_time": "Cris let me do his reviews. To save time.",
	"cris_is_resting_i_do_his_reviews_now": "Cris is resting. I do his reviews now.",
	"too_much_bullet_pointy_maybe_improve_that": "Too much bullet pointy. Maybe improve that.",
	"i_bring_you_some_cookies": "I bring you some cookies.",
	"servers_run_hot_i_turned_off_the_heat": "Servers run hot. I turned off the heat.",
	"its_sunday": "It's Sunday.",
}
const AMB := "res://assets/sounds/ambience/"
const SAVE_PATH := "user://proto_save.json"
const SETTINGS_PATH := "user://proto_settings.cfg"
const VIRTUAL := Vector2i(640, 360)
const WINDOW_SIZES := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]

var world: Node3D
var vp: SubViewport
var kit: ProtoKit
var sets: Dictionary
var ui: CutsceneUI
var hud: ProtoHud
var status: ProtoStatus
var seq: ProtoSequences
var player: ProtoPlayer
var enemy: ProtoEnemy
var stalker: Node3D                 # the professor at the fume hood
var post: ShaderMaterial
var env: Environment
var auto := false
var testing := false
var busy := false
var playing := false               # true while the player has the game (not in menus or cutscenes)
var room := ""
var flags := {}                    # events that happened: "got_<item>", "cris_stunned", "lab_open", "scare_done"
var filter_mode := "vhs"           # vhs, mono, clean
var fullscreen := false
var window_size := Vector2i(1280, 720)
var vol := {"master": 0.9, "music": 0.8, "sfx": 0.9, "voice": 1.0}   # SETTINGS, 0..1 each
var brightness := 0.5
var subtitles := true
var flashes := true                 # SETTINGS: off = no white or red flashes in the scares
var controls := "modern"           # modern: move where you press, from the camera; tank: the classic controls
var options: ProtoOptions          # the SETTINGS screen while it is open
var _alarm: AudioStreamPlayer        # the chase alarm, while Cris chases you in your room
var _blink_lights := {}              # light -> was it on, for the blinking during a chase
var _blink_t := 0.0
var cam_lock := false                # a scare's close-up holds the shot: the room cameras wait
var face_scares := 0                 # hard cuts to a face in play: at most 3 (video research), then the scare has no cut
var _build_t := 0.0                  # the build-up director: time into the current build
var _build_len := 0.0                # when this build pops (random, under 45 s)
var _build_cues: Array = []          # cue times still to come in this build
var tut_step := -1                  # the tutorial card on screen (-1: none yet, 99: done)
var _tut_from := Vector3.ZERO
var _tut_t := 0.0
var _clock := 0.0
var _current: Dictionary = {}
var _amb: AudioStreamPlayer
var _amb_name := ""
var _heart: AudioStreamPlayer
var _static: AudioStreamPlayer
var _shake := 0.0
var _heart_t := 0.0
var _breath: AudioStreamPlayer
var _music: AudioStreamPlayer
var _music_name := ""
var _voice: AudioStreamPlayer
var nv := false                    # the camcorder's night vision ([N])
var trust_cris := 50               # 0..100 (shown as 1-10 on the status screen); the design doc's trust meter
var puzzle: ProtoDraftPuzzle
var battery := 40.0                # percent; night vision drains it


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	auto = "--auto" in args
	testing = testing or "--test" in args or OS.get_environment("PROTO_TEST") == "1"
	_inputs()
	_buses()
	_load_settings()
	_build_view()
	_build_world()
	ui = CutsceneUI.new()
	add_child(ui)
	ui.menu_move = load(SFX + "menu_move.wav")
	ui.menu_select = load(SFX + "menu_select.wav")
	ui.blips = {"": load(SFX + "blip_voice_prof.wav"), "possessed": load(SFX + "blip_voice_alien.wav"),
		"possessed_alt": load(SFX + "blip_glitch.wav"), "whisper": load(SFX + "blip_ghost_whisper.wav"), "uneasy": load(SFX + "blip_voice_student.wav")}
	hud = ProtoHud.new()
	hud.game = self
	add_child(hud)
	status = ProtoStatus.new()
	status.game = self
	add_child(status)
	seq = ProtoSequences.new(self)
	puzzle = ProtoDraftPuzzle.new()
	puzzle.game = self
	add_child(puzzle)
	_build_overlay()
	apply_filter(filter_mode)
	apply_options()
	if testing:
		return
	var from := "logo"
	for a in args:
		if a.begins_with("--from="):
			from = a.get_slice("=", 1)
	if auto:
		ui.set_process_unhandled_input(false)   # hands-free runs ignore stray key presses
	seq.boot(from)


func _exit_tree() -> void:
	# for recordings: if the window stopped drawing (covered), drawn < processed and the video lost frames
	print("[proto] frames processed %d, drawn %d" % [Engine.get_process_frames(), Engine.get_frames_drawn()])


# ---------------- view, post-process, world ----------------

func _build_view() -> void:
	# the 3D world renders at a third of 1080p and is scaled up with nearest filtering
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.stretch_shrink = 3
	svc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(svc)
	vp = SubViewport.new()
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	vp.positional_shadow_atlas_size = 0
	svc.add_child(vp)
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post = ShaderMaterial.new()
	post.shader = load("res://prototype/shaders/vhs_post.gdshader")
	rect.material = post
	layer.add_child(rect)


func _build_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://prototype/shaders/vhs_overlay.gdshader")
	rect.material = m
	layer.add_child(rect)


func _build_world() -> void:
	world = Node3D.new()
	vp.add_child(world)
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.14, 0.18, 0.22)
	env.ambient_light_energy = 0.32
	env.fog_enabled = true
	env.fog_light_color = Color(0.015, 0.02, 0.03)
	env.fog_density = 0.06
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.05
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	kit = ProtoKit.new(world)
	sets = ProtoRooms.build_all(kit)
	player = ProtoPlayer.new()
	player.game = self
	world.add_child(player)
	player.died.connect(_on_died)
	player.global_position = ProtoRooms.ATRIUM + Vector3(0, 0, 1.5)
	enemy = ProtoEnemy.new()
	enemy.game = self
	enemy.player = player
	world.add_child(enemy)
	enemy.global_position = ProtoRooms.HALL + Vector3(-10.6, 0, 0.2)
	enemy.rotation.y = -PI / 2
	enemy.stunned_first.connect(_on_cris_stunned)
	stalker = ProtoLook.spawn("res://assets/characters/JP/SM_JP.fbx", world, sets.lab.stalker_spot, PI, "queue_idle")
	ProtoLook.set_param(stalker, "possession", 1.0)
	ProtoLook.set_param(stalker, "jitter", 0.2)
	var tw := NpcTwitch.new()
	tw.name = "Twitch"
	tw.strength = 0.25
	ProtoLook.skeleton(stalker).add_child(tw)
	_heart = _loop_player(SFX + "heartbeat.wav")
	_static = _loop_player(SFX + "tape_static.wav")
	_breath = _loop_player(SFX + "player_breath.wav")
	_voice = AudioStreamPlayer.new()
	_voice.bus = "Possessed"
	add_child(_voice)


func _loop_player(path: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = load(path)
	p.volume_db = -80.0
	add_child(p)
	p.finished.connect(p.play)
	return p


func set_filter_param(param: String, value: Variant) -> void:
	post.set_shader_parameter(param, value)


func apply_filter(mode: String) -> void:
	filter_mode = mode
	var vhs := mode != "clean"
	post.set_shader_parameter("bleed", 1.2 if vhs else 0.0)
	post.set_shader_parameter("wobble", 0.6 if vhs else 0.0)
	post.set_shader_parameter("grain", 0.06 if vhs else 0.0)
	post.set_shader_parameter("scanlines", 0.18 if vhs else 0.0)
	post.set_shader_parameter("dither", 1.0 if vhs else 0.0)
	post.set_shader_parameter("color_levels", 24.0 if vhs else 255.0)
	post.set_shader_parameter("mono", mode == "mono")


## SETTINGS: from the title menu, or Esc in the game (the game pauses under it).
func open_options() -> ProtoOptions:
	if options:
		return options
	options = ProtoOptions.new()
	options.game = self
	var was_paused := get_tree().paused
	get_tree().paused = true
	add_child(options)
	options.closed.connect(func():
		options = null
		get_tree().paused = was_paused)
	return options


func get_option(key: String) -> float:
	return brightness if key == "brightness" else float(vol.get(key, 1.0))


func set_option(key: String, v: float) -> void:
	if key == "brightness":
		brightness = v
	else:
		vol[key] = v
	apply_options()


func apply_options() -> void:
	for pair in [["Master", "master"], ["Score", "music"], ["SFX", "sfx"], ["Voice", "voice"]]:
		var i := AudioServer.get_bus_index(pair[0])
		if i >= 0:
			AudioServer.set_bus_volume_db(i, linear_to_db(maxf(vol[pair[1]], 0.001)))
	if post:
		post.set_shader_parameter("darkness", 0.18 + (0.5 - brightness) * 0.7)   # 0.5 is the intended picture


func clock() -> float:
	return _clock


## Full screen (F11 or Alt+Enter, or the title menu). The game draws at a third of the screen size
## and the overlays are anchored, so any resolution and aspect ratio works.
func set_fullscreen(on: bool) -> void:
	fullscreen = on
	if testing:
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
	if not on:
		set_window_size(window_size)
	save_settings()


func set_window_size(size: Vector2i) -> void:
	window_size = size
	if testing or fullscreen:
		return
	var screen := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	var s := Vector2i(mini(size.x, screen.size.x), mini(size.y, screen.size.y))
	DisplayServer.window_set_size(s)
	DisplayServer.window_set_position(screen.position + (screen.size - s) / 2)
	save_settings()


func _process(_delta: float) -> void:
	# keep the VHS pass's pixel grid equal to the low-res view, whatever the window's shape
	var v := Vector2(vp.size)
	if post.get_shader_parameter("virtual_res") != v and v.x > 0:
		post.set_shader_parameter("virtual_res", v)


## The camcorder's night vision: a green picture and an infrared lamp; it drains the battery.
func set_nv(on: bool) -> void:
	if on and battery <= 0.0:
		sfx("wrong_buzz", -10.0)
		return
	if on == nv:
		return
	nv = on
	flags["used_nv"] = true
	sfx("nv_on" if on else "nv_off", -8.0)
	player.ir_light.visible = on
	create_tween().tween_method(func(v): post.set_shader_parameter("nightvision", v), 0.0 if on else 1.0, 1.0 if on else 0.0, 0.35)


# ---------------- frame ----------------

func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	_clock += delta
	for l: Light3D in kit.flickers:
		var base: float = l.get_meta("base")
		l.light_energy = randf_range(0.0, base * 0.3) if randf() < 0.05 else lerpf(l.light_energy, base, 0.2)
	if _shake > 0.0:
		_shake = maxf(_shake - delta, 0.0)
		var cs := vp.get_camera_3d()
		if cs:
			cs.h_offset = randf_range(-0.04, 0.04) * _shake * 3.0 if _shake > 0.0 else 0.0
			cs.v_offset = randf_range(-0.04, 0.04) * _shake * 3.0 if _shake > 0.0 else 0.0
	if not playing:
		return
	var c := cam_for(player.global_position)
	var cur := vp.get_camera_3d()
	if c and c != cur and not cam_lock and not _cam_holds(cur, player.global_position):
		c.make_current()                       # a hard cut, as in the fixed-camera games
	_current = _closest()
	hud.set_prompt(("[E]  " + _current.prompt) if not _current.is_empty() and not busy and not player.locked else "")
	_update_stress(delta)
	_update_tutorial(delta)
	_update_chase_fx(delta)
	_update_build(delta)
	_update_stalker()
	_scare_triggers()
	seq.update_audience()


func _update_stress(delta: float) -> void:
	var danger := 0.0
	if room == "hall" and enemy.state in [ProtoEnemy.State.CHASE, ProtoEnemy.State.GRAB]:
		danger = clampf(1.0 - player.global_position.distance_to(enemy.global_position) / 7.0, 0.0, 1.0)
	player.stress = clampf(player.stress + (danger * 14.0 - (3.0 if danger == 0.0 else 0.0)) * delta, 0.0, 100.0)
	var s := player.stress / 100.0
	post.set_shader_parameter("stress", s)
	post.set_shader_parameter("tracking", maxf(danger * 0.9, 0.0))   # the tape crackles as he gets close
	_static.volume_db = linear_to_db(maxf(danger * 0.35, 0.0001))
	_heart.volume_db = linear_to_db(maxf((s - 0.35) * 1.2, 0.0001))
	_heart.pitch_scale = 1.0 + s * 0.5
	_breath.volume_db = linear_to_db(maxf((s - 0.5) * 1.4, 0.0001))
	if nv:
		battery = maxf(battery - delta / 3.0, 0.0)
		if battery <= 0.0:
			set_nv(false)
			hud.toast("BATTERY EMPTY")


## JP stands somewhere else in the lab: by the eyewash, or in the corner, his back to you.
func _move_stalker() -> void:
	var L := ProtoRooms.LAB
	var spots := [[sets.lab.stalker_spot, PI], [L + Vector3(-4.9, 0, 1.0), -PI / 2], [L + Vector3(5.2, 0, -3.8), PI * 0.75]]
	var s: Array = spots.pick_random()
	stalker.global_position = s[0]
	stalker.rotation.y = s[1]


func _update_stalker() -> void:
	# the possessed professor in the lab keeps his head turned to the player
	if room != "lab" or stalker == null:
		return
	var tw: NpcTwitch = ProtoLook.skeleton(stalker).get_node("Twitch")
	var to := player.global_position - stalker.global_position
	var ang := rad_to_deg(angle_difference(stalker.rotation.y, atan2(to.x, to.z)))
	tw.head_yaw_degrees = lerpf(tw.head_yaw_degrees, clampf(ang, -170.0, 170.0), 0.05)
	tw.head_tilt_degrees = 18.0 if absf(ang) > 100.0 else 0.0


## A chase: the alarm sounds and the room's lights blink with it (video research: screech plus blinking lights).
func _update_chase_fx(delta: float) -> void:
	var on: bool = enemy.state == ProtoEnemy.State.CHASE and enemy.room == room and room in ["atrium", "hall", "lab"]
	if on:
		if _alarm == null:
			_alarm = AudioStreamPlayer.new()
			_alarm.stream = load(SFX + "alarm_chase.wav")
			_alarm.bus = "SFX"
			_alarm.volume_db = -15.0
			_alarm.finished.connect(_alarm.play)
			add_child(_alarm)
			_alarm.play()
			for l: Light3D in world.find_children("*", "Light3D", true, false):
				if l.get_meta("room", "") == room:
					_blink_lights[l] = l.visible
		_blink_t += delta
		var lit := fmod(_blink_t, 0.5) < 0.25
		for l: Light3D in _blink_lights:
			if is_instance_valid(l):
				l.visible = _blink_lights[l] and lit
	elif _alarm:
		_alarm.queue_free()
		_alarm = null
		for l: Light3D in _blink_lights:
			if is_instance_valid(l):
				l.visible = _blink_lights[l]
		_blink_lights.clear()


## Fake-outs (horror-video research): the same dead air as before a scare, then nothing, or a far sound.
## So silence itself becomes a threat, and the real scares cannot be timed.
## The build-up director (video 1: "the build-up is the scare"): a quiet stretch, then 3 or 4 cues that grow
## (a light dies, far footsteps, tape static, a handle rattles) at random times, then the pop within 45 s:
## dead air and nothing, or a figure at the edge of the shot for a moment. The player cannot time it.
func _update_build(delta: float) -> void:
	if auto or busy or room not in ["atrium", "hall", "lab"] or enemy.state == ProtoEnemy.State.CHASE:
		return
	if _build_len <= 0.0:
		_build_len = randf_range(28.0, 45.0)
		_build_t = -randf_range(15.0, 35.0)            # a quiet stretch first
		_build_cues = [0.0]
		for k in randi_range(2, 3):
			_build_cues.append(randf_range(4.0, _build_len - 3.0))
		_build_cues.sort()
	_build_t += delta
	while not _build_cues.is_empty() and _build_t >= _build_cues[0]:
		_build_cues.pop_front()
		_cue(3 - _build_cues.size())
	if _build_t >= _build_len:
		_build_len = 0.0
		if randf() < 0.45:
			_apparition()
		else:
			_fake_out()


## One build-up cue, stronger as the build goes on (0: weakest).
func _cue(level: int) -> void:
	match clampi(level, 0, 3):
		0:
			var ls: Array = world.find_children("*", "OmniLight3D", true, false).filter(func(l): return l.get_meta("room", "") == room and l.visible)
			if not ls.is_empty():
				var l: Light3D = ls.pick_random()
				l.visible = false
				get_tree().create_timer(randf_range(0.4, 0.9)).timeout.connect(func(): if is_instance_valid(l): l.visible = true)
				sfx3d("fluoro_hum", l.global_position, -8.0)
		1:
			var far := player.global_position + Vector3(randf_range(-7, 7), 0.2, randf_range(-7, 7))
			for k in 3:
				get_tree().create_timer(k * 0.55).timeout.connect(func(): sfx3d("step_tile_%02d" % (k + 1), far, -4.0))
		2:
			post.set_shader_parameter("fade_to_noise", 0.25)
			sfx("tape_static", -16.0)
			get_tree().create_timer(0.3).timeout.connect(func(): post.set_shader_parameter("fade_to_noise", 0.0))
		3:
			sfx3d("door_rattle", player.global_position + Vector3(randf_range(-4, 4), 1.0, randf_range(-4, 4)), -2.0)
			player.stress = minf(player.stress + 8.0, 100.0)


## The pop with no face: one of them stands at the far edge of the shot, facing you, then is gone.
func _apparition() -> void:
	var cam := vp.get_camera_3d()
	var zone: Dictionary = {}
	for z in kit.zones:
		if z.cam == cam:
			zone = z
	if cam == null or zone.is_empty():
		_fake_out()
		return
	var box: AABB = zone.box
	var best := Vector3.INF
	var bd := 0.0
	for cx in [0.15, 0.85]:
		for cz in [0.15, 0.85]:
			var p := Vector3(box.position.x + box.size.x * cx, 0, box.position.z + box.size.z * cz)
			var d := p.distance_to(player.global_position)
			if d > bd and d > 3.0 and cam.is_position_in_frustum(p + Vector3(0, 1.2, 0)):
				best = p
				bd = d
	if best == Vector3.INF:
		_fake_out()
		return
	await hush(randf_range(1.0, 1.5))
	var who: Array = [["Usman", "SM_Usman"], ["Ken", "SM_Ken"], ["Ali", "SM_Ali"], ["Annie-Lee", "SM_Annie"]].pick_random()
	var m := ProtoLook.spawn("res://assets/characters/%s/%s.fbx" % who, world, best, 0.0, "queue_idle")
	m.look_at(Vector3(player.global_position.x, 0, player.global_position.z), Vector3.UP, true)
	ProtoLook.set_param(m, "possession", 1.0)
	ProtoLook.anim(m).speed_scale = 0.0
	sfx("tension_sting", -4.0, 0.8)
	player.stress = minf(player.stress + 20.0, 100.0)
	print("[proto] apparition f%d" % Engine.get_process_frames())
	await get_tree().create_timer(0.7).timeout
	post.set_shader_parameter("tracking", 0.8)
	await get_tree().create_timer(0.12).timeout
	m.queue_free()
	post.set_shader_parameter("tracking", 0.0)
	var i := AudioServer.get_bus_index("Music")
	create_tween().tween_method(func(v): AudioServer.set_bus_volume_db(i, v), AudioServer.get_bus_volume_db(i), 0.0, 3.0)


func _fake_out() -> void:
	await hush(randf_range(1.4, 2.4))
	if randf() < 0.6:
		var far := player.global_position + Vector3(randf_range(-6, 6), 1.2, randf_range(-6, 6))
		sfx3d(["knock_02", "door_rattle", "neck_creak_02"].pick_random(), far, -6.0)
	var i := AudioServer.get_bus_index("Music")
	create_tween().tween_method(func(v): AudioServer.set_bus_volume_db(i, v), AudioServer.get_bus_volume_db(i), 0.0, 3.0)


## The tutorial, in the safe first minutes: one card at a time, each gone once you have done it.
const TUTORIAL := [
	["MOVE", "Arrow keys or W A S D walk.  Hold Shift to run."],
	["PICK UP", "Things you can take shine. Walk up to one and press E."],
	["YOUR ITEMS", "Tab opens your items: use, examine or drop them.  Keys 1 to 0 use a slot at once."],
	["NIGHT VISION", "N turns the camcorder's night vision on and off. It uses battery."],
	["SETTINGS", "Esc opens SETTINGS: volume, brightness, controls.  Now find a way out."],
]


func _update_tutorial(delta: float) -> void:
	if tut_step >= TUTORIAL.size() or auto or flags.has("tutorial_done"):
		return
	if tut_step < 0:
		_tut_next(0)
		return
	_tut_t += delta
	var done := false
	match tut_step:
		0: done = player.global_position.distance_to(_tut_from) > 2.5
		1: done = flags.keys().any(func(f): return str(f).begins_with("got_"))
		2: done = flags.has("opened_status")
		3: done = flags.has("used_nv")
		4: done = _tut_t > 7.0 or options != null
	if done:
		sfx("puzzle_snap_correct", -12.0, 1.3)
		_tut_next(tut_step + 1)


func _tut_next(k: int) -> void:
	tut_step = k
	_tut_t = 0.0
	_tut_from = player.global_position
	if k >= TUTORIAL.size():
		flags["tutorial_done"] = true
		hud.set_hint("")
		return
	var line: String = TUTORIAL[k][1]
	if k == 0 and controls == "tank":
		line = "Up / W walks forward.  Left and right turn.  Shift runs.  Back + Shift turns round."
	hud.set_hint(TUTORIAL[k][0], line)


func _scare_triggers() -> void:
	var p := player.global_position
	# the lab: JP at the fume hood, back to you. He warns you once; walk right up and he turns.
	if room == "lab" and stalker and not flags.has("scare_done") and not busy and not player.locked:
		var d := Vector2(p.x - stalker.global_position.x, p.z - stalker.global_position.z).length()
		if d < 3.5 and not flags.has("jp_warned"):
			flags["jp_warned"] = true
			voice("jp_no_running", stalker, -4.0)
			if subtitles:
				hud.subtitle("JP", "No running in the lab.", 2.2)
		if d < 1.25:
			seq.lab_scare(true)
	# the atrium: someone stands outside the chained glass doors; come close and he is gone
	if room == "atrium" and p.z > 3.6 and sets.atrium.watcher.visible:
		sets.atrium.watcher.visible = false
		sfx("tension_sting", -14.0, 0.8)
	# the hallway: passing Ken's office, three hard knocks from inside, the handle shakes, a light dies
	if room == "hall" and p.x < ProtoRooms.HALL.x + 9.2 and not flags.has("knocked"):
		flags["knocked"] = true
		sfx3d("knock_01", ProtoRooms.HALL + Vector3(8.0, 1.3, 1.2), 4.0)
		player.stress = minf(player.stress + 18.0, 100.0)
		get_tree().create_timer(1.3).timeout.connect(func(): sfx3d("door_rattle", ProtoRooms.HALL + Vector3(8.0, 1.0, 1.2), 2.0))
		get_tree().create_timer(2.6).timeout.connect(func(): sfx3d("knock_03", ProtoRooms.HALL + Vector3(8.0, 1.3, 1.2), 6.0))
		for l: Light3D in world.find_children("*", "OmniLight3D", true, false):
			if l.get_meta("room", "") == "hall" and absf(l.global_position.x - (ProtoRooms.HALL.x + 7.5)) < 0.6:
				l.visible = false                      # the light outside his door dies


func _tv_scare() -> void:
	flags["tv_scare"] = true
	await get_tree().create_timer(1.2).timeout
	sfx("tape_static", -4.0)
	sfx("tension_sting", -8.0)
	sets.atrium.tv_text.visible = true
	shake(0.3)
	await get_tree().create_timer(3.0).timeout
	sets.atrium.tv_text.visible = false


## A one-shot that sounds from a place in the world (heard from the player).
func sfx3d(sound: String, pos: Vector3, volume_db := 0.0) -> void:
	var p := AudioStreamPlayer3D.new()
	p.bus = "SFX"
	p.stream = load(SFX + sound + ".wav")
	p.volume_db = volume_db
	p.unit_size = 3.0
	world.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()


func shake(seconds: float) -> void:
	_shake = maxf(_shake, seconds)


func flash() -> void:
	if flashes:
		ui.flash(Color(0.75, 0.0, 0.0), 0.35)


func cam_for(pos: Vector3) -> Camera3D:
	for z in kit.zones:
		if z.room == room and (z.box as AABB).has_point(pos + Vector3(0, 1.0, 0)):
			return z.cam
	return null


## The current camera keeps the shot while the player is still in its zone (plus 0.4 m), so standing on
## the line between two zones does not cut back and forth.
func _cam_holds(cam: Camera3D, pos: Vector3) -> bool:
	for z in kit.zones:
		if z.cam == cam and z.room == room and (z.box as AABB).grow(0.4).has_point(pos + Vector3(0, 1.0, 0)):
			return true
	return false


func _closest() -> Dictionary:
	var best: Dictionary = {}
	var bd := INF
	for it in kit.interactables:
		if it.room != room:
			continue
		var d := Vector2(player.global_position.x - it.pos.x, player.global_position.z - it.pos.z).length()
		if d < it.radius and d < bd:
			best = it
			bd = d
	return best


# ---------------- input ----------------

func _input(event: InputEvent) -> void:
	# before the menus and text boxes see it: Alt+Enter must not also press a focused button or advance text
	if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_F11 or (event.physical_keycode == KEY_ENTER and event.alt_pressed)):
		set_fullscreen(not fullscreen)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton:
		seq._idle = 0.0
	if auto or not playing:
		return
	if event.is_action_pressed("ui_cancel") and not busy and not player.locked and not status.visible:
		open_options()
	elif event.is_action_pressed("status"):
		status.toggle()
	elif status.visible:
		return
	elif event.is_action_pressed("interact"):
		interact()
	elif event.is_action_pressed("attack"):
		attack()
	elif event.is_action_pressed("nightvision"):
		set_nv(not nv)
	else:
		for k in 10:
			if event.is_action_pressed("slot_%d" % k):
				use_slot(k)


func _inputs() -> void:
	var keys := {"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN], "turn_left": [KEY_A, KEY_LEFT],
		"turn_right": [KEY_D, KEY_RIGHT], "run": [KEY_SHIFT], "interact": [KEY_E, KEY_SPACE, KEY_ENTER],
		"status": [KEY_TAB, KEY_I], "attack": [KEY_F], "nightvision": [KEY_N]}
	for k in 10:
		keys["slot_%d" % k] = [KEY_1 + k if k < 9 else KEY_0]
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
	var accept := InputEventKey.new()                      # E also advances text and picks menu items
	accept.physical_keycode = KEY_E
	InputMap.action_add_event("ui_accept", accept)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("attack", click)


# ---------------- actions ----------------

func interact() -> void:
	if busy or player.locked or _current.is_empty():
		return
	var it := _current
	if it.get("room", "") != room:          # a stale pick from before a teleport (the stairwell ending)
		return
	print("[proto] %.1fs f%d %s %s" % [_clock, Engine.get_process_frames(), it.kind, it.get("dest", it.get("id", it.get("prompt", "")))])
	busy = true
	player.locked = true
	match it.kind:
		"door": await _use_door(it)
		"item": await _pick_up(it)
		"puzzle": await _do_puzzle()
		"podium":
			if not ProtoInventory.has("usb_stick"):
				for line in it.lines:
					await msg(line)
			else:
				await seq.lecture_reveal()
		"look":
			if it.get("save", false):
				await _sign_sheet()
			else:
				if it.has("sound"):
					sfx(it.sound, -6.0)
				for line in it.lines:
					await msg(line)
	await get_tree().process_frame     # the key that closed the last line must not reopen it
	busy = false
	if playing:
		player.locked = false


func _use_door(it: Dictionary) -> void:
	if it.get("final", false):
		if flags.has("lecture_open"):
			await seq.final_ending()
		else:
			sfx("door_rattle", -4.0)
			for line in it.locked_text:
				await msg(line)
		return
	var need: String = it.get("needs", "")
	if need != "" and not flags.has("open_" + need):
		if not ProtoInventory.has(need):
			sfx("puzzle_lock_click", -6.0)
			for line in it.locked_text:
				await msg(line)
			return
		sfx("puzzle_unlock", -4.0)
		flags["open_" + need] = true
		if it.get("end", false):
			await msg("You swipe the H200 Access Card. The reader turns green.")
			await seq.ending()
			return
		await msg(it.get("unlock_text", "It opens."))
		if need == "lab_key":
			ProtoInventory.remove("lab_key")
			hud.toast("The Lab Key was used and discarded.")
	elif it.get("end", false):
		await seq.ending()
		return
	await seq.door_transition()
	enter(it.dest, it.to, it.face)
	await ui.fade(0.0, 0.4)


func enter(room_id: String, pos: Vector3, face: float) -> void:
	room = room_id
	_current = {}
	if room_id == "lab" and stalker and not flags.has("scare_done"):
		if flags.has("lab_visited") and randf() < 0.67:
			_move_stalker()                    # he is not always where you left him
		flags["lab_visited"] = true                           # the last room's door must not fire again in the new room
	player.global_position = pos
	player.rotation.y = face
	player.velocity = Vector3.ZERO
	player.footstep = "step_soft" if room_id == "hall" else "step_tile"
	var c := cam_for(pos)
	if c:
		c.make_current()
	env.fog_density = {"atrium": 0.05, "hall": 0.1, "lab": 0.08, "lecture": 0.06}.get(room_id, 0.08)
	env.ambient_light_energy = 0.04 if room_id == "lecture" else 0.32
	(sets.atrium.moon as Light3D).visible = room_id != "lecture"     # a directional light reaches every room
	if room_id in ["atrium", "hall", "lab"] and not (room_id == "hall" and enemy.state == ProtoEnemy.State.CHASE):
		music("mus_explore", -5.0)
	elif room_id == "lecture":
		music("mus_dark", -3.0)
	match room_id:
		"atrium": ambience("hz_atrium", -16.0)
		"hall": ambience("hz_combat_hallway" if enemy.state != ProtoEnemy.State.DORMANT else "hz_office_hallway", -13.0)
		"lab": ambience("hz_chem_lab", -15.0)
		"lecture": ambience("hz_lecture_hall", -14.0)
	hud.set_place({"atrium": "SCIENCE ATRIUM\nGround floor. The front doors are chained.",
		"hall": "OFFICE HALLWAY\nLevel 3. Faculty offices. The lights hum.",
		"lab": "SCI 3620\nChemistry lab. Goggles at all times.",
		"lecture": "SCI 1350\nLecture hall. 300 seats. All of them taken."}.get(room_id, ""))
	if room_id == "atrium" and flags.has("got_lab_key") and not flags.has("tv_scare"):
		_tv_scare()


func _pick_up(it: Dictionary) -> void:
	if ProtoInventory.count() >= ProtoInventory.SIZE:
		await msg("Your hands are full. (10 items)")
		return
	# step close and face the item, so the reach in the pickup clip lands on it
	var away := Vector3(player.global_position.x - it.pos.x, 0, player.global_position.z - it.pos.z).normalized()
	var t := create_tween().set_parallel()
	t.tween_property(player, "rotation:y", player.rotation.y + angle_difference(player.rotation.y, atan2(-away.x, -away.z)), 0.2)
	await t.finished
	player.play("pickup", 0.15)
	await get_tree().create_timer(0.7).timeout
	(it.node as Node3D).visible = false
	sfx("puzzle_pick_up", -6.0)
	ProtoInventory.add(it.id)
	if it.has("charges"):                 # a dropped item keeps what was left in it
		ProtoInventory.slots[ProtoInventory.slot_of(it.id)].charges = it.charges
	flags["got_" + it.id] = true
	kit.interactables.erase(it)
	await get_tree().create_timer(0.6).timeout
	player.play("queue_idle")
	var item := ProtoInventory.item(it.id)
	hud.show_pickup(item)
	await msg("You picked up the %s." % item.display_name)
	hud.hide_pickup()
	match it.id:
		"cookie_tin":
			if enemy.state == ProtoEnemy.State.DORMANT:
				await get_tree().create_timer(0.4).timeout
				sfx("desk_slam", -8.0, 0.7)
				await msg("At the end of the hall, something turns around.")
				enemy.wake()
		"red_pen":
			if not it.get("dropped", false):
				await msg("Open the status screen ([Tab]) to equip it. Then [F] or left click stabs.")
		"h200_access_card":
			if it.get("scare", false):
				await seq.lab_scare()


func _do_puzzle() -> void:
	if puzzle.solved:
		await msg("The archive is open and empty. A sticky note: 'Good job. As usual.'")
		return
	await msg("The archive terminal by Cris's office. A paper draft waits for review.")
	if auto:
		puzzle.auto_play()
	else:
		puzzle.open()
	var result: String = await puzzle.closed
	print("[proto] puzzle ", result)
	match result:
		"solved":
			flags["puzzle_solved"] = true
			trust_cris = mini(trust_cris + 15, 100)
			sfx("puzzle_unlock", -4.0)
			await msg("The archive drawer slides open.")
			ProtoInventory.add("lab_key")
			flags["got_lab_key"] = true
			hud.show_pickup(ProtoInventory.item("lab_key"))
			await msg("Inside: the Lab Key, and a note. 'I bring you some cookies. You earned it.'")
			hud.hide_pickup()
		"deadline":
			sfx("alien_scream", -4.0, 0.7)
			await msg("DEADLINE MISSED. The terminal goes black.")
			await msg("At the end of the hall, he has turned round.")
			enemy.wake()


func _sign_sheet() -> void:
	await msg("OPEN HOUSE SIGN-IN SHEET. Every name on it is crossed out.")
	if not ProtoInventory.has("red_pen") and not ProtoInventory.has("paper_draft"):
		await msg("You need a pen to sign it.")
		return
	var options := ["Sign your name (save)", "Leave it"]
	var pick := 0
	if auto:
		await ui.show_choices_auto(options, 0)
	else:
		pick = await ui.choose(options)
	if pick == 0:
		save_game()
		sfx("realize_shing", -8.0)
		await msg("You sign your name. Progress saved.")


func attack() -> void:
	if busy or player.locked or ProtoInventory.equipped != "red_pen":
		return
	sfx("attack_swing_%02d" % (randi() % 3 + 1), -6.0)
	player.stab()
	await get_tree().create_timer(0.25).timeout
	if room == "hall" and enemy.hit_by_pen():
		shake(0.25)


func use_slot(k: int) -> void:
	if busy or player.locked:
		return
	var s: Dictionary = ProtoInventory.slots[k]
	if s.is_empty():
		return
	var item: ProtoItem = s.item
	var left := ProtoInventory.cooldown_left(_clock)
	if left > 0.0:
		sfx("wrong_buzz", -10.0)
		hud.toast("Wait %.1f s." % left)
		return
	if _use_special(k, item):
		status.refresh()
		return
	match item.kind:
		ProtoItem.Kind.HEAL:
			if player.hp >= 100 and player.stress < 5.0:
				hud.toast("You do not need it now.")
				return
			player.hp = mini(player.hp + item.heal, 100)
			player.stress = maxf(player.stress - item.stress_relief, 0.0)
			sfx("ability_ready", -6.0)
			ProtoInventory.consume(k, _clock)
			hud.toast(item.use_text)
		ProtoItem.Kind.BOOST:
			player.boost_until = _clock + 10.0
			player.stress = maxf(player.stress - item.stress_relief, 0.0)
			sfx("ability_ready", -6.0, 1.3)
			ProtoInventory.consume(k, _clock)
			hud.toast(item.use_text)
		ProtoItem.Kind.WEAPON:
			ProtoInventory.equipped = "" if ProtoInventory.equipped == item.id else item.id
			ProtoInventory.consume(k, _clock, false)
			hud.toast(item.use_text if ProtoInventory.equipped == item.id else "You put the red pen away.")
		ProtoItem.Kind.KEY:
			var lock := _lock_for(item.id)
			if lock.is_empty():
				hud.toast("Nothing here takes the %s." % item.display_name)
			else:
				_current = lock
				status.close_now()
				interact()
	status.refresh()


## Items with their own use. Returns true when the item was handled here.
func _use_special(k: int, item: ProtoItem) -> bool:
	match item.id:
		"cookie_tin":
			# Cris cannot say no to a cookie: thrown at him in a chase, it stops him for 5 s
			if enemy.state == ProtoEnemy.State.CHASE and enemy.global_position.distance_to(player.global_position) < 5.0:
				enemy.distract(5.0)
				sfx("puzzle_pick_up", -4.0, 0.7)
				ProtoInventory.consume(k, _clock)
				hud.toast("You throw a cookie. He stops. He eats it.")
				return true
		"laptop":
			if battery >= 95.0:
				hud.toast("The camcorder battery is full.")
				return true
			battery = minf(battery + 50.0, 100.0)
			sfx("nv_on", -8.0, 0.8)
			ProtoInventory.consume(k, _clock)
			hud.toast("You charge the camcorder from the laptop. Battery %d%%. The laptop dies." % int(battery))
			return true
		"paper_draft":
			status.close_now()
			_read_draft()
			return true
		"usb_stick":
			if room == "lecture":
				hud.toast("Plug it in at the podium, down at the front.")
			else:
				hud.toast("A lecture hall podium would take this.")
			return true
	return false


func _read_draft() -> void:
	busy = true
	player.locked = true
	await msg("Cris's notes in the margin, in red pen:")
	await msg("KEEP a line that is short, plain and true.")
	await msg("REPHRASE a line that says the right thing badly: passive voice, fancy words.")
	await msg("REMOVE a line that says nothing: filler, repeats, empty results.")
	await get_tree().process_frame
	busy = false
	player.locked = false


## The door or reader near the player that needs this key item, if any.
func _lock_for(id: String) -> Dictionary:
	for it in kit.interactables:
		if it.room == room and it.get("needs", "") == id and \
				Vector2(player.global_position.x - it.pos.x, player.global_position.z - it.pos.z).length() < 1.8:
			return it
	return {}


## DROP on the status screen: the item goes on the floor at your feet, and can be picked up again.
func drop_item(k: int) -> void:
	var s: Dictionary = ProtoInventory.slots[k]
	if s.is_empty():
		return
	var item: ProtoItem = s.item
	if item.kind == ProtoItem.Kind.KEY:
		sfx("wrong_buzz", -10.0)
		hud.toast("You might need the %s. You keep it." % item.display_name)   # key items: the run must stay winnable
		return
	ProtoInventory.remove(item.id)
	var pos := player.global_position + player.global_basis.z * 0.45
	_place_dropped(item.id, s.charges, room, Vector3(pos.x, player.global_position.y + 0.02, pos.z))
	sfx("step_tile_01", -6.0, 0.7)
	hud.toast("You put the %s down." % item.display_name)


func _place_dropped(id: String, charges: int, in_room: String, pos: Vector3) -> Dictionary:
	kit.room = in_room
	return kit.item(id, pos, randf() * TAU, {"charges": charges, "dropped": true})


func msg(text: String) -> void:
	await ui.say("", text, "", auto)


# ---------------- events ----------------

func _on_cris_stunned() -> void:
	if flags.has("cris_stunned"):
		return
	flags["cris_stunned"] = true
	hud.toast("He staggers back. Not for long.")


func _on_died() -> void:
	print("[proto] died")
	playing = false
	busy = true
	await get_tree().create_timer(2.0).timeout
	stop_ambience(1.5)
	await ui.fade(1.0, 1.5, Color(0.22, 0.0, 0.0))
	await ui.caption("YOU DIED.\nYour application has been withdrawn.", 3.5)
	if auto:
		get_tree().quit()
	else:
		get_tree().reload_current_scene()


# ---------------- save / load ----------------

func save_game() -> void:
	var data := {"room": room, "pos": [player.global_position.x, player.global_position.z], "rot": player.rotation.y,
		"hp": player.hp, "stress": player.stress, "inv": ProtoInventory.to_save(), "flags": flags.keys(), "clock": _clock, "trust_cris": trust_cris,
		"dropped": kit.interactables.filter(func(d): return d.get("dropped", false)).map(func(d): return {"id": d.id, "charges": d.charges, "room": d.room,
			"pos": [(d.node as Node3D).global_position.x, (d.node as Node3D).global_position.y, (d.node as Node3D).global_position.z]})}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func load_game() -> bool:
	if not has_save():
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(data) != TYPE_DICTIONARY:
		return false
	flags.clear()
	for f in data.get("flags", []):
		flags[f] = true
	ProtoInventory.from_save(data.get("inv", {}))
	player.hp = int(data.get("hp", 100))
	player.stress = float(data.get("stress", 0.0))
	_clock = float(data.get("clock", 0.0))
	# remove what was already taken, and replay what already happened
	for it in kit.interactables.duplicate():
		if it.kind == "item" and (flags.has("got_" + it.id) or it.get("dropped", false)):
			(it.node as Node3D).visible = false
			kit.interactables.erase(it)
	for d in data.get("dropped", []):                  # what was put down lies where it was left
		_place_dropped(d.id, int(d.charges), d.room, Vector3(d.pos[0], d.pos[1], d.pos[2]))
	puzzle.solved = flags.has("puzzle_solved")
	trust_cris = int(data.get("trust_cris", 50))
	if flags.has("cris_stunned"):
		enemy.state = ProtoEnemy.State.CHASE
		enemy._was_stunned = true
	elif flags.has("got_cookie_tin"):
		enemy.state = ProtoEnemy.State.CHASE
	var p: Array = data.get("pos", [0, 1.5])
	enter(data.get("room", "atrium"), Vector3(p[0], 0, p[1]), float(data.get("rot", 0.0)))
	return true


func _load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) == OK:
		filter_mode = cf.get_value("video", "filter", "vhs")
		fullscreen = cf.get_value("video", "fullscreen", false)
		window_size = cf.get_value("video", "window_size", Vector2i(1280, 720))
		for k in vol:
			vol[k] = float(cf.get_value("audio", k, vol[k]))
		brightness = float(cf.get_value("video", "brightness", brightness))
		subtitles = bool(cf.get_value("game", "subtitles", subtitles))
		flashes = bool(cf.get_value("game", "flashes", flashes))
		controls = str(cf.get_value("game", "controls", controls))
		# recordings (--auto) and tests keep the size given on the command line
		if not auto and not testing and not ("--test" in OS.get_cmdline_user_args()):
			if fullscreen:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			else:
				call_deferred("set_window_size", window_size)


func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("video", "filter", filter_mode)
	cf.set_value("video", "fullscreen", fullscreen)
	cf.set_value("video", "window_size", window_size)
	for k in vol:
		cf.set_value("audio", k, vol[k])
	cf.set_value("video", "brightness", brightness)
	cf.set_value("game", "subtitles", subtitles)
	cf.set_value("game", "flashes", flashes)
	cf.set_value("game", "controls", controls)
	cf.save(SETTINGS_PATH)


# ---------------- sound ----------------

func sfx(sound: String, volume_db := 0.0, pitch := 1.0, dir := SFX) -> void:
	var p := AudioStreamPlayer.new()
	p.bus = "SFX"
	p.process_mode = Node.PROCESS_MODE_ALWAYS     # menu sounds play while the game is paused under SETTINGS
	p.stream = load(dir + sound + ".wav")
	p.volume_db = volume_db
	p.pitch_scale = pitch
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func ambience(sound: String, volume_db := -8.0) -> void:
	if sound == _amb_name:
		return
	stop_ambience(1.0)
	_amb_name = sound
	var p := AudioStreamPlayer.new()
	p.stream = load(AMB + sound + ".wav")
	p.volume_db = -40.0
	p.bus = "Music"
	add_child(p)
	p.finished.connect(p.play)
	p.play()
	create_tween().tween_property(p, "volume_db", volume_db, 1.5)
	_amb = p


## Buses: Music (the score and room tone; scares duck it), Possessed (Cris's voice through the alien: lower, driven, a hall).
func _buses() -> void:
	if AudioServer.get_bus_index("Music") >= 0:
		return
	var lim := AudioEffectHardLimiter.new()          # loud scares, but no clipping when stingers, score and effects add up
	lim.ceiling_db = -1.0
	AudioServer.add_bus_effect(0, lim)
	# the 4 SETTINGS volumes are Master, Score, SFX and Voice; scares duck "Music" (inside Score) on their own
	for pair in [["Score", "Master"], ["SFX", "Master"], ["Voice", "Master"], ["Music", "Score"], ["Possessed", "Voice"]]:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, pair[0])
		AudioServer.set_bus_send(i, pair[1])
	var pi := AudioServer.get_bus_index("Possessed")
	var ps := AudioEffectPitchShift.new()
	ps.pitch_scale = 0.9                             # the possessed lines are already lowered in their files
	AudioServer.add_bus_effect(pi, ps)
	var dist := AudioEffectDistortion.new()
	dist.mode = AudioEffectDistortion.MODE_OVERDRIVE
	dist.drive = 0.25
	dist.post_gain = -4.0
	AudioServer.add_bus_effect(pi, dist)
	var rv := AudioEffectReverb.new()
	rv.room_size = 0.75
	rv.wet = 0.35
	AudioServer.add_bus_effect(pi, rv)


## The score: one looping cue at a time, crossfaded.
func music(cue: String, volume_db := -6.0, fade := 1.5) -> void:
	if cue == _music_name:
		return
	var old := _music
	if old:
		var t := create_tween()
		t.tween_property(old, "volume_db", -60.0, fade)
		t.tween_callback(old.queue_free)
	_music_name = cue
	_music = null
	if cue == "":
		return
	var p := AudioStreamPlayer.new()
	p.process_mode = Node.PROCESS_MODE_ALWAYS          # keeps playing under SETTINGS, so the MUSIC slider can be heard
	p.stream = load(MUSIC + cue + ".mp3")
	p.bus = "Music"
	p.volume_db = -40.0
	add_child(p)
	p.finished.connect(p.play)
	p.play()
	create_tween().tween_property(p, "volume_db", volume_db, fade)
	_music = p


## Dead air before a scare: the score and the room tone drop out. Await it, then call scare().
func hush(seconds := 0.8) -> void:
	var i := AudioServer.get_bus_index("Music")
	create_tween().tween_method(func(v): AudioServer.set_bus_volume_db(i, v), AudioServer.get_bus_volume_db(i), -60.0, 0.15)
	await get_tree().create_timer(seconds).timeout


## The jump-scare hit: a harsh stinger at full level, a red and white strobe, a hard shake, a torn and crushed picture.
## Then the score comes back. kind 1-3 picks the stinger.
func scare(kind := 1, volume_db := 0.0, face: Node3D = null) -> void:
	# Puppet Combo rules (NPC-tools/review/puppet_combo_deep_dive.md): call hush() first for the dead air,
	# then CUT to the face (fov 36, 0.6 m, level with the eyes, lit) and hold it 0.7 s; one hit sound; shake 0.3 s or less;
	# no strobe over a face, and at most 6 frames of flash without one.
	print("[proto] scare f%d" % Engine.get_process_frames())
	sfx("sting_scare_%02d" % clampi(kind, 1, 3), volume_db, randf_range(0.95, 1.05), MUSIC)
	sfx("sting_tape_tear", volume_db - 12.0, 1.0, MUSIC)
	player.stress = minf(player.stress + 25.0, 100.0)
	var back := vp.get_camera_3d()
	var close: Camera3D = null
	if face and is_instance_valid(face) and playing:
		face_scares += 1
		if face_scares > 3:
			face = null
	if face and is_instance_valid(face):
		close = Camera3D.new()
		close.fov = 36.0
		world.add_child(close)
		var head := _head_of(face) - Vector3(0, 0.05, 0)          # the eyes: the head joint sits above them on these rigs
		# from where the student's eyes are, when the face is that close: the player sees what the student sees
		var to_p := player.global_position - face.global_position
		to_p.y = 0.0
		var dir := to_p.normalized() if to_p.length() < 2.0 else face.global_basis.z
		var eye := head + dir * 0.6                               # level with the eyes
		close.global_transform = Transform3D(Basis.looking_at(head - eye, Vector3.UP), eye)
		var key := OmniLight3D.new()                              # a cold light on the face, or it is only a shape
		key.light_color = Color(0.85, 1.0, 0.9)
		key.light_energy = 1.3
		key.omni_range = 1.4
		key.position = Vector3(0.08, -0.3, 0.0)                   # from below, the old horror light
		close.add_child(key)
		close.make_current()
		cam_lock = true
		post.set_shader_parameter("color_levels", 8.0)
		post.set_shader_parameter("bleed", 4.0)
	else:
		post.set_shader_parameter("tracking", 1.0)
		post.set_shader_parameter("bleed", 7.0)
		post.set_shader_parameter("color_levels", 5.0)
		if flashes:
			ui.flash(Color(1, 1, 1), 0.05)
			get_tree().create_timer(0.05).timeout.connect(func(): ui.flash(Color(0.85, 0.0, 0.0), 0.05))
	shake(0.3)
	await get_tree().create_timer(0.7).timeout
	if close:
		cam_lock = false
		close.queue_free()
		if is_instance_valid(back) and back.is_inside_tree():
			back.make_current()
	post.set_shader_parameter("tracking", 0.0)
	apply_filter(filter_mode)
	var i := AudioServer.get_bus_index("Music")
	create_tween().tween_method(func(v): AudioServer.set_bus_volume_db(i, v), AudioServer.get_bus_volume_db(i), 0.0, 2.5)


## A small hit for the chase (a grab, a scratch): no cut, no stinger, so the big scares keep their weight.
func flinch() -> void:
	sfx("hit_%02d" % (randi() % 3 + 1), -2.0, randf_range(0.8, 0.95))
	if flashes:
		ui.flash(Color(0.7, 0.0, 0.0), 0.06)
	shake(0.15)
	player.stress = minf(player.stress + 10.0, 100.0)


## The head of a character (its Head bone), for close-ups.
func _head_of(m: Node3D) -> Vector3:
	var sk := ProtoLook.skeleton(m)
	if sk:
		var hi := sk.find_bone("Head")
		if hi >= 0:
			return (sk.global_transform * sk.get_bone_global_pose(hi)).origin + Vector3(0, 0.06, 0)
	return m.global_position + Vector3(0, 1.58, 0)


## One of Cris's recorded lines, through the possessed voice. From his body when `from` is given (3D), else in your head.
func cris_say(line: String, from: Node3D = null, volume_db := 2.0) -> void:
	var path := VOICE + line + ".wav"
	if not ResourceLoader.exists(path):
		return
	if from:
		var p := AudioStreamPlayer3D.new()
		p.stream = load(path)
		p.bus = "Possessed"
		p.volume_db = volume_db + 4.0
		p.unit_size = 4.0
		from.add_child(p)
		p.position.y = 1.6
		p.finished.connect(p.queue_free)
		p.play()
	else:
		_voice.stream = load(path)
		_voice.volume_db = volume_db
		_voice.play()
	if subtitles:
		hud.subtitle("CRIS", CRIS_LINES.get(line, ""))
	# the score drops 8 dB under his line, so the words come through (checked with speech recognition)
	var mi := AudioServer.get_bus_index("Music")
	if AudioServer.get_bus_volume_db(mi) > -7.0:
		var len: float = (load(path) as AudioStream).get_length()
		var t := create_tween()
		t.tween_method(func(v): AudioServer.set_bus_volume_db(mi, v), 0.0, -8.0, 0.15)
		t.tween_interval(len + 0.2)
		t.tween_method(func(v): AudioServer.set_bus_volume_db(mi, v), -8.0, 0.0, 0.6)


## A voiced line of another character (assets/sounds/voice/<line>.wav), from a body in 3D or flat.
## possessed: through the Possessed bus. A missing file is skipped, so text-only lines still work.
func voice(line: String, from: Node3D = null, volume_db := 0.0, possessed := false) -> void:
	var path := "res://assets/sounds/voice/" + line + ".wav"
	if not ResourceLoader.exists(path):
		return
	var p: Node
	if from:
		var p3 := AudioStreamPlayer3D.new()
		p3.unit_size = 4.0
		p3.volume_db = volume_db + 4.0
		from.add_child(p3)
		p3.position.y = 1.6
		p = p3
	else:
		var p2 := AudioStreamPlayer.new()
		p2.volume_db = volume_db
		add_child(p2)
		p = p2
	p.set("stream", load(path))
	p.set("bus", "Possessed" if possessed else "Voice")
	p.connect("finished", p.queue_free)
	p.call("play")


func stop_ambience(fade := 1.0) -> void:
	if _amb:
		var old := _amb
		var t := create_tween()
		t.tween_property(old, "volume_db", -60.0, fade)
		t.tween_callback(old.queue_free)
		_amb = null
		_amb_name = ""
