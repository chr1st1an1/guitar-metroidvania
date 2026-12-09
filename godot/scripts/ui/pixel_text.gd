@tool
class_name PixelText
extends Node2D
## 5x7 bitmap text (the prototype's PixelFont / RetroFont): glyph cells of 6x9 px from
## assets/generated/font.png (white glyphs with a 1 px drop shadow), tinted by `color`.
## `origin` works like Phaser's setOrigin (0..1 of the text box).

const FONT := preload("res://assets/generated/font.png")
const CHARS := "0123456789 !'()+,-./:<=>?ABCDEFGHIJKLMNOPQRSTUVWXYZ"
const CELL := Vector2i(6, 9)
const LINE_SPACING := 2

@export var text := "":
	set(v):
		text = v.to_upper()
		queue_redraw()
@export var color := Color.WHITE:
	set(v):
		color = v
		queue_redraw()
@export var origin := Vector2.ZERO:
	set(v):
		origin = v
		queue_redraw()


static func make(p_text: String, pos: Vector2, p_color: Color = Color.WHITE, p_origin: Vector2 = Vector2.ZERO) -> PixelText:
	var t := PixelText.new()
	t.text = p_text
	t.position = pos
	t.color = p_color
	t.origin = p_origin
	return t


func text_size() -> Vector2:
	var lines := text.split("\n")
	var w := 0
	for l in lines:
		w = maxi(w, l.length())
	return Vector2(w * CELL.x, lines.size() * CELL.y + (lines.size() - 1) * LINE_SPACING)


func _draw() -> void:
	var o := (-origin * text_size()).round()
	var y := 0
	for line in text.split("\n"):
		for i in line.length():
			var idx := CHARS.find(line[i])
			if idx < 0 or line[i] == " ":
				continue
			draw_texture_rect_region(FONT, Rect2(o + Vector2(i * CELL.x, y), CELL), Rect2(idx * CELL.x, 0, CELL.x, CELL.y), color)
		y += CELL.y + LINE_SPACING
