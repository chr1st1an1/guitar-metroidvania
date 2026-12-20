@tool
class_name ParallaxBackdrop
extends Node2D
## 3-layer parallax backdrop — port of src/gfx/Parallax.ts. Lives in a CanvasLayer (layer -1,
## scale 2), so its coordinates are the prototype's 320x180 screen units.
##
## Layer data is the room theme's "parallax" list (Cfg.ROOM_THEMES; the forge uses
## Cfg.PARALLAX_LAYERS: file, scroll_factor, depth) — the same numbers you would
## put into a Parallax2D (scroll_scale.x = scroll_factor, z_index = depth, repeat_size.x = 344).
## A custom node is used instead of Parallax2D so the result is pixel-identical to the prototype
## under the 2x camera zoom: each layer is a row of Sprite2D copies of the art, scaled by the
## smallest whole factor that covers the screen (344x192 -> 2x, 640x360 -> 1x; the excess
## is cropped from the top), shifted by camera.x * scroll_factor / scale and snapped to whole
## screen pixels, wrapping seamlessly in X.

const PH := Cfg.PARALLAX_PLACEHOLDER

## Room theme (key of Cfg.ROOM_THEMES) whose "parallax" layers this backdrop shows; set by
## SliceBuilder before populate(). "" = Cfg.DEFAULT_THEME.
@export var room_theme := ""

var _layers: Array[Dictionary] = []


## The layer definitions of a theme (Cfg.ROOM_THEMES[theme].parallax).
static func theme_layers(theme: String) -> Array:
	var t: Dictionary = Cfg.room_theme(theme)
	var layers: Array = t.get("parallax", Cfg.PARALLAX_LAYERS)
	return layers


## Smallest whole on-screen scale at which the art covers the screen
## (fractional only for art larger than the screen).
## A layer's on-screen scale (screen pixels per art pixel): def "screen_scale" if set (whole
## number; smaller = finer pixels, the art may then not reach the top of the screen), else cover_scale.
static func layer_screen_scale(def: Dictionary, tex: Texture2D) -> float:
	if def.has("screen_scale"):
		return float(def.screen_scale)
	return cover_scale(tex.get_width(), tex.get_height())


## Average colour of one row of the art's pixels (fills the gap next to short art).
static func _row_color(tex: Texture2D, row: int) -> Color:
	var img := tex.get_image()
	if img == null:
		return _c("void")
	var sum := Color(0, 0, 0, 0)
	for x in img.get_width():
		sum += img.get_pixel(x, row)
	var avg := sum / float(img.get_width())
	avg.a = 1.0
	return avg


static func cover_scale(w: float, h: float) -> float:
	var fill := maxf(Cfg.SCREEN_WIDTH / w, Cfg.SCREEN_HEIGHT / h)
	return ceilf(fill) if fill >= 1.0 else fill


## The layer's animated-glow material (def "glow": shader path + uniforms), or null.
static func _glow_material(def: Dictionary) -> ShaderMaterial:
	var g: Dictionary = def.get("glow", {})
	if g.is_empty():
		return null
	var sh := load(g.shader) as Shader
	if sh == null:
		return null
	var m := ShaderMaterial.new()
	m.shader = sh
	for k in g:
		if k != "shader":
			m.set_shader_parameter(k, g[k])
	return m


## The art followed by its mirror image (twice as wide). Repeating that pair never shows a seam,
## even when the PNG's left and right edges don't match.
static func mirror_wrapped(tex: Texture2D) -> Texture2D:
	var img := tex.get_image()
	if img == null:
		return tex
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var flipped := img.duplicate() as Image
	flipped.flip_x()
	var out := Image.create(w * 2, h, false, Image.FORMAT_RGBA8)
	out.blit_rect(img, Rect2i(0, 0, w, h), Vector2i.ZERO)
	out.blit_rect(flipped, Rect2i(0, 0, w, h), Vector2i(w, 0))
	return ImageTexture.create_from_image(out)


## The layer's PNG, or a generated placeholder in the Blasphemous palette if the file is missing.
static func layer_texture(def: Dictionary) -> Texture2D:
	if ResourceLoader.exists(def.file):
		var t: Texture2D = load(def.file)
		if t:
			return t
	push_warning("[parallax] Missing %s — using a placeholder." % def.file)
	return ImageTexture.create_from_image(make_placeholder(def.depth))


## Creates the Sprite2D copies for every layer (used by the build tool and at runtime).
## The layers come from the root's `room_theme` (a ParallaxBackdrop), else the default theme.
static func populate(root: Node2D, owner_node: Node = null) -> void:
	var theme_name: String = root.get("room_theme") if root.get("room_theme") != null else ""
	for def in theme_layers(theme_name):
		var tex := layer_texture(def)
		if def.get("mirror_wrap", true):
			tex = mirror_wrapped(tex)
		var screen_scale := layer_screen_scale(def, tex)
		# Scale is in world units; the 2x CanvasLayer transform supplies the rest.
		var sc := screen_scale / Cfg.RENDER_SCALE
		var span := tex.get_width() * sc
		# Art taller than the screen: keep the bottom (horizon / ground), crop the top.
		# Shorter art (a fixed "screen_scale"): bottom-aligned too, or top-aligned with "align": "top";
		# "fill_gap" covers the rest of the screen with the average colour of the art's edge row.
		var art_h := tex.get_height() * sc
		var y := Cfg.GAME_HEIGHT - art_h
		var top_aligned: bool = y > 0.0 and def.get("align", "bottom") == "top"
		if top_aligned:
			y = 0.0
		var count := int(ceil(Cfg.GAME_WIDTH / span)) + 1
		var glow_mat := _glow_material(def)
		var layer := Node2D.new()
		layer.name = def.key
		layer.z_index = def.depth
		root.add_child(layer)
		if owner_node:
			layer.owner = owner_node
		for i in count:
			var s := Sprite2D.new()
			s.name = "Copy%d" % i
			s.texture = tex
			s.centered = false
			s.scale = Vector2(sc, sc)
			if glow_mat:
				s.material = glow_mat
			s.position = Vector2(i * span, y)
			layer.add_child(s)
			if owner_node:
				s.owner = owner_node
			# Art shorter than the screen: fill the gap (in art pixels, the sprite is scaled).
			if art_h < Cfg.GAME_HEIGHT and def.get("fill_gap", false):
				var gap := ceilf((Cfg.GAME_HEIGHT - art_h) / sc)
				var fill := ColorRect.new()
				fill.name = "FillGap"
				fill.color = _row_color(tex, tex.get_height() - 1 if top_aligned else 0)
				fill.position = Vector2(0, tex.get_height() if top_aligned else -gap)
				fill.size = Vector2(tex.get_width(), gap)
				fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
				s.add_child(fill)
				if owner_node:
					fill.owner = owner_node


func _ready() -> void:
	# A scene saved with other layers or scales (the theme's layers changed since): rebuild them.
	var defs := theme_layers(room_theme)
	if get_child_count() != defs.size():
		for c in get_children():
			remove_child(c)
			c.queue_free()
	for def in defs:
		var saved := get_node_or_null(NodePath(def.key))
		var stale := saved == null or saved.get_child_count() == 0
		if not stale:
			var copy := saved.get_child(0) as Sprite2D
			stale = copy == null or not is_equal_approx(
				copy.scale.x * Cfg.RENDER_SCALE, layer_screen_scale(def, copy.texture))
		if stale:
			for c in get_children():
				remove_child(c)
				c.queue_free()
			break
	if get_child_count() == 0:
		populate(self)
	for def in defs:
		var layer := get_node_or_null(NodePath(def.key)) as Node2D
		if layer == null or layer.get_child_count() == 0:
			continue
		var first := layer.get_child(0) as Sprite2D
		var sc := first.scale.x
		var tex := first.texture
		_layers.append({
			"def": def, "copies": layer.get_children(), "scale": sc,
			"screen_scale": sc * Cfg.RENDER_SCALE, "span": tex.get_width() * sc,
		})


## scroll_x: left edge of the camera view in world units (Phaser's camera.scrollX).
func update_scroll(scroll_x: float) -> void:
	for l in _layers:
		var sc: float = l.scale
		var span: float = l.span
		# Same as TileSprite.tilePositionX = scrollX * scrollFactor / scaleX (in art pixels).
		var tile_position_x: float = scroll_x * l.def.scroll_factor / sc
		var period := span / sc
		var wrapped := fposmod(tile_position_x, period)
		# Snap to whole screen pixels so the scaled art never shimmers.
		var screen_scale: float = l.screen_scale
		var shift := roundf(wrapped * screen_scale) / screen_scale
		var copies: Array = l.copies
		for i in copies.size():
			copies[i].position.x = -shift * sc + i * span


# ------------------------------------------------------------------ placeholders

static func make_placeholder(depth: int) -> Image:
	var img := Image.create(PH.width, PH.height, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	if depth <= -40:
		_draw_sky(img)
	elif depth <= -20:
		_draw_far(img)
	else:
		_draw_near(img)
	return img


## Deterministic PRNG (same LCG as the prototype) so placeholders look the same every run.
class Lcg:
	var s: int
	func _init(seed: int) -> void:
		s = seed & 0xffffffff
	func next() -> float:
		s = (s * 1664525 + 1013904223) & 0xffffffff
		return s / 4294967296.0


static func _c(key: String) -> Color:
	return Cfg.col(PH[key])


## fill_rect that wraps around the left/right edge, so the texture tiles seamlessly in X.
static func _wrap_rect(img: Image, x: float, y: float, w: float, h: float, c: Color) -> void:
	var W: int = PH.width
	var x0 := posmod(roundi(x), W)
	_rect(img, x0, y, w, h, c)
	if x0 + w > W:
		_rect(img, x0 - W, y, w, h, c)


static func _rect(img: Image, x: float, y: float, w: float, h: float, c: Color) -> void:
	var r := Rect2i(roundi(x), roundi(y), roundi(w), roundi(h)).intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
	if r.size.x > 0 and r.size.y > 0:
		img.fill_rect(r, c)


static func _circle(img: Image, cx: int, cy: int, r: int, c: Color) -> void:
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			if x * x + y * y <= r * r:
				_rect(img, cx + x, cy + y, 1, 1, c)


## Opaque sky: void -> rust -> blood bands with dithered seams, a gold eclipse and hills.
static func _draw_sky(img: Image) -> void:
	var W: int = PH.width
	var H: int = PH.height
	var bands := [[0, _c("void")], [60, _c("rust")], [120, _c("blood")]]
	for i in bands.size():
		var y: int = bands[i][0]
		var end: int = bands[i + 1][0] if i + 1 < bands.size() else H
		_rect(img, 0, y, W, end - y, bands[i][1])
		if i > 0:
			# checkerboard dither of the previous colour over the seam
			for dy in 6:
				var x := dy % 2
				while x < W:
					_rect(img, x, y + dy, 1, 1, bands[i - 1][1])
					x += 2 + dy
	# eclipse: gold ring with a void core
	_circle(img, 210, 70, 15, _c("gold"))
	_circle(img, 210, 70, 13, _c("void"))
	# distant hills (wrap-safe sine sum)
	for x in W:
		var t := float(x) / W * TAU
		var top := roundi(138 + sin(t * 3) * 8 + sin(t * 7 + 1) * 4)
		_rect(img, x, top, 1, H - top, _c("rust"))
	for x in W:
		var t := float(x) / W * TAU
		var top := roundi(156 + sin(t * 4 + 2) * 5 + sin(t * 9) * 2)
		_rect(img, x, top, 1, H - top, _c("void"))


## Transparent layer with silhouettes of ruined towers and spires.
static func _draw_far(img: Image) -> void:
	var W: int = PH.width
	var H: int = PH.height
	var r := Lcg.new(4242)
	for i in 9:
		var x := roundi(float(i) / 9 * W + r.next() * 20)
		var w := 8 + roundi(r.next() * 14)
		var top := 70 + roundi(r.next() * 50)
		_wrap_rect(img, x, top, w, H - top, _c("void"))
		# spire
		for s in range(0, ceili(w / 2.0)):
			_wrap_rect(img, x + s, top - (w / 2.0 - s) * 2, w - s * 2, 2, _c("void"))
		# rust rim light and gold windows
		_wrap_rect(img, x, top, 1, H - top, _c("rust"))
		var wy := top + 8
		while wy < H - 30:
			if r.next() < 0.5:
				_wrap_rect(img, x + floori(w / 2.0) - 1, wy, 2, 3, _c("gold"))
			wy += 14
	# rubble line
	for x in W:
		var t := float(x) / W * TAU
		var top := roundi(150 + sin(t * 5) * 4 + sin(t * 13) * 2)
		_rect(img, x, top, 1, H - top, _c("void"))


## Transparent layer with near pillars and hanging chains.
static func _draw_near(img: Image) -> void:
	var W: int = PH.width
	var H: int = PH.height
	for px in [0, W / 2]:
		_wrap_rect(img, px, 0, 18, H, _c("void"))
		_wrap_rect(img, px + 2, 0, 2, H, _c("rust"))
		_wrap_rect(img, px - 3, 0, 24, 5, _c("rust"))
	var r := Lcg.new(777)
	for cx in [48, 92, 128, 208, 252, 296]:
		var length := 30 + roundi(r.next() * 70)
		var y := 0
		while y < length:
			_wrap_rect(img, cx, y, 3, 4, _c("rust"))
			_wrap_rect(img, cx + 1, y + 1, 1, 2, _c("void"))
			y += 5
		# gold hook / blood drop at the end
		_wrap_rect(img, cx, length, 3, 3, _c("gold") if r.next() < 0.5 else _c("blood"))
