class_name Health
extends RefCounted
## Hit points — pure logic (1:1 with src/core/Health.ts).

var max_hp: int
var hp: int


func _init(p_max: int) -> void:
	max_hp = p_max
	hp = p_max


func ratio() -> float:
	return float(hp) / float(max_hp)


func is_dead() -> bool:
	return hp <= 0


## Applies damage and returns how much was actually taken.
func damage(amount: int) -> int:
	var before := hp
	hp = maxi(0, hp - maxi(0, amount))
	return before - hp


func heal(amount: int) -> void:
	hp = mini(max_hp, hp + maxi(0, amount))


func reset() -> void:
	hp = max_hp
