class_name Hud
extends Node2D
## Top-of-screen HUD (port of src/scenes/ui/Hud.ts): health, Gain meter, combo, equipment slot,
## world/BPM readout with a metronome LED. Lives in the HUD CanvasLayer (scaled 2x), so it uses
## Cfg.GAME_WIDTH x GAME_HEIGHT screen coordinates.

const PEDAL_TEX := preload("res://assets/generated/pedal.png")

var groove: Groove
var health: Health
var world_name: String = Cfg.WORLD1.name

var _shown_gain := 0.0
## Trailing "damage taken" segment that drains after the real HP bar drops.
var _hp_trail := 1.0
var _hp_flash := 0.0
var _time := 0.0
var _hp_label: PixelText
var _max_label: PixelText
var _combo: PixelText
## Comic-style art versions of the labels (assets/fx_text/hud_*), null when the art is missing.
var _hp_art: ComicLabel
var _max_art: ComicLabel
var _combo_art: ComicLabel
var _pedal_icon: Sprite2D


func _ready() -> void:
	var w := Cfg.GAME_WIDTH
	_hp_label = _label("HP", Vector2(6, 5), Cfg.pal("blood"))
	var gain_label := _label("GAIN", Vector2(6, 15), Cfg.pal("fireLight"))
	_max_label = _label("MAX!", Vector2(136, 15), Cfg.pal("gold"))
	_max_label.visible = false
	_combo = _label("", Vector2(6, 27), Cfg.pal("steelLight"))
	var world_label := _label("W1 %s" % world_name, Vector2(w - 6, 5), Cfg.pal("purpleLight"), Vector2(1, 0))
	var bpm_label := _label("%d BPM" % int(RhythmManager.bpm), Vector2(w - 16, 15), Cfg.pal("steelLight"), Vector2(1, 0))
	_hp_art = _comic(["hud_hp"], Vector2(4, 8.5), 0.0, _hp_label)
	_comic(["hud_gain"], Vector2(4, 18.5), 0.0, gain_label)
	_max_art = _comic(["hud_max"], Vector2(135, 18.5), 0.0, _max_label)
	if _max_art:
		_max_art.visible = false
	_combo_art = _comic(["hud_combo", " "] + ComicLabel.digits("steel", "x2"), Vector2(4, 31), 0.0, null)
	if _combo_art:
		_combo_art.visible = false
		_combo.visible = false
	if world_name == Cfg.WORLD1.name:
		_comic(["hud_world_1"], Vector2(w - 4, 8.5), 1.0, world_label)
	_comic(ComicLabel.digits("steel", str(int(RhythmManager.bpm))) + [" ", "hud_bpm"], Vector2(w - 15, 18.5), 1.0,
			bpm_label)
	# equipment slot
	_pedal_icon = Sprite2D.new()
	_pedal_icon.texture = PEDAL_TEX
	_pedal_icon.position = Vector2(w - 22, 34)
	_pedal_icon.z_index = 1
	add_child(_pedal_icon)
	set_pedal(false)


## Comic art label replacing `fallback` (hidden), or null if some piece has no art.
func _comic(pieces: Array, pos: Vector2, align: float, fallback: PixelText) -> ComicLabel:
	if not ComicLabel.has_all(pieces):
		return null
	var c := ComicLabel.new()
	c.align_x = align
	c.position = pos
	c.z_index = 1
	add_child(c)
	c.show_pieces(pieces)
	if fallback:
		fallback.visible = false
	return c


func _label(t: String, pos: Vector2, c: Color, o: Vector2 = Vector2.ZERO) -> PixelText:
	var l := PixelText.make(t, pos, c, o)
	l.z_index = 1
	add_child(l)
	return l


## Call when the player takes damage: the bar flashes white.
func flash_health() -> void:
	_hp_flash = 1.0


func set_pedal(owned: bool) -> void:
	_pedal_icon.self_modulate = Color.WHITE if owned else Cfg.pal("iron")
	_pedal_icon.modulate.a = 1.0 if owned else 0.6


func _process(dt: float) -> void:
	_time += dt
	if health:
		var ratio := health.ratio()
		_hp_flash = maxf(0.0, _hp_flash - dt * 5.0)
		# the trail waits briefly, then drains toward the real value
		if _hp_trail > ratio:
			_hp_trail = maxf(ratio, _hp_trail - dt * (0.0 if _hp_flash > 0.0 else 0.6))
		else:
			_hp_trail = ratio
		var low: bool = ratio > 0.0 and ratio <= Cfg.PLAYER_HEALTH.low_ratio
		var pulse := low and int(floor(_time * 4.0)) % 2 == 0
		_hp_label.color = Cfg.pal("fire") if pulse else Cfg.pal("blood")
		if _hp_art:
			_hp_art.modulate = Color(1.6, 1.3, 1.1) if pulse else Color.WHITE
	if groove:
		_shown_gain += (groove.gain_ratio() - _shown_gain) * minf(1.0, dt * 12.0)
		var max_on: bool = groove.is_gain_full() and int(floor(_time * 6.0)) % 2 == 0
		if _max_art:
			_max_art.visible = max_on
		else:
			_max_label.visible = max_on
		if _combo_art:
			_combo_art.visible = groove.combo > 1
			if groove.combo > 1:
				var gold: bool = groove.combo >= 8
				_combo_art.show_pieces(["hud_combo_gold" if gold else "hud_combo", " "]
						+ ComicLabel.digits("gold" if gold else "steel", "x%d" % groove.combo))
		else:
			_combo.text = "COMBO X%d" % groove.combo if groove.combo > 1 else ""
			_combo.color = Cfg.pal("gold") if groove.combo >= 8 else Cfg.pal("steelLight")
	queue_redraw()


func _draw() -> void:
	var x := 32.0
	var w := 100.0
	var h := 7.0
	var black := Cfg.pal("black")

	# Health bar: red fill, a light trailing segment showing the damage just taken.
	if health:
		var y := 5.0
		var ratio := health.ratio()
		draw_rect(Rect2(x - 1, y - 1, w + 2, h + 2), black)
		draw_rect(Rect2(x, y, w, h), Cfg.pal("coal"))
		var trail_w := roundf(w * _hp_trail)
		if trail_w > 0:
			draw_rect(Rect2(x, y, trail_w, h), Cfg.pal("fireLight"))
		var hp_w := roundf(w * ratio)
		var low: bool = ratio > 0.0 and ratio <= Cfg.PLAYER_HEALTH.low_ratio
		var pulse := low and int(floor(_time * 4.0)) % 2 == 0
		if hp_w > 0:
			draw_rect(Rect2(x, y, hp_w, h), Cfg.pal("fireDark"))
			draw_rect(Rect2(x, y, hp_w, h - 3), Cfg.pal("fire") if pulse else Cfg.pal("blood"))
			draw_rect(Rect2(x, y, hp_w, 1), Cfg.col(0xe0606a))
		if _hp_flash > 0.0:
			draw_rect(Rect2(x, y, w, h), Color(1, 1, 1, _hp_flash * 0.8))
		for i in range(1, 10):
			draw_rect(Rect2(x + i * 10, y, 1, h), Cfg.pal("black", 0.6))

	# Gain meter
	var gy := 15.0
	draw_rect(Rect2(x - 1, gy - 1, w + 2, h + 2), black)
	draw_rect(Rect2(x, gy, w, h), Cfg.pal("coal"))
	var fill_w := roundf(w * _shown_gain)
	if fill_w > 0:
		draw_rect(Rect2(x, gy, fill_w, h), Cfg.pal("fireDark"))
		draw_rect(Rect2(x, gy, fill_w, h - 3), Cfg.pal("fire"))
		draw_rect(Rect2(x, gy, fill_w, 1), Cfg.pal("fireLight"))
	for i in range(1, 10):
		draw_rect(Rect2(x + i * 10, gy, 1, h), Cfg.pal("black", 0.6))

	# metronome LED next to the BPM readout
	var gw := Cfg.GAME_WIDTH
	var led := RhythmManager.phase() < 0.18
	draw_rect(Rect2(gw - 12, 15, 6, 6), black)
	var led_col := Cfg.pal("iron")
	if led:
		led_col = Cfg.pal("fire") if RhythmManager.is_downbeat(RhythmManager.current_beat()) else Cfg.pal("gold")
	draw_rect(Rect2(gw - 11, 16, 4, 4), led_col)

	# equipment slot frame
	draw_rect(Rect2(gw - 32, 25, 20, 19), Cfg.pal("black", 0.8))
	draw_rect(Rect2(gw - 31.5, 25.5, 19, 18), Cfg.pal("gunmetal"), false, 1.0)
