extends Node
## Main scene: runs the current room of GameState and swaps it when the hero walks through a door
## (GameState.room_requested). The start room uses the scene saved by tools/build_vertical_slice.gd
## when it exists; every other room (and the start room before that tool has run) is built in
## memory by SliceBuilder from its data script in World1.ROOMS.

const SLICE_PATH := "res://scenes/vertical_slice.tscn"

var _tileset: TileSet
var _room: Node


func _ready() -> void:
	GameState.room_requested.connect(_load_room)
	_load_room(GameState.room)


func _load_room(room_id: String) -> void:
	if is_instance_valid(_room):
		remove_child(_room)
		_room.free() # frees now, while GameState.transitioning keeps the music running
	var room: Node
	if room_id == World1.START_ROOM and ResourceLoader.exists(SLICE_PATH):
		room = (load(SLICE_PATH) as PackedScene).instantiate()
	else:
		if room_id == World1.START_ROOM:
			push_warning("%s not found — building it in memory. Run tools/build_vertical_slice.gd (Ctrl+Shift+X) to save it." % SLICE_PATH)
		if _tileset == null:
			_tileset = SliceBuilder.build_tileset()
		room = SliceBuilder.build(_tileset, room_id)
	_room = room
	add_child(room)
