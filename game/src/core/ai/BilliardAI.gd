class_name BilliardAI
extends RefCounted

## Deterministic lookahead AI opponent using the exact TrajectoryPredictor engine
## with configurable difficulty variance and strict < 200ms search budget.

enum Difficulty {
	NOVICE,
	INTERMEDIATE,
	PRO,
	ORACLE_MASTER,
}

const AIM_ERROR_DEG_BY_DIFFICULTY: Array[float] = [2.4, 1.1, 0.35, 0.05]
const MAX_CANDIDATES_TO_SIMULATE: int = 12
const TIME_BUDGET_MS: float = 140.0 # Safe headroom under 200ms acceptance limit


class AIShotPlan extends RefCounted:
	var aim_angle: float = -PI * 0.5
	var power_mps: float = 5.0
	var spin_offset: Vector2 = Vector2.ZERO
	var target_ball_id: int = -1
	var target_pocket_id: int = -1
	var pockets_target: bool = false
	var score: float = -1e9
	var elapsed_ms: float = 0.0


static func compute_shot(
	balls: Array[BallState],
	legal_target_ids: Array[int],
	table_bounds: Rect2,
	pockets: PackedVector2Array,
	difficulty: int = Difficulty.PRO,
	rng: RandomNumberGenerator = null
) -> AIShotPlan:
	var start_us: int = Time.get_ticks_usec()
	var best := AIShotPlan.new()

	var cue: BallState = _find_ball(balls, 0)
	if cue == null or cue.is_pocketed or legal_target_ids.is_empty():
		best.elapsed_ms = float(Time.get_ticks_usec() - start_us) / 1000.0
		return best

	var diam: float = BilliardsPhysics.BALL_DIAMETER
	var candidates: Array[Dictionary] = []

	# 1. Generate ghost-ball pocket candidates for every legal target x every pocket
	for tid in legal_target_ids:
		var obj: BallState = _find_ball(balls, tid)
		if obj == null or obj.is_pocketed:
			continue
		for pk_idx in range(pockets.size()):
			var pk_pos: Vector2 = pockets[pk_idx]
			var obj_to_pk: Vector2 = pk_pos - obj.position
			var dist_obj_pk: float = obj_to_pk.length()
			if dist_obj_pk < 0.01:
				continue
			var pk_dir: Vector2 = obj_to_pk / dist_obj_pk
			var ghost_pos: Vector2 = obj.position - pk_dir * diam
			var cue_to_ghost: Vector2 = ghost_pos - cue.position
			var dist_cue_ghost: float = cue_to_ghost.length()
			if dist_cue_ghost < 0.01:
				continue
			var shot_dir: Vector2 = cue_to_ghost / dist_cue_ghost
			var cut_cos: float = shot_dir.dot(pk_dir)
			if cut_cos <= 0.15:
				continue # Cut angle too steep (> ~81 deg)

			# Heuristic pre-score: favor straighter cuts, shorter distances, and clear lanes
			var blocked_cue: bool = _is_segment_blocked(cue.position, ghost_pos, balls, 0, tid)
			var blocked_obj: bool = _is_segment_blocked(obj.position, pk_pos, balls, 0, tid)
			var heuristic: float = cut_cos * 100.0 - (dist_cue_ghost + dist_obj_pk) * 18.0
			if blocked_cue:
				heuristic -= 90.0
			if blocked_obj:
				heuristic -= 75.0

			var power: float = clampf(2.8 + (dist_cue_ghost + dist_obj_pk) * 1.45 / maxf(cut_cos, 0.35), 2.6, 8.5)
			candidates.append({
				"angle": shot_dir.angle(),
				"power": power,
				"spin": Vector2.ZERO,
				"target_id": tid,
				"pocket_id": pk_idx,
				"heuristic": heuristic,
			})

	# Sort candidates by heuristic descending
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["heuristic"] > b["heuristic"])

	# 2. Verify top candidates using the exact TrajectoryPredictor within the time budget
	var sim_limit: int = mini(candidates.size(), MAX_CANDIDATES_TO_SIMULATE)
	for i in range(sim_limit):
		if float(Time.get_ticks_usec() - start_us) / 1000.0 >= TIME_BUDGET_MS:
			break

		var c: Dictionary = candidates[i]
		var strike_vec: Vector2 = Vector2.from_angle(c["angle"]) * float(c["power"])
		var res: TrajectoryPredictor.TrajectoryResult = TrajectoryPredictor.generate_foresight(
			balls,
			strike_vec,
			c["spin"],
			3.2,
			1,
			table_bounds,
			pockets,
			BilliardsPhysics.DEFAULT_POCKET_RADIUS,
			0.0,
			360
		)

		var eval_score: float = float(c["heuristic"]) * 0.25
		if res.cue_pocketed:
			eval_score -= 500.0
		if res.has_object_collision and legal_target_ids.has(res.struck_object_ball_id):
			eval_score += 80.0
			if res.struck_object_pocketed:
				eval_score += 250.0
		elif res.has_object_collision:
			eval_score -= 300.0 # Illegal first contact

		if eval_score > best.score:
			best.score = eval_score
			best.aim_angle = float(c["angle"])
			best.power_mps = float(c["power"])
			best.spin_offset = c["spin"]
			best.target_ball_id = int(c["target_id"])
			best.target_pocket_id = int(c["pocket_id"])
			best.pockets_target = res.struck_object_pocketed and not res.cue_pocketed
			if best.pockets_target and eval_score > 320.0:
				break # Found a clean, high-confidence potting shot

	# 3. Fallback: direct legal contact shot if no pocket candidate scored cleanly
	if best.score < 0.0:
		var fallback_obj: BallState = _find_ball(balls, legal_target_ids[0])
		if fallback_obj != null:
			best.aim_angle = (fallback_obj.position - cue.position).angle()
			best.power_mps = 4.5
			best.target_ball_id = fallback_obj.id
			best.target_pocket_id = -1

	# 4. Inject difficulty-based aim variance
	var max_err_deg: float = AIM_ERROR_DEG_BY_DIFFICULTY[clampi(difficulty, 0, AIM_ERROR_DEG_BY_DIFFICULTY.size() - 1)]
	if max_err_deg > 0.0:
		var local_rng: RandomNumberGenerator = rng
		if local_rng == null:
			local_rng = RandomNumberGenerator.new()
			local_rng.randomize()
		best.aim_angle += deg_to_rad(local_rng.randf_range(-max_err_deg, max_err_deg))

	best.elapsed_ms = float(Time.get_ticks_usec() - start_us) / 1000.0
	return best


static func _find_ball(balls: Array[BallState], target_id: int) -> BallState:
	for b in balls:
		if b.id == target_id:
			return b
	return null


static func _is_segment_blocked(
	a: Vector2,
	b: Vector2,
	balls: Array[BallState],
	ignore_id_1: int,
	ignore_id_2: int
) -> bool:
	var ab: Vector2 = b - a
	var ab_len_sq: float = ab.length_squared()
	if ab_len_sq < 1e-6:
		return false
	var clearance_sq: float = (BilliardsPhysics.BALL_DIAMETER * 0.96) * (BilliardsPhysics.BALL_DIAMETER * 0.96)
	for ball in balls:
		if ball.id == ignore_id_1 or ball.id == ignore_id_2 or not ball.is_active or ball.is_pocketed:
			continue
		var t: float = clampf((ball.position - a).dot(ab) / ab_len_sq, 0.0, 1.0)
		var closest: Vector2 = a + ab * t
		if closest.distance_squared_to(ball.position) < clearance_sq:
			return true
	return false
