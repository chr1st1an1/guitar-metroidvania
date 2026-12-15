class_name ComicLabel
extends Node2D
## HUD text in the comic style of the combat words: a row of pre-drawn pieces from
## assets/fx_text/ (whole words like "hud_gain" and single characters "hud_glyph_<scheme>_<c>",
## drawn by tools/make_fx_text.py at 2x and shown at scale 0.5), laid out left to right.
## `align_x`: 0 = position is the left edge, 0.5 = centre, 1 = right edge; vertically centred.

const DIR := "res://assets/fx_text/"
## Pieces overlap by their outline + shadow (art pixels) so letters sit at normal spacing.
const OVERLAP := 9.0
const SPACE := 3.0

var align_x := 0.0
var _key := ""

static var _cache := {}


static func tex(piece: String) -> Texture2D:
	if not _cache.has(piece):
		var path := DIR + piece + ".png"
		_cache[piece] = load(path) if ResourceLoader.exists(path) else null
	return _cache[piece]


## True when every piece has art (callers fall back to PixelText otherwise).
static func has_all(pieces: Array) -> bool:
	for p in pieces:
		if p != " " and tex(p) == null:
			return false
	return true


## Pieces for a number in one scheme, e.g. digits("steel", "120") -> hud_glyph_steel_1, ...
static func digits(scheme: String, text: String) -> Array:
	var out := []
	for ch in text.to_lower():
		out.append(" " if ch == " " else "hud_glyph_%s_%s" % [scheme, ch])
	return out


func show_pieces(pieces: Array) -> void:
	var key := ",".join(PackedStringArray(pieces))
	if key == _key:
		return
	_key = key
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var x := 0.0
	var sprites: Array[Sprite2D] = []
	for p in pieces:
		if p == " ":
			x += SPACE
			continue
		var t := tex(p)
		if t == null:
			continue
		var s := Sprite2D.new()
		s.texture = t
		s.centered = false
		s.scale = Vector2(0.5, 0.5)
		s.position = Vector2(x, -t.get_height() * 0.25)
		add_child(s)
		sprites.append(s)
		x += (t.get_width() - OVERLAP) * 0.5
	var width := x + OVERLAP * 0.5
	for s in sprites:
		s.position.x = roundf(s.position.x - width * align_x)
		s.position.y = roundf(s.position.y)
