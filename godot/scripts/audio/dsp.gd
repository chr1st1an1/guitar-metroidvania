class_name Dsp
extends RefCounted
## Offline DSP helpers that recreate the prototype's Web Audio graph sample by sample.
## Everything renders into PackedFloat32Array buffers which GuitarSynth turns into AudioStreamWAV.
## Envelopes follow Web Audio semantics (exponentialRampToValueAtTime / setTargetAtTime), filters
## are the RBJ biquads Web Audio uses (lowpass/highpass Q in dB, bandpass/peaking Q linear).


static func make(sr: int, sec: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(maxi(1, int(sr * sec)))
	return b


## exponentialRampToValueAtTime from v0 at t0 to v1 at t1, holding v1 afterwards.
static func exp_ramp(v0: float, v1: float, t0: float, t1: float, t: float) -> float:
	if t <= t0:
		return v0
	if t >= t1:
		return v1
	return v0 * pow(v1 / v0, (t - t0) / (t1 - t0))


## setTargetAtTime: from v0 towards target starting at t0 with time constant tau.
static func set_target(v0: float, target: float, t0: float, tau: float, t: float) -> float:
	if t <= t0:
		return v0
	return target + (v0 - target) * exp(-(t - t0) / tau)


## Adds src into dst starting at sample offset (scaled by gain).
static func mix_into(dst: PackedFloat32Array, src: PackedFloat32Array, offset: int, gain: float = 1.0) -> void:
	var n := mini(src.size(), dst.size() - offset)
	for i in n:
		dst[offset + i] += src[i] * gain


## White noise burst through a biquad with an exponential decay (the prototype's noiseHit()).
static func noise_hit(sr: int, dur: float, vol: float, type: String, freq: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := make(sr, dur + 0.02)
	for i in b.size():
		b[i] = rng.randf() * 2.0 - 1.0
	biquad(b, sr, type, freq)
	for i in b.size():
		b[i] *= exp_ramp(vol, 0.001, 0.0, dur, float(i) / sr)
	return b


## Oscillator with an exponential pitch sweep f0 -> f1 over sweep_sec and an exponential gain
## envelope g0 -> 0.001 over decay_sec. wave: "sine" | "triangle" | "square" | "sawtooth".
static func osc(sr: int, len_sec: float, wave: String, f0: float, f1: float, sweep_sec: float, g0: float, decay_sec: float) -> PackedFloat32Array:
	var b := make(sr, len_sec)
	var phase := 0.0
	for i in b.size():
		var t := float(i) / sr
		var f := f0 if sweep_sec <= 0.0 else exp_ramp(f0, f1, 0.0, sweep_sec, t)
		var s := 0.0
		match wave:
			"sine":
				s = sin(TAU * phase)
			"triangle":
				s = 1.0 - 4.0 * absf(phase - 0.5)
			"square":
				s = 1.0 if phase < 0.5 else -1.0
			_:
				s = 2.0 * phase - 1.0
		b[i] = s * exp_ramp(g0, 0.001, 0.0, decay_sec, t)
		phase = fmod(phase + f / sr, 1.0)
	return b


## In-place RBJ biquad. type: lowpass | highpass | bandpass | peaking.
## q: Web Audio Q (lowpass/highpass: dB, default 1; bandpass/peaking: linear, default 1).
static func biquad(b: PackedFloat32Array, sr: int, type: String, freq: float, q: float = 1.0, gain_db: float = 0.0) -> void:
	var w0 := TAU * minf(freq, sr * 0.49) / sr
	var cw := cos(w0)
	var sw := sin(w0)
	var b0 := 0.0
	var b1 := 0.0
	var b2 := 0.0
	var a0 := 1.0
	var a1 := 0.0
	var a2 := 0.0
	match type:
		"lowpass":
			var alpha := sw / (2.0 * pow(10.0, q / 20.0))
			b0 = (1.0 - cw) / 2.0; b1 = 1.0 - cw; b2 = (1.0 - cw) / 2.0
			a0 = 1.0 + alpha; a1 = -2.0 * cw; a2 = 1.0 - alpha
		"highpass":
			var alpha := sw / (2.0 * pow(10.0, q / 20.0))
			b0 = (1.0 + cw) / 2.0; b1 = -(1.0 + cw); b2 = (1.0 + cw) / 2.0
			a0 = 1.0 + alpha; a1 = -2.0 * cw; a2 = 1.0 - alpha
		"bandpass":
			var alpha := sw / (2.0 * q)
			b0 = alpha; b1 = 0.0; b2 = -alpha
			a0 = 1.0 + alpha; a1 = -2.0 * cw; a2 = 1.0 - alpha
		"peaking":
			var a := pow(10.0, gain_db / 40.0)
			var alpha := sw / (2.0 * q)
			b0 = 1.0 + alpha * a; b1 = -2.0 * cw; b2 = 1.0 - alpha * a
			a0 = 1.0 + alpha / a; a1 = -2.0 * cw; a2 = 1.0 - alpha / a
	b0 /= a0; b1 /= a0; b2 /= a0; a1 /= a0; a2 /= a0
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	for i in b.size():
		var x0 := b[i]
		var y0 := b0 * x0 + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
		x2 = x1; x1 = x0; y2 = y1; y1 = y0
		b[i] = y0


## WaveShaper with the prototype's curve ((1+k)x)/(1+k|x|), input clamped to [-1, 1].
static func shape(b: PackedFloat32Array, k: float) -> void:
	for i in b.size():
		var x := clampf(b[i], -1.0, 1.0)
		b[i] = ((1.0 + k) * x) / (1.0 + k * absf(x))


## Karplus-Strong plucked string (same algorithm as GuitarSynth.pluck in the prototype).
static func pluck(sr: int, freq: float, dur: float, decay: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := make(sr, dur)
	var period := maxi(2, roundi(sr / freq))
	var ring := PackedFloat32Array()
	ring.resize(period)
	for i in period:
		ring[i] = rng.randf() * 2.0 - 1.0
	var idx := 0
	var prev := 0.0
	for i in out.size():
		var cur := ring[idx]
		ring[idx] = decay * 0.5 * (cur + prev)
		prev = cur
		out[i] = cur
		idx = (idx + 1) % period
	return out


## Plays `src` back with a time-varying detune in cents (AudioBufferSourceNode.detune), linear interp.
## cents_at: Callable(t: float) -> float.
static func resample_detuned(src: PackedFloat32Array, sr: int, cents_at: Callable) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(src.size())
	var pos := 0.0
	var last := src.size() - 1
	for i in out.size():
		if pos >= last:
			break
		var j := int(pos)
		var fr := pos - j
		out[i] = src[j] * (1.0 - fr) + src[j + 1] * fr
		pos += pow(2.0, cents_at.call(float(i) / sr) / 1200.0)
	return out


## Float samples -> 16-bit mono AudioStreamWAV.
static func to_wav(b: PackedFloat32Array, sr: int, loop: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(b.size() * 2)
	for i in b.size():
		bytes.encode_s16(i * 2, clampi(int(b[i] * 32767.0), -32768, 32767))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = sr
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = b.size()
	return w
