@tool
class_name World1
extends RefCounted
## World 1 — room registry. Each room is a data script with MAP and SIGNS (see test_room.gd for the
## legend) and optionally DOORS: a digit 1-9 in MAP marks a door (cells with the same digit form one
## opening in the left or right edge), DOORS maps it to {"room": id, "door": digit} — the hero
## leaves through it and appears at that digit's door in the target room.

## Room the run starts in. The forge rooms are reached with F3 (test warp) until the altar
## sanctuary (A0) leads into them.
const START_ROOM := "test_room"

const ROOMS := {
	"test_room": preload("res://scripts/data/test_room.gd"),
	"forge_gate": preload("res://scripts/data/rooms/forge_gate.gd"),
	"foundry": preload("res://scripts/data/rooms/foundry.gd"),
}

## Order of the F3 test warp.
const WARP_ORDER := ["test_room", "forge_gate", "foundry"]


static func has_room(id: String) -> bool:
	return ROOMS.has(id)


static func _consts(id: String) -> Dictionary:
	var s: Script = ROOMS.get(id, ROOMS[START_ROOM])
	return s.get_script_constant_map()


static func map(id: String) -> Array:
	return _consts(id).get("MAP", [])


static func signs(id: String) -> Array:
	return _consts(id).get("SIGNS", [])


static func doors(id: String) -> Dictionary:
	return _consts(id).get("DOORS", {})


static func title(id: String) -> String:
	return _consts(id).get("TITLE", "")
