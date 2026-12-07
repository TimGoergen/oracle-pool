class_name TableVFX
extends Node2D

## Lightweight pooled 2D visual juice overlay (Milestone 11).
## Renders chalk puffs, restrained hard-impact sparks (>= 3.8 m/s), pocket glow pulses,
## and crisp outlined floating shot callouts using CanvasItem _draw() primitives with zero
## runtime shaders or per-frame Node allocations.

const HARD_IMPACT_SPARK_THRESHOLD_MPS: float = 3.8
const MAX_PARTICLES: int = 96
const MAX_PULSES: int = 16
const MAX_CALLOUTS: int = 8

var _particles: Array[Dictionary] = [] # {pos, vel, radius, age, life, color, kind}
var _pulses: Array[Dictionary] = []    # {pos, radius, age, life, color}
var _callouts: Array[Dictionary] = []  # {pos, text, age, life, color}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 20261111


func clear_all() -> void:
	_particles.clear()
	_pulses.clear()
	_callouts.clear()
	queue_redraw()


func get_active_counts() -> Dictionary:
	return {
		"particles": _particles.size(),
		"pulses": _pulses.size(),
		"callouts": _callouts.size(),
	}


func spawn_chalk_puff(pos_px: Vector2, strike_dir: Vector2, chalk_color: Color, power_ratio: float = 0.5) -> void:
	var dir_n: Vector2 = strike_dir.normalized() if strike_dir.length_squared() > 1e-6 else Vector2.UP
	var perp := Vector2(-dir_n.y, dir_n.x)
	var count: int = clampi(int(roundf(lerpf(6.0, 10.0, clampf(power_ratio, 0.0, 1.0)))), 6, 10)
	var tint: Color = chalk_color.lerp(Color(0.92, 0.96, 1.0, 1.0), 0.42)

	for i in range(count):
		var spread: float = _rng.randf_range(-1.05, 1.05)
		var back_speed: float = _rng.randf_range(18.0, 62.0) * lerpf(0.7, 1.25, clampf(power_ratio, 0.0, 1.0))
		var side_speed: float = spread * _rng.randf_range(22.0, 68.0)
		var vel: Vector2 = -dir_n * back_speed + perp * side_speed
		_append_particle({
			"pos": pos_px + perp * _rng.randf_range(-4.0, 4.0),
			"vel": vel,
			"radius": _rng.randf_range(2.4, 5.2),
			"age": 0.0,
			"life": _rng.randf_range(0.24, 0.36),
			"color": tint,
			"kind": "chalk",
		})
	queue_redraw()


## Spawns restrained high-speed impact sparks ONLY when collision speed >= 3.8 m/s
## (hard breaks & forceful shots). Soft/medium touches emit zero sparks.
func spawn_impact_sparks(pos_px: Vector2, speed_mps: float, accent_color: Color = Color(1.0, 0.90, 0.58)) -> bool:
	if speed_mps < HARD_IMPACT_SPARK_THRESHOLD_MPS:
		return false

	var intensity: float = clampf((speed_mps - HARD_IMPACT_SPARK_THRESHOLD_MPS) / 5.5, 0.0, 1.0)
	var count: int = clampi(int(roundf(lerpf(5.0, 8.0, intensity))), 5, 8)
	var spark_col: Color = Color(1.0, 0.96, 0.84, 1.0).lerp(accent_color, 0.32)

	# Brief crisp impact flash mote at exact contact point
	_append_particle({
		"pos": pos_px,
		"vel": Vector2.ZERO,
		"radius": lerpf(7.5, 12.5, intensity),
		"age": 0.0,
		"life": 0.11,
		"color": Color(1.0, 0.98, 0.90, 0.85),
		"kind": "flash",
	})

	for i in range(count):
		var base_ang: float = (TAU * float(i) / float(count)) + _rng.randf_range(-0.28, 0.28)
		var spd: float = _rng.randf_range(85.0, 175.0) * lerpf(0.75, 1.25, intensity)
		_append_particle({
			"pos": pos_px,
			"vel": Vector2(cos(base_ang), sin(base_ang)) * spd,
			"radius": _rng.randf_range(1.6, 2.6),
			"age": 0.0,
			"life": _rng.randf_range(0.15, 0.23),
			"color": spark_col,
			"kind": "spark",
		})
	queue_redraw()
	return true


func spawn_pocket_pulse(pocket_px: Vector2, pocket_r_px: float, color: Color) -> void:
	if _pulses.size() >= MAX_PULSES:
		_pulses.remove_at(0)
	_pulses.append({
		"pos": pocket_px,
		"radius": maxf(18.0, pocket_r_px),
		"age": 0.0,
		"life": 0.40,
		"color": color,
	})
	queue_redraw()


func spawn_callout(pos_px: Vector2, text: String, color: Color, clamp_rect: Rect2 = Rect2()) -> void:
	if text.strip_edges() == "":
		return
	var target: Vector2 = pos_px
	if clamp_rect.size.x > 60.0 and clamp_rect.size.y > 60.0:
		var pad_x: float = minf(135.0, clamp_rect.size.x * 0.28)
		var pad_y: float = minf(68.0, clamp_rect.size.y * 0.14)
		target.x = clampf(target.x, clamp_rect.position.x + pad_x, clamp_rect.end.x - pad_x)
		target.y = clampf(target.y, clamp_rect.position.y + pad_y, clamp_rect.end.y - pad_y)

	# Stack slightly upward if another active callout is very close vertically
	for existing in _callouts:
		var ep: Vector2 = existing["pos"]
		if absf(ep.y - target.y) < 38.0 and absf(ep.x - target.x) < 160.0:
			target.y -= 42.0

	if _callouts.size() >= MAX_CALLOUTS:
		_callouts.remove_at(0)
	_callouts.append({
		"pos": target,
		"text": text,
		"age": 0.0,
		"life": 1.18,
		"color": color,
	})
	queue_redraw()


func step(delta: float) -> void:
	if _particles.is_empty() and _pulses.is_empty() and _callouts.is_empty():
		return

	var i: int = _particles.size() - 1
	while i >= 0:
		var p: Dictionary = _particles[i]
		p["age"] = float(p["age"]) + delta
		if float(p["age"]) >= float(p["life"]):
			_particles.remove_at(i)
		else:
			var vel: Vector2 = p["vel"]
			var drag: float = 0.86 if String(p["kind"]) == "chalk" else 0.90
			var damp: float = pow(drag, delta * 60.0)
			vel *= damp
			p["vel"] = vel
			p["pos"] = (p["pos"] as Vector2) + vel * delta
		i -= 1

	i = _pulses.size() - 1
	while i >= 0:
		var pl: Dictionary = _pulses[i]
		pl["age"] = float(pl["age"]) + delta
		if float(pl["age"]) >= float(pl["life"]):
			_pulses.remove_at(i)
		i -= 1

	i = _callouts.size() - 1
	while i >= 0:
		var c: Dictionary = _callouts[i]
		c["age"] = float(c["age"]) + delta
		if float(c["age"]) >= float(c["life"]):
			_callouts.remove_at(i)
		else:
			var cp: Vector2 = c["pos"]
			cp.y -= 46.0 * delta
			c["pos"] = cp
		i -= 1

	queue_redraw()


func _process(delta: float) -> void:
	step(delta)


func _append_particle(entry: Dictionary) -> void:
	if _particles.size() >= MAX_PARTICLES:
		_particles.remove_at(0)
	_particles.append(entry)


func _draw() -> void:
	# 1. Pocket glow pulses
	for pl in _pulses:
		var t: float = clampf(float(pl["age"]) / maxf(0.001, float(pl["life"])), 0.0, 1.0)
		var ease_out: float = 1.0 - (1.0 - t) * (1.0 - t)
		var pos: Vector2 = pl["pos"]
		var base_r: float = float(pl["radius"])
		var col: Color = pl["color"]

		var fill_a: float = (1.0 - t) * 0.24
		if fill_a > 0.01:
			draw_circle(pos, base_r * lerpf(0.88, 1.18, ease_out), Color(col.r, col.g, col.b, fill_a))

		var ring_r: float = base_r * lerpf(0.95, 1.65, ease_out)
		var ring_a: float = (1.0 - ease_out) * 0.82
		if ring_a > 0.01:
			draw_arc(pos, ring_r, 0.0, TAU, 32, Color(col.r, col.g, col.b, ring_a), lerpf(4.2, 1.4, t), true)

	# 2. Chalk puffs & restrained hard-hit sparks
	for p in _particles:
		var t: float = clampf(float(p["age"]) / maxf(0.001, float(p["life"])), 0.0, 1.0)
		var pos: Vector2 = p["pos"]
		var col: Color = p["color"]
		var kind: String = String(p["kind"])
		var r: float = float(p["radius"])

		if kind == "chalk":
			var a: float = (1.0 - t) * (1.0 - t) * 0.44
			draw_circle(pos, r * lerpf(0.85, 1.75, t), Color(col.r, col.g, col.b, a))
		elif kind == "flash":
			var a: float = (1.0 - t) * 0.72
			draw_circle(pos, r * lerpf(0.65, 1.35, t), Color(col.r, col.g, col.b, a))
		else:
			var vel: Vector2 = p["vel"]
			var dir: Vector2 = vel.normalized() if vel.length_squared() > 1e-4 else Vector2.RIGHT
			var tail_len: float = clampf(vel.length() * 0.065, 4.0, 14.0) * (1.0 - t * 0.65)
			var a: float = (1.0 - t) * 0.90
			draw_line(pos - dir * tail_len, pos, Color(col.r, col.g, col.b, a), maxf(1.4, r * (1.0 - t * 0.4)), true)

	# 3. Floating shot callouts
	if _callouts.is_empty():
		return
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var font_size: int = 34
	for c in _callouts:
		var t: float = clampf(float(c["age"]) / maxf(0.001, float(c["life"])), 0.0, 1.0)
		var fade_in: float = clampf(t / 0.14, 0.0, 1.0)
		var fade_out: float = clampf((1.0 - t) / 0.34, 0.0, 1.0)
		var alpha: float = minf(fade_in, fade_out)
		if alpha <= 0.01:
			continue
		var text: String = String(c["text"])
		var col: Color = c["color"]
		var text_size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
		var draw_pos: Vector2 = (c["pos"] as Vector2) + Vector2(-text_size.x * 0.5, text_size.y * 0.32)
		var outline_col := Color(0.02, 0.03, 0.05, alpha * 0.90)
		draw_string_outline(font, draw_pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 7, outline_col)
		draw_string(font, draw_pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(col.r, col.g, col.b, alpha))
