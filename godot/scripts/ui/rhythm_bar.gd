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
## Comic-style art for the judgement (assets/fx_text/hud_*), used instead of _label when present.
var _art: ComicLabel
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
	if ComicLabel.has_all(["hud_on_beat", "hud_power_chord", "hud_early", "hud_late"]):
		_art = ComicLabel.new()
		_art.align_x = 0.5
		_art.position = Vector2(_cx, _top - 9)
		_art.z_index = 1
		_art.modulate.a = 0.0
		add_child(_art)
		_label.visible = false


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
	if _art:
		var piece := ("hud_power_chord" if charged else "hud_on_beat") if on else ("hud_early" if hit.offset_ms < 0.0 else "hud_late")
		_art.show_pieces([piece])
		_art.modulate.a = 1.0


func _process(dt: float) -> void:
	_flash = maxf(0.0, _flash - dt * 4.0)
	_last_hit_age += dt
	if _last_hit_age > 0.6:
		_label.modulate.a = maxf(0.0, 1.0 - (_last_hit_age - 0.6) * 3.0)
		if _art:
			_art.modulate.a = _label.modulate.a
	queue_redraw()


func _draw() -> void:
	var rm := RhythmManager
	var cx := _cx
	var top := _top
	var left := cx - BAR_W / 2.0
	var right := cx + BAR_W / 2.0
	var bottom := top + BAR_H
	var mid_y := top + BAR_H / 2.0
	var pos: float = rm.beat_position()
	var phase: float = rm.phase()
	var pulse := maxf(0.0, 1.0 - phase * 3.0) if is_finite(pos) else 0.0

	# --- forged iron plate: chamfered body, spiked end caps with rivets
	_plate(left - 3, top - 3, right + 3, bottom + 3, 5.0, Cfg.pal("black", 0.9))
	_plate(left - 2, top - 2, right + 2, bottom + 2, 4.0, Cfg.pal("gunmetal"))
	for side in [-1.0, 1.0]:
		var edge: float = left if side < 0.0 else right
		_cap(edge, mid_y, side, 15.0, BAR_H / 2.0 + 4.0, Cfg.pal("black", 0.9))
		_cap(edge, mid_y, side, 13.0, BAR_H / 2.0 + 3.0, Cfg.pal("iron"))
		_cap(edge, mid_y, side, 9.0, BAR_H / 2.0, Cfg.pal("gunmetal"))
		var rx: float = edge + side * 6.0 - 1.0
		draw_rect(Rect2(rx, mid_y - 1.0, 2, 2), Cfg.pal("steelLight"))
		draw_rect(Rect2(rx + 1.0, mid_y, 1, 1), Cfg.pal("iron"))
	# highlight on the upper rim, shadow on the lower one
	draw_rect(Rect2(left + 2, top - 2, BAR_W - 4, 1), Cfg.pal("steel"))
	draw_rect(Rect2(left + 2, bottom + 1, BAR_W - 4, 1), Cfg.pal("iron"))
	# rivets along the rim
	var rv := 25.0
	while rv < BAR_W / 2.0 - 8.0:
		for x in [cx - rv, cx + rv]:
			draw_rect(Rect2(roundf(x), top - 2, 1, 1), Cfg.pal("steelLight"))
			draw_rect(Rect2(roundf(x), bottom + 1, 1, 1), Cfg.pal("steel"))
		rv += 25.0

	# --- channel with a smouldering groove
	draw_rect(Rect2(left, top, BAR_W, BAR_H), Cfg.pal("coal"))
	draw_rect(Rect2(left, top, BAR_W, 1), Cfg.pal("black"))
	draw_rect(Rect2(left + 2, mid_y - 1, BAR_W - 4, 3), Cfg.pal("void"))
	draw_rect(Rect2(left + 2, mid_y, BAR_W - 4, 1), Cfg.pal("fireDark", 0.45 + 0.35 * pulse))

	# --- hit window: a molten slot that flares on every beat
	var win := maxf(2.0, roundf(rm.hit_window_beats() * SPACING))
	draw_rect(Rect2(cx - win, top + 1, win * 2, BAR_H - 2), Cfg.pal("purpleDark"))
	draw_rect(Rect2(cx - win, mid_y - 2, win * 2, 5), Cfg.pal("purple", 0.35 + 0.4 * pulse))
	draw_rect(Rect2(cx - win, top + 1, 1, BAR_H - 2), Cfg.pal("purple"))
	draw_rect(Rect2(cx + win - 1, top + 1, 1, BAR_H - 2), Cfg.pal("purple"))

	# --- beat markers: plectrums sliding in from both sides, tips meeting at the strike point
	if is_finite(pos):
		var first := int(ceil(pos)) - 1
		for b in range(first, first + 5):
			if b < 0:
				continue
			var dist := (b - pos) * SPACING
			if dist < -4.0 or dist > BAR_W / 2.0 - 4.0:
				continue
			var down: bool = rm.is_downbeat(b)
			var h := 14.0 if down else 10.0
			var w := 7.0 if down else 5.0
			var fade := minf(1.0, (BAR_W / 2.0 - dist) / 40.0)
			var c := Cfg.pal("fire", fade) if down else Cfg.pal("steelLight", fade)
			var hl := Cfg.pal("fireLight", fade) if down else Cfg.pal("chrome", fade)
			var dx := roundf(maxf(0.0, dist))
			for side in [-1.0, 1.0]:
				var tip: float = cx + side * dx
				_pick(tip, mid_y, side, w + 1.0, h + 2.0, Cfg.pal("black", fade))
				_pick(tip + side * 1.0, mid_y, side, w - 1.0, h - 1.0, c)
				draw_rect(Rect2(roundf(tip + side * (w - 1.0)) - (1.0 if side > 0.0 else 0.0), roundf(mid_y - h / 2.0) + 2.0, 1, 2), hl)

	# --- strike point: a forged needle with a gem that pulses on every beat
	draw_rect(Rect2(cx - 1, top - 5, 2, 5), Cfg.pal("black"))
	draw_rect(Rect2(cx - 1, bottom, 2, 5), Cfg.pal("black"))
	draw_rect(Rect2(cx - 0.0, top - 4, 1, 4), Cfg.pal("steelLight"))
	draw_rect(Rect2(cx - 0.0, bottom, 1, 4), Cfg.pal("steel"))
	var size := 5.0 + roundf(pulse * 3.0)
	if pulse > 0.0:
		_diamond(cx, mid_y, size + 5, Cfg.pal("fire", 0.35 * pulse))
	_diamond(cx, mid_y, size + 3, Cfg.pal("black"))
	_diamond(cx, mid_y, size + 2, Cfg.pal("gunmetal"))
	var sc := Cfg.pal("purpleLight")
	if _jam > 0.0:
		sc = Cfg.pal("fireDark")
	elif pulse > 0.3:
		sc = Cfg.pal("gold")
	_diamond(cx, mid_y, size, sc)
	draw_rect(Rect2(cx - 1, mid_y - size + 2, 1, 1), Cfg.pal("chrome", 0.8))
	if _jam > 0.0:
		# Jammed: red bar under the strike point drains until attacks unlock again.
		var jw := roundf(40.0 * _jam)
		draw_rect(Rect2(cx - jw, bottom - 3, jw * 2, 2), Cfg.pal("blood"))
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


## Rectangle with cut corners (forged plate).
func _plate(x0: float, y0: float, x1: float, y1: float, ch: float, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		Vector2(x0 + ch, y0), Vector2(x1 - ch, y0), Vector2(x1, y0 + ch), Vector2(x1, y1 - ch),
		Vector2(x1 - ch, y1), Vector2(x0 + ch, y1), Vector2(x0, y1 - ch), Vector2(x0, y0 + ch)]), c)


## Spiked end cap on one side of the bar (side -1 = left, 1 = right).
func _cap(edge: float, y: float, side: float, length: float, half_h: float, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		Vector2(edge, y - half_h), Vector2(edge + side * length * 0.55, y - half_h),
		Vector2(edge + side * length, y), Vector2(edge + side * length * 0.55, y + half_h),
		Vector2(edge, y + half_h)]), c)


## Guitar-pick marker: tip at (tip_x, y) pointing toward the strike point, body behind it.
func _pick(tip_x: float, y: float, side: float, w: float, h: float, c: Color) -> void:
	# side -1: marker on the left, pointing right (+x); side 1: on the right, pointing left.
	var back := tip_x + side * w
	draw_colored_polygon(PackedVector2Array([
		Vector2(tip_x, y), Vector2(back - side * 1.0, y - h / 2.0), Vector2(back, y - h / 2.0 + 1.0),
		Vector2(back, y + h / 2.0 - 1.0), Vector2(back - side * 1.0, y + h / 2.0)]), c)
