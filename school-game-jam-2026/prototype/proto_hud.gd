class_name ProtoHud
extends CanvasLayer
## In-game text over the 3D view: the interact prompt, the place name, short messages, the 1-0 hotbar
## (it shows for a few seconds after a change), the picked-up item, and the camcorder overlay
## (drawn inside the low-res view, so it is as blocky as a real VHS on-screen display).

const FONT := preload("res://assets/fonts/veteran typewriter.ttf")
const SLOT := preload("res://assets/ui/ui_slot_128.png")

var game: Node
var _prompt: Label
var _place: Label
var _place_box: PanelContainer
var _toast: Label
var _sub: Label
var _sub_tween: Tween
var _stam_box: Control              # the stamina bar, bottom left, only while it is not full
var _stam_fill: ColorRect
var _hint_box: PanelContainer
var _hint: Label
var _bar: HBoxContainer
var _bar_hold := 0.0
var _pickup: TextureRect
var _osd_layer: CanvasLayer
var _osd_mode := ""
var _osd_tl: Label
var _osd_br: Label
var _osd_bl: Label
var _slots: Array[Dictionary] = []


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	_prompt = _label(30, Color(0.85, 0.82, 0.78, 0.9))
	_prompt.anchor_left = 0.5; _prompt.anchor_top = 1.0; _prompt.anchor_right = 0.5; _prompt.anchor_bottom = 1.0
	_prompt.offset_left = -500; _prompt.offset_top = -150; _prompt.offset_right = 500; _prompt.offset_bottom = -110
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_prompt)
	# the room card: a dark band with an amber edge, so the name reads on any wall
	_place_box = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.72)
	sb.border_color = Color(0.86, 0.72, 0.42)
	sb.border_width_left = 5
	sb.content_margin_left = 22; sb.content_margin_right = 28; sb.content_margin_top = 10; sb.content_margin_bottom = 12
	_place_box.add_theme_stylebox_override("panel", sb)
	_place_box.position = Vector2(70, 120)
	_place_box.modulate.a = 0.0
	_place_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_place_box)
	_place = _label(34, Color(0.95, 0.85, 0.6))
	_place.add_theme_constant_override("line_spacing", 4)
	_place_box.add_child(_place)
	# font colours stay opaque: the labels fade by modulate, or only their black shadow would show
	_toast = _label(30, Color(0.95, 0.93, 0.88))
	_toast.modulate.a = 0.0
	_toast.anchor_left = 0.5; _toast.anchor_top = 0.0; _toast.anchor_right = 0.5; _toast.anchor_bottom = 0.0
	_toast.offset_left = -700; _toast.offset_top = 330; _toast.offset_right = 700; _toast.offset_bottom = 370   # below the room card
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_constant_override("outline_size", 8)
	_toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	add_child(_toast)
	_sub = _label(40, Color(0.97, 0.95, 0.9))          # voiced lines, at the bottom like film subtitles
	_sub.modulate.a = 0.0
	_sub.anchor_left = 0.5; _sub.anchor_top = 1.0; _sub.anchor_right = 0.5; _sub.anchor_bottom = 1.0
	_sub.offset_left = -800; _sub.offset_top = -250; _sub.offset_right = 800; _sub.offset_bottom = -190
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.add_theme_constant_override("outline_size", 10)
	_sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	add_child(_sub)
	_bar = HBoxContainer.new()
	_bar.add_theme_constant_override("separation", 8)
	_bar.anchor_left = 0.5; _bar.anchor_top = 1.0; _bar.anchor_right = 0.5; _bar.anchor_bottom = 1.0
	_bar.offset_left = -516; _bar.offset_top = -112; _bar.offset_right = 516; _bar.offset_bottom = -16   # under the text box
	_bar.modulate.a = 0.0
	add_child(_bar)
	for k in 10:
		var slot := TextureRect.new()
		slot.texture = SLOT
		slot.custom_minimum_size = Vector2(96, 96)
		slot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_bar.add_child(slot)
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		icon.offset_left = 10; icon.offset_top = 10; icon.offset_right = -10; icon.offset_bottom = -10
		slot.add_child(icon)
		var shade := ColorRect.new()
		shade.color = Color(0, 0, 0, 0.65)
		shade.position = Vector2(4, 4)
		shade.size = Vector2(88, 0)
		slot.add_child(shade)
		var key := _label(20, Color(0.86, 0.72, 0.42))
		key.text = str((k + 1) % 10)
		key.position = Vector2(8, 2)
		slot.add_child(key)
		var count := _label(18, Color(0.9, 0.9, 0.9))
		count.position = Vector2(66, 68)
		slot.add_child(count)
		_slots.append({"icon": icon, "shade": shade, "count": count, "slot": slot})
	_pickup = TextureRect.new()
	_pickup.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pickup.anchor_left = 0.5; _pickup.anchor_top = 0.5; _pickup.anchor_right = 0.5; _pickup.anchor_bottom = 0.5
	_pickup.offset_left = -150; _pickup.offset_top = -240; _pickup.offset_right = 150; _pickup.offset_bottom = 60
	_pickup.visible = false
	add_child(_pickup)
	_stam_box = Control.new()
	_stam_box.anchor_top = 1.0; _stam_box.anchor_bottom = 1.0
	_stam_box.offset_left = 60; _stam_box.offset_top = -205; _stam_box.offset_right = 380; _stam_box.offset_bottom = -170
	_stam_box.modulate.a = 0.0
	_stam_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stam_box)
	var sl := _label(22, Color(0.9, 0.9, 0.88))
	sl.text = "STAMINA"
	_stam_box.add_child(sl)
	var sbg := ColorRect.new()
	sbg.color = Color(0, 0, 0, 0.7)
	sbg.position = Vector2(110, 8); sbg.size = Vector2(210, 14)
	_stam_box.add_child(sbg)
	_stam_fill = ColorRect.new()
	_stam_fill.position = Vector2(112, 10); _stam_fill.size = Vector2(206, 10)
	_stam_box.add_child(_stam_fill)
	# the tutorial card, top right: one thing to try at a time
	_hint_box = PanelContainer.new()
	var hs := StyleBoxFlat.new()
	hs.bg_color = Color(0, 0, 0, 0.78)
	hs.border_color = Color(0.4, 0.85, 0.5)
	hs.border_width_left = 5
	hs.content_margin_left = 20; hs.content_margin_right = 24; hs.content_margin_top = 12; hs.content_margin_bottom = 14
	_hint_box.add_theme_stylebox_override("panel", hs)
	_hint_box.anchor_left = 1.0; _hint_box.anchor_right = 1.0
	_hint_box.offset_left = -660; _hint_box.offset_right = -60; _hint_box.offset_top = 110
	_hint_box.modulate.a = 0.0
	_hint_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint_box)
	_hint = _label(28, Color(0.95, 0.95, 0.92))
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size = Vector2(556, 0)
	_hint_box.add_child(_hint)
	_build_osd()
	ProtoInventory.changed.connect(_refresh_bar)
	ProtoInventory.used.connect(func(_k): show_bar())


func _process(delta: float) -> void:
	_bar_hold -= delta
	_bar.modulate.a = lerpf(_bar.modulate.a, 1.0 if _bar_hold > 0.0 else 0.0, clampf(delta * 6.0, 0.0, 1.0))
	if game and _bar.modulate.a > 0.01:
		var left: float = ProtoInventory.cooldown_left(game.clock())
		for s in _slots:
			s.shade.size.y = 88.0 * clampf(left / 4.0, 0.0, 1.0)
	_update_osd()
	if game and game.player:
		var p: Node = game.player
		var full: bool = p.stamina >= p.STAMINA_MAX - 0.01
		_stam_box.modulate.a = lerpf(_stam_box.modulate.a, 0.0 if full else 1.0, clampf(delta * 5.0, 0.0, 1.0))
		_stam_fill.size.x = 206.0 * p.stamina / p.STAMINA_MAX
		_stam_fill.color = Color(0.9, 0.2, 0.15) if p.winded else Color(0.85, 0.82, 0.75)


func _unhandled_input(event: InputEvent) -> void:
	for k in 10:
		if event.is_action_pressed("slot_%d" % k):
			show_bar()


func set_prompt(text: String) -> void:
	_prompt.text = text


## The place name fades in at the top left on entering a room, then out.
func set_place(text: String) -> void:
	if text == "":
		return
	_place.text = text
	var t := create_tween()
	t.tween_property(_place_box, "modulate:a", 1.0, 0.4)
	t.tween_interval(3.0)
	t.tween_property(_place_box, "modulate:a", 0.0, 1.0)


func subtitle(who: String, text: String, seconds := 3.2) -> void:
	if text == "":
		return
	_sub.text = ("%s:  %s" % [who, text]) if who != "" else text
	if _sub_tween: _sub_tween.kill()
	_sub.modulate.a = 1.0
	_sub_tween = create_tween()
	_sub_tween.tween_interval(seconds)
	_sub_tween.tween_property(_sub, "modulate:a", 0.0, 0.6)


## The tutorial card: a title (green) and one line of what to do. "" hides it.
func set_hint(title: String, text := "") -> void:
	if title == "":
		create_tween().tween_property(_hint_box, "modulate:a", 0.0, 0.4)
		return
	_hint.text = "%s\n%s" % [title, text]
	_hint_box.modulate.a = 0.0
	create_tween().tween_property(_hint_box, "modulate:a", 1.0, 0.4)


func toast(text: String) -> void:
	_toast.text = text
	_toast.modulate.a = 1.0
	var t := create_tween()
	t.tween_interval(2.4)
	t.tween_property(_toast, "modulate:a", 0.0, 0.8)


func show_bar(seconds := 3.0) -> void:
	_bar_hold = seconds


func show_pickup(item: ProtoItem) -> void:
	_pickup.texture = item.icon
	_pickup.visible = true
	_pickup.scale = Vector2(0.6, 0.6)
	_pickup.pivot_offset = Vector2(150, 150)
	create_tween().tween_property(_pickup, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	show_bar(4.0)


func hide_pickup() -> void:
	_pickup.visible = false


func _refresh_bar() -> void:
	for k in 10:
		var s: Dictionary = ProtoInventory.slots[k]
		_slots[k].icon.texture = null if s.is_empty() else (s.item as ProtoItem).icon_small
		_slots[k].count.text = "" if s.is_empty() or (s.item as ProtoItem).charges <= 1 else "x%d" % s.charges
		_slots[k].slot.modulate = Color(1.0, 0.85, 0.5) if not s.is_empty() and (s.item as ProtoItem).id == ProtoInventory.equipped else Color.WHITE
	show_bar()


# ---------------- camcorder overlay ----------------

func _build_osd() -> void:
	_osd_layer = CanvasLayer.new()
	_osd_layer.layer = 2
	game.vp.add_child(_osd_layer)
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["VCR OSD Mono", "Courier New", "Menlo", "Monospace"])
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	var mk := func(corner: Vector2, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
		var l := Label.new()
		l.add_theme_font_override("font", f)
		l.add_theme_font_size_override("font_size", 16)
		l.add_theme_color_override("font_color", Color(0.95, 0.95, 0.95))
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
		l.add_theme_constant_override("shadow_offset_x", 1)
		l.add_theme_constant_override("shadow_offset_y", 1)
		# anchored to a corner of the low-res view, so it sits right at any aspect ratio
		l.anchor_left = corner.x; l.anchor_right = corner.x; l.anchor_top = corner.y; l.anchor_bottom = corner.y
		l.offset_left = 22.0 if corner.x == 0.0 else -262.0
		l.offset_right = l.offset_left + 240.0
		l.offset_top = 14.0 if corner.y == 0.0 else -44.0
		l.offset_bottom = l.offset_top + 40.0
		l.vertical_alignment = VERTICAL_ALIGNMENT_TOP if corner.y == 0.0 else VERTICAL_ALIGNMENT_BOTTOM
		l.horizontal_alignment = align
		_osd_layer.add_child(l)
		return l
	_osd_tl = mk.call(Vector2(0, 0))
	_osd_bl = mk.call(Vector2(0, 1))
	_osd_br = mk.call(Vector2(1, 1), HORIZONTAL_ALIGNMENT_RIGHT)
	osd("")


## "rec" (the camcorder records: intro), "play" (the tape plays back: the game), or "" (off).
func osd(mode: String) -> void:
	_osd_mode = mode
	_osd_layer.visible = mode != ""


func _update_osd() -> void:
	if _osd_mode == "":
		return
	var blink := int(Time.get_ticks_msec() / 500) % 2 == 0
	var c: float = game.clock() if game else 0.0
	if _osd_mode == "rec":
		_osd_tl.text = ("REC  ●" if blink else "REC") + "   SP"
		var m := 52 + int(c / 60.0)
		_osd_br.text = "PM 4:%02d\nOCT.24 2026" % mini(m, 59)
		_osd_bl.text = ""
	else:
		_osd_tl.text = "PLAY  ▶"
		var mins := 58 + int(c / 30.0)            # the night runs fast on tape
		var h := 11 + mins / 60
		_osd_br.text = "%s %d:%02d\nOCT.24 2026" % ["PM" if h < 12 else "AM", 12 if h % 12 == 0 else h % 12, mins % 60]
		_osd_bl.text = "%d:%02d:%02d" % [int(c / 3600.0), int(c / 60.0) % 60, int(c) % 60]


func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
