class_name Cutscene
extends Node3D
## Base class for every cutscene. Make a 3D scene, put actors (NPC .fbx instances), Camera3D "shots" and lights in it,
## attach a script that `extends Cutscene`, and write the cutscene in `play()`, top to bottom:
##
##     extends Cutscene
##     func play() -> void:
##         cut("Wide")
##         await fade_in()
##         await say("Cris", "Hi. Drop by my office.")
##         var pick := await choose(["Why?", "No."])
##
## Everything is found by node name (actors, shots, lights, markers). Lines that take time return a signal you can `await`;
## without `await` they run in the background (say, choose and fades should always be awaited).
## Space / Enter / click: next line. Esc: skip the cutscene. Run with `-- --auto` to play it hands-free (tests, recording).

signal finished

## Scene to load when the cutscene ends (leave empty to stay on the last frame).
@export_file("*.tscn") var next_scene := ""
## Start by itself when the scene loads.
@export var auto_play := true
## Start on a black screen (then call `await fade_in()` in play()).
@export var start_black := true

## Sound folders: sfx(name) plays res://assets/sounds/sfx/<name>.wav, ambience(name) loops res://assets/sounds/ambience/<name>.wav.
const SFX_DIR := "res://assets/sounds/sfx/"
const AMBIENCE_DIR := "res://assets/sounds/ambience/"
## Text blip per speaker (a name in SFX_DIR). Possessed and whispered lines use their own blips.
var voices := {"Cris": "blip_voice_prof"}
## Recorded voice lines: say() and caption() play <voice_dir><voice_slug(text)>.wav when that file exists.
## Empty = a "voice" folder next to the cutscene scene.
@export_dir var voice_dir := ""

var ui: CutsceneUI
var _ambience: AudioStreamPlayer
var auto_advance := false
var auto_choices: Array[int] = []
var skipping := false
var _cam: Camera3D
var _shake := 0.0
var _cam_base: Transform3D
var _shaking := false
var _audio: AudioStreamPlayer
var _drone_on := false
var _phase := 0.0
var _sting_left := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--auto": auto_advance = true
		elif a.begins_with("--auto-choices="):
			for c in a.get_slice("=", 1).split(","): auto_choices.append(int(c))
	ui = CutsceneUI.new()
	add_child(ui)
	ui.skip_requested.connect(func(): skipping = true)
	if auto_advance: ui.set_process_unhandled_input(false)   # hands-free runs ignore stray key presses
	ui.blips = {"": _sound(SFX_DIR, "blip_voice_prof"), "possessed": _sound(SFX_DIR, "blip_glitch"), "possessed_alt": _sound(SFX_DIR, "blip_voice_alien"),
		"whisper": _sound(SFX_DIR, "blip_ghost_whisper")}
	ui.menu_move = _sound(SFX_DIR, "menu_move")
	ui.menu_select = _sound(SFX_DIR, "menu_select")
	_cam = Camera3D.new()
	_cam.name = "CutsceneCamera"
	add_child(_cam)
	_cam.make_current()
	for c in find_children("*", "Camera3D", true, false):   # the shot cameras only mark positions
		if c != _cam: c.current = false
	_setup_audio()
	if start_black: ui.black()
	if auto_play:
		start()


## Plays the cutscene from the start. Called by itself unless auto_play is off.
func start() -> void:
	await get_tree().process_frame
	ui.letterbox(true)
	await play()
	ui.letterbox(false)
	finished.emit()
	if next_scene != "":
		get_tree().change_scene_to_file(next_scene)
	elif auto_advance:      # hands-free runs (tests, recording) end the program when the cutscene ends
		await get_tree().create_timer(1.0).timeout
		get_tree().quit()


## Override this: the cutscene itself.
func play() -> void:
	pass


# ---------------- dialogue ----------------

## Shows a line and waits for the player. style: "" (normal), "uneasy" (a few glitched letters), "possessed" (red, shaking,
## glitching, broken typing), "whisper" (small, grey).
func say(who: String, text: String, style := "") -> void:
	if skipping: return
	var voice: AudioStream = _sound(SFX_DIR, voices[who]) if voices.has(who) and style in ["", "uneasy"] else null
	await ui.say(who, text, style, auto_advance, voice, _voice_line(text))


## Shows choices (the player's answers) and returns the picked index.
func choose(options: Array) -> int:
	if skipping: return 0
	if auto_advance:
		var pick: int = auto_choices.pop_front() if not auto_choices.is_empty() else 0
		await ui.show_choices_auto(options, pick)
		return pick
	return await ui.choose(options)


## Big centred text (titles, endings).
func caption(text: String, seconds := 2.5) -> void:
	if skipping: return
	var line := _voice_line(text)
	if line: _play(line, 0.0, 1.0)
	await ui.caption(text, seconds)


func wait(seconds: float) -> void:
	if skipping: return
	await get_tree().create_timer(seconds).timeout


# ---------------- camera ----------------

## Hard cut to a shot (a Camera3D or Marker3D in the scene, by name). Fixed angles, as in classic survival horror.
func cut(shot: String) -> void:
	var n := _node(shot) as Node3D
	_cam.global_transform = n.global_transform
	if n is Camera3D: _cam.fov = n.fov
	_cam_base = _cam.global_transform


## Smooth camera move to a shot.
func pan(shot: String, seconds := 2.0) -> void:
	var n := _node(shot) as Node3D
	var t := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).set_parallel()
	t.tween_property(_cam, "global_transform", n.global_transform, 0.01 if skipping else seconds)
	if n is Camera3D: t.tween_property(_cam, "fov", n.fov, 0.01 if skipping else seconds)
	await t.finished
	_cam_base = _cam.global_transform


## Camera shake (strength in metres-ish, 0.1 = small, 0.6 = big).
func shake(strength := 0.3, seconds := 0.5) -> void:
	_shake = strength
	var t := create_tween()
	t.tween_property(self, "_shake", 0.0, seconds)


func _process(_delta: float) -> void:
	if _shake > 0.001:
		_shaking = true
		var o := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * 0.05
		_cam.global_transform = _cam_base.translated_local(o).rotated_local(Vector3.FORWARD, randf_range(-1, 1) * _shake * 0.03)
	elif _shaking:
		_shaking = false
		_cam.global_transform = _cam_base


# ---------------- actors ----------------

## Plays a clip on an actor (by node name). Clip names: talk_gesture, queue_idle, sit_idle, red_pen_note, possessed_shamble ...
func anim(actor: String, clip: String, speed := 1.0, blend := 0.25) -> void:
	var ap := _player(actor)
	ap.play(clip, blend, speed)


## Plays a clip and waits until it ends (for one-shot clips; looping clips wait one loop).
func anim_wait(actor: String, clip: String, speed := 1.0) -> void:
	anim(actor, clip, speed)
	if skipping: return
	await get_tree().create_timer(_player(actor).get_animation(clip).length / max(speed, 0.01)).timeout


## Moves an actor to a marker (by name) or a position, turning it to face where it walks.
## Optional footsteps: steps = a sound name prefix (step_soft plays step_soft_01..04), every step_every seconds.
func move(actor: String, to: Variant, seconds := 2.0, face := true, steps := "", step_every := 0.5, step_pitch := 1.0) -> void:
	var a := _node(actor) as Node3D
	var target: Vector3 = (_node(to) as Node3D).global_position if to is String else to
	if face and a.global_position.distance_to(target) > 0.01:
		a.look_at(Vector3(target.x, a.global_position.y, target.z), Vector3.UP, true)
	var t := create_tween()
	t.tween_property(a, "global_position", target, 0.01 if skipping else seconds)
	if steps != "" and not skipping:
		var n := 0
		while t.is_running():
			sfx("%s_%02d" % [steps, n % 4 + 1], -4.0, step_pitch * randf_range(0.95, 1.05))
			n += 1
			await get_tree().create_timer(step_every).timeout
	if t.is_running(): await t.finished


## Turns an actor to face a marker / node (by name), a position, or by a number of degrees.
func turn(actor: String, toward: Variant, seconds := 0.6) -> void:
	var a := _node(actor) as Node3D
	var goal := a.global_transform
	if toward is float or toward is int:
		goal.basis = a.global_transform.basis.rotated(Vector3.UP, deg_to_rad(float(toward)))
	else:
		var p: Vector3 = (_node(toward) as Node3D).global_position if toward is String else toward
		var g := a.global_transform.looking_at(Vector3(p.x, a.global_position.y, p.z), Vector3.UP, true)
		goal.basis = g.basis
	var t := create_tween().set_trans(Tween.TRANS_SINE)
	t.tween_property(a, "global_transform", goal, 0.01 if skipping else seconds)
	await t.finished


## Turns the actor's head by `degrees` around the vertical (past 90 it looks wrong, on purpose). 0 = back to normal.
## tilt = roll the head to one side (degrees). clicks > 0 turns it in that many jerky steps, each with `sound`
## (a prefix: "neck_creak" plays neck_creak_01..04).
func head_turn(actor: String, degrees: float, seconds := 1.0, tilt := 0.0, clicks := 0, sound := "") -> void:
	var tw := _twitch(actor)
	if skipping or clicks <= 0:
		var t := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
		t.tween_property(tw, "head_yaw_degrees", degrees, 0.01 if skipping else seconds)
		t.tween_property(tw, "head_tilt_degrees", tilt, 0.01 if skipping else seconds)
		await t.finished
		return
	var from := tw.head_yaw_degrees
	var from_tilt := tw.head_tilt_degrees
	var step := seconds / clicks
	for k in clicks:
		var f := float(k + 1) / clicks
		if sound != "":
			sfx("%s_%02d" % [sound, k % 4 + 1], -3.0, randf_range(0.85, 1.15))
		var t := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(tw, "head_yaw_degrees", lerpf(from, degrees, f), step * 0.3)
		t.tween_property(tw, "head_tilt_degrees", lerpf(from_tilt, tilt, f), step * 0.3)
		await t.finished
		await get_tree().create_timer(step * 0.7 * randf_range(0.6, 1.4)).timeout


## Twitching neck and head (0 = off, 1 = strong). Runs on top of any clip.
func twitch(actor: String, strength := 1.0) -> void:
	_twitch(actor).strength = strength


## Possession look: pale skin, the possessed face texture (<texture>_possessed.png next to the original), glowing pupils
## (<texture>_possessed_glow.png), and a jittering surface. amount 0..1.
func possess(actor: String, amount := 1.0, seconds := 2.0) -> void:
	var mats := _possession_materials(actor)
	var a := _node(actor)
	var from: float = a.get_meta("possession", 0.0)
	a.set_meta("possession", amount)
	var apply := func(v: float):
		for m in mats:
			m.set_shader_parameter("possession", v)
			m.set_shader_parameter("jitter", v)
	var t := create_tween()
	t.tween_method(apply, from, amount, 0.01 if skipping else seconds)
	await t.finished


# ---------------- lights, screen, sound ----------------

## Sets a light's energy (and colour), over `seconds` (0 = at once).
func light(light_name: String, energy: float, color := Color(0, 0, 0, 0), seconds := 0.0) -> void:
	var l := _node(light_name) as Light3D
	if color.a > 0: l.light_color = color
	if seconds <= 0.0 or skipping:
		l.light_energy = energy
	else:
		create_tween().tween_property(l, "light_energy", energy, seconds)


## Makes a light flicker, then leaves it at its old energy (or at `end_energy`).
func flicker(light_name: String, seconds := 1.5, end_energy := -1.0) -> void:
	var l := _node(light_name) as Light3D
	var base := l.light_energy if end_energy < 0 else end_energy
	var left := seconds
	while left > 0 and not skipping:
		l.light_energy = base * randf_range(0.0, 1.2) if randf() > 0.35 else 0.0
		var step := randf_range(0.03, 0.12)
		await get_tree().create_timer(step).timeout
		left -= step
	l.light_energy = base


func fade_out(seconds := 1.0, color := Color.BLACK) -> void:
	await ui.fade(1.0, 0.01 if skipping else seconds, color)


func fade_in(seconds := 1.0) -> void:
	await ui.fade(0.0, 0.01 if skipping else seconds)


## A quick full-screen flash (red by default).
func flash(color := Color(0.8, 0.0, 0.0), seconds := 0.25) -> void:
	ui.flash(color, seconds)


## Plays a sound once (res://assets/sounds/sfx/<name>.wav). volume in dB, pitch 1 = normal.
func sfx(sound: String, volume_db := 0.0, pitch := 1.0) -> void:
	if skipping: return
	_play(_sound(SFX_DIR, sound), volume_db, pitch)


func _play(stream: AudioStream, volume_db: float, pitch: float) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


## Loops a background sound (res://assets/sounds/ambience/<name>.wav), fading in. Replaces the one playing.
func ambience(sound: String, volume_db := -6.0, fade := 2.0) -> void:
	stop_ambience(fade)
	var p := AudioStreamPlayer.new()
	p.stream = _sound(AMBIENCE_DIR, sound)
	p.volume_db = -50.0
	add_child(p)
	p.finished.connect(p.play)            # the files are seamless loops
	p.play()
	create_tween().tween_property(p, "volume_db", volume_db, fade)
	_ambience = p


## Fades the background sound out.
func stop_ambience(fade := 1.5) -> void:
	if _ambience == null: return
	var p := _ambience
	_ambience = null
	var t := create_tween()
	t.tween_property(p, "volume_db", -50.0, fade)
	t.tween_callback(p.queue_free)


## A low droning hum under the scene (procedural, no sound files needed).
func drone(on := true) -> void:
	_drone_on = on


## A short harsh noise burst, for a scare.
func sting() -> void:
	_sting_left = int(_mix_rate() * 0.35)


# ---------------- internals ----------------

## File name of a voice line: "Careful son." -> careful_son (lower case, other characters to "_", max 48).
static func voice_slug(text: String) -> String:
	var s := RegEx.create_from_string("[^a-z0-9]+").sub(text.to_lower(), "_", true)
	return s.trim_prefix("_").trim_suffix("_").left(48)


func _voice_line(text: String) -> AudioStream:
	var dir := voice_dir if voice_dir != "" else scene_file_path.get_base_dir() + "/voice/"
	var path := dir.path_join(voice_slug(text) + ".wav")
	return load(path) if ResourceLoader.exists(path) else null


func _sound(dir: String, sound: String) -> AudioStream:
	var path := dir + sound + ".wav"
	assert(ResourceLoader.exists(path), "Cutscene: no sound at " + path)
	return load(path)


func _node(n_name: String) -> Node:
	var n := find_child(n_name, true, false)
	assert(n != null, "Cutscene: no node called '%s' in this scene" % n_name)
	return n


func _player(actor: String) -> AnimationPlayer:
	return _node(actor).find_children("*", "AnimationPlayer", true, false)[0]


func _skeleton(actor: String) -> Skeleton3D:
	return _node(actor).find_children("*", "Skeleton3D", true, false)[0]


func _twitch(actor: String) -> NpcTwitch:
	var sk := _skeleton(actor)
	for c in sk.get_children():
		if c is NpcTwitch: return c
	var tw := NpcTwitch.new()
	sk.add_child(tw)
	return tw


func _possession_materials(actor: String) -> Array[ShaderMaterial]:
	var a := _node(actor)
	if a.has_meta("possession_materials"):
		return a.get_meta("possession_materials")
	var shader: Shader = load("res://cutscene/possession.gdshader")
	var out: Array[ShaderMaterial] = []
	for mi: MeshInstance3D in a.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var src := mi.get_active_material(s)
			var m := ShaderMaterial.new()
			m.shader = shader
			if src is BaseMaterial3D:
				m.set_shader_parameter("albedo_color", src.albedo_color)
				if src.albedo_texture:
					m.set_shader_parameter("albedo_tex", src.albedo_texture)
					m.set_shader_parameter("has_tex", true)
					var base: String = (src.albedo_texture as Texture2D).resource_path.get_basename()
					if base == "" or not ResourceLoader.exists(base + "_possessed.png"):
						base = _texture_guess(a)
					if ResourceLoader.exists(base + "_possessed.png"):
						m.set_shader_parameter("possessed_tex", load(base + "_possessed.png"))
						m.set_shader_parameter("has_possessed", true)
					if ResourceLoader.exists(base + "_possessed_glow.png"):
						m.set_shader_parameter("glow_tex", load(base + "_possessed_glow.png"))
			mi.set_surface_override_material(s, m)
			out.append(m)
	a.set_meta("possession_materials", out)
	return out


func _texture_guess(actor: Node) -> String:
	# textures imported from FBX can be embedded; fall back to the folder of the actor's scene: .../SM_<Name>.jpg
	var path := actor.scene_file_path
	return path.get_basename() if path != "" else ""


func _setup_audio() -> void:
	_audio = AudioStreamPlayer.new()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = 22050
	gen.buffer_length = 0.2
	_audio.stream = gen
	_audio.volume_db = -8.0
	add_child(_audio)
	_audio.play()


func _mix_rate() -> float:
	return (_audio.stream as AudioStreamGenerator).mix_rate


func _physics_process(_delta: float) -> void:
	var pb := _audio.get_stream_playback() as AudioStreamGeneratorPlayback
	if pb == null: return
	var rate := _mix_rate()
	for i in pb.get_frames_available():
		var v := 0.0
		if _drone_on:
			_phase += 1.0 / rate
			v += 0.18 * sin(TAU * 41.0 * _phase) + 0.12 * sin(TAU * 43.7 * _phase) + 0.05 * sin(TAU * 82.0 * _phase + sin(_phase * 0.7) * 3.0)
			v += randf_range(-0.02, 0.02)
		if _sting_left > 0:
			v += randf_range(-0.6, 0.6) * (float(_sting_left) / (rate * 0.35))
			_sting_left -= 1
		pb.push_frame(Vector2(v, v))
