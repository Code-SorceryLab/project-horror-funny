@tool
class_name GlitchText
extends RichTextEffect
## [glitch amount=0.12 rate=8]text[/glitch]: letters flicker into corrupted symbols, flash red and jump a little.
## amount = share of letters glitched at a time (0..1), rate = how often the glitch moves (per second).

var bbcode := "glitch"

const SYMBOLS := "#%&@$?!*/\\<>|=+_~^"
const RED := Color(0.85, 0.08, 0.06)


func _process_custom_fx(fx: CharFXTransform) -> bool:
	var amount: float = fx.env.get("amount", 0.12)
	var rate: float = fx.env.get("rate", 8.0)
	var tick := int(fx.elapsed_time * rate)
	var h := absi(hash(Vector2i(fx.relative_index, tick)))
	if float(h % 1000) / 1000.0 < amount:
		var ts := TextServerManager.get_primary_interface()
		var c := SYMBOLS.unicode_at(h % SYMBOLS.length())
		var g := ts.font_get_glyph_index(fx.font, 1, c, 0)
		if g != 0: fx.glyph_index = g
		if h % 3 == 0: fx.color = RED
		fx.offset += Vector2(float(h % 7) - 3.0, float((h / 7) % 5) - 2.0)
	return true
