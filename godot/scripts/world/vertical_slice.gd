class_name VerticalSlice
extends Node2D
## World 1 room logic — grown from the Phaser TestRoomScene.ts (+ the title screen of BootScene.ts).
## One room of the world (World1.ROOMS, built by SliceBuilder): dummies, a Distortion pedal, cracked
## barriers, Metronome Knights and Snare
## Crawlers that move on the drums, checkpoints and an exit gate.
##
## The scene tree is made by tools/build_vertical_slice.gd (see SliceBuilder). Rhythm comes only
## from RhythmManager (AudioServer clock); this script just reads it.

const ATTACK_ACTIONS := ["attack"]
const WAVE_TEX := {
	"clean": preload("res://assets/generated/wave_clean.png"),
	"beat": preload("res://assets/generated/wave_beat.png"),
	"charged": preload("res://assets/generated/wave_charged.png"),
}
const PX_TEX := preload("res://assets/generated/px.png")
const SHARD_TEX := preload("res://assets/generated/shard.png")
const RING_TEX := preload("res://assets/generated/ring.png")
const FADE_COLOR := Color8(7, 6, 10)

## Title screen is shown once per run; R restarts straight into the room (like the prototype).
static var _title_done := false

var groove: Groove
var health: Health
var attack_gate: AttackGate

var _rm: Node
var _synth: GuitarSynth
var _poll_drum_steps: RefCounted
var _started := false
var _attack_queue: Array[Dictionary] = []
var _attack_held := false
var _charge_start = null
## Time of a press that arrived while the guitar was locked (with Distortion). It is decided on
## release: held long enough it becomes a charged attack, a short tap is a too-fast/jammed press.
var _locked_press = null
var _has_distortion := false
var _barrier_broken := false
var _finished := false
var _riff_step := 0
var _hint_cooldown := 0.0
## Arrival portal sequence: seconds since it started (-1 = not playing) and its nodes.
var _intro_t := -1.0
var _intro_portal: Sprite2D
var _intro_glow: Glow
var _intro_hero_shown := false
var _intro_closed := false
var _dead_click_cooldown := 0.0
var _spawn_point := Vector2.ZERO
var _waves: Array[Dictionary] = []
var _dummy_hp := {}
var _banner_items: Array[CanvasItem] = []
var _judge_text: Node2D
var _cam_center := Vector2.ZERO
var _shake_time := 0.0
var _shake_intensity := 0.0
var _world_size := Vector2.ZERO
## Pristine copies of the room's enemies, restored on respawn (Cfg.CHECKPOINT.respawn_enemies).
var _enemy_templates: Array[Node] = []
## Room this scene was built from (set by SliceBuilder.build).
var room_id: String = World1.START_ROOM
## Fading out through a door / warping to another room.
var _leaving := false
## Clock time of the last jump key press (from the input event, like attacks).
var _jump_press_time := -INF
## Beat jump: the current jump took off from an ON-BEAT press -> wider attack window until landing.
var _beat_jump := false

@onready var world: Node2D = $World
@onready var tiles: TileMapLayer = $World/Tiles
@onready var cracked: TileMapLayer = $World/Cracked
@onready var fx: Node2D = $World/Fx
@onready var enemies_root: Node2D = $World/Enemies
@onready var player: Player = $World/Player
@onready var aura: Sprite2D = $World/Aura
@onready var pedal: Sprite2D = get_node_or_null("World/Pedal")
@onready var gate: Sprite2D = get_node_or_null("World/Gate")
@onready var camera: Camera2D = $Camera
@onready var background: ParallaxBackdrop = $Parallax/Background
@onready var hud: Hud = $HudLayer/Hud
@onready var bar: RhythmBar = $HudLayer/RhythmBar
@onready var banner_root: Node2D = $HudLayer/Banner
@onready var fade: ColorRect = $Overlay/Fade
@onready var title: CanvasLayer = $Title


func _ready() -> void:
	_rm = RhythmManager
	_synth = _rm.synth
	groove = Groove.new(Cfg.GAIN)
	health = Health.new(Cfg.PLAYER_HEALTH.max)
	attack_gate = AttackGate.new(_rm, Cfg.COMBAT.off_beat_jam_sec)
	hud.groove = groove
	hud.health = health

	var used := tiles.get_used_rect()
	_world_size = Vector2(used.end) * Cfg.TILE
	# Below the map, behind the rhythm bar: solid dark instead of the backdrop.
	var under := ColorRect.new()
	under.name = "BelowMap"
	under.color = Cfg.pal("black")
	under.position = Vector2(-Cfg.GAME_WIDTH, _world_size.y)
	under.size = Vector2(_world_size.x + Cfg.GAME_WIDTH * 2.0, Cfg.CAMERA.hud_bottom + 16.0)
	under.z_index = -5
	world.add_child(under)
	_has_distortion = GameState.has_distortion
	if _has_distortion and is_instance_valid(pedal):
		_remove_pedal_decor()
	hud.set_pedal(_has_distortion)
	if GameState.hp >= 0:
		health.hp = clampi(GameState.hp, 1, health.max_hp)
	if GameState.gain >= 0.0:
		groove.gain = GameState.gain
	_restore_barriers()
	_spawn_point = _entry_point()
	player.position = _spawn_point
	player.facing = _entry_facing()
	player.landed.connect(_on_player_landed)
	player.jumped.connect(_on_player_jumped)
	aura.material = Fx.add_material()
	aura.visible = false
	for d in get_tree().get_nodes_in_group("dummy"):
		d.material = Fx.tint_material()
		_dummy_hp[d] = Cfg.DUMMY_HP
	for e in enemies_root.get_children():
		_enemy_templates.append(e.duplicate())
	_cam_center = Vector2(player.position.x, player.position.y - Cfg.CAMERA.offset_y)
	_update_camera()

	if _title_done:
		title.queue_free()
		_start()
	else:
		world.visible = false
		$HudLayer.visible = false
		var prompt: CanvasItem = title.get_node("Box/Prompt")
		var tw := prompt.create_tween().set_loops()
		tw.tween_property(prompt, "modulate:a", 0.2, 0.5)
		tw.tween_property(prompt, "modulate:a", 1.0, 0.5)


func _start() -> void:
	_started = true
	_title_done = true
	world.visible = true
	$HudLayer.visible = true
	_fade(1.0, 0.0, 0.3)
	# Music keeps playing when the hero walks into another room.
	if not _rm.running:
		_rm.start(Cfg.RHYTHM.lead_in_sec)
	GameState.transitioning = false
	_poll_drum_steps = _rm.create_step_poller(DrumPattern.STEPS_PER_BEAT)
	if _wants_intro():
		_begin_intro()


func _exit_tree() -> void:
	if _started and not GameState.transitioning:
		_rm.stop()
	for t in _enemy_templates:
		t.free()
	_enemy_templates.clear()


# ------------------------------------------------------------------ input

## Attack timing is taken when the input event arrives (agile event flushing is on), not on the
## next physics frame.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var mouse := event as InputEventMouseButton
	if not _started:
		if (key and key.pressed and not key.echo) or (mouse and mouse.pressed):
			title.queue_free()
			_start()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("restart"):
		GameState.reset()
		get_tree().reload_current_scene()
		return
	if key and key.pressed and not key.echo and key.keycode == KEY_F3:
		# Debug: warp to the next room of World1.WARP_ORDER.
		var order: Array = World1.WARP_ORDER
		_leave_room(order[(order.find(room_id) + 1) % order.size()], "")
		return
	if key and key.pressed and not key.echo and event.is_action("jump"):
		_jump_press_time = _rm.now()
	if key and event.is_action("attack"):
		if key.echo or _intro_t >= 0.0:
			return
		_attack_queue.append({"type": "down" if key.pressed else "up", "time": _rm.now()})


# ------------------------------------------------------------------ loop

func _physics_process(delta: float) -> void:
	if not _started or _leaving:
		return
	var dt := minf(delta, 1.0 / 20.0)
	var dir := int(Input.is_action_pressed("move_right")) - int(Input.is_action_pressed("move_left"))
	var jump_pressed := Input.is_action_just_pressed("jump")
	var jump_held := Input.is_action_pressed("jump")
	if _intro_t >= 0.0:
		# Arrival sequence: no control; the hero walks out of the portal on their own.
		dir = _update_intro(dt)
		jump_pressed = false
		jump_held = false
	player.step(dt, {
		"dir": dir,
		"jump_pressed": jump_pressed,
		"jump_held": jump_held,
	}, _rm.phase())

	_process_attacks()
	_update_charge()
	_update_lock(dt)
	_update_waves(dt)

	for b in _rm.poll_beats():
		_on_beat(b)
	for s in _poll_drum_steps.poll():
		if DrumPattern.is_kick_step(s):
			_on_kick()
		if DrumPattern.is_snare_step(s):
			_on_snare()
	_update_knights(dt)
	_update_contacts()
	_update_checkpoints()
	_update_doors()

	groove.update(dt)
	_hint_cooldown = maxf(0.0, _hint_cooldown - dt)
	_update_camera()
	_update_shake(dt)
	background.update_scroll(camera.get_screen_center_position().x - Cfg.GAME_WIDTH / 2.0)
	bar.set_jam(_jam_progress())

	if is_instance_valid(pedal):
		# Pedal bobs in time with the music.
		pedal.position.y = pedal.get_meta("base_y") - roundf(sin((1.0 - _rm.phase()) * PI) * 2.0)

	if is_instance_valid(gate) and _barrier_broken and not _finished and player.position.x > gate.position.x + 4 and player.position.x < gate.position.x + 28:
		_finish()


func _on_beat(beat: int) -> void:
	var down: bool = _rm.is_downbeat(beat)
	for amp in get_tree().get_nodes_in_group("amp"):
		amp.scale.y = 1.08 if down else 1.04
		Fx.eased(amp.create_tween().tween_property(amp, "scale:y", 1.0, 0.18), "Quad.out")
	for f in get_tree().get_nodes_in_group("flame"):
		f.scale = Vector2(0.8, 1.6 if down else 1.3)
		f.create_tween().tween_property(f, "scale", Vector2.ONE, 0.22)
	for g in get_tree().get_nodes_in_group("beat_glow"):
		g.modulate.a = 1.0 if down else 0.92
		g.create_tween().tween_property(g, "modulate:a", 0.8, 0.3)
	# The full-screen grade does not pulse on the beat any more (the whole picture flickered).


## A short stepped light pool around the hero on an ON-BEAT riff.
func _hit_light(charged: bool) -> void:
	var g := Glow.new()
	g.radius = 46.0 if charged else 34.0
	g.bands = 3
	g.color = Cfg.pal("purpleLight" if charged else "fireLight", 0.07)
	g.material = Fx.add_material()
	g.z_index = 4
	g.position = player.position + Vector2(player.facing * 8.0, -16.0)
	fx.add_child(g)
	var tw := g.create_tween()
	tw.tween_property(g, "modulate:a", 0.0, 0.35)
	tw.tween_callback(g.queue_free)


# ------------------------------------------------------------------ camera

## Follow: horizontally locked to the hero (lerp 1 — a lagging camera makes the hero jitter),
## vertically smoothed (lerp 0.12), view centre 20 units above the feet, clamped to the room.
func _update_camera() -> void:
	var half := Vector2(Cfg.GAME_WIDTH, Cfg.GAME_HEIGHT) / 2.0
	var target := Vector2(player.position.x, player.position.y - Cfg.CAMERA.offset_y)
	_cam_center.x += (target.x - _cam_center.x) * Cfg.CAMERA.lerp_x
	_cam_center.y += (target.y - _cam_center.y) * Cfg.CAMERA.lerp_y
	_cam_center.x = clampf(_cam_center.x, half.x, maxf(half.x, _world_size.x - half.x))
	_cam_center.y = clampf(_cam_center.y, half.y, maxf(half.y, _world_size.y + Cfg.CAMERA.hud_bottom - half.y))
	# Whole world units, like the hero sprite (Player._snap_sprite): camera and hero always sit on
	# the same pixel grid, so the hero never jitters against the camera.
	camera.position = _cam_center.round()


func _shake(duration: float, intensity: float) -> void:
	_shake_time = duration
	_shake_intensity = intensity


func _update_shake(dt: float) -> void:
	if _shake_time <= 0.0:
		camera.offset = Vector2.ZERO
		return
	_shake_time -= dt
	var a := Vector2(Cfg.GAME_WIDTH, Cfg.GAME_HEIGHT) * _shake_intensity
	camera.offset = (Vector2(randf_range(-a.x, a.x), randf_range(-a.y, a.y)) * 2.0).round() / 2.0


func _fade(from: float, to: float, sec: float) -> void:
	fade.color = FADE_COLOR
	fade.modulate.a = from
	fade.create_tween().tween_property(fade, "modulate:a", to, sec)


func _flash(sec: float, c: Color) -> void:
	fade.color = c
	fade.modulate.a = 1.0
	fade.create_tween().tween_property(fade, "modulate:a", 0.0, sec)


# ------------------------------------------------------------------ enemies

func _knights() -> Array:
	return get_tree().get_nodes_in_group("knight").filter(func(k): return k.alive())


func _crawlers() -> Array:
	return get_tree().get_nodes_in_group("crawler").filter(func(c): return c.alive())


## Every kick drum: each knight takes exactly one action.
func _on_kick() -> void:
	for k in _knights():
		var on_level := absf(player.position.y - k.position.y) < 20.0
		if k.kick(player.position.x, on_level) == "strike":
			_synth.play_clank()


## Every snare drum: each crawler hops (or turns) once.
func _on_snare() -> void:
	for c in _crawlers():
		c.snare(player.position.x, absf(player.position.y - c.body_rect().end.y) < 20.0)


func _update_knights(dt: float) -> void:
	var pos: float = _rm.beat_position()
	var pr := player.rect()
	for k in _knights():
		k.tick(dt, pos)
		var zone: Rect2 = k.strike_zone()
		if zone.has_area() and zone.intersects(pr):
			_hurt_player(k.position.x, "SLASHED!", Cfg.KNIGHT.strike_damage)


## Player vs enemy bodies, player vs pedal (Arcade overlaps in the prototype).
func _update_contacts() -> void:
	var pr := player.rect()
	for k in _knights():
		if k.body_rect().intersects(pr):
			_hurt_player(k.position.x, "CLANG!", Cfg.KNIGHT.contact_damage)
	for c in _crawlers():
		if c.body_rect().intersects(pr):
			_hurt_player(c.position.x, "BITTEN!", Cfg.CRAWLER.contact_damage)
	if is_instance_valid(pedal) and not _has_distortion:
		var pr2 := Rect2(pedal.position - Vector2(7, 7), Vector2(14, 14))
		if pr2.intersects(pr):
			_collect_pedal()


func _update_checkpoints() -> void:
	for cp in get_tree().get_nodes_in_group("checkpoint"):
		if cp.get_meta("reached", false) or player.dead or player.position.x < cp.position.x:
			continue
		cp.set_meta("reached", true)
		_spawn_point = cp.position
		var glow: Glow = cp.get_node("Glow")
		glow.color = Cfg.pal("fire", 0.25)
		_synth.play_pickup()
		_sparks(cp.position.x, cp.position.y - 12, Cfg.pal("purpleLight"), 10, 70)
		_float_text(cp.position.x, cp.position.y - 36, "CHECKPOINT", Cfg.pal("purpleLight"))


func _wave_hits_crawler(w: Dictionary, c: Crawler) -> void:
	if w.hit.has(c) or not c.alive():
		return
	w.hit[c] = true
	var result := c.brain.take_hit(w.damage)
	if result == "ignored":
		return
	var big: bool = w.kind != "clean"
	c.hit_flash()
	_float_text(c.position.x, c.position.y - c.height() - 6, "-%d" % w.damage, Cfg.pal("gold") if big else Cfg.pal("steelLight"), 2 if big else 1)
	_sparks(c.position.x, c.position.y - c.height() / 2.0, Cfg.pal("fire") if big else Cfg.pal("steelLight"), 8 if big else 4, 80)
	if w.kind == "clean":
		_kill_wave(w, false)
	if result == "killed":
		_synth.play_clink()
		_sparks(c.position.x, c.position.y - c.height() / 2.0, Cfg.pal("purpleLight"), 12, 110)
		groove.gain = minf(Cfg.GAIN.max, groove.gain + Cfg.CRAWLER.gain_reward)
		_float_text(c.position.x, c.position.y - c.height() - 14, "SQUASHED!", Cfg.pal("fire"))
		c.die(func(): pass)


func _wave_hits_knight(w: Dictionary, k: Knight) -> void:
	if w.hit.has(k) or not k.alive():
		return
	w.hit[k] = true
	var result := k.brain.take_hit({"damage": w.damage, "breaks_shield": w.breaker})
	match result:
		"blocked":
			k.block_flash()
			_synth.play_clank()
			_sparks(k.position.x + k.brain.dir * 10, w.node.position.y, Cfg.pal("steelLight"), 6, 80)
			_float_text(k.position.x, k.position.y - 40, "BLOCKED", Cfg.pal("steel"))
			_kill_wave(w, false)
			if _hint_cooldown <= 0.0:
				var msg := "HOLD J, RELEASE ON-BEAT!" if _has_distortion else "ARMORED... FIND DISTORTION"
				_float_text(player.position.x, player.position.y - player.height_px() - 18, msg, Cfg.pal("purpleLight"))
				_hint_cooldown = 2.5
		"shieldBroken":
			var at := k.drop_shield()
			_synth.play_shatter()
			for i in 8:
				_shard(at + Vector2(0, randi_range(-6, 6)), Vector2(randi_range(-40, 40), randi_range(-30, 10)), randf_range(0.4, 0.7), Cfg.pal("steelLight"), "Linear")
			_sparks(at.x, at.y, Cfg.pal("purpleLight"), 14, 120)
			_shake(0.2, 0.008)
			_float_text(k.position.x, k.position.y - 40, "SHIELD BROKEN!", Cfg.pal("purpleLight"))
			_kill_wave(w, false)
		"damaged", "killed":
			var big: bool = w.kind != "clean"
			k.hit_flash()
			_float_text(k.position.x, k.position.y - 32, "-%d" % w.damage, Cfg.pal("gold") if big else Cfg.pal("steelLight"), 2 if big else 1)
			_sparks(k.position.x, k.position.y - 14, Cfg.pal("fire") if big else Cfg.pal("steelLight"), 10 if big else 4, 90)
			if w.kind == "clean":
				_kill_wave(w, false)
			if result == "killed":
				_synth.play_shatter()
				_sparks(k.position.x, k.position.y - 14, Cfg.pal("purpleLight"), 20, 140)
				groove.gain = minf(Cfg.GAIN.max, groove.gain + Cfg.KNIGHT.gain_reward)
				_float_text(k.position.x, k.position.y - 48, "KNIGHT DOWN!", Cfg.pal("fire"))
				k.die(func(): pass)


# ------------------------------------------------------------------ player damage

func _hurt_player(from_x: float, label: String, damage: int) -> void:
	if player.dead or not player.hurt(from_x):
		return
	var taken := health.damage(damage)
	groove.penalize(Cfg.HURT.gain_loss)
	_synth.play_hurt()
	hud.flash_health()
	_shake(0.12, 0.006)
	player.set_tint_fill(Color.WHITE)
	get_tree().create_timer(0.07).timeout.connect(_unflash_player)
	var top := player.position.y - player.height_px()
	_float_text(player.position.x, top - 6, label, Cfg.pal("blood"))
	_float_text(player.position.x + player.facing * -14, top + 6, "-%d" % taken, Cfg.pal("blood"), 2)
	_charge_start = null
	_locked_press = null
	if health.is_dead():
		_kill_player()


func _unflash_player() -> void:
	if not player.dead:
		player.clear_tint()


## HP reached zero: the hero collapses, then respawns at the last checkpoint (room progress is kept).
func _kill_player() -> void:
	player.dead = true
	_charge_start = null
	_locked_press = null
	_attack_queue.clear()
	groove.penalize(Cfg.GAIN.max)
	_synth.play_distorted(41.2, true) # dive-bombed low chord
	player.set_tint(Cfg.pal("blood"))
	player.create_tween().tween_property(player, "modulate:a", 0.25, 0.7)
	_sparks(player.position.x, player.position.y - player.height_px() / 2.0, Cfg.pal("blood"), 18, 110)
	_shake(0.3, 0.01)
	var delay: float = Cfg.PLAYER_HEALTH.respawn_delay_sec
	_banner("WIPED OUT!", "RESPAWNING...", Cfg.pal("blood"), delay)
	get_tree().create_timer(delay - 0.3).timeout.connect(_fade.bind(0.0, 1.0, 0.3))
	get_tree().create_timer(delay).timeout.connect(_respawn_player)


func _respawn_player() -> void:
	health.reset()
	hud.flash_health()
	_beat_jump = false
	player.respawn(_spawn_point, Cfg.PLAYER_HEALTH.respawn_invuln_sec)
	attack_gate.reset()
	if Cfg.CHECKPOINT.respawn_enemies:
		_respawn_enemies()
	_cam_center = Vector2(player.position.x, player.position.y - Cfg.CAMERA.offset_y)
	_fade(1.0, 0.0, 0.3)


## Checkpoint rest: every knight and crawler returns to its starting post with full HP and shield.
func _respawn_enemies() -> void:
	for e in enemies_root.get_children():
		enemies_root.remove_child(e)
		e.queue_free()
	for t in _enemy_templates:
		enemies_root.add_child(t.duplicate())


## A jump whose key press was ON-BEAT (judged without using up the beat) widens the attack window
## while airborne; a little purple puff at the feet shows it.
func _on_player_jumped() -> void:
	var nb: Dictionary = _rm.nearest_beat(_jump_press_time)
	_beat_jump = _rm.running and absf(nb.offset_sec * 1000.0) <= Cfg.RHYTHM.hit_window_ms
	if _beat_jump:
		_sparks(player.position.x, player.position.y, Cfg.pal("purpleLight"), 4, 40)


func _on_player_landed(vy: float) -> void:
	_beat_jump = false
	if vy > 250.0:
		_synth.play_thud()
		_dust(player.position.x, player.position.y, 4)


# ------------------------------------------------------------------ combat

func _process_attacks() -> void:
	while not _attack_queue.is_empty():
		var ev: Dictionary = _attack_queue.pop_front()
		if player.dead:
			continue
		if ev.type == "down":
			# Anti-hold: only the key-down edge attacks (auto-repeat is filtered in _input).
			if _attack_held:
				continue
			_attack_held = true
			# With Distortion every press starts a charge — off-beat jams and the cooldown never block it.
			if _has_distortion:
				_charge_start = ev.time
			if attack_gate.can_attack(ev.time):
				_fire_riff(ev.time, false)
			elif _has_distortion:
				_locked_press = ev.time
			else:
				_blocked_press(ev.time)
		else:
			_attack_held = false
			var charged: bool = _charge_start != null and ev.time - _charge_start >= Cfg.PLAYER.charge_sec
			# A full charge always fires (judged on release); a short tap while locked keeps the anti-mash penalty.
			if charged:
				_fire_riff(ev.time, true)
			elif _locked_press != null:
				_blocked_press(_locked_press)
			_charge_start = null
			_locked_press = null


func _update_charge() -> void:
	if _charge_start == null:
		aura.visible = false
		return
	var held: float = _rm.now() - _charge_start
	var is_ready: bool = held >= Cfg.PLAYER.charge_sec
	var phase: float = _rm.phase()
	# While ready the aura breathes with the beat: release when it is smallest/brightest.
	var s: float = 0.7 + phase * 0.6 if is_ready else 0.5 + (held / Cfg.PLAYER.charge_sec) * 0.3
	aura.visible = held > 0.08
	aura.position = Vector2(player.position.x, player.position.y - player.height_px() / 2.0)
	aura.scale = Vector2(s, s)
	aura.self_modulate = Cfg.pal("fire") if is_ready else Cfg.pal("purpleLight")
	aura.modulate.a = 1.0 - phase * 0.7 if is_ready else 0.6
	if is_ready and randf() < 0.35:
		_sparks(player.position.x + randi_range(-8, 8), player.position.y - randi_range(4, int(player.height_px())), Cfg.pal("fireLight"), 1, 20)


func _fire_riff(time: float, charged: bool) -> Dictionary:
	var air := _beat_jump and not player.grounded()
	var hit: Dictionary = _rm.judge(time, Cfg.RHYTHM.air_hit_window_ms if air else -1.0)
	var on: bool = hit.judgement == "ON_BEAT"
	groove.register(hit, charged)
	attack_gate.register(hit)
	var note := _synth.note_for(_riff_step)
	if on:
		_riff_step += 1

	var kind: String
	var damage: int
	var C: Dictionary = Cfg.COMBAT
	if charged:
		kind = "charged" if on else "clean"
		damage = C.charged_on_beat_damage if on else C.charged_off_beat_damage
		if on:
			_synth.play_distorted(note / 2.0, true)
		else:
			_synth.play_fizzle(note)
			_synth.play_muted(note)
	else:
		kind = "beat" if on else "clean"
		damage = C.base_damage * (C.on_beat_multiplier if on else 1)
		if on:
			_synth.play_distorted(note)
		else:
			_synth.play_muted(note)

	player.strike_pose()
	_spawn_wave(kind, damage, charged and on)
	bar.show_hit(hit, charged)
	if Cfg.LIGHTING.hit_light and hit.judgement == "ON_BEAT":
		_hit_light(charged)
	_judgement_popup(hit, charged)

	if charged and on:
		_shake(0.14, 0.006)
	elif on:
		_shake(0.06, 0.002)
	if not on:
		_miss_effect()
	if charged and not on and _hint_cooldown <= 0.0:
		_float_text(player.position.x, player.position.y - player.height_px() - 18, "RELEASE ON THE BEAT!", Cfg.pal("steelLight"))
		_hint_cooldown = 2.0
	return hit


## Off-beat: the guitar jams — red flash, sparks from the strings, the hero tinted until it unlocks.
func _miss_effect() -> void:
	var gx := player.position.x + player.facing * 8
	var gy := player.position.y - player.height_px() * 0.45
	_sparks(gx, gy, Cfg.pal("blood"), 8, 70)
	_sparks(gx, gy, Cfg.pal("fire"), 4, 50)
	player.set_tint_fill(Cfg.pal("blood"))
	get_tree().create_timer(0.07).timeout.connect(_jam_tint)


## Attack pressed while locked. Too soon after a hit (still in the one-per-beat cooldown) it
## counts as a miss and jams the guitar; while already jammed it only gives a dead click.
func _blocked_press(time: float) -> void:
	if attack_gate.press_while_locked(time) == "jam":
		groove.penalize(0.0) # breaks the combo
		_synth.play_muted(_synth.note_for(_riff_step))
		_miss_effect()
		if is_instance_valid(_judge_text):
			_judge_text.queue_free()
		_judge_text = _float_text(player.position.x, player.position.y - player.height_px() - 6, "TOO FAST!", Cfg.pal("blood"))
		return
	if _dead_click_cooldown > 0.0:
		return
	_dead_click_cooldown = 0.15
	_synth.play_dead_click()
	_float_text(player.position.x, player.position.y - player.height_px() - 18, "JAMMED!", Cfg.pal("blood"))


func _jam_tint() -> void:
	player.set_tint(Cfg.col(Cfg.MISS_TINT))


func _unfill(n: CanvasItem) -> void:
	if is_instance_valid(n):
		Fx.clear(n)


func _jam_progress() -> float:
	var now: float = _rm.now()
	return attack_gate.lock_progress(now) if attack_gate.lock_reason(now) == "jam" else 0.0


func _update_lock(dt: float) -> void:
	_dead_click_cooldown = maxf(0.0, _dead_click_cooldown - dt)
	var jammed := attack_gate.lock_reason(_rm.now()) == "jam"
	player.jammed = jammed
	if not jammed and player.tint_color == Cfg.col(Cfg.MISS_TINT):
		player.clear_tint()


# ------------------------------------------------------------------ waves

func _spawn_wave(kind: String, damage: int, breaker: bool) -> void:
	var C: Dictionary = Cfg.COMBAT
	var s := Sprite2D.new()
	s.texture = WAVE_TEX[kind]
	s.position = Vector2(player.position.x + player.facing * 10, player.position.y - player.height_px() / 2.0)
	s.flip_h = player.facing < 0
	s.z_index = 35
	if kind != "clean":
		s.material = Fx.add_material()
	fx.add_child(s)
	var speed: float = C.wave_speed * (1.0 if kind == "clean" else C.wave_speed_on_beat_mul)
	var wave_range: float = C.wave_range_charged if kind == "charged" else (C.wave_range_on_beat if kind == "beat" else C.wave_range_clean)
	_waves.append({
		"node": s, "kind": kind, "damage": damage, "breaker": breaker, "life": wave_range / speed,
		"age": 0.0, "vx": player.facing * speed, "hit": {},
	})


## World-space hitbox: 70% x 80% of the art, centred, growing with the wave's scale.
func _wave_rect(w: Dictionary) -> Rect2:
	var s: Sprite2D = w.node
	var size := s.texture.get_size() * Vector2(0.7, 0.8) * s.scale
	return Rect2(s.position - size / 2.0, size)


func _update_waves(dt: float) -> void:
	for w in _waves.duplicate():
		var s: Sprite2D = w.node
		if not is_instance_valid(s):
			_waves.erase(w)
			continue
		w.age += dt
		var t: float = w.age / w.life
		s.modulate.a = 1.0 - t * t
		s.scale = Vector2(1.0 + t * 0.4, 1.0 + t * 0.25)
		if t >= 1.0:
			_kill_wave(w, false)
			continue
		s.position.x += w.vx * dt
		_collide_wave(w)


## Same order as the prototype's colliders: stone tiles, cracked barrier, knights, crawlers, dummies.
func _collide_wave(w: Dictionary) -> void:
	var r := _wave_rect(w)
	if _wave_hits_wall(r, w.vx):
		_kill_wave(w, true)
		return
	var cell := _first_cell_hit(r, cracked)
	if cell != Vector2i(-1, -1):
		_wave_hits_barrier(w, cell)
		if not is_instance_valid(w.node):
			return
	for k in _knights():
		if is_instance_valid(w.node) and k.body_rect().intersects(r):
			_wave_hits_knight(w, k)
	for c in _crawlers():
		if is_instance_valid(w.node) and c.body_rect().intersects(r):
			_wave_hits_crawler(w, c)
	for d in get_tree().get_nodes_in_group("dummy"):
		if is_instance_valid(w.node) and Rect2(d.position - Vector2(8, 24), Vector2(16, 24)).intersects(r):
			_wave_hits_dummy(w, d)


## Like Arcade Physics' tile collision for a wave that only moves horizontally: it is stopped by a
## solid tile only on an exposed face it moves into (the neighbour on the side it comes from is
## empty). Floor and ceiling tiles it brushes against never stop it — a tall power-chord wave
## reaches a little below the hero's feet and would otherwise die on the floor right away.
## A low step (a wall whose top is below the wave's upper half, e.g. a 1-tile ledge an enemy stands
## on) does not stop it either: the riff carries over the step and reaches whatever is on it.
func _wave_hits_wall(r: Rect2, vx: float) -> bool:
	var block_above: float = r.get_center().y - Cfg.COMBAT.wave_step_clearance
	var dir := 1 if vx > 0.0 else -1
	var a := Vector2i((r.position / Cfg.TILE).floor())
	var b := Vector2i(((r.end - Vector2(0.001, 0.001)) / Cfg.TILE).floor())
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			if tiles.get_cell_source_id(Vector2i(x, y)) != -1 and tiles.get_cell_source_id(Vector2i(x - dir, y)) == -1 \
					and _column_top(x, y) * Cfg.TILE <= block_above:
				return true
	return false


## Top row of the solid run of `tiles` that contains (x, y).
func _column_top(x: int, y: int) -> int:
	var top := y
	while tiles.get_cell_source_id(Vector2i(x, top - 1)) != -1:
		top -= 1
	return top


func _first_cell_hit(r: Rect2, layer: TileMapLayer) -> Vector2i:
	var a := Vector2i((r.position / Cfg.TILE).floor())
	var b := Vector2i(((r.end - Vector2(0.001, 0.001)) / Cfg.TILE).floor())
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			if layer.get_cell_source_id(Vector2i(x, y)) != -1:
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func _kill_wave(w: Dictionary, sparks: bool) -> void:
	var s: Sprite2D = w.node
	_waves.erase(w)
	if not is_instance_valid(s):
		return
	if sparks:
		_sparks(s.position.x, s.position.y, Cfg.pal("steelLight"), 4, 60)
	s.queue_free()
	w.node = null


func _wave_hits_dummy(w: Dictionary, dummy: Sprite2D) -> void:
	if w.hit.has(dummy):
		return
	w.hit[dummy] = true
	var hp: int = _dummy_hp[dummy] - w.damage
	var big: bool = w.kind != "clean"
	_float_text(dummy.position.x, dummy.position.y - 28, "-%d" % w.damage, Cfg.pal("gold") if big else Cfg.pal("steelLight"), 2 if big else 1)
	_sparks(dummy.position.x, dummy.position.y - 16, Cfg.pal("fire") if big else Cfg.pal("steelLight"), 10 if big else 4, 90)
	dummy.rotation_degrees = 10.0 if w.vx > 0.0 else -10.0
	Fx.eased(dummy.create_tween().tween_property(dummy, "rotation_degrees", 0.0, 0.26), "Back.out")
	Fx.fill(dummy, Color.WHITE)
	get_tree().create_timer(0.06).timeout.connect(_unfill.bind(dummy))
	if hp <= 0:
		_float_text(dummy.position.x, dummy.position.y - 40, "WRECKED!", Cfg.pal("fire"))
		hp = Cfg.DUMMY_HP
	_dummy_hp[dummy] = hp
	if w.kind == "clean":
		_kill_wave(w, false)


func _wave_hits_barrier(w: Dictionary, cell: Vector2i) -> void:
	if w.breaker:
		_shatter_barrier(cell)
		return
	var s: Sprite2D = w.node
	_synth.play_clink()
	_sparks(s.position.x + (-6 if s.flip_h else 6), s.position.y, Cfg.pal("purpleLight"), 5, 70)
	_kill_wave(w, false)
	if _hint_cooldown <= 0.0:
		var msg := "HOLD J, RELEASE ON-BEAT!" if _has_distortion else "TOO WEAK... NEED MORE GAIN"
		_float_text(player.position.x, player.position.y - player.height_px() - 18, msg, Cfg.pal("purpleLight"))
		_hint_cooldown = 2.5


func _shatter_barrier(hit_cell: Vector2i) -> void:
	# Shatter every cracked block of this barrier (same column cluster).
	for cell in cracked.get_used_cells():
		if absi(cell.x - hit_cell.x) > 2:
			continue
		var c := Vector2(cell) * Cfg.TILE + Vector2.ONE * Cfg.TILE / 2.0
		for i in 6:
			_shard(c + Vector2(randi_range(-6, 6), randi_range(-6, 6)), Vector2(randi_range(10, 70), randi_range(-40, 30)), randf_range(0.4, 0.8), Color.WHITE, "Quad.out")
		_sparks(c.x, c.y, Cfg.pal("purpleLight"), 6, 120)
		cracked.erase_cell(cell)
		var art := get_node_or_null("World/BarrierArt/" + SliceBuilder.barrier_block_name(cell))
		if art != null:
			art.queue_free()
	_barrier_broken = true
	GameState.barrier_broken(room_id, hit_cell)
	_synth.play_shatter()
	_shake(0.35, 0.012)
	_flash(0.12, Color8(166, 91, 214))
	_banner("BARRIER SHATTERED!", "THE WAY FORWARD IS OPEN", Cfg.pal("purpleLight"))


func _collect_pedal() -> void:
	if not is_instance_valid(pedal) or _has_distortion:
		return
	_has_distortion = true
	GameState.has_distortion = true
	var at := pedal.position
	pedal.queue_free()
	pedal = null
	_synth.play_pickup()
	_sparks(at.x, at.y, Cfg.pal("fire"), 24, 140)
	var ring := Sprite2D.new()
	ring.texture = RING_TEX
	ring.position = at
	ring.z_index = 40
	ring.self_modulate = Cfg.pal("fire")
	ring.material = Fx.add_material()
	fx.add_child(ring)
	var tw := ring.create_tween().set_parallel()
	tw.tween_property(ring, "scale", Vector2(4, 4), 0.5)
	tw.tween_property(ring, "modulate:a", 0.0, 0.5)
	tw.chain().tween_callback(ring.queue_free)
	hud.set_pedal(true)
	_banner("DISTORTION PEDAL", "HOLD J/X AND RELEASE ON THE BEAT TO SMASH BARRIERS", Cfg.pal("fire"))


# ------------------------------------------------------------------ rooms

## Where the hero appears: next to the door they came through, else the room's S spawn.
func _entry_point() -> Vector2:
	var door := _door_marker(GameState.entry_door)
	if door != null:
		var r: Rect2 = door.get_meta("rect")
		return Vector2(r.get_center().x + _inward(r) * Cfg.TILE * 1.5, r.end.y)
	return ($World/Spawn as Node2D).position


func _entry_facing() -> int:
	var door := _door_marker(GameState.entry_door)
	return _inward(door.get_meta("rect")) if door != null else 1


## +1 when a door rect sits in the left half of the room (walk right to go inside), else -1.
func _inward(r: Rect2) -> int:
	return 1 if r.get_center().x < _world_size.x / 2.0 else -1


func _door_marker(digit: String) -> Node2D:
	if digit == "":
		return null
	return get_node_or_null("World/Doors/Door" + digit)


## Walking into a door cell leads to the room World1.doors() names for that digit.
func _update_doors() -> void:
	if player.dead:
		return
	var pr := player.rect()
	var links: Dictionary = World1.doors(room_id)
	for d in get_tree().get_nodes_in_group("door"):
		if not (d.get_meta("rect") as Rect2).intersects(pr):
			continue
		var link = links.get(d.get_meta("door"))
		if link == null or not World1.has_room(link.room):
			continue
		_leave_room(link.room, link.door)
		return


func _leave_room(target: String, door: String) -> void:
	if _leaving or not World1.has_room(target):
		return
	_leaving = true
	GameState.hp = health.hp
	GameState.gain = groove.gain
	_charge_start = null
	_attack_queue.clear()
	_fade(0.0, 1.0, 0.25)
	get_tree().create_timer(0.27).timeout.connect(GameState.change_room.bind(target, door))


## Barriers broken on an earlier visit stay broken.
func _restore_barriers() -> void:
	for hit in GameState.broken_in(room_id):
		for cell in cracked.get_used_cells():
			if absi(cell.x - hit.x) > 2:
				continue
			cracked.erase_cell(cell)
			var art := get_node_or_null("World/BarrierArt/" + SliceBuilder.barrier_block_name(cell))
			if art != null:
				art.free()
		_barrier_broken = true


## The pedal was already picked up in another visit: hide it and its pedestal glow.
func _remove_pedal_decor() -> void:
	pedal.free()
	pedal = null
	for n in ["World/Decor/PedalGlow"]:
		var g := get_node_or_null(n)
		if g != null:
			g.free()


func _finish() -> void:
	_finished = true
	_banner("VERTICAL SLICE CLEARED", "BEST COMBO X%d  -  PRESS R TO REPLAY" % groove.best_combo, Cfg.pal("gold"), 6.0)


# ------------------------------------------------------------------ fx helpers

func _judgement_popup(hit: Dictionary, charged: bool) -> void:
	var on: bool = hit.judgement == "ON_BEAT"
	var text := ("POWER CHORD!" if charged else "ON-BEAT!") if on else "MISS!"
	# Only one judgement label above the hero at a time.
	if is_instance_valid(_judge_text):
		_judge_text.queue_free()
	var c := (Cfg.pal("purpleLight") if charged else Cfg.pal("fire")) if on else Cfg.pal("blood")
	_judge_text = _float_text(player.position.x, player.position.y - player.height_px() - 6, text, c)


## Comic art for a combat word (Cfg.FX_TEXT), or null when there is no file for it.
static var _word_cache := {}


static func _word_texture(text: String) -> Texture2D:
	if _word_cache.has(text):
		return _word_cache[text]
	var key := ""
	for ch in text.to_lower():
		key += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else "_"
	while key.contains("__"):
		key = key.replace("__", "_")
	key = key.strip_edges().trim_prefix("_").trim_suffix("_")
	var path: String = Cfg.FX_TEXT.dir + key + ".png"
	var tex: Texture2D = load(path) if key != "" and ResourceLoader.exists(path) else null
	_word_cache[text] = tex
	return tex


## A comic word that pops in (small -> overshoot -> normal), then rises and fades.
func _float_word(x: float, y: float, tex: Texture2D) -> Sprite2D:
	var F: Dictionary = Cfg.FX_TEXT
	var s := Sprite2D.new()
	s.texture = tex
	s.position = Vector2(roundf(x), roundf(y))
	s.z_index = 60
	s.scale = Vector2.ONE * F.scale * F.pop_from
	fx.add_child(s)
	var tw := s.create_tween()
	tw.tween_property(s, "scale", Vector2.ONE * F.scale * F.pop_over, F.pop_sec)
	tw.tween_property(s, "scale", Vector2.ONE * F.scale, F.settle_sec)
	var hold: float = F.life_sec * 0.45
	tw.tween_interval(hold)
	tw.set_parallel()
	var rest: float = maxf(0.05, F.life_sec - hold - F.pop_sec - F.settle_sec)
	Fx.eased(tw.tween_property(s, "position:y", y - F.rise, rest), "Quad.out")
	Fx.eased(tw.tween_property(s, "modulate:a", 0.0, rest), "Quad.in")
	tw.chain().tween_callback(s.queue_free)
	return s


func _float_text(x: float, y: float, text: String, c: Color, text_scale: float = 1.0) -> Node2D:
	var art := _word_texture(text)
	if art != null:
		return _float_word(x, y, art)
	var t := PixelText.make(text, Vector2(roundf(x), roundf(y)), c, Vector2(0.5, 0.5))
	t.z_index = 60
	t.scale = Vector2(text_scale, text_scale)
	fx.add_child(t)
	var tw := t.create_tween().set_parallel()
	Fx.eased(tw.tween_property(t, "position:y", y - 16.0, 0.7), "Quad.out")
	Fx.eased(tw.tween_property(t, "modulate:a", 0.0, 0.7), "Quad.out")
	tw.chain().tween_callback(t.queue_free)
	return t


# ------------------------------------------------------------------ arrival portal

## The room's data asks for the portal (INTRO := "portal"), the hero starts at its S spawn (not at a
## door) and the sequence has not played yet this run.
func _wants_intro() -> bool:
	var intro: String = World1._consts(room_id).get("INTRO", "")
	return intro == "portal" and GameState.entry_door == "" and not GameState.intro_done \
		and ResourceLoader.exists(Cfg.INTRO.portal_tex)


func _begin_intro() -> void:
	var I: Dictionary = Cfg.INTRO
	_intro_t = 0.0
	_intro_hero_shown = false
	_intro_closed = false
	player.visible = false
	player.facing = I.walk_dir
	var tex: Texture2D = load(I.portal_tex)
	var sc: float = I.scale
	# Bottom of the portal on the floor under the hero, centred on them.
	var centre := player.position + Vector2(0, -tex.get_height() * sc / 2.0)
	_intro_glow = Glow.new()
	_intro_glow.radius = 30.0
	_intro_glow.bands = 3
	_intro_glow.color = Cfg.pal("purpleLight", 0.18)
	_intro_glow.material = Fx.add_material()
	_intro_glow.position = centre
	_intro_glow.z_index = 19
	_intro_glow.modulate.a = 0.0
	world.add_child(_intro_glow)
	_intro_portal = Sprite2D.new()
	_intro_portal.name = "IntroPortal"
	_intro_portal.texture = tex
	_intro_portal.position = centre
	_intro_portal.z_index = 20
	_intro_portal.material = Fx.tint_material()
	_intro_portal.scale = Vector2(sc * 0.1, sc * 0.1)
	world.add_child(_intro_portal)
	var tw := create_tween().set_parallel()
	Fx.eased(tw.tween_property(_intro_portal, "scale", Vector2(sc, sc), I.open_sec), "Back.out")
	tw.tween_property(_intro_glow, "modulate:a", 1.0, I.open_sec)
	_sparks(centre.x, centre.y, Cfg.pal("purpleLight"), 12, 90)
	_synth.play_pickup()


## Advances the sequence; returns the hero's scripted walk direction for this frame.
func _update_intro(dt: float) -> int:
	var I: Dictionary = Cfg.INTRO
	_intro_t += dt
	var sc: float = I.scale
	if is_instance_valid(_intro_portal) and not _intro_closed:
		# The open portal breathes a little.
		var pulse := 1.0 + sin(_intro_t * 9.0) * 0.03
		if _intro_t > I.open_sec:
			_intro_portal.scale = Vector2(sc * pulse, sc * pulse)
	if not _intro_hero_shown and _intro_t >= I.hero_at:
		_intro_hero_shown = true
		player.visible = true
		Fx.fill(player.sprite, Color.WHITE)
		get_tree().create_timer(0.12).timeout.connect(_unflash_hero)
		_sparks(player.position.x, player.position.y - 16.0, Cfg.pal("purpleLight"), 10, 70)
	if not _intro_closed and _intro_t >= I.close_at:
		_intro_closed = true
		_close_intro_portal()
	if _intro_t >= I.done_at:
		_intro_t = -1.0
		GameState.intro_done = true
		return 0
	if _intro_hero_shown and _intro_t < I.walk_end:
		return int(I.walk_dir)
	return 0


func _close_intro_portal() -> void:
	var I: Dictionary = Cfg.INTRO
	if not is_instance_valid(_intro_portal):
		return
	var sc: float = I.scale
	var p := _intro_portal
	var g := _intro_glow
	var tw := create_tween().set_parallel()
	# Squeezed into a vertical line of light, then gone.
	Fx.eased(tw.tween_property(p, "scale", Vector2(0.0, sc * 1.25), I.close_sec), "Quad.in")
	tw.tween_property(g, "modulate:a", 0.0, I.close_sec)
	tw.chain().tween_callback(func() -> void:
		_sparks(p.position.x, p.position.y, Cfg.pal("fire"), 14, 100)
		p.queue_free()
		g.queue_free())
	Fx.fill(p, Color.WHITE)
	_synth.play_clink()


func _unflash_hero() -> void:
	if is_instance_valid(player):
		Fx.clear(player.sprite)


func _sparks(x: float, y: float, c: Color, count: int, speed: float) -> void:
	for i in count:
		var p := Sprite2D.new()
		p.texture = PX_TEX
		p.position = Vector2(x, y)
		p.self_modulate = c
		p.z_index = 45
		fx.add_child(p)
		var a := randf() * TAU
		var v := speed * (0.4 + randf() * 0.6)
		var sec := 0.25 + randf() * 0.25
		var tw := p.create_tween().set_parallel()
		tw.tween_property(p, "position", Vector2(x + cos(a) * v * 0.3, y + sin(a) * v * 0.3), sec)
		tw.tween_property(p, "modulate:a", 0.0, sec)
		tw.chain().tween_callback(p.queue_free)


func _dust(x: float, y: float, count: int) -> void:
	for i in count:
		var p := Sprite2D.new()
		p.texture = PX_TEX
		p.position = Vector2(x + randi_range(-5, 5), y - 1)
		p.self_modulate = Cfg.pal("steel")
		p.z_index = 29
		fx.add_child(p)
		var tw := p.create_tween().set_parallel()
		tw.tween_property(p, "position", Vector2(p.position.x + randi_range(-12, 12), y - 5), 0.3)
		tw.tween_property(p, "modulate:a", 0.0, 0.3)
		tw.chain().tween_callback(p.queue_free)


func _shard(at: Vector2, move: Vector2, sec: float, c: Color, ease_name: String) -> void:
	var s := Sprite2D.new()
	s.texture = SHARD_TEX
	s.position = at
	s.self_modulate = c
	s.z_index = 40
	fx.add_child(s)
	var tw := s.create_tween().set_parallel()
	Fx.eased(tw.tween_property(s, "position", at + move, sec), ease_name)
	Fx.eased(tw.tween_property(s, "rotation_degrees", randf_range(-360, 360), sec), ease_name)
	Fx.eased(tw.tween_property(s, "modulate:a", 0.0, sec), ease_name)
	tw.chain().tween_callback(s.queue_free)


func _banner(title_text: String, subtitle: String, c: Color, duration: float = 3.2) -> void:
	var cy := roundf(Cfg.GAME_HEIGHT * 0.26)
	var w := Cfg.GAME_WIDTH
	var band := ColorRect.new()
	band.color = Cfg.pal("black", 0.85)
	band.position = Vector2(0, cy - 17)
	band.size = Vector2(w, 34)
	var art := _word_texture(title_text)
	var a: Node2D
	if art != null:
		var sp := Sprite2D.new()
		sp.texture = art
		sp.position = Vector2(w / 2.0, cy - 6)
		sp.scale = Vector2.ONE * Cfg.FX_TEXT.scale
		a = sp
	else:
		a = PixelText.make(title_text, Vector2(w / 2.0, cy - 7), c, Vector2(0.5, 0.5))
		a.scale = Vector2(2, 2)
	var b := PixelText.make(subtitle, Vector2(w / 2.0, cy + 10), Cfg.pal("chrome"), Vector2(0.5, 0.5))
	# A new banner replaces the previous one.
	for old in _banner_items:
		if is_instance_valid(old):
			old.queue_free()
	var items: Array[CanvasItem] = [band, a, b]
	_banner_items = items
	for it in items:
		it.modulate.a = 0.0
		banner_root.add_child(it)
		it.create_tween().tween_property(it, "modulate:a", 1.0, 0.2)
	get_tree().create_timer(duration).timeout.connect(_hide_banner.bind(items))


func _hide_banner(items: Array[CanvasItem]) -> void:
	if _banner_items != items:
		return
	for it in items:
		if is_instance_valid(it):
			var tw := it.create_tween()
			tw.tween_property(it, "modulate:a", 0.0, 0.4)
			tw.tween_callback(it.queue_free)
