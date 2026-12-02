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
	_test_pocket_cutout_jaw_impacts(failures)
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


func _test_pocket_cutout_jaw_impacts(failures: Array[String]) -> void:
	var bounds: Rect2 = BilliardsPhysicsScript.get_default_table_bounds()
	var pockets: PackedVector2Array = BilliardsPhysicsScript.get_default_pockets(bounds)

	# 1. Center-of-mouth shot into Top-Left corner pocket -> should pocket cleanly
	var center_cue := BallStateScript.new(0, Vector2(0.25, 0.25))
	BilliardsPhysicsScript.apply_cue_strike(center_cue, Vector2(-2.5, -2.5), Vector2.ZERO)
	var center_balls: Array[BallStateScript] = [center_cue]
	for _f in range(30):
		BilliardsPhysicsScript.step_simulation(center_balls, bounds, pockets)
		if center_cue.is_pocketed:
			break
	if not center_cue.is_pocketed:
		failures.append("Pocket cutout test: ball aimed straight into Top-Left pocket mouth did not pocket.")

	# 2. Grazing shot hitting the Top-Left top jaw knuckle (x = CORNER_JAW_OFFSET, y = -JAW_KNUCKLE_RADIUS)
	var jaw_x: float = BilliardsPhysicsScript.CORNER_JAW_OFFSET
	var jaw_cue := BallStateScript.new(0, Vector2(jaw_x + 0.015, 0.20))
	BilliardsPhysicsScript.apply_cue_strike(jaw_cue, Vector2(-0.4, -3.2), Vector2.ZERO)
	var jaw_balls: Array[BallStateScript] = [jaw_cue]
	var events = BilliardsPhysicsScript.StepEvents.new()
	for _f in range(25):
		BilliardsPhysicsScript.step_simulation(jaw_balls, bounds, pockets, BilliardsPhysicsScript.DEFAULT_POCKET_RADIUS, events)
		if not events.rail_collisions.is_empty():
			break
	if events.rail_collisions.is_empty():
		failures.append("Pocket cutout test: ball striking inside jaw knuckle did not register a jaw/rail impact.")

	# 3. Regulation pocket facing angles: 142 deg (±1 deg) corner, 104 deg (±1 deg) side
	var facings: PackedVector2Array = BilliardsPhysicsScript.get_pocket_facings(bounds)
	var tl_top_facing: Vector2 = (facings[1] - facings[0]).normalized()
	var corner_angle_deg: float = rad_to_deg(acos(clampf(tl_top_facing.dot(Vector2(1.0, 0.0)), -1.0, 1.0)))
	if absf(corner_angle_deg - 142.0) > 1.0:
		failures.append("Corner pocket cut angle expected 142 deg (±1), got %.2f deg." % corner_angle_deg)
	var ml_top_facing: Vector2 = (facings[9] - facings[8]).normalized()
	var side_angle_deg: float = rad_to_deg(acos(clampf(ml_top_facing.dot(Vector2(0.0, -1.0)), -1.0, 1.0)))
	if absf(side_angle_deg - 104.0) > 1.0:
		failures.append("Side pocket cut angle expected 104 deg (±1), got %.2f deg." % side_angle_deg)
