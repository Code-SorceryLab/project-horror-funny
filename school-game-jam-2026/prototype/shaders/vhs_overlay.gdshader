shader_type canvas_item;
// Light pass over everything (text too): grain and scanlines only, so text stays sharp.
uniform float grain = 0.035;
uniform float scanlines = 0.08;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	float s = scanlines * (0.5 + 0.5 * sin(FRAGCOORD.y * 3.14159));
	float g = (hash(floor(FRAGCOORD.xy / 3.0) + fract(TIME * 9.1) * 57.0) - 0.5) * grain;
	COLOR = vec4(vec3(g < 0.0 ? 0.0 : 1.0), abs(g) + s * 0.6);
}
