extends Node
## Autoload "GameState": progress that outlives a room — the room the hero is in, the door they
## came through, items (Distortion pedal), broken barriers per room, and HP / Gain carried between
## rooms. Rooms (VerticalSlice) read it when they start and write to it as things happen; main.gd
## swaps the room scene when change_room() is called.
##
## Not saved to disk yet (save stations come later): R restarts the run with reset().

## Emitted by change_room(); main.gd builds the requested room.
signal room_requested(room_id: String)

## Room the run starts in (see World1.ROOMS). F3 in game warps through the rooms for testing.
var start_room: String = World1.START_ROOM
var room: String = World1.START_ROOM
## Door digit of `room` the hero enters through ("" = the room's S spawn).
var entry_door := ""
## True while the screen fades out between rooms: the old room keeps the music running.
var transitioning := false

var has_distortion := false
## The arrival portal sequence (a room with INTRO := "portal") has played this run.
var intro_done := false
## room id -> Array[Vector2i] of cracked cells hit when a barrier was shattered.
var broken_barriers := {}
## Carried between rooms (-1 = not set yet: a fresh Health / Groove).
var hp := -1
var gain := -1.0


func reset() -> void:
	room = start_room
	entry_door = ""
	transitioning = false
	has_distortion = false
	intro_done = false
	broken_barriers.clear()
	hp = -1
	gain = -1.0


## Leave the current room: the next room is built by main.gd, the hero appears at `door` there.
func change_room(room_id: String, door: String) -> void:
	room = room_id
	entry_door = door
	transitioning = true
	room_requested.emit(room_id)


func barrier_broken(room_id: String, cell: Vector2i) -> void:
	var cells: Array = broken_barriers.get(room_id, [])
	if not cells.has(cell):
		cells.append(cell)
	broken_barriers[room_id] = cells


func broken_in(room_id: String) -> Array:
	return broken_barriers.get(room_id, [])
