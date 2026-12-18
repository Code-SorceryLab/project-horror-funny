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
		_slots.append(icon)
	_cursor_rect = TextureRect.new()
	_cursor_rect.texture = load(UI + "ui_cursor_128.png")
	_cursor_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cursor_rect.size = Vector2(160, 160)
	frame.add_child(_cursor_rect)
	_name = _text("", 40, AMBER, Vector2(900, 540))
	frame.add_child(_name)
	_desc = _text("", 30, Color(0.8, 0.78, 0.74), Vector2(900, 595))
	_desc.size = Vector2(880, 200)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	frame.add_child(_desc)
	_actions = _text("", 32, Color(0.9, 0.88, 0.84), Vector2(900, 780))
	frame.add_child(_actions)
	frame.add_child(_text("[Arrows] select    [E] choose    [Tab] close", 24, Color(0.45, 0.45, 0.47), Vector2(120, 990)))
	_build_examine()


func _process(delta: float) -> void:
	if not visible:
		return
	_ecg_sweep.position.x = 120.0 + fmod(Time.get_ticks_msec() / 1000.0 * 260.0, 640.0 - 90.0)
	if _examining and _exam_pivot:
		_exam_pivot.rotation.y += delta * 0.8


func toggle() -> void:
	if not visible and (game.busy or game.player.locked):
		return
	visible = not visible
	get_tree().paused = visible
	_menu_open = false
	_set_examine(false)
	game.sfx("menu_select", -8.0)
	if visible:
		refresh()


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
		ProtoItem.Kind.HEAL, ProtoItem.Kind.BOOST: o.append("USE")
		ProtoItem.Kind.WEAPON: o.append("UNEQUIP" if ProtoInventory.equipped == item.id else "EQUIP")
	o.append("EXAMINE")
	o.append("BACK")
	return o


func choose(option: String) -> void:
	game.sfx("menu_select", -8.0)
	match option:
		"USE", "EQUIP", "UNEQUIP":
			get_tree().paused = false
			game.use_slot(cursor)
			get_tree().paused = true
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
		_slots[k].get_parent().modulate = Color(1.0, 0.85, 0.5) if not s.is_empty() and (s.item as ProtoItem).id == ProtoInventory.equipped else Color.WHITE
	var row := cursor / 5
	var col := cursor % 5
	_cursor_rect.position = Vector2(900 + col * 174, 170 + row * 174)
	var sel: Dictionary = ProtoInventory.slots[cursor]
	if sel.is_empty():
		_name.text = ""
		_desc.text = ""
	else:
		var item: ProtoItem = sel.item
		_name.text = item.display_name + ("   (EQUIPPED)" if ProtoInventory.equipped == item.id else "") + ("   x%d" % sel.charges if item.charges > 1 else "")
		_desc.text = item.description
	if _menu_open:
		var opts := _options()
		var lines := []
		for i in opts.size():
			lines.append(("> " if i == _menu_pick else "   ") + opts[i])
		_actions.text = "\n".join(lines)
	else:
		_actions.text = ""


# ---------------- examine ----------------

func _build_examine() -> void:
	_exam_root = ColorRect.new()
	(_exam_root as ColorRect).color = Color(0, 0, 0, 0.96)
	_exam_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_exam_root.visible = false
	add_child(_exam_root)
	var ex := _frame()
	_exam_root.add_child(ex)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.stretch_shrink = 3
	svc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	svc.position = Vector2(560, 120)
	svc.size = Vector2(800, 600)
	ex.add_child(svc)
	_exam_vp = SubViewport.new()
	_exam_vp.own_world_3d = true
	_exam_vp.transparent_bg = true
	svc.add_child(_exam_vp)
	var w := Node3D.new()
	_exam_vp.add_child(w)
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
	_exam_pivot = Node3D.new()
	w.add_child(_exam_pivot)
	_exam_title = _text("", 48, AMBER, Vector2(560, 740))
	ex.add_child(_exam_title)
	_exam_desc = _text("", 32, Color(0.85, 0.82, 0.78), Vector2(560, 805))
	_exam_desc.size = Vector2(900, 200)
	_exam_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ex.add_child(_exam_desc)
	ex.add_child(_text("[E] back", 24, Color(0.45, 0.45, 0.47), Vector2(560, 990)))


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
	var model := ProtoItemModels.make(item.id)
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
	model.rotation.x = deg_to_rad(20.0) if item.id in ["h200_access_card", "paper_draft", "lab_key", "usb_stick", "red_pen"] else 0.0
	_exam_pivot.add_child(model)
	_exam_title.text = item.display_name
	_exam_desc.text = item.description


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
