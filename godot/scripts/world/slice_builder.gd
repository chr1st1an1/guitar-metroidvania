@tool
class_name SliceBuilder
extends RefCounted
## Builds a room's scene tree from its map (World1.ROOMS; the test room by default) — used by
## tools/build_vertical_slice.gd (which saves every room as res://scenes/rooms/<id>.tscn) and
## by scripts/main.gd, which builds every other room (and the test room, if not generated) in memory.
##
## Node scripts are attached with set_script(), so this also works inside the editor, where
## non-tool scripts cannot be instantiated with .new().

const TILE := Cfg.TILE
## Map of the room being built (set by build()).
static var _map: Array = []
## Procedural 16x16 tiles (collision layer; visible only when the World 1 art is missing).
const TILES := {"stone": 0, "top": 1, "stoneAlt": 2, "ceiling": 3}
## Terrain classes of a map cell — same as TERRAIN in src/data/terrain.ts.
const EMPTY := 0
const FLOOR := 1
const WALL := 2
## World 1 dual-grid art: atlas of 32x32 tiles, 9 per row, drawn at scale 0.5 (tools/make_world1_tiles.py).
const TERRAIN_ART := 32
## world1_lips.png: lip height and the row of the floor surface inside it (art px).
const LIP_H := 16
const LIP_SURFACE := 12
const TERRAIN_ATLAS_COLUMNS := 9
## Variants of the walkable floor surface (atlas 81..86) and of the brick fill (87..93), as in
## src/data/terrain.ts.
const FLOOR_TOP := 9 + 27
const FLOOR_TOP_VARIANTS := 6
const FLOOR_FILL := 1 + 3 + 9 + 27
const FLOOR_FILL_VARIANTS := 7
const SOURCE_STONE := 0
const SOURCE_CRACKED := 1
const GEN := "res://assets/generated/"
## World 1 terrain art: world1_terrain.png (288x352 dual-grid atlas), world1_cracked.png (32x32).
const WORLD_TILES := "res://assets/world_1_assets/"
const HERO_DIR := "res://assets/"
const RUN_DIR := "res://assets/hero_running/east/"
const IDLE_DIR := "res://assets/hero_idle_annimation/"
const JUMP_DIR := "res://assets/hero_jumping_annimation/east/"
const ATTACK_DIR := "res://assets/hero_attack_animation/east/"
## Optional: attack while running (PixelLab "running attack"); without it the run cycle keeps going.
const RUN_ATTACK_DIR := "res://assets/hero_run_attack/east/"

const S_SLICE := "res://scripts/world/vertical_slice.gd"
const S_PARALLAX := "res://scripts/world/parallax_backdrop.gd"
const S_PLAYER := "res://scripts/entities/player.gd"
const S_KNIGHT := "res://scripts/entities/knight.gd"
const S_CRAWLER := "res://scripts/entities/crawler.gd"
const S_HUD := "res://scripts/ui/hud.gd"
const S_BAR := "res://scripts/ui/rhythm_bar.gd"
const S_KEYS := "res://scripts/ui/key_debug.gd"
const S_GLOW := "res://scripts/ui/glow.gd"


# ------------------------------------------------------------------ tileset

## 16x16 collision TileSet: source 0 = stone (tiles.png: stone, top, stoneAlt, ceiling), source 1 =
## cracked barrier (cracked.png). Every tile has a full-square collision polygon on physics layer 0.
## These procedural tiles are hidden when the World 1 art (terrain_tileset) is available.
static func build_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 1)
	ts.set_physics_layer_collision_mask(0, 0)
	_add_atlas(ts, SOURCE_STONE, load(GEN + "tiles.png"))
	_add_atlas(ts, SOURCE_CRACKED, load(GEN + "cracked.png"))
	return ts


## 32x32 art-only TileSet (no collision) from a theme's terrain atlas (Cfg.ROOM_THEMES[..].terrain;
## default: the forge's world1_terrain.png), or null if the file is missing.
static func terrain_tileset(terrain: Dictionary = {}) -> TileSet:
	var t: Dictionary = terrain if not terrain.is_empty() else Cfg.room_theme(Cfg.DEFAULT_THEME).terrain
	var path: String = t.atlas
	var columns: int = t.columns
	var count: int = t.tiles
	if not ResourceLoader.exists(path):
		push_warning("[tiles] Missing %s — showing the procedural tiles." % path)
		return null
	var tex: Texture2D = load(path)
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TERRAIN_ART, TERRAIN_ART)
	var src := TileSetAtlasSource.new()
	src.texture = tex
	src.texture_region_size = Vector2i(TERRAIN_ART, TERRAIN_ART)
	ts.add_source(src, 0)
	for i in range(1, count):
		src.create_tile(Vector2i(i % columns, i / columns))
	return ts


## Empty, floor or wall — same rule as terrainClass() in src/data/terrain.ts: a wall column
## continues up and down through the solid cells it touches, to the edge of the map. Cells outside
## the map repeat the nearest edge cell.
static func terrain_class(room: Array, r: int, c: int) -> int:
	var rr := clampi(r, 0, room.size() - 1)
	var cc := clampi(c, 0, (room[rr] as String).length() - 1)
	var own := _base_class(room, rr, cc)
	if own != FLOOR:
		return own
	for dr in [-1, 1]:
		var y: int = rr + dr
		while _in_room(room, y, cc) and _room_at(room, y, cc) == "#":
			if _base_class(room, y, cc) == WALL:
				return WALL
			y += dr
	return FLOOR


## Class of a solid cell on its own: wall when its solid run is taller than it is wide, but only
## the middle column of such a mass (no identical columns side by side); otherwise floor.
static func _base_class(room: Array, r: int, c: int) -> int:
	var row: String = room[r]
	if row[c] != "#":
		return EMPTY
	if _run(room, r, c, 1, 0) <= _run(room, r, c, 0, 1):
		return FLOOR
	var lo := c
	var hi := c
	while lo > 0 and row[lo - 1] == "#":
		lo -= 1
	while hi < row.length() - 1 and row[hi + 1] == "#":
		hi += 1
	return WALL if c == (lo + hi) / 2 else FLOOR


## Atlas index of the dual-grid tile on the corner above-left of cell (vr, vc); 0 = nothing.
static func terrain_tile(room: Array, vr: int, vc: int) -> int:
	var i := terrain_class(room, vr - 1, vc - 1) + 3 * terrain_class(room, vr - 1, vc) \
		+ 9 * terrain_class(room, vr, vc - 1) + 27 * terrain_class(room, vr, vc)
	# Variants picked by a fixed hash of the position (same as src/data/terrain.ts).
	if i == FLOOR_TOP:
		var h := (vc * vc * 7 + vr * 5 + vc * 3) % 13
		return 81 + h if h < FLOOR_TOP_VARIANTS else i
	if i == FLOOR_FILL:
		var h := (vc * vc * 7 + vr * vr * 11 + vc * vr * 3 + vr) % 17
		return 81 + FLOOR_TOP_VARIANTS + h if h < FLOOR_FILL_VARIANTS else i
	return i


## Atlas index for a "solid" terrain theme (one terrain vs empty, e.g. the caves): every '#' is
## stone; index = 1*TL + 2*TR + 4*BL + 8*BR, the walkable surface (12) and the solid fill (15) get
## variants by a fixed hash (16.. top variants, then fill variants; tools/make_cave_tiles.py).
## Cells outside the map repeat the nearest edge cell, as in terrain_class().
static func terrain_tile_solid(room: Array, vr: int, vc: int, top_variants: int, fill_variants: int) -> int:
	var i := 0
	var corners := [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]
	for k in corners.size():
		var d: Vector2i = corners[k]
		var rr := clampi(vr + d.y, 0, room.size() - 1)
		var cc := clampi(vc + d.x, 0, (room[rr] as String).length() - 1)
		if (room[rr] as String)[cc] == "#":
			i += 1 << k
	if i == 12 and top_variants > 0:
		var h := (vc * vc * 7 + vr * 5 + vc * 3) % 11
		return 16 + h if h < top_variants else i
	if i == 15 and fill_variants > 0:
		var h := (vc * vc * 7 + vr * vr * 11 + vc * vr * 3 + vr) % 13
		return 16 + top_variants + h if h < fill_variants else i
	return i


## Procedural tile of a solid cell — same as fallbackTile() in src/data/terrain.ts.
static func fallback_tile(room: Array, r: int, c: int) -> int:
	if r > 0 and _room_at(room, r - 1, c) != "#":
		return TILES.top
	if r < room.size() - 1 and _room_at(room, r + 1, c) != "#" and _room_at(room, r + 1, c) != "C":
		return TILES.ceiling
	return TILES.stoneAlt if (c * 7 + r * 13) % 11 == 0 else TILES.stone


## Length of the run of solid '#' cells through (r, c) along one axis.
static func _run(room: Array, r: int, c: int, dr: int, dc: int) -> int:
	var n := 0
	var rr := r
	var cc := c
	while _in_room(room, rr, cc) and _room_at(room, rr, cc) == "#":
		n += 1
		rr += dr
		cc += dc
	rr = r - dr
	cc = c - dc
	while _in_room(room, rr, cc) and _room_at(room, rr, cc) == "#":
		n += 1
		rr -= dr
		cc -= dc
	return n


static func _in_room(room: Array, r: int, c: int) -> bool:
	return r >= 0 and r < room.size() and c >= 0 and c < (room[r] as String).length()


## Map character; outside the map counts as solid.
static func _room_at(room: Array, r: int, c: int) -> String:
	if not _in_room(room, r, c):
		return "#"
	return (room[r] as String)[c]


static func _add_atlas(ts: TileSet, id: int, tex: Texture2D) -> void:
	var src := TileSetAtlasSource.new()
	src.texture = tex
	src.texture_region_size = Vector2i(TILE, TILE)
	ts.add_source(src, id)
	var h := TILE / 2.0
	var square := PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])
	for i in tex.get_width() / TILE:
		var coords := Vector2i(i, 0)
		src.create_tile(coords)
		var td := src.get_tile_data(coords, 0)
		td.add_collision_polygon(0)
		td.set_collision_polygon_points(0, 0, square)


# ------------------------------------------------------------------ scene

static func _node(type_node: Node, node_name: String, parent: Node, script_path: String = "") -> Node:
	type_node.name = node_name
	if script_path != "":
		type_node.set_script(load(script_path))
	parent.add_child(type_node)
	return type_node


static func _sprite(parent: Node, node_name: String, tex_file: String, pos: Vector2, z: int, offset = null) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(GEN + tex_file)
	s.position = pos
	s.z_index = z
	if offset != null:
		s.centered = false
		s.offset = offset
	_node(s, node_name, parent)
	return s


static func _glow(parent: Node, node_name: String, pos: Vector2, radius: float, c: Color, z: int) -> Node2D:
	var g: Node2D = _node(Node2D.new(), node_name, parent, S_GLOW)
	g.position = pos
	g.z_index = z
	g.set("radius", radius)
	g.set("color", c)
	g.material = Fx.add_material()
	return g


## Rising embers: tiny additive squares that fade from gold to dark red (pixel-sized, no texture).
static func _embers(parent: Node, node_name: String, pos: Vector2, extents: Vector2, amount: int, lifetime: float, z: int) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.position = pos
	p.z_index = z
	p.amount = maxi(1, amount)
	p.lifetime = lifetime
	p.preprocess = lifetime
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = extents
	p.direction = Vector2(0, -1)
	p.spread = 25.0
	p.gravity = Vector2(0, -6)
	p.initial_velocity_min = 6.0
	p.initial_velocity_max = 18.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	var ramp := Gradient.new()
	ramp.set_color(0, Cfg.pal("gold"))
	ramp.set_color(1, Cfg.pal("fireDark", 0.0))
	ramp.add_point(0.4, Cfg.pal("fire", 0.9))
	p.color_ramp = ramp
	p.material = Fx.add_material()
	_node(p, node_name, parent)
	return p


static func _is_solid(r: int, c: int) -> bool:
	var m := _map
	return r >= 0 and r < m.size() and c >= 0 and c < m[r].length() and m[r][c] == "#"


## Rubble lips (world1_lips.png from tools/make_world1_tiles.py): art over the top edge of the
## walkable floor so the ground line is not ruler-straight. Collision stays flat. Only on floor cells
## whose neighbours left and right are floor too (lips never hang over a platform end); variant by a
## fixed hash of the position. Drawn in front of the characters, so feet stand among the rubble.
static func _add_lips(world: Node, map: Array, path: String) -> void:
	if path == "" or not ResourceLoader.exists(path):
		return
	var tex: Texture2D = load(path)
	var count := int(tex.get_width() / TERRAIN_ART)
	var root: Node2D = _node(Node2D.new(), "Lips", world)
	root.z_index = 31
	var surface := func(r: int, c: int) -> bool:
		return _is_solid(r, c) and r > 0 and not _is_solid(r - 1, c) and map[r - 1][c] != "C" \
			and not (map[r - 1][c] as String).is_valid_int()
	for r in range(1, map.size()):
		for c in range(1, (map[r] as String).length() - 1):
			if not (surface.call(r, c) and surface.call(r, c - 1) and surface.call(r, c + 1)):
				continue
			var h := (c * c * 13 + r * 7 + c * 5) % 10
			if h >= count:
				continue
			var lip := Sprite2D.new()
			lip.texture = tex
			lip.region_enabled = true
			lip.region_rect = Rect2(h * TERRAIN_ART, 0, TERRAIN_ART, LIP_H)
			lip.centered = false
			lip.scale = Vector2.ONE * TILE / TERRAIN_ART
			lip.position = Vector2(c * TILE, r * TILE - LIP_SURFACE * TILE / float(TERRAIN_ART))
			_node(lip, "Lip_%d_%d" % [c, r], root)


## Door digit cell: one Marker2D per door (World/Doors/Door<digit>, group "door"), meta "door" =
## digit and "rect" = the opening in world units; its position is the bottom cell's floor point.
static func _add_door_cell(doors_root: Node2D, digit: String, cell: Rect2) -> void:
	var m := doors_root.get_node_or_null("Door" + digit) as Marker2D
	if m == null:
		m = Marker2D.new()
		m.set_meta("door", digit)
		m.set_meta("rect", cell)
		m.add_to_group("door", true)
		_node(m, "Door" + digit, doors_root)
	var r: Rect2 = (m.get_meta("rect") as Rect2).merge(cell)
	m.set_meta("rect", r)
	m.position = Vector2(r.get_center().x, r.end.y)


## Node name of the barrier art sprite on a cracked cell (World/BarrierArt/<name>).
static func barrier_block_name(cell: Vector2i) -> String:
	return "Crack_%d_%d" % [cell.x, cell.y]


## Patrol range (world x of the outermost tile centres) along the floor an enemy stands on.
static func patrol_range(r: int, c: int, max_tiles: int) -> Dictionary:
	var m := _map
	var walkable := func(col: int) -> bool:
		var ch: String = m[r][col]
		return ch != "#" and ch != "C" and not ch.is_valid_int() and _is_solid(r + 1, col)
	var lo := c
	var hi := c
	while c - lo < max_tiles and walkable.call(lo - 1):
		lo -= 1
	while hi - c < max_tiles and walkable.call(hi + 1):
		hi += 1
	return {"lo": lo * TILE + TILE / 2.0, "hi": hi * TILE + TILE / 2.0, "centre": c * TILE + TILE / 2.0}


## Hero run-cycle frames: every PNG in the folder, in natural name order (replaces the Vite plugin).
static func run_frames() -> Array[Texture2D]:
	return frames_in(RUN_DIR)


## Hero idle (breathing) frames, same rules as run_frames().
static func idle_frames() -> Array[Texture2D]:
	return frames_in(IDLE_DIR)


## Hero jump frames (take-off .. landing), same rules as run_frames().
static func jump_frames() -> Array[Texture2D]:
	return frames_in(JUMP_DIR)


## Hero attack frames, same rules as run_frames().
static func attack_frames() -> Array[Texture2D]:
	return frames_in(ATTACK_DIR)


## Hero attack-while-running frames (optional folder), same rules as run_frames().
static func run_attack_frames() -> Array[Texture2D]:
	return frames_in(RUN_ATTACK_DIR)   # empty when the folder does not exist


static func frames_in(folder: String) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	var names: Array[String] = []
	var dir := DirAccess.open(folder)
	if dir == null:
		return out
	for f in dir.get_files():
		f = f.trim_suffix(".import").trim_suffix(".remap")
		if f.get_extension().to_lower() == "png" and not names.has(f):
			names.append(f)
	names.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	for n in names:
		var t: Texture2D = load(folder + n)
		if t:
			out.append(t)
	return out


## A hero pose PNG from assets/, or null if it does not exist. The jump pose is
## hero_jumping.png, with hero_jump.png as the older name.
static func hero_pose(file: String) -> Texture2D:
	var tex := _pose(file)
	if tex == null and file == "hero_jumping.png":
		tex = _pose("hero_jump.png")
	return tex


static func _pose(file: String) -> Texture2D:
	var path := HERO_DIR + file
	return load(path) if ResourceLoader.exists(path) else null


## Builds the whole scene. tileset: from build_tileset() (or the saved .tres).
static func build(tileset: TileSet, room_id: String = World1.START_ROOM) -> Node2D:
	_map = World1.map(room_id)
	var map := _map
	var theme_name := World1.theme(room_id)
	var theme: Dictionary = Cfg.room_theme(theme_name)
	var terrain_def: Dictionary = theme.get("terrain", {})
	var root: Node2D = Node2D.new()
	root.name = "VerticalSlice"
	root.set_script(load(S_SLICE))
	root.set("room_id", room_id)

	# --- parallax backdrop (screen space, 2x)
	var plx := CanvasLayer.new()
	plx.layer = -1
	plx.scale = Vector2(Cfg.RENDER_SCALE, Cfg.RENDER_SCALE)
	_node(plx, "Parallax", root)
	var bg: Node2D = _node(Node2D.new(), "Background", plx, S_PARALLAX)
	bg.set("room_theme", theme_name)
	ParallaxBackdrop.populate(bg)

	# --- world
	var world: Node2D = _node(Node2D.new(), "World", root)
	var tiles := TileMapLayer.new()
	tiles.tile_set = tileset
	tiles.z_index = 10
	_node(tiles, "Tiles", world)
	var cracked := TileMapLayer.new()
	cracked.tile_set = tileset
	cracked.z_index = 12
	_node(cracked, "Cracked", world)
	var decor: Node2D = _node(Node2D.new(), "Decor", world)
	var enemies: Node2D = _node(Node2D.new(), "Enemies", world)
	var spawn := Vector2(64, 13 * TILE)

	# World 1 art: dual-grid terrain (32x32 at scale 0.5, half a cell up-left) + barrier sprites.
	# The 16x16 collision layers above stay, made transparent (alpha 0 keeps their collision).
	var terrain_ts := terrain_tileset(terrain_def)
	var crack_tex: Texture2D = null
	if terrain_ts != null:
		tiles.modulate = Color(1, 1, 1, 0)
		cracked.modulate = Color(1, 1, 1, 0)
		var terrain := TileMapLayer.new()
		terrain.tile_set = terrain_ts
		terrain.scale = Vector2.ONE * TILE / TERRAIN_ART
		terrain.position = -Vector2.ONE * TILE / 2.0
		terrain.z_index = 10
		_node(terrain, "Terrain", world)
		var solid_mode: bool = terrain_def.get("mode", "floor_wall") == "solid"
		var columns: int = terrain_def.get("columns", TERRAIN_ATLAS_COLUMNS)
		var top_variants: int = terrain_def.get("top_variants", 0)
		var fill_variants: int = terrain_def.get("fill_variants", 0)
		for vr in map.size() + 1:
			for vc in (map[0] as String).length() + 1:
				var i: int = terrain_tile_solid(map, vr, vc, top_variants, fill_variants) if solid_mode \
					else terrain_tile(map, vr, vc)
				if i > 0:
					terrain.set_cell(Vector2i(vc, vr), 0, Vector2i(i % columns, i / columns))
		_add_lips(world, map, terrain_def.get("lips", ""))
		var crack_path: String = terrain_def.get("cracked", "")
		if crack_path != "" and ResourceLoader.exists(crack_path):
			crack_tex = load(crack_path)
		else:
			cracked.modulate = Color.WHITE
	var barrier_art: Node2D = _node(Node2D.new(), "BarrierArt", world)
	var doors_root: Node2D = _node(Node2D.new(), "Doors", world)
	for r in map.size():
		var row: String = map[r]
		for c in row.length():
			var ch := row[c]
			var x := float(c * TILE)
			var y := float(r * TILE)
			match ch:
				"#":
					tiles.set_cell(Vector2i(c, r), SOURCE_STONE, Vector2i(fallback_tile(map, r, c), 0))
				"C":
					cracked.set_cell(Vector2i(c, r), SOURCE_CRACKED, Vector2i(0, 0))
					if crack_tex != null:
						var block := Sprite2D.new()
						block.texture = crack_tex
						block.scale = Vector2.ONE * TILE / crack_tex.get_width()
						block.position = Vector2(x, y) + Vector2.ONE * TILE / 2.0
						block.z_index = 12
						_node(block, barrier_block_name(Vector2i(c, r)), barrier_art)
				"S":
					spawn = Vector2(x + TILE / 2.0, y + TILE)
				"D":
					var d := _sprite(world, "Dummy%d" % c, "dummy.png", Vector2(x + TILE / 2.0, y + TILE), 20, Vector2(-8, -24))
					d.add_to_group("dummy", true)
				"A":
					var amp := _sprite(decor, "Amp%d" % c, "amp.png", Vector2(x, y + TILE), 8, Vector2(0, -32))
					amp.add_to_group("amp", true)
				"T":
					var tx := x + TILE / 2.0
					var ty := y + TILE / 2.0
					_sprite(decor, "Sconce%d_%d" % [c, r], "sconce.png", Vector2(tx, ty + 4), 6)
					var L: Dictionary = Cfg.LIGHTING
					var tg := _glow(decor, "TorchGlow%d_%d" % [c, r], Vector2(tx, ty - 4), L.torch_light_radius,
							Cfg.pal("fire", L.torch_light_alpha), 4)
					tg.set("bands", L.torch_light_bands)
					tg.add_to_group("beat_glow", true)
					if L.embers and L.torch_embers > 0:
						_embers(decor, "TorchEmbers%d_%d" % [c, r], Vector2(tx, ty - 8), Vector2(2, 1), L.torch_embers, 1.2, 8)
					var flame := _sprite(decor, "Flame%d_%d" % [c, r], "flame.png", Vector2(tx, ty + 1), 7, Vector2(-4, -12))
					flame.add_to_group("flame", true)
				"P":
					_sprite(decor, "PedalPedestal", "pedestal.png", Vector2(x + TILE / 2.0, y + TILE), 15, Vector2(-10, -10))
					var pg := _glow(decor, "PedalGlow", Vector2(x + TILE / 2.0, y + 2), 18, Cfg.pal("fire", 0.12), 5)
					pg.add_to_group("beat_glow", true)
					var pedal := _sprite(world, "Pedal", "pedal.png", Vector2(x + TILE / 2.0, y - 2), 16)
					pedal.set_meta("base_y", y - 2)
				"K":
					var kp := patrol_range(r, c, Cfg.KNIGHT.patrol_tiles)
					var k: Node2D = _node(Node2D.new(), "Knight%d" % c, enemies, S_KNIGHT)
					k.position = Vector2(kp.centre, (r + 1) * TILE)
					k.z_index = 22
					k.set("min_x", kp.lo)
					k.set("max_x", kp.hi)
					k.add_to_group("knight", true)
					var ks := _sprite(k, "Sprite", "knight.png", Vector2.ZERO, 0, Vector2(-12, -28))
					ks.hframes = 5
					_sprite(k, "Pendulum", "pendulum.png", Vector2(0, -22), -1, Vector2(-1.5, -12))
					_sprite(k, "Shield", "knight_shield.png", Vector2(-8, -11), 1)
				"N":
					var np := patrol_range(r, c, Cfg.CRAWLER.patrol_tiles)
					var n: Node2D = _node(Node2D.new(), "Crawler%d" % c, enemies, S_CRAWLER)
					n.position = Vector2(np.centre, (r + 1) * TILE)
					n.z_index = 22
					n.set("min_x", np.lo)
					n.set("max_x", np.hi)
					n.add_to_group("crawler", true)
					var cs := _sprite(n, "Sprite", "crawler.png", Vector2.ZERO, 0, Vector2(-8, -12))
					cs.hframes = 2
				"R":
					var cp: Node2D = _node(Node2D.new(), "Checkpoint%d" % c, world)
					cp.position = Vector2(x + TILE / 2.0, y + TILE)
					cp.add_to_group("checkpoint", true)
					var ped := _sprite(cp, "Pedestal", "pedestal.png", Vector2.ZERO, 15, Vector2(-10, -10))
					ped.self_modulate = Cfg.pal("purpleLight")
					_glow(cp, "Glow", Vector2(0, -14), 14, Cfg.pal("purple", 0.15), 5)
				"E":
					_sprite(world, "Gate", "gate.png", Vector2(x, y + TILE), 7, Vector2(0, -48))
				"1", "2", "3", "4", "5", "6", "7", "8", "9":
					_add_door_cell(doors_root, ch, Rect2(x, y, TILE, TILE))

	for s in (World1.signs(room_id) if Cfg.SHOW_WALL_SIGNS else []):
		var label := PixelText.make(s.text, Vector2(s.col * TILE, s.row * TILE), Cfg.pal("steel"))
		label.z_index = 6
		label.modulate.a = 0.85
		_node(label, "Sign%d_%d" % [s.col, s.row], decor)

	var marker := Marker2D.new()
	marker.position = spawn
	_node(marker, "Spawn", world)

	# --- player
	var player: CharacterBody2D = _node(CharacterBody2D.new(), "Player", world, S_PLAYER)
	player.position = spawn
	player.z_index = 30
	player.collision_layer = 2
	player.collision_mask = 1
	player.set("pose_idle", _pose("hero_idle.png"))
	player.set("pose_run", _pose("hero_run.png"))
	player.set("pose_jump", hero_pose("hero_jumping.png"))
	player.set("pose_attack", _pose("hero_attack.png"))
	player.set("pose_jammed", _pose("hero_jammed.png"))
	player.set("run_frames", run_frames())
	player.set("idle_frames", idle_frames())
	player.set("jump_frames", jump_frames())
	player.set("attack_frames", attack_frames())
	var hero := Sprite2D.new()
	var idle: Texture2D = _pose("hero_idle.png")
	hero.texture = idle if idle else load(GEN + "hero.png")
	hero.scale = Vector2.ONE * (Cfg.HERO_ART.scale if idle else 1.0)
	_node(hero, "Sprite", player)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Cfg.HERO_ART.body
	shape.shape = rect
	shape.position = Vector2(0, -rect.size.y / 2.0)
	_node(shape, "Shape", player)

	var aura := _sprite(world, "Aura", "ring.png", Vector2.ZERO, 29)
	aura.visible = false
	_node(Node2D.new(), "Fx", world)

	# --- light: embers rising through the room, full-screen grade under the HUD
	if Cfg.LIGHTING.embers and theme.get("embers", true):
		var room_w := float(map[0].length() * TILE)
		var room_h := float(map.size() * TILE)
		var n := int(ceil(Cfg.LIGHTING.embers_per_screen * room_w / Cfg.GAME_WIDTH))
		_embers(world, "Embers", Vector2(room_w / 2.0, room_h), Vector2(room_w / 2.0, 4), n, 6.0, 5)
	if Cfg.LIGHTING.post_fx:
		var post := CanvasLayer.new()
		post.layer = 5
		post.scale = Vector2(Cfg.RENDER_SCALE, Cfg.RENDER_SCALE)
		_node(post, "PostFx", root)
		var grade_rect := ColorRect.new()
		grade_rect.size = Vector2(Cfg.GAME_WIDTH, Cfg.GAME_HEIGHT)
		grade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/post_fx.gdshader")
		var LT: Dictionary = Cfg.LIGHTING
		mat.set_shader_parameter("vignette", LT.vignette)
		mat.set_shader_parameter("vignette_steps", LT.vignette_steps)
		mat.set_shader_parameter("grade", LT.grade)
		mat.set_shader_parameter("pulse_strength", LT.beat_pulse)
		grade_rect.material = mat
		_node(grade_rect, "Grade", post)

	# --- camera: 2x integer zoom onto the 768x432 base resolution
	var cam := Camera2D.new()
	cam.zoom = Vector2(Cfg.RENDER_SCALE, Cfg.RENDER_SCALE)
	cam.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	cam.position = spawn
	_node(cam, "Camera", root)

	# --- HUD (screen space, 2x: 384x216 coordinates)
	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 10
	hud_layer.scale = Vector2(Cfg.RENDER_SCALE, Cfg.RENDER_SCALE)
	_node(hud_layer, "HudLayer", root)
	_node(Node2D.new(), "Banner", hud_layer)
	_node(Node2D.new(), "Hud", hud_layer, S_HUD)
	_node(Node2D.new(), "RhythmBar", hud_layer, S_BAR)
	_node(Node2D.new(), "KeyDebug", hud_layer, S_KEYS)

	# --- camera fade / flash overlay (covers the HUD, like Phaser's camera fade)
	var overlay := CanvasLayer.new()
	overlay.layer = 15
	overlay.scale = Vector2(Cfg.RENDER_SCALE, Cfg.RENDER_SCALE)
	_node(overlay, "Overlay", root)
	var fade := ColorRect.new()
	fade.size = Vector2(Cfg.GAME_WIDTH, Cfg.GAME_HEIGHT)
	fade.color = Color8(7, 6, 10)
	fade.modulate.a = 0.0
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_node(fade, "Fade", overlay)

	_build_title(root)
	_set_owner(root, root)
	return root


## Title screen (BootScene in the prototype): darkened backdrop, logo, hero, "press any key".
static func _build_title(root: Node) -> void:
	var title := CanvasLayer.new()
	title.layer = 20
	title.scale = Vector2(Cfg.RENDER_SCALE, Cfg.RENDER_SCALE)
	_node(title, "Title", root)
	var dim := ColorRect.new()
	dim.size = Vector2(Cfg.GAME_WIDTH, Cfg.GAME_HEIGHT)
	dim.color = Cfg.pal("void", 0.45)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_node(dim, "Dim", title)
	var box: Node2D = _node(Node2D.new(), "Box", title)
	var cx := Cfg.GAME_WIDTH / 2.0
	var h := float(Cfg.GAME_HEIGHT)
	var logo := PixelText.make("RIFF ABYSS", Vector2(cx, h * 0.24), Cfg.pal("fire"), Vector2(0.5, 0.5))
	logo.scale = Vector2(3, 3)
	_node(logo, "Logo", box)
	_node(PixelText.make("A RHYTHM METROIDVANIA", Vector2(cx, h * 0.36), Cfg.pal("purpleLight"), Vector2(0.5, 0.5)), "Subtitle", box)
	var hero := Sprite2D.new()
	var attack: Texture2D = _pose("hero_attack.png")
	if attack:
		hero.texture = attack
		# Same scale as in game: PNG art renders pixel-for-pixel.
		hero.scale = Vector2.ONE * Cfg.HERO_ART.scale
	else:
		hero.texture = load(GEN + "hero.png")
		hero.hframes = 9
		hero.frame = 8
	hero.position = Vector2(cx, h * 0.53)
	_node(hero, "Hero", box)
	_node(PixelText.make("PRESS ANY KEY OR CLICK TO ROCK", Vector2(cx, h * 0.72), Cfg.pal("chrome"), Vector2(0.5, 0.5)), "Prompt", box)
	_node(PixelText.make("BEST WITH HEADPHONES", Vector2(cx, h * 0.88), Cfg.pal("steel"), Vector2(0.5, 0.5)), "Headphones", box)


static func _set_owner(n: Node, owner_node: Node) -> void:
	for child in n.get_children():
		child.owner = owner_node
		_set_owner(child, owner_node)
