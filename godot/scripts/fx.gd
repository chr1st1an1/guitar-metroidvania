@tool
class_name Fx
extends RefCounted
## Small helpers that stand in for Phaser features: tints, tint-fill flashes, additive blending,
## Phaser-style easing for tweens.

const TINT_SHADER := preload("res://shaders/tint_fill.gdshader")
const HERO_SHADER := preload("res://shaders/hero.gdshader")


## A ShaderMaterial for setTintFill() flashes (one per sprite).
static func tint_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TINT_SHADER
	return m


## The hero's material: the tint/fill of tint_material() plus a 1-pixel rim and a brightness lift
## (Cfg.HERO_ART.outline_color / brightness) so the dark character reads against the backdrop.
static func hero_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = HERO_SHADER
	m.set_shader_parameter("outline_color", Cfg.HERO_ART.outline_color)
	m.set_shader_parameter("brightness", Cfg.HERO_ART.brightness)
	return m


## Additive blending (Phaser BlendModes.ADD).
static func add_material() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return m


## setTintFill(color): flat colour (needs tint_material()).
static func fill(ci: CanvasItem, c: Color) -> void:
	if ci.material is ShaderMaterial:
		ci.material.set_shader_parameter("fill_color", c)
		ci.material.set_shader_parameter("fill", 1.0)


## setTint(color): multiplicative tint, fill off.
static func tint(ci: CanvasItem, c: Color) -> void:
	if ci.material is ShaderMaterial:
		ci.material.set_shader_parameter("fill", 0.0)
	ci.self_modulate = Color(c.r, c.g, c.b, ci.self_modulate.a)


## clearTint()
static func clear(ci: CanvasItem) -> void:
	tint(ci, Color.WHITE)


## Applies a Phaser ease name ("Quad.out", "Back.out", "Quad.in", "Linear") to a tweener.
static func eased(t: Tweener, name: String) -> Tweener:
	if not (t is PropertyTweener):
		return t
	var pt := t as PropertyTweener
	match name:
		"Quad.out":
			pt.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		"Quad.in":
			pt.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		"Back.out":
			pt.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_:
			pt.set_trans(Tween.TRANS_LINEAR)
	return pt
