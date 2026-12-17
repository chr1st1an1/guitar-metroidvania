class_name Crawler
extends Node2D
## View of the Snare Crawler — port of src/entities/Crawler.ts. All decisions come from the
## engine-free SnareCrawler; this node only animates them when a snare drum sounds.
## Origin: bottom centre at floor level. Child (made by the build tool): Sprite (2 frames of 16x12).
##
## PixelLab art (assets/enemy_snare/<set>/<east|west>/frame_NNN.png, 68x68, drawn 2x, scale 0.5):
## "walk" (patrol step on the snare; frame 0 is also the standing pose), "spring" (hop at the
## player while chasing), "damage" (first frames: hit flinch; all frames: collapse on death).
## Without these files it falls back to the procedural 2-frame crawler.png.

const BODY := Vector2(12, 9)
## Hop animation: duration and arc height (it lands well before the next snare).
const HOP_SEC := 0.18
const HOP_ARC := 10.0

const ART_DIR := "res://assets/enemy_snare/"
const ART_SETS := ["walk", "spring", "damage"]
const ART_SCALE := 0.5
## Hitbox with the PixelLab art (world units; the drawn body is about 15x22).
const ART_BODY := Vector2(14, 20)
## Patrol step and chasing spring: animation length = move time (both well under one snare gap).
const WALK_SEC := 0.45
const SPRING_SEC := 0.45
const SPRING_ARC := 10.0
## Hit flinch: the first frames of "damage", then back to standing.
const HURT_LAST_FRAME := 3
const ART_FPS := {"hurt": 24.0, "death": 18.0}
const DEATH_FADE_SEC := 0.35

@export var min_x := 0.0
@export var max_x := 0.0

var brain: SnareCrawler
var _floor_y := 0.0
var _tweens: Array[Tween] = []
var _art := {}          # "walk/east" -> Array of Texture2D
var _foot := {}         # "walk/east" -> feet line (art pixels from the top of the canvas)
var _use_art := false
var _body := BODY
## Playing clip: set, frames from..to at fps, time t; hold = stay on the last frame.
var _clip := {"set": "walk", "from": 0, "to": 0, "fps": 0.0, "t": 0.0, "hold": true}

@onready var sprite: Sprite2D = $Sprite


func _ready() -> void:
	var C: Dictionary = Cfg.CRAWLER
	_floor_y = position.y
	brain = SnareCrawler.new({"x": position.x, "min_x": min_x, "max_x": max_x, "hp": C.hp,
		"hop_px": C.hop_px, "aggro_range": C.aggro_range})
	sprite.material = Fx.tint_material()
	_load_art()
	if _use_art:
		_body = ART_BODY
		sprite.hframes = 1
		sprite.centered = true
		sprite.position = Vector2.ZERO
		sprite.scale = Vector2(ART_SCALE, ART_SCALE)
		_render()
	_apply_facing()


func alive() -> bool:
	return brain.alive


## Body height in world units (for texts and sparks above it).
func height() -> float:
	return _body.y


func body_rect() -> Rect2:
	if not brain.alive:
		return Rect2()
	return Rect2(position.x - _body.x / 2.0, position.y - _body.y, _body.x, _body.y)


func _process(dt: float) -> void:
	if not _use_art:
		return
	_clip.t += dt
	if not _clip.hold and _clip.t * _clip.fps > _clip.to - _clip.from + 1:
		_play("walk", 0, 0, 0.0)
	_render()


## Called on every snare drum hit.
func snare(player_x: float, player_on_level: bool) -> String:
	var action := brain.on_snare(player_x, player_on_level)
	_apply_facing()
	if action == "hop" and _use_art:
		var sec := SPRING_SEC if brain.chasing else WALK_SEC
		var arc := SPRING_ARC if brain.chasing else 0.0
		var set_name := "spring" if brain.chasing else "walk"
		var n: int = _frames(set_name).size()
		_play(set_name, 0, n - 1, n / sec, false)
		var tx := create_tween()
		tx.tween_property(self, "position:x", brain.x, sec)
		_tweens = [tx]
		if arc > 0.0:
			var ty := create_tween()
			Fx.eased(ty.tween_property(self, "position:y", _floor_y - arc, sec / 2.0), "Quad.out")
			Fx.eased(ty.tween_property(self, "position:y", _floor_y, sec / 2.0), "Quad.in")
			_tweens.append(ty)
	elif action == "hop":
		sprite.frame = 1
		var tx := create_tween()
		tx.tween_property(self, "position:x", brain.x, HOP_SEC)
		var ty := create_tween()
		Fx.eased(ty.tween_property(self, "position:y", _floor_y - HOP_ARC, HOP_SEC / 2.0), "Quad.out")
		Fx.eased(ty.tween_property(self, "position:y", _floor_y, HOP_SEC / 2.0), "Quad.in")
		ty.tween_callback(_land)
		_tweens = [tx, ty]
	else:
		# Still twitches on the snare so the beat is readable (feet stay on the floor).
		var base := sprite.scale.x
		var tw := create_tween()
		sprite.scale.y = base * 0.8
		tw.tween_property(sprite, "scale:y", base, 0.12)
		_tweens = [tw]
	return action


func hit_flash() -> void:
	Fx.fill(sprite, Color.WHITE)
	get_tree().create_timer(0.06).timeout.connect(_unflash.bind(sprite))
	if _use_art and brain.alive:
		_play("damage", 0, HURT_LAST_FRAME, ART_FPS.hurt, false)


func die(on_done: Callable) -> void:
	for t in _tweens:
		if t and t.is_valid():
			t.kill()
	if _use_art:
		# Collapses (the whole "damage" animation), then fades out where it fell.
		position.y = _floor_y
		var last: int = _frames("damage").size() - 1
		_play("damage", 0, last, ART_FPS.death)
		var fade := create_tween()
		fade.tween_interval((last + 1) / ART_FPS.death)
		Fx.eased(fade.tween_property(self, "modulate:a", 0.0, DEATH_FADE_SEC), "Quad.in")
		fade.tween_callback(_finish_death.bind(on_done))
		return
	Fx.tint(sprite, Cfg.pal("purpleLight"))
	var tw := create_tween().set_parallel()
	Fx.eased(tw.tween_property(self, "modulate:a", 0.0, 0.45), "Quad.out")
	Fx.eased(tw.tween_property(self, "position:y", position.y - 12.0, 0.45), "Quad.out")
	Fx.eased(tw.tween_property(self, "rotation_degrees", brain.dir * -180.0, 0.45), "Quad.out")
	tw.chain().tween_callback(_finish_death.bind(on_done))


# ------------------------------------------------------------------ PixelLab art

func _load_art() -> void:
	for set_name in ART_SETS:
		for d in ["east", "west"]:
			var list: Array = []
			var i := 0
			while ResourceLoader.exists("%s%s/%s/frame_%03d.png" % [ART_DIR, set_name, d, i]):
				list.append(load("%s%s/%s/frame_%03d.png" % [ART_DIR, set_name, d, i]))
				i += 1
			if not list.is_empty():
				var key := "%s/%s" % [set_name, d]
				_art[key] = list
				# Feet line of the set = bottom of the drawn area of its first frame.
				var first: Texture2D = list[0]
				var img := first.get_image()
				_foot[key] = float(img.get_used_rect().end.y) if img else float(first.get_height())
	# Needs at least the walk cycle and the damage animation (spring falls back to walk).
	_use_art = _art.has("walk/east") and _art.has("damage/east")


## Key of a set facing the crawler's direction ("walk/west"); east art (mirrored) if west is missing.
func _key(set_name: String) -> String:
	if not _art.has(set_name + "/east"):
		set_name = "walk"
	var key := "%s/%s" % [set_name, "east" if brain.dir >= 0 else "west"]
	return key if _art.has(key) else set_name + "/east"


func _frames(set_name: String) -> Array:
	return _art[_key(set_name)]


func _play(set_name: String, from: int, to: int, fps: float, hold := true) -> void:
	_clip = {"set": set_name, "from": from, "to": to, "fps": fps, "t": 0.0, "hold": hold}


func _render() -> void:
	var key := _key(_clip.set)
	var frames: Array = _art[key]
	var f: int = _clip.from
	if _clip.fps > 0.0:
		f = mini(_clip.from + int(_clip.t * _clip.fps), _clip.to)
	f = clampi(f, 0, frames.size() - 1)
	var tex: Texture2D = frames[f]
	sprite.texture = tex
	# Feet line on the node origin, canvas centred in X.
	var foot: float = _foot[key]
	sprite.offset = Vector2(0, tex.get_height() / 2.0 - foot + Cfg.GROUND_SINK_PX)


func _apply_facing() -> void:
	if _use_art:
		sprite.flip_h = brain.dir < 0 and not _art.has(str(_clip.set) + "/west")
		return
	sprite.flip_h = brain.dir < 0


func _unflash(n: CanvasItem) -> void:
	if is_instance_valid(n):
		Fx.clear(n)


func _finish_death(on_done: Callable) -> void:
	on_done.call()
	queue_free()


func _land() -> void:
	sprite.frame = 0
