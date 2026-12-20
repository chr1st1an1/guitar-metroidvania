@tool
class_name Cfg
extends RefCounted
## Global constants & tuning — 1:1 copy of src/config.ts from the Phaser prototype.
## Keep magic numbers here, not in scenes.
##
## Units: "world units" are the Phaser world units. The visible area is 384x216 world units
## (zoomed out 20% from the prototype's 320x180), the Camera2D zooms 2x onto the 768x432 base resolution, so 16 px tiles show as 2x2 blocks and the
## 64 px hero PNGs (drawn at scale 0.5) render 1:1.

const GAME_WIDTH := 384
const GAME_HEIGHT := 216
const RENDER_SCALE := 2
const SCREEN_WIDTH := GAME_WIDTH * RENDER_SCALE   # 768
const SCREEN_HEIGHT := GAME_HEIGHT * RENDER_SCALE # 432
const TILE := 16

## Parallax layers, back to front (same data as PARALLAX_LAYERS in the prototype).
## scroll_factor: 0 = fixed to the screen, 1 = moves with the world. depth = z order (behind tiles).
## Each layer repeats as art + mirrored art (ParallaxBackdrop.mirror_wrapped), so PNGs whose edges
## don't match still loop without a seam; "mirror_wrap": false in a layer turns that off.
## "screen_scale": screen pixels per art pixel (whole number; default = smallest that covers the
## screen, 3 for 344x192 art). 2 gives finer pixels but the art no longer fills the screen's height:
## it is bottom-aligned, or top-aligned with "align": "top" (the bottom is hidden by the floor and
## the HUD anyway); "fill_gap" fills the rest with the average colour of the art's edge row.
const PARALLAX_LAYERS := [
	{"key": "world_1_forge_bg", "file": "res://assets/world_1_forge/world_1_forge_bg.png", "scroll_factor": 0.15, "depth": -40,
		"screen_scale": 2, "align": "top", "fill_gap": true,
		## Animated furnaces and molten streams (shaders/forge_glow.gdshader); remove "glow" to turn off.
		"glow": {"shader": "res://shaders/forge_glow.gdshader", "strength": 0.35, "speed": 1.0, "levels": 3.0}},
	{"key": "world_1_forge_mid", "file": "res://assets/world_1_forge/world_1_forge_mid.png", "scroll_factor": 0.5, "depth": -20,
		"screen_scale": 2, "align": "top"},
]

## Room themes: a room picks one with `const THEME := "<name>"` in its data script (no THEME =
## DEFAULT_THEME). A theme sets the parallax layers (same keys as PARALLAX_LAYERS; a second layer is
## just one more entry) and the terrain art:
##   "terrain": {"atlas": dual-grid atlas PNG (32x32 tiles), "columns": tiles per atlas row,
##               "tiles": how many atlas tiles to register,
##               "mode": "floor_wall" (World 1 forge: 3-state corners empty/floor/wall,
##                       tools/make_world1_tiles.py) or "solid" (one terrain vs empty: index =
##                       1*TL + 2*TR + 4*BL + 8*BR, then "top_variants" variants of the walkable
##                       surface and "fill_variants" of the solid fill; tools/make_cave_tiles.py),
##               "lips": rubble lips PNG over the floor edge ("" = none),
##               "cracked": barrier art PNG ("" = procedural cracked tile)}
##   "embers": embers rising through the room (with LIGHTING.embers).
const DEFAULT_THEME := "forge"
const ROOM_THEMES := {
	"forge": {
		"parallax": PARALLAX_LAYERS,
		"terrain": {"atlas": "res://assets/world_1_assets/world1_terrain.png", "columns": 9, "tiles": 94,
			"mode": "floor_wall", "lips": "res://assets/world_1_assets/world1_lips.png",
			"cracked": "res://assets/world_1_assets/world1_cracked.png"},
		"embers": true,
	},
	## Arrival room (THE RIFT): painted portal, lava and the factory; cave-stone cliffs.
	"intro": {
		"parallax": [
			{"key": "intro_bg", "file": "res://assets/portal/beginning_no_portal.png", "scroll_factor": 0.15, "depth": -40,
				"screen_scale": 2, "align": "top", "fill_gap": true},
		],
		"terrain": {"atlas": "res://assets/caves/cave_terrain.png", "columns": 8, "tiles": 26, "mode": "solid",
			"top_variants": 4, "fill_variants": 6, "lips": "", "cracked": ""},
		"embers": true,
	},
	## Caves between the rift and the Forge Gate. Second layer: add e.g.
	## {"key": "caves_mid", "file": "res://assets/caves/Caves_mid.png", "scroll_factor": 0.5, "depth": -20, "screen_scale": 2, "align": "top"}.
	"caves": {
		"parallax": [
			{"key": "caves_bg", "file": "res://assets/caves/Caves_background.png", "scroll_factor": 0.15, "depth": -40,
				"screen_scale": 2, "align": "top", "fill_gap": true},
		],
		"terrain": {"atlas": "res://assets/caves/cave_terrain.png", "columns": 8, "tiles": 26, "mode": "solid",
			"top_variants": 4, "fill_variants": 6, "lips": "", "cracked": ""},
		"embers": false,
	},
}


## Theme data by name (unknown name -> DEFAULT_THEME).
static func room_theme(name: String) -> Dictionary:
	return ROOM_THEMES.get(name, ROOM_THEMES[DEFAULT_THEME])

## Placeholder palette for missing background layers (void, rust, gold, blood).
const PARALLAX_PLACEHOLDER := {
	"void": 0x0b090c, "rust": 0x4d2018, "gold": 0xb58f45, "blood": 0x8c1424,
	"width": 320, "height": 180,
}

## Dark metal palette: black, steel, purple, fire (0xRRGGBB, convert with Cfg.col()).
const PALETTE := {
	"void": 0x07060a,
	"black": 0x0b0a10,
	"coal": 0x16141d,
	"iron": 0x26232f,
	"gunmetal": 0x3a3746,
	"steel": 0x6e7383,
	"steelLight": 0xa9afbd,
	"chrome": 0xe3e7ef,
	"purpleDark": 0x2e1446,
	"purple": 0x6b2fa3,
	"purpleLight": 0xa65bd6,
	"fireDark": 0x8a1a12,
	"fire": 0xff5a1f,
	"fireLight": 0xffa53a,
	"gold": 0xffd75a,
	"blood": 0xb3202a,
	"skin": 0xe0a982,
	"skinShade": 0xa8704f,
	"hair": 0x2a1f1a,
}

const WORLD1 := {"name": "FORGE OF STEEL", "bpm": 120.0}

const RHYTHM := {
	## Half-width of the ON-BEAT window in ms (±130 ms).
	"hit_window_ms": 130.0,
	## Beat jump: after a jump pressed ON-BEAT (within hit_window_ms), attacks in the air until
	## landing use this wider half-window (±200 ms), so jump + riff on the beat is forgiving.
	"air_hit_window_ms": 200.0,
	"beats_per_bar": 4,
	## Extra user calibration offset (ms) added to the measured audio output latency.
	"audio_offset_ms": 0.0,
	## Delay before the first beat.
	"lead_in_sec": 0.6,
}

## Hero artwork: 64x64 PNGs drawn at 1/RENDER_SCALE. `body` is the hitbox in world units.
const HERO_ART := {
	"scale": 0.5,
	"body": Vector2(12, 30),
	"run_fps": 13.0,
	## Idle (breathing) animation from assets/hero_idle_annimation/.
	"idle_fps": 6.0,
	## Attack animation (assets/hero_attack_animation/east/) plays once; the attack pose lasts at
	## least as long as it (frames / attack_fps). The jump animation follows vertical speed instead.
	"attack_fps": 30.0,
	## Readability against the dark backdrop (shaders/hero.gdshader): a pale steel 1-pixel rim and a
	## brightness lift. outline_color alpha 0 turns the rim off; brightness 1.0 = the art as drawn.
	"outline_color": Color(0.745, 0.745, 0.843, 0.667),
	"brightness": 1.2,
	## Run / jump / attack art drawn darker than the idle art is lifted to the idle's mean brightness
	## (measured at start-up), at most max_lift times; brighter art is left as it is.
	"match_brightness": true,
	"max_lift": 1.5,
	## true: in the air play the running jump (hero_jumping_annimation/east/, frame picked by the
	## vertical speed); false: the still pose hero_jumping.png.
	"jump_animation": true,
	## Hitbox for the procedural fallback sprite (16x24 frames, drawn at scale 1).
	"fallback_body": Vector2(8, 21),
}

## Camera follow. Horizontal lerp must stay 1 (a lagging camera makes the hero jitter by a pixel).
## hud_bottom: screen units covered by the rhythm bar at the bottom; the camera may scroll that far
## past the bottom of the map, so the lowest floors (pits, vats) stay visible above the bar.
## Comic combat words (tools/make_fx_text.py -> assets/fx_text/<word>.png, 2x art shown at scale
## 0.5). A floating text or banner title whose file exists shows the art instead of the pixel font;
## the file name is the text in lower case with every run of other characters turned into "_"
## ("ON-BEAT!" -> on_beat.png). pop: start scale and overshoot of the pop-in.
const FX_TEXT := {"dir": "res://assets/fx_text/", "scale": 0.5, "pop_from": 0.6, "pop_over": 1.2,
	"pop_sec": 0.08, "settle_sec": 0.08, "life_sec": 0.8, "rise": 18.0}

## Wall signs from the rooms' SIGNS lists (hidden: they cluttered the backdrop; the data stays).
const SHOW_WALL_SIGNS := false

## Arrival portal sequence (room data INTRO := "portal"): assets/portal/portal.png at the hero's
## spawn (art cut out of the Beginning background by tools/make_portal_art.py, drawn at scale 0.5).
## Times in seconds from the start of the room: portal opens, hero steps out (walking left until
## walk_end), portal collapses, control is given back.
const INTRO := {
	"portal_tex": "res://assets/portal/portal.png",
	"scale": 0.5,
	"open_sec": 0.35,
	"hero_at": 0.6,
	"walk_end": 1.0,
	"close_at": 1.5,
	"close_sec": 0.3,
	"done_at": 1.9,
	"walk_dir": -1,
}

## Start in full screen (F11 / Alt+Enter switches at any time).
const START_FULLSCREEN := false
## Full screen fills the whole screen with fractional (uneven) pixel scaling; false = whole-number
## scaling with a black border. The window always uses whole-number scaling.
const FULLSCREEN_FRACTIONAL := true

## Light and post effects (first pass). Every part can be switched off on its own.
const LIGHTING := {
	## Full-screen grade under the HUD (shaders/post_fx.gdshader).
	"post_fx": true,
	"vignette": 0.45,
	"vignette_steps": 5.0,
	"grade": 0.2,
	## Warm full-screen pulse on the beat: off (the picture flickered with the music).
	"beat_pulse": 0.0,
	## Stepped light pools of the torches (Glow.bands), radius in world units.
	"torch_light_radius": 40.0,
	"torch_light_bands": 3,
	"torch_light_alpha": 0.05,
	## Embers rising through the room and from each torch (CPUParticles2D).
	"embers": true,
	"embers_per_screen": 14,
	"torch_embers": 4,
	## A short warm light around the hero on an ON-BEAT riff.
	"hit_light": true,
}

const CAMERA := {"lerp_x": 1.0, "lerp_y": 0.12, "offset_y": 20.0, "hud_bottom": 26.0}

const PLAYER := {
	"max_speed": 150.0,
	"accel_ground": 1400.0,
	"accel_air": 900.0,
	"drag_ground": 1600.0,
	"drag_air": 300.0,
	"jump_velocity": 340.0,
	## Velocity multiplier applied when jump is released early (variable jump height).
	"jump_cut": 0.45,
	"gravity": 950.0,
	"max_fall": 420.0,
	"coyote_sec": 0.09,
	"jump_buffer_sec": 0.11,
	"attack_pose_sec": 0.16,
	## How long the riff key must be held (with Distortion) before the charge is ready.
	"charge_sec": 0.32,
}

const COMBAT := {
	"base_damage": 5,
	"on_beat_multiplier": 3,
	"charged_on_beat_damage": 25,
	"charged_off_beat_damage": 6,
	"wave_speed": 280.0,
	"wave_range_clean": 56.0,
	"wave_range_on_beat": 120.0,
	"wave_range_charged": 160.0,
	"wave_speed_on_beat_mul": 1.25,
	## A wall stops a riff wave only if its top reaches this far above the wave's centre; lower
	## steps (1-tile ledges) let the wave carry over them.
	"wave_step_clearance": 4.0,
	## Anti-mash: an OFF-BEAT attack jams the guitar for this long.
	"off_beat_jam_sec": 0.7,
}

const GAIN := {
	"max": 100.0,
	"per_on_beat": 10.0,
	"per_combo_step": 2.0,
	"max_combo_bonus": 10.0,
	"charged_bonus": 15.0,
	"decay_per_sec": 3.0,
}

## The floor art's top 2 pixels are a dark outline, so feet resting on the collision line look
## like they float. PixelLab characters (hero, knight) are drawn this many art pixels (scale 0.5)
## lower, so their feet stand on the outline.
const GROUND_SINK_PX := 2

const KNIGHT := {
	"hp": 30,
	"step_px": 8.0,
	"chase_step_px": 12.0,
	## The body walks smoothly to where the kicks put it, at this times the faster step per beat.
	"walk_speed_mul": 1.25,
	"aggro_range": 120.0,
	"strike_range": 42.0,
	"strikes_per_windup": 2,
	"stagger_kicks": 4,
	"patrol_tiles": 6,
	"strike_reach": 32.0,
	## Leap at the hero: when it is within leap_range but out of strike_range, the knight covers up
	## to leap_px on one kick (stopping short of the hero), at most once every leap_cooldown_kicks kicks.
	"leap_range": 96.0,
	## 0 = no leaps (they looked like hopping on the beat); 40 brings them back.
	"leap_px": 0.0,
	"leap_cooldown_kicks": 4,
	"leap_hop": 6.0,
	"strike_active_sec": 0.15,
	"gain_reward": 30.0,
	"contact_damage": 10,
	"strike_damage": 25,
}

const CRAWLER := {
	"hp": 10,
	"hop_px": 16.0,
	"aggro_range": 96.0,
	"patrol_tiles": 3,
	"contact_damage": 10,
	"gain_reward": 10.0,
}

const PLAYER_HEALTH := {
	"max": 100,
	"low_ratio": 0.3,
	"respawn_delay_sec": 1.6,
	"respawn_invuln_sec": 1.5,
}

const HURT := {
	"knockback_x": 200.0,
	"knockback_y": 170.0,
	"stun_sec": 0.25,
	"invuln_sec": 0.9,
	"gain_loss": 20.0,
}

## Checkpoints. respawn_enemies: when the hero respawns at a checkpoint after dying, every enemy
## of the room comes back in its starting state (requested for the Godot port; the Phaser
## prototype keeps killed enemies dead — set this to false for that behaviour).
const CHECKPOINT := {"respawn_enemies": true}

const DUMMY_HP := 40
## Hero tint while the guitar is jammed after a miss.
## Jam tint (multiplicative). Light, so the dark hero art stays readable; not used on the jammed pose.
const MISS_TINT := 0xffb0b0


## 0xRRGGBB -> Color (optionally with alpha).
static func col(hex: int, alpha: float = 1.0) -> Color:
	return Color(((hex >> 16) & 0xff) / 255.0, ((hex >> 8) & 0xff) / 255.0, (hex & 0xff) / 255.0, alpha)


## Palette colour by name, e.g. Cfg.pal("fire").
static func pal(name: String, alpha: float = 1.0) -> Color:
	return col(PALETTE[name], alpha)
