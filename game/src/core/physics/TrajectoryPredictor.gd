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
	var cue_pocket_pos: Vector2 = Vector2.ZERO
	var struck_object_pocketed: bool = false
	var struck_object_pocket_pos: Vector2 = Vector2.ZERO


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
	var swept_broad_sq: float = BilliardsPhysics._SWEPT_BROAD_SQ
	var du_dt: float = BilliardsPhysics._DU_DT
	var mu_s_g: float = BilliardsPhysics._MU_SLIDING_G
	var r_mu_s_mg_moi: float = BilliardsPhysics._R_MU_SLIDING_MG_OVER_MOI
	var roll_decel: float = BilliardsPhysics._ROLL_DECEL
	var roll_settle_speed: float = BilliardsPhysics.ROLL_SETTLE_SPEED
	var roll_settle_extra: float = BilliardsPhysics.ROLL_SETTLE_MAX_MULT - 1.0
	var alpha_z_mag: float = BilliardsPhysics._ALPHA_Z_MAG
	var stat_spin_mult: float = BilliardsPhysics.STATIONARY_SPIN_DECAY_MULT
	var vel_eps_sq: float = BilliardsPhysics._VEL_EPS_SQ
	var spin_eps: float = BilliardsPhysics.SPIN_EPSILON

	var min_x: float = table_bounds.position.x + r
	var max_x: float = table_bounds.end.x - r
	var min_y: float = table_bounds.position.y + r
	var max_y: float = table_bounds.end.y - r
	var has_pockets: bool = not pockets.is_empty()
	var has_obstacles: bool = not obstacles.is_empty()
	var r_sq: float = r * r
	var pocket_count: int = pockets.size()
	var pocket_r_sq: float = pocket_radius * pocket_radius
	var p_margin: float = maxf(r + 0.022, pocket_radius - BilliardsPhysics.CORNER_POCKET_RECESS + 0.005)
	var p_min_x: float = table_bounds.position.x + p_margin
	var p_max_x: float = table_bounds.end.x - p_margin
	var p_min_y: float = table_bounds.position.y + p_margin
	var p_max_y: float = table_bounds.end.y - p_margin
	var mid_y: float = (table_bounds.position.y + table_bounds.end.y) * 0.5
	var corner_jaw_off: float = BilliardsPhysics.CORNER_JAW_OFFSET
	var side_jaw_off: float = BilliardsPhysics.SIDE_JAW_OFFSET
	var facings: PackedVector2Array = BilliardsPhysics.get_pocket_facings(table_bounds) if has_pockets else PackedVector2Array()
	var facing_pair_count: int = facings.size() >> 1

	var distance_traveled: float = 0.0
	var bounce_count: int = 0
	var last_sampled_cue_pos: Vector2 = pos[cue_idx]
	result.cue_path.append(last_sampled_cue_pos)

	var struck_idx: int = -1
	var last_sampled_obj_pos: Vector2 = Vector2.ZERO
	var obj_distance_traveled: float = 0.0
	var max_obj_distance: float = object_path_max_distance if object_path_max_distance >= 0.0 else (max_distance * 0.65)
	var obj_path_stopped: bool = false

	# Precompute AABB of all stationary object balls (expanded by swept broad-phase radius)
	# so open-felt pre-impact sub-steps skip the inner ball-pair loop in O(1).
	var swept_broad_r: float = sqrt(swept_broad_sq)
	var obj_min_x: float = 1e9
	var obj_max_x: float = -1e9
	var obj_min_y: float = 1e9
	var obj_max_y: float = -1e9
	for k in range(count):
		if k == cue_idx:
			continue
		var pk_pos: Vector2 = pos[k]
		if pk_pos.x < obj_min_x: obj_min_x = pk_pos.x
		if pk_pos.x > obj_max_x: obj_max_x = pk_pos.x
		if pk_pos.y < obj_min_y: obj_min_y = pk_pos.y
		if pk_pos.y > obj_max_y: obj_max_y = pk_pos.y
	obj_min_x -= swept_broad_r
	obj_max_x += swept_broad_r
	obj_min_y -= swept_broad_r
	obj_max_y += swept_broad_r

	# Keep cue state in local registers during pre-collision flight
	var cp: Vector2 = pos[cue_idx]
	var cv: Vector2 = vel[cue_idx]
	var cw: Vector3 = ang[cue_idx]

	var cur_cue_pos: Vector2 = cp
	var cur_obj_pos: Vector2 = Vector2.ZERO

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
					var eff_decel_rate: float = roll_decel
					if speed_v < roll_settle_speed:
						var settle_t: float = 1.0 - (speed_v / roll_settle_speed)
						eff_decel_rate *= 1.0 + roll_settle_extra * settle_t
					var decel: float = eff_decel_rate * rem_dt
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
			if wz != 0.0:
				var wz_decay: float = alpha_z_mag * (stat_spin_mult if (cv.x == 0.0 and cv.y == 0.0) else 1.0) * dt
				if wz > spin_eps:
					var nwz: float = wz - wz_decay
					cw.z = nwz if nwz > 0.0 else 0.0
				elif wz < -spin_eps:
					var nwz: float = wz + wz_decay
					cw.z = nwz if nwz < 0.0 else 0.0
				else:
					cw.z = 0.0

			# Swept continuous circle-circle TOI against stationary object balls (O(1) AABB reject in open felt)
			if cp.x >= obj_min_x and cp.x <= obj_max_x and cp.y >= obj_min_y and cp.y <= obj_max_y:
				var best_hit_j: int = -1
				var best_t_hit: float = dt + 1.0
				var best_already_overlapping: bool = false

				for j in range(count):
					if j == cue_idx or alive[j] == 0:
						continue
					var pj: Vector2 = pos[j]
					var dx: float = pj.x - cp.x
					var dy: float = pj.y - cp.y
					var dsq: float = dx * dx + dy * dy
					if dsq >= swept_broad_sq:
						continue

					if dsq < min_dist_sq:
						best_hit_j = j
						best_t_hit = 0.0
						best_already_overlapping = true
						break

					var b_dot: float = -(dx * cv.x + dy * cv.y)
					if b_dot >= 0.0:
						continue
					var cv_sq: float = cv.x * cv.x + cv.y * cv.y
					if cv_sq < 1e-12:
						continue
					var disc: float = b_dot * b_dot - cv_sq * (dsq - min_dist_sq)
					if disc < 0.0:
						continue
					var t_hit: float = (-b_dot - sqrt(disc)) / cv_sq
					if t_hit >= 0.0 and t_hit <= dt and t_hit < best_t_hit:
						best_t_hit = t_hit
						best_hit_j = j

				if best_hit_j != -1:
					var pj: Vector2 = pos[best_hit_j]
					var p_cue_hit: Vector2
					if best_already_overlapping:
						var dx: float = pj.x - cp.x
						var dy: float = pj.y - cp.y
						var dist: float = sqrt(dx * dx + dy * dy)
						var nx: float = dx / dist if dist > 1e-8 else 1.0
						var ny: float = dy / dist if dist > 1e-8 else 0.0
						var half_ov: float = (diam - dist) * 0.5
						cp.x -= nx * half_ov
						cp.y -= ny * half_ov
						pj.x += nx * half_ov
						pj.y += ny * half_ov
						pos[best_hit_j] = pj
						p_cue_hit = cp
					else:
						p_cue_hit = Vector2(cp.x + cv.x * best_t_hit, cp.y + cv.y * best_t_hit)

					var hdx: float = pj.x - p_cue_hit.x
					var hdy: float = pj.y - p_cue_hit.y
					var hdist: float = sqrt(hdx * hdx + hdy * hdy)
					var nx: float = hdx / hdist if hdist > 1e-8 else 1.0
					var ny: float = hdy / hdist if hdist > 1e-8 else 0.0
					vel[cue_idx] = cv
					ang[cue_idx] = cw
					if _apply_ball_collision_impulse_idx(vel, ang, cue_idx, best_hit_j, nx, ny):
						cv = vel[cue_idx]
						cw = ang[cue_idx]
						var sv: Vector2 = vel[best_hit_j]
						result.ghost_ball_position = p_cue_hit
						var rem_after_hit: float = dt - best_t_hit
						cp = Vector2(p_cue_hit.x + cv.x * rem_after_hit, p_cue_hit.y + cv.y * rem_after_hit)
						pos[best_hit_j] = Vector2(pj.x + sv.x * rem_after_hit, pj.y + sv.y * rem_after_hit)
						struck_idx = best_hit_j
						result.has_object_collision = true
						result.struck_object_ball_id = ids[best_hit_j]
						cue_hit_object_this_step = true
						pos[cue_idx] = cp

			if not cue_hit_object_this_step and (cv.x != 0.0 or cv.y != 0.0):
				if cp.x < p_min_x or cp.x > p_max_x or cp.y < p_min_y or cp.y > p_max_y:
					if has_pockets:
						for pk in range(pocket_count):
							var pk_p: Vector2 = pockets[pk]
							var pdx: float = cp.x - pk_p.x
							var pdy: float = cp.y - pk_p.y
							if pdx * pdx + pdy * pdy <= pocket_r_sq:
								# Extend straight along travel direction to the back of the pocket well
								var cv_len: float = sqrt(cv.x * cv.x + cv.y * cv.y)
								if cv_len > 1e-6:
									var cdir := Vector2(cv.x / cv_len, cv.y / cv_len)
									var along: float = maxf(0.0, (pk_p - cp).dot(cdir)) + pocket_radius * 0.28
									cp = cp + cdir * along
								else:
									cp = pk_p
								alive[cue_idx] = 0
								cv = Vector2.ZERO
								cw = Vector3.ZERO
								result.cue_pocketed = true
								result.cue_pocket_pos = pk_p
								break
					if alive[cue_idx] == 1:
						var in_side_rail: bool = (not has_pockets) or (
							(cp.y >= table_bounds.position.y + corner_jaw_off and cp.y <= mid_y - side_jaw_off)
							or (cp.y >= mid_y + side_jaw_off and cp.y <= table_bounds.end.y - corner_jaw_off)
						)
						var in_end_rail: bool = (not has_pockets) or (
							cp.x >= table_bounds.position.x + corner_jaw_off
							and cp.x <= table_bounds.end.x - corner_jaw_off
						)
						if in_side_rail:
							if cp.x < min_x:
								cp.x = min_x
								vel[cue_idx] = cv
								ang[cue_idx] = cw
								if _apply_rail_impulse_idx(vel, ang, cue_idx, 1.0, 0.0):
									cv = vel[cue_idx]
									cw = ang[cue_idx]
									cue_bounced_this_step = true
							elif cp.x > max_x:
								cp.x = max_x
								vel[cue_idx] = cv
								ang[cue_idx] = cw
								if _apply_rail_impulse_idx(vel, ang, cue_idx, -1.0, 0.0):
									cv = vel[cue_idx]
									cw = ang[cue_idx]
									cue_bounced_this_step = true
						if in_end_rail:
							if cp.y < min_y:
								cp.y = min_y
								vel[cue_idx] = cv
								ang[cue_idx] = cw
								if _apply_rail_impulse_idx(vel, ang, cue_idx, 0.0, 1.0):
									cv = vel[cue_idx]
									cw = ang[cue_idx]
									cue_bounced_this_step = true
							elif cp.y > max_y:
								cp.y = max_y
								vel[cue_idx] = cv
								ang[cue_idx] = cw
								if _apply_rail_impulse_idx(vel, ang, cue_idx, 0.0, -1.0):
									cv = vel[cue_idx]
									cw = ang[cue_idx]
									cue_bounced_this_step = true
						if has_pockets and (not in_side_rail or not in_end_rail):
							for f_idx in range(facing_pair_count):
								var a: Vector2 = facings[f_idx * 2]
								var b: Vector2 = facings[f_idx * 2 + 1]
								var abx: float = b.x - a.x
								var aby: float = b.y - a.y
								var ab_sq: float = abx * abx + aby * aby
								var ft: float = clampf(((cp.x - a.x) * abx + (cp.y - a.y) * aby) / ab_sq, 0.0, 1.0)
								var cx: float = a.x + abx * ft
								var cy: float = a.y + aby * ft
								var fdx: float = cp.x - cx
								var fdy: float = cp.y - cy
								var fdsq: float = fdx * fdx + fdy * fdy
								if fdsq < r_sq:
									var fdist: float = sqrt(fdsq)
									var fnx: float = fdx / fdist if fdist > 1e-8 else 1.0
									var fny: float = fdy / fdist if fdist > 1e-8 else 0.0
									cp.x = cx + fnx * r
									cp.y = cy + fny * r
									vel[cue_idx] = cv
									ang[cue_idx] = cw
									if _apply_rail_impulse_idx(vel, ang, cue_idx, fnx, fny):
										cv = vel[cue_idx]
										cw = ang[cue_idx]
										cue_bounced_this_step = true
				if alive[cue_idx] == 1:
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
								vel[cue_idx] = cv
								ang[cue_idx] = cw
								if _apply_rail_impulse_idx(vel, ang, cue_idx, onx, ony):
									cv = vel[cue_idx]
									cw = ang[cue_idx]
									cue_bounced_this_step = true
					if not cue_bounced_this_step or max_bounces < 0 or bounce_count + 1 <= max_bounces:
						cp.x += cv.x * dt
						cp.y += cv.y * dt
			cur_cue_pos = cp
		else:
			# --- POST-IMPACT PATH: Track cue ball & (while needed) struck object ball ---
			var tracked_a: int = cue_idx
			var tracked_b: int = -1 if obj_path_stopped else struck_idx
			var track_count: int = 2 if (tracked_b != -1 and alive[tracked_b] == 1) else 1
			var any_moving: bool = false

			# 1. Friction on tracked balls
			for t in range(track_count):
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
						var eff_decel_rate: float = roll_decel
						if speed_v < roll_settle_speed:
							var settle_t: float = 1.0 - (speed_v / roll_settle_speed)
							eff_decel_rate *= 1.0 + roll_settle_extra * settle_t
						var decel: float = eff_decel_rate * rem_dt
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
				if wz != 0.0:
					var wz_decay: float = alpha_z_mag * (stat_spin_mult if (v.x == 0.0 and v.y == 0.0) else 1.0) * dt
					if wz > spin_eps:
						var nwz: float = wz - wz_decay
						w.z = nwz if nwz > 0.0 else 0.0
					elif wz < -spin_eps:
						var nwz: float = wz + wz_decay
						w.z = nwz if nwz < 0.0 else 0.0
					else:
						w.z = 0.0

				vel[i] = v
				ang[i] = w

			if not any_moving:
				break

			# 2. Merged Collisions, Pockets, Rails, and Position Integration for tracked balls
			for t in range(track_count):
				var i: int = tracked_a if t == 0 else tracked_b
				if alive[i] == 0:
					continue
				var v: Vector2 = vel[i]
				if v.x == 0.0 and v.y == 0.0:
					continue
				var p: Vector2 = pos[i]

				for j in range(count):
					if j == i or alive[j] == 0 or (t == 1 and j == tracked_a):
						continue
					var pj: Vector2 = pos[j]
					var dx: float = pj.x - p.x
					var dy: float = pj.y - p.y
					var dsq: float = dx * dx + dy * dy
					if dsq < min_dist_sq:
						if i == struck_idx and not allow_object_bounces:
							obj_path_stopped = true
						var dist: float = sqrt(dsq)
						var nx: float = dx / dist if dist > 1e-8 else 1.0
						var ny: float = dy / dist if dist > 1e-8 else 0.0
						var half_ov: float = (diam - dist) * 0.5
						p.x -= nx * half_ov
						p.y -= ny * half_ov
						pos[j] = Vector2(pj.x + nx * half_ov, pj.y + ny * half_ov)
						vel[i] = v
						if _apply_ball_collision_impulse_idx(vel, ang, i, j, nx, ny):
							v = vel[i]

				var hit_rail: bool = false
				if p.x < p_min_x or p.x > p_max_x or p.y < p_min_y or p.y > p_max_y:
					var in_side_rail: bool = (not has_pockets) or (
						(p.y >= table_bounds.position.y + corner_jaw_off and p.y <= mid_y - side_jaw_off)
						or (p.y >= mid_y + side_jaw_off and p.y <= table_bounds.end.y - corner_jaw_off)
					)
					var in_end_rail: bool = (not has_pockets) or (
						p.x >= table_bounds.position.x + corner_jaw_off
						and p.x <= table_bounds.end.x - corner_jaw_off
					)
					if has_pockets:
						var pocketed: bool = false
						for pk in range(pocket_count):
							var pk_p: Vector2 = pockets[pk]
							var pdx: float = p.x - pk_p.x
							var pdy: float = p.y - pk_p.y
							if pdx * pdx + pdy * pdy <= pocket_r_sq:
								var v_len: float = sqrt(v.x * v.x + v.y * v.y)
								if v_len > 1e-6:
									var vdir := Vector2(v.x / v_len, v.y / v_len)
									var along: float = maxf(0.0, (pk_p - p).dot(vdir)) + pocket_radius * 0.28
									p = p + vdir * along
								else:
									p = pk_p
								pos[i] = p
								alive[i] = 0
								vel[i] = Vector2.ZERO
								ang[i] = Vector3.ZERO
								pocketed = true
								if i == cue_idx:
									cur_cue_pos = p
									result.cue_pocketed = true
									result.cue_pocket_pos = pk_p
								elif i == struck_idx:
									cur_obj_pos = p
									result.struck_object_pocketed = true
									result.struck_object_pocket_pos = pk_p
								break
						if pocketed:
							continue
					if in_side_rail:
						if p.x < min_x:
							p.x = min_x
							vel[i] = v
							if _apply_rail_impulse_idx(vel, ang, i, 1.0, 0.0):
								v = vel[i]
								hit_rail = true
						elif p.x > max_x:
							p.x = max_x
							vel[i] = v
							if _apply_rail_impulse_idx(vel, ang, i, -1.0, 0.0):
								v = vel[i]
								hit_rail = true

					if in_end_rail:
						if p.y < min_y:
							p.y = min_y
							vel[i] = v
							if _apply_rail_impulse_idx(vel, ang, i, 0.0, 1.0):
								v = vel[i]
								hit_rail = true
						elif p.y > max_y:
							p.y = max_y
							vel[i] = v
							if _apply_rail_impulse_idx(vel, ang, i, 0.0, -1.0):
								v = vel[i]
								hit_rail = true

					if has_pockets and (not in_side_rail or not in_end_rail):
						for f_idx in range(facing_pair_count):
							var a: Vector2 = facings[f_idx * 2]
							var b: Vector2 = facings[f_idx * 2 + 1]
							var abx: float = b.x - a.x
							var aby: float = b.y - a.y
							var ab_sq: float = abx * abx + aby * aby
							var ft: float = clampf(((p.x - a.x) * abx + (p.y - a.y) * aby) / ab_sq, 0.0, 1.0)
							var cx: float = a.x + abx * ft
							var cy: float = a.y + aby * ft
							var fdx: float = p.x - cx
							var fdy: float = p.y - cy
							var fdsq: float = fdx * fdx + fdy * fdy
							if fdsq < r_sq:
								var fdist: float = sqrt(fdsq)
								var fnx: float = fdx / fdist if fdist > 1e-8 else 1.0
								var fny: float = fdy / fdist if fdist > 1e-8 else 0.0
								p.x = cx + fnx * r
								p.y = cy + fny * r
								vel[i] = v
								if _apply_rail_impulse_idx(vel, ang, i, fnx, fny):
									v = vel[i]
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
							vel[i] = v
							if _apply_rail_impulse_idx(vel, ang, i, onx, ony):
								v = vel[i]
								hit_rail = true

				vel[i] = v
				var new_p: Vector2
				if hit_rail and i == cue_idx and max_bounces >= 0 and bounce_count + 1 > max_bounces:
					new_p = p
				else:
					new_p = Vector2(p.x + v.x * dt, p.y + v.y * dt)
				pos[i] = new_p
				if i == cue_idx:
					cur_cue_pos = new_p
					if hit_rail:
						cue_bounced_this_step = true
				elif i == struck_idx:
					cur_obj_pos = new_p
					if hit_rail and not allow_object_bounces:
						obj_path_stopped = true

		# Record cue trajectory, ghost ball, and rail bounces
		var sdx: float = cur_cue_pos.x - last_sampled_cue_pos.x
		var sdy: float = cur_cue_pos.y - last_sampled_cue_pos.y
		var sample_dist_sq: float = sdx * sdx + sdy * sdy

		if cue_hit_object_this_step:
			last_sampled_obj_pos = pos[struck_idx]
			cur_obj_pos = last_sampled_obj_pos
			if not allow_object_bounces and max_obj_distance > 0.0:
				# Draw straight initial direction ray underneath other balls (stops only at rails/obstacles)
				var sv: Vector2 = vel[struck_idx]
				var sv_len: float = sv.length()
				if sv_len > 1e-6:
					var odir: Vector2 = sv / sv_len
					var ray_end: Vector2 = _clip_object_direction_ray(
						last_sampled_obj_pos, odir, max_obj_distance, table_bounds, r, obstacles, pockets, pocket_radius, facings
					)
					result.object_ball_path = PackedVector2Array([last_sampled_obj_pos, ray_end])
				obj_path_stopped = true
			else:
				result.object_ball_path.append(last_sampled_obj_pos)

		if cue_bounced_this_step and (not result.has_object_collision or show_post_contact_cue_path):
			result.rail_bounce_points.append(cur_cue_pos)
			bounce_count += 1
			if max_bounces >= 0 and bounce_count > max_bounces:
				hit_bounce_limit = true

		var record_cue: bool = (not result.has_object_collision) or cue_hit_object_this_step or show_post_contact_cue_path
		if record_cue and (cue_hit_object_this_step or cue_bounced_this_step or sample_dist_sq >= PATH_SAMPLE_STEP_SQ):
			var sample_pt: Vector2 = result.ghost_ball_position if (cue_hit_object_this_step and not show_post_contact_cue_path) else cur_cue_pos
			distance_traveled += sqrt(sample_dist_sq)
			result.cue_path.append(sample_pt)
			last_sampled_cue_pos = sample_pt

		# Record struck object ball trajectory
		if struck_idx != -1 and not obj_path_stopped and alive[struck_idx] == 1 and obj_distance_traveled < max_obj_distance:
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


## Clips a straight object-ball direction ray against solid cushion rails, pocket-facing
## walls/jaw knuckles (using full swept BALL_RADIUS), and hazard obstacles. Passes underneath
## other balls and ONLY extends into a pocket well if the swept ball cleanly reaches pocket
## capture before colliding with any rail, jaw knuckle, facing wall, or obstacle.
static func _clip_object_direction_ray(
	origin: Vector2,
	dir: Vector2,
	max_len: float,
	bounds: Rect2,
	ball_r: float,
	obstacles: Array[Rect2],
	pockets: PackedVector2Array = PackedVector2Array(),
	pocket_radius: float = BilliardsPhysics.DEFAULT_POCKET_RADIUS,
	facings: PackedVector2Array = PackedVector2Array()
) -> Vector2:
	var t_wall: float = INF
	var min_x: float = bounds.position.x + ball_r
	var max_x: float = bounds.end.x - ball_r
	var min_y: float = bounds.position.y + ball_r
	var max_y: float = bounds.end.y - ball_r
	var mid_y: float = (bounds.position.y + bounds.end.y) * 0.5
	var cj: float = BilliardsPhysics.CORNER_JAW_OFFSET
	var sj: float = BilliardsPhysics.SIDE_JAW_OFFSET
	var has_pockets: bool = not pockets.is_empty()

	# 1. Clip against the 6 flat solid cushion rail segments (offset inward by ball_r)
	if dir.x < -1e-6:
		var tx: float = (min_x - origin.x) / dir.x
		if tx > 0.0 and tx < t_wall:
			var hy: float = origin.y + dir.y * tx
			var hits_solid_left: bool = (not has_pockets) or (
				(hy >= bounds.position.y + cj and hy <= mid_y - sj)
				or (hy >= mid_y + sj and hy <= bounds.end.y - cj)
			)
			if hits_solid_left:
				t_wall = tx
	elif dir.x > 1e-6:
		var tx: float = (max_x - origin.x) / dir.x
		if tx > 0.0 and tx < t_wall:
			var hy: float = origin.y + dir.y * tx
			var hits_solid_right: bool = (not has_pockets) or (
				(hy >= bounds.position.y + cj and hy <= mid_y - sj)
				or (hy >= mid_y + sj and hy <= bounds.end.y - cj)
			)
			if hits_solid_right:
				t_wall = tx

	if dir.y < -1e-6:
		var ty: float = (min_y - origin.y) / dir.y
		if ty > 0.0 and ty < t_wall:
			var hx: float = origin.x + dir.x * ty
			var hits_solid_top: bool = (not has_pockets) or (
				hx >= bounds.position.x + cj and hx <= bounds.end.x - cj
			)
			if hits_solid_top:
				t_wall = ty
	elif dir.y > 1e-6:
		var ty: float = (max_y - origin.y) / dir.y
		if ty > 0.0 and ty < t_wall:
			var hx: float = origin.x + dir.x * ty
			var hits_solid_bottom: bool = (not has_pockets) or (
				hx >= bounds.position.x + cj and hx <= bounds.end.x - cj
			)
			if hits_solid_bottom:
				t_wall = ty

	# 2. Clip swept ball (radius = ball_r) against all 12 angled pocket-facing walls & jaw knuckles
	# (exact ray-vs-capsule test: parallel ±r_hit wall slabs + endpoint circles at A and B).
	# A 0.2mm inward tolerance prevents false tangent clips for balls rolling flush along a rail.
	if has_pockets:
		var use_facings: PackedVector2Array = facings if not facings.is_empty() else BilliardsPhysics.get_pocket_facings(bounds)
		var pair_count: int = use_facings.size() >> 1
		var r_hit: float = maxf(0.001, ball_r - 0.0002)
		var r_sq: float = r_hit * r_hit
		for f_idx in range(pair_count):
			var a: Vector2 = use_facings[f_idx * 2]
			var b: Vector2 = use_facings[f_idx * 2 + 1]
			var ab: Vector2 = b - a
			var seg_len: float = ab.length()
			if seg_len > 1e-6:
				var u: Vector2 = ab / seg_len
				var n_perp := Vector2(-u.y, u.x)
				var rel_a: Vector2 = origin - a
				var d0: float = rel_a.dot(n_perp)
				var dd: float = dir.dot(n_perp)
				if absf(dd) > 1e-8:
					var t_side: float = -1.0
					if d0 > r_hit and dd < 0.0:
						t_side = (r_hit - d0) / dd
					elif d0 < -r_hit and dd > 0.0:
						t_side = (-r_hit - d0) / dd
					if t_side > 0.0 and t_side < t_wall:
						var s_hit: float = rel_a.dot(u) + dir.dot(u) * t_side
						if s_hit >= 0.0 and s_hit <= seg_len:
							t_wall = t_side

			# Endpoint A (jaw knuckle) and Endpoint B (pocket throat) circles of radius r_hit
			var ma: Vector2 = origin - a
			var ba: float = ma.dot(dir)
			if ba < 0.0:
				var ca: float = ma.length_squared() - r_sq
				if ca <= 0.0:
					t_wall = 0.0
				else:
					var da: float = ba * ba - ca
					if da > 0.0:
						var ta: float = -ba - sqrt(da)
						if ta > 0.0 and ta < t_wall:
							t_wall = ta

			var mb: Vector2 = origin - b
			var bb: float = mb.dot(dir)
			if bb < 0.0:
				var cb: float = mb.length_squared() - r_sq
				if cb <= 0.0:
					t_wall = 0.0
				else:
					var db: float = bb * bb - cb
					if db > 0.0:
						var tb: float = -bb - sqrt(db)
						if tb > 0.0 and tb < t_wall:
							t_wall = tb

	# 3. Clip against hazard obstacle blocks (expanded by ball_r)
	for rect in obstacles:
		var exp_rect: Rect2 = rect.grow(ball_r)
		var t_near: float = 0.0
		var t_far: float = minf(max_len, t_wall)
		if absf(dir.x) < 1e-6:
			if origin.x < exp_rect.position.x or origin.x > exp_rect.end.x:
				continue
		else:
			var tx1: float = (exp_rect.position.x - origin.x) / dir.x
			var tx2: float = (exp_rect.end.x - origin.x) / dir.x
			t_near = maxf(t_near, minf(tx1, tx2))
			t_far = minf(t_far, maxf(tx1, tx2))
		if absf(dir.y) < 1e-6:
			if origin.y < exp_rect.position.y or origin.y > exp_rect.end.y:
				continue
		else:
			var ty1: float = (exp_rect.position.y - origin.y) / dir.y
			var ty2: float = (exp_rect.end.y - origin.y) / dir.y
			t_near = maxf(t_near, minf(ty1, ty2))
			t_far = minf(t_far, maxf(ty1, ty2))
		if t_near <= t_far and t_near > 0.0:
			t_wall = minf(t_wall, t_near)

	# 4. Only extend into a pocket well if the swept ball cleanly enters the pocket capture circle
	# BEFORE colliding with any rail, jaw knuckle, facing wall, or obstacle.
	var t_final: float = minf(max_len, t_wall)
	if has_pockets:
		var pk_r_sq: float = pocket_radius * pocket_radius
		for pk in range(pockets.size()):
			var pk_p: Vector2 = pockets[pk]
			var to_pk: Vector2 = pk_p - origin
			var proj: float = to_pk.dot(dir)
			if proj <= 0.0:
				continue
			var perp_sq: float = to_pk.length_squared() - proj * proj
			if perp_sq <= pk_r_sq:
				var half_chord: float = sqrt(maxf(0.0, pk_r_sq - perp_sq))
				var t_entry: float = maxf(0.0, proj - half_chord)
				if t_entry < t_wall and t_entry <= max_len:
					t_final = minf(max_len, proj + pocket_radius * 0.28)
					break

	return origin + dir * maxf(0.0, t_final)


## Bit-exact mirror of BilliardsPhysics._apply_rail_impulse() over PackedArrays
## (viscoelastic restitution + 3D cushion-nose roll torque + tangential English/oblique coupling).
static func _apply_rail_impulse_idx(
	vel: PackedVector2Array,
	ang: PackedVector3Array,
	idx: int,
	nx: float,
	ny: float
) -> bool:
	var v: Vector2 = vel[idx]
	var vn: float = v.x * nx + v.y * ny
	if vn >= 0.0:
		return false
	var w: Vector3 = ang[idx]
	var tx: float = -ny
	var ty: float = nx
	var vt: float = v.x * tx + v.y * ty

	var e_rail: float = lerpf(
		BilliardsPhysics.RAIL_RESTITUTION_SOFT,
		BilliardsPhysics.RAIL_RESTITUTION_HARD,
		clampf(-vn / BilliardsPhysics.RAIL_RESTITUTION_SPEED_REF, 0.0, 1.0)
	)
	var jn: float = -(1.0 + e_rail) * BilliardsPhysics.BALL_MASS * vn
	var jn_v: float = jn * BilliardsPhysics._INV_BALL_MASS
	v.x += nx * jn_v
	v.y += ny * jn_v
	var nose_roll_delta: float = -(jn * BilliardsPhysics._NOSE_H_OVER_MOI)
	w.x += tx * nose_roll_delta
	w.y += ty * nose_roll_delta

	var wn: float = w.x * nx + w.y * ny
	var v_ct: float = vt - BilliardsPhysics.BALL_RADIUS * w.z + BilliardsPhysics.RAIL_NOSE_HEIGHT * wn
	var jt_max: float = BilliardsPhysics.RAIL_FRICTION * jn
	var jt_stop: float = -(v_ct * BilliardsPhysics.BALL_MASS) / BilliardsPhysics._RAIL_TANGENT_DENOM
	var jt: float = clampf(jt_stop, -jt_max, jt_max)

	var jt_v: float = jt * BilliardsPhysics._INV_BALL_MASS
	v.x += tx * jt_v
	v.y += ty * jt_v
	w.z -= jt * BilliardsPhysics._BALL_R_OVER_MOI
	var nose_oblique_delta: float = jt * BilliardsPhysics._NOSE_H_OVER_MOI
	w.x += nx * nose_oblique_delta
	w.y += ny * nose_oblique_delta

	vel[idx] = v
	ang[idx] = w
	return true


## Bit-exact mirror of BilliardsPhysics._apply_ball_collision_impulse() over PackedArrays
## (normal restitution + clamped 2D Coulomb CIT/SIT throw, side-spin gearing & follow/draw transfer).
static func _apply_ball_collision_impulse_idx(
	vel: PackedVector2Array,
	ang: PackedVector3Array,
	idx_a: int,
	idx_b: int,
	nx: float,
	ny: float
) -> bool:
	var v1: Vector2 = vel[idx_a]
	var v2: Vector2 = vel[idx_b]
	var vel_n: float = (v2.x - v1.x) * nx + (v2.y - v1.y) * ny
	if vel_n >= 0.0:
		return false
	var j_n_v: float = -(1.0 + BilliardsPhysics.BALL_RESTITUTION) * 0.5 * vel_n
	var tx: float = -ny
	var ty: float = nx

	var w1: Vector3 = ang[idx_a]
	var w2: Vector3 = ang[idx_b]
	var v_rel_t: float = ((v2.x - v1.x) * tx + (v2.y - v1.y) * ty) - BilliardsPhysics.BALL_RADIUS * (w1.z + w2.z)
	var w1_t: float = w1.x * tx + w1.y * ty
	var w2_t: float = w2.x * tx + w2.y * ty
	var v_rel_z: float = BilliardsPhysics.BALL_RADIUS * (w1_t + w2_t)

	var jt: float = -BilliardsPhysics.BALL_MASS * v_rel_t / 7.0
	var jz: float = -BilliardsPhysics.BALL_MASS * v_rel_z / 7.0
	var j_max: float = BilliardsPhysics.BALL_BALL_FRICTION * (BilliardsPhysics.BALL_MASS * j_n_v)
	var j_tan_sq: float = jt * jt + jz * jz
	if j_tan_sq > j_max * j_max and j_tan_sq > 1e-24:
		var scale_f: float = j_max / sqrt(j_tan_sq)
		jt *= scale_f
		jz *= scale_f

	var jt_v: float = jt * BilliardsPhysics._INV_BALL_MASS
	vel[idx_a] = Vector2(v1.x - nx * j_n_v - tx * jt_v, v1.y - ny * j_n_v - ty * jt_v)
	vel[idx_b] = Vector2(v2.x + nx * j_n_v + tx * jt_v, v2.y + ny * j_n_v + ty * jt_v)

	var dw_z: float = -(jt * BilliardsPhysics._BALL_R_OVER_MOI)
	var dw_xy: float = jz * BilliardsPhysics._BALL_R_OVER_MOI
	ang[idx_a] = Vector3(w1.x + tx * dw_xy, w1.y + ty * dw_xy, w1.z + dw_z)
	ang[idx_b] = Vector3(w2.x + tx * dw_xy, w2.y + ty * dw_xy, w2.z + dw_z)
	return true
