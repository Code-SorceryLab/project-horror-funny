class_name ProtoOptions
extends CanvasLayer
## The SETTINGS screen, from the title menu or Esc in the game: 4 volumes, brightness, controls,
## subtitles, the tape filter, full screen and window size. Each change applies at once and is saved.
## Keys: Up/Down choose a row, Left/Right change it, Enter toggles, Esc or Tab goes back.

signal closed

const AMBER := Color(1.0, 0.85, 0.5)
const TEXT := Color(0.82, 0.8, 0.76)

var game: Node
var _rows: Array[Dictionary] = []      # {label, control, kind, key, get, set}
var _box: VBoxContainer


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bg := ColorRect.new()
	bg.color = Color(0.008, 0.01, 0.014, 0.94)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 10)
	_box.anchor_left = 0.5; _box.anchor_right = 0.5; _box.anchor_top = 0.0; _box.anchor_bottom = 0.0
	_box.offset_left = -520; _box.offset_right = 520; _box.offset_top = 90
	add_child(_box)
	var head := _label("SETTINGS", 64, AMBER)
	_box.add_child(head)
	_box.add_child(_gap(14))
	_slider("MASTER VOLUME", "master")
	_slider("MUSIC", "music")
	_slider("SOUND EFFECTS", "sfx")
	_slider("VOICES", "voice")
	_slider("BRIGHTNESS", "brightness")
	_cycle("CONTROLS", func(): return {"modern": "MODERN (move where you press)", "tank": "TANK (classic)"}[game.controls],
		func(_d: int): game.controls = "tank" if game.controls == "modern" else "modern")
	_cycle("SUBTITLES", func(): return "ON" if game.subtitles else "OFF", func(_d: int): game.subtitles = not game.subtitles)
	_cycle("SCARE FLASHES", func(): return "ON" if game.flashes else "OFF", func(_d: int): game.flashes = not game.flashes)
	_cycle("TAPE FILTER", func(): return game.filter_mode.to_upper(), func(d: int):
		var modes := ["vhs", "mono", "clean"]
		game.apply_filter(modes[posmod(modes.find(game.filter_mode) + d, 3)]))
	_cycle("DISPLAY", func(): return "FULL SCREEN" if game.fullscreen else "WINDOW", func(_d: int): game.set_fullscreen(not game.fullscreen))
	_cycle("WINDOW SIZE", func(): return "%d x %d" % [game.window_size.x, game.window_size.y], func(d: int):
		var sizes: Array = game.WINDOW_SIZES
		game.set_window_size(sizes[posmod(sizes.find(game.window_size) + d, sizes.size())]))
	_box.add_child(_gap(10))
	var back := _button("BACK")
	back.pressed.connect(close)
	_rows.append({"control": back, "kind": "back"})
	_box.add_child(back)
	_box.add_child(_gap(16))
	_box.add_child(_label("[Up / Down]  choose      [Left / Right]  change      [Esc]  back", 22, Color(0.55, 0.55, 0.57)))
	(_rows[0].control as Control).grab_focus()


func close() -> void:
	game.save_settings()
	closed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventJoypadButton) or not event.is_pressed():
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("status"):
		get_viewport().set_input_as_handled()
		close()
		return
	var focus := get_viewport().gui_get_focus_owner()
	for r in _rows:
		if r.control != focus or r.kind != "cycle":
			continue
		var d := 0
		if event.is_action_pressed("ui_left") or event.is_action_pressed("turn_left"):
			d = -1
		elif event.is_action_pressed("ui_right") or event.is_action_pressed("turn_right"):
			d = 1
		if d != 0:
			_change(r, d)
			get_viewport().set_input_as_handled()


func _change(r: Dictionary, d: int) -> void:
	r.set.call(d)
	(r.control as Button).text = "<  %s  >" % r.get.call()
	game.sfx("menu_move", -12.0)
	game.save_settings()


func _slider(title: String, key: String) -> void:
	var row := HBoxContainer.new()
	var l := _label(title, 34, TEXT)
	l.custom_minimum_size = Vector2(430, 0)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.custom_minimum_size = Vector2(460, 40)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value = game.get_option(key)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.16, 0.16, 0.18)
	track.content_margin_top = 6; track.content_margin_bottom = 6
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.62, 0.48, 0.22)
	var fill_hi := fill.duplicate()
	fill_hi.bg_color = AMBER
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill_hi)
	s.add_theme_stylebox_override("focus", _focus_box())
	s.value_changed.connect(func(v: float):
		game.set_option(key, v)
		game.sfx("menu_move", -16.0, 0.8 + v * 0.4))
	s.focus_entered.connect(func(): l.add_theme_color_override("font_color", AMBER))
	s.focus_exited.connect(func(): l.add_theme_color_override("font_color", TEXT))
	row.add_child(s)
	var pct := _label("", 28, TEXT)
	pct.custom_minimum_size = Vector2(90, 0)
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pct.text = "%d%%" % roundi(s.value * 100.0)
	s.value_changed.connect(func(v: float): pct.text = "%d%%" % roundi(v * 100.0))
	row.add_child(pct)
	_box.add_child(row)
	_rows.append({"control": s, "kind": "slider", "key": key})


func _cycle(title: String, get_text: Callable, set_value: Callable) -> void:
	var row := HBoxContainer.new()
	var l := _label(title, 34, TEXT)
	l.custom_minimum_size = Vector2(430, 0)
	row.add_child(l)
	var b := _button("<  %s  >" % get_text.call())
	b.custom_minimum_size = Vector2(560, 0)
	var r := {"control": b, "kind": "cycle", "get": get_text, "set": set_value}
	b.pressed.connect(func(): _change(r, 1))
	b.focus_entered.connect(func(): l.add_theme_color_override("font_color", AMBER))
	b.focus_exited.connect(func(): l.add_theme_color_override("font_color", TEXT))
	row.add_child(b)
	_box.add_child(row)
	_rows.append(r)


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", ProtoKit.FONT)
	b.add_theme_font_size_override("font_size", 32)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_focus_color", AMBER)
	b.add_theme_color_override("font_hover_color", AMBER)
	b.add_theme_stylebox_override("focus", _focus_box())
	b.focus_entered.connect(func(): game.sfx("menu_move", -14.0))
	return b


func _focus_box() -> StyleBoxFlat:
	var f := StyleBoxFlat.new()
	f.draw_center = false
	f.border_color = AMBER
	f.border_width_left = 4
	f.content_margin_left = 10
	return f


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", ProtoKit.FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _gap(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c
