class_name GuitarSynth
extends Node
## All game audio, synthesised in code (no sample files) — the Godot port of src/audio/GuitarSynth.ts.
##
## Web Audio has no Godot equivalent, so every sound of the prototype is rendered offline with the
## same recipe (oscillators, Karplus-Strong strings, RBJ filters, waveshaper, envelopes — see Dsp)
## into an AudioStreamWAV and played through a pool of AudioStreamPlayers on three buses
## (Drums / Guitar / Sfx -> Master with a compressor, same gains as the prototype).
## Rendered sounds are cached; the guitar cache is pre-warmed on a worker thread.

const SR_DRUMS := 44100
const SR := 22050
## E-minor pentatonic around the low register (Hz) — used for riff notes.
const RIFF_NOTES := [82.41, 98.0, 110.0, 123.47, 146.83, 164.81]
const DIST_AMOUNT := 60.0
const POOL_SIZE := 16

var _cache := {}
var _mutex := Mutex.new()
var _players: Array[AudioStreamPlayer] = []
var _next_player := 0
var _rng := RandomNumberGenerator.new()
var _warm_task := -1


func _ready() -> void:
	_setup_buses()
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_warm_task = WorkerThreadPool.add_task(_prewarm, false, "GuitarSynth prewarm")


func _exit_tree() -> void:
	if _warm_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_warm_task)


## Master 0.8 + compressor (threshold -14 dB, ratio 4, attack 3 ms, release 150 ms);
## Drums 0.7, Guitar 0.55, Sfx 0.6 — the prototype's gain nodes.
func _setup_buses() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(0.8))
	if AudioServer.get_bus_effect_count(0) == 0:
		var comp := AudioEffectCompressor.new()
		comp.threshold = -14.0
		comp.ratio = 4.0
		comp.attack_us = 3000.0
		comp.release_ms = 150.0
		AudioServer.add_bus_effect(0, comp)
	for bus in [["Drums", 0.7], ["Guitar", 0.55], ["Sfx", 0.6]]:
		if AudioServer.get_bus_index(bus[0]) == -1:
			var i := AudioServer.bus_count
			AudioServer.add_bus(i)
			AudioServer.set_bus_name(i, bus[0])
			AudioServer.set_bus_send(i, "Master")
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus[0]), linear_to_db(bus[1]))


func _play(stream: AudioStream, bus: String) -> void:
	var p := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	p.stream = stream
	p.bus = bus
	p.play()


func _cached(key: String, render: Callable) -> AudioStreamWAV:
	_mutex.lock()
	var hit: AudioStreamWAV = _cache.get(key)
	_mutex.unlock()
	if hit:
		return hit
	var w: AudioStreamWAV = render.call()
	_mutex.lock()
	_cache[key] = w
	_mutex.unlock()
	return w


func _prewarm() -> void:
	for f in RIFF_NOTES:
		_clean_wav(f)
		_distorted_wav(f, false)
		_muted_wav(f)
		_fizzle_wav(f)
	for f in [82.41, 123.47, 164.81, 246.94]:
		_distorted_wav(f, false)
	_distorted_wav(246.94, true)
	for f in RIFF_NOTES:
		_distorted_wav(f, true)


# ------------------------------------------------------------------ drums

## Renders `bars` bars of the drum pattern as one seamless loop. Step 0 of every 4th bar gets a
## crash instead of the hi-hat, exactly like the prototype's scheduler.
func render_drum_loop(bpm: float, bars: int = 4) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	var step_sec := 60.0 / bpm / DrumPattern.STEPS_PER_BEAT
	var steps := bars * DrumPattern.PATTERN.size()
	var loop := Dsp.make(SR_DRUMS, steps * step_sec)
	var kick := _kick(rng)
	var snare := _snare(rng)
	var hat := Dsp.noise_hit(SR_DRUMS, 0.045, 0.22, "highpass", 7500.0, rng)
	var crash := Dsp.noise_hit(SR_DRUMS, 1.2, 0.35, "highpass", 5000.0, rng)
	for step in steps:
		var s: Dictionary = DrumPattern.step_at(step)
		var at := int(round(step * step_sec * SR_DRUMS))
		var bar := step / DrumPattern.PATTERN.size()
		if step % DrumPattern.PATTERN.size() == 0 and bar % 4 == 0:
			_mix_wrapped(loop, crash, at)
		elif s.has("hat"):
			_mix_wrapped(loop, hat, at, s.hat)
		if s.get("kick", false):
			_mix_wrapped(loop, kick, at)
		if s.get("snare", false):
			_mix_wrapped(loop, snare, at)
	return Dsp.to_wav(loop, SR_DRUMS, true)


## Tails that run past the loop end wrap to its start (the crash rings into bar 1 of the next loop).
func _mix_wrapped(dst: PackedFloat32Array, src: PackedFloat32Array, at: int, gain: float = 1.0) -> void:
	var n := dst.size()
	for i in src.size():
		dst[(at + i) % n] += src[i] * gain


func _kick(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := Dsp.osc(SR_DRUMS, 0.35, "sine", 160.0, 42.0, 0.12, 1.0, 0.32)
	# Beater click
	Dsp.mix_into(b, Dsp.noise_hit(SR_DRUMS, 0.012, 0.35, "highpass", 2500.0, rng), 0)
	return b


func _snare(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := Dsp.noise_hit(SR_DRUMS, 0.2, 0.7, "highpass", 1200.0, rng)
	Dsp.mix_into(b, Dsp.noise_hit(SR_DRUMS, 0.12, 0.4, "bandpass", 3500.0, rng), 0)
	Dsp.mix_into(b, Dsp.osc(SR_DRUMS, 0.14, "triangle", 220.0, 160.0, 0.08, 0.55, 0.12), 0)
	return b


# ------------------------------------------------------------------ guitar

## Picks a riff note: walks the pentatonic scale with the combo count.
func note_for(step: int) -> float:
	var n := RIFF_NOTES.size()
	return RIFF_NOTES[((step % n) + n) % n]


## Off-beat: clean, thin single note.
func play_clean(freq: float) -> void:
	_play(_clean_wav(freq), "Guitar")


## On-beat: distorted power chord (root + fifth + octave); heavy = charged attack.
func play_distorted(freq: float, heavy: bool = false) -> void:
	_play(_distorted_wav(freq, heavy), "Guitar")


## Missed the beat: a palm-muted, out-of-tune "chk".
func play_muted(freq: float) -> void:
	_play(_muted_wav(freq), "Guitar")


## Press while the guitar is still jammed / cooling down: a dry dead click.
func play_dead_click() -> void:
	_play(_cached("dead", _render_dead_click), "Sfx")


## Charged attack released off-beat: a choked, fizzling chord.
func play_fizzle(freq: float) -> void:
	_play(_fizzle_wav(freq), "Guitar")


func _clean_wav(freq: float) -> AudioStreamWAV:
	return _cached("clean|%.2f" % freq, _render_clean.bind(freq))


func _distorted_wav(freq: float, heavy: bool) -> AudioStreamWAV:
	return _cached("dist|%.2f|%s" % [freq, heavy], _render_distorted.bind(freq, heavy))


func _muted_wav(freq: float) -> AudioStreamWAV:
	return _cached("muted|%.2f" % freq, _render_muted.bind(freq))


func _fizzle_wav(freq: float) -> AudioStreamWAV:
	return _cached("fizzle|%.2f" % freq, _render_fizzle.bind(freq))


func _render_clean(freq: float) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	var b := Dsp.pluck(SR, freq * 2.0, 0.6, 0.996, rng)
	Dsp.biquad(b, SR, "lowpass", 3200.0)
	for i in b.size():
		b[i] *= Dsp.exp_ramp(0.7, 0.001, 0.0, 0.55, float(i) / SR)
	return Dsp.to_wav(b, SR)


func _render_distorted(freq: float, heavy: bool) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	var dur := 1.4 if heavy else 0.6
	var voices := [freq / 2.0, freq, freq * 1.5, freq * 2.0] if heavy else [freq, freq * 1.5, freq * 2.0]
	var pre := 3.2 if heavy else 2.4
	var sum := Dsp.make(SR, dur)
	for v in voices:
		var s := Dsp.pluck(SR, v, dur, 0.998, rng)
		var detune := (rng.randf() - 0.5) * 12.0
		# heavy: dive-bomb tail (detune -> -200 cents)
		var cents := _dive_cents.bind(detune, -200.0 if heavy else detune, dur * 0.6)
		Dsp.mix_into(sum, Dsp.resample_detuned(s, SR, cents), 0, pre)
	Dsp.shape(sum, DIST_AMOUNT)
	Dsp.biquad(sum, SR, "highpass", 90.0)
	Dsp.biquad(sum, SR, "peaking", 750.0, 0.9, -6.0) # scooped mids
	Dsp.biquad(sum, SR, "lowpass", 4200.0 if heavy else 3600.0, 0.8)
	var g0 := 0.42 if heavy else 0.32
	for i in sum.size():
		sum[i] *= Dsp.set_target(g0, 0.0001, dur * 0.7, dur * 0.2, float(i) / SR)
	return Dsp.to_wav(sum, SR)


func _dive_cents(t: float, start_cents: float, target_cents: float, at: float) -> float:
	return Dsp.set_target(start_cents, target_cents, at, 0.25, t)


func _render_muted(freq: float) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	var b := Dsp.make(SR, 0.2)
	for f in [freq * 2.0, freq * 2.0 * 1.0595]:
		Dsp.mix_into(b, Dsp.pluck(SR, f, 0.2, 0.9, rng), 0)
	Dsp.biquad(b, SR, "lowpass", 700.0, 3.0)
	for i in b.size():
		b[i] *= Dsp.exp_ramp(0.9, 0.001, 0.0, 0.12, float(i) / SR)
	Dsp.mix_into(b, Dsp.noise_hit(SR, 0.04, 0.25, "bandpass", 2200.0, rng), 0)
	return Dsp.to_wav(b, SR)


func _render_fizzle(freq: float) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	var b := Dsp.pluck(SR, freq, 0.3, 0.99, rng)
	Dsp.shape(b, DIST_AMOUNT)
	Dsp.biquad(b, SR, "bandpass", 1400.0)
	for i in b.size():
		b[i] *= Dsp.exp_ramp(0.18, 0.001, 0.0, 0.25, float(i) / SR)
	return Dsp.to_wav(b, SR)


func _render_dead_click() -> AudioStreamWAV:
	return Dsp.to_wav(Dsp.noise_hit(SR, 0.025, 0.12, "bandpass", 1500.0, _rng), SR)


# ------------------------------------------------------------------ sfx

## Pedal pickup: rising distorted arpeggio (110 ms apart, the last one heavy).
func play_pickup() -> void:
	var notes := [82.41, 123.47, 164.81, 246.94]
	play_distorted(notes[0], false)
	for i in range(1, notes.size()):
		get_tree().create_timer(i * 0.11).timeout.connect(play_distorted.bind(notes[i], i == notes.size() - 1))


## Cracked wall smashed: low boom + rubble noise.
func play_shatter() -> void:
	_play(_cached("shatter", _render_shatter), "Sfx")


## Wave bounced off something it cannot break.
func play_clink() -> void:
	_play(_cached("clink", _render_clink), "Sfx")


## Riff bouncing off armour: inharmonic metallic clang.
func play_clank() -> void:
	_play(_cached("clank", _render_clank), "Sfx")


## Player got hit: a bent, choked string + thump.
func play_hurt() -> void:
	_play(_cached("hurt", _render_hurt), "Sfx")


func play_thud() -> void:
	_play(_cached("thud", _render_thud), "Sfx")


func _render_shatter() -> AudioStreamWAV:
	var b := Dsp.make(SR, 0.95)
	Dsp.mix_into(b, Dsp.noise_hit(SR, 0.9, 0.9, "lowpass", 900.0, _rng), 0)
	Dsp.mix_into(b, Dsp.noise_hit(SR, 0.5, 0.5, "bandpass", 2200.0, _rng), int(0.05 * SR))
	Dsp.mix_into(b, Dsp.osc(SR, 0.75, "sine", 90.0, 28.0, 0.6, 1.0, 0.7), 0)
	return Dsp.to_wav(b, SR)


func _render_clink() -> AudioStreamWAV:
	return Dsp.to_wav(Dsp.osc(SR, 0.1, "square", 1800.0, 900.0, 0.06, 0.12, 0.09), SR)


func _render_clank() -> AudioStreamWAV:
	var b := Dsp.make(SR, 0.2)
	for fv in [[523.0, 0.14], [841.0, 0.1], [1307.0, 0.07]]:
		Dsp.mix_into(b, Dsp.osc(SR, 0.2, "square", fv[0], fv[0], 0.0, fv[1], 0.18), 0)
	Dsp.mix_into(b, Dsp.noise_hit(SR, 0.05, 0.3, "highpass", 4000.0, _rng), 0)
	return Dsp.to_wav(b, SR)


func _render_hurt() -> AudioStreamWAV:
	var b := Dsp.osc(SR, 0.3, "sawtooth", 330.0, 80.0, 0.25, 0.25, 0.28)
	Dsp.mix_into(b, Dsp.noise_hit(SR, 0.12, 0.5, "lowpass", 700.0, _rng), 0)
	return Dsp.to_wav(b, SR)


func _render_thud() -> AudioStreamWAV:
	return Dsp.to_wav(Dsp.noise_hit(SR, 0.08, 0.35, "lowpass", 500.0, _rng), SR)
