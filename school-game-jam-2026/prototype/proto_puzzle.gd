class_name ProtoDraftPuzzle
extends CanvasLayer
## Cris's puzzle, "The Red Pen Door" (assets/characters/Cris/Cris_NPC.md): the archive terminal by his office
## shows a damaged paper draft of 6 lines. Stamp each line the way Cris would: KEEP, REPHRASE or REMOVE.
## - A wrong stamp: a hallucination of Cris behind you, and a 10 s deadline starts. If it runs out, the real
##   Cris wakes up and the terminal shuts.
## - 3 wrong stamps: the draft resets. "Humm. Read it again."
## - All 6 right: "Good. Drop by my office." The archive opens: the Lab Key, and +15 trust with Cris.
## - [H] a hint for the selected line, for 5 trust.

signal closed(result: String)            # "solved", "left", "deadline"

const FONT := preload("res://assets/fonts/veteran typewriter.ttf")
const GREEN := Color(0.45, 1.0, 0.55)
const DIM := Color(0.25, 0.55, 0.3)
const RED := Color(1.0, 0.25, 0.2)
const STAMPS := ["KEEP", "REPHRASE", "REMOVE"]
const LINES := [
	["\"The experiment was performed by the team.\"", "REPHRASE", "Who does the action? Say it first."],
	["\"6 NPCs were tested.\"", "REPHRASE", "Do not start with a number."],
	["\"We utilized a novel framework.\"", "REPHRASE", "Say use. And nothing is novel."],
	["\"The NPC stores, recalls and forgets memories.\"", "KEEP", "This one is fine. Really."],
	["\"As mentioned above, as we said before, ...\"", "REMOVE", "Remove anything you will not use."],
	["\"Results: * good * fine * ok * yes\"", "REMOVE", "Too much bullet pointy."],
]
const DEADLINE := 10.0

var game: Node
var cursor := 0
var done: Array[String] = []              # the stamp on each line, "" if none yet
var mistakes := 0
var deadline_left := -1.0                 # < 0: no deadline running
var solved := false
var _rows: Array[Label] = []
var _status: Label
var _timer: Label
var _say: Label
var _busy := false


func _ready() -> void:
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var bg := ColorRect.new()
	bg.color = Color(0.01, 0.04, 0.02, 0.97)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var frame := Control.new()                # a 1920x1080 frame kept in the middle at any aspect
	frame.set_anchors_preset(Control.PRESET_CENTER)
	frame.offset_left = -960; frame.offset_right = 960; frame.offset_top = -540; frame.offset_bottom = 540
	add_child(frame)
	frame.add_child(_text("ARCHIVE 3030  -  DRAFT REVIEW  -  C. POLITOWSKI", 40, GREEN, Vector2(140, 90)))
	frame.add_child(_text("Stamp each of the 6 lines the way Cris would.  Up/Down picks a line.  1, 2 or 3 stamps it.", 28, Color(0.55, 0.85, 0.6), Vector2(140, 150)))
	# the rules, always on screen, with a worked example
	var rules := _text("", 27, Color(0.7, 0.92, 0.72), Vector2(1190, 250))
	rules.size = Vector2(620, 600)
	rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rules.text = "HOW CRIS REVIEWS\n\n" + \
		"[1] KEEP\nShort, plain and true. Leave it.\n\n" + \
		"[2] REPHRASE\nThe right idea in the wrong words: passive voice (\"was done by\"), fancy words (\"utilize\"), a number first.\n\n" + \
		"[3] REMOVE\nSays nothing: it repeats itself, or it is filler, or an empty list.\n\n" + \
		"EXAMPLE\n\"The data was collected by us.\"\nREPHRASE: \"We collected the data.\"\n\n" + \
		"A wrong stamp: Cris comes, and you have 10 s to stamp a line right. 3 wrong: the draft starts again."
	var rb := ColorRect.new()
	rb.color = Color(0.0, 0.1, 0.03, 0.9)
	rb.position = Vector2(1165, 230)
	rb.size = Vector2(670, 740)
	frame.add_child(rb)
	frame.add_child(rules)
	for i in LINES.size():
		var l := _text("", 34, GREEN, Vector2(140, 250 + i * 90))
		frame.add_child(l)
		_rows.append(l)
	_status = _text("", 30, GREEN, Vector2(140, 820))
	frame.add_child(_status)
	_timer = _text("", 44, RED, Vector2(1450, 150))
	frame.add_child(_timer)
	_say = _text("", 40, RED, Vector2(140, 880))
	frame.add_child(_say)
	frame.add_child(_text("[Up/Down] line    [1] KEEP   [2] REPHRASE   [3] REMOVE    [H] hint (-5 trust)    [Esc] leave", 26, DIM, Vector2(140, 990)))


func open() -> void:
	if solved:
		return
	_reset()
	visible = true
	game.sfx("rec_beep", -8.0)
	game.cris_say("cris_let_me_do_his_reviews_to_save_time")
	_refresh()


func _reset() -> void:
	done.clear()
	for i in LINES.size():
		done.append("")
	cursor = 0
	mistakes = 0
	_say.text = ""


func _process(delta: float) -> void:
	if not visible or deadline_left < 0.0:
		return
	deadline_left -= delta
	_timer.text = "DEADLINE  %04.1f" % maxf(deadline_left, 0.0)
	if deadline_left <= 0.0:
		deadline_left = -1.0
		_timer.text = ""
		game.cris_say("only_for_people_who_finish_on_time")
		_close("deadline")


func _input(event: InputEvent) -> void:
	if not visible or _busy or game.auto:
		return
	if event.is_action_pressed("move_forward") or event.is_action_pressed("ui_up"):
		cursor = (cursor - 1 + LINES.size()) % LINES.size(); _move()
	elif event.is_action_pressed("move_back") or event.is_action_pressed("ui_down"):
		cursor = (cursor + 1) % LINES.size(); _move()
	elif event.is_action_pressed("slot_0"): stamp("KEEP")
	elif event.is_action_pressed("slot_1"): stamp("REPHRASE")
	elif event.is_action_pressed("slot_2"): stamp("REMOVE")
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_H: hint()
	elif event.is_action_pressed("ui_cancel"): _close("left")
	else:
		return
	get_viewport().set_input_as_handled()


func _move() -> void:
	game.sfx("menu_move", -12.0)
	_refresh()


## Stamps the selected line. Returns true if the stamp was right.
func stamp(kind: String) -> bool:
	if _busy or solved or done[cursor] != "":
		return false
	var right: bool = LINES[cursor][1] == kind
	if right:
		done[cursor] = kind
		game.sfx("puzzle_snap_correct", -6.0)
		_say.text = ""
		_next_open()
		_refresh()
		if not done.has(""):
			_solve()
		return true
	mistakes += 1
	game.sfx("puzzle_wrong_place", -4.0)
	_refresh()
	_hallucination()
	if mistakes >= 3:
		_reset()
		deadline_left = -1.0
		_timer.text = ""
		_say.text = "CRIS:  Humm. Read it again."
		game.sfx("puzzle_fail", -4.0)
		game.cris_say("your_draft_was_due_friday")
		_refresh()
	elif deadline_left < 0.0:
		deadline_left = DEADLINE
	return false


func hint() -> void:
	game.trust_cris = maxi(game.trust_cris - 5, 0)
	game.sfx("puzzle_hint", -6.0)
	_say.text = "CRIS:  " + LINES[cursor][2] + "     (trust -5)"
	if cursor == 5:
		game.cris_say("too_much_bullet_pointy_maybe_improve_that")


func _next_open() -> void:
	for k in LINES.size():
		var i := (cursor + k) % LINES.size()
		if done[i] == "":
			cursor = i
			return


func _solve() -> void:
	solved = true
	deadline_left = -1.0
	_timer.text = ""
	_busy = true
	game.sfx("puzzle_solved", -4.0)
	_say.text = "CRIS:  Good. Drop by my office."
	_say.add_theme_color_override("font_color", GREEN)
	game.cris_say("i_bring_you_some_cookies")
	await get_tree().create_timer(2.2).timeout
	_busy = false
	_close("solved")


## A wrong stamp: for a moment, he is standing right behind you.
func _hallucination() -> void:
	_busy = true
	var e: Node3D = game.enemy
	var keep := e.global_transform
	var p: Vector3 = game.player.global_position
	var back: Vector3 = -game.player.global_basis.z
	e.global_position = p + back * 0.7
	e.look_at(Vector3(p.x, e.global_position.y, p.z), Vector3.UP, true)
	var cam := Camera3D.new()
	cam.fov = 45.0
	game.world.add_child(cam)
	var eye: Vector3 = p + Vector3(0, 1.55, 0) + back * -0.1
	cam.global_transform = Transform3D(Basis.looking_at(e.global_position + Vector3(0, 1.6, 0) - eye, Vector3.UP), eye)
	var was: Camera3D = game.vp.get_camera_3d()
	visible = false
	cam.make_current()
	game.scare(2, 0.0, e)
	game.cris_say("what_happened_and_why_so_late", e)
	await get_tree().create_timer(0.75).timeout
	e.global_transform = keep
	if was: was.make_current()
	cam.queue_free()
	visible = true
	_busy = false


func _close(result: String) -> void:
	visible = false
	deadline_left = -1.0
	_timer.text = ""
	closed.emit(result)


func _refresh() -> void:
	for i in LINES.size():
		var s := done[i]
		var mark := ("[%s]" % s) if s != "" else "[        ]"
		_rows[i].text = ("> " if i == cursor else "   ") + "%d  %s   %s" % [i + 1, LINES[i][0], mark]
		_rows[i].add_theme_color_override("font_color", DIM if s != "" else (GREEN if i == cursor else Color(0.7, 0.9, 0.72)))
	_status.text = "WRONG STAMPS: %s      TRUST (CRIS): %d" % [" ".join(range(3).map(func(k): return "X" if k < mistakes else "_")), game.trust_cris]


## For the attract run: one wrong stamp (to show the hallucination), then the right answers.
func auto_play() -> void:
	open()
	await get_tree().create_timer(1.5).timeout
	cursor = 0
	_refresh()
	await get_tree().create_timer(0.6).timeout
	stamp("KEEP")
	while _busy:
		await get_tree().process_frame
	await get_tree().create_timer(0.8).timeout
	hint()
	await get_tree().create_timer(1.6).timeout
	for i in LINES.size():
		cursor = i
		_refresh()
		await get_tree().create_timer(0.45).timeout
		stamp(LINES[i][1])
		await get_tree().create_timer(0.35).timeout
	while visible:
		await get_tree().process_frame


func _text(t: String, size: int, color: Color, pos: Vector2) -> Label:
	var l := Label.new()
	l.text = t
	l.position = pos
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l
