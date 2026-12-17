class_name Knight
extends Node2D
## View of the Armored Metronome Knight — port of src/entities/Knight.ts. All decisions come from
## the engine-free MetronomeKnight; this node only animates them when a kick drum sounds.
## Origin: centre of the body at floor level. Children (made by the build tool): Sprite, Pendulum, Shield.
##
## Art: the PixelLab knight (assets/knight/, prepared by tools/make_knight_art.py, frame data in
## KnightArt) — idle pose, walk cycle, attack and down animations, separate east and west frames,
## drawn at scale 0.5. The metronome drawn on the helmet is cut out of the frames; the Pendulum
## node swings in its place on the beat. Without the art files: the procedural sheet knight.png.

const BODY := Vector2(14, 24)
## Hitbox of the PixelLab knight (taller than the procedural one).
const ART_BODY := Vector2(16, 32)
const ART_SCALE := 0.5
## Frame rates of the art clips and how long the walk cycle keeps playing after a step.
const ART_FPS := {"windup": 20.0, "strike": 24.0, "stagger": 20.0, "death": 15.0, "leap": 30.0, "block": 36.0}
## Leap duration and how long the blocking pose shows after the shield stops a hit.
const LEAP_SEC := 0.28
const BLOCK_POSE_SEC := 0.45
const WALK_HOLD_SEC := 0.6
## Metronome swing amplitude (radians) and the furthest the drawn rest angle may lean.
const SWING := 0.55
const MAX_LEAN := 1.0
## Frame size and the x of the body's centre inside the frame (frames are wider for the sword).
const FRAME := {"w": 32, "h": 28, "body_x": 12}
const FRAMES := {"idle": 0, "step": 1, "windup": 2, "strike": 3, "stagger": 4, "leap": 1, "block": 0}

## Patrol limits (world x of the outermost floor tile centres), set by the build tool.
@export var min_x := 0.0
@export var max_x := 0.0

var brain: MetronomeKnight
var _pose := "idle"
var _pose_timer := 0.0
var _strike_timer := 0.0

var _use_art := false
## "walking/east" -> {frames: Array[Texture2D], centre_x, foot, anchors}
var _art := {}
var _body := BODY
var _rod_new: Texture2D
var _rod_legacy: Texture2D
## Playing clip: set name ("idle" | "walking" | "attack" | "down"), frames from..to at fps, time t.
var _clip := {"set": "idle", "from": 0, "to": 0, "fps": 0.0, "t": 0.0}
var _walk_timer := 0.0
var _beat := 0.0
@onready var sprite: Sprite2D = $Sprite
@onready var pendulum: Sprite2D = $Pendulum
@onready var shield: Sprite2D = $Shield


func _ready() -> void:
	var K: Dictionary = Cfg.KNIGHT
	brain = MetronomeKnight.new({
		"x": position.x, "min_x": min_x, "max_x": max_x, "hp": K.hp, "step_px": K.step_px,
		"chase_step_px": K.chase_step_px, "aggro_range": K.aggro_range, "strike_range": K.strike_range,
		"stagger_kicks": K.stagger_kicks, "strikes_per_windup": K.strikes_per_windup,
		"leap_range": K.leap_range, "leap_px": K.leap_px, "leap_cooldown_kicks": K.leap_cooldown_kicks,
	})
	sprite.material = Fx.tint_material()
	shield.material = Fx.tint_material()
	_load_art()
	_apply_facing()


func alive() -> bool:
	return brain.alive


## World-space body hitbox (null-equivalent: empty Rect2 once dead).
func body_rect() -> Rect2:
	if not brain.alive:
		return Rect2()
	return Rect2(position.x - _body.x / 2.0, position.y - _body.y, _body.x, _body.y)


## World-space hitbox of an active strike, or an empty Rect2.
func strike_zone() -> Rect2:
	if _strike_timer <= 0.0:
		return Rect2()
	var d := brain.dir
	var near := position.x + d * 6.0
	var far: float = position.x + d * (6.0 + Cfg.KNIGHT.strike_reach)
	return Rect2(minf(near, far), position.y - _body.y, absf(far - near), _body.y)


## Called on every kick drum hit.
func kick(player_x: float, player_on_level: bool) -> String:
	var action := brain.on_kick(player_x, player_on_level)
	match action:
		"step":
			# No hop: tick() walks the knight smoothly to brain.x until the next kicks.
			_walk_timer = WALK_HOLD_SEC
		"leap":
			_set_pose("leap", LEAP_SEC + 0.05)
			var tw := create_tween()
			Fx.eased(tw.tween_property(self, "position:x", brain.x, LEAP_SEC), "Quad.out")
			var hop := create_tween()
			Fx.eased(hop.tween_property(sprite, "position:y", -float(Cfg.KNIGHT.leap_hop), LEAP_SEC / 2.0), "Quad.out")
			Fx.eased(hop.tween_property(sprite, "position:y", 0.0, LEAP_SEC / 2.0), "Quad.in")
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
	_walk_to_brain(dt)
	if _pose_timer <= 0.0 and _pose != "idle" and not brain.is_staggered():
		_set_pose("idle", 0.0)
	if not brain.is_staggered() and _pose == "stagger":
		_set_pose("idle", 0.0)

	# The helmet's metronome rod: hits each extreme exactly on a beat.
	var swing := cos(beat_position * PI) * SWING if is_finite(beat_position) else 0.0
	if _use_art:
		_beat = beat_position if is_finite(beat_position) else 0.0
		_walk_timer = maxf(0.0, _walk_timer - dt)
		_clip.t += dt
		_render(swing)
		return
	var sag := 2.0 if _pose == "stagger" else 0.0
	pendulum.position = Vector2(0, -22 + sag)
	pendulum.rotation = swing
	if is_instance_valid(shield):
		shield.position = Vector2(roundf(brain.dir * 8.0), -11 + sag)


## Visual feedback when a hit bounces off the shield.
## Walks at a steady pace toward the position the brain picked on the kicks (it steps in bursts
## on the drum pattern; the body follows evenly, so the knight walks instead of hopping).
func _walk_to_brain(dt: float) -> void:
	var K: Dictionary = Cfg.KNIGHT
	var per_beat: float = maxf(K.step_px, K.chase_step_px) * K.walk_speed_mul
	var speed: float = per_beat / RhythmManager.beat_duration()
	var before := position.x
	position.x = move_toward(position.x, brain.x, speed * dt)
	if absf(position.x - before) > 0.0:
		_walk_timer = maxf(_walk_timer, 0.1)


func block_flash() -> void:
	if _use_art:
		if _pose in ["idle", "step", "block"]:
			_set_pose("block", BLOCK_POSE_SEC)
		Fx.fill(sprite, Cfg.pal("steelLight"))
		get_tree().create_timer(0.04).timeout.connect(_unflash.bind(sprite))
		return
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
	if _use_art:
		pos = position + Vector2(-5.0, -18.0)
	elif is_instance_valid(shield):
		pos = shield.global_position
		shield.queue_free()
	shield = null
	_set_pose("stagger", 99.0)
	return pos


func hit_flash() -> void:
	Fx.fill(sprite, Color.WHITE)
	get_tree().create_timer(0.06).timeout.connect(_unflash.bind(sprite))


func die(on_done: Callable) -> void:
	if _use_art:
		_die_art(on_done)
		return
	_set_pose("stagger", 99.0)
	Fx.tint(sprite, Cfg.pal("purpleLight"))
	var tw := create_tween().set_parallel()
	for n in [sprite, pendulum]:
		Fx.eased(tw.tween_property(n, "modulate:a", 0.0, 0.6), "Quad.in")
		Fx.eased(tw.tween_property(n, "position:y", n.position.y + 4.0, 0.6), "Quad.in")
		Fx.eased(tw.tween_property(n, "rotation_degrees", brain.dir * -12.0, 0.6), "Quad.in")
	tw.chain().tween_callback(_finish_death.bind(on_done))


func _set_pose(p: String, hold_sec: float) -> void:
	var was := _pose
	_pose = p
	_pose_timer = hold_sec
	if not _use_art:
		sprite.frame = FRAMES[p]
		return
	match p:
		"windup":
			var atk := _shield_set("attack")
			_play(atk, 0, maxi(0, _strike_frame(atk) - 1), ART_FPS.windup)
		"strike":
			var swing_set := _shield_set("attack")
			_play(swing_set, _strike_frame(swing_set), _last_frame(swing_set), ART_FPS.strike)
		"stagger":
			# Stunned after losing the shield: stands like the shieldless walk (old "down" art only as fallback).
			if _art.has("down_walking/east"):
				_play("down_walking", 0, 0, 0.0)
			elif was != "stagger":
				_play("down", 0, 4, ART_FPS.stagger)
		"leap":
			# Leaps are off (KNIGHT.leap_px = 0); without jumping art a leap shows the walk cycle.
			var leap := _shield_set("jumping")
			if _art.has(leap + "/east"):
				_play(leap, 0, _last_frame(leap), ART_FPS.leap)
			else:
				_walk_timer = WALK_HOLD_SEC
				_play("idle", 0, 0, 0.0)
		"block":
			# The shield comes up (blocking animation), then holds on its last frame.
			_play("blocking", mini(1, _last_frame("blocking")), _last_frame("blocking"), ART_FPS.block)
		_:
			_play("idle", 0, 0, 0.0)


## First frame of the sword swing in an attack set, for the direction the knight faces.
func _strike_frame(set_name: String) -> int:
	return _art["%s/%s" % [set_name, "east" if brain.dir > 0 else "west"]].strike


func _last_frame(set_name: String) -> int:
	return _art[set_name + "/east"].frames.size() - 1


## Flipping must keep the body centred on the same x, so the sprite offset flips too.
func _apply_facing() -> void:
	if _use_art:
		return # separate east and west frames, picked in _render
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


# ------------------------------------------------------------------ PixelLab art

func _load_art() -> void:
	for key in KnightArt.SETS:
		var d: Dictionary = KnightArt.SETS[key]
		var frames: Array[Texture2D] = []
		for path in d.paths:
			var t := load(path) as Texture2D
			if t == null:
				return
			frames.append(t)
		_art[key] = {"frames": frames, "centre_x": float(d.centre_x), "foot": float(d.foot), "anchors": d.anchors,
				"strike": int(d.get("strike", 3))}
	var rod := load(KnightArt.METRONOME) as Texture2D
	_rod_legacy = load(KnightArt.METRONOME_LEGACY) as Texture2D
	if _rod_legacy == null:
		_rod_legacy = rod
	_rod_new = rod
	for key in ["idle/east", "idle/west", "blocking/east", "blocking/west", "walking/east", "walking/west",
			"attack/east", "attack/west", "down/east", "down/west"]:
		if not _art.has(key):
			return
	if rod == null:
		return
	_use_art = true
	_body = ART_BODY
	sprite.hframes = 1
	sprite.frame = 0
	sprite.centered = false
	sprite.flip_h = false
	sprite.scale = Vector2(ART_SCALE, ART_SCALE)
	_set_rod(rod)
	pendulum.centered = false
	pendulum.scale = Vector2(ART_SCALE, ART_SCALE)
	pendulum.z_index = -1
	shield.visible = false
	_render(0.0)


## The shieldless variant of a set ("down_walking", "down_attack", "down_jumping") once the
## shield is broken, if that art exists.
func _shield_set(set_name: String) -> String:
	if not brain.shield and _art.has("down_%s/east" % set_name) and _art.has("down_%s/west" % set_name):
		return "down_" + set_name
	return set_name


func _play(set_name: String, from: int, to: int, fps: float) -> void:
	_clip = {"set": set_name, "from": from, "to": to, "fps": fps, "t": 0.0}


## Shows the current frame and puts the swinging metronome where the drawn one was.
func _render(swing: float) -> void:
	var set_name: String = _clip.set
	var f: int = _clip.from
	if _clip.fps > 0.0:
		f = mini(_clip.from + int(_clip.t * _clip.fps), _clip.to)
	if set_name == "idle":
		if _walk_timer > 0.0:
			# Walk cycle locked to the music: one cycle every two beats.
			set_name = _shield_set("walking")
			var n: int = _art[set_name + "/east"].frames.size()
			f = posmod(int(floor(_beat * n / 2.0)), n)
		elif not brain.shield:
			# Standing without the shield: first frame of the shieldless walk (or of the down animation).
			set_name = "down_walking" if _art.has("down_walking/east") else "down"
			f = 0
	_show(set_name, f, swing)


## The new model (idle, walking) and the old one (other sets) have different metronome rods.
func _set_rod(rod: Texture2D) -> void:
	if pendulum.texture == rod:
		return
	pendulum.texture = rod
	pendulum.offset = Vector2(-rod.get_width() / 2.0, -rod.get_height())


func _show(set_name: String, f: int, swing: float) -> void:
	_set_rod(_rod_new if set_name in KnightArt.NEW_MODEL_SETS else _rod_legacy)
	var a: Dictionary = _art["%s/%s" % [set_name, "east" if brain.dir > 0 else "west"]]
	f = clampi(f, 0, a.frames.size() - 1)
	sprite.texture = a.frames[f]
	sprite.offset = Vector2(-a.centre_x, -a.foot + Cfg.GROUND_SINK_PX)
	var anchor = a.anchors[f]
	pendulum.visible = anchor != null
	if anchor != null:
		var base := Vector2(anchor.x - a.centre_x, anchor.y - a.foot + Cfg.GROUND_SINK_PX) * ART_SCALE
		pendulum.position = sprite.position + base
		pendulum.rotation = clampf(anchor.z, -MAX_LEAN, MAX_LEAN) + swing


## Plays the whole down animation (falling over), then fades out.
func _die_art(on_done: Callable) -> void:
	_pose = "dead"
	Fx.tint(sprite, Cfg.pal("purpleLight"))
	var last: int = _art["down/east"].frames.size() - 1
	var tw := create_tween()
	tw.tween_method(func(f: float) -> void: _show("down", int(f), 0.0), 0.0, last + 0.99, (last + 1) / ART_FPS.death)
	tw.tween_interval(0.2)
	var fade := tw.chain().set_parallel()
	for n in [sprite, pendulum]:
		Fx.eased(fade.tween_property(n, "modulate:a", 0.0, 0.4), "Quad.in")
	tw.chain().tween_callback(_finish_death.bind(on_done))
