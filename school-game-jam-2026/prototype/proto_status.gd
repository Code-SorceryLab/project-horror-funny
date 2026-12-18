class_name ProtoStatus
extends CanvasLayer
## The status screen ([Tab] or [I]): condition monitor, stress, the 10 item slots with a cursor,
## and Use / Examine / Equip for the selected item. Examine shows the item's 3D model turning in a
## lit box, with its description. The game pauses while it is open.

const FONT := preload("res://assets/fonts/veteran typewriter.ttf")
const UI := "res://assets/ui/"
const AMBER := Color(0.86, 0.72, 0.42)

var game: Node
var cursor := 0
var _menu_open := false
var _menu_pick := 0
var _examining := false
var _slots: Array[TextureRect] = []
var _cursor_rect: TextureRect
var _cond: TextureRect
var _cond_text: Label
var _stress_bar: ColorRect
var _name: Label
var _desc: Label
var _actions: Label
var _ecg_sweep: ColorRect
var _trust: Label
var _exam_root: Control
var _exam_vp: SubViewport
var _exam_pivot: Node3D
var _exam_desc: Label
var _exam_title: Label
var _counts: Array[Label] = []
var _kind: Label
var _act_box: PanelContainer
var _prev_pivot: Node3D            # the selected item, turning, next to its name
var _prev_id := ""


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var bg := ColorRect.new()
	bg.color = Color(0.015, 0.018, 0.022, 0.94)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var frame := _frame()
	add_child(frame)
	frame.add_child(_text("STATUS", 60, Color(0.85, 0.82, 0.78), Vector2(120, 70)))
	frame.add_child(_text("CONDITION", 30, Color(0.6, 0.6, 0.62), Vector2(120, 170)))
	_cond = TextureRect.new()
	_cond.position = Vector2(120, 215)
	_cond.size = Vector2(640, 160)
	_cond.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cond.stretch_mode = TextureRect.STRETCH_SCALE
	frame.add_child(_cond)
	_ecg_sweep = ColorRect.new()
	_ecg_sweep.color = Color(0, 0, 0, 0.75)
	_ecg_sweep.size = Vector2(90, 160)
	_ecg_sweep.position = Vector2(120, 215)
	frame.add_child(_ecg_sweep)
	_cond_text = _text("", 46, Color.WHITE, Vector2(120, 385))
	frame.add_child(_cond_text)
	frame.add_child(_text("STRESS", 30, Color(0.6, 0.6, 0.62), Vector2(120, 470)))
	var bar_bg := ColorRect.new()
	bar_bg.color = Color(0.2, 0.2, 0.22)
	bar_bg.position = Vector2(120, 515)
	bar_bg.size = Vector2(640, 26)
	frame.add_child(bar_bg)
	_stress_bar = ColorRect.new()
	_stress_bar.position = Vector2(123, 518)
	_stress_bar.size = Vector2(0, 20)
	frame.add_child(_stress_bar)
	_trust = _text("", 30, Color(0.6, 0.6, 0.62), Vector2(120, 580))
	frame.add_child(_trust)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.position = Vector2(900, 170)
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	frame.add_child(grid)
	for k in 10:
		var slot := TextureRect.new()
		slot.texture = load(UI + "ui_slot_128.png")
		slot.custom_minimum_size = Vector2(160, 160)
		slot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		grid.add_child(slot)
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		icon.offset_left = 16; icon.offset_top = 16; icon.offset_right = -16; icon.offset_bottom = -16
		slot.add_child(icon)
		var key := _text(str((k + 1) % 10), 22, AMBER, Vector2(10, 4))
		slot.add_child(key)
		var n := _text("", 24, Color(0.95, 0.95, 0.95), Vector2(112, 122))
		n.add_theme_constant_override("outline_size", 6)
		n.add_theme_color_override("font_outline_color", Color.BLACK)
		slot.add_child(n)
		_counts.append(n)
		_slots.append(icon)
	_cursor_rect = TextureRect.new()
	_cursor_rect.texture = load(UI + "ui_cursor_128.png")
	_cursor_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cursor_rect.size = Vector2(160, 160)
	frame.add_child(_cursor_rect)
	_name = _text("", 40, AMBER, Vector2(900, 540))
	frame.add_child(_name)
	_kind = _text("", 24, Color(0.55, 0.55, 0.58), Vector2(900, 592))
	frame.add_child(_kind)
	_desc = _text("", 28, Color(0.86, 0.84, 0.8), Vector2(900, 635))
	_desc.size = Vector2(540, 220)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	frame.add_child(_desc)
	# the selected item as a small 3D model, turning once every 6 s
	var pv := Panel.new()
	var pvs := StyleBoxFlat.new()
	pvs.bg_color = Color(0.03, 0.035, 0.04)
	pvs.border_color = Color(0.3, 0.27, 0.2)
	pvs.set_border_width_all(2)
	pv.add_theme_stylebox_override("panel", pvs)
	pv.position = Vector2(1480, 540)
	pv.size = Vector2(290, 290)
	frame.add_child(pv)
	_prev_pivot = _viewer(pv, Vector2(5, 5), Vector2(280, 280), 2)
	# USE / EXAMINE / DROP: a small box under the description
	_act_box = PanelContainer.new()
	var act_style := StyleBoxFlat.new()
	act_style.bg_color = Color(0.0, 0.0, 0.0, 0.85)
	act_style.border_color = AMBER
	act_style.border_width_left = 4
	act_style.content_margin_left = 18; act_style.content_margin_right = 30; act_style.content_margin_top = 10; act_style.content_margin_bottom = 10
	_act_box.add_theme_stylebox_override("panel", act_style)
	_act_box.position = Vector2(900, 860)
	_act_box.visible = false
	frame.add_child(_act_box)
	_actions = _text("", 32, Color(0.9, 0.88, 0.84))
	_act_box.add_child(_actions)
	frame.add_child(_text("[Arrows] select    [E] choose    [Tab] close", 24, Color(0.6, 0.6, 0.62), Vector2(120, 990)))
	_build_examine()


func _process(delta: float) -> void:
	if not visible:
		return
	_ecg_sweep.position.x = 120.0 + fmod(Time.get_ticks_msec() / 1000.0 * 260.0, 640.0 - 90.0)
	_prev_pivot.rotation.y += delta * TAU / 6.0
	if _examining and _exam_pivot:
		_exam_pivot.rotation.y += delta * 0.8


func toggle() -> void:
	if not visible and (game.busy or game.player.locked):
		return
	visible = not visible
	get_tree().paused = visible
	_menu_open = false
	_set_examine(false)
	game.sfx("rec_beep" if visible else "menu_move", -8.0, 0.8 if visible else 0.6)
	if visible:
		game.flags["opened_status"] = true
		refresh()
		# video 1 (00:53): one scare in the "safe" inventory, the first time you open it after Cris wakes
		if game.flags.has("got_cookie_tin") and not game.flags.has("inv_glitch") and not game.auto:
			game.flags["inv_glitch"] = true
			_glitch()


func _glitch() -> void:
	await get_tree().create_timer(randf_range(0.9, 1.6), true, false, true).timeout
	if not visible:
		return
	for icon in _slots:
		icon.texture = ProtoInventory.item("red_pen").icon
	_name.text = "YOU LEFT THE GROUP"
	_name.add_theme_color_override("font_color", Color(0.9, 0.1, 0.08))
	_kind.text = ""
	_desc.text = "STAY WITH THE GROUP  STAY WITH THE GROUP  STAY WITH THE GROUP  STAY WITH THE GROUP"
	game.sfx("sting_scare_02", -4.0, 0.9, game.MUSIC)
	game.sfx("sting_tape_tear", -10.0, 1.0, game.MUSIC)
	var snow := ColorRect.new()
	snow.color = Color(0.55, 0.0, 0.0, 0.35)
	snow.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(snow)
	await get_tree().create_timer(0.45, true, false, true).timeout
	snow.queue_free()
	_name.add_theme_color_override("font_color", AMBER)
	refresh()


## Closes at once, for item uses that take over (a key at a door, reading the draft).
func close_now() -> void:
	if visible:
		visible = false
		get_tree().paused = false
		_menu_open = false
		_set_examine(false)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or game.auto:
		return
	if event.is_action_pressed("status") or (event.is_action_pressed("ui_cancel") and not _menu_open and not _examining):
		toggle()
	elif _examining:
		if event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel"):
			_set_examine(false)
	elif _menu_open:
		var opts := _options()
		if event.is_action_pressed("move_forward") or event.is_action_pressed("ui_up"):
			_menu_pick = (_menu_pick - 1 + opts.size()) % opts.size(); _move()
		elif event.is_action_pressed("move_back") or event.is_action_pressed("ui_down"):
			_menu_pick = (_menu_pick + 1) % opts.size(); _move()
		elif event.is_action_pressed("interact"):
			choose(opts[_menu_pick])
		elif event.is_action_pressed("ui_cancel"):
			_menu_open = false; refresh()
	else:
		var d := 0
		if event.is_action_pressed("turn_left") or event.is_action_pressed("ui_left"): d = -1
		elif event.is_action_pressed("turn_right") or event.is_action_pressed("ui_right"): d = 1
		elif event.is_action_pressed("move_forward") or event.is_action_pressed("ui_up"): d = -5
		elif event.is_action_pressed("move_back") or event.is_action_pressed("ui_down"): d = 5
		if d != 0:
			cursor = (cursor + d + 10) % 10
			_move()
		elif event.is_action_pressed("interact") and not ProtoInventory.slots[cursor].is_empty():
			_menu_open = true
			_menu_pick = 0
			_move()
	get_viewport().set_input_as_handled()


func _options() -> Array:
	var s: Dictionary = ProtoInventory.slots[cursor]
	if s.is_empty():
		return []
	var item: ProtoItem = s.item
	var o := []
	match item.kind:
		ProtoItem.Kind.WEAPON: o.append("UNEQUIP" if ProtoInventory.equipped == item.id else "EQUIP")
		_: o.append("USE")
	o.append("EXAMINE")
	if item.kind != ProtoItem.Kind.KEY:              # key items stay with you: the run must stay winnable
		o.append("DROP")
	o.append("BACK")
	return o


func choose(option: String) -> void:
	game.sfx("menu_select", -8.0)
	match option:
		"USE", "EQUIP", "UNEQUIP":
			get_tree().paused = false
			game.use_slot(cursor)
			get_tree().paused = visible       # a key at a door or the draft closes the screen
			_menu_open = false
		"DROP":
			game.drop_item(cursor)
			_menu_open = false
		"EXAMINE":
			_menu_open = false
			_set_examine(true)
		"BACK":
			_menu_open = false
	refresh()


func _move() -> void:
	game.sfx("menu_move", -10.0)
	refresh()


func refresh() -> void:
	if not visible:
		return
	var cond: String = game.player.condition()
	_cond.texture = load(UI + "ui_condition_%s_512x128.png" % cond)
	_cond_text.text = cond.to_upper()
	_cond_text.add_theme_color_override("font_color", {"fine": Color(0.4, 0.85, 0.45), "caution": Color(0.95, 0.75, 0.2), "danger": Color(0.9, 0.2, 0.15)}[cond])
	var st: float = game.player.stress
	_stress_bar.size.x = 634.0 * st / 100.0
	_stress_bar.color = Color(0.4, 0.75, 0.8).lerp(Color(0.85, 0.15, 0.2), st / 100.0)
	_trust.text = "TRUST  (CRIS)   %d / 10" % clampi(int(round(game.trust_cris / 10.0)), 1, 10)
	for k in 10:
		var s: Dictionary = ProtoInventory.slots[k]
		_slots[k].texture = null if s.is_empty() else (s.item as ProtoItem).icon
		_slots[k].get_parent().modulate = Color(1.0, 0.85, 0.5) if not s.is_empty() and (s.item as ProtoItem).id == ProtoInventory.equipped \
			else (Color.WHITE if not s.is_empty() else Color(0.55, 0.55, 0.6))
		_counts[k].text = ("x%d" % s.charges) if not s.is_empty() and (s.item as ProtoItem).charges > 1 else ""
	var row := cursor / 5
	var col := cursor % 5
	_cursor_rect.position = Vector2(900 + col * 174, 170 + row * 174)
	var sel: Dictionary = ProtoInventory.slots[cursor]
	var new_id := "" if sel.is_empty() else (sel.item as ProtoItem).id
	if new_id != _prev_id:
		_prev_id = new_id
		for c in _prev_pivot.get_children():
			c.queue_free()
		if new_id != "":
			_show_model(_prev_pivot, new_id)
	if sel.is_empty():
		_name.text = "(empty)"
		_kind.text = ""
		_desc.text = ""
	else:
		var item: ProtoItem = sel.item
		_name.text = item.display_name + ("   (EQUIPPED)" if ProtoInventory.equipped == item.id else "")
		_kind.text = {ProtoItem.Kind.HEAL: "RECOVERY", ProtoItem.Kind.BOOST: "BOOST", ProtoItem.Kind.WEAPON: "WEAPON",
			ProtoItem.Kind.KEY: "KEY ITEM"}[item.kind] + ("   -   %d LEFT" % sel.charges if item.charges > 1 else "")
		_desc.text = item.description
	_act_box.visible = _menu_open
	if _menu_open:
		var opts := _options()
		var lines := []
		for i in opts.size():
			lines.append(("▶  " if i == _menu_pick else "    ") + opts[i])
		_actions.text = "\n".join(lines)


# ---------------- examine ----------------

func _build_examine() -> void:
	_exam_root = ColorRect.new()
	(_exam_root as ColorRect).color = Color(0, 0, 0, 0.96)
	_exam_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_exam_root.visible = false
	add_child(_exam_root)
	var ex := _frame()
	_exam_root.add_child(ex)
	_exam_pivot = _viewer(ex, Vector2(560, 120), Vector2(800, 600), 3)
	_exam_title = _text("", 48, AMBER, Vector2(560, 740))
	ex.add_child(_exam_title)
	_exam_desc = _text("", 32, Color(0.85, 0.82, 0.78), Vector2(560, 805))
	_exam_desc.size = Vector2(900, 200)
	_exam_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ex.add_child(_exam_desc)
	ex.add_child(_text("[E] back", 24, Color(0.6, 0.6, 0.62), Vector2(560, 990)))


## A small lit 3D stage in a box (low resolution, like the game). Returns the pivot to put a model on.
func _viewer(parent: Control, pos: Vector2, size: Vector2, shrink: int) -> Node3D:
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.stretch_shrink = shrink
	svc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	svc.position = pos
	svc.size = size
	parent.add_child(svc)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	svc.add_child(vp)
	var w := Node3D.new()
	vp.add_child(w)
	var cam := Camera3D.new()
	cam.fov = 30.0
	w.add_child(cam)
	cam.position = Vector3(0, 0.12, 0.75)
	cam.look_at(Vector3(0, 0.05, 0))
	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.9, 0.75)
	key.light_energy = 1.4
	key.rotation_degrees = Vector3(-40, 30, 0)
	w.add_child(key)
	var rim := OmniLight3D.new()
	rim.light_color = Color(0.4, 0.8, 0.9)
	rim.light_energy = 1.0
	rim.position = Vector3(-0.4, 0.3, -0.4)
	w.add_child(rim)
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.3, 0.3, 0.35)
	var we := WorldEnvironment.new()
	we.environment = e
	w.add_child(we)
	var pivot := Node3D.new()
	w.add_child(pivot)
	return pivot


func _set_examine(on: bool) -> void:
	_examining = on
	_exam_root.visible = on
	for c in _exam_pivot.get_children():
		c.queue_free()
	if not on:
		return
	var s: Dictionary = ProtoInventory.slots[cursor]
	if s.is_empty():
		_set_examine(false)
		return
	var item: ProtoItem = s.item
	_show_model(_exam_pivot, item.id)
	_exam_title.text = item.display_name
	_exam_desc.text = item.description


## The item's model, scaled to about 0.3 m and centred on the pivot.
func _show_model(pivot: Node3D, id: String) -> void:
	var model := ProtoItemModels.make(id)
	# fit the model to the view: scale its bounds to about 0.3 m and centre it
	var aabb := AABB()
	var first := true
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var b := mi.transform * mi.get_aabb()
		aabb = b if first else aabb.merge(b)
		first = false
	var size := maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
	var sc := 0.3 / maxf(size, 0.001)
	model.scale = Vector3.ONE * sc
	model.position = -aabb.get_center() * sc + Vector3(0, 0.05, 0)
	model.rotation.x = deg_to_rad(20.0) if id in ["h200_access_card", "paper_draft", "lab_key", "usb_stick", "red_pen"] else 0.0
	pivot.add_child(model)


## For the attract run: open the screen, select an item, examine it, equip or use it, close.
func auto_show(id: String, then: String) -> void:
	toggle()
	await get_tree().create_timer(0.8, true, false, true).timeout
	var k := ProtoInventory.slot_of(id)
	while cursor != k and k >= 0:
		cursor = (cursor + 1) % 10
		_move()
		await get_tree().create_timer(0.25, true, false, true).timeout
	_set_examine(true)
	await get_tree().create_timer(3.0, true, false, true).timeout
	_set_examine(false)
	if then != "":
		_menu_open = true
		_menu_pick = _options().find(then)
		_move()
		await get_tree().create_timer(0.8, true, false, true).timeout
		choose(then)
		await get_tree().create_timer(1.2, true, false, true).timeout
	toggle()


## A 1920x1080 frame kept in the middle of the screen at any aspect ratio.
func _frame() -> Control:
	var f := Control.new()
	f.set_anchors_preset(Control.PRESET_CENTER)
	f.offset_left = -960; f.offset_right = 960; f.offset_top = -540; f.offset_bottom = 540
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return f


func _text(t: String, size: int, color: Color, pos := Vector2.ZERO) -> Label:
	var l := Label.new()
	l.text = t
	l.position = pos
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
