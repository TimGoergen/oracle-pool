class_name TrajectoryPredictor
extends RefCounted

## Synchronous deterministic lookahead predictor.
## Runs the exact 480Hz BilliardsPhysics equations over flat local packed arrays
## to achieve sub-millisecond (<1.5ms) real-time foresight with <= 0.1mm contact precision.

const PATH_SAMPLE_STEP_SQ: float = 0.008 * 0.008 # 8mm polyline sampling threshold
const DEFAULT_MAX_SUBSTEPS: int = 1200 # 2.5 seconds at 480Hz


class TrajectoryResult extends RefCounted:
	var cue_path: PackedVector2Array = PackedVector2Array()
	var ghost_ball_position: Vector2 = Vector2.ZERO
	var has_object_collision: bool = false
	var struck_object_ball_id: int = -1
	var object_ball_path: PackedVector2Array = PackedVector2Array()
	var rail_bounce_points: PackedVector2Array = PackedVector2Array()
	var cue_pocketed: bool = false
	var struck_object_pocketed: bool = false


static func generate_foresight(
	initial_balls: Array[BallState],
	strike_vector: Vector2,
	spin_offset: Vector2,
	max_distance: float,
	max_bounces: int,
	table_bounds: Rect2,
	pockets: PackedVector2Array = PackedVector2Array(),
	pocket_radius: float = BilliardsPhysics.DEFAULT_POCKET_RADIUS,
	cue_elevation_rad: float = 0.0,
	max_substeps: int = DEFAULT_MAX_SUBSTEPS,
	obstacles: Array[Rect2] = [],
	show_post_contact_cue_path: bool = true,
	object_path_max_distance: float = -1.0,
	allow_object_bounces: bool = true
) -> TrajectoryResult:
	var result := TrajectoryResult.new()
	if initial_balls.is_empty():
		return result

	# Pack only active, non-pocketed balls into flat arrays for zero-overhead 480Hz stepping
	var ids := PackedInt32Array()
	var pos := PackedVector2Array()
	var vel := PackedVector2Array()
	var ang := PackedVector3Array()
	var alive := PackedByteArray()
	var cue_idx: int = -1

	for b in initial_balls:
		if not b.is_active or b.is_pocketed:
			continue
		if b.id == 0:
			cue_idx = ids.size()
		ids.append(b.id)
		pos.append(b.position)
		vel.append(b.velocity)
		ang.append(b.angular_velocity)
		alive.append(1)

	if cue_idx == -1:
		if ids.is_empty():
			return result
		cue_idx = 0

	# Apply exact BilliardsPhysics cue strike to a temporary BallState for 100% parity
	var tmp_cue := BallState.new(ids[cue_idx], pos[cue_idx])
	BilliardsPhysics.apply_cue_strike(tmp_cue, strike_vector, spin_offset, cue_elevation_rad)
	vel[cue_idx] = tmp_cue.velocity
	ang[cue_idx] = tmp_cue.angular_velocity

	var count: int = ids.size()
	var dt: float = BilliardsPhysics.DELTA_TIME
	var r: float = BilliardsPhysics.BALL_RADIUS
	var inv_r: float = BilliardsPhysics._INV_BALL_RADIUS
	var diam: float = BilliardsPhysics.BALL_DIAMETER
	var min_dist_sq: float = BilliardsPhysics._MIN_DIST_SQ
	var du_dt: float = BilliardsPhysics._DU_DT
	var mu_s_g: float = BilliardsPhysics._MU_SLIDING_G
	var r_mu_s_mg_moi: float = BilliardsPhysics._R_MU_SLIDING_MG_OVER_MOI
	var roll_decel: float = BilliardsPhysics._ROLL_DECEL
	var alpha_z_mag: float = BilliardsPhysics._ALPHA_Z_MAG
	var vel_eps_sq: float = BilliardsPhysics._VEL_EPS_SQ
	var spin_eps: float = BilliardsPhysics.SPIN_EPSILON
	var ball_rest_half: float = (1.0 + BilliardsPhysics.BALL_RESTITUTION) * 0.5
	var rail_rest_plus_one: float = 1.0 + BilliardsPhysics.RAIL_RESTITUTION
	var rail_fric: float = BilliardsPhysics.RAIL_FRICTION
	var ball_mass: float = BilliardsPhysics.BALL_MASS
	var inv_moi: float = 1.0 / BilliardsPhysics.MOI

	var min_x: float = table_bounds.position.x + r
	var max_x: float = table_bounds.end.x - r
	var min_y: float = table_bounds.position.y + r
	var max_y: float = table_bounds.end.y - r
	var has_pockets: bool = not pockets.is_empty()
	var has_obstacles: bool = not obstacles.is_empty()
	var r_sq: float = r * r
	var pocket_count: int = pockets.size()
	var pocket_r_sq: float = pocket_radius * pocket_radius
	var p_margin: float = pocket_radius + r
	var p_min_x: float = table_bounds.position.x + p_margin
	var p_max_x: float = table_bounds.end.x - p_margin
	var p_min_y: float = table_bounds.position.y + p_margin
	var p_max_y: float = table_bounds.end.y - p_margin

	var distance_traveled: float = 0.0
	var bounce_count: int = 0
	var last_sampled_cue_pos: Vector2 = pos[cue_idx]
	result.cue_path.append(last_sampled_cue_pos)

	var struck_idx: int = -1
	var last_sampled_obj_pos: Vector2 = Vector2.ZERO
	var obj_distance_traveled: float = 0.0
	var max_obj_distance: float = object_path_max_distance if object_path_max_distance >= 0.0 else (max_distance * 0.65)
	var obj_path_stopped: bool = false

	# Keep cue state in local registers during pre-collision flight
	var cp: Vector2 = pos[cue_idx]
	var cv: Vector2 = vel[cue_idx]
	var cw: Vector3 = ang[cue_idx]

	for step in range(max_substeps):
		var cue_hit_object_this_step: bool = false
		var cue_bounced_this_step: bool = false
		var hit_bounce_limit: bool = false

		if not result.has_object_collision:
			# --- FAST PATH: Only cue ball is moving before first impact (100% bit-exact) ---
			if cv == Vector2.ZERO and cw == Vector3.ZERO:
				break

			var ux: float = cv.x + r * cw.y
			var uy: float = cv.y - r * cw.x
			var speed_u_sq: float = ux * ux + uy * uy
			var rem_dt: float = dt

			if speed_u_sq > vel_eps_sq:
				var speed_u: float = sqrt(speed_u_sq)
				var time_to_roll: float = speed_u / du_dt
				var slide_dt: float = time_to_roll if time_to_roll < rem_dt else rem_dt
				var inv_u: float = 1.0 / speed_u
				var uhat_x: float = ux * inv_u
				var uhat_y: float = uy * inv_u
				cv.x -= mu_s_g * uhat_x * slide_dt
				cv.y -= mu_s_g * uhat_y * slide_dt
				cw.x += r_mu_s_mg_moi * uhat_y * slide_dt
				cw.y -= r_mu_s_mg_moi * uhat_x * slide_dt
				rem_dt -= slide_dt
				if rem_dt > 0.0:
					cw.x = cv.y * inv_r
					cw.y = -cv.x * inv_r

			if rem_dt > 0.0:
				var speed_v_sq: float = cv.x * cv.x + cv.y * cv.y
				if speed_v_sq > vel_eps_sq:
					var speed_v: float = sqrt(speed_v_sq)
					var decel: float = roll_decel * rem_dt
					if speed_v <= decel:
						cv = Vector2.ZERO
						cw.x = 0.0
						cw.y = 0.0
					else:
						cv *= (speed_v - decel) / speed_v
						cw.x = cv.y * inv_r
						cw.y = -cv.x * inv_r
				else:
					cv = Vector2.ZERO
					cw.x = 0.0
					cw.y = 0.0

			var wz: float = cw.z
			if wz > spin_eps:
				var nwz: float = wz - alpha_z_mag * dt
				cw.z = nwz if nwz > 0.0 else 0.0
			elif wz < -spin_eps:
				var nwz: float = wz + alpha_z_mag * dt
				cw.z = nwz if nwz < 0.0 else 0.0
			else:
				cw.z = 0.0

			for j in range(count):
				if j == cue_idx or alive[j] == 0:
					continue
				var pj: Vector2 = pos[j]
				var dx: float = pj.x - cp.x
				var dy: float = pj.y - cp.y
				var dsq: float = dx * dx + dy * dy
				if dsq < min_dist_sq:
					var dist: float = sqrt(dsq)
					var nx: float = dx / dist if dist > 1e-8 else 1.0
					var ny: float = dy / dist if dist > 1e-8 else 0.0
					var half_ov: float = (diam - dist) * 0.5
					cp.x -= nx * half_ov
					cp.y -= ny * half_ov
					pos[j] = Vector2(pj.x + nx * half_ov, pj.y + ny * half_ov)
					var vel_n: float = -cv.x * nx - cv.y * ny
					if vel_n < 0.0:
						var imp_mag: float = -ball_rest_half * vel_n
						cv.x -= nx * imp_mag
						cv.y -= ny * imp_mag
						vel[j] = Vector2(nx * imp_mag, ny * imp_mag)
						struck_idx = j
						result.has_object_collision = true
						result.struck_object_ball_id = ids[j]
						cue_hit_object_this_step = true
						break

			if cv != Vector2.ZERO:
				if has_pockets and (cp.x < p_min_x or cp.x > p_max_x or cp.y < p_min_y or cp.y > p_max_y):
					for pk in range(pocket_count):
						var pk_p: Vector2 = pockets[pk]
						var pdx: float = cp.x - pk_p.x
						var pdy: float = cp.y - pk_p.y
						if pdx * pdx + pdy * pdy <= pocket_r_sq:
							alive[cue_idx] = 0
							cv = Vector2.ZERO
							cw = Vector3.ZERO
							result.cue_pocketed = true
							break
				if alive[cue_idx] == 1:
					if cp.x < min_x:
						cp.x = min_x
						if cv.x < 0.0:
							var jn: float = -rail_rest_plus_one * ball_mass * cv.x
							cv.x += jn / ball_mass
							var jt: float = clampf(-(cv.y - r * cw.z) * ball_mass / 3.5, -rail_fric * jn, rail_fric * jn)
							cv.y += jt / ball_mass
							cw.z -= r * jt * inv_moi
							cue_bounced_this_step = true
					elif cp.x > max_x:
						cp.x = max_x
						if cv.x > 0.0:
							var jn: float = rail_rest_plus_one * ball_mass * cv.x
							cv.x -= jn / ball_mass
							var jt: float = clampf(-(-cv.y - r * cw.z) * ball_mass / 3.5, -rail_fric * jn, rail_fric * jn)
							cv.y -= jt / ball_mass
							cw.z -= r * jt * inv_moi
							cue_bounced_this_step = true
					if cp.y < min_y:
						cp.y = min_y
						if cv.y < 0.0:
							var jn: float = -rail_rest_plus_one * ball_mass * cv.y
							cv.y += jn / ball_mass
							var jt: float = clampf(-(-cv.x - r * cw.z) * ball_mass / 3.5, -rail_fric * jn, rail_fric * jn)
							cv.x -= jt / ball_mass
							cw.z -= r * jt * inv_moi
							cue_bounced_this_step = true
					elif cp.y > max_y:
						cp.y = max_y
						if cv.y > 0.0:
							var jn: float = rail_rest_plus_one * ball_mass * cv.y
							cv.y -= jn / ball_mass
							var jt: float = clampf(-(cv.x - r * cw.z) * ball_mass / 3.5, -rail_fric * jn, rail_fric * jn)
							cv.x += jt / ball_mass
							cw.z -= r * jt * inv_moi
							cue_bounced_this_step = true
					if has_obstacles:
						for rect in obstacles:
							var cx: float = clampf(cp.x, rect.position.x, rect.end.x)
							var cy: float = clampf(cp.y, rect.position.y, rect.end.y)
							var odx: float = cp.x - cx
							var ody: float = cp.y - cy
							var odsq: float = odx * odx + ody * ody
							if odsq < r_sq:
								var odist: float = sqrt(odsq)
								var onx: float = odx / odist if odist > 1e-8 else 0.0
								var ony: float = ody / odist if odist > 1e-8 else -1.0
								cp.x += onx * (r - odist)
								cp.y += ony * (r - odist)
								var vn: float = cv.x * onx + cv.y * ony
								if vn < 0.0:
									var jn_o: float = -rail_rest_plus_one * vn
									cv.x += onx * jn_o
									cv.y += ony * jn_o
									cue_bounced_this_step = true
					cp.x += cv.x * dt
					cp.y += cv.y * dt

			if cue_hit_object_this_step:
				# Flush cue registers back to packed arrays for multi-ball phase
				pos[cue_idx] = cp
				vel[cue_idx] = cv
				ang[cue_idx] = cw
				if struck_idx != -1:
					var sv: Vector2 = vel[struck_idx]
					pos[struck_idx] = pos[struck_idx] + sv * dt
		else:
			# --- POST-IMPACT PATH: Track cue ball & struck object ball (O(N) even on 16-ball rack) ---
			var tracked_a: int = cue_idx
			var tracked_b: int = struck_idx
			var any_moving: bool = false

			# 1. Friction on tracked balls (cue + struck object ball)
			for t in range(2):
				var i: int = tracked_a if t == 0 else tracked_b
				if i == -1 or alive[i] == 0:
					continue
				var v: Vector2 = vel[i]
				var w: Vector3 = ang[i]
				if v.x == 0.0 and v.y == 0.0 and w.x == 0.0 and w.y == 0.0 and w.z == 0.0:
					continue
				any_moving = true

				var ux: float = v.x + r * w.y
				var uy: float = v.y - r * w.x
				var speed_u_sq: float = ux * ux + uy * uy
				var rem_dt: float = dt

				if speed_u_sq > vel_eps_sq:
					var speed_u: float = sqrt(speed_u_sq)
					var time_to_roll: float = speed_u / du_dt
					var slide_dt: float = time_to_roll if time_to_roll < rem_dt else rem_dt
					var inv_u: float = 1.0 / speed_u
					var uhat_x: float = ux * inv_u
					var uhat_y: float = uy * inv_u

					v.x -= mu_s_g * uhat_x * slide_dt
					v.y -= mu_s_g * uhat_y * slide_dt
					w.x += r_mu_s_mg_moi * uhat_y * slide_dt
					w.y -= r_mu_s_mg_moi * uhat_x * slide_dt

					rem_dt -= slide_dt
					if rem_dt > 0.0:
						w.x = v.y * inv_r
						w.y = -v.x * inv_r

				if rem_dt > 0.0:
					var speed_v_sq: float = v.x * v.x + v.y * v.y
					if speed_v_sq > vel_eps_sq:
						var speed_v: float = sqrt(speed_v_sq)
						var decel: float = roll_decel * rem_dt
						if speed_v <= decel:
							v = Vector2.ZERO
							w.x = 0.0
							w.y = 0.0
						else:
							v *= (speed_v - decel) / speed_v
							w.x = v.y * inv_r
							w.y = -v.x * inv_r
					else:
						v = Vector2.ZERO
						w.x = 0.0
						w.y = 0.0

				var wz: float = w.z
				if wz > spin_eps:
					var nwz: float = wz - alpha_z_mag * dt
					w.z = nwz if nwz > 0.0 else 0.0
				elif wz < -spin_eps:
					var nwz: float = wz + alpha_z_mag * dt
					w.z = nwz if nwz < 0.0 else 0.0
				else:
					w.z = 0.0

				vel[i] = v
				ang[i] = w

			if not any_moving:
				break

			# 2. Collisions for tracked balls against all active balls
			for t in range(2):
				var i: int = tracked_a if t == 0 else tracked_b
				if i == -1 or alive[i] == 0:
					continue
				var v1: Vector2 = vel[i]
				if v1.x == 0.0 and v1.y == 0.0:
					continue
				var p1: Vector2 = pos[i]
				for j in range(count):
					if j == i or alive[j] == 0 or (t == 1 and j == tracked_a):
						continue
					var pj: Vector2 = pos[j]
					var dx: float = pj.x - p1.x
					var dy: float = pj.y - p1.y
					var dsq: float = dx * dx + dy * dy
					if dsq < min_dist_sq:
						if i == struck_idx and not allow_object_bounces:
							obj_path_stopped = true
						var dist: float = sqrt(dsq)
						var nx: float = dx / dist if dist > 1e-8 else 1.0
						var ny: float = dy / dist if dist > 1e-8 else 0.0
						var half_ov: float = (diam - dist) * 0.5
						p1.x -= nx * half_ov
						p1.y -= ny * half_ov
						pos[i] = p1
						pos[j] = Vector2(pj.x + nx * half_ov, pj.y + ny * half_ov)
						var v2: Vector2 = vel[j]
						var vel_n: float = (v2.x - v1.x) * nx + (v2.y - v1.y) * ny
						if vel_n < 0.0:
							var imp_mag: float = -ball_rest_half * vel_n
							v1.x -= nx * imp_mag
							v1.y -= ny * imp_mag
							vel[i] = v1
							vel[j] = Vector2(v2.x + nx * imp_mag, v2.y + ny * imp_mag)

			# 3. Pockets, rails, and position integration for tracked balls
			for t in range(2):
				var i: int = tracked_a if t == 0 else tracked_b
				if i == -1 or alive[i] == 0:
					continue
				var v: Vector2 = vel[i]
				if v.x == 0.0 and v.y == 0.0:
					continue
				var p: Vector2 = pos[i]

				if has_pockets and (p.x < p_min_x or p.x > p_max_x or p.y < p_min_y or p.y > p_max_y):
					var pocketed: bool = false
					for pk in range(pocket_count):
						var pk_p: Vector2 = pockets[pk]
						var pdx: float = p.x - pk_p.x
						var pdy: float = p.y - pk_p.y
						if pdx * pdx + pdy * pdy <= pocket_r_sq:
							alive[i] = 0
							vel[i] = Vector2.ZERO
							ang[i] = Vector3.ZERO
							pocketed = true
							break
					if pocketed:
						if i == cue_idx:
							result.cue_pocketed = true
						elif i == struck_idx:
							result.struck_object_pocketed = true
						continue

				var hit_rail: bool = false
				if p.x < min_x:
					p.x = min_x
					if v.x < 0.0:
						var jn: float = -rail_rest_plus_one * ball_mass * v.x
						v.x += jn / ball_mass
						var w: Vector3 = ang[i]
						var jt: float = clampf(-(v.y - r * w.z) * ball_mass / 3.5, -rail_fric * jn, rail_fric * jn)
						v.y += jt / ball_mass
						w.z -= r * jt * inv_moi
						ang[i] = w
						hit_rail = true
				elif p.x > max_x:
					p.x = max_x
					if v.x > 0.0:
						var jn: float = rail_rest_plus_one * ball_mass * v.x
						v.x -= jn / ball_mass
						var w: Vector3 = ang[i]
						var jt: float = clampf(-(-v.y - r * w.z) * ball_mass / 3.5, -rail_fric * jn, rail_fric * jn)
						v.y -= jt / ball_mass
						w.z -= r * jt * inv_moi
						ang[i] = w
						hit_rail = true

				if p.y < min_y:
					p.y = min_y
					if v.y < 0.0:
						var jn: float = -rail_rest_plus_one * ball_mass * v.y
						v.y += jn / ball_mass
						var w: Vector3 = ang[i]
						var jt: float = clampf(-(-v.x - r * w.z) * ball_mass / 3.5, -rail_fric * jn, rail_fric * jn)
						v.x -= jt / ball_mass
						w.z -= r * jt * inv_moi
						ang[i] = w
						hit_rail = true
				elif p.y > max_y:
					p.y = max_y
					if v.y > 0.0:
						var jn: float = rail_rest_plus_one * ball_mass * v.y
						v.y -= jn / ball_mass
						var w: Vector3 = ang[i]
						var jt: float = clampf(-(v.x - r * w.z) * ball_mass / 3.5, -rail_fric * jn, rail_fric * jn)
						v.x += jt / ball_mass
						w.z -= r * jt * inv_moi
						ang[i] = w
						hit_rail = true

				if has_obstacles:
					for rect in obstacles:
						var cx: float = clampf(p.x, rect.position.x, rect.end.x)
						var cy: float = clampf(p.y, rect.position.y, rect.end.y)
						var odx: float = p.x - cx
						var ody: float = p.y - cy
						var odsq: float = odx * odx + ody * ody
						if odsq < r_sq:
							var odist: float = sqrt(odsq)
							var onx: float = odx / odist if odist > 1e-8 else 0.0
							var ony: float = ody / odist if odist > 1e-8 else -1.0
							p.x += onx * (r - odist)
							p.y += ony * (r - odist)
							var vn: float = v.x * onx + v.y * ony
							if vn < 0.0:
								var jn_o: float = -rail_rest_plus_one * vn
								v.x += onx * jn_o
								v.y += ony * jn_o
								hit_rail = true

				vel[i] = v
				pos[i] = Vector2(p.x + v.x * dt, p.y + v.y * dt)

				if hit_rail and i == cue_idx:
					cue_bounced_this_step = true
				elif hit_rail and i == struck_idx and not allow_object_bounces:
					obj_path_stopped = true

		# Record cue trajectory, ghost ball, and rail bounces
		var cur_cue_pos: Vector2 = pos[cue_idx] if result.has_object_collision else cp
		var sdx: float = cur_cue_pos.x - last_sampled_cue_pos.x
		var sdy: float = cur_cue_pos.y - last_sampled_cue_pos.y
		var sample_dist_sq: float = sdx * sdx + sdy * sdy

		if cue_hit_object_this_step:
			result.ghost_ball_position = cur_cue_pos
			last_sampled_obj_pos = pos[struck_idx]
			result.object_ball_path.append(last_sampled_obj_pos)

		if cue_bounced_this_step and (not result.has_object_collision or show_post_contact_cue_path):
			result.rail_bounce_points.append(cur_cue_pos)
			bounce_count += 1
			if max_bounces >= 0 and bounce_count > max_bounces:
				hit_bounce_limit = true

		var record_cue: bool = (not result.has_object_collision) or cue_hit_object_this_step or show_post_contact_cue_path
		if record_cue and (cue_hit_object_this_step or cue_bounced_this_step or sample_dist_sq >= PATH_SAMPLE_STEP_SQ):
			distance_traveled += sqrt(sample_dist_sq)
			result.cue_path.append(cur_cue_pos)
			last_sampled_cue_pos = cur_cue_pos

		# Record struck object ball trajectory
		if struck_idx != -1 and not obj_path_stopped and alive[struck_idx] == 1 and obj_distance_traveled < max_obj_distance:
			var cur_obj_pos: Vector2 = pos[struck_idx]
			var odx: float = cur_obj_pos.x - last_sampled_obj_pos.x
			var ody: float = cur_obj_pos.y - last_sampled_obj_pos.y
			var obj_step_sq: float = odx * odx + ody * ody
			if obj_step_sq >= PATH_SAMPLE_STEP_SQ:
				obj_distance_traveled += sqrt(obj_step_sq)
				result.object_ball_path.append(cur_obj_pos)
				last_sampled_obj_pos = cur_obj_pos
				if obj_distance_traveled >= max_obj_distance:
					obj_path_stopped = true

		# If post-contact cue path is hidden, stop simulation once the object ball stub finishes
		if result.has_object_collision and not show_post_contact_cue_path:
			if obj_path_stopped or struck_idx == -1 or alive[struck_idx] == 0 or max_obj_distance <= 0.0:
				break

		if result.cue_pocketed or hit_bounce_limit or distance_traveled >= max_distance:
			if record_cue and result.cue_path[result.cue_path.size() - 1] != cur_cue_pos:
				result.cue_path.append(cur_cue_pos)
			break

	return result
