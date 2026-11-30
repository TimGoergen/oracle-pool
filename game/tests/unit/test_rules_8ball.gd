extends RefCounted

const BallStateScript = preload("res://src/core/physics/BallState.gd")
const BilliardsPhysicsScript = preload("res://src/core/physics/BilliardsPhysics.gd")
const BaseRulesetScript = preload("res://src/core/rules/BaseRuleset.gd")
const EightBallRulesScript = preload("res://src/core/rules/EightBallRules.gd")
const NineBallRulesScript = preload("res://src/core/rules/NineBallRules.gd")
const BilliardAIScript = preload("res://src/core/ai/BilliardAI.gd")


func run() -> Array[String]:
	var failures: Array[String] = []
	_test_8ball_open_closed_and_fouls(failures)
	_test_8ball_early_and_winning_outcomes(failures)
	_test_9ball_rotation_pushout_and_three_foul(failures)
	_test_ai_solver_accuracy_and_budget(failures)
	return failures


func _make_full_8ball_states() -> Array[BallStateScript]:
	var balls: Array[BallStateScript] = []
	for id in range(16):
		balls.append(BallStateScript.new(id, Vector2(0.2 + float(id % 4) * 0.2, 0.3 + float(id / 4) * 0.2)))
	return balls


## Milestone 4 Acceptance Test #1 (Part A):
## 8-Ball open/closed assignment, illegal first contact, scratch -> BALL_IN_HAND, and no-rail foul.
func _test_8ball_open_closed_and_fouls(failures: Array[String]) -> void:
	var rules = EightBallRulesScript.new()
	var balls: Array[BallStateScript] = _make_full_8ball_states()

	# 1. Legal break pocketing solid #2 -> table remains OPEN, shooter continues
	balls[2].is_pocketed = true
	var break_out = rules.evaluate_shot({
		"first_contact_id": 1,
		"rail_after_contact": true,
		"pocketed_ids": [2],
		"cue_scratched": false,
		"rail_contact_ball_ids": [1, 3, 5, 9],
	}, balls)
	if not rules.is_table_open() or not break_out.turn_continues or break_out.is_foul:
		failures.append("8-Ball break: table should remain open and shooter should continue.")

	# 2. First legal pocket after break (#3 Solid) -> Player 1 assigned Solids, Player 2 Stripes
	balls[3].is_pocketed = true
	var assign_out = rules.evaluate_shot({
		"first_contact_id": 3,
		"rail_after_contact": true,
		"pocketed_ids": [3],
		"cue_scratched": false,
	}, balls)
	if rules.is_table_open() or rules.get_player_group(0) != EightBallRulesScript.Group.SOLIDS or rules.get_player_group(1) != EightBallRulesScript.Group.STRIPES:
		failures.append("8-Ball group assignment failed after pocketing solid #3.")
	if not assign_out.turn_continues:
		failures.append("8-Ball group assignment: Player 1 should continue turn.")

	# 3. Illegal first contact (Player 1 hits Stripe #10 first) -> FOUL + BALL_IN_HAND for Player 2
	var wrong_hit = rules.evaluate_shot({
		"first_contact_id": 10,
		"rail_after_contact": true,
		"pocketed_ids": [],
		"cue_scratched": false,
	}, balls)
	if not wrong_hit.is_foul or wrong_hit.next_state != BaseRulesetScript.TurnState.BALL_IN_HAND or wrong_hit.next_player != 1:
		failures.append("8-Ball illegal first contact should trigger FOUL + BALL_IN_HAND for opponent.")

	# 4. Scratch by Player 2 -> FOUL + BALL_IN_HAND for Player 1
	var scratch_out = rules.evaluate_shot({
		"first_contact_id": 11,
		"rail_after_contact": true,
		"pocketed_ids": [0],
		"cue_scratched": true,
	}, balls)
	if not scratch_out.is_foul or scratch_out.next_state != BaseRulesetScript.TurnState.BALL_IN_HAND or scratch_out.next_player != 0:
		failures.append("8-Ball scratch should trigger FOUL + BALL_IN_HAND for Player 1.")

	# 5. No rail after contact -> FOUL
	var no_rail = rules.evaluate_shot({
		"first_contact_id": 4,
		"rail_after_contact": false,
		"pocketed_ids": [],
		"cue_scratched": false,
	}, balls)
	if not no_rail.is_foul or no_rail.next_state != BaseRulesetScript.TurnState.BALL_IN_HAND:
		failures.append("8-Ball no rail after contact should trigger FOUL + BALL_IN_HAND.")


## Milestone 4 Acceptance Test #1 (Part B):
## 8-Ball early pocket loss, foul-with-8-ball loss, and clean 8-ball win.
func _test_8ball_early_and_winning_outcomes(failures: Array[String]) -> void:
	# Early 8-ball pocket -> immediate loss
	var r1 = EightBallRulesScript.new()
	var b1: Array[BallStateScript] = _make_full_8ball_states()
	r1.turn_state = BaseRulesetScript.TurnState.PLAY
	r1.player_groups[0] = EightBallRulesScript.Group.SOLIDS
	r1.player_groups[1] = EightBallRulesScript.Group.STRIPES
	b1[8].is_pocketed = true
	var early_loss = r1.evaluate_shot({
		"first_contact_id": 1,
		"rail_after_contact": true,
		"pocketed_ids": [8],
		"cue_scratched": false,
	}, b1)
	if not early_loss.match_over or early_loss.winner != 1:
		failures.append("8-Ball early pocket should award immediate win to opponent.")

	# Clean 8-ball win after clearing all solids
	var r2 = EightBallRulesScript.new()
	var b2: Array[BallStateScript] = _make_full_8ball_states()
	r2.turn_state = BaseRulesetScript.TurnState.PLAY
	r2.player_groups[0] = EightBallRulesScript.Group.SOLIDS
	r2.player_groups[1] = EightBallRulesScript.Group.STRIPES
	for solid_id in range(1, 8):
		b2[solid_id].is_pocketed = true
	b2[8].is_pocketed = true
	r2.called_pocket_id = 0
	var win_out = r2.evaluate_shot({
		"first_contact_id": 8,
		"rail_after_contact": false,
		"pocketed_ids": [8],
		"pocketed_pockets": {8: 0},
		"cue_scratched": false,
	}, b2)
	if not win_out.match_over or win_out.winner != 0:
		failures.append("8-Ball clean called-pocket win after clearing solids failed.")


## 9-Ball rotation, push-out, early 9-ball win, and three-foul rule verification.
func _test_9ball_rotation_pushout_and_three_foul(failures: Array[String]) -> void:
	var rules = NineBallRulesScript.new()
	var balls: Array[BallStateScript] = []
	for id in range(10):
		balls.append(BallStateScript.new(id, Vector2(0.3 + float(id % 3) * 0.2, 0.4 + float(id / 3) * 0.2)))

	# Legal break hitting 1-ball with no ball pocketed -> push-out available for Player 2
	var b_out = rules.evaluate_shot({
		"first_contact_id": 1,
		"rail_after_contact": true,
		"pocketed_ids": [],
		"lowest_ball_before_shot": 1,
		"cue_scratched": false,
	}, balls)
	if b_out.is_foul or not rules.push_out_available or rules.current_player != 1:
		failures.append("9-Ball break: expected push-out available for Player 2.")

	# Player 2 declares push-out and shoots without hitting any ball -> PUSH_OUT_OFFER
	if not rules.declare_push_out():
		failures.append("9-Ball: declare_push_out() should succeed immediately after break.")
	var po_out = rules.evaluate_shot({
		"first_contact_id": -1,
		"rail_after_contact": false,
		"pocketed_ids": [],
		"lowest_ball_before_shot": 1,
		"cue_scratched": false,
	}, balls)
	if po_out.is_foul or po_out.next_state != BaseRulesetScript.TurnState.PUSH_OUT_OFFER:
		failures.append("9-Ball: legal Push-Out should transition to PUSH_OUT_OFFER without foul.")

	# Player 1 accepts push-out, then commits 3 consecutive fouls (hitting 2-ball instead of 1-ball)
	rules.resolve_push_out(true)
	for f_idx in range(3):
		rules.current_player = 0
		var foul_res = rules.evaluate_shot({
			"first_contact_id": 2,
			"rail_after_contact": true,
			"pocketed_ids": [],
			"lowest_ball_before_shot": 1,
			"cue_scratched": false,
		}, balls)
		if f_idx < 2 and foul_res.match_over:
			failures.append("9-Ball: should not end match before 3rd consecutive foul.")
		if f_idx == 2 and (not foul_res.match_over or foul_res.winner != 1):
			failures.append("9-Ball: 3 consecutive fouls must award match win to opponent.")

	# Early 9-ball combo win on legal shot
	var r_win = NineBallRulesScript.new()
	r_win.turn_state = BaseRulesetScript.TurnState.PLAY
	balls[9].is_pocketed = true
	var combo_win = r_win.evaluate_shot({
		"first_contact_id": 1,
		"rail_after_contact": false,
		"pocketed_ids": [9],
		"lowest_ball_before_shot": 1,
		"cue_scratched": false,
	}, balls)
	if not combo_win.match_over or combo_win.winner != 0:
		failures.append("9-Ball: pocketing 9-ball on a legal 1-9 combo must win immediately.")


## Milestone 4 Acceptance Test #2:
## AI player generates legal candidate shot solutions using TrajectoryPredictor within < 200ms.
func _test_ai_solver_accuracy_and_budget(failures: Array[String]) -> void:
	var bounds: Rect2 = BilliardsPhysicsScript.get_default_table_bounds()
	var pockets: PackedVector2Array = BilliardsPhysicsScript.get_default_pockets(bounds)

	# Set up a clear potting opportunity for ball 1 into Top-Right pocket (1.27, 0.0)
	var cue := BallStateScript.new(0, Vector2(0.635, 1.30))
	var target := BallStateScript.new(1, Vector2(0.95, 0.40))
	var blocker := BallStateScript.new(9, Vector2(0.30, 0.90))
	var eight := BallStateScript.new(8, Vector2(0.60, 0.50))
	var balls: Array[BallStateScript] = [cue, target, blocker, eight]

	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var plan = BilliardAIScript.compute_shot(
		balls,
		[1],
		bounds,
		pockets,
		BilliardAIScript.Difficulty.ORACLE_MASTER,
		rng
	)

	print("  [BENCH] BilliardAI search time: %.2f ms (pockets_target=%s)" % [plan.elapsed_ms, str(plan.pockets_target)])

	if plan.elapsed_ms >= 200.0:
		failures.append("AI budget test: elapsed %.2fms exceeded < 200ms limit." % plan.elapsed_ms)
	if plan.target_ball_id != 1:
		failures.append("AI target test: expected legal target ball 1, got %d." % plan.target_ball_id)
	if not plan.pockets_target:
		failures.append("AI accuracy test: Oracle Master failed to find clean pocket shot for ball 1.")
