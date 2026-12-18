shader_type spatial;
// PS1-style surface for the prototype rooms and props: world-space box UVs (no UV work on boxes),
// vertex snapping to a low-res grid, affine texture warp, Gouraud (per-vertex) lighting, nearest filtering.
render_mode vertex_lighting, cull_back, specular_disabled;

uniform sampler2D tex : source_color, filter_nearest, repeat_enable;
uniform bool has_tex = true;
uniform vec4 tint : source_color = vec4(1.0);
uniform float meters_per_tile = 1.0;     // world size of one texture repeat
uniform bool local_uv = false;           // use the mesh UVs (signs, posters) instead of world box UVs
uniform vec3 emission : source_color = vec3(0.0);
uniform float emission_energy = 0.0;
uniform float snap_res = 320.0;          // vertical grid size for the vertex snap (smaller = more wobble)
uniform float affine = 0.6;              // 0 = perspective-correct, 1 = full PS1 warp

varying vec3 uvw;

void vertex() {
	vec2 uv = UV;
	if (!local_uv) {
		vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 n = abs((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
		uv = (n.x > n.y && n.x > n.z) ? wp.zy : ((n.y > n.z) ? wp.xz : wp.xy);
		uv = vec2(uv.x, -uv.y) / meters_per_tile;
	}
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec2 grid = vec2(snap_res * VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, snap_res) * 0.5;
	POSITION.xy = round(POSITION.xy / POSITION.w * grid) / grid * POSITION.w;
	float w = mix(1.0, POSITION.w, affine);
	uvw = vec3(uv * w, w);
}

void fragment() {
	vec2 uv = uvw.xy / uvw.z;
	vec4 c = has_tex ? texture(tex, uv) * tint : tint;
	ALBEDO = c.rgb;
	ROUGHNESS = 1.0;
	EMISSION = emission * emission_energy * (has_tex ? texture(tex, uv).rgb : vec3(1.0));
}
