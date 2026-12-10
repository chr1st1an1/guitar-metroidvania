extends Node
## Main scene: builds the current room of GameState (World1.ROOMS) in memory with SliceBuilder and
## swaps it when the hero walks through a door (GameState.room_requested). The run starts in
## World1.START_ROOM. Uses the collision TileSet saved by tools/build_vertical_slice.gd when present.

const TILESET_PATH := "res://tiles/vertical_slice_tileset.tres"

var _tileset: TileSet
var _room: Node


func _ready() -> void:
	if ResourceLoader.exists(TILESET_PATH):
		_tileset = load(TILESET_PATH) as TileSet
	if _tileset == null:
		_tileset = SliceBuilder.build_tileset()
	GameState.room_requested.connect(_load_room)
	_load_room(GameState.room)


func _load_room(room_id: String) -> void:
	if is_instance_valid(_room):
		remove_child(_room)
		_room.free() # frees now, while GameState.transitioning keeps the music running
	_room = SliceBuilder.build(_tileset, room_id)
	add_child(_room)
