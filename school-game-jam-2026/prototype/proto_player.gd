class_name ProtoPlayer
extends CharacterBody3D
## The prospective student. Two control modes (SETTINGS): MODERN moves where you press as seen by the
## camera; TANK (as in the fixed-camera games) moves along the facing and turns in place. The model faces +Z.

signal died

const STUDENT := "res://assets/characters/Student/SM_Student.fbx"
const STANDIN := "res://prototype/standin/SM_Player_standin.fbx"
const WALK := 0.92      # m/s, matched to the clips so the feet do not slide
const RUN := 2.3
const BACK := 0.55
const LIMP := 0.48
const TURN := deg_to_rad(150.0)
const QUICK_TURN := 0.35  # seconds for the 180-degree quick turn (back + run)

var hp := 100
var stress := 0.0              # 0..100: rises near danger, falls when safe
var boost_until := 0.0         # energy drink: faster running until this game time
const STAMINA_MAX := 7.0       # seconds of running (video research: limited running is part of the helplessness)
var stamina := STAMINA_MAX
var winded := false            # out of breath: no running until stamina is back to 35%
var locked := false            # no control during doors, grabs, pickups and messages
var driver: Object = null      # auto-play: an object with axes(player) -> Vector3(forward, turn, run)
var footstep := "step_soft"
var game: Node                 # proto_game.gd: sounds, clock
var ap: AnimationPlayer
var model: Node3D
var _step_t := 0.0
var _turning := false
var _speed := 0.0                # eased toward the target speed, so starts and stops are not instant
var _turn_rate := 0.0
var _move_basis: Basis           # MODERN controls: the camera's basis when the keys went down
var _move_held := false
var _modern_turning := false
var _pen: Node3D                # the red pen in the right hand, shown while it is equipped
var ir_light: OmniLight3D       # the camcorder's infrared lamp, on in night vision
var listener: AudioListener3D   # 3D sounds are heard from the player, not from the fixed camera


func _ready() -> void:
	model = (load(STUDENT if ResourceLoader.exists(STUDENT) else STANDIN) as PackedScene).instantiate()
	add_child(model)
	ProtoLook.apply(model)
	ap = ProtoLook.anim(model)
	var sk := ProtoLook.skeleton(model)
	if sk and sk.find_bone("RightHand") >= 0:
		var hand := BoneAttachment3D.new()
		hand.bone_name = "RightHand"
		sk.add_child(hand)
		_pen = ProtoItemModels.make("red_pen")
		_pen.scale = Vector3.ONE * 1.3
		_pen.position = Vector3(0, 0.07, 0.02)
		_pen.rotation = Vector3(0, PI / 2, PI / 2)
		_pen.visible = false
		hand.add_child(_pen)
	ir_light = OmniLight3D.new()
	ir_light.light_color = Color(0.85, 1.0, 0.85)
	ir_light.light_energy = 1.8
	ir_light.omni_range = 9.0
	ir_light.position = Vector3(0, 1.5, 0.3)
	ir_light.visible = false
	add_child(ir_light)
	var fill := OmniLight3D.new()
	fill.light_color = Color(1.0, 0.85, 0.7)
	fill.light_energy = 0.3
	fill.omni_range = 2.4
	fill.position = Vector3(0.4, 1.8, 0.6)
	add_child(fill)
	listener = AudioListener3D.new()
	listener.position = Vector3(0, 1.6, 0)
	add_child(listener)
	listener.make_current()
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.25
	cap.height = 1.6
	col.shape = cap
	col.position.y = 0.8
	add_child(col)
	play("queue_idle")


func condition() -> String:
	return "fine" if hp > 66 else ("caution" if hp > 33 else "danger")


func play(clip: String, blend := 0.2, speed := 1.0) -> void:
	if ap and ap.has_animation(clip) and ap.current_animation != clip:
		ap.play(clip, blend, speed)


func axes() -> Vector3:
	if driver:
		return driver.axes(self)
	return Vector3(Input.get_axis("move_back", "move_forward"), Input.get_axis("turn_right", "turn_left"),
		1.0 if Input.is_action_pressed("run") else 0.0)


func _process(_delta: float) -> void:
	if _pen:
		_pen.visible = ProtoInventory.equipped == "red_pen"


func _physics_process(delta: float) -> void:
	if locked or hp <= 0 or _turning:
		velocity = Vector3.ZERO
		_speed = 0.0
		_turn_rate = 0.0
		_move_held = false
		return
	var a := axes()
	if driver == null and game.controls == "modern":
		a = _modern_axes(delta)
	elif a.x < -0.1 and a.z > 0.5 and driver == null and Input.is_action_just_pressed("run"):
		_quick_turn()
		return
	# about 0.1 s to reach full turn rate, so a tap is a small, exact turn
	_turn_rate = move_toward(_turn_rate, a.y * TURN, TURN * 10.0 * delta) if driver == null else a.y * TURN   # the attract run is timed to instant turns
	rotation.y += _turn_rate * delta
	var hurt := condition() == "danger"
	var speed := 0.0
	var clip := "queue_idle"
	var boosted: bool = game.clock() < boost_until
	if a.x > 0.1:
		if hurt and not boosted:
			speed = LIMP; clip = "walk_hurt"
		elif (a.z > 0.5 and not winded) or boosted:
			speed = RUN * (1.35 if boosted else 1.0); clip = "run"
		else:
			speed = WALK; clip = "walk"
	elif a.x < -0.1:
		speed = -BACK; clip = "walk_back"
	elif absf(a.y) > 0.1 or _modern_turning:
		clip = "turn_in_place"
	if clip == "run" and not boosted and driver == null:
		stamina = maxf(stamina - delta, 0.0)
		if stamina <= 0.0 and not winded:
			winded = true
			game.sfx("player_breath", -6.0)
	else:
		stamina = minf(stamina + delta * (0.75 if speed == 0.0 else 0.5), STAMINA_MAX)
		if winded and stamina > STAMINA_MAX * 0.35:
			winded = false
	# 8 m/s2 up, 14 m/s2 down: a walk starts in about 0.1 s and stops at once
	_speed = move_toward(_speed, speed, (8.0 if absf(speed) > absf(_speed) else 14.0) * delta) if driver == null else speed
	velocity = global_basis.z * _speed
	velocity.y = 0.0 if is_on_floor() else -4.0       # keeps the feet on the sloped lecture hall floor
	move_and_slide()
	play(clip, 0.2, 1.35 if boosted and clip == "run" else 1.0)
	if speed != 0.0:
		_step_t -= delta
		if _step_t <= 0.0:
			_step_t = 0.33 if clip == "run" else 0.55
			game.sfx("%s_%02d" % [footstep, randi() % 4 + 1], -6.0 if clip == "run" else -10.0, randf_range(0.95, 1.05))
	else:
		_step_t = 0.15


## MODERN controls: the keys push the student across the screen, as seen by the camera. The camera's
## basis is kept until every move key is up, so a cut to the next camera does not flip the direction.
func _modern_axes(delta: float) -> Vector3:
	var iv := Input.get_vector("turn_left", "turn_right", "move_forward", "move_back")
	_modern_turning = false
	if iv.length() < 0.2:
		_move_held = false
		return Vector3.ZERO
	if not _move_held:
		var cam := get_viewport().get_camera_3d()
		_move_basis = cam.global_basis if cam else global_basis
		_move_held = true
	var right := Vector3(_move_basis.x.x, 0, _move_basis.x.z).normalized()
	var back := Vector3(_move_basis.z.x, 0, _move_basis.z.z).normalized()
	var dir := (right * iv.x + back * iv.y).normalized()
	var target := atan2(dir.x, dir.z)
	var off := angle_difference(rotation.y, target)
	rotation.y += clampf(off, -TURN * 2.2 * delta, TURN * 2.2 * delta)   # a fast, smooth turn to face the way
	# walk only once roughly facing the way, so the student turns, then goes (no moonwalk)
	var go := clampf(iv.length(), 0.0, 1.0) if absf(off) < 1.2 else 0.0
	_modern_turning = go == 0.0 and absf(off) > 0.3
	return Vector3(go, 0.0, 1.0 if Input.is_action_pressed("run") else 0.0)


func _quick_turn() -> void:
	_turning = true
	play("turn_in_place", 0.05, 2.0)
	var t := create_tween()
	t.tween_property(self, "rotation:y", rotation.y + PI, QUICK_TURN)
	await t.finished
	_turning = false


## A stab with the red pen: a short lunge; the game checks what is in front.
func stab() -> void:
	locked = true
	if ap.has_animation("stab"):
		ap.play("stab", 0.05)
	else:
		ap.play("pickup", 0.05, 2.2)   # stand-in model: no stab clip
	await get_tree().create_timer(0.55).timeout
	locked = false
	play("queue_idle")


func damage(amount: int) -> void:
	hp = maxi(hp - amount, 0)
	stress = minf(stress + 20.0, 100.0)
	if hp == 0:
		locked = true
		play("death", 0.1)
		died.emit()
