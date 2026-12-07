extends RefCounted

const TableScene = preload("res://src/table/Table.tscn")
const SoundFXScript = preload("res://src/audio/SoundFX.gd")


func run() -> Array[String]:
	var failures: Array[String] = []
	_test_theme_and_cue_catalog(failures)
	_test_cosmetic_progression_and_migration(failures)
	_test_table_vfx_thresholds_and_lifetimes(failures)
	_test_sound_fx_variations_and_ambient(failures)
	_test_shop_style_tab_and_live_equip(failures)
	return failures


func _test_theme_and_cue_catalog(failures: Array[String]) -> void:
	if ThemeCatalog.THEME_IDS.size() != 5:
		failures.append("ThemeCatalog: expected 5 table themes, got %d." % ThemeCatalog.THEME_IDS.size())
	if ThemeCatalog.CUE_IDS.size() != 5:
		failures.append("ThemeCatalog: expected 5 cue styles, got %d." % ThemeCatalog.CUE_IDS.size())

	var required_theme_keys: Array[String] = [
		"id", "name", "description", "cost", "backdrop", "starfield",
		"rail_outer", "rail_mid", "rail_inner", "casting_light", "casting_dark",
		"diamond", "felt", "cushion_top", "cushion_shadow", "cushion_highlight",
		"cue_line", "object_line", "accent",
	]
	for tid in ThemeCatalog.THEME_IDS:
		var th: Dictionary = ThemeCatalog.get_theme(tid)
		for k in required_theme_keys:
			if not th.has(k):
				failures.append("ThemeCatalog: theme '%s' missing key '%s'." % [tid, k])
		# Verify felt luminance isn't pitch-black (keeps black 8-ball clearly silhouetted)
		var felt: Color = th["felt"]
		if felt.get_luminance() < 0.16:
			failures.append("ThemeCatalog: theme '%s' felt luminance %.3f too dark for 8-ball contrast." % [tid, felt.get_luminance()])

	if ThemeCatalog.get_theme_cost("classic_emerald") != 0 or ThemeCatalog.get_theme_cost("neon_deep_space") != 0:
		failures.append("ThemeCatalog: Classic Tournament and Neon Deep Space must be free starters.")
	if ThemeCatalog.get_cue_cost("classic_maple") != 0 or ThemeCatalog.get_cue_cost("neon_oracle") != 0:
		failures.append("ThemeCatalog: Classic Maple and Neon Oracle must be free starter cues.")


func _test_cosmetic_progression_and_migration(failures: Array[String]) -> void:
	# 1. Pre-M11 legacy progression dict cleanly migrates with free starters intact
	var legacy := {
		"version": 1,
		"credits": 500,
		"unlocked_slots": 2,
		"skill_ranks": {"oracle_sight": 1},
		"equipped_skills": ["oracle_sight"],
	}
	var migrated: Dictionary = ProgressionManager.sanitize_progression(legacy)
	if not ProgressionManager.is_theme_unlocked(migrated, "classic_emerald") or not ProgressionManager.is_theme_unlocked(migrated, "neon_deep_space"):
		failures.append("Progression migration: free starter themes missing after sanitizing pre-M11 save.")
	if not ProgressionManager.is_cue_unlocked(migrated, "classic_maple") or not ProgressionManager.is_cue_unlocked(migrated, "neon_oracle"):
		failures.append("Progression migration: free starter cues missing after sanitizing pre-M11 save.")
	if ProgressionManager.get_equipped_theme(migrated) != "classic_emerald" or ProgressionManager.get_equipped_cue(migrated) != "classic_maple":
		failures.append("Progression migration: unexpected default equipped theme/cue.")

	# 2. Equipping a locked theme must fail
	var bad_eq: Dictionary = ProgressionManager.equip_theme(migrated, "midnight_gold")
	if bool(bad_eq.get("ok", false)):
		failures.append("Progression cosmetics: equipping locked theme 'midnight_gold' should fail.")

	# 3. Purchasing Pro Tournament Blue (250 CR) succeeds and auto-equips
	var buy_t: Dictionary = ProgressionManager.purchase_theme(migrated, "tournament_blue", true)
	if not bool(buy_t.get("ok", false)) or int(migrated["credits"]) != 250 or ProgressionManager.get_equipped_theme(migrated) != "tournament_blue":
		failures.append("Progression cosmetics: failed purchasing/auto-equipping tournament_blue (%s)." % str(buy_t))

	# 4. Purchasing Carbon Pro cue (200 CR) succeeds and leaves 50 CR
	var buy_c: Dictionary = ProgressionManager.purchase_cue(migrated, "carbon_pro", true)
	if not bool(buy_c.get("ok", false)) or int(migrated["credits"]) != 50 or ProgressionManager.get_equipped_cue(migrated) != "carbon_pro":
		failures.append("Progression cosmetics: failed purchasing/auto-equipping carbon_pro (%s)." % str(buy_c))

	# 5. Insufficient credits rejects Cyber Violet (650 CR)
	var fail_t: Dictionary = ProgressionManager.purchase_theme(migrated, "cyber_violet", true)
	if bool(fail_t.get("ok", false)) or String(fail_t.get("reason", "")) != "insufficient_credits":
		failures.append("Progression cosmetics: expected insufficient_credits for cyber_violet with 50 CR.")

	# 6. Round-trip persistence + reset restores clean starters
	var prog_path: String = "user://test_m11_progression.json"
	var save_path: String = "user://test_m11_save.json"
	GameStateStore.save_progression(migrated, prog_path)
	var loaded: Dictionary = GameStateStore.load_progression(prog_path)
	if ProgressionManager.get_equipped_theme(loaded) != "tournament_blue" or ProgressionManager.get_equipped_cue(loaded) != "carbon_pro":
		failures.append("Progression cosmetics: saved theme/cue failed to round-trip from JSON.")

	var reset_prog: Dictionary = GameStateStore.reset_progression(prog_path, save_path)
	if ProgressionManager.is_theme_unlocked(reset_prog, "tournament_blue") or ProgressionManager.get_equipped_theme(reset_prog) != "classic_emerald":
		failures.append("Progression cosmetics: reset_progression must restore default free starters only.")
	GameStateStore.clear_saved_game(prog_path)
	GameStateStore.clear_saved_game(save_path)


func _test_table_vfx_thresholds_and_lifetimes(failures: Array[String]) -> void:
	var vfx := TableVFX.new()

	# Soft/medium ball hit (< 3.8 m/s) must NOT emit sparks
	var soft_emitted: bool = vfx.spawn_impact_sparks(Vector2(400.0, 600.0), 2.4)
	if soft_emitted or int(vfx.get_active_counts()["particles"]) != 0:
		failures.append("TableVFX: soft ball hit (2.4 m/s) must not emit sparks.")

	# Hard break/hit (>= 3.8 m/s) must emit flash + sparks
	var hard_emitted: bool = vfx.spawn_impact_sparks(Vector2(400.0, 600.0), 6.2)
	if not hard_emitted or int(vfx.get_active_counts()["particles"]) < 5:
		failures.append("TableVFX: hard hit (6.2 m/s) must emit impact flash + sparks.")

	# Chalk puff, pocket pulse, and clamped callout
	vfx.spawn_chalk_puff(Vector2(540.0, 1200.0), Vector2.UP, Color(0.24, 0.92, 1.0), 0.7)
	vfx.spawn_pocket_pulse(Vector2(200.0, 300.0), 46.0, Color(0.31, 0.94, 0.78))
	vfx.spawn_callout(Vector2(10.0, 10.0), "BANK SHOT!", Color(1.0, 0.86, 0.32), Rect2(200.0, 300.0, 600.0, 1100.0))

	var counts: Dictionary = vfx.get_active_counts()
	if int(counts["pulses"]) != 1 or int(counts["callouts"]) != 1:
		failures.append("TableVFX: expected 1 pulse and 1 callout active, got %s." % str(counts))

	# Stepping past all lifetimes must cleanly drain all pools to zero
	for _i in range(90):
		vfx.step(0.02)
	var after: Dictionary = vfx.get_active_counts()
	if int(after["particles"]) != 0 or int(after["pulses"]) != 0 or int(after["callouts"]) != 0:
		failures.append("TableVFX: expected all active VFX to expire cleanly after 1.8s, got %s." % str(after))
	vfx.free()


func _test_sound_fx_variations_and_ambient(failures: Array[String]) -> void:
	var new_cues: Array[String] = [
		"cue_strike_hard",
		"rail_thud_0",
		"rail_thud_1",
		"jaw_knock",
		"obstacle_hit",
		"pocket_drop_0",
		"pocket_drop_1",
		"ambient_pad",
	]
	for cue in new_cues:
		var wav: AudioStreamWAV = SoundFXScript.get_sample(cue)
		if wav == null or wav.data.size() < 400:
			failures.append("SoundFX M11: sample '%s' missing or too short." % cue)

	var pad: AudioStreamWAV = SoundFXScript.get_sample("ambient_pad")
	if pad != null and pad.loop_mode != AudioStreamWAV.LOOP_FORWARD:
		failures.append("SoundFX M11: ambient_pad must use LOOP_FORWARD for seamless playback.")

	var sfx = SoundFXScript.new()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(sfx)

	if sfx.ambient_enabled:
		failures.append("SoundFX M11: ambient_enabled must default to false.")

	sfx.play_cue_strike(3.0)
	sfx.play_cue_strike(8.5)
	sfx.play_rail_impact(4.0, false, false)
	sfx.play_rail_impact(4.0, false, false)
	sfx.play_rail_impact(4.0, true, false)
	sfx.play_rail_impact(4.0, false, true)
	sfx.play_pocket_drop()
	sfx.play_pocket_drop()

	if sfx.trigger_log.size() != 8:
		failures.append("SoundFX M11: expected 8 logged triggers, got %d." % sfx.trigger_log.size())
	else:
		if String(sfx.trigger_log[0]["cue"]) != "cue_strike" or String(sfx.trigger_log[1]["cue"]) != "cue_strike_hard":
			failures.append("SoundFX M11: hard break strike did not route to cue_strike_hard.")
		if String(sfx.trigger_log[2]["cue"]) == String(sfx.trigger_log[3]["cue"]):
			failures.append("SoundFX M11: consecutive cushion impacts should alternate rail_thud_0/1.")
		if String(sfx.trigger_log[4]["cue"]) != "jaw_knock":
			failures.append("SoundFX M11: pocket-facing rail impact did not route to jaw_knock.")
		if String(sfx.trigger_log[5]["cue"]) != "obstacle_hit":
			failures.append("SoundFX M11: obstacle impact did not route to obstacle_hit.")
		if String(sfx.trigger_log[6]["cue"]) == String(sfx.trigger_log[7]["cue"]):
			failures.append("SoundFX M11: consecutive pocket drops should alternate pocket_drop_0/1.")

	# Audio settings ambient_enabled persistence (default false, round-trips true)
	var cfg_path: String = "user://test_m11_audio_settings.json"
	GameStateStore.clear_saved_game(cfg_path)
	var def_cfg: Dictionary = GameStateStore.load_audio_settings(cfg_path)
	if bool(def_cfg.get("ambient_enabled", true)):
		failures.append("Audio settings M11: ambient_enabled must default to false.")
	GameStateStore.save_audio_settings(0.75, false, cfg_path, true)
	var loaded_cfg: Dictionary = GameStateStore.load_audio_settings(cfg_path)
	if not bool(loaded_cfg.get("ambient_enabled", false)) or not is_equal_approx(float(loaded_cfg["volume_linear"]), 0.75):
		failures.append("Audio settings M11: ambient_enabled failed to round-trip (%s)." % str(loaded_cfg))
	GameStateStore.clear_saved_game(cfg_path)

	tree.root.remove_child(sfx)
	sfx.free()


func _test_shop_style_tab_and_live_equip(failures: Array[String]) -> void:
	var table: Table = TableScene.instantiate()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(table)
	var hud: HUD = table.get_node("HUDLayer/HUD")
	var shop: SkillShopPanel = hud.skill_shop_panel

	# Open mid-rack (allow_loadout_edit = false); STYLE tab must still allow live cosmetic equipping
	var prog: Dictionary = ProgressionManager.default_progression()
	prog["credits"] = 400
	table.sync_progression_update(prog, false)
	hud.apply_safe_area_insets(Vector2(1080.0, 1920.0), Rect2i())

	if hud.modal_backdrop == null or hud.modal_backdrop.visible:
		failures.append("HUD ModalBackdrop: expected hidden ModalBackdrop before opening Shop.")

	shop.open_panel(table.progression, false)
	if hud.modal_backdrop == null or not hud.modal_backdrop.visible or hud.modal_backdrop.mouse_filter != Control.MOUSE_FILTER_STOP:
		failures.append("HUD ModalBackdrop: opening Shop must show a MOUSE_FILTER_STOP backdrop blocking background controls.")
	if not table._is_modal_blocking_game():
		failures.append("Table modal block: expected Table._is_modal_blocking_game() == true while Shop is open.")

	# Verify paused physics behind open Shop dialog
	var cue: BallState = table._get_cue_ball()
	if cue != null:
		var prev_pos: Vector2 = cue.position
		cue.velocity = Vector2(0.0, -4.0)
		table.is_simulating = true
		table._physics_process(BilliardsPhysics.FRAME_DELTA)
		if cue.position.distance_to(prev_pos) > 1e-9:
			failures.append("Table modal block: physics stepped while Shop modal was open.")
		table.is_simulating = false
		cue.velocity = Vector2.ZERO

	# Verify enlarged Shop dialog dimensions on 16:9 and 20:9
	var shop_w_16_9: float = shop.offset_right - shop.offset_left
	var shop_h_16_9: float = shop.offset_bottom - shop.offset_top
	if shop_w_16_9 < 1040.0 or shop_h_16_9 < 1750.0:
		failures.append("Shop sizing 16:9: expected enlarged modal (>=1040x1750), got %.0fx%.0f." % [shop_w_16_9, shop_h_16_9])
	hud.apply_safe_area_insets(Vector2(1080.0, 2400.0), Rect2i())
	var shop_h_20_9: float = shop.offset_bottom - shop.offset_top
	if shop_h_20_9 < 2050.0:
		failures.append("Shop sizing 20:9: expected enlarged modal height >=2050, got %.0f." % shop_h_20_9)

	shop.set_active_tab("style")
	if shop.get_active_tab() != "style":
		failures.append("SkillShopPanel M11: failed switching to 'style' tab.")

	# Verify Style tab touch-drag scrolling works cleanly
	var style_scroll: ScrollContainer = shop.get_style_scroll()
	if style_scroll == null:
		failures.append("SkillShopPanel M11: missing style_scroll container.")
	else:
		# Force synchronous container sizing so VScrollBar bounds populate in headless single-frame test
		shop.position = Vector2(14.0, 40.0)
		shop.size = Vector2(1052.0, 1840.0)
		style_scroll.size = Vector2(1008.0, 1480.0)
		var vbar: VScrollBar = style_scroll.get_v_scroll_bar()
		var content_ctrl: Control = style_scroll.get_child(0) as Control
		var content_h: float = maxf(2400.0, content_ctrl.get_combined_minimum_size().y) if content_ctrl != null else 2400.0
		if vbar != null:
			vbar.max_value = content_h
			vbar.page = style_scroll.size.y
		var g_rect: Rect2 = style_scroll.get_global_rect()
		var start_pt: Vector2 = g_rect.get_center() + Vector2(0.0, 200.0)
		var down_ev := InputEventScreenTouch.new()
		down_ev.index = 0
		down_ev.pressed = true
		down_ev.position = start_pt
		style_scroll._input(down_ev)

		var drag_ev := InputEventScreenDrag.new()
		drag_ev.index = 0
		drag_ev.position = start_pt + Vector2(0.0, -240.0)
		style_scroll._input(drag_ev)

		var up_ev := InputEventScreenTouch.new()
		up_ev.index = 0
		up_ev.pressed = false
		up_ev.position = start_pt + Vector2(0.0, -240.0)
		style_scroll._input(up_ev)

		if style_scroll.scroll_vertical < 100:
			failures.append("SkillShopPanel M11: touch-drag on Style tab failed to scroll (scroll_vertical=%d)." % style_scroll.scroll_vertical)

	# Equip free Neon Deep Space live mid-rack
	shop._on_theme_action_pressed("neon_deep_space")
	if table.active_theme_id != "neon_deep_space":
		failures.append("SkillShopPanel M11: live mid-rack theme equip did not update Table.active_theme_id.")

	# Inline 2-tap purchase of Carbon Pro cue (200 CR) live mid-rack
	shop._on_cue_action_pressed("carbon_pro")
	if shop.get_pending_confirm_key() != "cue:carbon_pro" or table.active_cue_id != "classic_maple":
		failures.append("SkillShopPanel M11: 1st tap on locked cue should arm inline confirm without buying.")
	shop._on_cue_action_pressed("carbon_pro")
	if table.active_cue_id != "carbon_pro" or int(table.progression["credits"]) != 200:
		failures.append("SkillShopPanel M11: 2nd tap on locked cue failed to buy & live-equip carbon_pro.")

	shop.close_panel()
	if hud.modal_backdrop != null and hud.modal_backdrop.visible:
		failures.append("HUD ModalBackdrop: closing Shop must hide ModalBackdrop.")

	tree.root.remove_child(table)
	table.free()
