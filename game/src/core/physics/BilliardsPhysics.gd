class_name BilliardsPhysics
extends RefCounted

## Deterministic 480Hz 3D-on-2D billiards physics solver (SI units: meters, kg, seconds).
## Coordinate convention (matches Godot 2D):
##   +X = right, +Y = down, +Z = into the table plane (right-handed).
##   Ball-to-felt contact point relative to ball center is r = (0, 0, +BALL_RADIUS).

# --- Core Physical Constants (SI Units, 2x arcade-scaled ball radius for mobile readability) ---
const BALL_RADIUS: float = 0.061 # Arcade-scaled ball radius (m) ~122mm dia for mobile visibility
const BALL_DIAMETER: float = BALL_RADIUS * 2.0
const BALL_MASS: float = 0.170 # Standard pool ball mass (kg)
const GRAVITY: float = 9.80665 # Gravitational acceleration (m/s^2)
const MOI: float = (2.0 / 5.0) * BALL_MASS * (BALL_RADIUS * BALL_RADIUS) # Solid sphere moment of inertia

const MU_SLIDING: float = 0.20 # Kinetic friction coefficient (sliding on cloth)
const MU_ROLLING: float = 0.028 # Grounded club-cloth rolling resistance coefficient
const ROLL_SETTLE_SPEED: float = 0.18 # m/s below which cloth nap accelerates settling
const ROLL_SETTLE_MAX_MULT: float = 2.0 # Up to 2.0x rolling decel as speed -> 0
const MU_SPINNER: float = 0.12 # Vertical spin (wz) decay coefficient (compensated for 0.061m ball scale)
const STATIONARY_SPIN_DECAY_MULT: float = 1.75 # Extra spin-down damping once ball stops rolling
const RAIL_RESTITUTION: float = 0.78 # Nominal cushion restitution reference
const RAIL_RESTITUTION_SOFT: float = 0.80 # Lively cushion rebound on soft lag shots
const RAIL_RESTITUTION_HARD: float = 0.68 # Energy absorption on hard cushion smashes
const RAIL_RESTITUTION_SPEED_REF: float = 8.0 # Normal impact speed (m/s) for full softening
const RAIL_FRICTION: float = 0.22 # Cushion tangential friction (English & oblique roll transfer)
const RAIL_NOSE_HEIGHT_RATIO: float = 0.27 # Cushion nose height above ball equator (0.27 R)
const RAIL_NOSE_HEIGHT: float = BALL_RADIUS * RAIL_NOSE_HEIGHT_RATIO
const BALL_RESTITUTION: float = 0.96 # Ball-to-ball normal restitution
const BALL_BALL_FRICTION: float = 0.05 # Phenolic ball-to-ball Coulomb friction (CIT/SIT throw & spin transfer)
const CUE_SPIN_ENERGY_COUPLING: float = 0.55 # Off-center strike trades modest linear speed for rotational energy
const VISUAL_ROLL_SCALE: float = 1.75 # Visual-only multiplier compensating for 2.13x arcade ball radius to match real pool roll cadence

# --- Fixed Sub-Stepping ---
const SUB_STEPS: int = 8
const FRAME_DELTA: float = 1.0 / 60.0
const DELTA_TIME: float = FRAME_DELTA / float(SUB_STEPS) # 1/480s ~= 0.00208333s

# --- Standard 9-Foot Portrait Table Dimensions & Pocket Cutout Geometry (Meters) ---
const DEFAULT_TABLE_WIDTH: float = 1.27
const DEFAULT_TABLE_HEIGHT: float = 2.54
const DEFAULT_POCKET_RADIUS: float = 0.097 # Uniform circular pocket well radius (~1.59x ball diam across)
const CORNER_JAW_OFFSET: float = 0.146   # Point-to-point corner mouth = 0.146*sqrt(2) = 0.206m (~1.69x ball diam)
const SIDE_JAW_OFFSET: float = 0.113     # Point-to-point side mouth = 2*0.113 = 0.226m (~1.85x ball diam)
const POCKET_FACING_DEPTH: float = 0.078 # Straight angled cushion depth back to pocket well rim (~0.64x ball diam)
const CORNER_POCKET_RECESS: float = 0.045
const SIDE_POCKET_RECESS: float = 0.104
const CORNER_FACING_ANGLE_DEG: float = 142.0 # Standard regulation corner pocket cut angle
const SIDE_FACING_ANGLE_DEG: float = 104.0   # Standard regulation side pocket cut angle

const VELOCITY_EPSILON: float = 0.0005
const SPIN_EPSILON: float = 0.001

# Precomputed physics constants for hot-path integration
const _DU_DT: float = 3.5 * MU_SLIDING * GRAVITY
const _MU_SLIDING_G: float = MU_SLIDING * GRAVITY
const _R_MU_SLIDING_MG_OVER_MOI: float = (BALL_RADIUS * MU_SLIDING * BALL_MASS * GRAVITY) / MOI
const _ROLL_DECEL: float = MU_ROLLING * GRAVITY
const _ALPHA_Z_MAG: float = 2.5 * (MU_SPINNER * GRAVITY / BALL_RADIUS)
const _INV_BALL_RADIUS: float = 1.0 / BALL_RADIUS
const _INV_BALL_MASS: float = 1.0 / BALL_MASS
const _INV_MOI: float = 1.0 / MOI
const _BALL_R_OVER_MOI: float = BALL_RADIUS / MOI
const _NOSE_H_OVER_MOI: float = RAIL_NOSE_HEIGHT / MOI
const _RAIL_TANGENT_DENOM: float = 1.0 + 2.5 * (1.0 + RAIL_NOSE_HEIGHT_RATIO * RAIL_NOSE_HEIGHT_RATIO)
const _VEL_EPS_SQ: float = VELOCITY_EPSILON * VELOCITY_EPSILON
const _MIN_DIST_SQ: float = BALL_DIAMETER * BALL_DIAMETER
# Broad-phase swept collision reject radius: diam + max travel per 480Hz sub-step (~12.5 m/s * dt = 0.026m)
const _SWEPT_BROAD_SQ: float = (BALL_DIAMETER + 0.035) * (BALL_DIAMETER + 0.035)


class StepEvents extends RefCounted:
	var ball_collisions: Array[Dictionary] = [] # {a: int, b: int, pos: Vector2, speed: float}
	var rail_collisions: Array[Dictionary] = [] # {ball: int, pos: Vector2, normal: Vector2, speed: float}
	var pocketed_balls: Array[Dictionary] = [] # {ball: int, pocket_id: int}


static func get_default_table_bounds() -> Rect2:
	return Rect2(Vector2.ZERO, Vector2(DEFAULT_TABLE_WIDTH, DEFAULT_TABLE_HEIGHT))


static func get_default_pockets(bounds: Rect2) -> PackedVector2Array:
	var x0: float = bounds.position.x
	var x1: float = bounds.end.x
	var y0: float = bounds.position.y
	var y1: float = bounds.end.y
	var ym: float = (y0 + y1) * 0.5
	return PackedVector2Array([
		Vector2(x0 - CORNER_POCKET_RECESS, y0 - CORNER_POCKET_RECESS), # 0: Top-Left
		Vector2(x1 + CORNER_POCKET_RECESS, y0 - CORNER_POCKET_RECESS), # 1: Top-Right
		Vector2(x0 - SIDE_POCKET_RECESS, ym),                          # 2: Mid-Left
		Vector2(x1 + SIDE_POCKET_RECESS, ym),                          # 3: Mid-Right
		Vector2(x0 - CORNER_POCKET_RECESS, y1 + CORNER_POCKET_RECESS), # 4: Bottom-Left
		Vector2(x1 + CORNER_POCKET_RECESS, y1 + CORNER_POCKET_RECESS), # 5: Bottom-Right
	])


static var _cached_facing_bounds: Rect2 = Rect2()
static var _cached_facings: PackedVector2Array = PackedVector2Array() # Pairs (a0, b0, a1, b1, ...)


## Returns 12 straight angled pocket-facing wall segments (24 Vector2 endpoints: 2 per pocket)
## running directly from the main rail edge back along the sides of each pocket cutout.
static func get_pocket_facings(bounds: Rect2) -> PackedVector2Array:
	if bounds == _cached_facing_bounds and not _cached_facings.is_empty():
		return _cached_facings
	var x0: float = bounds.position.x
	var x1: float = bounds.end.x
	var y0: float = bounds.position.y
	var y1: float = bounds.end.y
	var ym: float = (y0 + y1) * 0.5
	var cj: float = CORNER_JAW_OFFSET
	var sj: float = SIDE_JAW_OFFSET
	var d: float = POCKET_FACING_DEPTH
	var corner_back: float = cj - d / tan(deg_to_rad(180.0 - CORNER_FACING_ANGLE_DEG))
	var side_back: float = sj - d * tan(deg_to_rad(SIDE_FACING_ANGLE_DEG - 90.0))

	_cached_facing_bounds = bounds
	_cached_facings = PackedVector2Array([
		# Top-Left corner pocket angled facings
		Vector2(x0 + cj, y0), Vector2(x0 + corner_back, y0 - d),
		Vector2(x0, y0 + cj), Vector2(x0 - d, y0 + corner_back),
		# Top-Right corner pocket angled facings
		Vector2(x1 - cj, y0), Vector2(x1 - corner_back, y0 - d),
		Vector2(x1, y0 + cj), Vector2(x1 + d, y0 + corner_back),
		# Mid-Left side pocket angled facings
		Vector2(x0, ym - sj), Vector2(x0 - d, ym - side_back),
		Vector2(x0, ym + sj), Vector2(x0 - d, ym + side_back),
		# Mid-Right side pocket angled facings
		Vector2(x1, ym - sj), Vector2(x1 + d, ym - side_back),
		Vector2(x1, ym + sj), Vector2(x1 + d, ym + side_back),
		# Bottom-Left corner pocket angled facings
		Vector2(x0 + cj, y1), Vector2(x0 + corner_back, y1 + d),
		Vector2(x0, y1 - cj), Vector2(x0 - d, y1 - corner_back),
		# Bottom-Right corner pocket angled facings
		Vector2(x1 - cj, y1), Vector2(x1 - corner_back, y1 + d),
		Vector2(x1, y1 - cj), Vector2(x1 + d, y1 - corner_back),
	])
	return _cached_facings


## Applies a cue strike impulse and 3D spin (Vibrio) to the cue ball.
## strike_vector: desired linear velocity in m/s (direction * magnitude).
## spin_offset: normalized 2D cue tip offset inside unit circle:
##   x in [-1, 1] -> side English (left/right)
##   y in [-1, 1] -> follow (+y top) / draw (-y bottom)
## cue_elevation_rad: optional cue butt elevation in radians (0 = level, >0 = massé swerve).
static func apply_cue_strike(
	cue: BallState,
	strike_vector: Vector2,
	spin_offset: Vector2,
	cue_elevation_rad: float = 0.0
) -> void:
	var speed: float = strike_vector.length()
	if speed <= VELOCITY_EPSILON:
		return

	var dir: Vector2 = strike_vector / speed
	var right_perp: Vector2 = Vector2(-dir.y, dir.x)

	# Mild rotational-inertia energy coupling on off-center tip hits (no squirt or miscues)
	var offset_sq: float = spin_offset.length_squared()
	var eff_speed: float = speed / (1.0 + CUE_SPIN_ENERGY_COUPLING * offset_sq)

	# Linear velocity scaled by cos(elevation) for elevated massé strikes
	var cos_elev: float = cos(cue_elevation_rad)
	var sin_elev: float = sin(cue_elevation_rad)
	cue.velocity = dir * (eff_speed * cos_elev)

	# Spin magnitude scales linearly with tip offset and coupled strike speed (5/(2R) * offset * v)
	var spin_scale: float = (2.5 / BALL_RADIUS) * eff_speed

	# Top/bottom spin rotates around axis perpendicular to shot direction (right_perp):
	# Pure forward roll along `dir` requires w = (dir.y, -dir.x) * (v / R) = -right_perp * (v / R).
	# Therefore:
	#   spin_offset.y > 0 (topspin / follow) -> axis along -right_perp
	#   spin_offset.y < 0 (backspin / draw)  -> axis along +right_perp
	var top_bottom_w: Vector2 = -right_perp * (spin_offset.y * spin_scale)

	# Side English: horizontal tip offset creates vertical spin (wz) and,
	# when cue is elevated, transverse spin along `dir` that produces curved massé swerve.
	var side_w_z: float = spin_offset.x * spin_scale * cos_elev
	var masse_w_xy: Vector2 = dir * (spin_offset.x * spin_scale * sin_elev)

	cue.angular_velocity = Vector3(
		top_bottom_w.x + masse_w_xy.x,
		top_bottom_w.y + masse_w_xy.y,
		side_w_z
	)


## Advances the simulation by one 60Hz frame (8 fixed 480Hz sub-steps).
static func step_simulation(
	balls: Array[BallState],
	table_bounds: Rect2,
	pockets: PackedVector2Array = PackedVector2Array(),
	pocket_radius: float = DEFAULT_POCKET_RADIUS,
	events: StepEvents = null,
	obstacles: Array[Rect2] = []
) -> void:
	for _step in range(SUB_STEPS):
		step_substep(balls, table_bounds, DELTA_TIME, pockets, pocket_radius, events, true, obstacles)


## Advances the simulation by a single fixed sub-step `dt`.
## Set `integrate_orientation = false` during headless trajectory lookahead to skip
## quaternion updates that do not affect translational or spin dynamics.
static func step_substep(
	balls: Array[BallState],
	table_bounds: Rect2,
	dt: float,
	pockets: PackedVector2Array = PackedVector2Array(),
	pocket_radius: float = DEFAULT_POCKET_RADIUS,
	events: StepEvents = null,
	integrate_orientation: bool = true,
	obstacles: Array[Rect2] = []
) -> void:
	var ball_count: int = balls.size()
	var has_pockets: bool = pockets.size() > 0
	var has_obstacles: bool = not obstacles.is_empty()
	var min_x: float = table_bounds.position.x + BALL_RADIUS
	var max_x: float = table_bounds.end.x - BALL_RADIUS
	var min_y: float = table_bounds.position.y + BALL_RADIUS
	var max_y: float = table_bounds.end.y - BALL_RADIUS
	var min_dist_sq: float = BALL_DIAMETER * BALL_DIAMETER

	var pocket_margin: float = maxf(BALL_RADIUS + 0.022, pocket_radius - CORNER_POCKET_RECESS + 0.005)
	var p_min_x: float = table_bounds.position.x + pocket_margin
	var p_max_x: float = table_bounds.end.x - pocket_margin
	var p_min_y: float = table_bounds.position.y + pocket_margin
	var p_max_y: float = table_bounds.end.y - pocket_margin
	var mid_y: float = (table_bounds.position.y + table_bounds.end.y) * 0.5
	var facings: PackedVector2Array = get_pocket_facings(table_bounds) if has_pockets else PackedVector2Array()
	var facing_pair_count: int = facings.size() >> 1
	var ball_r_sq: float = BALL_RADIUS * BALL_RADIUS

	# 1. Surface friction dynamics (inlined hot path)
	for i in range(ball_count):
		var ball: BallState = balls[i]
		if not ball.is_active or ball.is_pocketed:
			continue
		var vel: Vector2 = ball.velocity
		var ang: Vector3 = ball.angular_velocity
		if vel == Vector2.ZERO and ang == Vector3.ZERO:
			continue

		var ux: float = vel.x + BALL_RADIUS * ang.y
		var uy: float = vel.y - BALL_RADIUS * ang.x
		var speed_u_sq: float = ux * ux + uy * uy
		var remaining_dt: float = dt

		if speed_u_sq > _VEL_EPS_SQ:
			var speed_u: float = sqrt(speed_u_sq)
			var time_to_roll: float = speed_u / _DU_DT
			var slide_dt: float = time_to_roll if time_to_roll < remaining_dt else remaining_dt
			var inv_u: float = 1.0 / speed_u
			var uhat_x: float = ux * inv_u
			var uhat_y: float = uy * inv_u

			vel.x -= _MU_SLIDING_G * uhat_x * slide_dt
			vel.y -= _MU_SLIDING_G * uhat_y * slide_dt
			ang.x += _R_MU_SLIDING_MG_OVER_MOI * uhat_y * slide_dt
			ang.y -= _R_MU_SLIDING_MG_OVER_MOI * uhat_x * slide_dt

			remaining_dt -= slide_dt
			if remaining_dt > 0.0:
				ang.x = vel.y * _INV_BALL_RADIUS
				ang.y = -vel.x * _INV_BALL_RADIUS

		if remaining_dt > 0.0:
			var speed_v_sq: float = vel.x * vel.x + vel.y * vel.y
			if speed_v_sq > _VEL_EPS_SQ:
				var speed_v: float = sqrt(speed_v_sq)
				var eff_decel_rate: float = _ROLL_DECEL
				if speed_v < ROLL_SETTLE_SPEED:
					var settle_t: float = 1.0 - (speed_v / ROLL_SETTLE_SPEED)
					eff_decel_rate *= 1.0 + (ROLL_SETTLE_MAX_MULT - 1.0) * settle_t
				var decel: float = eff_decel_rate * remaining_dt
				if speed_v <= decel:
					vel = Vector2.ZERO
					ang.x = 0.0
					ang.y = 0.0
				else:
					vel *= (speed_v - decel) / speed_v
					ang.x = vel.y * _INV_BALL_RADIUS
					ang.y = -vel.x * _INV_BALL_RADIUS
			else:
				vel = Vector2.ZERO
				ang.x = 0.0
				ang.y = 0.0

		var wz: float = ang.z
		if wz > SPIN_EPSILON:
			var wz_decay: float = _ALPHA_Z_MAG * (STATIONARY_SPIN_DECAY_MULT if (vel.x == 0.0 and vel.y == 0.0) else 1.0) * dt
			var new_wz: float = wz - wz_decay
			ang.z = new_wz if new_wz > 0.0 else 0.0
		elif wz < -SPIN_EPSILON:
			var wz_decay: float = _ALPHA_Z_MAG * (STATIONARY_SPIN_DECAY_MULT if (vel.x == 0.0 and vel.y == 0.0) else 1.0) * dt
			var new_wz: float = wz + wz_decay
			ang.z = new_wz if new_wz < 0.0 else 0.0
		else:
			ang.z = 0.0

		ball.velocity = vel
		ball.angular_velocity = ang

	# 2. Continuous Swept Ball-to-Ball collisions (exact TOI prevents thin-cut angle jumps)
	for i in range(ball_count):
		var b1: BallState = balls[i]
		if not b1.is_active or b1.is_pocketed:
			continue
		var b1_moving: bool = b1.velocity != Vector2.ZERO
		var p1: Vector2 = b1.position
		for j in range(i + 1, ball_count):
			var b2: BallState = balls[j]
			if not b2.is_active or b2.is_pocketed:
				continue
			if not b1_moving and b2.velocity == Vector2.ZERO:
				continue
			var delta: Vector2 = b2.position - p1
			var dsq: float = delta.x * delta.x + delta.y * delta.y
			if dsq < _SWEPT_BROAD_SQ:
				if _resolve_ball_collision_swept(b1, b2, delta, dsq, dt, events):
					p1 = b1.position
					b1_moving = b1.velocity != Vector2.ZERO

	# 3. Pocket checks & Cushion / Rail collisions + 4. Position & Orientation integration
	for i in range(ball_count):
		var ball: BallState = balls[i]
		if not ball.is_active or ball.is_pocketed:
			continue
		var vel: Vector2 = ball.velocity
		if vel != Vector2.ZERO:
			var p: Vector2 = ball.position
			if p.x < p_min_x or p.x > p_max_x or p.y < p_min_y or p.y > p_max_y:
				if has_pockets and _check_pockets(ball, pockets, pocket_radius, events):
					continue

				if has_pockets:
					# Solid cushion rails with real pocket cutout openings + rounded jaw knuckles
					var in_side_rail: bool = (
						(p.y >= table_bounds.position.y + CORNER_JAW_OFFSET and p.y <= mid_y - SIDE_JAW_OFFSET)
						or (p.y >= mid_y + SIDE_JAW_OFFSET and p.y <= table_bounds.end.y - CORNER_JAW_OFFSET)
					)
					var in_end_rail: bool = (
						p.x >= table_bounds.position.x + CORNER_JAW_OFFSET
						and p.x <= table_bounds.end.x - CORNER_JAW_OFFSET
					)

					if in_side_rail:
						if p.x < min_x:
							ball.position.x = min_x
							_apply_rail_impulse(ball, Vector2.RIGHT, events)
						elif p.x > max_x:
							ball.position.x = max_x
							_apply_rail_impulse(ball, Vector2.LEFT, events)

					if in_end_rail:
						if p.y < min_y:
							ball.position.y = min_y
							_apply_rail_impulse(ball, Vector2.DOWN, events)
						elif p.y > max_y:
							ball.position.y = max_y
							_apply_rail_impulse(ball, Vector2.UP, events)

					# Collide with straight angled pocket-facing walls when inside a pocket mouth zone
					if not in_side_rail or not in_end_rail:
						for f_idx in range(facing_pair_count):
							var a: Vector2 = facings[f_idx * 2]
							var b: Vector2 = facings[f_idx * 2 + 1]
							var ab: Vector2 = b - a
							var ab_sq: float = ab.x * ab.x + ab.y * ab.y
							var t: float = clampf(((ball.position.x - a.x) * ab.x + (ball.position.y - a.y) * ab.y) / ab_sq, 0.0, 1.0)
							var cx: float = a.x + ab.x * t
							var cy: float = a.y + ab.y * t
							var fdx: float = ball.position.x - cx
							var fdy: float = ball.position.y - cy
							var fdsq: float = fdx * fdx + fdy * fdy
							if fdsq < ball_r_sq:
								var fdist: float = sqrt(fdsq)
								var fn: Vector2 = Vector2(fdx / fdist, fdy / fdist) if fdist > 1e-8 else Vector2.RIGHT
								ball.position = Vector2(cx + fn.x * BALL_RADIUS, cy + fn.y * BALL_RADIUS)
								_apply_rail_impulse(ball, fn, events, true, false)
				else:
					# No pockets (bare rectangular physics test table)
					if p.x < min_x:
						ball.position.x = min_x
						_apply_rail_impulse(ball, Vector2.RIGHT, events)
					elif p.x > max_x:
						ball.position.x = max_x
						_apply_rail_impulse(ball, Vector2.LEFT, events)
					if p.y < min_y:
						ball.position.y = min_y
						_apply_rail_impulse(ball, Vector2.DOWN, events)
					elif p.y > max_y:
						ball.position.y = max_y
						_apply_rail_impulse(ball, Vector2.UP, events)

			if has_obstacles:
				_resolve_obstacle_collisions(ball, obstacles, events)

			ball.position += ball.velocity * dt

		if integrate_orientation and ball.angular_velocity != Vector3.ZERO:
			_integrate_orientation(ball, dt)


static func get_contact_velocity(ball: BallState) -> Vector2:
	# u = v + w x (0, 0, +R) = (vx + R * wy, vy - R * wx)
	return Vector2(
		ball.velocity.x + BALL_RADIUS * ball.angular_velocity.y,
		ball.velocity.y - BALL_RADIUS * ball.angular_velocity.x
	)


static func _integrate_ball_friction(ball: BallState, dt: float) -> void:
	var vel: Vector2 = ball.velocity
	var ang: Vector3 = ball.angular_velocity
	var ux: float = vel.x + BALL_RADIUS * ang.y
	var uy: float = vel.y - BALL_RADIUS * ang.x
	var speed_u_sq: float = ux * ux + uy * uy
	var remaining_dt: float = dt

	if speed_u_sq > VELOCITY_EPSILON * VELOCITY_EPSILON:
		# --- SLIDING STATE ---
		var speed_u: float = sqrt(speed_u_sq)
		# Analytical sliding decay rate: |du/dt| = (7/2) * mu_sliding * g
		var du_dt: float = 3.5 * MU_SLIDING * GRAVITY
		var time_to_roll: float = speed_u / du_dt
		var slide_dt: float = minf(remaining_dt, time_to_roll)

		var inv_u: float = 1.0 / speed_u
		var fs_x: float = -MU_SLIDING * BALL_MASS * GRAVITY * (ux * inv_u)
		var fs_y: float = -MU_SLIDING * BALL_MASS * GRAVITY * (uy * inv_u)

		# Linear velocity update: dv/dt = F_s / m
		var inv_m_dt: float = slide_dt / BALL_MASS
		vel.x += fs_x * inv_m_dt
		vel.y += fs_y * inv_m_dt

		# Angular velocity update: dw/dt = ((0, 0, +R) x F_s) / I
		var r_inv_moi_dt: float = (BALL_RADIUS / MOI) * slide_dt
		ang.x -= fs_y * r_inv_moi_dt
		ang.y += fs_x * r_inv_moi_dt

		remaining_dt -= slide_dt

		# If sliding finished within this sub-step, snap cleanly into pure rolling
		if remaining_dt > 0.0:
			ang.x = vel.y / BALL_RADIUS
			ang.y = -vel.x / BALL_RADIUS

	if remaining_dt > 0.0:
		# --- ROLLING STATE ---
		var speed_v_sq: float = vel.length_squared()
		if speed_v_sq > _VEL_EPS_SQ:
			var speed_v: float = sqrt(speed_v_sq)
			var eff_decel_rate: float = _ROLL_DECEL
			if speed_v < ROLL_SETTLE_SPEED:
				var settle_t: float = 1.0 - (speed_v / ROLL_SETTLE_SPEED)
				eff_decel_rate *= 1.0 + (ROLL_SETTLE_MAX_MULT - 1.0) * settle_t
			var decel: float = eff_decel_rate * remaining_dt
			if speed_v <= decel:
				vel = Vector2.ZERO
				ang.x = 0.0
				ang.y = 0.0
			else:
				vel *= (speed_v - decel) / speed_v
				# Enforce exact pure rolling constraint: u = 0 => wx = vy / R, wy = -vx / R
				ang.x = vel.y * _INV_BALL_RADIUS
				ang.y = -vel.x * _INV_BALL_RADIUS
		else:
			vel = Vector2.ZERO
			ang.x = 0.0
			ang.y = 0.0

	# --- VERTICAL SPIN (wz) DECAY ---
	var wz: float = ang.z
	if absf(wz) > SPIN_EPSILON:
		var wz_sign: float = signf(wz)
		var wz_mult: float = STATIONARY_SPIN_DECAY_MULT if (vel.x == 0.0 and vel.y == 0.0) else 1.0
		var new_wz: float = wz - wz_sign * _ALPHA_Z_MAG * wz_mult * dt
		ang.z = 0.0 if signf(new_wz) != wz_sign else new_wz
	else:
		ang.z = 0.0

	ball.velocity = vel
	ball.angular_velocity = ang


static func _resolve_ball_collision_swept(
	b1: BallState,
	b2: BallState,
	delta: Vector2,
	dsq: float,
	dt: float,
	events: StepEvents
) -> bool:
	var v1: Vector2 = b1.velocity
	var v2: Vector2 = b2.velocity
	var rv: Vector2 = v2 - v1

	# Case A: Already overlapping at start of sub-step
	if dsq < _MIN_DIST_SQ:
		var dist: float = sqrt(dsq)
		var normal: Vector2 = delta / dist if dist > 1e-8 else Vector2.RIGHT
		var overlap: float = BALL_DIAMETER - dist
		var correction: Vector2 = normal * (overlap * 0.5)
		b1.position -= correction
		b2.position += correction

		var vel_n: float = rv.dot(normal)
		if vel_n >= 0.0:
			return false

		_apply_ball_collision_impulse(b1, b2, normal, vel_n)
		if events != null:
			events.ball_collisions.append({
				"a": b1.id,
				"b": b2.id,
				"pos": (b1.position + b2.position) * 0.5,
				"contact_a": b1.position,
				"contact_b": b2.position,
				"speed": -vel_n,
			})
		return true

	# Case B: Swept continuous time-of-impact t_hit in [0, dt]
	# Solve |delta + rv * t|^2 = BALL_DIAMETER^2
	var b_dot: float = delta.x * rv.x + delta.y * rv.y
	if b_dot >= 0.0:
		return false # Separating

	var a_dot: float = rv.x * rv.x + rv.y * rv.y
	if a_dot < 1e-12:
		return false

	var c_val: float = dsq - _MIN_DIST_SQ
	var disc: float = b_dot * b_dot - a_dot * c_val
	if disc < 0.0:
		return false

	var t_hit: float = (-b_dot - sqrt(disc)) / a_dot
	if t_hit < 0.0 or t_hit > dt:
		return false

	# Exact contact positions at t_hit
	var p1_hit: Vector2 = b1.position + v1 * t_hit
	var p2_hit: Vector2 = b2.position + v2 * t_hit
	var hit_delta: Vector2 = p2_hit - p1_hit
	var hit_dist: float = hit_delta.length()
	var normal: Vector2 = hit_delta / hit_dist if hit_dist > 1e-8 else Vector2.RIGHT

	var vel_n: float = rv.dot(normal)
	if vel_n >= 0.0:
		return false

	_apply_ball_collision_impulse(b1, b2, normal, vel_n)

	# Rewind base position by post-throw new_v * t_hit so end-of-substep (pos += new_v * dt)
	# lands at the exact continuous position p_hit + new_v * (dt - t_hit)
	b1.position = p1_hit - b1.velocity * t_hit
	b2.position = p2_hit - b2.velocity * t_hit

	if events != null:
		events.ball_collisions.append({
			"a": b1.id,
			"b": b2.id,
			"pos": (p1_hit + p2_hit) * 0.5,
			"contact_a": p1_hit,
			"contact_b": p2_hit,
			"speed": -vel_n,
		})
	return true


## Applies normal restitution + clamped 2D Coulomb friction (CIT/SIT throw, side-spin gearing,
## and follow/draw spin transfer) between two colliding equal spheres along unit `normal` (b1 -> b2).
static func _apply_ball_collision_impulse(
	b1: BallState,
	b2: BallState,
	normal: Vector2,
	vel_n: float
) -> void:
	var j_n_v: float = -(1.0 + BALL_RESTITUTION) * 0.5 * vel_n
	var v1: Vector2 = b1.velocity
	var v2: Vector2 = b2.velocity
	var tx: float = -normal.y
	var ty: float = normal.x

	var w1: Vector3 = b1.angular_velocity
	var w2: Vector3 = b2.angular_velocity
	var v_rel_t: float = ((v2.x - v1.x) * tx + (v2.y - v1.y) * ty) - BALL_RADIUS * (w1.z + w2.z)
	var w1_t: float = w1.x * tx + w1.y * ty
	var w2_t: float = w2.x * tx + w2.y * ty
	var v_rel_z: float = BALL_RADIUS * (w1_t + w2_t)

	# Unclamped stopping impulses for two equal solid spheres (K_eff = 7 / m)
	var jt: float = -BALL_MASS * v_rel_t / 7.0
	var jz: float = -BALL_MASS * v_rel_z / 7.0
	var j_max: float = BALL_BALL_FRICTION * (BALL_MASS * j_n_v)
	var j_tan_sq: float = jt * jt + jz * jz
	if j_tan_sq > j_max * j_max and j_tan_sq > 1e-24:
		var scale_f: float = j_max / sqrt(j_tan_sq)
		jt *= scale_f
		jz *= scale_f

	var jt_v: float = jt * _INV_BALL_MASS
	b1.velocity = Vector2(v1.x - normal.x * j_n_v - tx * jt_v, v1.y - normal.y * j_n_v - ty * jt_v)
	b2.velocity = Vector2(v2.x + normal.x * j_n_v + tx * jt_v, v2.y + normal.y * j_n_v + ty * jt_v)

	var dw_z: float = -(jt * _BALL_R_OVER_MOI)
	var dw_xy: float = jz * _BALL_R_OVER_MOI
	b1.angular_velocity = Vector3(w1.x + tx * dw_xy, w1.y + ty * dw_xy, w1.z + dw_z)
	b2.angular_velocity = Vector3(w2.x + tx * dw_xy, w2.y + ty * dw_xy, w2.z + dw_z)


static func _resolve_rail_collisions(ball: BallState, bounds: Rect2, events: StepEvents) -> void:
	var min_x: float = bounds.position.x + BALL_RADIUS
	var max_x: float = bounds.end.x - BALL_RADIUS
	var min_y: float = bounds.position.y + BALL_RADIUS
	var max_y: float = bounds.end.y - BALL_RADIUS

	if ball.position.x < min_x:
		ball.position.x = min_x
		_apply_rail_impulse(ball, Vector2.RIGHT, events)
	elif ball.position.x > max_x:
		ball.position.x = max_x
		_apply_rail_impulse(ball, Vector2.LEFT, events)

	if ball.position.y < min_y:
		ball.position.y = min_y
		_apply_rail_impulse(ball, Vector2.DOWN, events)
	elif ball.position.y > max_y:
		ball.position.y = max_y
		_apply_rail_impulse(ball, Vector2.UP, events)


static func _resolve_obstacle_collisions(ball: BallState, obstacles: Array[Rect2], events: StepEvents) -> void:
	for rect in obstacles:
		var closest_x: float = clampf(ball.position.x, rect.position.x, rect.end.x)
		var closest_y: float = clampf(ball.position.y, rect.position.y, rect.end.y)
		var dx: float = ball.position.x - closest_x
		var dy: float = ball.position.y - closest_y
		var dist_sq: float = dx * dx + dy * dy
		if dist_sq < BALL_RADIUS * BALL_RADIUS:
			var normal: Vector2
			var overlap: float
			if dist_sq > 1e-10:
				var dist: float = sqrt(dist_sq)
				normal = Vector2(dx / dist, dy / dist)
				overlap = BALL_RADIUS - dist
			else:
				normal = Vector2.UP
				overlap = BALL_RADIUS
			ball.position += normal * overlap
			_apply_rail_impulse(ball, normal, events, false, true)


static func _apply_rail_impulse(
	ball: BallState,
	normal: Vector2,
	events: StepEvents,
	is_pocket_facing: bool = false,
	is_obstacle: bool = false
) -> void:
	var v_n: float = ball.velocity.dot(normal)
	if v_n >= 0.0:
		return

	# Right-handed tangent such that normal x tangent = +Z
	var tangent: Vector2 = Vector2(-normal.y, normal.x)
	var v_t: float = ball.velocity.dot(tangent)

	# Speed-dependent viscoelastic cushion restitution
	var e_rail: float = lerpf(
		RAIL_RESTITUTION_SOFT,
		RAIL_RESTITUTION_HARD,
		clampf(-v_n / RAIL_RESTITUTION_SPEED_REF, 0.0, 1.0)
	)

	# 1. Normal impulse + 3D cushion-nose roll torque (r_c = -R*n - h_nose*z)
	var j_n: float = -(1.0 + e_rail) * BALL_MASS * v_n
	ball.velocity += normal * (j_n * _INV_BALL_MASS)
	var nose_roll_delta: float = -(j_n * _NOSE_H_OVER_MOI)
	ball.angular_velocity.x += tangent.x * nose_roll_delta
	ball.angular_velocity.y += tangent.y * nose_roll_delta

	# 2. Tangential rail friction coupling side English (wz) and oblique roll (w_n = w_xy . n)
	var w_n: float = ball.angular_velocity.x * normal.x + ball.angular_velocity.y * normal.y
	var v_ct: float = v_t - BALL_RADIUS * ball.angular_velocity.z + RAIL_NOSE_HEIGHT * w_n
	var j_t_max: float = RAIL_FRICTION * j_n
	var j_t_stop: float = -(v_ct * BALL_MASS) / _RAIL_TANGENT_DENOM
	var j_t: float = clampf(j_t_stop, -j_t_max, j_t_max)

	ball.velocity += tangent * (j_t * _INV_BALL_MASS)
	ball.angular_velocity.z -= j_t * _BALL_R_OVER_MOI
	var nose_oblique_delta: float = j_t * _NOSE_H_OVER_MOI
	ball.angular_velocity.x += normal.x * nose_oblique_delta
	ball.angular_velocity.y += normal.y * nose_oblique_delta

	if events != null:
		events.rail_collisions.append({
			"ball": ball.id,
			"pos": ball.position - normal * BALL_RADIUS,
			"normal": normal,
			"speed": -v_n,
			"is_pocket_facing": is_pocket_facing,
			"is_obstacle": is_obstacle,
		})


static func _check_pockets(
	ball: BallState,
	pockets: PackedVector2Array,
	pocket_radius: float,
	events: StepEvents
) -> bool:
	var r_sq: float = pocket_radius * pocket_radius
	for i in range(pockets.size()):
		if ball.position.distance_squared_to(pockets[i]) <= r_sq:
			var entry_vel: Vector2 = ball.velocity
			ball.is_pocketed = true
			ball.pocketed_in_id = i
			ball.reset_motion()
			if events != null:
				events.pocketed_balls.append({
					"ball": ball.id,
					"pocket_id": i,
					"velocity": entry_vel,
				})
			return true
	return false


static func _integrate_orientation(ball: BallState, dt: float) -> void:
	var w: Vector3 = ball.angular_velocity
	var w_len: float = w.length()
	if w_len > 1e-6:
		var dq := Quaternion(w / w_len, w_len * VISUAL_ROLL_SCALE * dt)
		ball.orientation = (dq * ball.orientation).normalized()


static func are_all_balls_asleep(balls: Array[BallState]) -> bool:
	for b in balls:
		if not b.is_asleep():
			return false
	return true
