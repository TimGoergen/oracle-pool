extends RefCounted

const BallStateScript = preload("res://src/core/physics/BallState.gd")
const BilliardsPhysicsScript = preload("res://src/core/physics/BilliardsPhysics.gd")
const TrajectoryPredictorScript = preload("res://src/core/physics/TrajectoryPredictor.gd")

const MAX_ALIGNMENT_ERROR_M: float = 0.0001 # 0.1 mm acceptance limit
const MAX_PREDICTOR_MS_LOCAL: float = 1.5
const MAX_PREDICTOR_MS_CI: float = 3.0 # Headroom for shared GitHub Actions VM CPU jitter


func run() -> Array[String]:
	var failures: Array[String] = []
	_test_ghost_ball_alignment(failures)
	_test_bounce_depth_limits(failures)
	_test_live_state_isolation(failures)
	_test_base_tier_truncated_prediction(failures)
	_test_performance_benchmark(failures)
	return failures


## Milestone 2 Acceptance Test #1:
## Predicted ghost_ball_position matches actual live cue-to-object contact point within <= 0.1mm.
func _test_ghost_ball_alignment(failures: Array[String]) -> void:
	var bounds: Rect2 = BilliardsPhysicsScript.get_default_table_bounds()
	var pockets: PackedVector2Array = BilliardsPhysicsScript.get_default_pockets(bounds)

	var cue := BallStateScript.new(0, Vector2(0.635, 1.85))
	var obj := BallStateScript.new(1, Vector2(0.665, 0.95)) # Slight cut angle
	var initial_balls: Array[BallStateScript] = [cue, obj]

	var strike_vec := Vector2(0.18, -5.2)
	var spin_offset := Vector2(0.4, -0.3)

	var foresight = TrajectoryPredictorScript.generate_foresight(
		initial_balls,
		strike_vec,
		spin_offset,
		3.5,
		2,
		bounds,
		pockets
	)

	if not foresight.has_object_collision or foresight.struck_object_ball_id != 1:
		failures.append("Alignment test: predictor did not detect collision with object ball 1.")
		return

	# Execute identical shot live sub-step by sub-step until first ball collision
	var live_balls: Array[BallStateScript] = [cue.duplicate_state(), obj.duplicate_state()]
	BilliardsPhysicsScript.apply_cue_strike(live_balls[0], strike_vec, spin_offset)
	var events = BilliardsPhysicsScript.StepEvents.new()
	var live_contact_pos: Vector2 = Vector2.ZERO
	var found_contact: bool = false

	for _step in range(1200):
		events.ball_collisions.clear()
		BilliardsPhysicsScript.step_substep(
			live_balls,
			bounds,
			BilliardsPhysicsScript.DELTA_TIME,
			pockets,
			BilliardsPhysicsScript.DEFAULT_POCKET_RADIUS,
			events
		)
		if not events.ball_collisions.is_empty():
			live_contact_pos = live_balls[0].position
			found_contact = true
			break

	if not found_contact:
		failures.append("Alignment test: live simulation never collided with object ball 1.")
		return

	var err_m: float = foresight.ghost_ball_position.distance_to(live_contact_pos)
	if err_m > MAX_ALIGNMENT_ERROR_M:
		failures.append(
			"Alignment test: ghost ball error %.6fm exceeds 0.1mm (%.6fm)" % [err_m, MAX_ALIGNMENT_ERROR_M]
		)


func _test_bounce_depth_limits(failures: Array[String]) -> void:
	var bounds: Rect2 = BilliardsPhysicsScript.get_default_table_bounds()
	var cue := BallStateScript.new(0, Vector2(0.635, 1.27))
	var balls: Array[BallStateScript] = [cue]

	# Shoot diagonally at high speed so it hits multiple rails
	var strike_vec := Vector2(5.0, -7.0)

	var res_0 = TrajectoryPredictorScript.generate_foresight(balls, strike_vec, Vector2.ZERO, 6.0, 0, bounds)
	if res_0.rail_bounce_points.size() != 1:
		failures.append("Bounce limit 0: expected stop at 1st rail point, got %d" % res_0.rail_bounce_points.size())

	var res_1 = TrajectoryPredictorScript.generate_foresight(balls, strike_vec, Vector2.ZERO, 6.0, 1, bounds)
	if res_1.rail_bounce_points.size() != 2:
		failures.append("Bounce limit 1: expected 1 bounce + stop at 2nd rail (2 points), got %d" % res_1.rail_bounce_points.size())


func _test_live_state_isolation(failures: Array[String]) -> void:
	var bounds: Rect2 = BilliardsPhysicsScript.get_default_table_bounds()
	var cue := BallStateScript.new(0, Vector2(0.5, 1.5))
	var balls: Array[BallStateScript] = [cue]

	var _res = TrajectoryPredictorScript.generate_foresight(balls, Vector2(0.0, -4.0), Vector2(0.5, -0.5), 2.0, 1, bounds)
	if cue.position != Vector2(0.5, 1.5) or cue.velocity != Vector2.ZERO or cue.angular_velocity != Vector3.ZERO:
		failures.append("Isolation test: generate_foresight mutated live BallState.")


func _test_base_tier_truncated_prediction(failures: Array[String]) -> void:
	var bounds: Rect2 = BilliardsPhysicsScript.get_default_table_bounds()
	var pockets: PackedVector2Array = BilliardsPhysicsScript.get_default_pockets(bounds)
	var cue := BallStateScript.new(0, Vector2(0.635, 1.85))
	var obj := BallStateScript.new(1, Vector2(0.635, 0.95))
	var balls: Array[BallStateScript] = [cue, obj]

	var res = TrajectoryPredictorScript.generate_foresight(
		balls,
		Vector2(0.0, -5.5),
		Vector2.ZERO,
		2.6,
		0,
		bounds,
		pockets,
		BilliardsPhysicsScript.DEFAULT_POCKET_RADIUS,
		0.0,
		1200,
		[],
		false, # show_post_contact_cue_path = false (Billiard Hero baseline)
		0.28,  # short object direction stub
		false  # allow_object_bounces = false
	)

	if not res.has_object_collision:
		failures.append("Base tier prediction: expected collision with ball 1.")
		return

	var last_cue: Vector2 = res.cue_path[res.cue_path.size() - 1]
	if last_cue.distance_to(res.ghost_ball_position) > 0.002:
		failures.append("Base tier prediction: cue_path should stop at ghost_ball_position.")

	var obj_len: float = 0.0
	for i in range(1, res.object_ball_path.size()):
		obj_len += res.object_ball_path[i - 1].distance_to(res.object_ball_path[i])
	if obj_len <= 0.05 or obj_len > 0.34:
		failures.append("Base tier prediction: object_ball_path stub length %.3fm outside expected (0.05..0.34m)." % obj_len)


## Milestone 2 Acceptance Test #2:
## Single TrajectoryPredictor.generate_foresight() call (300 sub-steps) completes under < 1.5ms.
func _test_performance_benchmark(failures: Array[String]) -> void:
	var bounds: Rect2 = BilliardsPhysicsScript.get_default_table_bounds()
	var pockets: PackedVector2Array = BilliardsPhysicsScript.get_default_pockets(bounds)

	var balls: Array[BallStateScript] = [
		BallStateScript.new(0, Vector2(0.635, 1.90)),
		BallStateScript.new(1, Vector2(0.635, 0.70)),
		BallStateScript.new(2, Vector2(0.58, 0.62)),
		BallStateScript.new(3, Vector2(0.69, 0.62)),
		BallStateScript.new(8, Vector2(0.635, 0.54)),
	]
	var strike_vec := Vector2(0.15, -6.0)
	var spin_offset := Vector2(0.5, -0.4)

	# Warm-up call
	TrajectoryPredictorScript.generate_foresight(balls, strike_vec, spin_offset, 3.0, 2, bounds, pockets, BilliardsPhysicsScript.DEFAULT_POCKET_RADIUS, 0.0, 300)

	var iterations: int = 20
	var start_us: int = Time.get_ticks_usec()
	for _i in range(iterations):
		TrajectoryPredictorScript.generate_foresight(balls, strike_vec, spin_offset, 3.0, 2, bounds, pockets, BilliardsPhysicsScript.DEFAULT_POCKET_RADIUS, 0.0, 300)
	var elapsed_us: int = Time.get_ticks_usec() - start_us
	var avg_ms: float = (float(elapsed_us) / float(iterations)) / 1000.0
	var limit_ms: float = MAX_PREDICTOR_MS_CI if OS.has_environment("CI") else MAX_PREDICTOR_MS_LOCAL
	print("  [BENCH] TrajectoryPredictor avg (300 sub-steps): %.3f ms (limit < %.2f ms)" % [avg_ms, limit_ms])

	if avg_ms >= limit_ms:
		failures.append(
			"Performance benchmark: avg %.3fms exceeded target < %.2fms" % [avg_ms, limit_ms]
		)
