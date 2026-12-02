extends RefCounted

const BallStateScript = preload("res://src/core/physics/BallState.gd")
const BilliardsPhysicsScript = preload("res://src/core/physics/BilliardsPhysics.gd")
const TrajectoryPredictorScript = preload("res://src/core/physics/TrajectoryPredictor.gd")
const ArcadeRulesScript = preload("res://src/core/rules/ArcadeRules.gd")
const SoundFXScript = preload("res://src/audio/SoundFX.gd")
const TableScene = preload("res://src/table/Table.tscn")
const CampaignRes = preload("res://src/data/stages/campaign_stages.tres")


func run() -> Array[String]:
	var failures: Array[String] = []
	_test_stage_pipeline_and_obstacles(failures)
	_test_arcade_shot_budget_rules(failures)
	_test_audio_and_haptic_trigger_audit(failures)
	return failures


## Milestone 5 Acceptance Test #1:
## Stage loading initializes tables, obstacle blocks, ball positions, and shot budgets from .tres,
## and obstacle bumpers reflect balls in both live physics and TrajectoryPredictor.
func _test_stage_pipeline_and_obstacles(failures: Array[String]) -> void:
	if CampaignRes == null or CampaignRes.get_stage_count() < 5:
		failures.append("Stage pipeline: campaign_stages.tres failed to load all 5 campaign stages.")
		return

	var stage3 = CampaignRes.get_stage(2) # 3. Bumper Bank Corridor (has central obstacle)
	if stage3.obstacles.is_empty() or stage3.shot_budget != 3 or stage3.ball_ids.size() != 4:
		failures.append("Stage pipeline: Stage 3 metadata mismatch (obstacles/budget/balls).")
		return

	var table = TableScene.instantiate()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(table)

	table.start_mode(table.GameMode.ARCADE_CAMPAIGN, 2)
	if table.balls.size() != 4 or table.obstacles.size() != 1:
		failures.append("Stage pipeline: Table did not initialize Stage 3 balls (%d) and obstacles (%d)." % [
			table.balls.size(), table.obstacles.size()
		])

	# Shoot straight up into the central obstacle bumper (Rect2(0.41, 1.12, 0.45, 0.22))
	var bounds: Rect2 = BilliardsPhysicsScript.get_default_table_bounds()
	var cue := BallStateScript.new(0, Vector2(0.635, 1.80))
	var test_balls: Array[BallStateScript] = [cue]
	var foresight = TrajectoryPredictorScript.generate_foresight(
		test_balls,
		Vector2(0.0, -5.0),
		Vector2.ZERO,
		2.0,
		2,
		bounds,
		PackedVector2Array(),
		BilliardsPhysicsScript.DEFAULT_POCKET_RADIUS,
		0.0,
		400,
		stage3.obstacles
	)
	if foresight.rail_bounce_points.is_empty():
		failures.append("Obstacle physics: TrajectoryPredictor failed to detect bounce off Stage 3 bumper.")

	# Verify live physics bounces off the same bumper (vy reverses from negative to positive)
	BilliardsPhysicsScript.apply_cue_strike(cue, Vector2(0.0, -5.0), Vector2.ZERO)
	var reversed: bool = false
	for _f in range(30):
		BilliardsPhysicsScript.step_simulation(test_balls, bounds, PackedVector2Array(), BilliardsPhysicsScript.DEFAULT_POCKET_RADIUS, null, stage3.obstacles)
		if cue.velocity.y > 0.5:
			reversed = true
			break
	if not reversed:
		failures.append("Obstacle physics: live BilliardsPhysics did not reflect cue ball off Stage 3 bumper.")

	tree.root.remove_child(table)
	table.free()


func _test_arcade_shot_budget_rules(failures: Array[String]) -> void:
	var stage1 = CampaignRes.get_stage(0) # 2 balls, 2 shots
	var rules = ArcadeRulesScript.new()
	rules.setup_stage(stage1)

	var balls: Array[BallStateScript] = stage1.build_ball_states()
	# Shot 1: pocket ball 1 -> 1 shot left, not over
	balls[1].is_pocketed = true
	var out1 = rules.evaluate_shot({"pocketed_ids": [1], "cue_scratched": false}, balls)
	if out1.match_over or rules.shots_remaining != 1:
		failures.append("Arcade rules: expected 1 shot remaining after first pocket.")

	# Shot 2: pocket ball 2 -> STAGE CLEAR!
	balls[2].is_pocketed = true
	var out2 = rules.evaluate_shot({"pocketed_ids": [2], "cue_scratched": false}, balls)
	if not out2.match_over or not rules.stage_cleared:
		failures.append("Arcade rules: clearing all balls within shot budget must trigger stage_cleared.")

	# Fail case: exhaust shot budget without clearing
	rules.setup_stage(stage1)
	var balls_fail: Array[BallStateScript] = stage1.build_ball_states()
	rules.evaluate_shot({"pocketed_ids": [], "cue_scratched": false}, balls_fail)
	var out_fail = rules.evaluate_shot({"pocketed_ids": [], "cue_scratched": false}, balls_fail)
	if not out_fail.match_over or rules.stage_cleared:
		failures.append("Arcade rules: running out of shots must end stage as failed.")


## Milestone 5 Acceptance Test #2:
## Synthesized audio cues are valid PCM WAVs and trigger proportional volume + haptic scaling.
func _test_audio_and_haptic_trigger_audit(failures: Array[String]) -> void:
	var required_cues: Array[String] = ["cue_strike", "ball_clack", "rail_thud", "pocket_drop", "win_chime"]
	for cue_name in required_cues:
		var wav: AudioStreamWAV = SoundFXScript.get_sample(cue_name)
		if wav == null or wav.data.size() < 200:
			failures.append("Audio audit: synthesized sample '%s' is missing or empty." % cue_name)

	var sfx = SoundFXScript.new()
	sfx.play_ball_collision(1.0)
	sfx.play_ball_collision(8.0)
	sfx.play_rail_impact(1.5)
	sfx.play_rail_impact(7.5)
	sfx.play_cue_strike(6.0)
	sfx.play_pocket_drop()

	if sfx.trigger_log.size() != 6:
		failures.append("Audio/haptic audit: expected 6 logged triggers, got %d." % sfx.trigger_log.size())
	else:
		var soft_ball: Dictionary = sfx.trigger_log[0]
		var hard_ball: Dictionary = sfx.trigger_log[1]
		if hard_ball["volume_db"] <= soft_ball["volume_db"] or hard_ball["haptic_ms"] <= soft_ball["haptic_ms"]:
			failures.append("Audio/haptic audit: hard ball impact must have higher volume and longer haptic than soft impact.")
		var soft_rail: Dictionary = sfx.trigger_log[2]
		var hard_rail: Dictionary = sfx.trigger_log[3]
		if hard_rail["volume_db"] <= soft_rail["volume_db"] or hard_rail["haptic_ms"] <= soft_rail["haptic_ms"]:
			failures.append("Audio/haptic audit: hard rail impact must have higher volume and longer haptic than soft impact.")

	sfx.free()
