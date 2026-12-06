class_name SoundFX
extends Node

## Procedural billiards sound effects & proportional haptic feedback manager (Milestone 5).
## Synthesizes lightweight 16-bit PCM AudioStreamWAV samples at startup so the app ships
## with crisp ceramic clacks, cushion thuds, cue strikes, pocket drops, and victory chimes
## with zero external audio asset dependencies.

const SAMPLE_RATE: int = 22050
const POOL_SIZE: int = 10

const BALL_CLACK_SAMPLES: Array[AudioStreamWAV] = [
	preload("res://assets/audio/clack_1.wav"),
	preload("res://assets/audio/clack_2.wav"),
	preload("res://assets/audio/clack_3.wav"),
	preload("res://assets/audio/clack_4.wav"),
]

static var _sample_cache: Dictionary = {} # String -> AudioStreamWAV

const AMBIENT_BASE_DB: float = -22.0
const HARD_STRIKE_SPEED_MPS: float = 6.5

var muted: bool = false
var volume_linear: float = 1.0
var ambient_enabled: bool = false
var trigger_log: Array[Dictionary] = [] # Audit log for automated verification

var _players: Array[AudioStreamPlayer] = []
var _ambient_player: AudioStreamPlayer = null
var _next_player_idx: int = 0
var _last_clack_variant: int = -1
var _last_rail_variant: int = -1
var _last_pocket_variant: int = -1
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_ensure_samples_built()
	for _i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_ambient_player = AudioStreamPlayer.new()
	add_child(_ambient_player)
	_sync_ambient_player()


func play_cue_strike(speed_mps: float) -> void:
	var intensity: float = clampf(speed_mps / 10.0, 0.15, 1.0)
	var haptic_ms: int = int(roundf(lerpf(8.0, 26.0, intensity)))
	var cue_id: String = "cue_strike_hard" if speed_mps >= HARD_STRIKE_SPEED_MPS else "cue_strike"
	_trigger(cue_id, lerpf(-16.0, -2.0, intensity), lerpf(0.92, 1.12, intensity), haptic_ms)


func play_ball_collision(speed_mps: float) -> void:
	var intensity: float = clampf(speed_mps / 8.0, 0.1, 1.0)
	var haptic_ms: int = int(roundf(lerpf(4.0, 18.0, intensity)))
	var variant_idx: int = _pick_clack_variant()
	var pitch_jitter: float = _rng.randf_range(-0.025, 0.025)
	var pitch_scale: float = clampf(lerpf(0.95, 1.06, intensity) + pitch_jitter, 0.88, 1.14)
	_trigger(
		"ball_clack",
		lerpf(-18.0, 0.0, intensity),
		pitch_scale,
		haptic_ms,
		BALL_CLACK_SAMPLES[variant_idx],
		variant_idx
	)


func _pick_clack_variant() -> int:
	var count: int = BALL_CLACK_SAMPLES.size()
	if count <= 1:
		return 0
	var idx: int = _rng.randi_range(0, count - 1)
	if idx == _last_clack_variant:
		idx = (idx + 1 + _rng.randi_range(0, count - 2)) % count
	_last_clack_variant = idx
	return idx


func play_rail_impact(speed_mps: float, is_pocket_facing: bool = false, is_obstacle: bool = false) -> void:
	var intensity: float = clampf(speed_mps / 8.0, 0.1, 1.0)
	var haptic_ms: int = int(roundf(lerpf(4.0, 14.0, intensity)))
	var jitter: float = _rng.randf_range(-0.03, 0.03)
	if is_obstacle:
		_trigger("obstacle_hit", lerpf(-20.0, -3.5, intensity), clampf(lerpf(0.92, 1.08, intensity) + jitter, 0.85, 1.15), haptic_ms)
	elif is_pocket_facing:
		_trigger("jaw_knock", lerpf(-21.0, -4.0, intensity), clampf(lerpf(0.94, 1.10, intensity) + jitter, 0.86, 1.18), haptic_ms)
	else:
		_last_rail_variant = 1 - _last_rail_variant if _last_rail_variant >= 0 else 0
		var rail_cue: String = "rail_thud_0" if _last_rail_variant == 0 else "rail_thud_1"
		_trigger(rail_cue, lerpf(-22.0, -4.0, intensity), clampf(lerpf(0.88, 1.06, intensity) + jitter, 0.82, 1.12), haptic_ms, null, _last_rail_variant)


func play_pocket_drop() -> void:
	_last_pocket_variant = 1 - _last_pocket_variant if _last_pocket_variant >= 0 else 0
	var cue: String = "pocket_drop_0" if _last_pocket_variant == 0 else "pocket_drop_1"
	var pitch: float = 1.0 + _rng.randf_range(-0.035, 0.035)
	_trigger(cue, -3.0, pitch, 22, null, _last_pocket_variant)


func play_win_chime() -> void:
	_trigger("win_chime", -4.0, 1.0, 35)


func play_upgrade_chime() -> void:
	_trigger("upgrade_chime", -5.0, 1.0, 20)


func play_skill_activate() -> void:
	_trigger("skill_activate", -4.5, 1.0, 18)


func set_volume_linear(val: float) -> void:
	volume_linear = clampf(val, 0.0, 1.0)
	_sync_ambient_player()


func set_muted(val: bool) -> void:
	muted = val
	_sync_ambient_player()


func set_ambient_enabled(enabled: bool) -> void:
	ambient_enabled = enabled
	_sync_ambient_player()


func _sync_ambient_player() -> void:
	if _ambient_player == null:
		return
	var should_play: bool = ambient_enabled and not muted and volume_linear > 0.005 and DisplayServer.get_name() != "headless"
	if not should_play:
		if _ambient_player.playing:
			_ambient_player.stop()
		return
	var pad: AudioStreamWAV = get_sample("ambient_pad")
	if _ambient_player.stream != pad:
		_ambient_player.stream = pad
	_ambient_player.volume_db = AMBIENT_BASE_DB + linear_to_db(maxf(volume_linear, 0.001))
	if not _ambient_player.playing:
		_ambient_player.play()


func _trigger(
	cue_name: String,
	volume_db: float,
	pitch_scale: float,
	haptic_ms: int,
	stream_override: AudioStreamWAV = null,
	variant_idx: int = -1
) -> void:
	_ensure_samples_built()
	var effective_db: float = volume_db + linear_to_db(maxf(volume_linear, 0.001))
	var entry: Dictionary = {
		"cue": cue_name,
		"volume_db": effective_db,
		"pitch_scale": pitch_scale,
		"haptic_ms": haptic_ms,
	}
	if variant_idx >= 0:
		entry["variant"] = variant_idx
	trigger_log.append(entry)
	if trigger_log.size() > 64:
		trigger_log.remove_at(0)

	if muted or volume_linear <= 0.005:
		return

	if DisplayServer.get_name() != "headless":
		if haptic_ms > 0:
			Input.vibrate_handheld(haptic_ms)
		var stream: AudioStreamWAV = stream_override if stream_override != null else _sample_cache.get(cue_name, null)
		if not _players.is_empty() and stream != null:
			var player: AudioStreamPlayer = _players[_next_player_idx]
			_next_player_idx = (_next_player_idx + 1) % _players.size()
			player.stream = stream
			player.volume_db = effective_db
			player.pitch_scale = pitch_scale
			player.play()


static func get_sample(cue_name: String) -> AudioStreamWAV:
	_ensure_samples_built()
	if cue_name == "ambient_pad" and not _sample_cache.has("ambient_pad"):
		_sample_cache["ambient_pad"] = _synth_ambient_pad()
	return _sample_cache.get(cue_name, null)


static func get_ball_clack_samples() -> Array[AudioStreamWAV]:
	return BALL_CLACK_SAMPLES


static func _ensure_samples_built() -> void:
	if not _sample_cache.is_empty():
		return
	_sample_cache["cue_strike"] = _synth_cue_strike()
	_sample_cache["cue_strike_hard"] = _synth_cue_strike_hard()
	_sample_cache["ball_clack"] = BALL_CLACK_SAMPLES[0]
	var rt0: AudioStreamWAV = _synth_rail_thud(125.0, 260.0)
	var rt1: AudioStreamWAV = _synth_rail_thud(114.0, 238.0)
	_sample_cache["rail_thud"] = rt0
	_sample_cache["rail_thud_0"] = rt0
	_sample_cache["rail_thud_1"] = rt1
	_sample_cache["jaw_knock"] = _synth_jaw_knock()
	_sample_cache["obstacle_hit"] = _synth_obstacle_hit()
	var pd0: AudioStreamWAV = _synth_pocket_drop(190.0, 150.0, 0.075)
	var pd1: AudioStreamWAV = _synth_pocket_drop(174.0, 138.0, 0.062)
	_sample_cache["pocket_drop"] = pd0
	_sample_cache["pocket_drop_0"] = pd0
	_sample_cache["pocket_drop_1"] = pd1
	_sample_cache["win_chime"] = _synth_win_chime()
	_sample_cache["upgrade_chime"] = _synth_upgrade_chime()
	_sample_cache["skill_activate"] = _synth_skill_activate()


static func _make_wav(pcm: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm
	return wav


static func _write_i16(buf: PackedByteArray, idx: int, sample: float) -> void:
	var clamped: int = clampi(int(roundf(sample * 32767.0)), -32768, 32767)
	buf[idx * 2] = clamped & 0xFF
	buf[idx * 2 + 1] = (clamped >> 8) & 0xFF


static func _synth_cue_strike() -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * 0.08)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 58.0)
		var body: float = sin(TAU * 220.0 * t) * 0.65 + sin(TAU * 980.0 * t) * 0.35 * exp(-t * 95.0)
		_write_i16(pcm, i, body * env)
	return _make_wav(pcm)


static func _synth_ball_clack() -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * 0.045)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 145.0)
		var s: float = (
			sin(TAU * 2850.0 * t) * 0.55
			+ sin(TAU * 5420.0 * t) * 0.35
			+ sin(TAU * 1350.0 * t) * 0.25
		)
		_write_i16(pcm, i, s * env)
	return _make_wav(pcm)


static func _synth_cue_strike_hard() -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * 0.11)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 42.0)
		var sub: float = sin(TAU * 155.0 * t) * 0.56 * exp(-t * 34.0)
		var body: float = sin(TAU * 255.0 * t) * 0.34 * env
		var crack: float = sin(TAU * 1420.0 * t) * 0.32 * exp(-t * 115.0)
		_write_i16(pcm, i, clampf(sub + body + crack, -0.98, 0.98))
	return _make_wav(pcm)


static func _synth_rail_thud(low_hz: float = 125.0, overtone_hz: float = 260.0) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * 0.09)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 42.0)
		var s: float = sin(TAU * low_hz * t) * 0.8 + sin(TAU * overtone_hz * t) * 0.25 * exp(-t * 80.0)
		_write_i16(pcm, i, s * env)
	return _make_wav(pcm)


static func _synth_jaw_knock() -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * 0.075)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 62.0)
		var s: float = (
			sin(TAU * 235.0 * t) * 0.62
			+ sin(TAU * 580.0 * t) * 0.32 * exp(-t * 95.0)
			+ sin(TAU * 1180.0 * t) * 0.18 * exp(-t * 140.0)
		)
		_write_i16(pcm, i, s * env)
	return _make_wav(pcm)


static func _synth_obstacle_hit() -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * 0.085)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 48.0)
		var s: float = sin(TAU * 310.0 * t) * 0.58 + sin(TAU * 760.0 * t) * 0.28 * exp(-t * 85.0)
		_write_i16(pcm, i, s * env)
	return _make_wav(pcm)


static func _synth_pocket_drop(f1: float = 190.0, f2: float = 150.0, delay2: float = 0.075) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * 0.24)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var tap1: float = sin(TAU * f1 * t) * exp(-t * 36.0) * 0.58
		var t2: float = maxf(0.0, t - delay2)
		var tap2: float = (sin(TAU * f2 * t2) * exp(-t2 * 30.0) * 0.66) if t >= delay2 else 0.0
		var delay3: float = delay2 + 0.058
		var t3: float = maxf(0.0, t - delay3)
		var rattle: float = (sin(TAU * (f2 * 0.86) * t3) * exp(-t3 * 38.0) * 0.28) if t >= delay3 else 0.0
		_write_i16(pcm, i, clampf(tap1 + tap2 + rattle, -0.98, 0.98))
	return _make_wav(pcm)


static func _synth_ambient_pad() -> AudioStreamWAV:
	# Seamless 6.0s warm cosmic lounge harmonic bed (all frequencies complete exact integer cycles).
	var duration_s: float = 6.0
	var count: int = int(SAMPLE_RATE * duration_s)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var lfo_slow: float = 0.72 + 0.28 * sin(TAU * (1.0 / 3.0) * t)
		var lfo_shimmer: float = 0.65 + 0.35 * sin(TAU * 0.5 * t + 1.1)
		var s: float = (
			sin(TAU * 73.5 * t) * 0.34
			+ sin(TAU * 110.0 * t) * 0.24 * lfo_slow
			+ sin(TAU * 165.0 * t) * 0.14 * lfo_shimmer
			+ sin(TAU * 220.0 * t) * 0.08 * lfo_slow * lfo_shimmer
		)
		_write_i16(pcm, i, clampf(s * 0.55, -0.9, 0.9))
	var wav: AudioStreamWAV = _make_wav(pcm)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	return wav


static func _synth_win_chime() -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * 0.42)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var notes: Array[float] = [523.25, 659.25, 783.99] # C5, E5, G5
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var s: float = 0.0
		for n_idx in range(notes.size()):
			var onset: float = float(n_idx) * 0.08
			if t >= onset:
				var nt: float = t - onset
				s += sin(TAU * notes[n_idx] * nt) * exp(-nt * 9.0) * 0.34
		_write_i16(pcm, i, s)
	return _make_wav(pcm)


static func _synth_upgrade_chime() -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * 0.28)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var notes: Array[float] = [587.33, 880.0] # D5 -> A5 crisp fifth
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var s: float = 0.0
		for n_idx in range(notes.size()):
			var onset: float = float(n_idx) * 0.065
			if t >= onset:
				var nt: float = t - onset
				s += (sin(TAU * notes[n_idx] * nt) * 0.36 + sin(TAU * notes[n_idx] * 2.0 * nt) * 0.12) * exp(-nt * 12.0)
		_write_i16(pcm, i, s)
	return _make_wav(pcm)


static func _synth_skill_activate() -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * 0.22)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var freq: float = lerpf(420.0, 960.0, clampf(t / 0.16, 0.0, 1.0))
		var env: float = sin(minf(t / 0.02, 1.0) * PI * 0.5) * exp(-t * 14.0)
		var s: float = (sin(TAU * freq * t) * 0.52 + sin(TAU * freq * 1.5 * t) * 0.22) * env
		_write_i16(pcm, i, s)
	return _make_wav(pcm)
