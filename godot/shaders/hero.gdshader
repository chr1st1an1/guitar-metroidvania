// Hero sprite: tint_fill.gdshader (Phaser setTintFill / setTint) plus readability against the dark
// backdrop: a 1-pixel rim (outline_color, drawn on transparent pixels next to the art) and a
// brightness lift. With the hero art at scale 0.5 under the 2x camera, 1 art pixel = 1 screen pixel.
shader_type canvas_item;

uniform vec4 fill_color : source_color = vec4(1.0);
uniform float fill : hint_range(0.0, 1.0) = 0.0;
uniform vec4 outline_color : source_color = vec4(0.0);
uniform float brightness = 1.0;

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	vec4 c = vec4(mix(min(t.rgb * brightness, vec3(1.0)) * COLOR.rgb, fill_color.rgb, fill), t.a * COLOR.a);
	if (outline_color.a > 0.0 && t.a < 0.1) {
		vec2 p = TEXTURE_PIXEL_SIZE;
		float n = max(max(texture(TEXTURE, UV + vec2(p.x, 0.0)).a, texture(TEXTURE, UV - vec2(p.x, 0.0)).a),
			max(texture(TEXTURE, UV + vec2(0.0, p.y)).a, texture(TEXTURE, UV - vec2(0.0, p.y)).a));
		if (n > 0.5) {
			c = vec4(outline_color.rgb, outline_color.a * COLOR.a);
		}
	}
	COLOR = c;
}
