class_name RhythmBar
extends Node2D
## Metronome strip at the bottom of the screen (port of src/scenes/ui/RhythmBar.ts): beat
## markers slide in from both sides and meet at the central strike point exactly when the drum
## hits. Purely a view — it only reads RhythmManager.

const BAR_W := 300.0
const BAR_H := 20.0
## Pixels between two beat markers.
const SPACING := 56.0

var _label: PixelText
var _flash_color := Color.WHITE
var _flash := 0.0
var _last_hit := {}
var _last_hit_age := 99.0
## 0..1 remaining guitar-jam lock (off-beat penalty), drawn on the strike point.
var _jam := 0.0
var _cx := Cfg.GAME_WIDTH / 2.0
var _top := Cfg.GAME_HEIGHT - BAR_H - 3.0


func _ready() -> void:
	_label = PixelText.make("", Vector2(_cx, _top - 10), Color.WHITE, Vector2(0.5, 0))
	_label.z_index = 1
	add_child(_label)


func set_jam(remaining: float) -> void:
	_jam = remaining


## Called on every judged hit.
func show_hit(hit: Dictionary, charged: bool = false) -> void:
	_last_hit = hit
	_last_hit_age = 0.0
	var on: bool = hit.judgement == "ON_BEAT"
	_flash_color = (Cfg.pal("purpleLight") if charged else Cfg.pal("fire")) if on else Cfg.pal("steel")
	_flash = 1.0
	var timing := "EARLY" if hit.offset_ms < 0.0 else "LATE"
	_label.text = ("POWER CHORD!" if charged else "ON-BEAT!") if on else "MISS - %s" % timing
	_label.color = Cfg.pal("gold") if on else Cfg.pal("blood")
	_label.modulate.a = 1.0


func _process(dt: float) -> void:
	_flash = maxf(0.0, _flash - dt * 4.0)
	_last_hit_age += dt
	if _last_hit_age > 0.6:
		_label.modulate.a = maxf(0.0, 1.0 - (_last_hit_age - 0.6) * 3.0)
	queue_redraw()


func _draw() -> void:
	var rm := RhythmManager
	var cx := _cx
	var top := _top
	var left := cx - BAR_W / 2.0
	var mid_y := top + BAR_H / 2.0
	var pos: float = rm.beat_position()
	var phase: float = rm.phase()

	# frame
	draw_rect(Rect2(left - 2, top - 2, BAR_W + 4, BAR_H + 4), Cfg.pal("black", 0.85))
	draw_rect(Rect2(left, top, BAR_W, BAR_H), Cfg.pal("coal"))
	draw_rect(Rect2(left, top, BAR_W, 1), Cfg.pal("gunmetal"))
	draw_rect(Rect2(left, top + BAR_H - 1, BAR_W, 1), Cfg.pal("gunmetal"))
	draw_rect(Rect2(left, mid_y, BAR_W, 1), Cfg.pal("iron"))

	# hit window zone
	var win := maxf(2.0, roundf(rm.hit_window_beats() * SPACING))
	draw_rect(Rect2(cx - win, top + 1, win * 2, BAR_H - 2), Cfg.pal("purpleDark"))

	if is_finite(pos):
		var first := int(ceil(pos)) - 1
		for b in range(first, first + 5):
			if b < 0:
				continue
			var dist := (b - pos) * SPACING
			if dist < -4.0 or dist > BAR_W / 2.0 - 2.0:
				continue
			var down: bool = rm.is_downbeat(b)
			var h := 14.0 if down else 10.0
			var w := 3.0 if down else 2.0
			var c := Cfg.pal("fire") if down else Cfg.pal("steelLight")
			c.a = minf(1.0, (BAR_W / 2.0 - dist) / 40.0)
			var dx := roundf(maxf(0.0, dist))
			draw_rect(Rect2(roundf(cx - dx - w), roundf(mid_y - h / 2.0), w, h), c)
			draw_rect(Rect2(roundf(cx + dx), roundf(mid_y - h / 2.0), w, h), c)

	# strike point: pulses on every beat
	var pulse := maxf(0.0, 1.0 - phase * 3.0) if is_finite(pos) else 0.0
	var size := 5.0 + roundf(pulse * 3.0)
	_diamond(cx, mid_y, size + 2, Cfg.pal("black"))
	var sc := Cfg.pal("purpleLight")
	if _jam > 0.0:
		sc = Cfg.pal("fireDark")
	elif pulse > 0.3:
		sc = Cfg.pal("gold")
	_diamond(cx, mid_y, size, sc)
	if _jam > 0.0:
		# Jammed: red bar under the strike point drains until attacks unlock again.
		var jw := roundf(40.0 * _jam)
		draw_rect(Rect2(cx - jw, top + BAR_H - 3, jw * 2, 2), Cfg.pal("blood"))
	if _flash > 0.0:
		var fc := _flash_color
		fc.a = _flash
		_diamond(cx, mid_y, size + 4 + roundf((1.0 - _flash) * 6.0), fc)

	# tick showing where the last hit landed (timing feedback)
	if not _last_hit.is_empty() and _last_hit_age < 1.0:
		var off: float = (_last_hit.offset_ms / 1000.0 / rm.beat_duration()) * SPACING
		var x := roundf(cx + clampf(off, -BAR_W / 2.0, BAR_W / 2.0))
		var tc := Cfg.pal("gold") if _last_hit.judgement == "ON_BEAT" else Cfg.pal("blood")
		tc.a = 1.0 - _last_hit_age
		draw_rect(Rect2(x, top + 1, 1, BAR_H - 2), tc)


func _diamond(x: float, y: float, r: float, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(x - r, y), Vector2(x, y - r), Vector2(x + r, y), Vector2(x, y + r)]), c)
