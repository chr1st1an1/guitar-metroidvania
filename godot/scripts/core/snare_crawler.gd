class_name SnareCrawler
extends RefCounted
## Snare Crawler — pure enemy logic (1:1 with src/core/SnareCrawler.ts).
## Moves only on the SNARE (beats 2 and 4): hops one step on its floor, or towards the player
## once it notices them. No shield — one ON-BEAT riff kills it.
##
## Actions: "none" | "hop" | "turn".  Hit results: "damaged" | "killed" | "ignored".

var x: float
var dir := -1
var hp: int
var alive := true
## True when the last on_snare chased the player (the view then springs instead of walking).
var chasing := false
var _o: Dictionary


## o: {x, min_x, max_x, hp, hop_px, aggro_range}
func _init(o: Dictionary) -> void:
	_o = o
	x = o.x
	hp = o.hp


func on_snare(player_x: float, player_on_level: bool) -> String:
	if not alive:
		return "none"
	var dx := player_x - x
	chasing = player_on_level and absf(dx) <= _o.aggro_range and absf(dx) > 2.0
	if chasing:
		dir = 1 if dx > 0.0 else -1
	var nx: float = x + dir * _o.hop_px
	if nx < _o.min_x or nx > _o.max_x:
		if chasing:
			return "none"
		dir = -dir
		return "turn"
	x = nx
	return "hop"


func take_hit(damage: int) -> String:
	if not alive:
		return "ignored"
	hp = maxi(0, hp - damage)
	if hp == 0:
		alive = false
		return "killed"
	return "damaged"
