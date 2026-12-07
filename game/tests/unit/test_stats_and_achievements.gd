extends RefCounted

const TableScene = preload("res://src/table/Table.tscn")
const StartScreenScene = preload("res://src/ui/StartScreen.tscn")


func run() -> Array[String]:
	var failures: Array[String] = []
	_test_achievement_catalog_and_pool(failures)
	_test_all_14_achievements_and_credit_grants(failures)
	_test_sandbox_and_2p_local_exclusion(failures)
	_test_live_combo_carom_clean_sweep_and_break_and_run(failures)
	_test_stats_persistence_and_reset(failures)
	_test_achievement_toast_queue_and_non_blocking(failures)
	_test_ui_stats_panel_and_save_return(failures)
	return failures


func _test_achievement_catalog_and_pool(failures: Array[String]) -> void:
	if AchievementCatalog.ACHIEVEMENT_IDS.size() != 14:
		failures.append("AchievementCatalog: expected 14 achievements, got %d." % AchievementCatalog.ACHIEVEMENT_IDS.size())
	var pool: int = AchievementCatalog.get_total_reward_pool()
	if pool != 1050:
		failures.append("AchievementCatalog: expected exact 1,050 CR total reward pool, got %d CR." % pool)

	var seen: Dictionary = {}
	for aid in AchievementCatalog.ACHIEVEMENT_IDS:
		if seen.has(aid):
			failures.append("AchievementCatalog: duplicate achievement id '%s'." % aid)
		seen[aid] = true
		var def: Dictionary = AchievementCatalog.get_def(aid)
		if String(def.get("name", "")) == "" or String(def.get("description", "")) == "" or int(def.get("reward_cr", 0)) <= 0:
			failures.append("AchievementCatalog: invalid metadata for '%s'." % aid)


func _test_all_14_achievements_and_credit_grants(failures: Array[String]) -> void:
	var st: Dictionary = StatsManager.default_stats()
	var prog: Dictionary = ProgressionManager.default_progression()
	var ok_out := BaseRuleset.ShotOutcome.new()

	# 1. First Blood (+25 CR) + Chain Reaction (+50 CR) + Double Trouble (+50 CR) on a combo multi-pot shot -> +125 CR
	var u1: Array[Dictionary] = StatsManager.record_shot(
		st, prog, true, Table.GameMode.SOLO_CLEAR, 0, false, 0,
		{"pocketed_ids": [1, 2], "bank_shot_ball_ids": [], "combo_ball_ids": [2], "carom_ball_ids": [], "cue_scratched": false},
		ok_out, 1
	)
	if u1.size() != 3 or int(prog["credits"]) != 125:
		failures.append("StatsManager: expected 3 unlocks (first_pot, combo_artist, multi_pot_pro) & 125 CR, got %d unlocks / %d CR." % [u1.size(), int(prog["credits"])])

	# 2. 5 Bank Shots + 5-shot streak -> Bank Teller (+75) + In the Zone (+75) -> 275 CR
	for b_idx in range(5):
		StatsManager.record_shot(
			st, prog, true, Table.GameMode.SOLO_CLEAR, 0, false, 0,
			{"pocketed_ids": [3], "bank_shot_ball_ids": [3], "combo_ball_ids": [], "carom_ball_ids": [], "cue_scratched": false},
			ok_out, b_idx + 1
		)
	if not StatsManager.is_unlocked(st, "bank_specialist") or not StatsManager.is_unlocked(st, "streak_5") or int(prog["credits"]) != 275:
		failures.append("StatsManager: expected bank_specialist & streak_5 unlocked at 275 CR, got %d CR." % int(prog["credits"]))

	# 3. 10-shot streak + 50 & 250 balls -> Unstoppable (+125) + Table Regular (+50) + Century Club (+100) -> 550 CR
	st["balls_pocketed"] = 249
	StatsManager.record_shot(
		st, prog, true, Table.GameMode.SOLO_CLEAR, 0, false, 0,
		{"pocketed_ids": [4], "bank_shot_ball_ids": [], "combo_ball_ids": [], "carom_ball_ids": [], "cue_scratched": false},
		ok_out, 10
	)
	if not (StatsManager.is_unlocked(st, "streak_10") and StatsManager.is_unlocked(st, "sharpshooter_50") and StatsManager.is_unlocked(st, "century_potter")):
		failures.append("StatsManager: expected streak_10, sharpshooter_50, and century_potter unlocked.")
	if int(prog["credits"]) != 550:
		failures.append("StatsManager: expected 550 CR after streak & century unlocks, got %d." % int(prog["credits"]))

	# 4. 10 Active Skills -> Oracle Adept (+50) -> 600 CR
	for _s in range(10):
		StatsManager.record_skill_activated(st, prog, true)
	if not StatsManager.is_unlocked(st, "oracle_adept") or int(prog["credits"]) != 600:
		failures.append("StatsManager: expected oracle_adept after 10 skills at 600 CR, got %d." % int(prog["credits"]))

	# 5. Solo Flawless 15-ball clear (18 shots, then 16 shots) -> Solo Finisher (+50) + Clean Sweep (+100) -> 750 CR
	StatsManager.record_match_finished(st, prog, true, Table.GameMode.SOLO_CLEAR, true, 18, 15, 0, false)
	StatsManager.record_match_finished(st, prog, true, Table.GameMode.SOLO_CLEAR, true, 16, 15, 1, false)
	StatsManager.record_match_finished(st, prog, true, Table.GameMode.SOLO_CLEAR, true, 21, 15, 0, false)
	if int(st["best_solo_15_shots"]) != 16 or int(st["solo_flawless"]) != 2:
		failures.append("StatsManager: expected best_solo_15_shots=16 & solo_flawless=2, got %d / %d." % [int(st["best_solo_15_shots"]), int(st["solo_flawless"])])
	if int(prog["credits"]) != 750:
		failures.append("StatsManager: expected 750 CR after solo unlocks, got %d." % int(prog["credits"]))

	# 6. 8-Ball AI Win with Break & Run (+75 + +150) + 9-Ball AI Win (+75) -> exact 1,050 CR and 14/14 unlocked!
	StatsManager.record_match_finished(st, prog, true, Table.GameMode.EIGHT_BALL, true, 9, 15, 0, true)
	StatsManager.record_match_finished(st, prog, true, Table.GameMode.NINE_BALL, true, 7, 9, 0, false)
	if StatsManager.get_unlocked_count(st) != 14 or int(prog["credits"]) != 1050:
		failures.append("StatsManager full sweep: expected 14/14 achievements and 1,050 CR, got %d/14 and %d CR." % [StatsManager.get_unlocked_count(st), int(prog["credits"])])

	# 7. Re-evaluating must never double-grant CR
	var dup: Array[Dictionary] = StatsManager.evaluate_achievements(st, prog)
	if not dup.is_empty() or int(prog["credits"]) != 1050:
		failures.append("StatsManager idempotency: duplicate achievements or extra CR granted.")


func _test_sandbox_and_2p_local_exclusion(failures: Array[String]) -> void:
	var st: Dictionary = StatsManager.default_stats()
	var prog: Dictionary = ProgressionManager.default_progression()
	var ok_out := BaseRuleset.ShotOutcome.new()

	var u_sb: Array[Dictionary] = StatsManager.record_shot(
		st, prog, false, Table.GameMode.SOLO_CLEAR, 0, false, 0,
		{"pocketed_ids": [1, 2], "bank_shot_ball_ids": [1], "combo_ball_ids": [2], "carom_ball_ids": [], "cue_scratched": false},
		ok_out, 5
	)
	var u_sk: Array[Dictionary] = StatsManager.record_skill_activated(st, prog, false)
	var u_m: Array[Dictionary] = StatsManager.record_match_finished(st, prog, false, Table.GameMode.EIGHT_BALL, true, 8, 15, 0, true)

	if (
		not u_sb.is_empty() or not u_sk.is_empty() or not u_m.is_empty()
		or int(st["shots_taken"]) != 0 or int(st["balls_pocketed"]) != 0
		or int(st["eight_ball_wins"]) != 0 or int(prog["credits"]) != 0
	):
		failures.append("Integrity guard: ineligible (Sandbox/2P Local) events must never mutate stats or grant achievements.")


func _test_live_combo_carom_clean_sweep_and_break_and_run(failures: Array[String]) -> void:
	var table: Table = TableScene.instantiate()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(table)
	table.progression = ProgressionManager.default_progression()
	table.stats = StatsManager.default_stats()

	var emitted_events: Array[Dictionary] = []
	table.achievements_unlocked.connect(func(list: Array[Dictionary]) -> void:
		for item in list:
			emitted_events.append(item)
	)

	# 1. Live 480Hz Combo Shot: Cue -> Ball 1 -> Ball 2 directly into Top-Left pocket (pk 0)
	table.start_mode(Table.GameMode.SOLO_CLEAR, "cosmic_ring")
	var pk0: Vector2 = table.pockets[0]
	var dir_to_pk: Vector2 = (pk0 - Vector2(0.45, 0.45)).normalized()
	var b2 := BallState.new(2, pk0 - dir_to_pk * 0.24)
	var b1 := BallState.new(1, b2.position - dir_to_pk * 0.145)
	var b0 := BallState.new(0, b1.position - dir_to_pk * 0.22)
	var b3 := BallState.new(3, Vector2(0.95, 2.00))
	var combo_balls: Array[BallState] = [b0, b1, b2, b3]
	table.load_balls(combo_balls)
	table.set_aim_angle(dir_to_pk.angle())
	table.execute_strike(5.2)

	for _f in range(360):
		table._physics_process(1.0 / 60.0)
		if not table.is_simulating:
			break

	if int(table.stats["combo_shots"]) < 1 or not StatsManager.is_unlocked(table.stats, "combo_artist"):
		failures.append("Live Combo Shot: expected combo_shots >= 1 and combo_artist unlocked (stats=%s)." % str(table.stats))
	if emitted_events.size() < 2 or int(table.progression["credits"]) < 75:
		failures.append("Live Combo Shot rewards: expected first_pot (+25) & combo_artist (+50) signal + 75 CR, got %d events / %d CR." % [emitted_events.size(), int(table.progression["credits"])])

	# 2. Carom vs Combo classification check (cue contacts 1, then cue contacts 2 -> 2 pockets)
	table._shot_was_break = false
	table._shot_first_contact_id = 1
	table._shot_pocketed_ids.assign([2])
	table._shot_obj_hit_ball_ids = {}
	table._shot_cue_after_first_hit_ids = {2: true}
	var carom_res: Dictionary = table._compute_combo_and_carom_ball_ids()
	if (carom_res["carom_ball_ids"] as Array) != [2] or not (carom_res["combo_ball_ids"] as Array).is_empty():
		failures.append("Carom classification: expected carom_ball_ids=[2] and empty combo_ball_ids, got %s." % str(carom_res))

	# 3. 2P Local mode must stay strictly excluded inside Table
	table.vs_ai = false
	table.start_mode(Table.GameMode.EIGHT_BALL)
	if table._is_stats_eligible():
		failures.append("Table stats eligibility: 2P Local must return _is_stats_eligible() == false.")

	# 4. Break & Run flag starts true in 1P 8-Ball vs AI and stays tracked accurately
	table.vs_ai = true
	table.start_mode(Table.GameMode.EIGHT_BALL)
	if not table.match_break_run_valid or not table._is_stats_eligible():
		failures.append("Break & Run init: expected match_break_run_valid=true in 1P 8-Ball vs AI.")

	tree.root.remove_child(table)
	table.free()


func _test_stats_persistence_and_reset(failures: Array[String]) -> void:
	var st_path: String = "user://test_m10_stats.json"
	var pr_path: String = "user://test_m10_prog.json"
	var sv_path: String = "user://test_m10_save.json"
	GameStateStore.clear_saved_game(st_path)
	GameStateStore.clear_saved_game(pr_path)
	GameStateStore.clear_saved_game(sv_path)

	var dirty := {
		"balls_pocketed": 42,
		"bank_shots": -5, # should clamp to 0
		"best_streak": 7,
		"unlocked_achievements": ["first_pot", "first_pot", "bogus_trophy"],
	}
	if not GameStateStore.save_stats(dirty, st_path):
		failures.append("Stats persistence: save_stats() failed.")
	var loaded: Dictionary = GameStateStore.load_stats(st_path)
	var ach: Array = loaded["unlocked_achievements"] as Array
	if int(loaded["balls_pocketed"]) != 42 or int(loaded["bank_shots"]) != 0 or ach != ["first_pot"]:
		failures.append("Stats sanitize/load: unexpected loaded stats %s." % str(loaded))

	GameStateStore.reset_progression(pr_path, sv_path, st_path)
	var after_reset: Dictionary = GameStateStore.load_stats(st_path)
	if int(after_reset["balls_pocketed"]) != 0 or not (after_reset["unlocked_achievements"] as Array).is_empty():
		failures.append("Reset progression: must wipe stats.json cleanly, got %s." % str(after_reset))

	GameStateStore.clear_saved_game(st_path)
	GameStateStore.clear_saved_game(pr_path)
	GameStateStore.clear_saved_game(sv_path)


func _test_achievement_toast_queue_and_non_blocking(failures: Array[String]) -> void:
	var toast := AchievementToast.new()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(toast)

	if toast.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		failures.append("AchievementToast: mouse_filter must be MOUSE_FILTER_IGNORE.")

	toast.enqueue([
		{"id": "first_pot", "name": "First Blood", "description": "Pocket your first object ball.", "reward_cr": 25, "tier": "bronze"},
		{"id": "combo_artist", "name": "Chain Reaction", "description": "Score a Combo or Carom shot.", "reward_cr": 50, "tier": "bronze"},
	])
	if not toast.is_showing() or toast.get_current_achievement_id() != "first_pot" or toast.get_queue_size() != 1:
		failures.append("AchievementToast queue: expected first_pot showing with 1 queued.")

	# Step past first toast duration (0.22 + 2.60 + 0.35 = 3.17s) -> switches to second toast
	for _i in range(34):
		toast.step(0.1)
	if not toast.is_showing() or toast.get_current_achievement_id() != "combo_artist" or toast.get_queue_size() != 0:
		failures.append("AchievementToast transition: expected combo_artist showing next (got '%s')." % toast.get_current_achievement_id())

	# Step past second toast duration -> cleanly hidden
	for _i in range(34):
		toast.step(0.1)
	if toast.is_showing() or toast.visible:
		failures.append("AchievementToast drain: toast must hide cleanly once queue empties.")

	tree.root.remove_child(toast)
	toast.free()


func _test_ui_stats_panel_and_save_return(failures: Array[String]) -> void:
	var table: Table = TableScene.instantiate()
	var start: StartScreen = StartScreenScene.instantiate()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(table)
	tree.root.add_child(start)
	var hud: HUD = table.get_node("HUDLayer/HUD")

	# 1. StartScreen TROPHIES button & StatsPanel modal
	if start.trophies_button == null or start.stats_panel == null:
		failures.append("StartScreen M10: missing TrophiesButton or StatsPanel.")
	else:
		start.open_stats_panel("achievements")
		if not start.stats_panel.visible or not start.modal_backdrop.visible or start.stats_panel.get_active_tab() != "achievements":
			failures.append("StartScreen M10: open_stats_panel() must reveal StatsPanel & ModalBackdrop.")
		start.stats_panel.set_active_tab("stats")
		if start.stats_panel.get_active_tab() != "stats":
			failures.append("StatsPanel M10: failed switching to CAREER STATS tab.")
		start.stats_panel.close_panel()
		if start.stats_panel.visible or start.modal_backdrop.visible:
			failures.append("StartScreen M10: closing StatsPanel must hide panel & ModalBackdrop.")

	# 2. In-game Settings -> TROPHIES opens StatsPanel and blocks Table physics
	hud.apply_safe_area_insets(Vector2(1080.0, 1920.0), Rect2i())
	hud._on_settings_trophies_requested()
	if hud.stats_panel == null or not hud.stats_panel.visible or not table._is_modal_blocking_game():
		failures.append("HUD M10: Settings TROPHIES must open StatsPanel and pause game behind it.")
	hud.stats_panel.close_panel()

	# 3. SAVE & START SCREEN auto-saves active match with solo_lives_lost & restores cleanly
	var tmp_save: String = "user://test_m10_return_save.json"
	GameStateStore.clear_saved_game(tmp_save)
	table.start_mode(Table.GameMode.SOLO_CLEAR, "hourglass")
	table.match_lives_lost = 1
	var saved_ok: bool = hud.save_and_return_to_start(tmp_save, false)
	if not saved_ok or not GameStateStore.has_saved_game(tmp_save):
		failures.append("HUD SAVE & START SCREEN: expected active match to be auto-saved to disk.")
	var restored_data: Dictionary = GameStateStore.load_game(tmp_save)
	var table2: Table = TableScene.instantiate()
	tree.root.add_child(table2)
	if not table2.restore_saved_game(restored_data) or table2.current_solo_layout_id != "hourglass" or table2.match_lives_lost != 1:
		failures.append("HUD SAVE & START SCREEN restore: expected Hourglass with match_lives_lost=1.")
	GameStateStore.clear_saved_game(tmp_save)
	tree.root.remove_child(table2)
	table2.free()

	tree.root.remove_child(start)
	start.free()
	tree.root.remove_child(table)
	table.free()
