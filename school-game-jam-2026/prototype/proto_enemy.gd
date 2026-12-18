class_name ProtoEnemy
extends CharacterBody3D
## A possessed professor in the office hallway. Dormant until woken, then shambles after the player,
## grabs and bites, and is shoved off. A red pen stab stuns him; the first stun makes him drop what he carries.

signal stunned_first

enum State { DORMANT, CHASE, GRAB, STUNNED }

const MODEL := "res://assets/characters/Cris/SM_Cris_enemy.fbx"
const SPEED := 0.43            # matches possessed_shamble (0.34 m steps, 48 frames for 2 steps)
const GRAB_RANGE := 0.85
const UNSEEN_SPEED := 1.5      # when no camera sees him he closes the gap (horror-video research: the chaser must be able to catch
                               # you): faster than a walk (0.92), slower than a run (2.3)
const CHASE_SPEED := 0.75      # on camera, in play: a fast shamble, so a student who only walks is caught
const LURCH_SPEED := 2.4       # on camera: a short lurch every 4-7 s
var _lurch_left := 0.0
var _lurch_wait := 7.0
const BITE := 25

var state := State.DORMANT
var room := "hall"
var player: ProtoPlayer
var game: Node
var ap: AnimationPlayer
var model: Node3D
var _stuns := 0                # each stun is shorter than the last: the pen only buys time
var marked := false            # the red pen marks a target: the next stun lasts longer
var _cooldown := 0.0
var _first_grab := true
var _was_stunned := false
var _growl: AudioStreamPlayer3D
var _talk_in := 4.0                    # seconds to his next line while he hunts
var _last_line := ""
const HUNT_LINES := ["your_draft_was_due_friday", "only_for_people_who_finish_on_time", "its_paper_season_no_time",
	"please_sit_i_read_your_draft", "now_i_do_everything", "what_happened_and_why_so_late"]


func _ready() -> void:
	model = (load(MODEL) as PackedScene).instantiate()
	add_child(model)
	model.scale = Vector3.ONE * 1.12           # a head taller than the student (video research: size makes you feel small)
	ProtoLook.apply(model, 1.0, 0.35, load("res://assets/characters/Cris/SM_Cris_possessed.png"), load("res://assets/characters/Cris/SM_Cris_possessed_glow.png"))
	ap = ProtoLook.anim(model)
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = 1.7
	col.shape = cap
	col.position.y = 0.85
	add_child(col)
	var tw := NpcTwitch.new()
	tw.strength = 0.45
	ProtoLook.skeleton(model).add_child(tw)
	ap.play("possessed_idle")
	_growl = AudioStreamPlayer3D.new()
	_growl.stream = load("res://assets/sounds/sfx/enemy_growl.wav")
	_growl.unit_size = 2.5
	_growl.max_db = 2.0
	_growl.volume_db = -4.0
	_growl.position.y = 1.6
	_growl.finished.connect(_growl.play)
	add_child(_growl)


func _process(_delta: float) -> void:
	if game == null: return
	# he growls while he hunts; the sound comes from him, so it gets louder as he gets close
	var on: bool = state in [State.CHASE, State.GRAB] and game.room == room
	if on and not _growl.playing:
		_growl.play()
	elif not on and _growl.playing:
		_growl.stop()
	# he talks while he hunts you, in Cris's voice through the thing inside him
	if state == State.CHASE and game.room == room and game.playing:
		_talk_in -= _delta
		if _talk_in <= 0.0:
			_talk_in = randf_range(6.0, 9.5)
			var pick: String = HUNT_LINES.filter(func(l): return l != _last_line).pick_random()
			_last_line = pick
			game.cris_say(pick, self)


func wake() -> void:
	if state == State.DORMANT:
		state = State.CHASE
		game.sfx("alien_scream", 0.0, 0.8)
		game.sfx("alien_possess", -2.0, 0.85)
		game.ambience("hz_combat_hallway", -12.0)
		game.music("mus_chase", -2.0, 0.6)
		game.cris_say("where_is_everyone", self)
		_talk_in = 5.0


func _physics_process(delta: float) -> void:
	_cooldown -= delta
	if state != State.CHASE or player.hp <= 0 or game.room != room:
		return
	var to := player.global_position - global_position
	to.y = 0.0
	rotation.y = rotate_toward(rotation.y, atan2(to.x, to.z), deg_to_rad(110.0) * delta)
	if to.length() > GRAB_RANGE:
		var speed := SPEED if game.auto else CHASE_SPEED
		if not game.auto:                          # the attract run is timed to the slow shamble
			_lurch_wait -= delta
			if _lurch_wait <= 0.0 and to.length() > 2.0:
				_lurch_wait = randf_range(4.0, 7.0)
				_lurch_left = 1.0
				game.sfx3d("enemy_growl", global_position + Vector3(0, 1.4, 0), 2.0)
			var cam: Camera3D = game.vp.get_camera_3d()
			var seen := cam != null and cam.is_position_in_frustum(global_position + Vector3(0, 1.2, 0))
			if _lurch_left > 0.0:
				_lurch_left -= delta
				speed = LURCH_SPEED
			elif not seen:
				speed = UNSEEN_SPEED
		velocity = global_basis.z * speed
		move_and_slide()
		_play("possessed_shamble")
		ap.speed_scale = clampf(speed / SPEED, 1.0, 2.6)
	elif _cooldown <= 0.0 and not player.locked:
		_grab()
	else:
		_play("possessed_idle")


func _play(clip: String) -> void:
	if clip != "possessed_shamble":
		ap.speed_scale = 1.0                   # only the lurch plays the shamble fast
	if ap.current_animation != clip:
		ap.play(clip, 0.3)


## Returns true if the stab landed; the stun then runs on its own.
func hit_by_pen() -> bool:
	if state == State.GRAB or state == State.DORMANT:
		return false
	var to := global_position - player.global_position
	to.y = 0.0
	if to.length() > 1.35 or player.global_basis.z.dot(to.normalized()) < 0.5:
		return false
	game.sfx("hit_%02d" % (randi() % 3 + 1), 0.0, 0.8)
	game.sfx("alien_possess", -4.0, 1.4)
	game.cris_say("careful_son", self)
	state = State.STUNNED
	ap.speed_scale = 1.0
	ap.play("shoved", 0.05)
	var back := global_position + to.normalized() * 0.8
	create_tween().tween_property(self, "global_position", back, 0.3).set_ease(Tween.EASE_OUT)
	var hold := maxf((5.5 if marked else 4.0) - 0.9 * _stuns, 1.8)
	_stuns += 1
	marked = true
	if not _was_stunned:
		_was_stunned = true
		stunned_first.emit()
	_recover(hold)
	return true


## A thrown cookie: he stops, eats it, and says thanks the only way he can.
func distract(seconds: float) -> void:
	if state != State.CHASE:
		return
	state = State.STUNNED
	_play("possessed_idle")
	game.cris_say("i_bring_you_some_cookies", self)
	_recover(seconds)


func _recover(hold: float) -> void:
	await get_tree().create_timer(0.8).timeout
	_play("possessed_idle")
	await get_tree().create_timer(hold - 0.8).timeout
	if player.hp > 0 and state == State.STUNNED:
		state = State.CHASE


func _grab() -> void:
	state = State.GRAB
	player.locked = true
	var to := player.global_position - global_position
	rotation.y = atan2(to.x, to.z)
	player.rotation.y = rotation.y + PI                        # face each other
	player.global_position = global_position + global_basis.z * 0.62
	ap.speed_scale = 1.0
	ap.play("grab", 0.1)
	player.play("grabbed", 0.1)
	if _first_grab:
		game.scare(1, 0.0, self)
	else:
		game.sfx("desk_slam", 0.0, 0.9)
		game.shake(0.6)
	_first_grab = false
	game.cris_say("please_sit_i_read_your_draft", self)
	for t in [0.4, 0.4, 0.4]:                                   # 3 bites
		await get_tree().create_timer(t).timeout
		game.sfx("hit_%02d" % (randi() % 3 + 1), 2.0, randf_range(0.7, 0.9))
	game.sfx("damage_hit", 2.0)
	game.flash()
	player.damage(BITE)
	if player.hp <= 0:
		state = State.STUNNED
		_play("possessed_idle")
		return
	ap.play("shoved", 0.1)                                      # the player shoves him off
	player.play("hurt", 0.1)
	var back := global_position - global_basis.z * 0.9
	create_tween().tween_property(self, "global_position", back, 0.35).set_ease(Tween.EASE_OUT)
	state = State.STUNNED
	_cooldown = 3.5
	await get_tree().create_timer(0.7).timeout
	player.locked = false
	await get_tree().create_timer(1.6).timeout
	if player.hp > 0 and state == State.STUNNED:
		state = State.CHASE
