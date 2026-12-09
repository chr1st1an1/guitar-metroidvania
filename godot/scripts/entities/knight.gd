class_name Knight
extends Node2D
## View of the Armored Metronome Knight — port of src/entities/Knight.ts. All decisions come from
## the engine-free MetronomeKnight; this node only animates them when a kick drum sounds.
## Origin: centre of the body at floor level. Children (made by the build tool): Sprite, Pendulum, Shield.

const BODY := Vector2(14, 24)
## Frame size and the x of the body's centre inside the frame (frames are wider for the sword).
const FRAME := {"w": 32, "h": 28, "body_x": 12}
const FRAMES := {"idle": 0, "step": 1, "windup": 2, "strike": 3, "stagger": 4}

## Patrol limits (world x of the outermost floor tile centres), set by the build tool.
@export var min_x := 0.0
@export var max_x := 0.0

var brain: MetronomeKnight
var _pose := "idle"
var _pose_timer := 0.0
var _strike_timer := 0.0

@onready var sprite: Sprite2D = $Sprite
@onready var pendulum: Sprite2D = $Pendulum
@onready var shield: Sprite2D = $Shield


func _ready() -> void:
	var K: Dictionary = Cfg.KNIGHT
	brain = MetronomeKnight.new({
		"x": position.x, "min_x": min_x, "max_x": max_x, "hp": K.hp, "step_px": K.step_px,
		"chase_step_px": K.chase_step_px, "aggro_range": K.aggro_range, "strike_range": K.strike_range,
		"stagger_kicks": K.stagger_kicks, "strikes_per_windup": K.strikes_per_windup,
	})
	sprite.material = Fx.tint_material()
	shield.material = Fx.tint_material()
	_apply_facing()


func alive() -> bool:
	return brain.alive


## World-space body hitbox (null-equivalent: empty Rect2 once dead).
func body_rect() -> Rect2:
	if not brain.alive:
		return Rect2()
	return Rect2(position.x - BODY.x / 2.0, position.y - BODY.y, BODY.x, BODY.y)


## World-space hitbox of an active strike, or an empty Rect2.
func strike_zone() -> Rect2:
	if _strike_timer <= 0.0:
		return Rect2()
	var d := brain.dir
	var near := position.x + d * 6.0
	var far: float = position.x + d * (6.0 + Cfg.KNIGHT.strike_reach)
	return Rect2(minf(near, far), position.y - BODY.y, absf(far - near), BODY.y)


## Called on every kick drum hit.
func kick(player_x: float, player_on_level: bool) -> String:
	var action := brain.on_kick(player_x, player_on_level)
	match action:
		"step":
			_set_pose("step", 0.12)
			var tw := create_tween()
			Fx.eased(tw.tween_property(self, "position:x", brain.x, 0.07), "Quad.out")
			var hop := create_tween()
			hop.tween_property(sprite, "position:y", -2.0, 0.035)
			hop.tween_property(sprite, "position:y", 0.0, 0.035)
		"turn":
			_apply_facing()
			_set_pose("idle", 0.0)
		"windup":
			_set_pose("windup", 99.0)
			Fx.fill(sprite, Cfg.pal("fireLight"))
			get_tree().create_timer(0.05).timeout.connect(_unflash.bind(sprite))
		"strike":
			_set_pose("strike", 0.25)
			_strike_timer = Cfg.KNIGHT.strike_active_sec
			var lunge := create_tween()
			lunge.tween_property(sprite, "position:x", brain.dir * 3.0, 0.05)
			lunge.tween_property(sprite, "position:x", 0.0, 0.05)
		"stagger":
			_set_pose("stagger", 99.0)
		"none":
			if brain.alive and not brain.is_winding_up() and not brain.is_staggered():
				_set_pose("idle", 0.0)
	return action


func tick(dt: float, beat_position: float) -> void:
	if not brain.alive:
		return
	_pose_timer -= dt
	_strike_timer = maxf(0.0, _strike_timer - dt)
	if _pose_timer <= 0.0 and _pose != "idle" and not brain.is_staggered():
		_set_pose("idle", 0.0)
	if not brain.is_staggered() and _pose == "stagger":
		_set_pose("idle", 0.0)

	# The helmet's metronome rod: hits each extreme exactly on a beat.
	var sag := 2.0 if _pose == "stagger" else 0.0
	var swing := cos(beat_position * PI) * 0.55 if is_finite(beat_position) else 0.0
	pendulum.position = Vector2(0, -22 + sag)
	pendulum.rotation = swing
	if is_instance_valid(shield):
		shield.position = Vector2(roundf(brain.dir * 8.0), -11 + sag)


## Visual feedback when a hit bounces off the shield.
func block_flash() -> void:
	if not is_instance_valid(shield):
		return
	Fx.fill(shield, Color.WHITE)
	get_tree().create_timer(0.06).timeout.connect(_unflash.bind(shield))
	var tw := create_tween()
	var x0 := shield.position.x
	tw.tween_property(shield, "position:x", x0 + brain.dir * 2.0, 0.04)
	tw.tween_property(shield, "position:x", x0, 0.04)


## Removes the shield sprite and returns its last world position for effects.
func drop_shield() -> Vector2:
	var pos := position + Vector2(0, -11)
	if is_instance_valid(shield):
		pos = shield.global_position
		shield.queue_free()
	shield = null
	_set_pose("stagger", 99.0)
	return pos


func hit_flash() -> void:
	Fx.fill(sprite, Color.WHITE)
	get_tree().create_timer(0.06).timeout.connect(_unflash.bind(sprite))


func die(on_done: Callable) -> void:
	_set_pose("stagger", 99.0)
	Fx.tint(sprite, Cfg.pal("purpleLight"))
	var tw := create_tween().set_parallel()
	for n in [sprite, pendulum]:
		Fx.eased(tw.tween_property(n, "modulate:a", 0.0, 0.6), "Quad.in")
		Fx.eased(tw.tween_property(n, "position:y", n.position.y + 4.0, 0.6), "Quad.in")
		Fx.eased(tw.tween_property(n, "rotation_degrees", brain.dir * -12.0, 0.6), "Quad.in")
	tw.chain().tween_callback(_finish_death.bind(on_done))


func _set_pose(p: String, hold_sec: float) -> void:
	_pose = p
	sprite.frame = FRAMES[p]
	_pose_timer = hold_sec


## Flipping must keep the body centred on the same x, so the sprite offset flips too.
func _apply_facing() -> void:
	var left := brain.dir < 0
	var cx: float = FRAME.w - FRAME.body_x if left else FRAME.body_x
	sprite.flip_h = left
	sprite.centered = false
	sprite.offset = Vector2(-cx, -FRAME.h)
	if is_instance_valid(shield):
		shield.flip_h = left


func _unflash(n: CanvasItem) -> void:
	if is_instance_valid(n):
		Fx.clear(n)


func _finish_death(on_done: Callable) -> void:
	on_done.call()
	queue_free()
