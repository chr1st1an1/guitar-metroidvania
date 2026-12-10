@tool
class_name World1
extends RefCounted
## World 1 — room registry. Each room is a data script with MAP and SIGNS (see rooms/forge_gate.gd for
## the legend) and optionally DOORS: a digit 1-9 in MAP marks a door (cells with the same digit form one
## opening in the left or right edge), DOORS maps it to {"room": id, "door": digit} — the hero
## leaves through it and appears at that digit's door in the target room.

## Room the run starts in: the Forge Gate, right after the hero takes the guitar from the altar
## (the altar sanctum A0 comes later, behind its west wall). F3 warps through WARP_ORDER for testing.
const START_ROOM := "forge_gate"

const ROOMS := {
	"forge_gate": preload("res://scripts/data/rooms/forge_gate.gd"),
	"foundry": preload("res://scripts/data/rooms/foundry.gd"),
	"anvil_halls": preload("res://scripts/data/rooms/anvil_halls.gd"),
}

## Order of the F3 test warp.
const WARP_ORDER := ["forge_gate", "foundry", "anvil_halls"]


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
