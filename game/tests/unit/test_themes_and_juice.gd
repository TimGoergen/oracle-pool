extends RefCounted

const TableScene = preload("res://src/table/Table.tscn")
const SoundFXScript = preload("res://src/audio/SoundFX.gd")


func run() -> Array[String]:
	var failures: Array[String] = []
	_test_theme_cue_fx_and_ball_catalogs(failures)
	_test_cosmetic_progression_colors_and_migration(failures)
	_test_table_vfx_thresholds_trails_and_elemental_fx(failures)
	_test_sound_fx_variations_and_ambient(failures)
	_test_shop_style_subtabs_colors_and_live_equip(failures)
	return failures


func _test_theme_cue_fx_and_ball_catalogs(failures: Array[String]) -> void:
	if ThemeCatalog.THEME_IDS.size() != 9:
		failures.append("ThemeCatalog: expected 9 table themes, got %d." % ThemeCatalog.THEME_IDS.size())
	if ThemeCatalog.CUE_IDS.size() != 7:
		failures.append("ThemeCatalog: expected 7 cue styles, got %d." % ThemeCatalog.CUE_IDS.size())
	if ThemeCatalog.FX_IDS.size() != 6:
		failures.append("ThemeCatalog: expected 6 ball FX options, got %d." % ThemeCatalog.FX_IDS.size())
	if ThemeCatalog.BALL_SKIN_IDS.size() != 10:
		failures.append("ThemeCatalog: expected 10 ball skin options, got %d." % ThemeCatalog.BALL_SKIN_IDS.size())

	var required_theme_keys: Array[String] = [
		"id", "name", "description", "cost", "anim_type", "ball_trails", "backdrop", "starfield",
		"rail_outer", "rail_mid", "rail_inner", "casting_light", "casting_dark",
		"diamond", "felt", "cushion_top", "cushion_shadow", "cushion_highlight",
		"cue_line", "object_line", "accent", "default_color", "colors",
	]
	var anim_count: int = 0
	var trail_count: int = 0
	for tid in ThemeCatalog.THEME_IDS:
		var th: Dictionary = ThemeCatalog.get_theme(tid)
		for k in required_theme_keys:
			if not th.has(k):
				failures.append("ThemeCatalog: theme '%s' missing key '%s'." % [tid, k])
		if ThemeCatalog.is_theme_animated(tid):
			anim_count += 1
		if ThemeCatalog.does_theme_have_trails(tid):
			trail_count += 1

		var colors: Array[Dictionary] = ThemeCatalog.get_item_colors(ThemeCatalog.CAT_THEME, tid)
		if colors.size() != 5:
			failures.append("ThemeCatalog: theme '%s' expected 5 color variants, got %d." % [tid, colors.size()])
		elif int(colors[0]["cost"]) != 0:
			failures.append("ThemeCatalog: theme '%s' starter color must be free." % tid)

		# Verify OLED contrast across EVERY color variant of EVERY table theme
		for c_entry in colors:
			var cid: String = String(c_entry["id"])
			var res: Dictionary = ThemeCatalog.get_resolved_theme(tid, cid)
			var felt: Color = res["felt"]
			if felt.get_luminance() < 0.16:
				failures.append("ThemeCatalog: theme '%s' color '%s' felt luminance %.3f too dark for 8-ball contrast." % [tid, cid, felt.get_luminance()])

	if anim_count != 4 or trail_count != 2:
		failures.append("ThemeCatalog: expected 4 animated themes and 2 trail themes, got %d & %d." % [anim_count, trail_count])

	if ThemeCatalog.get_theme_cost("classic_emerald") != 0 or ThemeCatalog.get_theme_cost("neon_deep_space") != 0:
		failures.append("ThemeCatalog: Classic Tournament and Neon Deep Space must be free starters.")
	if ThemeCatalog.get_cue_cost("classic_maple") != 0 or ThemeCatalog.get_cue_cost("neon_oracle") != 0:
		failures.append("ThemeCatalog: Classic Maple and Neon Oracle must be free starter cues.")
	if ThemeCatalog.get_fx_cost("fx_none") != 0:
		failures.append("ThemeCatalog: fx_none must be free.")
	if ThemeCatalog.get_ball_skin_cost("standard_classic") != 0 or ThemeCatalog.get_ball_skin_cost("random_unlocked") != 0:
		failures.append("ThemeCatalog: standard_classic and random_unlocked must be free.")

	# Verify 6 colors per cue & elemental FX, and 5 palettes per unlockable ball skin
	for cid in ThemeCatalog.CUE_IDS:
		var c_cols: Array[Dictionary] = ThemeCatalog.get_item_colors(ThemeCatalog.CAT_CUE, cid)
		if c_cols.size() != 6 or int(c_cols[0]["cost"]) != 0:
			failures.append("ThemeCatalog: cue '%s' expected 6 colors with free starter, got %d." % [cid, c_cols.size()])
	for fid in ThemeCatalog.FX_IDS:
		var f_cols: Array[Dictionary] = ThemeCatalog.get_item_colors(ThemeCatalog.CAT_FX, fid)
		if fid == "fx_none":
			if not f_cols.is_empty():
				failures.append("ThemeCatalog: fx_none should have 0 color variants.")
		elif f_cols.size() != 6 or int(f_cols[0]["cost"]) != 0:
			failures.append("ThemeCatalog: FX '%s' expected 6 colors with free starter, got %d." % [fid, f_cols.size()])
	for bid in ThemeCatalog.BALL_SKIN_IDS:
		var b_cols: Array[Dictionary] = ThemeCatalog.get_item_colors(ThemeCatalog.CAT_BALL, bid)
		if bid == "standard_classic" or bid == "random_unlocked":
			if not b_cols.is_empty():
				failures.append("ThemeCatalog: utility skin '%s' should have 0 color palettes." % bid)
		elif b_cols.size() != 5 or int(b_cols[0]["cost"]) != 0:
			failures.append("ThemeCatalog: ball skin '%s' expected 5 palettes with free starter, got %d." % [bid, b_cols.size()])


func _test_cosmetic_progression_colors_and_migration(failures: Array[String]) -> void:
	# 1. Pre-M11/M12 legacy progression dict cleanly migrates with free starters intact
	var legacy := {
		"version": 1,
		"credits": 2200,
		"unlocked_slots": 2,
		"skill_ranks": {"oracle_sight": 1},
		"equipped_skills": ["oracle_sight"],
	}
	var migrated: Dictionary = ProgressionManager.sanitize_progression(legacy)
	if not ProgressionManager.is_theme_unlocked(migrated, "classic_emerald") or not ProgressionManager.is_theme_unlocked(migrated, "neon_deep_space"):
		failures.append("Progression migration: free starter themes missing after sanitizing legacy save.")
	if not ProgressionManager.is_cue_unlocked(migrated, "classic_maple") or not ProgressionManager.is_cue_unlocked(migrated, "neon_oracle"):
		failures.append("Progression migration: free starter cues missing after sanitizing legacy save.")
	if not ProgressionManager.is_fx_unlocked(migrated, "fx_none") or not ProgressionManager.is_ball_skin_unlocked(migrated, "standard_classic") or not ProgressionManager.is_ball_skin_unlocked(migrated, "random_unlocked"):
		failures.append("Progression migration: free starter FX or Ball Skins missing.")
	if ProgressionManager.get_equipped_theme(migrated) != "classic_emerald" or ProgressionManager.get_equipped_cue(migrated) != "classic_maple":
		failures.append("Progression migration: unexpected default equipped theme/cue.")

	# 2. Equipping locked theme / FX / ball skin or buying color on a locked item must fail
	if bool(ProgressionManager.equip_theme(migrated, "midnight_gold").get("ok", false)):
		failures.append("Progression cosmetics: equipping locked theme 'midnight_gold' should fail.")
	if bool(ProgressionManager.equip_fx(migrated, "fx_electric").get("ok", false)):
		failures.append("Progression cosmetics: equipping locked FX 'fx_electric' should fail.")
	if bool(ProgressionManager.equip_ball_skin(migrated, "neon_circuit").get("ok", false)):
		failures.append("Progression cosmetics: equipping locked ball skin 'neon_circuit' should fail.")
	var locked_col_res: Dictionary = ProgressionManager.purchase_cosmetic_color(migrated, ThemeCatalog.CAT_FX, "fx_electric", "red", true)
	if bool(locked_col_res.get("ok", false)) or String(locked_col_res.get("reason", "")) != "item_locked":
		failures.append("Progression colors: buying color on locked item must fail with item_locked, got %s." % str(locked_col_res))

	# 3. Purchasing Pro Tournament (250 CR), Carbon Pro (200 CR), Electric Arcs (500 CR), Neon Circuit balls (650 CR) -> 600 CR left
	var buy_t: Dictionary = ProgressionManager.purchase_theme(migrated, "tournament_blue", true)
	var buy_c: Dictionary = ProgressionManager.purchase_cue(migrated, "carbon_pro", true)
	var buy_fx: Dictionary = ProgressionManager.purchase_fx(migrated, "fx_electric", true)
	var buy_bs: Dictionary = ProgressionManager.purchase_ball_skin(migrated, "neon_circuit", true)
	if not (bool(buy_t.get("ok", false)) and bool(buy_c.get("ok", false)) and bool(buy_fx.get("ok", false)) and bool(buy_bs.get("ok", false))):
		failures.append("Progression cosmetics: expected all 4 category unlocks to succeed.")
	if int(migrated["credits"]) != 600:
		failures.append("Progression cosmetics: expected 600 CR remaining, got %d." % int(migrated["credits"]))

	# 4. Starter color for fx_electric ('teal') is automatically unlocked; 'red' costs 125 CR
	if not ProgressionManager.is_cosmetic_color_unlocked(migrated, ThemeCatalog.CAT_FX, "fx_electric", "teal"):
		failures.append("Progression colors: starter color 'teal' should be auto-unlocked with fx_electric.")
	if ProgressionManager.is_cosmetic_color_unlocked(migrated, ThemeCatalog.CAT_FX, "fx_electric", "red"):
		failures.append("Progression colors: extra color 'red' must be locked until purchased.")

	var buy_fx_red: Dictionary = ProgressionManager.purchase_cosmetic_color(migrated, ThemeCatalog.CAT_FX, "fx_electric", "red", true)
	var buy_th_col: Dictionary = ProgressionManager.purchase_cosmetic_color(migrated, ThemeCatalog.CAT_THEME, "tournament_blue", "emerald", true)
	var buy_ball_pal: Dictionary = ProgressionManager.purchase_cosmetic_color(migrated, ThemeCatalog.CAT_BALL, "neon_circuit", "royal_fire", true)
	if not (bool(buy_fx_red.get("ok", false)) and bool(buy_th_col.get("ok", false)) and bool(buy_ball_pal.get("ok", false))):
		failures.append("Progression colors: purchasing per-item color unlocks failed.")
	if int(migrated["credits"]) != 275: # 600 - 125 - 100 - 100 = 275
		failures.append("Progression colors: expected 275 CR left after 3 color unlocks, got %d." % int(migrated["credits"]))
	if ProgressionManager.get_equipped_cosmetic_color(migrated, ThemeCatalog.CAT_FX, "fx_electric") != "red":
		failures.append("Progression colors: auto-equip of Electric Red failed.")

	# 5. Insufficient credits rejects Cyber Violet (650 CR)
	var fail_t: Dictionary = ProgressionManager.purchase_theme(migrated, "cyber_violet", true)
	if bool(fail_t.get("ok", false)) or String(fail_t.get("reason", "")) != "insufficient_credits":
		failures.append("Progression cosmetics: expected insufficient_credits for cyber_violet with 275 CR.")

	# 6. Round-trip persistence + reset restores clean starters
	var prog_path: String = "user://test_m12_progression.json"
	var save_path: String = "user://test_m12_save.json"
	GameStateStore.save_progression(migrated, prog_path)
	var loaded: Dictionary = GameStateStore.load_progression(prog_path)
	if (
		ProgressionManager.get_equipped_theme(loaded) != "tournament_blue"
		or ProgressionManager.get_equipped_cue(loaded) != "carbon_pro"
		or ProgressionManager.get_equipped_fx(loaded) != "fx_electric"
		or ProgressionManager.get_equipped_ball_skin(loaded) != "neon_circuit"
		or ProgressionManager.get_equipped_cosmetic_color(loaded, ThemeCatalog.CAT_FX, "fx_electric") != "red"
		or ProgressionManager.get_equipped_cosmetic_color(loaded, ThemeCatalog.CAT_BALL, "neon_circuit") != "royal_fire"
	):
		failures.append("Progression cosmetics: saved M12 items & colors failed to round-trip from JSON.")

	var reset_prog: Dictionary = GameStateStore.reset_progression(prog_path, save_path)
	if (
		ProgressionManager.is_theme_unlocked(reset_prog, "tournament_blue")
		or ProgressionManager.is_fx_unlocked(reset_prog, "fx_electric")
		or ProgressionManager.is_ball_skin_unlocked(reset_prog, "neon_circuit")
		or ProgressionManager.get_equipped_theme(reset_prog) != "classic_emerald"
	):
		failures.append("Progression cosmetics: reset_progression must restore default free starters only.")
	GameStateStore.clear_saved_game(prog_path)
	GameStateStore.clear_saved_game(save_path)


func _test_table_vfx_thresholds_trails_and_elemental_fx(failures: Array[String]) -> void:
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

	# Ball-travel trails
	vfx.record_ball_trail(0, Vector2(400.0, 800.0), 3.2, Color(0.24, 0.94, 1.0), Color(1.0, 0.36, 0.82), "velocity_trails", 18.0)
	vfx.record_ball_trail(0, Vector2(400.0, 780.0), 3.0, Color(0.24, 0.94, 1.0), Color(1.0, 0.36, 0.82), "velocity_trails", 18.0)
	if not vfx.has_active_trails() or int(vfx.get_active_counts()["trails"]) != 2:
		failures.append("TableVFX trails: expected 2 recorded trail points, got %s." % str(vfx.get_active_counts()))

	# Elemental ball-contact ignition & transfer across all 5 types
	for fx_type in ["electric", "flames", "smoke", "vapor", "sparks"]:
		vfx.clear_all()
		vfx.charge_ball(0, Vector2(540.0, 1000.0), 18.0, fx_type, Color(0.2, 0.95, 0.85), Color.WHITE, 1.0)
		var xfer: bool = vfx.transfer_ball_fx(0, 3, Vector2(540.0, 964.0), 18.0, 4.2)
		var charged: Array[int] = vfx.get_charged_ball_ids()
		if not xfer or not charged.has(0) or not charged.has(3):
			failures.append("TableVFX elemental '%s': expected transfer from ball 0 to ball 3, got %s." % [fx_type, str(charged)])
		vfx.update_charged_ball(0, Vector2(540.0, 960.0), 2.5, Vector2.UP, 18.0, false)
		vfx.step(0.05)
		vfx.begin_settle_ball_fx()
		for _s in range(100):
			vfx.step(0.02)
		var after_fx: Dictionary = vfx.get_active_counts()
		if int(after_fx["charged_balls"]) != 0 or int(after_fx["particles"]) != 0:
			failures.append("TableVFX elemental '%s': expected clean drain after settle, got %s." % [fx_type, str(after_fx)])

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


func _test_shop_style_subtabs_colors_and_live_equip(failures: Array[String]) -> void:
	var table: Table = TableScene.instantiate()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(table)
	var hud: HUD = table.get_node("HUDLayer/HUD")
	var shop: SkillShopPanel = hud.skill_shop_panel

	var prog: Dictionary = ProgressionManager.default_progression()
	prog["credits"] = 3500
	table.sync_progression_update(prog, false)
	table.start_mode(Table.GameMode.SOLO_CLEAR, "cosmic_ring")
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

	# Switch to STYLE tab & verify all 4 sub-tabs
	shop.set_active_tab("style")
	if shop.get_active_tab() != "style" or shop.get_style_subtab() != "tables":
		failures.append("SkillShopPanel M12: expected style tab defaulting to 'tables' sub-tab.")
	for st_id in ["cues", "fx", "balls", "tables"]:
		shop.set_style_subtab(st_id)
		if shop.get_style_subtab() != st_id:
			failures.append("SkillShopPanel M12: failed switching to STYLE sub-tab '%s'." % st_id)

	# Verify touch-drag scrolling works cleanly on Style tab
	var style_scroll: ScrollContainer = shop.get_style_scroll()
	if style_scroll == null:
		failures.append("SkillShopPanel M12: missing style_scroll container.")
	else:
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
			failures.append("SkillShopPanel M12: touch-drag on Style tab failed to scroll (scroll_vertical=%d)." % style_scroll.scroll_vertical)

	# 1. Buy & live-equip animated table 'velocity_trails' (950 CR) + color 'red' (150 CR) via 2-tap confirm
	shop._on_theme_action_pressed("velocity_trails")
	shop._on_theme_action_pressed("velocity_trails")
	if table.active_theme_id != "velocity_trails":
		failures.append("SkillShopPanel M12: failed buying & equipping animated table 'velocity_trails'.")
	shop._on_color_swatch_pressed(ThemeCatalog.CAT_THEME, "velocity_trails", "red")
	if shop.get_pending_confirm_key() != "color:theme:velocity_trails:red" or table.active_theme_color_id == "red":
		failures.append("SkillShopPanel M12: 1st tap on locked table color must arm confirm without purchasing.")
	shop._on_color_swatch_pressed(ThemeCatalog.CAT_THEME, "velocity_trails", "red")
	if table.active_theme_color_id != "red":
		failures.append("SkillShopPanel M12: 2nd tap on locked table color failed to unlock & live-equip 'red'.")

	# 2. Buy & live-equip Elemental FX 'fx_electric' (500 CR) + color 'green' (125 CR)
	shop.set_style_subtab("fx")
	shop._on_fx_action_pressed("fx_electric")
	shop._on_fx_action_pressed("fx_electric")
	shop._on_color_swatch_pressed(ThemeCatalog.CAT_FX, "fx_electric", "green")
	shop._on_color_swatch_pressed(ThemeCatalog.CAT_FX, "fx_electric", "green")
	if table.active_fx_id != "fx_electric" or table.active_fx_color_id != "green":
		failures.append("SkillShopPanel M12: failed buying & live-equipping Electric Green FX.")

	# 3. Buy & live-equip Solo Ball Skin 'neon_circuit' (650 CR) mid-rack -> Solo balls update immediately!
	shop.set_style_subtab("balls")
	shop._on_ball_skin_action_pressed("neon_circuit")
	shop._on_ball_skin_action_pressed("neon_circuit")
	if bool(table.current_solo_ball_visuals.get("is_standard", true)) or String(table.current_solo_ball_visuals.get("skin_id", "")) != "neon_circuit":
		failures.append("SkillShopPanel M12: live mid-rack Ball Skin equip did not update Solo balls to neon_circuit.")

	shop.close_panel()
	if hud.modal_backdrop != null and hud.modal_backdrop.visible:
		failures.append("HUD ModalBackdrop: closing Shop must hide ModalBackdrop.")

	# 4. Live physics strike test: Electric Green ignites cue ball (0) & transfers to ball 1 on collision + records trails!
	var b0 := BallState.new(0, Vector2(0.60, 1.40))
	var b1 := BallState.new(1, Vector2(0.60, 1.10))
	var test_balls: Array[BallState] = [b0, b1]
	table.load_balls(test_balls)
	table.set_aim_angle(-PI * 0.5)
	table.execute_strike(5.0)
	var vfx_node: TableVFX = table.get_node("TableVFX")
	if not vfx_node.get_charged_ball_ids().has(0):
		failures.append("Live Elemental FX: strike with equipped fx_electric must ignite cue ball (0).")

	var transferred_to_b1: bool = false
	var saw_trails: bool = false
	for _f in range(180):
		table._physics_process(1.0 / 60.0)
		if vfx_node.get_charged_ball_ids().has(1):
			transferred_to_b1 = true
		if vfx_node.has_active_trails():
			saw_trails = true
		if transferred_to_b1 and saw_trails:
			break
	if not transferred_to_b1:
		failures.append("Live Elemental FX: colliding cue ball failed to transfer Electric FX onto object ball 1.")
	if not saw_trails:
		failures.append("Live Animated Table Trails: Synth Velocity table failed to record ball-travel trails during strike.")

	tree.root.remove_child(table)
	table.free()
