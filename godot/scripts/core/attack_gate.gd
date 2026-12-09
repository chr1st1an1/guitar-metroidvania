class_name AttackGate
extends RefCounted
## Decides when the hero may attack again — 1:1 with src/core/AttackGate.ts.
##
## Anti-mash rules:
##  - ON-BEAT hit on beat n: the next attack unlocks when the hit window of beat n+1 opens.
##  - OFF-BEAT hit: the guitar "jams" for jam_sec.
##  - Pressing again during the post-hit cooldown counts as a miss and jams the guitar too.
##  - Presses during a jam are ignored.
## A fully charged Distortion attack is not gated: the caller fires it on release even while
## locked (and registers it, so an off-beat release still jams).

var _locked_until := -INF
var _lock_start := -INF
var _reason := "none" # "none" | "cooldown" | "jam"
var _jam_sec: float
var _rhythm: Node


## rhythm: the RhythmManager autoload (needs beat_time() and hit_window_ms).
func _init(rhythm: Node, jam_sec: float) -> void:
	_rhythm = rhythm
	_jam_sec = jam_sec


func can_attack(time: float) -> bool:
	return time >= _locked_until


func lock_reason(time: float) -> String:
	return "none" if can_attack(time) else _reason


## 1 right after locking -> 0 when unlocked (for UI).
func lock_progress(time: float) -> float:
	if can_attack(time):
		return 0.0
	var span := _locked_until - _lock_start
	return (_locked_until - time) / span if span > 0.0 else 0.0


## Records an attack that was allowed and judged, and locks accordingly.
func register(hit: Dictionary) -> void:
	_lock_start = hit.time
	if hit.judgement == "ON_BEAT":
		_reason = "cooldown"
		_locked_until = _rhythm.beat_time(hit.beat_index + 1) - _rhythm.hit_window_ms / 1000.0
	else:
		_reason = "jam"
		_locked_until = hit.time + _jam_sec


## A press that arrived while locked: during the cooldown it jams ("too fast"), during a jam it is ignored.
func press_while_locked(time: float) -> String:
	if lock_reason(time) != "cooldown":
		return "ignored"
	_lock_start = time
	_reason = "jam"
	_locked_until = time + _jam_sec
	return "jam"


func reset() -> void:
	_locked_until = -INF
	_reason = "none"
