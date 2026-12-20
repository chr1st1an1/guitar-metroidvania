@tool
class_name World1
extends RefCounted
## World 1 — room registry. Each room is a data script with MAP and SIGNS (see rooms/forge_gate.gd for
## the legend) and optionally DOORS: a digit 1-9 in MAP marks a door (cells with the same digit form one
## opening in the left or right edge), DOORS maps it to {"room": id, "door": digit} — the hero
## leaves through it and appears at that digit's door in the target room.

## Room the run starts in: the Rift — the hero steps out of a portal (INTRO := "portal" in the room
## data), walks west through the caves and reaches the Forge Gate's west door.
## F3 warps through WARP_ORDER for testing.
const START_ROOM := "arrival"

const ROOMS := {
	"arrival": preload("res://scripts/data/rooms/arrival.gd"),
	"cave_mouth": preload("res://scripts/data/rooms/cave_mouth.gd"),
	"cave_drop": preload("res://scripts/data/rooms/cave_drop.gd"),
	"cave_tunnel": preload("res://scripts/data/rooms/cave_tunnel.gd"),
	"forge_gate": preload("res://scripts/data/rooms/forge_gate.gd"),
	"foundry": preload("res://scripts/data/rooms/foundry.gd"),
	"anvil_halls": preload("res://scripts/data/rooms/anvil_halls.gd"),
}

## Order of the F3 test warp.
const WARP_ORDER := ["arrival", "cave_mouth", "cave_drop", "cave_tunnel", "forge_gate", "foundry", "anvil_halls"]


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


## Look of the room: a key of Cfg.ROOM_THEMES (const THEME in the room data, else Cfg.DEFAULT_THEME).
static func theme(id: String) -> String:
	return _consts(id).get("THEME", Cfg.DEFAULT_THEME)
