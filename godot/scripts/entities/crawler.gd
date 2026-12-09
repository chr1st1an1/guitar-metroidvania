class_name Crawler
extends Node2D
## View of the Snare Crawler — port of src/entities/Crawler.ts. All decisions come from the
## engine-free SnareCrawler; this node only animates them when a snare drum sounds.
## Origin: bottom centre at floor level. Child (made by the build tool): Sprite (2 frames of 16x12).

const BODY := Vector2(12, 9)
## Hop animation: duration and arc height (it lands well before the next snare).
const HOP_SEC := 0.18
const HOP_ARC := 10.0

@export var min_x := 0.0
@export var max_x := 0.0

var brain: SnareCrawler
var _floor_y := 0.0
var _tweens: Array[Tween] = []

@onready var sprite: Sprite2D = $Sprite


func _ready() -> void:
	var C: Dictionary = Cfg.CRAWLER
	_floor_y = position.y
	brain = SnareCrawler.new({"x": position.x, "min_x": min_x, "max_x": max_x, "hp": C.hp,
		"hop_px": C.hop_px, "aggro_range": C.aggro_range})
	sprite.material = Fx.tint_material()
	_apply_facing()


func alive() -> bool:
	return brain.alive


func body_rect() -> Rect2:
	if not brain.alive:
		return Rect2()
	return Rect2(position.x - BODY.x / 2.0, position.y - BODY.y, BODY.x, BODY.y)


## Called on every snare drum hit.
func snare(player_x: float, player_on_level: bool) -> String:
	var action := brain.on_snare(player_x, player_on_level)
	_apply_facing()
	if action == "hop":
		sprite.frame = 1
		var tx := create_tween()
		tx.tween_property(self, "position:x", brain.x, HOP_SEC)
		var ty := create_tween()
		Fx.eased(ty.tween_property(self, "position:y", _floor_y - HOP_ARC, HOP_SEC / 2.0), "Quad.out")
		Fx.eased(ty.tween_property(self, "position:y", _floor_y, HOP_SEC / 2.0), "Quad.in")
		ty.tween_callback(_land)
		_tweens = [tx, ty]
	else:
		# Still twitches on the snare so the beat is readable.
		var tw := create_tween()
		sprite.scale.y = 0.8
		tw.tween_property(sprite, "scale:y", 1.0, 0.12)
		_tweens = [tw]
	return action


func hit_flash() -> void:
	Fx.fill(sprite, Color.WHITE)
	get_tree().create_timer(0.06).timeout.connect(_unflash.bind(sprite))


func die(on_done: Callable) -> void:
	for t in _tweens:
		if t and t.is_valid():
			t.kill()
	Fx.tint(sprite, Cfg.pal("purpleLight"))
	var tw := create_tween().set_parallel()
	Fx.eased(tw.tween_property(self, "modulate:a", 0.0, 0.45), "Quad.out")
	Fx.eased(tw.tween_property(self, "position:y", position.y - 12.0, 0.45), "Quad.out")
	Fx.eased(tw.tween_property(self, "rotation_degrees", brain.dir * -180.0, 0.45), "Quad.out")
	tw.chain().tween_callback(_finish_death.bind(on_done))


func _apply_facing() -> void:
	sprite.flip_h = brain.dir < 0


func _unflash(n: CanvasItem) -> void:
	if is_instance_valid(n):
		Fx.clear(n)


func _finish_death(on_done: Callable) -> void:
	on_done.call()
	queue_free()


func _land() -> void:
	sprite.frame = 0
