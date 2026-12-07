class_name TableVFX
extends Node2D

## Lightweight pooled 2D visual juice & elemental cosmetic VFX overlay (Milestones 11–12).
## Renders:
## - Chalk puffs, restrained hard-impact sparks (>= 3.8 m/s), pocket glow pulses & floating callouts
## - Pooled ball-travel trails rendered directly on the felt bed (via draw_trails_on)
## - Decoupled Elemental Ball Contact FX (electric, flames, smoke, vapor, sparks) that ignite
##   the cue ball on strike and visually transfer onto every contacted object ball during the shot.
## Uses pure CanvasItem _draw() primitives with zero runtime shaders or per-frame Node allocations.

const HARD_IMPACT_SPARK_THRESHOLD_MPS: float = 3.8
const MAX_PARTICLES: int = 180
const MAX_PULSES: int = 16
const MAX_CALLOUTS: int = 8
const MAX_TRAIL_POINTS_PER_BALL: int = 24
const TRAIL_MIN_POINT_DIST_PX: float = 6.0

var _particles: Array[Dictionary] = [] # {pos, vel, radius, age, life, color, secondary, kind}
var _pulses: Array[Dictionary] = []    # {pos, radius, age, life, color}
var _callouts: Array[Dictionary] = []  # {pos, text, age, life, color}
var _trails: Dictionary = {}           # int ball_id -> Array[Dictionary]
var _charged_balls: Dictionary = {}    # int ball_id -> Dictionary
var _transfer_arcs: Array[Dictionary] = [] # {p0, p1, age, life, primary, secondary}
var _anim_time: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 20261111


func clear_all() -> void:
	_particles.clear()
	_pulses.clear()
	_callouts.clear()
	_trails.clear()
	_charged_balls.clear()
	_transfer_arcs.clear()
	queue_redraw()


func begin_settle_ball_fx() -> void:
	for bid in _charged_balls.keys():
		var cb: Dictionary = _charged_balls[bid] as Dictionary
		cb["settling"] = true


func has_active_trails() -> bool:
	return not _trails.is_empty()


func get_active_counts() -> Dictionary:
	var trail_pts: int = 0
	for bid in _trails.keys():
		trail_pts += (_trails[bid] as Array).size()
	return {
		"particles": _particles.size(),
		"pulses": _pulses.size(),
		"callouts": _callouts.size(),
		"trails": trail_pts,
		"charged_balls": _charged_balls.size(),
	}


func get_charged_ball_ids() -> Array[int]:
	var ids: Array[int] = []
	for k in _charged_balls.keys():
		ids.append(int(k))
	return ids


## Records a luminous trail sample for a rolling ball (rendered on the felt bed via draw_trails_on).
func record_ball_trail(
	ball_id: int,
	pos_px: Vector2,
	speed_mps: float,
	primary_col: Color,
	secondary_col: Color,
	trail_style: String,
	ball_r_px: float
) -> void:
	if speed_mps < 0.22:
		return
	var pts: Array = _trails.get(ball_id, []) as Array
	if not pts.is_empty():
		var last_pos: Vector2 = (pts[pts.size() - 1] as Dictionary)["pos"]
		if last_pos.distance_squared_to(pos_px) < TRAIL_MIN_POINT_DIST_PX * TRAIL_MIN_POINT_DIST_PX:
			return
	if pts.size() >= MAX_TRAIL_POINTS_PER_BALL:
		pts.remove_at(0)
	var life: float = 0.86 if trail_style == "aurora_drift" else 0.72
	pts.append({
		"pos": pos_px,
		"age": 0.0,
		"life": life,
		"primary": primary_col,
		"secondary": secondary_col,
		"style": trail_style,
		"radius": ball_r_px,
	})
	_trails[ball_id] = pts


## Draws all active ball-travel trails onto `canvas` (called from Table._draw() beneath the balls).
func draw_trails_on(canvas: CanvasItem) -> void:
	if _trails.is_empty():
		return
	for bid in _trails.keys():
		var pts: Array = _trails[bid] as Array
		if pts.size() < 2:
			continue
		for i in range(1, pts.size()):
			var a: Dictionary = pts[i - 1] as Dictionary
			var b: Dictionary = pts[i] as Dictionary
			var p0: Vector2 = a["pos"]
			var p1: Vector2 = b["pos"]
			if p0.distance_squared_to(p1) > 12000.0:
				continue # Ignore discontinuity after a respot
			var life_b: float = maxf(0.001, float(b["life"]))
			var fade: float = clampf(1.0 - float(b["age"]) / life_b, 0.0, 1.0)
			var tail_frac: float = float(i) / float(pts.size() - 1)
			var strength: float = fade * fade * lerpf(0.18, 1.0, tail_frac)
			if strength <= 0.02:
				continue
			var prim: Color = b["primary"]
			var sec: Color = b["secondary"]
			var col: Color = sec.lerp(prim, tail_frac)
			var br: float = float(b["radius"])
			var style: String = String(b["style"])

			if style == "aurora_drift":
				var outer_w: float = maxf(2.8, br * lerpf(0.36, 1.24, tail_frac) * fade)
				var core_w: float = maxf(1.4, br * lerpf(0.14, 0.44, tail_frac) * fade)
				canvas.draw_line(p0, p1, Color(col.r, col.g, col.b, strength * 0.34), outer_w, true)
				canvas.draw_line(p0, p1, Color(sec.r, sec.g, sec.b, strength * 0.62), core_w, true)
				if (i % 3) == 0:
					var mote_r: float = maxf(1.5, 2.9 * strength)
					canvas.draw_circle(p1, mote_r, Color(0.95, 1.0, 1.0, strength * 0.78))
			else:
				var outer_w: float = maxf(2.8, br * lerpf(0.32, 1.08, tail_frac) * fade)
				var core_w: float = maxf(1.6, br * lerpf(0.16, 0.40, tail_frac) * fade)
				canvas.draw_line(p0, p1, Color(col.r, col.g, col.b, strength * 0.44), outer_w, true)
				canvas.draw_line(p0, p1, Color(col.r, col.g, col.b, strength * 0.92), core_w, true)
				canvas.draw_line(p0, p1, Color(1.0, 1.0, 1.0, strength * 0.50), maxf(1.1, core_w * 0.44), true)


## Ignites a ball with a decoupled elemental visual effect (cue strike or contact transfer).
func charge_ball(
	ball_id: int,
	pos_px: Vector2,
	radius_px: float,
	vfx_type: String,
	primary: Color,
	secondary: Color,
	intensity: float = 1.0
) -> void:
	if vfx_type == "":
		return
	var clamped_i: float = clampf(intensity, 0.25, 1.0)
	_charged_balls[ball_id] = {
		"vfx_type": vfx_type,
		"primary": primary,
		"secondary": secondary,
		"pos": pos_px,
		"vel_dir": Vector2.UP,
		"speed_mps": 1.2,
		"radius": maxf(10.0, radius_px),
		"intensity": clamped_i,
		"emit_accum": 0.0,
		"settling": false,
	}
	_spawn_elemental_burst(pos_px, radius_px, vfx_type, primary, secondary, clamped_i)
	queue_redraw()


## Transfers an active elemental visual effect from a charged ball onto any contacted ball.
func transfer_ball_fx(
	ball_a: int,
	ball_b: int,
	contact_px: Vector2,
	radius_px: float,
	speed_mps: float
) -> bool:
	var has_a: bool = _charged_balls.has(ball_a)
	var has_b: bool = _charged_balls.has(ball_b)
	if not has_a and not has_b:
		return false

	var src: Dictionary = (_charged_balls[ball_a] if has_a else _charged_balls[ball_b]) as Dictionary
	var vfx_type: String = String(src["vfx_type"])
	var primary: Color = src["primary"]
	var secondary: Color = src["secondary"]
	var xfer_i: float = clampf(0.76 + speed_mps * 0.04, 0.78, 1.0)

	var transferred: bool = false
	if has_a and not has_b:
		charge_ball(ball_b, contact_px, radius_px, vfx_type, primary, secondary, xfer_i)
		transferred = true
	elif has_b and not has_a:
		charge_ball(ball_a, contact_px, radius_px, vfx_type, primary, secondary, xfer_i)
		transferred = true
	else:
		# Both already charged: refresh burst at impact point
		_spawn_elemental_burst(contact_px, radius_px, vfx_type, primary, secondary, xfer_i * 0.85)
		transferred = true

	if vfx_type == "electric" and _charged_balls.has(ball_a) and _charged_balls.has(ball_b):
		var pa: Vector2 = (_charged_balls[ball_a] as Dictionary)["pos"]
		var pb: Vector2 = (_charged_balls[ball_b] as Dictionary)["pos"]
		if _transfer_arcs.size() >= 12:
			_transfer_arcs.remove_at(0)
		_transfer_arcs.append({
			"p0": pa,
			"p1": pb,
			"age": 0.0,
			"life": 0.22,
			"primary": primary,
			"secondary": secondary,
		})
	queue_redraw()
	return transferred


## Keeps charged balls synced with their moving visual positions and removes pocketed balls cleanly.
func update_charged_ball(
	ball_id: int,
	pos_px: Vector2,
	speed_mps: float,
	vel_dir: Vector2,
	radius_px: float,
	is_pocketed: bool
) -> void:
	if not _charged_balls.has(ball_id):
		return
	var cb: Dictionary = _charged_balls[ball_id] as Dictionary
	if is_pocketed:
		_spawn_elemental_burst(
			pos_px,
			radius_px,
			String(cb["vfx_type"]),
			cb["primary"],
			cb["secondary"],
			0.70
		)
		_charged_balls.erase(ball_id)
		return
	cb["pos"] = pos_px
	cb["speed_mps"] = speed_mps
	if vel_dir.length_squared() > 1e-4:
		cb["vel_dir"] = vel_dir.normalized()
	cb["radius"] = maxf(10.0, radius_px)
	if speed_mps < 0.08:
		cb["settling"] = true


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
			"secondary": Color.WHITE,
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

	_append_particle({
		"pos": pos_px,
		"vel": Vector2.ZERO,
		"radius": lerpf(7.5, 12.5, intensity),
		"age": 0.0,
		"life": 0.11,
		"color": Color(1.0, 0.98, 0.90, 0.85),
		"secondary": Color.WHITE,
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
			"secondary": Color.WHITE,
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
	if (
		_particles.is_empty()
		and _pulses.is_empty()
		and _callouts.is_empty()
		and _trails.is_empty()
		and _charged_balls.is_empty()
		and _transfer_arcs.is_empty()
	):
		return

	_anim_time += delta

	# 1. Age and prune ball-travel trail segments
	var dead_trails: Array[int] = []
	for bid in _trails.keys():
		var pts: Array = _trails[bid] as Array
		var ti: int = pts.size() - 1
		while ti >= 0:
			var pt: Dictionary = pts[ti] as Dictionary
			pt["age"] = float(pt["age"]) + delta
			if float(pt["age"]) >= float(pt["life"]):
				pts.remove_at(ti)
			ti -= 1
		if pts.is_empty():
			dead_trails.append(int(bid))
	for dbid in dead_trails:
		_trails.erase(dbid)

	# 2. Emit continuous elemental wake particles & smoothly fade settling charged balls
	var dead_charged: Array[int] = []
	for bid in _charged_balls.keys():
		var cb: Dictionary = _charged_balls[bid] as Dictionary
		var settling: bool = bool(cb.get("settling", false))
		var cur_i: float = float(cb["intensity"])
		if settling:
			cur_i -= delta * 2.1
		else:
			var spd: float = float(cb.get("speed_mps", 0.0))
			if spd < 0.12:
				cur_i -= delta * 1.4
		if cur_i <= 0.02:
			dead_charged.append(int(bid))
			continue
		cb["intensity"] = cur_i
		_emit_charged_ball_particles(cb, delta)
	for cbid in dead_charged:
		_charged_balls.erase(cbid)

	# 3. Age transfer arcs
	var ai: int = _transfer_arcs.size() - 1
	while ai >= 0:
		var arc: Dictionary = _transfer_arcs[ai]
		arc["age"] = float(arc["age"]) + delta
		if float(arc["age"]) >= float(arc["life"]):
			_transfer_arcs.remove_at(ai)
		ai -= 1

	# 4. Age particles
	var i: int = _particles.size() - 1
	while i >= 0:
		var p: Dictionary = _particles[i]
		p["age"] = float(p["age"]) + delta
		if float(p["age"]) >= float(p["life"]):
			_particles.remove_at(i)
		else:
			var vel: Vector2 = p["vel"]
			var kind: String = String(p["kind"])
			var drag: float = 0.90
			if kind == "chalk" or kind == "smoke":
				drag = 0.87
			elif kind == "vapor":
				drag = 0.92
			elif kind == "flame":
				drag = 0.89
			var damp: float = pow(drag, delta * 60.0)
			vel *= damp
			p["vel"] = vel
			p["pos"] = (p["pos"] as Vector2) + vel * delta
		i -= 1

	# 5. Age pocket pulses
	i = _pulses.size() - 1
	while i >= 0:
		var pl: Dictionary = _pulses[i]
		pl["age"] = float(pl["age"]) + delta
		if float(pl["age"]) >= float(pl["life"]):
			_pulses.remove_at(i)
		i -= 1

	# 6. Age callouts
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


func _spawn_elemental_burst(
	pos_px: Vector2,
	radius_px: float,
	vfx_type: String,
	primary: Color,
	secondary: Color,
	intensity: float
) -> void:
	var count: int = 8 if vfx_type == "sparks" else 6
	for i in range(count):
		var ang: float = (TAU * float(i) / float(count)) + _rng.randf_range(-0.35, 0.35)
		var dir := Vector2(cos(ang), sin(ang))
		match vfx_type:
			"electric":
				_append_particle({
					"pos": pos_px + dir * (radius_px * 0.7),
					"vel": dir * _rng.randf_range(75.0, 155.0) * intensity,
					"radius": _rng.randf_range(1.8, 3.0),
					"age": 0.0,
					"life": _rng.randf_range(0.14, 0.24),
					"color": primary,
					"secondary": secondary,
					"kind": "elem_spark",
				})
			"flames":
				_append_particle({
					"pos": pos_px + dir * (radius_px * 0.55),
					"vel": dir * _rng.randf_range(38.0, 95.0) * intensity,
					"radius": _rng.randf_range(4.2, 8.2),
					"age": 0.0,
					"life": _rng.randf_range(0.24, 0.38),
					"color": primary,
					"secondary": secondary,
					"kind": "flame",
				})
			"smoke":
				_append_particle({
					"pos": pos_px + dir * (radius_px * 0.45),
					"vel": dir * _rng.randf_range(26.0, 62.0) * intensity,
					"radius": _rng.randf_range(6.0, 10.5),
					"age": 0.0,
					"life": _rng.randf_range(0.38, 0.58),
					"color": primary,
					"secondary": secondary,
					"kind": "smoke",
				})
			"vapor":
				_append_particle({
					"pos": pos_px + dir * (radius_px * 0.50),
					"vel": dir * _rng.randf_range(34.0, 78.0) * intensity,
					"radius": _rng.randf_range(5.5, 9.5),
					"age": 0.0,
					"life": _rng.randf_range(0.36, 0.56),
					"color": primary,
					"secondary": secondary,
					"kind": "vapor",
				})
			"sparks":
				_append_particle({
					"pos": pos_px + dir * (radius_px * 0.65),
					"vel": dir * _rng.randf_range(95.0, 190.0) * intensity,
					"radius": _rng.randf_range(1.8, 3.1),
					"age": 0.0,
					"life": _rng.randf_range(0.18, 0.30),
					"color": primary,
					"secondary": secondary,
					"kind": "elem_spark",
				})


func _emit_charged_ball_particles(cb: Dictionary, delta: float) -> void:
	var vfx_type: String = String(cb["vfx_type"])
	var intensity: float = float(cb["intensity"])
	var spd: float = float(cb.get("speed_mps", 0.0))
	var rate: float = lerpf(10.0, 28.0, clampf(spd / 4.5, 0.0, 1.0)) * intensity
	if vfx_type == "smoke" or vfx_type == "vapor":
		rate *= 0.85
	var accum: float = float(cb.get("emit_accum", 0.0)) + delta * rate
	var emit_n: int = mini(3, int(floor(accum)))
	cb["emit_accum"] = accum - float(emit_n)
	if emit_n <= 0:
		return

	var pos: Vector2 = cb["pos"]
	var r: float = float(cb["radius"])
	var vdir: Vector2 = cb["vel_dir"]
	var perp := Vector2(-vdir.y, vdir.x)
	var primary: Color = cb["primary"]
	var secondary: Color = cb["secondary"]

	for _k in range(emit_n):
		var lateral: float = _rng.randf_range(-0.85, 0.85) * r
		var spawn_pos: Vector2 = pos - vdir * (r * 0.55) + perp * lateral
		var back_vel: Vector2 = -vdir * _rng.randf_range(24.0, 68.0) + perp * _rng.randf_range(-28.0, 28.0)
		match vfx_type:
			"electric":
				var ang: float = _rng.randf_range(0.0, TAU)
				_append_particle({
					"pos": pos + Vector2(cos(ang), sin(ang)) * (r * 1.05),
					"vel": Vector2(cos(ang), sin(ang)) * _rng.randf_range(40.0, 95.0) + back_vel * 0.4,
					"radius": _rng.randf_range(1.6, 2.6),
					"age": 0.0,
					"life": _rng.randf_range(0.11, 0.19),
					"color": primary,
					"secondary": secondary,
					"kind": "elem_spark",
				})
			"flames":
				_append_particle({
					"pos": spawn_pos,
					"vel": back_vel * 0.85 + Vector2(0.0, -14.0),
					"radius": _rng.randf_range(4.0, 7.6),
					"age": 0.0,
					"life": _rng.randf_range(0.20, 0.34),
					"color": primary,
					"secondary": secondary,
					"kind": "flame",
				})
			"smoke":
				_append_particle({
					"pos": spawn_pos,
					"vel": back_vel * 0.55,
					"radius": _rng.randf_range(5.8, 9.6),
					"age": 0.0,
					"life": _rng.randf_range(0.38, 0.62),
					"color": primary,
					"secondary": secondary,
					"kind": "smoke",
				})
			"vapor":
				_append_particle({
					"pos": spawn_pos,
					"vel": back_vel * 0.65,
					"radius": _rng.randf_range(5.2, 8.8),
					"age": 0.0,
					"life": _rng.randf_range(0.34, 0.54),
					"color": primary,
					"secondary": secondary,
					"kind": "vapor",
				})
			"sparks":
				_append_particle({
					"pos": spawn_pos,
					"vel": back_vel * 1.45 + perp * _rng.randf_range(-42.0, 42.0),
					"radius": _rng.randf_range(1.6, 2.8),
					"age": 0.0,
					"life": _rng.randf_range(0.16, 0.28),
					"color": primary,
					"secondary": secondary,
					"kind": "elem_spark",
				})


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

	# 2. Pooled particles (chalk, impact flash/sparks, elemental flames/smoke/vapor/sparks)
	for p in _particles:
		var t: float = clampf(float(p["age"]) / maxf(0.001, float(p["life"])), 0.0, 1.0)
		var pos: Vector2 = p["pos"]
		var col: Color = p["color"]
		var sec: Color = p.get("secondary", Color.WHITE)
		var kind: String = String(p["kind"])
		var r: float = float(p["radius"])

		if kind == "chalk":
			var a: float = (1.0 - t) * (1.0 - t) * 0.44
			draw_circle(pos, r * lerpf(0.85, 1.75, t), Color(col.r, col.g, col.b, a))
		elif kind == "flash":
			var a: float = (1.0 - t) * 0.72
			draw_circle(pos, r * lerpf(0.65, 1.35, t), Color(col.r, col.g, col.b, a))
		elif kind == "smoke":
			var a: float = sin(clampf(t * PI, 0.0, PI)) * (1.0 - t * 0.45) * 0.46
			var sr: float = r * lerpf(0.85, 2.35, t)
			draw_circle(pos, sr, Color(col.r, col.g, col.b, a))
			draw_circle(pos + Vector2(1.5, -1.5), sr * 0.55, Color(sec.r, sec.g, sec.b, a * 0.48))
		elif kind == "vapor":
			var a: float = (1.0 - t) * (1.0 - t) * 0.56
			var vr: float = r * lerpf(0.90, 2.05, t)
			draw_circle(pos, vr, Color(col.r, col.g, col.b, a * 0.52))
			draw_arc(pos, vr * 0.85, 0.0, TAU, 16, Color(sec.r, sec.g, sec.b, a * 0.72), 1.8, true)
		elif kind == "flame":
			var a: float = (1.0 - t) * 0.84
			var fr: float = r * lerpf(1.15, 0.25, t)
			var fcol: Color = sec.lerp(col, clampf(t * 1.4, 0.0, 1.0))
			draw_circle(pos, fr * 1.45, Color(col.r, col.g, col.b, a * 0.34))
			draw_circle(pos, fr, Color(fcol.r, fcol.g, fcol.b, a))
		else:
			var vel: Vector2 = p["vel"]
			var dir: Vector2 = vel.normalized() if vel.length_squared() > 1e-4 else Vector2.RIGHT
			var tail_len: float = clampf(vel.length() * 0.075, 5.0, 18.0) * (1.0 - t * 0.55)
			var a: float = (1.0 - t) * 0.94
			draw_line(pos - dir * tail_len, pos, Color(col.r, col.g, col.b, a), maxf(1.6, r * (1.0 - t * 0.35)), true)
			if kind == "elem_spark":
				draw_circle(pos, maxf(1.4, r * 0.65), Color(sec.r, sec.g, sec.b, a))

	# 3. Electric contact transfer bridge arcs
	for arc in _transfer_arcs:
		var t: float = clampf(float(arc["age"]) / maxf(0.001, float(arc["life"])), 0.0, 1.0)
		var a: float = (1.0 - t) * 0.92
		var p0: Vector2 = arc["p0"]
		var p1: Vector2 = arc["p1"]
		var prim: Color = arc["primary"]
		var sec: Color = arc["secondary"]
		var d: Vector2 = p1 - p0
		var perp: Vector2 = Vector2(-d.y, d.x).normalized() if d.length_squared() > 1.0 else Vector2.UP
		var pts := PackedVector2Array()
		for s in range(6):
			var u: float = float(s) / 5.0
			var jig: float = 0.0 if (s == 0 or s == 5) else sin(_anim_time * 38.0 + float(s * 11)) * 9.0
			pts.append(p0.lerp(p1, u) + perp * jig)
		draw_polyline(pts, Color(prim.r, prim.g, prim.b, a * 0.65), 5.0, true)
		draw_polyline(pts, Color(sec.r, sec.g, sec.b, a), 2.0, true)

	# 4. Direct hugging elemental effects around every charged ball
	for bid in _charged_balls.keys():
		var cb: Dictionary = _charged_balls[bid] as Dictionary
		_draw_charged_ball_aura(int(bid), cb)

	# 5. Floating shot callouts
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


func _draw_charged_ball_aura(ball_id: int, cb: Dictionary) -> void:
	var vfx_type: String = String(cb["vfx_type"])
	var pos: Vector2 = cb["pos"]
	var r: float = float(cb["radius"])
	var intensity: float = clampf(float(cb["intensity"]), 0.0, 1.0)
	if intensity <= 0.02:
		return
	var prim: Color = cb["primary"]
	var sec: Color = cb["secondary"]
	var vdir: Vector2 = cb["vel_dir"]
	var seed_off: float = float(ball_id) * 1.93

	match vfx_type:
		"electric":
			draw_arc(pos, r * 1.12, 0.0, TAU, 24, Color(prim.r, prim.g, prim.b, 0.42 * intensity), 3.6, true)
			for b_idx in range(3):
				var base_ang: float = _anim_time * 5.2 + seed_off + float(b_idx) * (TAU / 3.0)
				var pts := PackedVector2Array()
				for s in range(6):
					var u: float = float(s) / 5.0
					var ang: float = base_ang + u * 1.45
					var jig: float = sin(_anim_time * 34.0 + seed_off + float(s * 7 + b_idx * 13)) * r * 0.32
					pts.append(pos + Vector2(cos(ang), sin(ang)) * (r * 1.12 + jig))
				draw_polyline(pts, Color(prim.r, prim.g, prim.b, 0.72 * intensity), 4.2, true)
				draw_polyline(pts, Color(sec.r, sec.g, sec.b, 0.94 * intensity), 1.8, true)
		"flames":
			draw_circle(pos, r * 1.32, Color(prim.r, prim.g, prim.b, 0.22 * intensity))
			draw_arc(pos, r * 1.08, 0.0, TAU, 24, Color(prim.r, prim.g, prim.b, 0.62 * intensity), 4.6, true)
			var back_ang: float = (-vdir).angle()
			for f_idx in range(5):
				var ang: float = back_ang + (float(f_idx) - 2.0) * 0.46 + sin(_anim_time * 12.0 + seed_off + float(f_idx)) * 0.14
				var flame_len: float = r * (0.68 + 0.38 * absf(sin(_anim_time * 15.0 + seed_off + float(f_idx) * 2.1))) * intensity
				var dir_f := Vector2(cos(ang), sin(ang))
				var base_p: Vector2 = pos + dir_f * (r * 0.84)
				var mid_p: Vector2 = base_p + dir_f * (flame_len * 0.48)
				var tip_p: Vector2 = base_p + dir_f * flame_len
				var side := Vector2(-dir_f.y, dir_f.x) * (r * 0.26)
				draw_circle(mid_p, r * 0.30 * intensity, Color(prim.r, prim.g, prim.b, 0.56 * intensity))
				draw_colored_polygon(PackedVector2Array([base_p - side, tip_p, base_p + side]), Color(prim.r, prim.g, prim.b, 0.72 * intensity))
				draw_colored_polygon(PackedVector2Array([base_p - side * 0.45, base_p.lerp(tip_p, 0.62), base_p + side * 0.45]), Color(sec.r, sec.g, sec.b, 0.84 * intensity))
		"smoke":
			draw_arc(pos, r * 1.18, 0.0, TAU, 24, Color(prim.r, prim.g, prim.b, 0.34 * intensity), 5.2, true)
		"vapor":
			var pulse: float = 0.75 + 0.25 * sin(_anim_time * 6.5 + seed_off)
			draw_arc(pos, r * 1.24, 0.0, TAU, 28, Color(prim.r, prim.g, prim.b, 0.46 * intensity * pulse), 5.0, true)
			draw_arc(pos, r * 1.08, 0.0, TAU, 24, Color(sec.r, sec.g, sec.b, 0.70 * intensity * pulse), 2.0, true)
		"sparks":
			var spin_ang: float = _anim_time * 6.0 + seed_off
			draw_arc(pos, r * 1.12, spin_ang, spin_ang + 2.2, 16, Color(prim.r, prim.g, prim.b, 0.72 * intensity), 3.0, true)
			draw_arc(pos, r * 1.12, spin_ang + PI, spin_ang + PI + 2.2, 16, Color(sec.r, sec.g, sec.b, 0.80 * intensity), 2.2, true)
