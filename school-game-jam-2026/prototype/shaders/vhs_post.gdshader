shader_type canvas_item;
// Full-screen VHS / PS1 pass over the 3D view (drawn above the world, under the text):
// samples on a low-res pixel grid, cuts the colour depth with ordered dither, bleeds the colour sideways,
// adds tape wobble, tracking bands, grain, scanlines and a vignette. All values are uniforms so scenes can push it.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform vec2 virtual_res = vec2(640.0, 360.0);
uniform float color_levels = 24.0;      // per channel (PS1 had 32)
uniform float dither = 1.0;
uniform float bleed = 1.2;              // chroma shift in virtual pixels
uniform float wobble = 0.6;             // horizontal tape wobble in virtual pixels
uniform float tracking = 0.0;           // 0..1 tracking band strength (scares, logo)
uniform float grain = 0.06;
uniform float scanlines = 0.18;
uniform float vignette = 0.75;
uniform float corner = 0.035;           // rounded CRT corners (video research: the old tube screen)
uniform float stress = 0.0;             // 0..1, from the game: darker edges, more grain
uniform float fade_to_noise = 0.0;      // 0..1 replaces the image with tape snow
uniform bool mono = false;              // black-and-white tape
uniform float darkness = 0.18;          // pushes the mid-tones down (a dark, dreadful picture)
uniform float nightvision = 0.0;        // 0..1 the camcorder's green night mode

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

const float BAYER[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void fragment() {
	vec2 uv = SCREEN_UV;
	float t = TIME;
	float line = floor(uv.y * virtual_res.y);
	// tape wobble: slow sine plus a rare jitter per line
	float wob = sin(line * 0.11 + t * 2.3) * 0.25 + (hash(vec2(line, floor(t * 30.0))) - 0.5) * 0.3;
	uv.x += wob * wobble / virtual_res.x;
	// tracking band: a bright noisy band that rolls up the screen
	float band_y = fract(1.0 - t * 0.23);
	float band = smoothstep(0.06, 0.0, abs(uv.y - band_y)) * tracking;
	uv.x += band * (hash(vec2(line, t)) - 0.5) * 0.04;
	vec2 px = floor(uv * virtual_res);
	vec2 c = (px + 0.5) / virtual_res;
	vec2 sh = vec2(bleed / virtual_res.x, 0.0);
	vec3 col = vec3(texture(screen_tex, c + sh).r, texture(screen_tex, c).g, texture(screen_tex, c - sh).b);
	col = pow(max(col, vec3(0.0)), vec3(1.0 + darkness));
	// ordered dither then colour cut
	float d = (BAYER[int(mod(px.y, 4.0)) * 4 + int(mod(px.x, 4.0))] / 16.0 - 0.5) * dither;
	col = floor(col * color_levels + d + 0.5) / color_levels;
	// grain, more with stress
	float g = hash(px + fract(t * 7.3) * 91.0) - 0.5;
	col += g * (grain + stress * 0.08);
	col += band * (hash(px * 1.7 + t) * 0.5);
	// scanlines at the output resolution
	col *= 1.0 - scanlines * (0.5 + 0.5 * sin(FRAGCOORD.y * 3.14159));
	// vignette, stronger with stress
	vec2 q = SCREEN_UV - 0.5;
	col *= 1.0 - smoothstep(0.35, 0.85, length(q * vec2(1.0, 0.8))) * (vignette + stress * 0.35);
	if (mono) { col = vec3(dot(col, vec3(0.299, 0.587, 0.114))); }
	if (nightvision > 0.0) {
		float lum = dot(col, vec3(0.299, 0.587, 0.114));
		vec3 nv = pow(clamp(lum * 3.2, 0.0, 1.0), 0.8) * vec3(0.42, 1.0, 0.5) + (hash(px * 0.7 + fract(t * 13.0) * 37.0) - 0.5) * 0.16;
		col = mix(col, nv, nightvision);
	}
	vec3 snow = vec3(hash(px + floor(t * 40.0)));
	col = mix(col, snow * 0.8, fade_to_noise);
	vec2 cq = abs(SCREEN_UV - 0.5) - (0.5 - corner);
	col *= 1.0 - smoothstep(-0.004, 0.0015, length(max(cq * vec2(1.0, 0.5625 / 0.5625), 0.0)) - corner);
	COLOR = vec4(col, 1.0);
}
