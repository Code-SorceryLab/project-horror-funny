shader_type spatial;
// Possession look for an NPC surface (set up by Cutscene.possess): pale, darker skin, the possessed face texture,
// glowing pupils from a mask, and a jittering surface. possession goes 0..1.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform sampler2D possessed_tex : source_color, filter_linear_mipmap;
uniform sampler2D glow_tex : hint_default_black, filter_linear;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform bool has_tex = false;
uniform bool has_possessed = false;
uniform float possession : hint_range(0.0, 1.0) = 0.0;
uniform float jitter : hint_range(0.0, 1.0) = 0.0;
uniform vec3 glow_color : source_color = vec3(1.0, 0.12, 0.04);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	if (jitter > 0.0) {
		float t = floor(TIME * 18.0);
		VERTEX += NORMAL * (hash(vec2(t, VERTEX.y * 41.0 + VERTEX.x * 13.0)) - 0.5) * 0.008 * jitter * step(0.82, hash(vec2(t, 7.0)));
	}
}

void fragment() {
	vec4 base = has_tex ? texture(albedo_tex, UV) * albedo_color : albedo_color;
	if (has_possessed) {
		base.rgb = mix(base.rgb, texture(possessed_tex, UV).rgb, smoothstep(0.15, 0.6, possession));
	}
	float grey = dot(base.rgb, vec3(0.299, 0.587, 0.114));
	vec3 pale = mix(base.rgb, vec3(grey) * vec3(0.80, 0.86, 0.96), 0.7 * possession);
	ALBEDO = pale * (1.0 - 0.3 * possession);
	ROUGHNESS = 0.9;
	float flick = 0.7 + 0.3 * sin(TIME * 23.0) * sin(TIME * 6.3);
	EMISSION = has_possessed ? glow_color * texture(glow_tex, UV).r * smoothstep(0.4, 0.9, possession) * 4.0 * flick : vec3(0.0);
}
