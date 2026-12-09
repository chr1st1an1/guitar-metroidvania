extends Node
## Main scene: runs the generated vertical slice, or — if tools/build_vertical_slice.gd has not
## been run yet — builds the same scene in memory so the project always starts.

const SLICE_PATH := "res://scenes/vertical_slice.tscn"


func _ready() -> void:
	var slice: Node
	if ResourceLoader.exists(SLICE_PATH):
		slice = (load(SLICE_PATH) as PackedScene).instantiate()
	else:
		push_warning("%s not found — building it in memory. Run tools/build_vertical_slice.gd (Ctrl+Shift+X) to save it." % SLICE_PATH)
		slice = SliceBuilder.build(SliceBuilder.build_tileset())
	add_child(slice)
