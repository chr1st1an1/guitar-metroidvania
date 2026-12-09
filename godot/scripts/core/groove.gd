class_name Groove
extends RefCounted
## Combo counter and the "Gain" (overdrive) meter — 1:1 with src/core/Groove.ts.

var combo := 0
var best_combo := 0
var gain := 0.0
var _t: Dictionary


func _init(tuning: Dictionary) -> void:
	_t = tuning


func gain_ratio() -> float:
	return gain / _t.max


func is_gain_full() -> bool:
	return gain >= _t.max


## Registers a judged action and returns the gain gained.
func register(hit: Dictionary, charged: bool = false) -> float:
	if hit.judgement != "ON_BEAT":
		combo = 0
		return 0.0
	combo += 1
	best_combo = maxi(best_combo, combo)
	var bonus: float = minf(_t.max_combo_bonus, (combo - 1) * _t.per_combo_step)
	var amount: float = _t.per_on_beat + bonus + (_t.charged_bonus if charged else 0.0)
	var before := gain
	gain = minf(_t.max, gain + amount)
	return gain - before


func update(dt: float) -> void:
	if gain > 0.0 and not is_gain_full():
		gain = maxf(0.0, gain - _t.decay_per_sec * dt)


## Getting hit: the combo breaks and some Gain leaks away.
func penalize(gain_loss: float) -> void:
	combo = 0
	gain = maxf(0.0, gain - gain_loss)


## Spends the whole meter (for Full Stack). Returns true if it was full.
func spend_all() -> bool:
	if not is_gain_full():
		return false
	gain = 0.0
	return true
