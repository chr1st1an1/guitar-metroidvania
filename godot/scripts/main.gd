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
	if Cfg.START_FULLSCREEN and not _is_fullscreen():
		_toggle_fullscreen()


## F11 or Alt+Enter: switch between window and full screen. The picture keeps whole-number pixel
## scaling (project stretch scale_mode = integer), so a screen that is not a multiple of 768x432
## gets a black border.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_F11 or (key.keycode == KEY_ENTER and key.alt_pressed):
		_toggle_fullscreen()
		get_viewport().set_input_as_handled()


func _is_fullscreen() -> bool:
	var mode := DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


func _toggle_fullscreen() -> void:
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_WINDOWED if _is_fullscreen() else DisplayServer.WINDOW_MODE_FULLSCREEN)


func _load_room(room_id: String) -> void:
	if is_instance_valid(_room):
		remove_child(_room)
		_room.free() # frees now, while GameState.transitioning keeps the music running
	_room = SliceBuilder.build(_tileset, room_id)
	add_child(_room)
