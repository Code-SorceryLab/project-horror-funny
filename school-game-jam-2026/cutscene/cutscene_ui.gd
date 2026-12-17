class_name CutsceneUI
extends CanvasLayer
## The cutscene's screen layer, built in code: dialogue box with typewriter text, choices, letterbox bars, fade, flash, caption.
## Cutscene makes one for you; you do not need to add it to a scene.

signal skip_requested
signal _advance
signal _picked(index: int)

const FONT_PATH := "res://assets/fonts/veteran typewriter.ttf"
const AMBER := Color(0.86, 0.72, 0.42)
const BLOOD := Color(0.78, 0.06, 0.05)

var _font: Font
var _box: PanelContainer
var _name: Label
var _text: RichTextLabel
var _arrow: Label
var _choices: VBoxContainer
var _fade: ColorRect
var _flash: ColorRect
var _bars: Array[ColorRect] = []
var _caption: Label
var _typing := false
var _choosing := false
var _blip: AudioStreamPlayer
var _line: AudioStreamPlayer   # recorded voice line
var _ui_sound: AudioStreamPlayer
## Sounds the box uses (set by Cutscene): blips per style, and menu move / select.
var blips: Dictionary = {}
var menu_move: AudioStream
var menu_select: AudioStream


func _init() -> void:
	layer = 10


func _ready() -> void:
	_font = load(FONT_PATH) if ResourceLoader.exists(FONT_PATH) else null
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	for top in [true, false]:
		var b := ColorRect.new()
		b.color = Color.BLACK
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.anchor_right = 1.0
		b.anchor_top = 0.0 if top else 1.0
		b.anchor_bottom = b.anchor_top
		root.add_child(b)
		_bars.append(b)
	_box = PanelContainer.new()
	_box.anchor_left = 0.1; _box.anchor_right = 0.9; _box.anchor_top = 1.0; _box.anchor_bottom = 1.0
	_box.offset_top = -330; _box.offset_bottom = -140
	_box.add_theme_stylebox_override("panel", _panel_style(Color(0.02, 0.02, 0.03, 0.88), Color(0.45, 0.4, 0.32)))
	_box.visible = false
	root.add_child(_box)
	var v := VBoxContainer.new()
	_box.add_child(v)
	_name = _label(32, AMBER)
	v.add_child(_name)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.add_theme_font_size_override("normal_font_size", 40)
	if _font: _text.add_theme_font_override("normal_font", _font)
	_text.add_theme_color_override("default_color", Color(0.9, 0.88, 0.84))
	v.add_child(_text)
	_text.install_effect(GlitchText.new())
	_blip = AudioStreamPlayer.new(); _blip.volume_db = -8.0; add_child(_blip)
	_line = AudioStreamPlayer.new(); add_child(_line)
	_ui_sound = AudioStreamPlayer.new(); _ui_sound.volume_db = -6.0; add_child(_ui_sound)
	_arrow = _label(30, AMBER)
	_arrow.text = "▼"
	_arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(_arrow)
	_choices = VBoxContainer.new()
	_choices.anchor_left = 0.3; _choices.anchor_right = 0.7; _choices.anchor_top = 1.0; _choices.anchor_bottom = 1.0
	_choices.offset_top = -560; _choices.offset_bottom = -350
	_choices.alignment = BoxContainer.ALIGNMENT_END
	_choices.add_theme_constant_override("separation", 10)
	root.add_child(_choices)
	_flash = _full_rect(root, Color(0, 0, 0, 0))
	_fade = _full_rect(root, Color(0, 0, 0, 0))
	_caption = _label(64, Color(0.85, 0.8, 0.75))      # above the fade, so it shows on a black screen
	_caption.set_anchors_preset(Control.PRESET_FULL_RECT)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.modulate.a = 0.0
	root.add_child(_caption)


func _process(_delta: float) -> void:
	_arrow.modulate.a = 0.0 if _typing or not _box.visible else (0.4 + 0.6 * absf(sin(Time.get_ticks_msec() / 300.0)))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		skip_requested.emit()
		_advance.emit()
	elif not _choosing and (event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)):
		_advance.emit()


# ---------------- used by Cutscene ----------------

## line_audio: a recorded voice line. It replaces the blips, and the text types at the speed of the voice.
func say(who: String, line: String, style: String, auto: bool, voice: AudioStream = null, line_audio: AudioStream = null) -> void:
	_box.visible = true
	_name.text = who.to_upper()
	_name.add_theme_color_override("font_color", BLOOD if style == "possessed" else (Color(0.6, 0.6, 0.62) if style == "whisper" else AMBER))
	_text.add_theme_font_size_override("normal_font_size", 32 if style == "whisper" else 40)
	match style:
		"possessed": _text.text = "[shake rate=20.0 level=6][glitch amount=0.07 rate=8][color=#e8d6cf]%s[/color][/glitch][/shake]" % line
		"uneasy": _text.text = "[glitch amount=0.04 rate=5]%s[/glitch]" % line
		"whisper": _text.text = "[color=#9a9a9e][glitch amount=0.05 rate=3]%s[/glitch][/color]" % line
		_: _text.text = line
	_text.visible_characters = 0
	await get_tree().process_frame
	var total := _text.get_total_character_count()
	var plain := _text.get_parsed_text()
	var speed: float = {"possessed": 20.0, "whisper": 16.0, "uneasy": 34.0}.get(style, 42.0)
	if line_audio:
		speed = total / maxf(line_audio.get_length() * 0.85, 0.3)
		_line.stream = line_audio
		_line.play()
	var blip: AudioStream = voice if voice else blips.get(style, blips.get("", null))
	var alt: AudioStream = blips.get("possessed_alt", null)
	_typing = true
	var state := {"cut": false}          # lambdas copy locals, so the flag lives in a dictionary
	var on_advance := func(): state.cut = true
	_advance.connect(on_advance)
	var shown := 0
	while shown < total and not state.cut:
		var wait := 1.0 / speed
		if style == "possessed":
			# it does not speak fluently: it stalls, rushes, and sometimes takes letters back
			var r := randf()
			if r < 0.07: wait += randf_range(0.25, 0.7)
			elif r < 0.11 and shown > 3:
				shown -= randi_range(1, 3); _text.visible_characters = shown
				await get_tree().create_timer(0.12).timeout
			elif r < 0.30: wait *= 0.35
		await get_tree().create_timer(wait).timeout
		shown += 1
		_text.visible_characters = shown
		var ch := plain.substr(shown - 1, 1) if shown - 1 < plain.length() else " "
		if not line_audio and ch.strip_edges() != "" and ch not in ".,!?" and (shown % 2 == 0 or style == "possessed"):
			var st: AudioStream = alt if (style == "possessed" and alt and randf() < 0.5) else blip
			if st:
				_blip.stream = st
				_blip.pitch_scale = randf_range(0.6, 1.35) if style == "possessed" else randf_range(0.95, 1.05)
				_blip.play()
	_advance.disconnect(on_advance)
	_text.visible_characters = -1
	_typing = false
	if auto:
		while _line.playing: await get_tree().process_frame
		await get_tree().create_timer(0.5 if line_audio else 0.8 + line.length() * 0.03).timeout
	else:
		await _advance
	if line_audio: _line.stop()
	_box.visible = false   # each line leaves the screen once read


func choose(options: Array) -> int:
	_build_choices(options)
	_choosing = true
	var pick: int = await _picked
	_choosing = false
	_clear_choices()
	return pick


func show_choices_auto(options: Array, pick: int) -> void:
	_build_choices(options)
	await get_tree().create_timer(0.9).timeout
	(_choices.get_child(pick) as Button).grab_focus()
	await get_tree().create_timer(0.6).timeout
	_clear_choices()


func caption(line: String, seconds: float) -> void:
	_box.visible = false
	_caption.text = line
	var t := create_tween()
	t.tween_property(_caption, "modulate:a", 1.0, 0.6)
	t.tween_interval(max(seconds - 1.2, 0.1))
	t.tween_property(_caption, "modulate:a", 0.0, 0.6)
	await t.finished


func fade(alpha: float, seconds: float, color := Color.BLACK) -> void:
	_box.visible = false if alpha >= 1.0 else _box.visible
	_fade.color = Color(color.r, color.g, color.b, _fade.color.a)
	var t := create_tween()
	t.tween_property(_fade, "color:a", alpha, seconds)
	await t.finished


func black() -> void:
	_fade.color = Color(0, 0, 0, 1)


func flash(color: Color, seconds: float) -> void:
	_flash.color = Color(color.r, color.g, color.b, 0.85)
	create_tween().tween_property(_flash, "color:a", 0.0, seconds)


func letterbox(on: bool) -> void:
	var h := 110.0 if on else 0.0
	var t := create_tween().set_parallel()
	t.tween_property(_bars[0], "offset_bottom", h, 0.6)
	t.tween_property(_bars[1], "offset_top", -h, 0.6)
	if not on: _box.visible = false


# ---------------- helpers ----------------

func _build_choices(options: Array) -> void:
	_clear_choices()
	for i in options.size():
		var b := Button.new()
		b.text = "▸  " + str(options[i])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 36)
		if _font: b.add_theme_font_override("font", _font)
		b.add_theme_stylebox_override("normal", _panel_style(Color(0.03, 0.03, 0.04, 0.9), Color(0.25, 0.23, 0.2)))
		b.add_theme_stylebox_override("hover", _panel_style(Color(0.08, 0.06, 0.05, 0.95), AMBER))
		b.add_theme_stylebox_override("focus", _panel_style(Color(0.08, 0.06, 0.05, 0.95), AMBER))
		b.add_theme_stylebox_override("pressed", _panel_style(Color(0.15, 0.03, 0.03, 0.95), BLOOD))
		b.add_theme_color_override("font_color", Color(0.85, 0.82, 0.78))
		b.add_theme_color_override("font_focus_color", AMBER)
		b.pressed.connect(func(): _play_ui(menu_select); _picked.emit(i))
		b.focus_entered.connect(func(): _play_ui(menu_move))
		_choices.add_child(b)
	(_choices.get_child(0) as Button).grab_focus()


func _play_ui(st: AudioStream) -> void:
	if st:
		_ui_sound.stream = st
		_ui_sound.play()


func _clear_choices() -> void:
	for c in _choices.get_children(): c.queue_free()


func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if _font: l.add_theme_font_override("font", _font)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _full_rect(parent: Control, color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


func _panel_style(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_content_margin_all(22)
	s.content_margin_left = 30
	return s
