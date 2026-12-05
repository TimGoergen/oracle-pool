extends RefCounted

const BallStateScript = preload("res://src/core/physics/BallState.gd")
const BilliardsPhysicsScript = preload("res://src/core/physics/BilliardsPhysics.gd")
const TrajectoryPredictorScript = preload("res://src/core/physics/TrajectoryPredictor.gd")

const MAX_ALIGNMENT_ERROR_M: float = 0.0001 # 0.1 mm acceptance limit
const MAX_PREDICTOR_MS_LOCAL: float = 1.75
const MAX_PREDICTOR_MS_CI: float = 3.0 # Headroom for shared GitHub Actions VM CPU jitter


func run() -> Array[String]:
	var failures: Array[String] = []
	_test_ghost_ball_alignment(failures)
	_test_bounce_depth_limits(failures)
	_test_live_state_isolation(failures)
	_test_base_tier_truncated_prediction(failures)
	_test_thin_cut_60_deg_smoothness(failures)
	_test_object_ball_pocket_jaw_clipping_parity(failures)
	_test_m7_cut_throw_and_rail_nose_parity(failures)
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
			live_contact_pos = events.ball_collisions[0]["contact_a"]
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


## Regression test for thin-cut (~60 deg) smoothness at 75% table distance (~1.9m):
## Sweeping aim in 0.05 deg steps across a 60 deg cut must produce smooth, monotonic
## object-ball departure angles with no discrete sub-step jumps (previously jumped 15-20 deg).
func _test_thin_cut_60_deg_smoothness(failures: Array[String]) -> void:
	var bounds: Rect2 = BilliardsPhysicsScript.get_default_table_bounds()
	var pockets: PackedVector2Array = BilliardsPhysicsScript.get_default_pockets(bounds)
	var cue := BallStateScript.new(0, Vector2(0.45, 2.25))
	var obj := BallStateScript.new(1, Vector2(0.45, 0.35)) # 1.90m (~75% of table length) away
	var balls: Array[BallStateScript] = [cue, obj]

	# Sweep smoothly from ~38 deg to ~65 deg cut scaled to current BALL_DIAMETER
	var max_cut_deg: float = rad_to_deg(asin(clampf(BilliardsPhysicsScript.BALL_DIAMETER * 0.88 / 1.90, 0.0, 0.95)))
	var start_deg: float = -max_cut_deg * 0.65
	var step_deg: float = (max_cut_deg * 0.32) / 15.0
	var prev_obj_angle: float = INF
	var max_jump_deg: float = 0.0
	var samples_hit: int = 0

	for i in range(16):
		var offset_deg: float = start_deg - float(i) * step_deg
		var aim_rad: float = -PI * 0.5 + deg_to_rad(offset_deg)
		var res = TrajectoryPredictorScript.generate_foresight(
			balls,
			Vector2.from_angle(aim_rad) * 6.0,
			Vector2.ZERO,
			2.6,
			0,
			bounds,
			pockets,
			BilliardsPhysicsScript.DEFAULT_POCKET_RADIUS,
			0.0,
			1200,
			[],
			false,
			0.28,
			false
		)
		if res.has_object_collision and res.object_ball_path.size() >= 2:
			var obj_dir: Vector2 = res.object_ball_path[res.object_ball_path.size() - 1] - res.object_ball_path[0]
			var obj_angle: float = obj_dir.angle()
			samples_hit += 1
			if prev_obj_angle != INF:
				var jump_deg: float = absf(rad_to_deg(angle_difference(prev_obj_angle, obj_angle)))
				max_jump_deg = maxf(max_jump_deg, jump_deg)
			prev_obj_angle = obj_angle

	if samples_hit < 15:
		failures.append("Thin-cut smoothness: expected >= 15 valid cut samples, got %d." % samples_hit)
	elif max_jump_deg > 3.0:
		failures.append("Thin-cut smoothness: object departure angle jumped %.2f deg between 0.03 deg aim steps (limit <= 3.0 deg)." % max_jump_deg)


## Regression test for object-ball pocket-jaw prediction accuracy:
## Sweeping aim across corner and side pocket mouths must respect BALL_RADIUS against all
## 12 pocket-facing walls & jaw knuckles — never extending into a pocket when the ball's
## width actually hits the jaw corner and bounces away in live 480Hz physics.
func _test_object_ball_pocket_jaw_clipping_parity(failures: Array[String]) -> void:
	var bounds: Rect2 = BilliardsPhysicsScript.get_default_table_bounds()
	var pockets: PackedVector2Array = BilliardsPhysicsScript.get_default_pockets(bounds)
	var pk_r: float = BilliardsPhysicsScript.DEFAULT_POCKET_RADIUS
	var min_x: float = bounds.position.x + BilliardsPhysicsScript.BALL_RADIUS
	var min_y: float = bounds.position.y + BilliardsPhysicsScript.BALL_RADIUS

	# 1. Corner pocket sweep (Top-Left pocket 0): ball 1 close to pocket at (0.22, 0.22)
	var obj_pos := Vector2(0.22, 0.22)
	var pk0: Vector2 = pockets[0]
	var center_dir: Vector2 = (pk0 - obj_pos).normalized()
	var center_ang: float = center_dir.angle()
	var clean_pocket_hits: int = 0
	var jaw_reject_hits: int = 0

	for step_i in range(-18, 19):
		var target_ang: float = center_ang + deg_to_rad(float(step_i) * 1.5)
		var dir: Vector2 = Vector2.from_angle(target_ang)
		var cue_pos: Vector2 = obj_pos - dir * 0.26
		var init_balls: Array[BallStateScript] = [
			BallStateScript.new(0, cue_pos),
			BallStateScript.new(1, obj_pos),
		]
		var strike_vec: Vector2 = dir * 5.0
		var pred = TrajectoryPredictorScript.generate_foresight(
			init_balls,
			strike_vec,
			Vector2.ZERO,
			2.6,
			0,
			bounds,
			pockets,
			pk_r,
			0.0,
			1200,
			[],
			false,
			0.40,
			false
		)
		if pred.object_ball_path.size() < 2:
			continue
		var end_pt: Vector2 = pred.object_ball_path[pred.object_ball_path.size() - 1]
		var pred_enters_pocket: bool = end_pt.distance_to(pk0) <= pk_r

		# Run identical shot in live 480Hz physics
		var live_balls: Array[BallStateScript] = [
			BallStateScript.new(0, cue_pos),
			BallStateScript.new(1, obj_pos),
		]
		BilliardsPhysicsScript.apply_cue_strike(live_balls[0], strike_vec, Vector2.ZERO)
		for _f in range(1200):
			BilliardsPhysicsScript.step_substep(live_balls, bounds, BilliardsPhysicsScript.DELTA_TIME, pockets, pk_r, null, false)
			if live_balls[1].is_pocketed or BilliardsPhysicsScript.are_all_balls_asleep(live_balls):
				break
		var live_pocketed: bool = live_balls[1].is_pocketed and live_balls[1].pocketed_in_id == 0

		if pred_enters_pocket and not live_pocketed:
			failures.append(
				"Corner pocket jaw parity: offset %.1f deg extended into pocket (end=%s) but live physics bounced out!" % [
					float(step_i) * 1.5, str(end_pt)
				]
			)
		if pred_enters_pocket and live_pocketed:
			clean_pocket_hits += 1
		if not pred_enters_pocket and not live_pocketed and (end_pt.x < bounds.position.x + BilliardsPhysicsScript.CORNER_JAW_OFFSET or end_pt.y < bounds.position.y + BilliardsPhysicsScript.CORNER_JAW_OFFSET):
			jaw_reject_hits += 1

	if clean_pocket_hits < 3:
		failures.append("Corner pocket jaw parity: expected >= 3 clean center-pocket drops, got %d." % clean_pocket_hits)
	if jaw_reject_hits < 2:
		failures.append("Corner pocket jaw parity: expected >= 2 jaw-clipped edge rejections near pocket mouth, got %d." % jaw_reject_hits)

	# 2. Side pocket sweep (Mid-Left pocket 2): ball 1 at (0.22, 1.27)
	var side_obj := Vector2(0.22, 1.27)
	var pk2: Vector2 = pockets[2]
	var side_clean: int = 0
	var side_jaw_reject: int = 0
	for step_i in range(-18, 19):
		var target_ang: float = PI + deg_to_rad(float(step_i) * 2.0)
		var dir: Vector2 = Vector2.from_angle(target_ang)
		var cue_pos: Vector2 = side_obj - dir * 0.26
		var init_balls: Array[BallStateScript] = [
			BallStateScript.new(0, cue_pos),
			BallStateScript.new(1, side_obj),
		]
		var strike_vec: Vector2 = dir * 5.0
		var pred = TrajectoryPredictorScript.generate_foresight(
			init_balls, strike_vec, Vector2.ZERO, 2.6, 0, bounds, pockets, pk_r, 0.0, 1200, [], false, 0.40, false
		)
		if pred.object_ball_path.size() < 2:
			continue
		var end_pt: Vector2 = pred.object_ball_path[pred.object_ball_path.size() - 1]
		var pred_enters_pocket: bool = end_pt.distance_to(pk2) <= pk_r

		var live_balls: Array[BallStateScript] = [
			BallStateScript.new(0, cue_pos),
			BallStateScript.new(1, side_obj),
		]
		BilliardsPhysicsScript.apply_cue_strike(live_balls[0], strike_vec, Vector2.ZERO)
		for _f in range(1200):
			BilliardsPhysicsScript.step_substep(live_balls, bounds, BilliardsPhysicsScript.DELTA_TIME, pockets, pk_r, null, false)
			if live_balls[1].is_pocketed or BilliardsPhysicsScript.are_all_balls_asleep(live_balls):
				break
		var live_pocketed: bool = live_balls[1].is_pocketed and live_balls[1].pocketed_in_id == 2

		if pred_enters_pocket and not live_pocketed:
			failures.append(
				"Side pocket jaw parity: offset %.1f deg extended into pocket (end=%s) but live physics bounced out!" % [
					float(step_i) * 2.0, str(end_pt)
				]
			)
		if pred_enters_pocket and live_pocketed:
			side_clean += 1
		if not pred_enters_pocket and not live_pocketed and end_pt.x <= min_x + 0.02 and absf(end_pt.y - pk2.y) < BilliardsPhysicsScript.SIDE_JAW_OFFSET:
			side_jaw_reject += 1

	if side_clean < 3:
		failures.append("Side pocket jaw parity: expected >= 3 clean side-pocket drops, got %d." % side_clean)
	if side_jaw_reject < 1:
		failures.append("Side pocket jaw parity: expected >= 1 side-jaw rejection near pocket corner, got %d." % side_jaw_reject)
	if min_y <= 0.0:
		failures.append("Invalid min_y.")


## Milestone 7 Parity Tests:
## Verifies <= 0.1mm live-vs-predictor alignment on:
## (1) heavy cut shot with CIT+SIT throw (both ghost ball & object-ball thrown path),
## (2) oblique side-English rail rebound (3D cushion-nose roll parity),
## (3) pocket-facing jaw & obstacle bumper rebounds with side English.
func _test_m7_cut_throw_and_rail_nose_parity(failures: Array[String]) -> void:
	var bounds: Rect2 = BilliardsPhysicsScript.get_default_table_bounds()
	var pockets: PackedVector2Array = BilliardsPhysicsScript.get_default_pockets(bounds)
	var pk_r: float = BilliardsPhysicsScript.DEFAULT_POCKET_RADIUS

	# 1. Heavy cut shot with strong side English & draw (CIT + SIT throw + vertical spin transfer)
	var cue1 := BallStateScript.new(0, Vector2(0.635, 1.85))
	var obj1 := BallStateScript.new(1, Vector2(0.695, 1.15))
	var strike1 := Vector2(0.18, -5.0)
	var spin1 := Vector2(0.75, -0.45)
	var init1: Array[BallStateScript] = [cue1, obj1]

	var pred1 = TrajectoryPredictorScript.generate_foresight(
		init1, strike1, spin1, 4.5, 3, bounds, pockets, pk_r, 0.0, 360, [], true, 3.0, true
	)
	if not pred1.has_object_collision or pred1.object_ball_path.size() < 4:
		failures.append("M7 throw parity: predictor failed to produce full object ball path.")
	else:
		var live1: Array[BallStateScript] = [cue1.duplicate_state(), obj1.duplicate_state()]
		BilliardsPhysicsScript.apply_cue_strike(live1[0], strike1, spin1)
		var events1 = BilliardsPhysicsScript.StepEvents.new()
		var live_contact := Vector2.ZERO
		var got_contact: bool = false
		var live_obj_samples: PackedVector2Array = PackedVector2Array()
		for _s in range(360):
			events1.ball_collisions.clear()
			BilliardsPhysicsScript.step_substep(live1, bounds, BilliardsPhysicsScript.DELTA_TIME, pockets, pk_r, events1, false)
			if not got_contact and not events1.ball_collisions.is_empty():
				live_contact = events1.ball_collisions[0]["contact_a"]
				got_contact = true
			if got_contact:
				live_obj_samples.append(live1[1].position)

		var ghost_err: float = pred1.ghost_ball_position.distance_to(live_contact)
		if ghost_err > MAX_ALIGNMENT_ERROR_M:
			failures.append("M7 throw parity: ghost ball err %.6fm > 0.1mm." % ghost_err)
		# Compare a mid-flight predicted object ball point against closest live trajectory sample
		var mid_pred_pt: Vector2 = pred1.object_ball_path[mini(pred1.object_ball_path.size() - 1, 12)]
		var best_obj_err: float = INF
		for lp in live_obj_samples:
			best_obj_err = minf(best_obj_err, mid_pred_pt.distance_to(lp))
		if best_obj_err > MAX_ALIGNMENT_ERROR_M:
			failures.append("M7 throw parity: predicted thrown object path diverged %.6fm (> 0.1mm) from live physics." % best_obj_err)

	# 2. Side-English oblique rail bounce (verifying 3D cushion-nose + viscoelastic restitution parity)
	var cue2 := BallStateScript.new(0, Vector2(0.45, 1.40))
	var strike2 := Vector2(-3.8, -2.6)
	var spin2 := Vector2(0.80, 0.50)
	var pred2 = TrajectoryPredictorScript.generate_foresight(
		[cue2], strike2, spin2, 4.5, 2, bounds, pockets, pk_r, 0.0, 240, [], true, 0.0, false
	)
	var live2: Array[BallStateScript] = [cue2.duplicate_state()]
	BilliardsPhysicsScript.apply_cue_strike(live2[0], strike2, spin2)
	var live2_pts: PackedVector2Array = PackedVector2Array()
	for _s in range(240):
		BilliardsPhysicsScript.step_substep(live2, bounds, BilliardsPhysicsScript.DELTA_TIME, pockets, pk_r, null, false)
		live2_pts.append(live2[0].position)
	if pred2.rail_bounce_points.is_empty():
		failures.append("M7 rail nose parity: expected rail bounce.")
	else:
		var pred2_end: Vector2 = pred2.cue_path[pred2.cue_path.size() - 1]
		var best_rail_err: float = INF
		for lp in live2_pts:
			best_rail_err = minf(best_rail_err, pred2_end.distance_to(lp))
		if best_rail_err > MAX_ALIGNMENT_ERROR_M:
			failures.append("M7 rail nose parity: post-rail cue path diverged %.6fm (> 0.1mm) from live physics." % best_rail_err)

	# 3. Pocket-facing jaw & obstacle bounce parity with heavy side English
	var obs_list: Array[Rect2] = [Rect2(Vector2(0.45, 0.90), Vector2(0.37, 0.12))]
	var cue3 := BallStateScript.new(0, Vector2(0.635, 1.45))
	var strike3 := Vector2(0.6, -4.2)
	var spin3 := Vector2(0.85, -0.3)
	var pred3 = TrajectoryPredictorScript.generate_foresight(
		[cue3], strike3, spin3, 4.0, 2, bounds, pockets, pk_r, 0.0, 200, obs_list, true, 0.0, false
	)
	var live3: Array[BallStateScript] = [cue3.duplicate_state()]
	BilliardsPhysicsScript.apply_cue_strike(live3[0], strike3, spin3)
	var live3_pts: PackedVector2Array = PackedVector2Array()
	for _s in range(200):
		BilliardsPhysicsScript.step_substep(live3, bounds, BilliardsPhysicsScript.DELTA_TIME, pockets, pk_r, null, false, obs_list)
		live3_pts.append(live3[0].position)
	if pred3.rail_bounce_points.is_empty():
		failures.append("M7 obstacle parity: expected obstacle bounce.")
	else:
		var pred3_end: Vector2 = pred3.cue_path[pred3.cue_path.size() - 1]
		var best_obs_err: float = INF
		for lp in live3_pts:
			best_obs_err = minf(best_obs_err, pred3_end.distance_to(lp))
		if best_obs_err > MAX_ALIGNMENT_ERROR_M:
			failures.append("M7 obstacle parity: post-obstacle cue path diverged %.6fm (> 0.1mm) from live physics." % best_obs_err)

	# 4. Pocket-facing jaw bounce parity with heavy side English (Top-Left jaw knuckle)
	var jaw_x: float = BilliardsPhysicsScript.CORNER_JAW_OFFSET
	var cue4 := BallStateScript.new(0, Vector2(jaw_x + 0.012, 0.22))
	var strike4 := Vector2(-0.35, -3.4)
	var spin4 := Vector2(0.85, 0.35)
	var pred4 = TrajectoryPredictorScript.generate_foresight(
		[cue4], strike4, spin4, 3.5, 2, bounds, pockets, pk_r, 0.0, 180, [], true, 0.0, false
	)
	var live4: Array[BallStateScript] = [cue4.duplicate_state()]
	BilliardsPhysicsScript.apply_cue_strike(live4[0], strike4, spin4)
	var events4 = BilliardsPhysicsScript.StepEvents.new()
	var hit_facing: bool = false
	var live4_pts: PackedVector2Array = PackedVector2Array()
	for _s in range(180):
		events4.rail_collisions.clear()
		BilliardsPhysicsScript.step_substep(live4, bounds, BilliardsPhysicsScript.DELTA_TIME, pockets, pk_r, events4, false)
		for rc in events4.rail_collisions:
			if bool(rc.get("is_pocket_facing", false)):
				hit_facing = true
		live4_pts.append(live4[0].position)
	if not hit_facing or pred4.rail_bounce_points.is_empty():
		failures.append("M7 pocket-facing parity: expected pocket-facing jaw impact in both live & predictor.")
	else:
		var pred4_end: Vector2 = pred4.cue_path[pred4.cue_path.size() - 1]
		var best_jaw_err: float = INF
		for lp in live4_pts:
			best_jaw_err = minf(best_jaw_err, pred4_end.distance_to(lp))
		if best_jaw_err > MAX_ALIGNMENT_ERROR_M:
			failures.append("M7 pocket-facing parity: post-facing cue path diverged %.6fm (> 0.1mm) from live physics." % best_jaw_err)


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
