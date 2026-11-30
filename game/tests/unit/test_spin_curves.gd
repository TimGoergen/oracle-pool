extends RefCounted

const BallStateScript = preload("res://src/core/physics/BallState.gd")
const BilliardsPhysicsScript = preload("res://src/core/physics/BilliardsPhysics.gd")


func run() -> Array[String]:
	var failures: Array[String] = []
	_test_backspin_screwback_draw_and_rolling_transition(failures)
	_test_topspin_follow(failures)
	_test_side_english_rail_deflection(failures)
	_test_elevated_masse_swerve(failures)
	return failures


## Milestone 1 Acceptance Test #3:
## Cue ball with strong backspin (wx < -50 rad/s while moving +Y) initially slides forward,
## halts linear forward motion, reverses velocity vector (screwback draw), and transitions
## cleanly into a pure rolling state (contact velocity u ~= 0).
func _test_backspin_screwback_draw_and_rolling_transition(failures: Array[String]) -> void:
	var bounds: Rect2 = BilliardsPhysicsScript.get_default_table_bounds()
	var cue = BallStateScript.new(0, Vector2(0.635, 1.27))
	cue.velocity = Vector2(0.0, 1.5)
	cue.angular_velocity = Vector3(-160.0, 0.0, 0.0) # Heavy backspin (wx < -50 rad/s)

	var balls: Array[BallStateScript] = [cue]
	var saw_forward_slide: bool = false
	var saw_reversal: bool = false
	var saw_clean_rolling: bool = false

	for _frame in range(240):
		var u_before: Vector2 = BilliardsPhysicsScript.get_contact_velocity(cue)
		if cue.velocity.y > 0.1 and u_before.length() > 0.1:
			saw_forward_slide = true

		BilliardsPhysicsScript.step_simulation(balls, bounds)

		if cue.velocity.y < -0.1:
			saw_reversal = true
			var u_after: Vector2 = BilliardsPhysicsScript.get_contact_velocity(cue)
			if u_after.length() < 0.005:
				saw_clean_rolling = true
				break

	if not saw_forward_slide:
		failures.append("Backspin test: ball did not exhibit initial forward sliding state.")
	if not saw_reversal:
		failures.append("Backspin test: ball failed to reverse velocity (screwback draw).")
	if not saw_clean_rolling:
		failures.append("Backspin test: ball did not transition cleanly into pure rolling state.")


func _test_topspin_follow(failures: Array[String]) -> void:
	var bounds: Rect2 = BilliardsPhysicsScript.get_default_table_bounds()
	var cue = BallStateScript.new(0, Vector2(0.635, 2.0))
	# Shoot upward (-Y) with heavy topspin (follow)
	BilliardsPhysicsScript.apply_cue_strike(cue, Vector2(0.0, -2.0), Vector2(0.0, 0.85))
	var initial_speed: float = cue.velocity.length()

	var balls: Array[BallStateScript] = [cue]
	var peak_speed: float = initial_speed
	for _frame in range(30):
		BilliardsPhysicsScript.step_simulation(balls, bounds)
		peak_speed = maxf(peak_speed, cue.velocity.length())

	if peak_speed <= initial_speed + 0.05:
		failures.append(
			"Topspin follow test: expected forward acceleration from overspin (initial=%.3f, peak=%.3f)" % [
				initial_speed, peak_speed
			]
		)


func _test_side_english_rail_deflection(failures: Array[String]) -> void:
	var bounds: Rect2 = BilliardsPhysicsScript.get_default_table_bounds()
	var cue = BallStateScript.new(0, Vector2(0.635, 0.30))
	# Shoot straight into top rail (-Y) with strong right-hand side English (wz > 0)
	BilliardsPhysicsScript.apply_cue_strike(cue, Vector2(0.0, -3.0), Vector2(0.85, 0.0))

	var balls: Array[BallStateScript] = [cue]
	var events = BilliardsPhysicsScript.StepEvents.new()
	for _frame in range(40):
		BilliardsPhysicsScript.step_simulation(balls, bounds, PackedVector2Array(), BilliardsPhysicsScript.DEFAULT_POCKET_RADIUS, events)
		if events.rail_collisions.size() > 0:
			break

	if events.rail_collisions.size() == 0:
		failures.append("Side English test: cue ball never reached the top rail.")
		return

	if absf(cue.velocity.x) < 0.15:
		failures.append(
			"Side English test: expected lateral deflection after rail impact, got vx=%.4f" % cue.velocity.x
		)


func _test_elevated_masse_swerve(failures: Array[String]) -> void:
	var bounds: Rect2 = BilliardsPhysicsScript.get_default_table_bounds()
	var cue = BallStateScript.new(0, Vector2(0.635, 2.0))
	# Elevated strike straight upward (-Y) with strong side offset should curve laterally
	BilliardsPhysicsScript.apply_cue_strike(cue, Vector2(0.0, -3.0), Vector2(0.85, 0.0), deg_to_rad(45.0))

	var balls: Array[BallStateScript] = [cue]
	for _frame in range(60):
		BilliardsPhysicsScript.step_simulation(balls, bounds)

	var lateral_curve: float = absf(cue.position.x - 0.635)
	if lateral_curve < 0.03:
		failures.append(
			"Massé swerve test: expected curved lateral deviation >= 0.03m, got %.4fm" % lateral_curve
		)
