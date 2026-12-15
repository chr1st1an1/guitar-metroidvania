extends Node
## RhythmManager (Autoload) — the musical clock and hit judge. Port of src/core/RhythmEngine.ts
## plus the clock half of GuitarSynth.ts.
##
## One source of time: the drum loop's playback position on the AudioServer.
##   clock = loops * loop_len + get_playback_position() + AudioServer.get_time_since_last_mix()
##           - AudioServer.get_output_latency() - user offset
## i.e. "what the player is hearing right now". Beat n is heard at clock == beat_time(n), so the
## ON-BEAT window (RHYTHM.hit_window_ms, ±130 ms) is judged against the audio, never against the
## frame delta. Scenes only *read* this state.

signal drums_started

var bpm: float = Cfg.WORLD1.bpm
var hit_window_ms: float = Cfg.RHYTHM.hit_window_ms
var beats_per_bar: int = Cfg.RHYTHM.beats_per_bar
var user_offset_ms: float = Cfg.RHYTHM.audio_offset_ms

var synth: GuitarSynth

## Beat 0 is at clock 0 (the start of the drum loop); before the loop plays the clock is negative.
var running := false

const NO_BEAT := -2147483648
var _consumed_beat := NO_BEAT
var _last_polled_beat := NO_BEAT

var _drums: AudioStreamPlayer
var _loop_len := 0.0
var _latency := 0.0
var _play_at_usec := -1
var _loops := 0
var _last_raw := 0.0
var _last_clock := -INF


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	synth = GuitarSynth.new()
	synth.name = "GuitarSynth"
	add_child(synth)
	_drums = AudioStreamPlayer.new()
	_drums.name = "DrumLoop"
	_drums.bus = "Drums"
	add_child(_drums)
	_drums.stream = synth.render_drum_loop(bpm)
	_loop_len = (_drums.stream as AudioStreamWAV).get_length()


func _process(_dt: float) -> void:
	if _play_at_usec >= 0 and not _drums.playing and Time.get_ticks_usec() >= _play_at_usec:
		_drums.play()
		drums_started.emit()


## Seconds per beat.
func beat_duration() -> float:
	return 60.0 / bpm


## Hit window as a fraction of one beat (for drawing).
func hit_window_beats() -> float:
	return hit_window_ms / 1000.0 / beat_duration()


## Starts the drums and the beat grid so that beat 0 is heard `delay_sec` from now.
func start(delay_sec: float = Cfg.RHYTHM.lead_in_sec) -> void:
	_drums.stop()
	_latency = AudioServer.get_output_latency()
	_play_at_usec = Time.get_ticks_usec() + int(delay_sec * 1_000_000.0)
	_loops = 0
	_last_raw = 0.0
	_last_clock = -INF
	running = true
	_consumed_beat = NO_BEAT
	var p := beat_position()
	_last_polled_beat = floori(p) if is_finite(p) else NO_BEAT


func stop() -> void:
	running = false
	_play_at_usec = -1
	_drums.stop()


## Audio clock in seconds (monotonic): what the player is hearing right now.
func now() -> float:
	var t: float
	var offset := _latency + user_offset_ms / 1000.0
	if _drums.playing:
		var raw := _drums.get_playback_position() + AudioServer.get_time_since_last_mix()
		if raw < _last_raw - _loop_len * 0.5:
			_loops += 1
		_last_raw = raw
		t = _loops * _loop_len + raw - offset
	elif _play_at_usec >= 0:
		# Lead-in: count up towards the moment the loop starts (negative clock).
		t = (Time.get_ticks_usec() - _play_at_usec) / 1_000_000.0 - offset
	else:
		t = Time.get_ticks_usec() / 1_000_000.0
	t = maxf(t, _last_clock)
	_last_clock = t
	return t


## Absolute clock time of beat `index`.
func beat_time(index: int) -> float:
	return index * beat_duration()


## Fractional beat count since beat 0 (negative during the lead-in, -INF when stopped).
func beat_position(time: float = NAN) -> float:
	if not running:
		return -INF
	if is_nan(time):
		time = now()
	return time / beat_duration()


func current_beat(time: float = NAN) -> int:
	var p := beat_position(time)
	return floori(p) if is_finite(p) else NO_BEAT


## 0..1 progress through the current beat.
func phase(time: float = NAN) -> float:
	var p := beat_position(time)
	if not is_finite(p):
		return 0.0
	return p - floorf(p)


func is_downbeat(beat_index: int) -> bool:
	return posmod(beat_index, beats_per_bar) == 0


## Closest beat to `time` and the signed distance to it in seconds.
func nearest_beat(time: float) -> Dictionary:
	var index := roundi(beat_position(time))
	return {"index": index, "offset_sec": time - beat_time(index)}


## Judges an action at `time`. Each beat grants only one ON-BEAT, so mashing cannot farm the window.
## Returns {judgement: "ON_BEAT"|"OFF_BEAT", beat_index, offset_ms, time}. window_ms > 0 overrides
## hit_window_ms for this call (e.g. the wider window after an on-beat jump).
func judge(time: float = NAN, window_ms: float = -1.0) -> Dictionary:
	if is_nan(time):
		time = now()
	if not running:
		return {"judgement": "OFF_BEAT", "beat_index": 0, "offset_ms": 0.0, "time": time}
	var nb := nearest_beat(time)
	var offset_ms: float = nb.offset_sec * 1000.0
	var judgement := "OFF_BEAT"
	var window := window_ms if window_ms > 0.0 else hit_window_ms
	if absf(offset_ms) <= window and nb.index != _consumed_beat and nb.index >= 0:
		judgement = "ON_BEAT"
		_consumed_beat = nb.index
	return {"judgement": judgement, "beat_index": nb.index, "offset_ms": offset_ms, "time": time}


## Beats crossed since the previous poll (call once per frame).
func poll_beats() -> Array[int]:
	var out: Array[int] = []
	if not running:
		return out
	var cur := current_beat()
	if _last_polled_beat == NO_BEAT:
		_last_polled_beat = cur
	if cur > _last_polled_beat:
		for b in range(maxi(_last_polled_beat + 1, cur - 8), cur + 1):
			if b >= 0:
				out.append(b)
		_last_polled_beat = cur
	return out


## Independent poller for a subdivision of the beat (e.g. 2 = eighth notes).
func create_step_poller(steps_per_beat: int) -> StepPoller:
	return StepPoller.new(self, steps_per_beat)


class StepPoller:
	extends RefCounted
	var _rm: Node
	var _spb: int
	const NONE := -2147483648
	var _last := NONE

	func _init(rm: Node, spb: int) -> void:
		_rm = rm
		_spb = spb
		var p: float = rm.beat_position()
		if is_finite(p):
			_last = floori(p * spb)

	## Step indices crossed since the previous call.
	func poll() -> Array[int]:
		var out: Array[int] = []
		if not _rm.running:
			return out
		var cur := floori(_rm.beat_position() * _spb)
		if _last == NONE:
			_last = cur
		if cur > _last:
			for s in range(maxi(_last + 1, cur - 8), cur + 1):
				if s >= 0:
					out.append(s)
			_last = cur
		return out
