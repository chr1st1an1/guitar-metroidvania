class_name Player
extends CharacterBody2D
## The guitarist — port of src/entities/Player.ts (+ the pose chains of src/gfx/HeroSprites.ts).
## Platforming feel only (acceleration, coyote time, jump buffering, variable jump height, hurt
## knockback); combat lives in the world script. The node's origin is the centre of the feet.
##
## Art: 64x64 PNG poses + run and idle animation frames (assigned by tools/build_vertical_slice.gd), drawn
## at Cfg.HERO_ART.scale (0.5) so they render 1:1 under the 2x camera. The sprite is anchored on
## the foot line measured from the image's alpha, not on the bottom edge of the file. Any missing
## pose falls back along a chain, ending at the procedural sheet (assets/generated/hero.png).

signal landed(impact_speed: float)
## Takeoff of a jump (not a fall off a ledge).
signal jumped

@export var pose_idle: Texture2D
@export var pose_run: Texture2D
@export var pose_jump: Texture2D
@export var pose_attack: Texture2D
@export var pose_jammed: Texture2D
## Frames of the run cycle, in name order (res://assets/hero_running/east/).
@export var run_frames: Array[Texture2D] = []
## Frames of the idle (breathing) loop, in name order (res://assets/hero_idle_annimation/).
@export var idle_frames: Array[Texture2D] = []
## Jump frames, take-off to landing (res://assets/hero_jumping_annimation/east/); the frame follows
## the vertical speed: rising -> apex -> falling.
@export var jump_frames: Array[Texture2D] = []
## Attack frames (res://assets/hero_attack_animation/east/), played once per strike.
@export var attack_frames: Array[Texture2D] = []
## Optional attack-while-running frames (assets/hero_run_attack/east/).
@export var run_attack_frames: Array[Texture2D] = []
## Procedural fallback sheet: 9 frames of 16x24.
@export var fallback_sheet: Texture2D = preload("res://assets/generated/hero.png")

const FALLBACK_FRAMES := {"idle0": 0, "idle1": 1, "run0": 2, "run1": 3, "run2": 4, "run3": 5, "jump": 6, "fall": 7, "attack": 8}
const FALLBACK_FOOT := 24

var facing := 1
## While dead the hero ignores input and just falls/slides.
var dead := false
## Set by the world while the guitar is jammed (off-beat lock): standing still shows hero_jammed.png.
var jammed := false
## Current multiplicative tint (Phaser tintTopLeft), used for the jam tint check.
var tint_color := Color.WHITE

var _coyote := 0.0
var _jump_buffer := 0.0
var _attack_pose := 0.0
var _run_distance := 0.0
var _was_grounded := true
var _jump_held_last := false
var _stun := 0.0
var _invuln := 0.0
var _fall_speed := 0.0
var _look_id := ""
var _anim_time := 0.0
var _anim_frame := -1
var _foot_cache := {}
var _run_foot := 0
var _idle_foot := 0
var _jump_foot := 0
var _attack_foot := 0
var _run_attack_foot := 0
## Brightness lift per art source (chain names of _resolve), from _match_brightness().
var _lift := {}
## "run" / "idle" loop by time, "jump" follows velocity.y, "attack" follows the attack timer.
var _anim_mode := ""
## Length of the current attack pose (the attack timer counts down from it).
var _attack_len := 0.0
## Frames and fps of the animation playing now (run or idle); empty when a still pose is shown.
var _anim_frames: Array[Texture2D] = []
var _anim_fps := 0.0
var _body_h := 30.0

@onready var sprite: Sprite2D = $Sprite
@onready var shape: CollisionShape2D = $Shape


func _ready() -> void:
	sprite.material = Fx.hero_material()
	_reload_art()
	for f in run_frames:
		_run_foot = maxi(_run_foot, _foot_line(f))
	for f in idle_frames:
		_idle_foot = maxi(_idle_foot, _foot_line(f))
	for f in jump_frames:
		_jump_foot = maxi(_jump_foot, _foot_line(f))
	for f in attack_frames:
		_attack_foot = maxi(_attack_foot, _foot_line(f))
	for f in run_attack_frames:
		_run_attack_foot = maxi(_run_attack_foot, _foot_line(f))
	_match_brightness()
	floor_snap_length = 2.0
	_apply_look(_resolve("idle", "idle0"))


## Reads the hero art from the asset folders at start-up, so new PNGs show up even when
## a saved room scene was generated before they were added (it stores the old frame lists).
func _reload_art() -> void:
	var run := SliceBuilder.run_frames()
	if not run.is_empty():
		run_frames = run
	var idle := SliceBuilder.idle_frames()
	if not idle.is_empty():
		idle_frames = idle
	var jump := SliceBuilder.jump_frames()
	if not jump.is_empty():
		jump_frames = jump
	var attack := SliceBuilder.attack_frames()
	if not attack.is_empty():
		attack_frames = attack
	run_attack_frames = SliceBuilder.run_attack_frames()
	for p in [["pose_idle", "hero_idle.png"], ["pose_run", "hero_run.png"], ["pose_jump", "hero_jumping.png"],
			["pose_attack", "hero_attack.png"], ["pose_jammed", "hero_jammed.png"]]:
		var tex := SliceBuilder.hero_pose(p[1])
		if tex:
			set(p[0], tex)


## Height of the hitbox in world units (for placing effects above the head).
func height_px() -> float:
	return _body_h


## World-space hitbox.
func rect() -> Rect2:
	var s: Vector2 = (shape.shape as RectangleShape2D).size
	return Rect2(position.x - s.x / 2.0, position.y - s.y, s.x, s.y)


func grounded() -> bool:
	return is_on_floor()


func is_invulnerable() -> bool:
	return _invuln > 0.0


## Knocks the player away from `from_x`. Returns false if still invulnerable.
func hurt(from_x: float) -> bool:
	if _invuln > 0.0:
		return false
	var dir := -1.0 if position.x < from_x else 1.0
	velocity = Vector2(dir * Cfg.HURT.knockback_x, -Cfg.HURT.knockback_y)
	_stun = Cfg.HURT.stun_sec
	_invuln = Cfg.HURT.invuln_sec
	return true


## Brings the hero back at `at` with a grace period of invulnerability.
func respawn(at: Vector2, invuln_sec: float) -> void:
	dead = false
	position = at
	velocity = Vector2.ZERO
	_stun = 0.0
	_invuln = invuln_sec
	clear_tint()
	modulate.a = 1.0
	_snap_sprite()


func strike_pose() -> void:
	_attack_len = Cfg.PLAYER.attack_pose_sec
	if not attack_frames.is_empty():
		_attack_len = maxf(_attack_len, attack_frames.size() / Cfg.HERO_ART.attack_fps)
	_attack_pose = _attack_len


func set_tint(c: Color) -> void:
	tint_color = c
	Fx.tint(sprite, c)


func set_tint_fill(c: Color) -> void:
	Fx.fill(sprite, c)


func clear_tint() -> void:
	tint_color = Color.WHITE
	Fx.clear(sprite)


## One physics step. input: {dir: -1|0|1, jump_pressed: bool, jump_held: bool}.
func step(dt: float, input: Dictionary, beat_phase: float) -> void:
	var P: Dictionary = Cfg.PLAYER
	var on_floor := grounded()
	if on_floor and not _was_grounded:
		landed.emit(_fall_speed)
	_was_grounded = on_floor

	_invuln = maxf(0.0, _invuln - dt)
	_stun = maxf(0.0, _stun - dt)
	# Blink while invulnerable.
	if not dead:
		modulate.a = 0.35 if _invuln > 0.0 and int(floor(_invuln * 20.0)) % 2 == 0 else 1.0
	if _stun > 0.0 or dead:
		input = {"dir": 0, "jump_pressed": false, "jump_held": false}

	# --- horizontal: accelerate toward target speed, drag to stop
	var vx := velocity.x
	var dir: int = input.dir
	if _stun > 0.0 or dead:
		# Knockback / dead: keep momentum, no control (drag still slows a dead hero down).
		if dead and on_floor:
			vx = move_toward(vx, 0.0, P.drag_ground * dt)
	elif dir != 0:
		var accel: float = P.accel_ground if on_floor else P.accel_air
		var target: float = dir * P.max_speed
		# Turning around on the ground is snappier.
		var turn_boost := 2.0 if int(signf(vx)) != dir and on_floor else 1.0
		vx = move_toward(vx, target, accel * turn_boost * dt)
		facing = dir
	else:
		vx = move_toward(vx, 0.0, (P.drag_ground if on_floor else P.drag_air) * dt)
	velocity.x = vx

	# --- jumping
	_coyote = P.coyote_sec if on_floor else maxf(0.0, _coyote - dt)
	_jump_buffer = P.jump_buffer_sec if input.jump_pressed else maxf(0.0, _jump_buffer - dt)
	if _jump_buffer > 0.0 and _coyote > 0.0:
		velocity.y = -P.jump_velocity
		_jump_buffer = 0.0
		_coyote = 0.0
		jumped.emit()
	if _stun == 0.0 and _jump_held_last and not input.jump_held and velocity.y < 0.0:
		velocity.y *= P.jump_cut
	_jump_held_last = input.jump_held

	# --- physics (Arcade: gravity, max fall speed, tile collision)
	velocity.y = minf(velocity.y + P.gravity * dt, P.max_fall)
	_fall_speed = velocity.y
	move_and_slide()

	# --- animation
	_attack_pose = maxf(0.0, _attack_pose - dt)
	sprite.flip_h = facing < 0
	# Priority: attack > jump (airborne) > run (moving on the ground) > idle. Attacking while running
	# keeps the legs going: the running-attack frames if there are any, else the plain run cycle.
	# `frame` is only used by the procedural fallback sprite, which has more poses than the PNGs.
	var pose: String
	var frame: String
	if _attack_pose > 0.0 and on_floor and absf(vx) > 12.0:
		pose = "run_attack"
		_run_distance += absf(vx) * dt
		frame = "run%d" % (int(_run_distance / 9.0) % 4)
	elif _attack_pose > 0.0:
		pose = "attack"
		frame = "attack"
	elif not on_floor:
		pose = "jump"
		frame = "jump" if velocity.y < 0.0 else "fall"
	elif absf(vx) > 12.0:
		pose = "run"
		_run_distance += absf(vx) * dt
		frame = "run%d" % (int(_run_distance / 9.0) % 4)
	else:
		pose = "jammed" if jammed else "idle"
		# Head-bang to the beat while idle (fallback sprite only).
		frame = "idle1" if beat_phase < 0.35 else "idle0"
	_apply_look(_resolve(pose, frame))
	# The jammed pose already shows the jam: no darkening tint on it.
	var tint := Color.WHITE if pose == "jammed" and pose_jammed != null else tint_color
	sprite.self_modulate = Color(tint.r, tint.g, tint.b, sprite.self_modulate.a)
	_animate(dt)
	_snap_sprite()


## The body moves in fractions of a unit; the sprite is drawn at the nearest whole world unit,
## the same grid the camera uses, so the hero does not shimmer by a pixel while running.
func _snap_sprite() -> void:
	sprite.position = position.round() - position


# ------------------------------------------------------------------ art

## Picks the art for a pose: {tex, anim, scale, body, foot, frame}.
func _resolve(pose: String, fallback_frame: String) -> Dictionary:
	var png := {"scale": Cfg.HERO_ART.scale, "body": Cfg.HERO_ART.body, "anim": "", "frame": -1, "lift": 1.0}
	var chain: Array = {
		"idle": ["idle_anim", "idle"],
		"run": ["anim", "run", "idle"],
		"jump": (["jump_anim"] if Cfg.HERO_ART.jump_animation else []) + ["jump", "jump_anim", "run", "first_run_frame", "idle"],
		"attack": ["attack_anim", "attack", "idle"],
		"run_attack": ["run_attack_anim", "anim", "run", "idle"],
		"jammed": ["jammed", "idle_anim", "idle"],
	}[pose]
	for c in chain:
		var tex: Texture2D = null
		match c:
			"idle":
				tex = pose_idle
			"run":
				tex = pose_run
			"jump":
				tex = pose_jump
			"attack":
				tex = pose_attack
			"jammed":
				tex = pose_jammed
			"anim", "first_run_frame":
				if not run_frames.is_empty():
					var look := png.duplicate()
					look.lift = _lift.get(c, 1.0)
					look.tex = run_frames[0]
					look.foot = _run_foot
					look.anim = "run" if c == "anim" else ""
					return look
			"idle_anim":
				if not idle_frames.is_empty():
					var look := png.duplicate()
					look.lift = _lift.get(c, 1.0)
					look.tex = idle_frames[0]
					look.foot = _idle_foot
					look.anim = "idle"
					return look
			"jump_anim":
				if not jump_frames.is_empty():
					var look := png.duplicate()
					look.lift = _lift.get(c, 1.0)
					look.tex = jump_frames[0]
					look.foot = _jump_foot
					look.anim = "jump"
					return look
			"run_attack_anim":
				if not run_attack_frames.is_empty():
					var look := png.duplicate()
					look.lift = _lift.get(c, 1.0)
					look.tex = run_attack_frames[0]
					look.foot = _run_attack_foot
					look.anim = "run_attack"
					return look
			"attack_anim":
				if not attack_frames.is_empty():
					var look := png.duplicate()
					look.lift = _lift.get(c, 1.0)
					look.tex = attack_frames[0]
					look.foot = _attack_foot
					look.anim = "attack"
					return look
		if tex:
			var look := png.duplicate()
			look.tex = tex
			look.lift = _lift.get(c, 1.0)
			look.foot = _foot_line(tex)
			return look
	return {"tex": fallback_sheet, "scale": 1.0, "body": Cfg.HERO_ART.fallback_body, "anim": "",
		"frame": FALLBACK_FRAMES[fallback_frame], "foot": FALLBACK_FOOT}


## Switches to new art. The sprite is anchored on the art's foot line, and the hitbox keeps the
## same size in world units with its bottom there, so changing pose never moves the hero's feet.
func _apply_look(look: Dictionary) -> void:
	var id := "%s|%s|%s" % [look.tex.get_rid(), look.anim, look.frame]
	if id == _look_id:
		return
	_look_id = id
	var sheet: bool = look.frame >= 0
	sprite.texture = look.tex
	sprite.hframes = 9 if sheet else 1
	sprite.frame = look.frame if sheet else 0
	sprite.centered = true
	sprite.scale = Vector2(look.scale, look.scale)
	(sprite.material as ShaderMaterial).set_shader_parameter("brightness", Cfg.HERO_ART.brightness * look.get("lift", 1.0))
	var frame_h: float = look.tex.get_height()
	sprite.offset = Vector2(0, frame_h / 2.0 - look.foot + Cfg.GROUND_SINK_PX)
	match look.anim:
		"run":
			_anim_frames = run_frames
			_anim_fps = Cfg.HERO_ART.run_fps
		"idle":
			_anim_frames = idle_frames
			_anim_fps = Cfg.HERO_ART.idle_fps
		"jump":
			_anim_frames = jump_frames
		"attack":
			_anim_frames = attack_frames
		"run_attack":
			_anim_frames = run_attack_frames
		_:
			_anim_frames = []
	_anim_mode = look.anim
	_anim_time = 0.0
	_anim_frame = 0 if not _anim_frames.is_empty() else -1
	var body: Vector2 = look.body
	_body_h = body.y
	var rs := shape.shape as RectangleShape2D
	if rs.size != body:
		rs.size = body
		shape.position = Vector2(0, -body.y / 2.0)


func _animate(dt: float) -> void:
	if _anim_frame < 0 or _anim_frames.is_empty():
		return
	_anim_time += dt
	var n := _anim_frames.size()
	var f: int
	match _anim_mode:
		"jump":
			# Take-off at -jump_velocity, apex at 0, last frame when falling at +jump_velocity.
			var t := (velocity.y / Cfg.PLAYER.jump_velocity + 1.0) / 2.0
			f = clampi(int(t * n), 0, n - 1)
		"attack", "run_attack":
			var done := 1.0 - _attack_pose / maxf(_attack_len, 0.001)
			f = clampi(int(done * n), 0, n - 1)
		_:
			f = int(_anim_time * _anim_fps) % n
	if f != _anim_frame:
		_anim_frame = f
		sprite.texture = _anim_frames[f]


## Measures the mean brightness of each art source and lifts the darker ones (run, jump...) to
## the idle art's level, so the hero does not get darker when it starts to move.
func _match_brightness() -> void:
	_lift = {}
	if not Cfg.HERO_ART.match_brightness:
		return
	var sources := {
		"idle_anim": idle_frames, "idle": [pose_idle], "anim": run_frames, "first_run_frame": run_frames,
		"run": [pose_run], "jump_anim": jump_frames, "jump": [pose_jump], "attack_anim": attack_frames, "run_attack_anim": run_attack_frames,
		"attack": [pose_attack], "jammed": [pose_jammed],
	}
	var target := _luma(idle_frames) if not idle_frames.is_empty() else _luma([pose_idle])
	if target <= 0.0:
		return
	for key in sources:
		var l := _luma(sources[key])
		if l > 0.0:
			_lift[key] = clampf(target / l, 1.0, Cfg.HERO_ART.max_lift)


## Mean luma of the opaque pixels of some textures (every 2nd pixel is enough).
func _luma(textures: Array) -> float:
	var total := 0.0
	var n := 0
	for t in textures:
		var tex := t as Texture2D
		if tex == null:
			continue
		var img := tex.get_image()
		if img == null:
			continue
		if img.is_compressed():
			img.decompress()
		for y in range(0, img.get_height(), 2):
			for x in range(0, img.get_width(), 2):
				var c := img.get_pixel(x, y)
				if c.a > 0.5:
					total += 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
					n += 1
	return total / n if n > 0 else 0.0


## Row just below the feet (last row with alpha > 16), measured once per texture.
func _foot_line(tex: Texture2D) -> int:
	var key := tex.get_rid()
	if _foot_cache.has(key):
		return _foot_cache[key]
	var foot := tex.get_height()
	var img := tex.get_image()
	if img:
		if img.is_compressed():
			img.decompress()
		foot = 0
		var y := img.get_height() - 1
		while y >= 0 and foot == 0:
			for x in img.get_width():
				if img.get_pixel(x, y).a8 > 16:
					foot = y + 1
					break
			y -= 1
		if foot == 0:
			foot = img.get_height() # fully transparent image: use the bottom edge
	_foot_cache[key] = foot
	return foot
