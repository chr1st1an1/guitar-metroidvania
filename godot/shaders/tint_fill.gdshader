// Phaser's setTintFill(): replaces the sprite's colour with a flat colour (keeping its alpha).
// fill = 0 -> normal sprite (self_modulate still acts as the multiplicative setTint()).
shader_type canvas_item;

uniform vec4 fill_color : source_color = vec4(1.0);
uniform float fill : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	COLOR = vec4(mix(t.rgb * COLOR.rgb, fill_color.rgb, fill), t.a * COLOR.a);
}
