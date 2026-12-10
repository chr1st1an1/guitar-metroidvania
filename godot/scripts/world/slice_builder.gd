@tool
class_name SliceBuilder
extends RefCounted
## Builds the vertical slice scene tree from TestRoom.MAP — used by tools/build_vertical_slice.gd
## (which saves it as res://scenes/vertical_slice.tscn) and by scripts/main.gd as an in-memory
## fallback when the scene has not been generated yet.
##
## Node scripts are attached with set_script(), so this also works inside the editor, where
## non-tool scripts cannot be instantiated with .new().

const TILE := Cfg.TILE
const TILES := {"stone": 0, "top": 1, "stoneAlt": 2, "ceiling": 3, "bricksLava": 4, "rubble": 5,
	"rubbleAlt": 6, "plateChain": 7, "plateCrown": 8, "plateVent": 9}
## Tiles in the full World 1 sheet; the procedural fallback (4 tiles) gets no wall variants.
const WALL_TILE_COUNT := 10
const SOURCE_STONE := 0
const SOURCE_CRACKED := 1
const GEN := "res://assets/generated/"
## Platform tiles built from the PixelLab sheet (160x16: stone, top, stoneAlt, ceiling + 6 wall variants; 16x16 cracked).
const WORLD_TILES := "res://assets/world_1_assets/"
const HERO_DIR := "res://assets/"
const RUN_DIR := "res://assets/hero_run_annimation/"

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

## 16x16 TileSet: source 0 = stone (tiles.png: stone, top, stoneAlt, ceiling), source 1 = cracked
## barrier (cracked.png). Every tile has a full-square collision polygon on physics layer 0.
static func build_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 1)
	ts.set_physics_layer_collision_mask(0, 0)
	_add_atlas(ts, SOURCE_STONE, _tile_texture(WORLD_TILES + "world1_tiles.png", "tiles.png"))
	_add_atlas(ts, SOURCE_CRACKED, _tile_texture(WORLD_TILES + "world1_cracked.png", "cracked.png"))
	return ts


## World 1 tiles (tools/make_world1_tiles.py), or the procedural ones exported from Phaser if missing.
static func _tile_texture(path: String, fallback: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path)
	push_warning("[tiles] Missing %s — using %s." % [path, fallback])
	return load(GEN + fallback)


## Tile for a solid '#' cell — same rule as src/data/wallTiles.ts (wallTile): ledge on top,
## ceiling underneath, otherwise wall fill varied by a deterministic hash of the cell.
static func wall_tile(room: Array, r: int, c: int, variants: bool) -> int:
	var top_open := r > 0 and _room_at(room, r - 1, c) != "#"
	if top_open:
		return TILES.top
	if r < room.size() - 1 and _room_at(room, r + 1, c) != "#" and _room_at(room, r + 1, c) != "C":
		return TILES.ceiling
	var h := (c * c * 7 + r * r * 13 + c * r * 5 + c * 3 + r) % 31
	if not variants:
		return TILES.stoneAlt if h < 8 else TILES.stone
	var deep := _room_at(room, r - 1, c) == "#" and _room_at(room, r + 1, c) == "#" \
		and _room_at(room, r, c - 1) == "#" and _room_at(room, r, c + 1) == "#"
	var near_barrier := false
	for dr in range(-2, 3):
		for dc in range(-2, 3):
			if _room_at(room, r + dr, c + dc) == "C":
				near_barrier = true
	if h == 0:
		return TILES.plateChain + c % 3
	if h < 3 and not near_barrier:
		return TILES.bricksLava
	if deep and h < 10:
		return TILES.rubble + (r + c) % 2
	if h < 8:
		return TILES.stoneAlt
	return TILES.stone


## Map character; outside the map counts as solid.
static func _room_at(room: Array, r: int, c: int) -> String:
	if r < 0 or r >= room.size():
		return "#"
	var row: String = room[r]
	if c < 0 or c >= row.length():
		return "#"
	return row[c]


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


static func _is_solid(r: int, c: int) -> bool:
	var m := TestRoom.MAP
	return r >= 0 and r < m.size() and c >= 0 and c < m[r].length() and m[r][c] == "#"


## Patrol range (world x of the outermost tile centres) along the floor an enemy stands on.
static func patrol_range(r: int, c: int, max_tiles: int) -> Dictionary:
	var m := TestRoom.MAP
	var walkable := func(col: int) -> bool:
		return m[r][col] != "#" and m[r][col] != "C" and _is_solid(r + 1, col)
	var lo := c
	var hi := c
	while c - lo < max_tiles and walkable.call(lo - 1):
		lo -= 1
	while hi - c < max_tiles and walkable.call(hi + 1):
		hi += 1
	return {"lo": lo * TILE + TILE / 2.0, "hi": hi * TILE + TILE / 2.0, "centre": c * TILE + TILE / 2.0}


## Hero run-cycle frames: every PNG in the folder, in natural name order (replaces the Vite plugin).
static func run_frames() -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	var names: Array[String] = []
	var dir := DirAccess.open(RUN_DIR)
	if dir == null:
		return out
	for f in dir.get_files():
		f = f.trim_suffix(".import").trim_suffix(".remap")
		if f.get_extension().to_lower() == "png" and not names.has(f):
			names.append(f)
	names.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	for n in names:
		var t: Texture2D = load(RUN_DIR + n)
		if t:
			out.append(t)
	return out


static func _pose(file: String) -> Texture2D:
	var path := HERO_DIR + file
	return load(path) if ResourceLoader.exists(path) else null


## Builds the whole scene. tileset: from build_tileset() (or the saved .tres).
static func build(tileset: TileSet) -> Node2D:
	var map := TestRoom.MAP
	var root: Node2D = Node2D.new()
	root.name = "VerticalSlice"
	root.set_script(load(S_SLICE))

	# --- parallax backdrop (screen space, 2x)
	var plx := CanvasLayer.new()
	plx.layer = -1
	plx.scale = Vector2(Cfg.RENDER_SCALE, Cfg.RENDER_SCALE)
	_node(plx, "Parallax", root)
	var bg: Node2D = _node(Node2D.new(), "Background", plx, S_PARALLAX)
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

	var stone_src := tiles.tile_set.get_source(SOURCE_STONE) as TileSetAtlasSource
	var variants := stone_src.has_tile(Vector2i(WALL_TILE_COUNT - 1, 0))
	for r in map.size():
		var row: String = map[r]
		for c in row.length():
			var ch := row[c]
			var x := float(c * TILE)
			var y := float(r * TILE)
			match ch:
				"#":
					var t := wall_tile(map, r, c, variants)
					tiles.set_cell(Vector2i(c, r), SOURCE_STONE, Vector2i(t, 0))
				"C":
					cracked.set_cell(Vector2i(c, r), SOURCE_CRACKED, Vector2i(0, 0))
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
					var tg := _glow(decor, "TorchGlow%d_%d" % [c, r], Vector2(tx, ty - 4), 22, Cfg.pal("fire", 0.08), 4)
					tg.add_to_group("beat_glow", true)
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

	for s in TestRoom.SIGNS:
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
	player.set("pose_jump", _pose("hero_jump.png"))
	player.set("pose_attack", _pose("hero_attack.png"))
	player.set("run_frames", run_frames())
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

	# --- camera: 2x integer zoom onto the 640x360 base resolution
	var cam := Camera2D.new()
	cam.zoom = Vector2(Cfg.RENDER_SCALE, Cfg.RENDER_SCALE)
	cam.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	cam.position = spawn
	_node(cam, "Camera", root)

	# --- HUD (screen space, 2x: the prototype's 320x180 coordinates)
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
