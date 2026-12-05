extends RefCounted

const BallStateScript = preload("res://src/core/physics/BallState.gd")
const BilliardsPhysicsScript = preload("res://src/core/physics/BilliardsPhysics.gd")


func run() -> Array[String]:
	var failures: Array[String] = []
	_test_backspin_screwback_draw_and_rolling_transition(failures)
	_test_topspin_follow(failures)
	_test_side_english_rail_deflection(failures)
	_test_elevated_masse_swerve(failures)
	_test_stationary_spin_down_and_settling(failures)
	_test_3d_rail_nose_roll_and_viscoelastic_restitution(failures)
	_test_ball_to_ball_throw_and_spin_transfer(failures)
	_test_cue_strike_energy_coupling(failures)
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


## Milestone 7 A1/A2: Stationary heavy spin decays cleanly (< 2.5s) and low-speed cloth-nap ramp plants balls crisply.
func _test_stationary_spin_down_and_settling(failures: Array[String]) -> void:
	var bounds: Rect2 = BilliardsPhysicsScript.get_default_table_bounds()

	# 1. Stationary spinning ball (wz = 150 rad/s) sleeps well under 3.0s
	var spinner = BallStateScript.new(0, Vector2(0.635, 1.27))
	spinner.angular_velocity = Vector3(0.0, 0.0, 150.0)
	var spin_balls: Array[BallStateScript] = [spinner]
	var asleep_frame: int = -1
	for f in range(180): # 3.0 seconds at 60Hz
		BilliardsPhysicsScript.step_simulation(spin_balls, bounds)
		if spinner.is_asleep():
			asleep_frame = f + 1
			break
	if asleep_frame == -1 or float(asleep_frame) / 60.0 > 2.5:
		failures.append("Stationary spin-down: expected ball with wz=150 rad/s to sleep in <= 2.5s (frame=%d, wz=%.3f)." % [asleep_frame, spinner.angular_velocity.z])

	# 2. Low-speed rolling ball (0.15 m/s) settles faster than pure flat MU_ROLLING*g alone (~0.546s)
	var roller = BallStateScript.new(0, Vector2(0.635, 1.27))
	roller.velocity = Vector2(0.0, -0.15)
	roller.angular_velocity = Vector3(-0.15 / BilliardsPhysicsScript.BALL_RADIUS, 0.0, 0.0)
	var roll_balls: Array[BallStateScript] = [roller]
	var roll_asleep_frame: int = -1
	for f in range(60):
		BilliardsPhysicsScript.step_simulation(roll_balls, bounds)
		if roller.is_asleep():
			roll_asleep_frame = f + 1
			break
	var flat_stop_s: float = 0.15 / (BilliardsPhysicsScript.MU_ROLLING * BilliardsPhysicsScript.GRAVITY)
	var actual_stop_s: float = float(roll_asleep_frame) / 60.0
	if roll_asleep_frame == -1 or actual_stop_s >= flat_stop_s * 0.85:
		failures.append("Cloth-nap settling ramp: expected 0.15 m/s roll to stop noticeably faster than %.3fs flat roll, got %.3fs." % [flat_stop_s, actual_stop_s])


## Milestone 7 A3/B2: 3D cushion-nose height damps/reverses pre-bounce roll and hard impacts absorb more energy than soft lags.
func _test_3d_rail_nose_roll_and_viscoelastic_restitution(failures: Array[String]) -> void:
	var bounds: Rect2 = BilliardsPhysicsScript.get_default_table_bounds()
	var r: float = BilliardsPhysicsScript.BALL_RADIUS

	# 1. Naturally rolling ball hitting Left rail (normal = +X, tangent = +Y):
	#    Before bounce: vx = -3.0, wy = +3.0/R > 0. Nose torque above equator must reduce wy strongly!
	var b = BallStateScript.new(0, Vector2(r + 0.05, 1.27))
	b.velocity = Vector2(-3.0, 0.0)
	b.angular_velocity = Vector3(0.0, 3.0 / r, 0.0)
	var wy_before: float = b.angular_velocity.y
	var balls: Array[BallStateScript] = [b]
	var events = BilliardsPhysicsScript.StepEvents.new()
	for _s in range(60):
		events.rail_collisions.clear()
		BilliardsPhysicsScript.step_substep(balls, bounds, BilliardsPhysicsScript.DELTA_TIME, PackedVector2Array(), BilliardsPhysicsScript.DEFAULT_POCKET_RADIUS, events, false)
		if not events.rail_collisions.is_empty():
			break
	if events.rail_collisions.is_empty():
		failures.append("3D rail nose test: ball never impacted Left rail.")
	elif b.angular_velocity.y >= wy_before * 0.4:
		failures.append("3D rail nose test: cushion nose failed to damp/reverse pre-bounce roll (wy before=%.2f, after=%.2f)." % [wy_before, b.angular_velocity.y])

	# 2. Speed-dependent viscoelastic cushion restitution: soft lag rebounds livelier than hard smash
	var b_soft = BallStateScript.new(0, Vector2(r - 0.001, 1.27))
	b_soft.velocity = Vector2(-1.2, 0.0)
	BilliardsPhysicsScript._apply_rail_impulse(b_soft, Vector2.RIGHT, null)
	var e_soft: float = b_soft.velocity.x / 1.2

	var b_hard = BallStateScript.new(0, Vector2(r - 0.001, 1.27))
	b_hard.velocity = Vector2(-8.0, 0.0)
	BilliardsPhysicsScript._apply_rail_impulse(b_hard, Vector2.RIGHT, null)
	var e_hard: float = b_hard.velocity.x / 8.0

	if e_soft <= e_hard + 0.08 or e_soft < 0.76 or e_hard > 0.70:
		failures.append("Viscoelastic restitution: expected soft (%.3f) > hard (%.3f) within [0.68..0.80]." % [e_soft, e_hard])


## Milestone 7 B3: Ball-to-ball Coulomb friction produces authentic CIT throw, SIT throw, and vertical spin transfer.
func _test_ball_to_ball_throw_and_spin_transfer(failures: Array[String]) -> void:
	var diam: float = BilliardsPhysicsScript.BALL_DIAMETER

	# 1. Cut-Induced Throw (CIT): 30 deg cut with zero spin throws object ball slightly off line-of-centers
	var normal_cut := Vector2(-0.5, -sqrt(3.0) * 0.5).normalized()
	var b1 = BallStateScript.new(0, Vector2(0.635, 1.27))
	var b2 = BallStateScript.new(1, b1.position + normal_cut * (diam - 0.0001))
	b1.velocity = Vector2(0.0, -3.5) # Straight up hitting right side of b2 -> throws b2 slightly right (+X) vs normal_cut
	BilliardsPhysicsScript._apply_ball_collision_impulse(b1, b2, normal_cut, (b2.velocity - b1.velocity).dot(normal_cut))
	var throw_deg: float = rad_to_deg(angle_difference(normal_cut.angle(), b2.velocity.angle()))
	if throw_deg < 0.35 or throw_deg > 4.5:
		failures.append("CIT throw test: expected object ball throw in [0.35..4.5] deg clockwise, got %.3f deg." % throw_deg)
	if absf(b2.angular_velocity.z) < 0.5:
		failures.append("CIT spin gearing: expected induced side spin on struck object ball, got wz=%.3f." % b2.angular_velocity.z)

	# 2. Spin-Induced Throw (SIT): dead-center hit with heavy right English throws object ball laterally & gears opposite wz
	var s1 = BallStateScript.new(0, Vector2(0.635, 1.27))
	var s2 = BallStateScript.new(1, Vector2(0.635, 1.27 - diam))
	BilliardsPhysicsScript.apply_cue_strike(s1, Vector2(0.0, -3.5), Vector2(0.85, 0.0))
	var wz_before: float = s1.angular_velocity.z
	BilliardsPhysicsScript._apply_ball_collision_impulse(s1, s2, Vector2.UP, (s2.velocity - s1.velocity).dot(Vector2.UP))
	if s2.velocity.x <= 0.03:
		failures.append("SIT throw test: expected positive +X lateral throw from right English, got vx=%.4f." % s2.velocity.x)
	if s2.angular_velocity.z * wz_before >= 0.0 or absf(s2.angular_velocity.z) < 0.5:
		failures.append("SIT spin gearing: expected opposite-sign geared wz on object ball (cue_before=%.2f, obj_after=%.2f)." % [wz_before, s2.angular_velocity.z])

	# 3. Follow/Draw vertical spin transfer: naturally rolling cue ball transfers slight backspin & damps its own topspin
	var f1 = BallStateScript.new(0, Vector2(0.635, 1.27))
	var f2 = BallStateScript.new(1, Vector2(0.635, 1.27 - diam))
	f1.velocity = Vector2(0.0, -4.0)
	f1.angular_velocity = Vector3(-4.0 / BilliardsPhysicsScript.BALL_RADIUS, 0.0, 0.0) # Pure forward roll (-Y)
	var wx_before: float = f1.angular_velocity.x
	BilliardsPhysicsScript._apply_ball_collision_impulse(f1, f2, Vector2.UP, (f2.velocity - f1.velocity).dot(Vector2.UP))
	if f2.angular_velocity.x <= 0.5 or absf(f1.angular_velocity.x) >= absf(wx_before) - 0.5:
		failures.append("Vertical spin transfer: expected rolling cue ball to damp topspin & transfer slight backspin (f1.wx=%.2f -> %.2f, f2.wx=%.2f)." % [wx_before, f1.angular_velocity.x, f2.angular_velocity.x])


## Milestone 7 B1: Off-center tip hits trade modest linear speed for rotational energy while preserving pure-roll ratio at y=+0.4.
func _test_cue_strike_energy_coupling(failures: Array[String]) -> void:
	var c_center = BallStateScript.new(0, Vector2(0.5, 1.5))
	var c_side = BallStateScript.new(0, Vector2(0.5, 1.5))
	var c_roll = BallStateScript.new(0, Vector2(0.5, 1.5))
	BilliardsPhysicsScript.apply_cue_strike(c_center, Vector2(0.0, -6.0), Vector2.ZERO)
	BilliardsPhysicsScript.apply_cue_strike(c_side, Vector2(0.0, -6.0), Vector2(0.85, 0.0))
	BilliardsPhysicsScript.apply_cue_strike(c_roll, Vector2(0.0, -6.0), Vector2(0.0, 0.4))

	if c_side.velocity.length() >= c_center.velocity.length() * 0.85:
		failures.append("Cue energy coupling: off-center strike (%.3f m/s) should be noticeably slower than center strike (%.3f m/s)." % [c_side.velocity.length(), c_center.velocity.length()])
	if BilliardsPhysicsScript.get_contact_velocity(c_roll).length() > 1e-5:
		failures.append("Cue energy coupling: spin_offset=(0, +0.4) must still produce exact pure rolling (u=%.6f)." % BilliardsPhysicsScript.get_contact_velocity(c_roll).length())
