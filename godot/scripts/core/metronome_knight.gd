class_name MetronomeKnight
extends RefCounted
## Armored Metronome Knight — pure enemy logic (1:1 with src/core/MetronomeKnight.ts).
##
## The knight only ever acts on a kick-drum hit: the world calls on_kick() exactly when a kick
## sounds, and the knight steps, turns, winds up or strikes. Between kicks it is frozen in place.
## Its shield blocks everything except an ON-BEAT charged Distortion attack.
##
## When the hero is in sight but out of sword reach, the knight sometimes closes in with a leap
## (a long step on one kick), then waits leap_cooldown_kicks kicks before the next one.
##
## Actions: "none" | "step" | "leap" | "turn" | "windup" | "strike" | "stagger"
## Hit results: "blocked" | "shieldBroken" | "damaged" | "killed" | "ignored"

var x: float
var dir := -1
var hp: int
var shield := true
var alive := true
var _winding_up := false
var _follow_ups := 0
var _stagger := 0
var _leap_cooldown := 0
var _o: Dictionary


## o: {x, min_x, max_x, hp, step_px, chase_step_px, aggro_range, strike_range, stagger_kicks, strikes_per_windup,
##     leap_range, leap_px, leap_cooldown_kicks (optional: no leaps without leap_px)}
func _init(o: Dictionary) -> void:
	_o = o
	x = o.x
	hp = o.hp


func is_winding_up() -> bool:
	return _winding_up


func is_staggered() -> bool:
	return _stagger > 0


func on_kick(player_x: float, player_on_level: bool) -> String:
	if not alive:
		return "none"
	_leap_cooldown = maxi(0, _leap_cooldown - 1)
	if _stagger > 0:
		_stagger -= 1
		_winding_up = false
		_follow_ups = 0
		return "stagger"
	if _winding_up:
		_winding_up = false
		_follow_ups = _o.strikes_per_windup - 1
		return "strike"

	var dx := player_x - x
	var dist := absf(dx)
	var facing_player := int(signf(dx)) == dir
	var in_strike_range: bool = player_on_level and facing_player and dist <= _o.strike_range

	if _follow_ups > 0:
		_follow_ups -= 1
		if in_strike_range:
			return "strike"
		_follow_ups = 0

	if player_on_level and dist <= _o.aggro_range and not facing_player and dist > 2.0:
		dir = -dir
		return "turn"
	if in_strike_range:
		_winding_up = true
		return "windup"

	var chasing: bool = player_on_level and facing_player and dist <= _o.aggro_range
	if chasing and _leap_cooldown == 0 and _o.get("leap_px", 0.0) > 0.0 and dist <= _o.get("leap_range", 0.0):
		var target := x + dir * minf(_o.leap_px, dist - _o.strike_range * 0.6)
		target = clampf(target, _o.min_x, _o.max_x)
		if absf(target - x) >= _o.chase_step_px:
			x = target
			_leap_cooldown = _o.get("leap_cooldown_kicks", 4)
			return "leap"
	# Don't walk into the player — hold position and let them come into range.
	var step: float = minf(_o.chase_step_px, maxf(0.0, dist - _o.strike_range * 0.6)) if chasing else _o.step_px
	var nx := x + dir * step
	if nx < _o.min_x or nx > _o.max_x:
		if chasing:
			return "none" # edge of its floor: wait there, facing the player
		dir = -dir
		return "turn"
	if step < 1.0:
		return "none"
	x = nx
	return "step"


## hit: {damage: int, breaks_shield: bool}
func take_hit(hit: Dictionary) -> String:
	if not alive:
		return "ignored"
	if shield:
		if not hit.breaks_shield:
			return "blocked"
		shield = false
		_winding_up = false
		_follow_ups = 0
		_stagger = _o.stagger_kicks
		return "shieldBroken"
	hp = maxi(0, hp - int(hit.damage))
	if hp == 0:
		alive = false
		return "killed"
	return "damaged"
