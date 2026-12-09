class_name DrumPattern
extends RefCounted
## The drum groove as pure data (1:1 with src/core/DrumPattern.ts). Shared by the synth (which
## renders it) and by gameplay (enemies that move on the kick / snare).

## Eighth notes per beat.
const STEPS_PER_BEAT := 2

## One bar of eighth notes: kicks on 1, 2&, 3, 3&; snare on 2 and 4.
const PATTERN := [
	{"kick": true, "hat": 0.9},
	{"hat": 0.5},
	{"snare": true, "hat": 0.8},
	{"kick": true, "hat": 0.5},
	{"kick": true, "hat": 0.9},
	{"kick": true, "hat": 0.5},
	{"snare": true, "hat": 0.8},
	{"hat": 0.6},
]


static func step_at(step: int) -> Dictionary:
	var n := PATTERN.size()
	return PATTERN[((step % n) + n) % n]


static func is_kick_step(step: int) -> bool:
	return step_at(step).get("kick", false)


static func is_snare_step(step: int) -> bool:
	return step_at(step).get("snare", false)
