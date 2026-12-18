shader_type spatial;
// PS1-style character surface: the model's own texture, vertex snapping, Gouraud lighting.
// possession 0..1 turns the skin pale and adds a green alien glow at the edges and in the eyes (if a mask is set).
render_mode vertex_lighting, specular_disabled;

uniform sampler2D albedo_tex : source_color, filter_nearest_mipmap;
uniform bool has_tex = false;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D possessed_tex : source_color, filter_nearest_mipmap;
uniform bool has_possessed = false;
uniform sampler2D glow_tex : hint_default_black, filter_linear;
uniform float possession : hint_range(0.0, 1.0) = 0.0;
uniform float jitter : hint_range(0.0, 1.0) = 0.0;
uniform vec3 glow_color : source_color = vec3(0.35, 1.0, 0.4);
uniform float snap_res = 320.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	if (jitter > 0.0) {
		float t = floor(TIME * 18.0);
		VERTEX += NORMAL * (hash(vec2(t, VERTEX.y * 41.0 + VERTEX.x * 13.0)) - 0.5) * 0.01 * jitter * step(0.8, hash(vec2(t, 7.0)));
	}
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec2 grid = vec2(snap_res * VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, snap_res) * 0.5;
	POSITION.xy = round(POSITION.xy / POSITION.w * grid) / grid * POSITION.w;
}

void fragment() {
	vec4 base = has_tex ? texture(albedo_tex, UV) * albedo_color : albedo_color;
	if (has_possessed) {
		base.rgb = mix(base.rgb, texture(possessed_tex, UV).rgb, smoothstep(0.15, 0.6, possession));
	}
	float grey = dot(base.rgb, vec3(0.299, 0.587, 0.114));
	vec3 pale = mix(base.rgb, vec3(grey) * vec3(0.78, 0.92, 0.82), 0.7 * possession);
	ALBEDO = pale * (1.0 - 0.3 * possession);
	ROUGHNESS = 1.0;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float flick = 0.75 + 0.25 * sin(TIME * 23.0) * sin(TIME * 6.3);
	float eyes = has_possessed ? texture(glow_tex, UV).r * 4.0 : 0.0;
	EMISSION = glow_color * (rim * 1.6 + eyes) * smoothstep(0.3, 0.9, possession) * flick;
}
