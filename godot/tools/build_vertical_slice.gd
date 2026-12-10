@tool
extends EditorScript
## Builds the vertical slice: open this file in the Script editor and press Ctrl+Shift+X
## (File > Run).
##
##  1. res://tiles/vertical_slice_tileset.tres — collision TileSet of 16x16 tiles (tiles.png: stone,
##     top, stoneAlt, ceiling; cracked.png: barrier), each with a full-square collision polygon. The
##     World 1 art (world1_terrain.png, 32x32 dual-grid tiles) is a separate layer in the scene.
##  2. res://scenes/vertical_slice.tscn — the complete room from scripts/data/test_room.gd: 3 parallax
##     layers (344x192 art at 2x), tile layout, cracked barrier, decor, dummies, Distortion pedal,
##     checkpoints, exit gate, Metronome Knights, Snare Crawlers, the player (64x64 PNG poses + run
##     frames), camera, metronome HUD and title screen.
##
## Re-run it after editing the map, the hero PNGs or the run-animation folder. scenes/main.tscn
## (the main scene) loads vertical_slice.tscn, or builds the same tree in memory if it is missing.

const TILESET_PATH := "res://tiles/vertical_slice_tileset.tres"
const SCENE_PATH := "res://scenes/vertical_slice.tscn"


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://tiles")
	DirAccess.make_dir_recursive_absolute("res://scenes")

	var tileset := SliceBuilder.build_tileset()
	var err := ResourceSaver.save(tileset, TILESET_PATH)
	if err != OK:
		push_error("Could not save %s (error %d)" % [TILESET_PATH, err])
		return
	# Reload so the scene references the saved file instead of embedding a copy.
	tileset = ResourceLoader.load(TILESET_PATH, "", ResourceLoader.CACHE_MODE_REPLACE)

	var root := SliceBuilder.build(tileset)
	var packed := PackedScene.new()
	err = packed.pack(root)
	root.free()
	if err != OK:
		push_error("Could not pack the vertical slice (error %d)" % err)
		return
	err = ResourceSaver.save(packed, SCENE_PATH)
	if err != OK:
		push_error("Could not save %s (error %d)" % [SCENE_PATH, err])
		return
	EditorInterface.get_resource_filesystem().scan()
	print("[build_vertical_slice] Saved %s and %s (%d x %d tiles)." % [
		TILESET_PATH, SCENE_PATH, TestRoom.MAP[0].length(), TestRoom.MAP.size()])
