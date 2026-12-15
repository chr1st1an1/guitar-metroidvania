// Full-screen grade over the world (backdrop + room), under the HUD: stepped pixel-art vignette,
// split toning (cool violet shadows, warm forge highlights); `pulse` (beat flash) is unused for now.
// Tuning in Cfg.LIGHTING; the beat pulse is driven by VerticalSlice._on_beat.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float vignette = 0.45;
uniform float vignette_steps = 5.0;
uniform vec4 shadow_tint : source_color = vec4(0.42, 0.36, 0.62, 1.0);
uniform vec4 highlight_tint : source_color = vec4(1.0, 0.72, 0.45, 1.0);
uniform float grade = 0.2;
uniform float pulse = 0.0;
uniform float pulse_strength = 0.05;

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float l = luma(c);
	// Split toning that keeps the brightness: tint / luma(tint).
	vec3 tone = mix(shadow_tint.rgb, highlight_tint.rgb, smoothstep(0.08, 0.55, l));
	tone /= max(luma(tone), 0.01);
	c *= mix(vec3(1.0), tone, grade);
	// Stepped vignette (hard bands read as pixel art, not a smooth airbrush).
	vec2 d = (SCREEN_UV - 0.5) * vec2(1.0, 0.85);
	float v = smoothstep(0.28, 0.75, length(d));
	v = floor(v * vignette_steps) / vignette_steps;
	c *= 1.0 - vignette * v;
	c += highlight_tint.rgb * pulse * pulse_strength * (1.0 - v);
	COLOR = vec4(c, 1.0);
}
