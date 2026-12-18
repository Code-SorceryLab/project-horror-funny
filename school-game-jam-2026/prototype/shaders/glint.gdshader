shader_type spatial;
// A pickup's glint: a warm 4-point star that faces the camera and pulses every 0.8 s,
// so items read from the fixed cameras in the dark rooms.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.827, 0.302, 1.0);   // #FFD34D
uniform float phase = 0.0;

void vertex() {
	// billboard: keep the position, face the view
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float pulse = pow(0.5 + 0.5 * sin(TIME * 7.854 + phase), 2.0);     // 0.8 s period, a short bright peak
	float star = exp(-abs(p.x) * 14.0) * exp(-abs(p.y) * 2.6) + exp(-abs(p.y) * 14.0) * exp(-abs(p.x) * 2.6);
	float core = exp(-dot(p, p) * 9.0);
	float a = clamp((star * 0.9 + core) * (0.25 + 0.75 * pulse), 0.0, 1.0);
	ALBEDO = tint.rgb * a * 1.6;
	ALPHA = a;
}
