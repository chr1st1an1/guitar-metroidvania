// Far backdrop: the furnaces and molten streams glow and flow. Only hot (orange) pixels change:
// bright bands run down the streams and flicker across the fires, in a few hard steps so it stays
// pixel art. The pattern repeats exactly across the texture width (integer sine frequencies), so
// the looping copies of the layer stay seamless. Tuning in Cfg.PARALLAX_LAYERS ("glow").
shader_type canvas_item;

uniform float strength = 0.35;
uniform float speed = 1.0;
uniform float levels = 3.0;
uniform vec4 hot_color : source_color = vec4(1.0, 0.86, 0.5, 1.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 texel = floor(UV * size);
	float hot = smoothstep(0.25, 0.45, c.r - c.b) * smoothstep(0.5, 0.7, c.r);
	float x = texel.x / size.x * 6.2831853;
	float flow = sin(texel.y * 0.45 - TIME * speed * 3.0 + sin(x * 12.0) * 2.0);
	float flicker = sin(x * 29.0 + TIME * speed * 2.3) * sin(texel.y * 0.9 + TIME * speed * 1.7);
	float breath = sin(TIME * speed * 0.9 + x * 3.0) * 0.25;
	float w = clamp(flow * 0.55 + flicker * 0.35 + breath, -1.0, 1.0);
	float q = floor(w * levels + 0.5) / levels;
	vec3 lit = mix(c.rgb, hot_color.rgb, max(q, 0.0) * 0.5) * (1.0 + q * strength);
	c.rgb = mix(c.rgb, lit, hot);
	COLOR = c;
}
