extends RefCounted

const BallStateScript = preload("res://src/core/physics/BallState.gd")
const BilliardsPhysicsScript = preload("res://src/core/physics/BilliardsPhysics.gd")

const RUN_COUNT: int = 100
const FRAME_COUNT: int = 120
const EPSILON: float = 1e-12


func run() -> Array[String]:
	var failures: Array[String] = []
	_test_100_run_determinism(failures)
	_test_snapshot_clone_determinism(failures)
	return failures


func _create_initial_rack() -> Array[BallStateScript]:
	var balls: Array[BallStateScript] = []
	var cue := BallStateScript.new(0, Vector2(0.635, 1.90))
	balls.append(cue)

	# 3-ball triangle cluster + side rail shot
	var r: float = BilliardsPhysicsScript.BALL_RADIUS
	var apex := Vector2(0.635, 0.70)
	var dy: float = r * sqrt(3.0) + 0.0002
	balls.append(BallStateScript.new(1, apex))
	balls.append(BallStateScript.new(2, apex + Vector2(-r - 0.0001, -dy)))
	balls.append(BallStateScript.new(3, apex + Vector2(r + 0.0001, -dy)))

	# Strike cue ball upward with slight off-center cut and side/back spin
	BilliardsPhysicsScript.apply_cue_strike(
		cue,
		Vector2(0.14, -5.8),
		Vector2(0.45, -0.35),
		0.12
	)
	return balls


func _simulate_to_frame(frame_count: int) -> Array[BallStateScript]:
	var balls: Array[BallStateScript] = _create_initial_rack()
	var bounds: Rect2 = BilliardsPhysicsScript.get_default_table_bounds()
	var pockets: PackedVector2Array = BilliardsPhysicsScript.get_default_pockets(bounds)
	for _frame in range(frame_count):
		BilliardsPhysicsScript.step_simulation(balls, bounds, pockets)
	return balls


func _test_100_run_determinism(failures: Array[String]) -> void:
	var baseline: Array[BallStateScript] = _simulate_to_frame(FRAME_COUNT)

	for run_idx in range(1, RUN_COUNT):
		var current: Array[BallStateScript] = _simulate_to_frame(FRAME_COUNT)
		for i in range(baseline.size()):
			var b0 = baseline[i]
			var b1 = current[i]

			if b0.is_pocketed != b1.is_pocketed:
				failures.append(
					"Determinism run %d ball %d: pocketed mismatch (%s vs %s)" % [
						run_idx, b0.id, str(b0.is_pocketed), str(b1.is_pocketed)
					]
				)
				return

			var pos_err: float = (b0.position - b1.position).length()
			var vel_err: float = (b0.velocity - b1.velocity).length()
			var ang_err: float = (b0.angular_velocity - b1.angular_velocity).length()

			if pos_err > EPSILON or vel_err > EPSILON or ang_err > EPSILON:
				failures.append(
					"Determinism run %d ball %d exceeded 1e-12 (pos=%.3e vel=%.3e ang=%.3e)" % [
						run_idx, b0.id, pos_err, vel_err, ang_err
					]
				)
				return


func _test_snapshot_clone_determinism(failures: Array[String]) -> void:
	var live: Array[BallStateScript] = _create_initial_rack()
	var cloned: Array[BallStateScript] = []
	for b in live:
		cloned.append(b.duplicate_state())

	var bounds: Rect2 = BilliardsPhysicsScript.get_default_table_bounds()
	var pockets: PackedVector2Array = BilliardsPhysicsScript.get_default_pockets(bounds)

	for _frame in range(FRAME_COUNT):
		BilliardsPhysicsScript.step_simulation(live, bounds, pockets)
		BilliardsPhysicsScript.step_simulation(cloned, bounds, pockets)

	for i in range(live.size()):
		var err: float = (live[i].position - cloned[i].position).length()
		if err > EPSILON:
			failures.append(
				"Clone determinism failed for ball %d: position error %.3e > %.3e" % [
					live[i].id, err, EPSILON
				]
			)
			return
