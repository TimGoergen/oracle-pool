extends RefCounted

const BallStateScript = preload("res://src/core/physics/BallState.gd")
const BilliardsPhysicsScript = preload("res://src/core/physics/BilliardsPhysics.gd")
const TrajectoryPredictorScript = preload("res://src/core/physics/TrajectoryPredictor.gd")
const SoundFXScript = preload("res://src/audio/SoundFX.gd")
const TableScene = preload("res://src/table/Table.tscn")
const HUDScene = preload("res://src/ui/HUD.tscn")
const StartScreenScene = preload("res://src/ui/StartScreen.tscn")
const SkillShopScript = preload("res://src/ui/SkillShopPanel.gd")


func run() -> Array[String]:
	var failures: Array[String] = []
	_test_progression_defaults_and_persistence(failures)
	_test_shop_escalating_pricing_and_2tap_confirm(failures)
	_test_charge_accrual_stacking_and_momentum(failures)
	_test_bank_shot_exclusions_jaw_and_rail_runner(failures)
	_test_economy_modes_solo_scaled_2p_and_sandbox(failures)
	_test_solo_layout_catalog_and_flow(failures)
	_test_solo_ball_color_and_style_variety(failures)
	_test_active_skills_table_and_scratch_shield(failures)
	_test_solo_lives_and_second_wind(failures)
	_test_hud_split_right_lane_and_start_screen(failures)
	return failures


func _test_progression_defaults_and_persistence(failures: Array[String]) -> void:
	var test_prog_path: String = "user://test_m6_progression.json"
	var test_save_path: String = "user://test_m6_save.json"
	GameStateStore.clear_saved_game(test_prog_path)
	GameStateStore.clear_saved_game(test_save_path)

	var fresh: Dictionary = GameStateStore.load_progression(test_prog_path)
	if int(fresh["credits"]) != 0 or int(fresh["unlocked_slots"]) != 1:
		failures.append("Progression default: expected 0 CR and 1 unlocked slot.")
	if not (fresh["skill_ranks"] as Dictionary).is_empty() or not (fresh["equipped_skills"] as Array).is_empty():
		failures.append("Progression default: new player should start with 0 unlocked/equipped skills.")

	# Save & load round-trip + sanitization of corrupted/out-of-range fields
	var dirty := {
		"credits": 625,
		"unlocked_slots": 99, # should clamp to 3
		"skill_ranks": {
			"oracle_sight": 5, # should clamp to 3
			"vibrio_overdrive": 2,
			"fake_skill": 2, # should be dropped
		},
		"equipped_skills": ["oracle_sight", "oracle_sight", "power_surge", "vibrio_overdrive"],
		"cleared_stage_ids": [3, 1, 3, -2],
	}
	if not GameStateStore.save_progression(dirty, test_prog_path):
		failures.append("Progression persistence: save_progression() failed.")
	var loaded: Dictionary = GameStateStore.load_progression(test_prog_path)
	if int(loaded["credits"]) != 625 or int(loaded["unlocked_slots"]) != 3:
		failures.append("Progression sanitize: expected 625 CR & 3 slots, got %s/%s." % [str(loaded["credits"]), str(loaded["unlocked_slots"])])
	if ProgressionManager.get_skill_rank(loaded, "oracle_sight") != 3 or ProgressionManager.get_skill_rank(loaded, "fake_skill") != 0:
		failures.append("Progression sanitize: skill rank clamping or invalid-id filtering failed.")
	var eq: Array = loaded["equipped_skills"] as Array
	if eq.size() != 2 or eq[0] != "oracle_sight" or eq[1] != "vibrio_overdrive":
		failures.append("Progression sanitize: equipped_skills did not deduplicate & filter unlocked skills: %s" % str(eq))
	if loaded.has("cleared_stage_ids"):
		failures.append("Progression sanitize: legacy cleared_stage_ids should be stripped cleanly.")

	# Write dummy save_game file and verify reset_progression wipes BOTH files
	var f := FileAccess.open(test_save_path, FileAccess.WRITE)
	f.store_string("{\"version\":1,\"game_mode\":0,\"balls\":[{\"id\":0}]}")
	f.close()
	var after_reset: Dictionary = GameStateStore.reset_progression(test_prog_path, test_save_path)
	if int(after_reset["credits"]) != 0 or int(after_reset["unlocked_slots"]) != 1 or not (after_reset["skill_ranks"] as Dictionary).is_empty():
		failures.append("Reset progression: did not restore clean defaults.")
	if GameStateStore.has_saved_game(test_save_path):
		failures.append("Reset progression: must also wipe active save_game.json.")

	GameStateStore.clear_saved_game(test_prog_path)
	GameStateStore.clear_saved_game(test_save_path)


func _test_shop_escalating_pricing_and_2tap_confirm(failures: Array[String]) -> void:
	# Verify escalating +50 CR Rank 1 unlock curve and exact 15,950 CR full mastery total (7 skills)
	var prog: Dictionary = ProgressionManager.default_progression()
	prog["credits"] = 15950

	var expected_unlock_costs: Array[int] = [150, 200, 250, 300, 350, 400, 450]
	for idx in range(SkillCatalog.SKILL_IDS.size()):
		var sid: String = SkillCatalog.SKILL_IDS[idx]
		var cost: int = ProgressionManager.get_next_skill_cost(prog, sid)
		if cost != expected_unlock_costs[idx]:
			failures.append("Escalating unlock #%d (%s): expected %d CR, got %d CR." % [idx + 1, sid, expected_unlock_costs[idx], cost])
		var res: Dictionary = ProgressionManager.purchase_skill(prog, sid, false)
		if not bool(res.get("ok", false)) or int(res.get("cost", -1)) != expected_unlock_costs[idx]:
			failures.append("Escalating purchase #%d (%s) failed: %s" % [idx + 1, sid, str(res)])

	# Upgrade all 6 skills to R2 (500) and R3 (1250)
	for sid in SkillCatalog.SKILL_IDS:
		var r2: Dictionary = ProgressionManager.purchase_skill(prog, sid, false)
		var r3: Dictionary = ProgressionManager.purchase_skill(prog, sid, false)
		if not bool(r2.get("ok", false)) or int(r2.get("cost", 0)) != 500:
			failures.append("Rank 2 upgrade (%s): expected 500 CR." % sid)
		if not bool(r3.get("ok", false)) or int(r3.get("cost", 0)) != 1250:
			failures.append("Rank 3 upgrade (%s): expected 1250 CR." % sid)
		var r4: Dictionary = ProgressionManager.purchase_skill(prog, sid, false)
		if bool(r4.get("ok", false)):
			failures.append("Max rank guard: rank 4 purchase should be rejected for %s." % sid)

	# Unlock Slot 2 (400) & Slot 3 (1200) -> exact 0 CR left!
	var s2: Dictionary = ProgressionManager.purchase_slot(prog)
	var s3: Dictionary = ProgressionManager.purchase_slot(prog)
	var s4: Dictionary = ProgressionManager.purchase_slot(prog)
	if not bool(s2.get("ok", false)) or int(s2.get("cost", 0)) != 400:
		failures.append("Slot 2 unlock expected 400 CR.")
	if not bool(s3.get("ok", false)) or int(s3.get("cost", 0)) != 1200:
		failures.append("Slot 3 unlock expected 1200 CR.")
	if bool(s4.get("ok", false)):
		failures.append("Slot 4 unlock should be rejected (max 3 slots).")
	if int(prog["credits"]) != 0:
		failures.append("Full mastery cost check: expected exact 15,950 CR total (0 remaining), got %d remaining." % int(prog["credits"]))

	# Insufficient funds rejection
	var broke: Dictionary = ProgressionManager.default_progression()
	broke["credits"] = 149
	var fail_buy: Dictionary = ProgressionManager.purchase_skill(broke, "oracle_sight", true)
	if bool(fail_buy.get("ok", false)) or int(broke["credits"]) != 149:
		failures.append("Insufficient funds: purchase at 149 CR must be rejected without mutating credits.")

	# SkillShopPanel inline 2-tap confirmation & mid-rack loadout lock
	var shop = SkillShopScript.new()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(shop)

	var p_ui: Dictionary = ProgressionManager.default_progression()
	p_ui["credits"] = 400
	shop.open_panel(p_ui, true)
	# Tap 1 on oracle_sight -> arms confirm without buying
	shop._on_buy_skill_pressed("oracle_sight")
	if shop.get_pending_confirm_key() != "skill:oracle_sight" or ProgressionManager.get_skill_rank(shop.get_progression_snapshot(), "oracle_sight") != 0:
		failures.append("SkillShopPanel 2-tap: first tap must arm confirmation without purchasing.")
	# Tap 1 on power_surge -> switches arm without buying either
	shop._on_buy_skill_pressed("power_surge")
	if shop.get_pending_confirm_key() != "skill:power_surge" or int(shop.get_progression_snapshot()["credits"]) != 400:
		failures.append("SkillShopPanel 2-tap: tapping a different skill should switch confirm arm without spending.")
	# Tap 2 on power_surge -> purchases for 150 CR and auto-equips into Slot 1
	shop._on_buy_skill_pressed("power_surge")
	var snap: Dictionary = shop.get_progression_snapshot()
	if ProgressionManager.get_skill_rank(snap, "power_surge") != 1 or int(snap["credits"]) != 250 or not ProgressionManager.is_skill_equipped(snap, "power_surge"):
		failures.append("SkillShopPanel 2-tap: second tap failed to purchase & auto-equip power_surge (250 CR left).")
	# Next locked skill should now cost 200 CR
	if ProgressionManager.get_next_skill_cost(snap, "oracle_sight") != 200:
		failures.append("SkillShopPanel escalating price: second unlock must step up to 200 CR.")

	# Mid-rack loadout lock: allow_loadout_edit = false blocks unequip/equip but allows purchasing
	shop.open_panel(snap, false)
	shop._on_equip_skill_pressed("power_surge")
	if not ProgressionManager.is_skill_equipped(shop.get_progression_snapshot(), "power_surge"):
		failures.append("Mid-rack loadout lock: unequip must be blocked during active rack.")
	shop._on_buy_skill_pressed("oracle_sight")
	shop._on_buy_skill_pressed("oracle_sight")
	var mid_snap: Dictionary = shop.get_progression_snapshot()
	if ProgressionManager.get_skill_rank(mid_snap, "oracle_sight") != 1 or ProgressionManager.is_skill_equipped(mid_snap, "oracle_sight"):
		failures.append("Mid-rack shop: should allow buying oracle_sight mid-rack without auto-equipping into active rack.")

	tree.root.remove_child(shop)
	shop.free()


func _test_charge_accrual_stacking_and_momentum(failures: Array[String]) -> void:
	var prog: Dictionary = ProgressionManager.default_progression()
	prog["unlocked_slots"] = 3
	prog["skill_ranks"] = {"oracle_sight": 1, "vibrio_overdrive": 1, "midas_shot": 2}
	prog["equipped_skills"] = ["oracle_sight", "vibrio_overdrive", "midas_shot"]

	var sess := ProgressionManager.MatchSession.new()
	sess.begin_match(Table.GameMode.SOLO_CLEAR, true, 15, prog, false)
	if sess.charge != 0:
		failures.append("Charge start: new rack must start at 0 Charge.")

	var ok_out := BaseRuleset.ShotOutcome.new()
	# 3 consecutive single-ball pots -> 10 + 15 + 20 = 45 Charge (unlocks R1 vibrio_overdrive @ 45!)
	sess.record_shot(0, true, 0, {"pocketed_ids": [1], "rail_contact_ball_ids": [], "cue_scratched": false}, ok_out)
	sess.record_shot(0, false, 0, {"pocketed_ids": [2], "rail_contact_ball_ids": [], "cue_scratched": false}, ok_out)
	sess.record_shot(0, false, 0, {"pocketed_ids": [3], "rail_contact_ball_ids": [], "cue_scratched": false}, ok_out)
	if sess.charge != 45 or not sess.can_activate_skill("vibrio_overdrive") or sess.can_activate_skill("oracle_sight"):
		failures.append("Charge pacing: after 3 consecutive pots expected 45 Charge (vibrio ready, sight @ 55 not yet), got %d." % sess.charge)

	# 4th shot: Bank + Multi-Pot (2 balls, 1 banked) + streak 4 (+15) -> 20 + 15 + 15 + 15 = +65 -> 110 Charge!
	sess.record_shot(0, false, 0, {"pocketed_ids": [4, 5], "rail_contact_ball_ids": [4], "cue_scratched": false}, ok_out)
	if sess.charge != 110:
		failures.append("Charge accrual: expected 110 Charge after bank multi-pot streak, got %d." % sess.charge)

	# Stack 2 skills (oracle_sight @ 55 + midas_shot R2 @ 45 = 100 <= 110)
	if not sess.activate_skill("oracle_sight") or not sess.activate_skill("midas_shot"):
		failures.append("Skill stacking: should allow activating both oracle_sight (55) and midas_shot R2 (45) from 110 Charge.")
	if sess.reserved_charge != 100 or sess.get_available_charge() != 10:
		failures.append("Skill reserve: expected 100 reserved / 10 available, got %d / %d." % [sess.reserved_charge, sess.get_available_charge()])
	if sess.activate_skill("oracle_sight") or sess.activate_skill("vibrio_overdrive"):
		failures.append("Skill commit guard: double-activate or activating beyond available Charge must fail.")

	# Strike consumes reserved Charge -> 10 remaining; shot uses Midas R2 (2.5x) on 1 ball (+1 CR) + streak 5 (+1 CR) = 2 base CR -> +3 midas bonus = 5 total CR, +0 Charge!
	sess.on_strike_started(0)
	if sess.charge != 10 or sess.reserved_charge != 0:
		failures.append("Strike spend: expected 10 Charge remaining and 0 reserved after strike, got %d/%d." % [sess.charge, sess.reserved_charge])
	var res: Dictionary = sess.record_shot(0, false, 0, {"pocketed_ids": [6], "bank_shot_ball_ids": [], "cue_scratched": false}, ok_out)
	if int(res["charge_gained"]) != 0 or sess.charge != 10:
		failures.append("Momentum rule: skill-assisted shot must earn 0 Charge (charge=%d)." % sess.charge)
	if int(res["shot_cr"]) != 5 or sess.midas_bonus_cr != 3:
		failures.append("Midas R2 (2.5x): expected 5 total shot CR (3 bonus) on 2 base CR shot, got %d (%d bonus)." % [int(res["shot_cr"]), sess.midas_bonus_cr])


func _test_bank_shot_exclusions_jaw_and_rail_runner(failures: Array[String]) -> void:
	# 1. Verify Table.is_rail_adjacent_to_pocket() geometry
	if not Table.is_rail_adjacent_to_pocket(Vector2.RIGHT, 0) or not Table.is_rail_adjacent_to_pocket(Vector2.RIGHT, 2):
		failures.append("Bank filter: Left rail (RIGHT normal) must be adjacent to Top-Left (0) and Mid-Left (2).")
	if Table.is_rail_adjacent_to_pocket(Vector2.RIGHT, 1) or Table.is_rail_adjacent_to_pocket(Vector2.RIGHT, 3):
		failures.append("Bank filter: Left rail (RIGHT normal) must NOT be adjacent to Right pockets (1, 3).")
	if not Table.is_rail_adjacent_to_pocket(Vector2.DOWN, 0) or Table.is_rail_adjacent_to_pocket(Vector2.DOWN, 4):
		failures.append("Bank filter: Top rail adjacency mismatch.")

	var table = TableScene.instantiate()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(table)
	table.start_mode(Table.GameMode.SOLO_CLEAR, "eight_ball_rack")

	# 2. Pocket jaw / facing rattle into pocket 0 -> NOT a bank shot
	table._shot_pocketed_ids.assign([1])
	table._shot_pocketed_map = {1: 0}
	table._shot_ball_cushion_impacts = {} # Pocket-facing collisions are excluded before insertion
	if not table._compute_true_bank_ball_ids().is_empty():
		failures.append("Bank filter: pocket-facing jaw rattle must not count as a bank shot.")

	# 3. Rail-runner skimming down Left rail (normal=RIGHT) into Top-Left (pk 0) -> NOT a bank shot
	table._shot_ball_cushion_impacts = {1: [{"normal": Vector2.RIGHT, "is_obstacle": false}]}
	if not table._compute_true_bank_ball_ids().is_empty():
		failures.append("Bank filter: rail-runner along Left rail into Top-Left pocket must NOT count as a bank shot.")

	# 4. True cross-table bank off Left rail (normal=RIGHT) into Mid-Right (pk 3) -> IS a bank shot
	table._shot_pocketed_map = {1: 3}
	var cross_bank: Array[int] = table._compute_true_bank_ball_ids()
	if cross_bank.size() != 1 or cross_bank[0] != 1:
		failures.append("Bank filter: cross-table bank off Left rail into Mid-Right pocket must count as a bank shot.")

	# 5. Obstacle bumper bank into any pocket -> IS a bank shot
	table._shot_pocketed_map = {1: 0}
	table._shot_ball_cushion_impacts = {1: [{"normal": Vector2.UP, "is_obstacle": true}]}
	var obs_bank: Array[int] = table._compute_true_bank_ball_ids()
	if obs_bank.size() != 1 or obs_bank[0] != 1:
		failures.append("Bank filter: bumper obstacle rebound into pocket must count as a bank shot.")

	# 6. Live 480Hz physics verification: rail-runner along Left rail into Top-Left pocket (pk 0)
	var b0 := BallState.new(0, Vector2(0.16, 0.88))
	var b1 := BallState.new(1, Vector2(0.10, 0.50))
	var rr_balls: Array[BallState] = [b0, b1]
	table.load_balls(rr_balls)
	# Aim slightly left-of-center so ball 1 hits Left rail before gliding into Top-Left pocket
	var rr_dir: Vector2 = (Vector2(0.06, 0.34) - b1.position).normalized()
	b0.position = b1.position - rr_dir * 0.22
	table.load_balls(rr_balls)
	table.set_aim_angle(rr_dir.angle())
	table.execute_strike(5.2)
	for _f in range(420):
		table._physics_process(1.0 / 60.0)
		if not table.is_simulating:
			break
	if b1.is_pocketed and table.progression_session.bank_shots != 0:
		failures.append("Live rail-runner: skimming Left rail into Top-Left pocket falsely awarded %d bank shot(s)." % table.progression_session.bank_shots)

	tree.root.remove_child(table)
	table.free()


func _test_economy_modes_solo_scaled_2p_and_sandbox(failures: Array[String]) -> void:
	var prog: Dictionary = ProgressionManager.default_progression()
	var sess := ProgressionManager.MatchSession.new()

	# 1. Solo Clear scaled efficiency bonuses:
	# 15-ball rack (<=18 shots: 2 balls=2 + 12 clear + 8 efficiency = 22 CR)
	sess.begin_match(Table.GameMode.SOLO_CLEAR, true, 15, prog, false)
	var win_out := BaseRuleset.ShotOutcome.new()
	win_out.match_over = true
	win_out.winner = 0
	sess.record_shot(0, true, 0, {"pocketed_ids": [1, 2], "bank_shot_ball_ids": [], "cue_scratched": false}, BaseRuleset.ShotOutcome.new())
	var solo_rec: Dictionary = sess.finalize_match(17, win_out, prog)
	if int(solo_rec["earned_total"]) != 22 or int(prog["credits"]) != 22:
		failures.append("Solo Clear 15-ball economy: expected 2 balls + 12 clear + 8 efficiency = 22 CR, got %d." % int(solo_rec["earned_total"]))

	# 6-ball sprint (<=9 shots: 1 ball=1 + 5 clear + 3 fast = 9 CR)
	sess.begin_match(Table.GameMode.SOLO_CLEAR, true, 6, prog, false)
	sess.record_shot(0, false, 0, {"pocketed_ids": [1], "bank_shot_ball_ids": [], "cue_scratched": false}, BaseRuleset.ShotOutcome.new())
	var solo6_rec: Dictionary = sess.finalize_match(8, win_out, prog)
	if int(solo6_rec["earned_total"]) != 9:
		failures.append("Solo Clear 6-ball economy: expected 1 ball + 5 clear + 3 fast = 9 CR, got %d." % int(solo6_rec["earned_total"]))

	# 9-ball diamond (good tier <=15 shots: 1 ball=1 + 7 clear + 2 good = 10 CR)
	sess.begin_match(Table.GameMode.SOLO_CLEAR, true, 9, prog, false)
	sess.record_shot(0, false, 0, {"pocketed_ids": [1], "bank_shot_ball_ids": [], "cue_scratched": false}, BaseRuleset.ShotOutcome.new())
	var solo9_rec: Dictionary = sess.finalize_match(14, win_out, prog)
	if int(solo9_rec["earned_total"]) != 10:
		failures.append("Solo Clear 9-ball good tier economy: expected 1 ball + 7 clear + 2 good = 10 CR, got %d." % int(solo9_rec["earned_total"]))

	# 2. 8-Ball vs AI: AI shots pay 0 CR/0 Charge; assigned Solids ignores opponent Stripes; loss keeps consolation CR
	sess.begin_match(Table.GameMode.EIGHT_BALL, true, 15, prog, false)
	sess.record_shot(1, false, EightBallRules.Group.STRIPES, {"pocketed_ids": [9, 10], "bank_shot_ball_ids": [], "cue_scratched": false}, BaseRuleset.ShotOutcome.new())
	if sess.balls_cr != 0 or sess.charge != 0:
		failures.append("8-Ball AI isolation: AI shots must never grant human CR or Charge.")
	# Human (Solids) pots ball 2 (own) and ball 11 (opponent) -> only ball 2 counts (+1 CR)
	sess.record_shot(0, false, EightBallRules.Group.SOLIDS, {"pocketed_ids": [2, 11], "bank_shot_ball_ids": [], "cue_scratched": false}, BaseRuleset.ShotOutcome.new())
	if sess.balls_cr != 1 or sess.multi_pot_cr != 0:
		failures.append("8-Ball group filter: only own group balls should count for CR/multi-pot (got %d/%d)." % [sess.balls_cr, sess.multi_pot_cr])
	var lose_out := BaseRuleset.ShotOutcome.new()
	lose_out.match_over = true
	lose_out.winner = 1
	var loss_rec: Dictionary = sess.finalize_match(8, lose_out, prog)
	if int(loss_rec["earned_total"]) != 1:
		failures.append("8-Ball consolation: expected 1 CR consolation shot earnings on loss, got %d." % int(loss_rec["earned_total"]))

	# 3. 2P Local earns 0 CR & reports status note
	sess.begin_match(Table.GameMode.EIGHT_BALL, false, 15, prog, false)
	sess.record_shot(0, false, 0, {"pocketed_ids": [1, 2], "bank_shot_ball_ids": [1], "cue_scratched": false}, BaseRuleset.ShotOutcome.new())
	var local_rec: Dictionary = sess.finalize_match(10, win_out, prog)
	if int(local_rec["earned_total"]) != 0 or String(local_rec["status_note"]).find("2P Local") == -1:
		failures.append("2P Local policy: expected 0 CR and 2P Local status note.")

	# 4. Sandbox taint persists past Reset Standard & Continue save round-trip
	var table = TableScene.instantiate()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(table)
	var hud = table.get_node("HUDLayer/HUD")
	table.start_mode(Table.GameMode.SOLO_CLEAR, "eight_ball_rack")
	hud.upgrade_data.set_sandbox_values(4.2, -1, 0.90, 12.0, false)
	if not table.progression_session.sandbox_tainted:
		failures.append("Sandbox taint: activating sandbox overrides must taint the active rack.")
	hud.upgrade_data.reset_to_standard()
	if not table.progression_session.sandbox_tainted:
		failures.append("Sandbox anti-exploit: clicking Reset Standard mid-rack must NOT clear sandbox_tainted.")
	if hud.credit_label.text != "SANDBOX":
		failures.append("HUD sandbox indicator: CreditLabel must show SANDBOX while rack is tainted, got '%s'." % hud.credit_label.text)

	var test_sb_save: String = "user://test_m6_sb_save.json"
	GameStateStore.save_game(table, 2, test_sb_save)
	var table2 = TableScene.instantiate()
	tree.root.add_child(table2)
	table2.restore_saved_game(GameStateStore.load_game(test_sb_save))
	if not table2.progression_session.sandbox_tainted:
		failures.append("Sandbox Continue anti-exploit: restoring saved tainted rack must preserve sandbox_tainted.")
	var sb_rec: Dictionary = table2.progression_session.finalize_match(15, win_out, prog)
	if int(sb_rec["earned_total"]) != 0:
		failures.append("Sandbox payout: tainted rack must pay 0 CR on completion.")

	# Sandbox credit grant adds CR for testing & taints active rack
	var bal_before: int = int(table.progression.get("credits", 0))
	var bal_after: int = table.grant_credits_for_sandbox(1000)
	if bal_after != bal_before + 1000 or not table.progression_session.sandbox_tainted:
		failures.append("Sandbox credit grant: expected balance +1000 and sandbox_tainted=true.")

	# 5. Legacy Arcade save (game_mode=3) is rejected cleanly by has_saved_game() and restore_saved_game()
	var legacy_save: String = "user://test_m6_legacy_arcade.json"
	var lf := FileAccess.open(legacy_save, FileAccess.WRITE)
	lf.store_string("{\"version\":2,\"game_mode\":3,\"balls\":[{\"id\":0,\"px\":0.6,\"py\":1.8}]}")
	lf.close()
	if GameStateStore.has_saved_game(legacy_save):
		failures.append("Legacy save guard: removed game_mode=3 must not report as valid saved game.")
	if table2.restore_saved_game(GameStateStore.load_game(legacy_save)):
		failures.append("Legacy save guard: Table.restore_saved_game() must return false for removed game_mode=3.")
	GameStateStore.clear_saved_game(legacy_save)

	GameStateStore.clear_saved_game(test_sb_save)
	tree.root.remove_child(table2)
	table2.free()
	tree.root.remove_child(table)
	table.free()


func _test_solo_layout_catalog_and_flow(failures: Array[String]) -> void:
	var bounds: Rect2 = BilliardsPhysicsScript.get_default_table_bounds()
	var pockets: PackedVector2Array = BilliardsPhysicsScript.get_default_pockets(bounds)
	var r: float = BilliardsPhysicsScript.BALL_RADIUS
	var min_sep: float = r * 2.0 - 0.0001
	var cx: float = bounds.get_center().x

	if SoloLayoutCatalog.LAYOUT_IDS.size() != 12:
		failures.append("SoloLayoutCatalog: expected 12 layouts, got %d." % SoloLayoutCatalog.LAYOUT_IDS.size())

	var sym_count: int = 0
	var rack_count: int = 0
	for lid in SoloLayoutCatalog.LAYOUT_IDS:
		var bs_list: Array[BallState] = SoloLayoutCatalog.build_ball_states(lid, bounds)
		var obj_count: int = bs_list.size() - 1
		if bs_list.is_empty() or bs_list[0].id != 0:
			failures.append("SoloLayoutCatalog (%s): cue ball (id=0) must be at index 0." % lid)
		if obj_count < 6 or obj_count > 15:
			failures.append("SoloLayoutCatalog (%s): expected 6..15 object balls, got %d." % [lid, obj_count])

		var seen_ids: Dictionary = {}
		for i in range(bs_list.size()):
			var b: BallState = bs_list[i]
			if seen_ids.has(b.id):
				failures.append("SoloLayoutCatalog (%s): duplicate ball id %d." % [lid, b.id])
			seen_ids[b.id] = true

			# Inside felt bounds with >= BALL_RADIUS margin
			if (
				b.position.x < bounds.position.x + r
				or b.position.x > bounds.end.x - r
				or b.position.y < bounds.position.y + r
				or b.position.y > bounds.end.y - r
			):
				failures.append("SoloLayoutCatalog (%s): ball %d at %s violates rail clearance." % [lid, b.id, str(b.position)])

			# Outside all 6 pockets
			for pk in pockets:
				if b.position.distance_to(pk) < BilliardsPhysicsScript.DEFAULT_POCKET_RADIUS + 0.01:
					failures.append("SoloLayoutCatalog (%s): ball %d at %s starts inside/too close to pocket %s." % [lid, b.id, str(b.position), str(pk)])

			# Zero ball-to-ball overlap
			for j in range(i + 1, bs_list.size()):
				var d: float = b.position.distance_to(bs_list[j].position)
				if d < min_sep:
					failures.append("SoloLayoutCatalog (%s): balls %d & %d overlap (dist=%.5f < %.5f)." % [lid, b.id, bs_list[j].id, d, min_sep])

		if SoloLayoutCatalog.is_clustered_rack(lid):
			rack_count += 1
		if SoloLayoutCatalog.is_symmetrical_setup(lid):
			sym_count += 1
			# Verify strict horizontal mirror symmetry about cx for every object ball
			for i in range(1, bs_list.size()):
				var p: Vector2 = bs_list[i].position
				var mirror := Vector2(cx * 2.0 - p.x, p.y)
				var matched: bool = false
				for j in range(1, bs_list.size()):
					if bs_list[j].position.distance_to(mirror) <= 0.0005:
						matched = true
						break
				if not matched:
					failures.append("SoloLayoutCatalog (%s): ball %d at %s has no horizontal mirror partner at %s." % [lid, bs_list[i].id, str(p), str(mirror)])

	if rack_count != 5 or sym_count != 7:
		failures.append("SoloLayoutCatalog: expected 5 clustered racks & 7 symmetrical setups, got %d & %d." % [rack_count, sym_count])

	# Random picker never repeats excluded layout back-to-back and covers variety
	var seen_picks: Dictionary = {}
	var prev_lid: String = "cosmic_ring"
	for _k in range(60):
		var picked: String = SoloLayoutCatalog.pick_random_layout_id(prev_lid)
		if picked == prev_lid or not SoloLayoutCatalog.is_valid_layout(picked):
			failures.append("SoloLayoutCatalog.pick_random_layout_id: returned invalid or back-to-back duplicate '%s'." % picked)
		seen_picks[picked] = true
		prev_lid = picked
	if seen_picks.size() < 5:
		failures.append("SoloLayoutCatalog.pick_random_layout_id: poor randomness (only %d distinct layouts in 60 picks)." % seen_picks.size())

	# End-to-end Table + HUD Solo layout flow: BREAK vs PLAY, RETRY same layout, NEW RACK different layout, save/restore
	var table = TableScene.instantiate()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(table)
	var hud = table.get_node("HUDLayer/HUD")

	table.start_mode(Table.GameMode.SOLO_CLEAR, "cosmic_ring")
	var sr_sym: SoloClearRules = table.ruleset as SoloClearRules
	if sr_sym.turn_state != BaseRuleset.TurnState.PLAY or sr_sym.initial_ball_count != 10:
		failures.append("Solo symmetrical start: Cosmic Ring should start in PLAY with 10 balls (got state=%d balls=%d)." % [sr_sym.turn_state, sr_sym.initial_ball_count])
	if hud.mode_label.text.find("COSMIC RING") == -1:
		failures.append("Solo HUD header: expected 'COSMIC RING' in mode_label, got '%s'." % hud.mode_label.text)

	table.start_mode(Table.GameMode.SOLO_CLEAR, "nine_ball_diamond")
	var sr_rack: SoloClearRules = table.ruleset as SoloClearRules
	if sr_rack.turn_state != BaseRuleset.TurnState.BREAK or sr_rack.initial_ball_count != 9:
		failures.append("Solo clustered rack start: 9-Ball Diamond should start in BREAK with 9 balls.")

	# Save & restore preserves layout_id, layout_name, initial_ball_count, is_clustered_rack
	var layout_save: String = "user://test_m6_solo_layout_save.json"
	table.start_mode(Table.GameMode.SOLO_CLEAR, "hourglass")
	GameStateStore.save_game(table, 3, layout_save)
	var table2 = TableScene.instantiate()
	tree.root.add_child(table2)
	table2.restore_saved_game(GameStateStore.load_game(layout_save))
	var sr2: SoloClearRules = table2.ruleset as SoloClearRules
	if table2.current_solo_layout_id != "hourglass" or sr2.layout_name != "Hourglass" or sr2.initial_ball_count != 10 or sr2.is_clustered_rack:
		failures.append("Solo layout save/restore: expected Hourglass (10 balls, non-clustered), got '%s'/%d/%s." % [sr2.layout_name, sr2.initial_ball_count, str(sr2.is_clustered_rack)])
	GameStateStore.clear_saved_game(layout_save)
	tree.root.remove_child(table2)
	table2.free()

	# RETRY RACK after Solo fail replays exact same layout ("hourglass")
	var fail_out := BaseRuleset.ShotOutcome.new()
	fail_out.match_over = true
	fail_out.winner = BaseRuleset.PlayerId.PLAYER_2
	fail_out.message = "OUT OF TURNS! (4 BALLS LEFT)"
	table.ruleset.winner = BaseRuleset.PlayerId.PLAYER_2
	table.ruleset.turn_state = BaseRuleset.TurnState.MATCH_OVER
	hud._on_table_rules_updated(fail_out)
	if hud.result_action_button.text != "RETRY RACK":
		failures.append("Solo fail result button: expected 'RETRY RACK', got '%s'." % hud.result_action_button.text)
	hud._on_result_action_pressed()
	if table.current_solo_layout_id != "hourglass":
		failures.append("Solo RETRY RACK: must replay exact failed layout 'hourglass', got '%s'." % table.current_solo_layout_id)

	# NEW RACK after Solo win picks a different random layout
	var win_out2 := BaseRuleset.ShotOutcome.new()
	win_out2.match_over = true
	win_out2.winner = BaseRuleset.PlayerId.PLAYER_1
	win_out2.message = "HOURGLASS CLEARED IN 11 SHOTS!"
	table.ruleset.winner = BaseRuleset.PlayerId.PLAYER_1
	table.ruleset.turn_state = BaseRuleset.TurnState.MATCH_OVER
	hud._on_table_rules_updated(win_out2)
	if hud.result_action_button.text != "NEW RACK":
		failures.append("Solo win result button: expected 'NEW RACK', got '%s'." % hud.result_action_button.text)
	hud._on_result_action_pressed()
	if table.current_solo_layout_id == "hourglass" or not SoloLayoutCatalog.is_valid_layout(table.current_solo_layout_id):
		failures.append("Solo NEW RACK: must pick a fresh non-repeating layout after clear, got '%s'." % table.current_solo_layout_id)

	tree.root.remove_child(table)
	table.free()


func _test_solo_ball_color_and_style_variety(failures: Array[String]) -> void:
	var bounds: Rect2 = BilliardsPhysicsScript.get_default_table_bounds()
	var cx: float = bounds.get_center().x

	# 1. Verify >= 2 balls-per-color rule & mirror symmetry across all 12 layouts and K = 1..5
	for lid in SoloLayoutCatalog.LAYOUT_IDS:
		var bs_list: Array[BallState] = SoloLayoutCatalog.build_ball_states(lid, bounds)
		var obj_count: int = bs_list.size() - 1
		var is_sym: bool = SoloLayoutCatalog.is_symmetrical_setup(lid)
		var max_k: int = mini(5, int(obj_count / 2))

		for k in range(1, max_k + 1):
			var theme: Dictionary = BallStyleCatalog.generate_solo_theme(bs_list, bounds, is_sym, "", 0, k, "")
			if bool(theme.get("is_standard", true)):
				failures.append("BallStyleCatalog (%s, K=%d): forced custom theme returned standard." % [lid, k])
				continue
			var bmap: Dictionary = theme.get("balls", {}) as Dictionary
			if bmap.has("0"):
				failures.append("BallStyleCatalog (%s): cue ball (0) must never receive a custom object visual." % lid)
			if bmap.size() != obj_count:
				failures.append("BallStyleCatalog (%s, K=%d): expected %d ball entries, got %d." % [lid, k, obj_count, bmap.size()])

			var counts_by_color: Dictionary = {}
			for b in bs_list:
				if b.id == 0:
					continue
				var spec: Dictionary = bmap.get(str(b.id), {}) as Dictionary
				var cid: String = String(spec.get("color_id", ""))
				var st: String = String(spec.get("style", ""))
				if cid == "" or not BallStyleCatalog.is_valid_custom_style(st):
					failures.append("BallStyleCatalog (%s): invalid spec for ball %d: %s" % [lid, b.id, str(spec)])
				counts_by_color[cid] = int(counts_by_color.get(cid, 0)) + 1

			if counts_by_color.size() != k:
				failures.append("BallStyleCatalog (%s, K=%d): expected %d distinct colors, got %d (%s)." % [lid, k, k, counts_by_color.size(), str(counts_by_color)])
			for cid in counts_by_color.keys():
				if int(counts_by_color[cid]) < 2:
					failures.append("BallStyleCatalog (%s, K=%d): color '%s' appeared only %d time(s) (minimum is 2)." % [lid, k, str(cid), int(counts_by_color[cid])])

			# Mirror symmetry check on symmetrical layouts
			if is_sym:
				for i in range(1, bs_list.size()):
					var p: Vector2 = bs_list[i].position
					var mirror := Vector2(cx * 2.0 - p.x, p.y)
					for j in range(i + 1, bs_list.size()):
						if bs_list[j].position.distance_to(mirror) <= 0.001:
							var spec_a: Dictionary = bmap[str(bs_list[i].id)] as Dictionary
							var spec_b: Dictionary = bmap[str(bs_list[j].id)] as Dictionary
							if String(spec_a["color_id"]) != String(spec_b["color_id"]) or String(spec_a["style"]) != String(spec_b["style"]):
								failures.append("BallStyleCatalog symmetry (%s, K=%d): mirrored balls %d & %d differed (%s vs %s)." % [
									lid, k, bs_list[i].id, bs_list[j].id, str(spec_a), str(spec_b)
								])

	# 2. Verify random distribution includes standard balls AND varied custom counts/styles, always honoring >= 2 rule
	var sample_balls: Array[BallState] = SoloLayoutCatalog.build_ball_states("cosmic_ring", bounds)
	var saw_standard: bool = false
	var saw_custom: bool = false
	var seen_k: Dictionary = {}
	var seen_styles: Dictionary = {}
	var prev_sig: String = ""
	for _trial in range(120):
		var t: Dictionary = BallStyleCatalog.generate_solo_theme(sample_balls, bounds, true, prev_sig)
		prev_sig = String(t.get("signature", ""))
		if bool(t.get("is_standard", false)):
			saw_standard = true
		else:
			saw_custom = true
			seen_k[int(t.get("color_count", 0))] = true
			var bmap2: Dictionary = t.get("balls", {}) as Dictionary
			var c_counts: Dictionary = {}
			for bk in bmap2.keys():
				var sp: Dictionary = bmap2[bk] as Dictionary
				seen_styles[String(sp["style"])] = true
				var ck: String = String(sp["color_id"])
				c_counts[ck] = int(c_counts.get(ck, 0)) + 1
			for ck in c_counts.keys():
				if int(c_counts[ck]) < 2:
					failures.append("BallStyleCatalog random draw violated >=2 balls per color: %s" % str(c_counts))
	if not saw_standard or not saw_custom:
		failures.append("BallStyleCatalog random mix: expected both standard and custom themes over 120 draws.")
	if seen_k.size() < 4 or seen_styles.size() < 5:
		failures.append("BallStyleCatalog variety: expected >=4 color counts & >=5 styles, got k=%s styles=%s." % [str(seen_k.keys()), str(seen_styles.keys())])

	# 3. Verify Ball procedural texture generation for all 8 custom styles (6 original + neon_circuit & solar_nova)
	if BallStyleCatalog.CUSTOM_STYLES.size() != 8:
		failures.append("BallStyleCatalog: expected 8 custom ball styles, got %d." % BallStyleCatalog.CUSTOM_STYLES.size())
	for st_name in BallStyleCatalog.CUSTOM_STYLES:
		var tex: ImageTexture = Ball._get_or_create_ball_texture(1, {
			"style": st_name,
			"color": "#dc242e",
			"accent": "#f5f2e8",
			"color_id": "crimson",
		})
		if tex == null or tex.get_width() != 128 or tex.get_height() != 64:
			failures.append("Ball texture (%s): expected 128x64 ImageTexture." % st_name)

	# 3b. Verify CR-gated Solo ball skin generation & Random Unlocked Mix ownership isolation
	var fresh_prog: Dictionary = ProgressionManager.default_progression()
	var std_res: Dictionary = BallStyleCatalog.generate_solo_theme_for_progression(fresh_prog, sample_balls, bounds, true)
	if not bool(std_res.get("is_standard", false)):
		failures.append("BallStyleCatalog CR gating: new player must start with standard classic balls in Solo.")
	ProgressionManager.equip_ball_skin(fresh_prog, "random_unlocked")
	var empty_rand: Dictionary = BallStyleCatalog.generate_solo_theme_for_progression(fresh_prog, sample_balls, bounds, true)
	if not bool(empty_rand.get("is_standard", false)):
		failures.append("BallStyleCatalog CR gating: random_unlocked with 0 paid skins must stay classic regulation.")

	fresh_prog["credits"] = 2000
	ProgressionManager.purchase_ball_skin(fresh_prog, "marbled_swirl", false)
	ProgressionManager.purchase_ball_skin(fresh_prog, "solar_nova", true)
	ProgressionManager.purchase_cosmetic_color(fresh_prog, ThemeCatalog.CAT_BALL, "solar_nova", "royal_fire", true)
	var nova_fire: Dictionary = BallStyleCatalog.generate_solo_theme_for_progression(fresh_prog, sample_balls, bounds, true)
	var allowed_fire: Array[String] = ThemeCatalog.get_ball_palette_swatch_ids("royal_fire")
	if bool(nova_fire.get("is_standard", true)):
		failures.append("BallStyleCatalog CR gating: equipped solar_nova should generate custom theme.")
	else:
		var nb: Dictionary = nova_fire.get("balls", {}) as Dictionary
		for bk in nb.keys():
			var sp: Dictionary = nb[bk] as Dictionary
			if String(sp["style"]) != BallStyleCatalog.STYLE_SOLAR_NOVA or not allowed_fire.has(String(sp["color_id"])):
				failures.append("BallStyleCatalog palette filter: unexpected style/color %s for solar_nova+royal_fire." % str(sp))

	ProgressionManager.equip_ball_skin(fresh_prog, "random_unlocked")
	for _r in range(30):
		var rt: Dictionary = BallStyleCatalog.generate_solo_theme_for_progression(fresh_prog, sample_balls, bounds, true)
		if not bool(rt.get("is_standard", false)):
			var rskin: String = String(rt.get("skin_id", ""))
			if rskin != "marbled_swirl" and rskin != "solar_nova":
				failures.append("BallStyleCatalog random_unlocked leaked unowned skin '%s'." % rskin)

	# 4. Verify Table integration: 8-Ball/9-Ball stay standard; Solo persists visuals on Save/Continue & RETRY RACK
	var table = TableScene.instantiate()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(table)
	var hud = table.get_node("HUDLayer/HUD")

	for comp_mode in [Table.GameMode.EIGHT_BALL, Table.GameMode.NINE_BALL]:
		table.start_mode(comp_mode)
		if not table.current_solo_ball_visuals.is_empty():
			failures.append("Ball styles mode guard: competitive mode %d must keep standard balls." % comp_mode)

	table.start_mode(Table.GameMode.SOLO_CLEAR, "cosmic_ring")
	var custom_theme: Dictionary = BallStyleCatalog.generate_solo_theme(table.balls, table.table_bounds, true, "", 0, 2, BallStyleCatalog.STYLE_RINGS)
	table.apply_solo_ball_visuals(custom_theme)
	var saved_sig: String = String(table.current_solo_ball_visuals.get("signature", ""))

	var vis_save: String = "user://test_m6_ball_visuals.json"
	GameStateStore.save_game(table, 1, vis_save)
	var table2 = TableScene.instantiate()
	tree.root.add_child(table2)
	table2.restore_saved_game(GameStateStore.load_game(vis_save))
	if String(table2.current_solo_ball_visuals.get("signature", "")) != saved_sig:
		failures.append("Ball visuals Continue: expected restored signature '%s', got '%s'." % [saved_sig, String(table2.current_solo_ball_visuals.get("signature", ""))])
	GameStateStore.clear_saved_game(vis_save)
	tree.root.remove_child(table2)
	table2.free()

	# RETRY RACK preserves exact Solo layout AND ball theme
	var fail_out := BaseRuleset.ShotOutcome.new()
	fail_out.match_over = true
	fail_out.winner = BaseRuleset.PlayerId.PLAYER_2
	fail_out.message = "OUT OF TURNS!"
	table.ruleset.winner = BaseRuleset.PlayerId.PLAYER_2
	table.ruleset.turn_state = BaseRuleset.TurnState.MATCH_OVER
	hud._on_table_rules_updated(fail_out)
	hud._on_result_action_pressed()
	if table.current_solo_layout_id != "cosmic_ring" or String(table.current_solo_ball_visuals.get("signature", "")) != saved_sig:
		failures.append("Solo RETRY RACK: expected preserved layout & ball theme signature '%s', got '%s'/'%s'." % [
			saved_sig, table.current_solo_layout_id, String(table.current_solo_ball_visuals.get("signature", ""))
		])

	tree.root.remove_child(table)
	table.free()


func _test_active_skills_table_and_scratch_shield(failures: Array[String]) -> void:
	var table = TableScene.instantiate()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(table)
	var hud = table.get_node("HUDLayer/HUD")

	# Equip Oracle Sight R3, Vibrio Overdrive R3, Power Surge R3
	var prog: Dictionary = ProgressionManager.default_progression()
	prog["unlocked_slots"] = 3
	prog["skill_ranks"] = {
		"oracle_sight": 3,
		"vibrio_overdrive": 3,
		"power_surge": 3,
		"gravity_well": 3,
		"scratch_shield": 2,
	}
	prog["equipped_skills"] = ["oracle_sight", "vibrio_overdrive", "power_surge"]
	table.progression = prog
	table.start_mode(Table.GameMode.SOLO_CLEAR, "eight_ball_rack")
	table.progression_session.charge = 150
	table.skills_state_changed.emit()

	# Baseline check before activation
	if not is_equal_approx(table.foresight_max_distance, 2.6) or table.foresight_max_bounces != 0:
		failures.append("Baseline check: expected 2.6m / 0 bounces before skill activation.")
	if not is_equal_approx(hud.spin_widget.safe_radius, 0.65) or not is_equal_approx(hud.power_plunger.max_power_mps, 8.5):
		failures.append("Baseline check: expected 0.65 spin / 8.5 m/s power before skill activation.")

	# Activate all 3 skills (35 + 25 + 25 = 85 <= 150)
	if not table.activate_skill("oracle_sight") or not table.activate_skill("vibrio_overdrive") or not table.activate_skill("power_surge"):
		failures.append("Skill activation: failed to activate equipped R3 skills from 150 Charge.")
	if not is_equal_approx(table.foresight_max_distance, 4.5) or table.foresight_max_bounces != -1:
		failures.append("Oracle Sight R3: expected 4.5m / unlimited bounces when active.")
	if not is_equal_approx(hud.spin_widget.safe_radius, 0.92):
		failures.append("Vibrio Overdrive R3: expected 0.92 safe radius when active.")
	if not is_equal_approx(hud.power_plunger.max_power_mps, 11.5) or not hud.power_plunger.power_boost_active:
		failures.append("Power Surge R3: expected 11.5 m/s max power and power_boost_active=true.")

	# Test Gravity Well R3 (+30% pocket radius) & Scratch Shield R2 (saves 8-ball scratch-on-8!)
	prog["equipped_skills"] = ["gravity_well", "scratch_shield"]
	table.progression = prog
	table.start_mode(Table.GameMode.EIGHT_BALL)
	table.progression_session.charge = 150
	table.activate_skill("gravity_well")
	var expected_grav_r: float = BilliardsPhysicsScript.DEFAULT_POCKET_RADIUS * 1.30
	if not is_equal_approx(table.get_effective_pocket_radius(), expected_grav_r):
		failures.append("Gravity Well R3: expected effective pocket radius %.4f, got %.4f." % [expected_grav_r, table.get_effective_pocket_radius()])

	# Setup 8-ball final shot where cue ball scratches straight into Top-Left pocket while potting 8-ball
	table.start_mode(Table.GameMode.EIGHT_BALL)
	var er: EightBallRules = table.ruleset as EightBallRules
	er.turn_state = BaseRuleset.TurnState.PLAY
	er.player_groups = [EightBallRules.Group.SOLIDS, EightBallRules.Group.STRIPES]
	# Leave only cue ball (0) and 8-ball (8) lined up into Top-Left pocket
	var pk0: Vector2 = table.pockets[0]
	var dir_to_pk: Vector2 = (pk0 - Vector2(0.45, 0.45)).normalized()
	var b0 := BallState.new(0, Vector2(0.45, 0.45))
	var b8 := BallState.new(8, Vector2(0.45, 0.45) + dir_to_pk * 0.22)
	var b9 := BallState.new(9, Vector2(1.05, 2.20)) # opponent stripe still on table
	var custom_balls: Array[BallState] = [b0, b8, b9]
	table.load_balls(custom_balls)
	table.progression_session.charge = 150
	table.activate_skill("scratch_shield")
	table.set_aim_angle(dir_to_pk.angle())
	table.set_spin_offset(Vector2(0.0, 0.6)) # follow so cue follows 8-ball into Top-Left pocket!
	table.execute_strike(6.5)

	var finished: bool = false
	for _frame in range(420):
		table._physics_process(1.0 / 60.0)
		if not table.is_simulating:
			finished = true
			break
	if not finished:
		failures.append("Scratch Shield 8-ball test: simulation did not finish in 420 frames.")
	elif er.turn_state != BaseRuleset.TurnState.MATCH_OVER or er.winner != BaseRuleset.PlayerId.PLAYER_1:
		failures.append("Scratch Shield R2: potting 8-ball with follow scratch should be saved for a PLAYER_1 win (winner=%d)." % er.winner)

	# Verify Scratch Shield R1 (negates foul/BIH, passes turn in 8-Ball) & R3 (preserves streak)
	prog["skill_ranks"]["scratch_shield"] = 1
	prog["equipped_skills"] = ["scratch_shield"]
	table.progression = prog
	table.start_mode(Table.GameMode.EIGHT_BALL)
	var er1: EightBallRules = table.ruleset as EightBallRules
	er1.turn_state = BaseRuleset.TurnState.PLAY
	er1.player_groups = [EightBallRules.Group.SOLIDS, EightBallRules.Group.STRIPES]
	var sb0 := BallState.new(0, Vector2(0.42, 0.42))
	var sb1 := BallState.new(1, Vector2(0.42, 0.42) + dir_to_pk * 0.20)
	var sb2 := BallState.new(2, Vector2(0.95, 2.00))
	var sb9 := BallState.new(9, Vector2(1.05, 2.20))
	var s1_balls: Array[BallState] = [sb0, sb1, sb2, sb9]
	table.load_balls(s1_balls)
	table.progression_session.charge = 150
	table.activate_skill("scratch_shield")
	table.set_aim_angle(dir_to_pk.angle())
	table.set_spin_offset(Vector2(0.0, 0.6))
	table.execute_strike(6.5)
	for _frame in range(420):
		table._physics_process(1.0 / 60.0)
		if not table.is_simulating:
			break
	if er1.turn_state == BaseRuleset.TurnState.BALL_IN_HAND or er1.current_player != BaseRuleset.PlayerId.PLAYER_2:
		failures.append("Scratch Shield R1: expected no Ball-in-Hand and clean turn pass to AI (state=%d, player=%d)." % [er1.turn_state, er1.current_player])

	# Verify SoundFX synthesizes new Milestone 6 cues cleanly
	for cue_name in ["upgrade_chime", "skill_activate"]:
		var wav: AudioStreamWAV = SoundFXScript.get_sample(cue_name)
		if wav == null or wav.data.size() < 200:
			failures.append("SoundFX: synthesized '%s' WAV is missing or empty." % cue_name)

	tree.root.remove_child(table)
	table.free()


func _test_solo_lives_and_second_wind(failures: Array[String]) -> void:
	# Verify Option B starting lives scaling by ball count (<=10 -> 3, 11-15 -> 4, 16+ -> 5)
	if (
		SoloClearRules.get_starting_lives_for_ball_count(6) != 3
		or SoloClearRules.get_starting_lives_for_ball_count(10) != 3
		or SoloClearRules.get_starting_lives_for_ball_count(11) != 4
		or SoloClearRules.get_starting_lives_for_ball_count(15) != 4
		or SoloClearRules.get_starting_lives_for_ball_count(16) != 5
		or SoloClearRules.get_starting_lives_for_ball_count(18) != 5
	):
		failures.append("SoloClearRules scaled lives: expected 3 (<=10), 4 (11-15), 5 (16+).")

	var sr := SoloClearRules.new()
	sr.setup_layout("cosmic_ring", "Cosmic Ring", 10, false)
	var dummy_balls: Array[BallState] = [
		BallState.new(0, Vector2(0.6, 1.8)),
		BallState.new(1, Vector2(0.4, 0.7)),
		BallState.new(2, Vector2(0.8, 0.7)),
	]
	if sr.lives_remaining != 3:
		failures.append("SoloClearRules 10-ball: expected 3 lives, got %d." % sr.lives_remaining)

	# Shot 1: dry shot (0 pocketed) costs 1 life (3 -> 2)
	var out1: BaseRuleset.ShotOutcome = sr.evaluate_shot({"pocketed_ids": [], "cue_scratched": false}, dummy_balls)
	if out1.match_over or sr.lives_remaining != 2:
		failures.append("SoloClearRules dry shot: expected 2 lives left, got %d (over=%s)." % [sr.lives_remaining, str(out1.match_over)])

	# Shot 2: legal pocket keeps lives at 2
	dummy_balls[1].is_pocketed = true
	var out2: BaseRuleset.ShotOutcome = sr.evaluate_shot({"pocketed_ids": [1], "cue_scratched": false}, dummy_balls)
	if out2.match_over or sr.lives_remaining != 2:
		failures.append("SoloClearRules legal pocket: expected lives to stay 2, got %d." % sr.lives_remaining)

	# Shot 3: scratch costs 1 life (2 -> 1) and enters Ball-in-Hand
	var out3: BaseRuleset.ShotOutcome = sr.evaluate_shot({"pocketed_ids": [0], "cue_scratched": true}, dummy_balls)
	if out3.match_over or sr.lives_remaining != 1 or out3.next_state != BaseRuleset.TurnState.BALL_IN_HAND:
		failures.append("SoloClearRules scratch: expected 1 life left + BIH, got %d." % sr.lives_remaining)

	# Shot 4: final miss drops lives to 0 -> Rack Loss (PLAYER_2 winner)
	var out4: BaseRuleset.ShotOutcome = sr.evaluate_shot({"pocketed_ids": [], "cue_scratched": false}, dummy_balls)
	if not out4.match_over or sr.lives_remaining != 0 or out4.winner != BaseRuleset.PlayerId.PLAYER_2:
		failures.append("SoloClearRules 0 lives: expected match_over loss (winner=1), got over=%s winner=%d." % [str(out4.match_over), out4.winner])

	# Strict 0 CR on Solo failure
	var prog: Dictionary = ProgressionManager.default_progression()
	var sess := ProgressionManager.MatchSession.new()
	sess.begin_match(Table.GameMode.SOLO_CLEAR, true, 15, prog, false)
	sess.record_shot(0, false, 0, {"pocketed_ids": [1], "rail_contact_ball_ids": [], "cue_scratched": false}, BaseRuleset.ShotOutcome.new())
	var fail_rec: Dictionary = sess.finalize_match(4, out4, prog)
	if int(fail_rec["earned_total"]) != 0 or int(prog["credits"]) != 0 or String(fail_rec["status_note"]).find("Rack Failed") == -1:
		failures.append("Solo strict payout: failed Solo rack must award 0 CR, got %s." % str(fail_rec))

	# End-to-end Second Wind in Solo and disabled in 8-Ball / 9-Ball + save/restore of lives_remaining
	var table = TableScene.instantiate()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(table)
	var hud = table.get_node("HUDLayer/HUD")

	var sw_prog: Dictionary = ProgressionManager.default_progression()
	sw_prog["unlocked_slots"] = 2
	sw_prog["skill_ranks"] = {"second_wind": 1, "oracle_sight": 1}
	sw_prog["equipped_skills"] = ["second_wind", "oracle_sight"]
	table.progression = sw_prog
	table.start_mode(Table.GameMode.SOLO_CLEAR, "eight_ball_rack")
	if hud.shot_label.text != "LIVES: 4":
		failures.append("Solo HUD label (15-ball rack): expected 'LIVES: 4', got '%s'." % hud.shot_label.text)

	table.progression_session.charge = 120
	if not table.activate_skill("second_wind"):
		failures.append("Second Wind R1: failed to activate in Solo with 120 Charge.")
	var solo_r: SoloClearRules = table.ruleset as SoloClearRules
	if solo_r.lives_remaining != 5 or table.progression_session.charge != 55 or hud.shot_label.text != "LIVES: 5":
		failures.append("Second Wind R1 Solo (15-ball): expected 5 lives & 55 Charge left, got lives=%d charge=%d label='%s'." % [
			solo_r.lives_remaining, table.progression_session.charge, hud.shot_label.text
		])

	# Save & restore preserves lives_remaining = 5
	var sw_save: String = "user://test_m6_solo_lives.json"
	GameStateStore.save_game(table, 2, sw_save)
	var table2 = TableScene.instantiate()
	tree.root.add_child(table2)
	table2.restore_saved_game(GameStateStore.load_game(sw_save))
	if (table2.ruleset as SoloClearRules).lives_remaining != 5:
		failures.append("Solo lives persistence: expected restored lives_remaining=5, got %d." % (table2.ruleset as SoloClearRules).lives_remaining)
	GameStateStore.clear_saved_game(sw_save)
	tree.root.remove_child(table2)
	table2.free()

	# Second Wind R3 (+2 lives @ 45 Charge) in 10-ball Solo (starts at 3 -> 5 lives)
	sw_prog["skill_ranks"]["second_wind"] = 3
	table.progression = sw_prog
	table.start_mode(Table.GameMode.SOLO_CLEAR, "cosmic_ring")
	if hud.shot_label.text != "LIVES: 3":
		failures.append("Solo HUD label (10-ball Cosmic Ring): expected 'LIVES: 3', got '%s'." % hud.shot_label.text)
	table.progression_session.charge = 90
	if not table.activate_skill("second_wind"):
		failures.append("Second Wind R3: failed to activate in Solo.")
	var solo_r3: SoloClearRules = table.ruleset as SoloClearRules
	if solo_r3.lives_remaining != 5 or table.progression_session.charge != 45:
		failures.append("Second Wind R3 Solo: expected 5 lives & 45 Charge left, got lives=%d charge=%d." % [solo_r3.lives_remaining, table.progression_session.charge])

	# Second Wind must be blocked in 8-Ball & 9-Ball (cannot waste Charge where there is no life limit)
	for comp_mode in [Table.GameMode.EIGHT_BALL, Table.GameMode.NINE_BALL]:
		table.start_mode(comp_mode)
		table.progression_session.charge = 150
		if table.activate_skill("second_wind") or table.progression_session.charge != 150:
			failures.append("Second Wind competitive guard: must not activate or spend Charge in mode %d." % comp_mode)

	tree.root.remove_child(table)
	table.free()


func _test_hud_split_right_lane_and_start_screen(failures: Array[String]) -> void:
	var table = TableScene.instantiate()
	var start = StartScreenScene.instantiate()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(table)
	tree.root.add_child(start)
	var hud = table.get_node("HUDLayer/HUD")

	# Check split right lane geometry at both 16:9 (1080x1920) and 20:9 (1080x2400):
	# Aligned strictly to table outer top/bottom edges, ~35% SkillBar / ~65% PowerPlunger, generous gap
	for vp in [Vector2(1080, 1920), Vector2(1080, 2400)]:
		hud.apply_safe_area_insets(vp, Rect2i())
		var table_outer: Rect2 = table.get_table_outer_rect()
		var sb_rect := Rect2(hud.skill_bar.position, hud.skill_bar.size)
		var pp_rect := Rect2(hud.power_plunger.position, hud.power_plunger.size)
		if sb_rect.intersects(pp_rect):
			failures.append("Right-lane split (%s): SkillBar %s overlaps PowerPlunger %s." % [str(vp), str(sb_rect), str(pp_rect)])
		if sb_rect.position.y < table_outer.position.y - 1.0 or pp_rect.end.y > table_outer.end.y + 1.0:
			failures.append("Right-lane bounds (%s): right lane [%.1f..%.1f] must stay within table outer bounds [%.1f..%.1f]." % [
				str(vp), sb_rect.position.y, pp_rect.end.y, table_outer.position.y, table_outer.end.y
			])
		var gap_px: float = pp_rect.position.y - sb_rect.end.y
		if gap_px < 36.0:
			failures.append("Right-lane gap (%s): expected >= 36px gap between SkillBar and PowerPlunger, got %.1fpx." % [str(vp), gap_px])
		var sb_ratio: float = sb_rect.size.y / maxf(1.0, sb_rect.size.y + pp_rect.size.y)
		if absf(sb_ratio - 0.35) > 0.02 or absf(sb_rect.position.x - pp_rect.position.x) > 1.0:
			failures.append("Right-lane split (%s): expected ~35%% SkillBar / 65%% PowerPlunger ratio, got %.2f%%." % [str(vp), sb_ratio * 100.0])

	# 1P mode shows SkillBar; 2P Local hides SkillBar while keeping PowerPlunger stationary
	var pp_pos_1p: Vector2 = hud.power_plunger.position
	table.vs_ai = true
	table.start_mode(Table.GameMode.EIGHT_BALL)
	if not hud.skill_bar.visible:
		failures.append("SkillBar visibility: must be visible in 1P 8-Ball vs AI.")
	table.vs_ai = false
	table.start_mode(Table.GameMode.EIGHT_BALL)
	if hud.skill_bar.visible:
		failures.append("SkillBar visibility: must be hidden in 2P Local.")
	if hud.power_plunger.position != pp_pos_1p:
		failures.append("Muscle memory: PowerPlunger position must remain fixed in bottom half during 2P Local.")
	if hud.result_start_screen_button == null or hud.result_start_screen_button.text != "START SCREEN":
		failures.append("ResultBanner: expected ResultStartScreenButton ('START SCREEN') to be present.")

	# Verify clean 3-mode menu across StartScreen and SettingsPanel (Arcade removed)
	if StartScreen.MODE_LABELS != ["SOLO", "8-BALL", "9-BALL"] or SettingsPanel.MODE_LABELS != ["SOLO", "8-BALL", "9-BALL"]:
		failures.append("Mode menu: expected ['SOLO', '8-BALL', '9-BALL'] in StartScreen & SettingsPanel.")

	# StartScreen 3-row BottomThird + SkillsButton + Settings Reset Progression
	if start.skills_button == null or start.skill_shop_panel == null:
		failures.append("StartScreen: missing SkillsButton or SkillShopPanel.")
	else:
		start.open_skill_shop()
		if not start.skill_shop_panel.visible or not start.modal_backdrop.visible:
			failures.append("StartScreen: open_skill_shop() must reveal SkillShopPanel and ModalBackdrop.")
		start.skill_shop_panel.close_panel()
		if start.skill_shop_panel.visible or start.modal_backdrop.visible:
			failures.append("StartScreen: closing SkillShopPanel must hide panel and ModalBackdrop.")

		# Verify StartScreen reset_progression_data clears both progression & save files
		var rp_prog: String = "user://test_ss_prog.json"
		var rp_save: String = "user://test_ss_save.json"
		GameStateStore.save_progression({"credits": 500, "unlocked_slots": 2, "skill_ranks": {"oracle_sight": 1}, "equipped_skills": ["oracle_sight"]}, rp_prog)
		GameStateStore.save_game(table, 3, rp_save)
		start.progression = GameStateStore.load_progression(rp_prog)
		start.refresh_continue_state(rp_save)
		start.refresh_skills_button()
		if start.continue_button.disabled or start.skills_button.text.find("500") == -1:
			failures.append("StartScreen state: expected enabled Continue and 500 CR on SkillsButton before reset.")
		start.reset_progression_data(rp_prog, rp_save)
		if not start.continue_button.disabled or start.skills_button.text.find("0 CR") == -1:
			failures.append("StartScreen reset: expected disabled Continue and 0 CR after reset_progression_data().")
		GameStateStore.clear_saved_game(rp_prog)
		GameStateStore.clear_saved_game(rp_save)

	tree.root.remove_child(start)
	start.free()
	tree.root.remove_child(table)
	table.free()
