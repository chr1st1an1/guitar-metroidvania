@tool
extends EditorScript
## Builds the World 1 resources: open this file in the Script editor and press Ctrl+Shift+X
## (File > Run).
##
##  1. res://tiles/vertical_slice_tileset.tres — collision TileSet of 16x16 tiles (tiles.png: stone,
##     top, stoneAlt, ceiling; cracked.png: barrier), each with a full-square collision polygon. The
##     World 1 art (world1_terrain.png, 32x32 dual-grid tiles) is a separate layer in each room.
##  2. res://scenes/rooms/<id>.tscn — every room of World1.ROOMS, to look at in the editor.
##
## The game itself (scenes/main.tscn) builds each room in memory from its data script, so it never
## runs a stale saved room; only the TileSet is read from disk.

const TILESET_PATH := "res://tiles/vertical_slice_tileset.tres"
const ROOMS_DIR := "res://scenes/rooms"


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://tiles")
	DirAccess.make_dir_recursive_absolute(ROOMS_DIR)

	var tileset := SliceBuilder.build_tileset()
	var err := ResourceSaver.save(tileset, TILESET_PATH)
	if err != OK:
		push_error("Could not save %s (error %d)" % [TILESET_PATH, err])
		return
	# Reload so the scenes reference the saved file instead of embedding a copy.
	tileset = ResourceLoader.load(TILESET_PATH, "", ResourceLoader.CACHE_MODE_REPLACE)

	for room_id in World1.ROOMS:
		var root := SliceBuilder.build(tileset, room_id)
		var packed := PackedScene.new()
		err = packed.pack(root)
		root.free()
		var path := "%s/%s.tscn" % [ROOMS_DIR, room_id]
		if err == OK:
			err = ResourceSaver.save(packed, path)
		if err != OK:
			push_error("Could not save %s (error %d)" % [path, err])
			continue
		var m := World1.map(room_id)
		print("[build_vertical_slice] Saved %s (%d x %d tiles)." % [path, m[0].length(), m.size()])
	EditorInterface.get_resource_filesystem().scan()
	print("[build_vertical_slice] Saved %s." % TILESET_PATH)
