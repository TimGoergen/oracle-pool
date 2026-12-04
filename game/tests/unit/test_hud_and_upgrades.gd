extends RefCounted

const UpgradeDataScript = preload("res://src/data/upgrades/UpgradeData.gd")
const TableScene = preload("res://src/table/Table.tscn")
const HUDScene = preload("res://src/ui/HUD.tscn")
const StartScreenScene = preload("res://src/ui/StartScreen.tscn")


func run() -> Array[String]:
	var failures: Array[String] = []
	_test_upgrade_tier_matrix(failures)
	_test_safe_area_insets(failures)
	_test_control_isolation_and_widget_math(failures)
	_test_sandbox_hot_swap_preserves_table_state(failures)
	_test_relative_drag_aiming(failures)
	_test_header_footer_isolation_and_button_states(failures)
	_test_start_screen_and_save_restore(failures)
	return failures


func _test_upgrade_tier_matrix(failures: Array[String]) -> void:
	var upg := UpgradeDataScript.new()

	upg.oracle_sight_tier = 1
	upg.vibrio_mastery_tier = 1
	upg.strike_power_tier = 1
	upg.vernier_precision_tier = 1
	if not is_equal_approx(upg.get_foresight_length_m(), 2.6) or upg.get_bounce_limit() != 0:
		failures.append("Tier 1 Oracle Sight mismatch.")
	if upg.should_show_post_contact_cue_path() or upg.should_allow_object_bounces():
		failures.append("Tier 1 Oracle Sight should stop cue at first ball and disallow object bounces.")
	if not is_equal_approx(upg.get_object_path_length_m(), 0.28):
		failures.append("Tier 1 Oracle Sight object direction stub should be 0.28m.")
	if not is_equal_approx(upg.get_vibrio_safe_radius(), 0.35):
		failures.append("Tier 1 Vibrio Mastery mismatch.")
	if not is_equal_approx(upg.get_max_strike_power_mps(), 6.5):
		failures.append("Tier 1 Strike Power mismatch.")
	if not is_equal_approx(upg.get_vernier_deg_per_100px(), 0.22):
		failures.append("Tier 1 Vernier Precision mismatch.")

	upg.oracle_sight_tier = 5
	upg.vibrio_mastery_tier = 5
	upg.strike_power_tier = 5
	upg.vernier_precision_tier = 5
	if not is_equal_approx(upg.get_foresight_length_m(), 4.5) or upg.get_bounce_limit() != -1:
		failures.append("Tier 5 Oracle Sight mismatch.")
	if not upg.should_show_post_contact_cue_path() or not upg.should_allow_object_bounces():
		failures.append("Tier 5 Oracle Sight should unlock post-contact cue path and object bounces.")
	if not is_equal_approx(upg.get_vibrio_safe_radius(), 0.92):
		failures.append("Tier 5 Vibrio Mastery mismatch.")
	if not is_equal_approx(upg.get_max_strike_power_mps(), 12.5):
		failures.append("Tier 5 Strike Power mismatch.")
	if not is_equal_approx(upg.get_vernier_deg_per_100px(), 0.05) or not upg.is_precision_snap_enabled():
		failures.append("Tier 5 Vernier Precision mismatch.")


## Milestone 3 Acceptance Test #1:
## Safe-area margins adjust dynamically across 16:9, 19.5:9, 20:9, and explicit OS safe rects.
func _test_safe_area_insets(failures: Array[String]) -> void:
	var hud = HUDScene.instantiate()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(hud)

	# 16:9 (1080x1920)
	hud.apply_safe_area_insets(Vector2(1080, 1920), Rect2i())
	var top_16_9: float = hud.get_top_safe_inset_px()
	var bot_16_9: float = hud.get_bottom_safe_inset_px()

	# 19.5:9 (1080x2340)
	hud.apply_safe_area_insets(Vector2(1080, 2340), Rect2i())
	var top_195_9: float = hud.get_top_safe_inset_px()
	var bot_195_9: float = hud.get_bottom_safe_inset_px()

	# 20:9 (1080x2400) with explicit Pixel-style center camera cutout + gesture safe area
	hud.apply_safe_area_insets(Vector2(1080, 2400), Rect2i(0, 144, 1080, 2148))
	var top_20_9: float = hud.get_top_safe_inset_px()
	var bot_20_9: int = hud.bottom_safe_margin.get_theme_constant("margin_bottom")

	if top_195_9 <= top_16_9 or bot_195_9 <= bot_16_9:
		failures.append(
			"Safe-area test: 19.5:9 insets (%.0f/%.0f) should exceed 16:9 (%.0f/%.0f)." % [
				top_195_9, bot_195_9, top_16_9, bot_16_9
			]
		)

	if int(top_20_9) != 144 or bot_20_9 != 108:
		failures.append(
			"Safe-area test: explicit 20:9 safe_rect expected 144/108, got %.0f/%d." % [top_20_9, bot_20_9]
		)

	if hud.top_safe_margin.get_theme_constant("margin_top") != 0:
		failures.append("Safe-area test: header should extend to y=0 so top vertical space is utilized.")
	if hud.cutout_spacer.custom_minimum_size.x < 160.0:
		failures.append("Safe-area test: center CutoutSpacer must keep camera cutout clear (>= 160px).")

	tree.root.remove_child(hud)
	hud.free()


## Milestone 3 Acceptance Test #2:
## Thumb controls isolate input (MOUSE_FILTER_STOP) while center HUD passes through (MOUSE_FILTER_IGNORE),
## and plunger quadratic curve + cancel zone work deterministically.
func _test_control_isolation_and_widget_math(failures: Array[String]) -> void:
	var hud = HUDScene.instantiate()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(hud)

	if hud.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		failures.append("Control isolation: HUD root must use MOUSE_FILTER_IGNORE for table drag pass-through.")
	if hud.spin_widget.mouse_filter != Control.MOUSE_FILTER_STOP:
		failures.append("Control isolation: SpinWidget must use MOUSE_FILTER_STOP.")
	if hud.vernier_wheel.mouse_filter != Control.MOUSE_FILTER_STOP:
		failures.append("Control isolation: VernierWheel must use MOUSE_FILTER_STOP.")
	if hud.power_plunger.mouse_filter != Control.MOUSE_FILTER_STOP:
		failures.append("Control isolation: PowerPlunger must use MOUSE_FILTER_STOP.")

	# Verify PowerPlunger quadratic curve & cancel state
	hud.power_plunger.set_max_power(10.0)
	hud.power_plunger.is_cancelled = false
	hud.power_plunger.pull_ratio = 0.5
	var half_power: float = hud.power_plunger.get_current_power_mps()
	if not is_equal_approx(half_power, 2.5):
		failures.append("PowerPlunger quadratic curve: expected 2.5 m/s at 0.5 pull (max 10.0), got %.3f" % half_power)

	hud.power_plunger.is_cancelled = true
	if hud.power_plunger.get_current_power_mps() != 0.0:
		failures.append("PowerPlunger cancel: cancelled plunger must return 0.0 m/s.")

	# Verify SpinWidget clamping when safe_radius shrinks
	hud.spin_widget.set_safe_radius(0.90)
	hud.spin_widget.spin_offset = Vector2(0.85, 0.0)
	hud.spin_widget.set_safe_radius(0.50)
	if hud.spin_widget.spin_offset.length() > 0.501:
		failures.append("SpinWidget clamping: spin_offset %.3f exceeded updated safe_radius 0.50." % hud.spin_widget.spin_offset.length())

	tree.root.remove_child(hud)
	hud.free()


## Milestone 3 Acceptance Test #3:
## Sandbox hot-swapping updates active foresight parameters and spin clamping live without resetting table state.
func _test_sandbox_hot_swap_preserves_table_state(failures: Array[String]) -> void:
	var table = TableScene.instantiate()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(table)

	var hud = table.get_node("HUDLayer/HUD")
	# Move cue ball to a custom mid-game position to prove Sandbox hot-swap does NOT reset table state
	var custom_pos := Vector2(0.42, 1.63)
	table.balls[0].position = custom_pos
	var initial_ball_count: int = table.balls.size()

	hud.upgrade_data.set_sandbox_values(4.2, -1, 0.90, 12.0, true)

	if not is_equal_approx(table.foresight_max_distance, 4.2):
		failures.append("Sandbox hot-swap: Table foresight_max_distance did not update to 4.2m.")
	if table.foresight_max_bounces != -1:
		failures.append("Sandbox hot-swap: Table foresight_max_bounces did not update to -1 (Unlimited).")
	if not is_equal_approx(hud.spin_widget.safe_radius, 0.90):
		failures.append("Sandbox hot-swap: SpinWidget safe_radius did not update to 0.90.")
	if not is_equal_approx(hud.power_plunger.max_power_mps, 12.0):
		failures.append("Sandbox hot-swap: PowerPlunger max_power_mps did not update to 12.0.")
	if table.balls.size() != initial_ball_count or table.balls[0].position != custom_pos:
		failures.append("Sandbox hot-swap: Table state was unexpectedly modified or reset.")

	tree.root.remove_child(table)
	table.free()


## Verify hybrid aiming (quick tap snaps to target; hold/drag uses relative drag)
## and PowerPlunger direct-touch + relative drag behavior.
func _test_relative_drag_aiming(failures: Array[String]) -> void:
	var table = TableScene.instantiate()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(table)

	var initial_angle: float = table.aim_angle
	var cue_px: Vector2 = table.meters_to_local(table.balls[0].position)

	# 1. Touch down far to the left of the cue ball — aim must NOT snap on initial press
	var start_pos: Vector2 = cue_px + Vector2(-200.0, 0.0)
	table._begin_table_drag(start_pos)
	if not is_equal_approx(table.aim_angle, initial_angle):
		failures.append("Relative aiming: initial touch-down unexpectedly snapped aim_angle.")

	# 2. Drag 15 degrees clockwise around the cue ball -> damped relative rotation, no snap on release
	var moved_pos: Vector2 = cue_px + Vector2(-200.0, 0.0).rotated(deg_to_rad(15.0))
	table._update_table_drag(moved_pos)
	table._end_table_drag(moved_pos)
	var actual_delta: float = angle_difference(initial_angle, table.aim_angle)
	if actual_delta <= 0.0 or actual_delta >= deg_to_rad(15.0):
		failures.append(
			"Relative aiming: expected positive damped clockwise rotation in (0, 15 deg), got %.2f deg." % rad_to_deg(actual_delta)
		)

	# 3. Quick tap (no drag, < 250ms) to the right of cue ball -> jumps directly to 0 rad
	var tap_pos: Vector2 = cue_px + Vector2(220.0, 0.0)
	table._begin_table_drag(tap_pos)
	table._end_table_drag(tap_pos)
	if absf(angle_difference(table.aim_angle, 0.0)) > 0.01:
		failures.append("Tap-to-aim: quick tap should jump aim_angle toward tapped point (expected 0.0, got %.4f)." % table.aim_angle)

	# 4. PowerPlunger direct-touch jump + relative drag + strict 0/25/50/75/100% haptic detents
	var hud = table.get_node("HUDLayer/HUD")
	var plunger = hud.power_plunger
	plunger.size = Vector2(114.0, 596.0)
	var th: float = plunger._get_track_height()
	plunger.haptic_log.clear()
	plunger._begin_pull(plunger.BAR_TOP_PX + th * 0.12) # non-detent touch -> no haptic
	if not plunger.haptic_log.is_empty():
		failures.append("PowerPlunger haptics: touching at 12%% must not trigger haptic (got %s)." % str(plunger.haptic_log))
	plunger._update_pull(plunger.BAR_TOP_PX + th * 0.20) # still below 25% -> no haptic
	plunger._update_pull(plunger.BAR_TOP_PX + th * 0.26) # crosses 25%
	plunger._update_pull(plunger.BAR_TOP_PX + th * 0.245) # micro-jitter across 25% -> no spam
	plunger._update_pull(plunger.BAR_TOP_PX + th * 0.255) # micro-jitter across 25% -> no spam
	plunger._update_pull(plunger.BAR_TOP_PX + th * 0.50) # reaches 50%
	plunger._update_pull(plunger.BAR_TOP_PX + th * 0.76) # crosses 75%
	plunger._update_pull(plunger.BAR_TOP_PX + th * 1.00) # reaches 100%
	plunger._update_pull(plunger.BAR_TOP_PX + th * 1.05) # held past 100% -> no spam
	plunger._update_pull(plunger.BAR_TOP_PX + th * 0.02) # drags back to 0% cancel
	plunger._update_pull(plunger.BAR_TOP_PX - 10.0) # held above 0% -> no spam
	var expected_haptics: Array[int] = [25, 50, 75, 100, 0]
	if plunger.haptic_log != expected_haptics:
		failures.append("PowerPlunger haptics: expected %s, got %s." % [str(expected_haptics), str(plunger.haptic_log)])
	plunger._release_pull()

	plunger._begin_pull(plunger.BAR_TOP_PX + th * 0.50) # midpoint -> 0.50 immediately
	if absf(plunger.pull_ratio - 0.50) > 0.01:
		failures.append("PowerPlunger direct touch: expected pull_ratio 0.50, got %.3f." % plunger.pull_ratio)
	plunger._update_pull(plunger.BAR_TOP_PX + th * 0.70) # +0.20 relative drag => 0.70
	if absf(plunger.pull_ratio - 0.70) > 0.01:
		failures.append("PowerPlunger relative drag: expected pull_ratio 0.70, got %.3f." % plunger.pull_ratio)

	# 5. Ball-in-Hand: touching cue ball directly drags the ball; touching elsewhere aims normally
	table.is_ball_in_hand = true
	var orig_cue_pos: Vector2 = table.balls[0].position
	var cue_screen: Vector2 = table.meters_to_local(orig_cue_pos)
	# Drag directly on cue ball -> cue ball moves
	table._begin_table_drag(cue_screen)
	table._update_table_drag(cue_screen + Vector2(40.0, -30.0))
	table._end_table_drag(cue_screen + Vector2(40.0, -30.0))
	if table.balls[0].position.distance_to(orig_cue_pos) < 0.05:
		failures.append("Ball-in-Hand: dragging directly on cue ball failed to move it.")
	# Touch far away from cue ball -> aims normally without moving cue ball
	var placed_pos: Vector2 = table.balls[0].position
	var away_pt: Vector2 = table.meters_to_local(placed_pos) + Vector2(220.0, -180.0)
	var pre_aim: float = table.aim_angle
	table._begin_table_drag(away_pt)
	table._end_table_drag(away_pt)
	if table.balls[0].position != placed_pos:
		failures.append("Ball-in-Hand: touching away from cue ball unexpectedly moved the cue ball.")
	if is_equal_approx(table.aim_angle, pre_aim):
		failures.append("Ball-in-Hand: touching away from cue ball should allow aiming.")

	tree.root.remove_child(table)
	table.free()


func _test_header_footer_isolation_and_button_states(failures: Array[String]) -> void:
	var table = TableScene.instantiate()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(table)

	var hud = table.get_node("HUDLayer/HUD")
	hud.apply_safe_area_insets(Vector2(1080, 1920), Rect2i())

	if hud.top_safe_margin.mouse_filter != Control.MOUSE_FILTER_STOP:
		failures.append("Header isolation: TopSafeMargin must use MOUSE_FILTER_STOP.")
	if hud.bottom_safe_margin.mouse_filter != Control.MOUSE_FILTER_STOP:
		failures.append("Footer isolation: BottomSafeMargin must use MOUSE_FILTER_STOP.")

	var pre_aim: float = table.aim_angle
	# Touch in header band (y = 30) and footer band (y = 1880) must NOT change aim_angle
	table._begin_table_drag(Vector2(540.0, 30.0))
	table._update_table_drag(Vector2(700.0, 30.0))
	table._end_table_drag(Vector2(700.0, 30.0))
	if not is_equal_approx(table.aim_angle, pre_aim):
		failures.append("Header isolation: touch inside header band altered aim_angle.")

	table._begin_table_drag(Vector2(540.0, 1880.0))
	table._update_table_drag(Vector2(380.0, 1880.0))
	table._end_table_drag(Vector2(380.0, 1880.0))
	if not is_equal_approx(table.aim_angle, pre_aim):
		failures.append("Footer isolation: touch inside footer band altered aim_angle.")

	# Settings button toggle highlight tracks settings_panel visibility
	if not hud.settings_button.toggle_mode:
		failures.append("Button styling: SettingsButton must have toggle_mode = true.")
	hud._on_settings_button_pressed()
	if not hud.settings_panel.visible or not hud.settings_button.button_pressed:
		failures.append("Button styling: SettingsButton must stay pressed while SettingsPanel is open.")
	hud.settings_panel.close_panel()
	if hud.settings_panel.visible or hud.settings_button.button_pressed:
		failures.append("Button styling: SettingsButton must clear pressed state when SettingsPanel closes.")
	# Single-click restart from SettingsPanel applies mode & player count and closes panel
	hud._on_settings_button_pressed()
	hud.settings_panel._select_mode(Table.GameMode.EIGHT_BALL)
	hud.settings_panel._select_vs_ai(false)
	hud.settings_panel._on_restart_pressed()
	if hud.settings_panel.visible or table.game_mode != Table.GameMode.EIGHT_BALL or table.vs_ai:
		failures.append("SettingsPanel: restart must apply mode/player count and return to board.")
	# Sandbox launch from SettingsPanel closes SettingsPanel and opens SandboxPanel
	hud._on_settings_button_pressed()
	hud.settings_panel._on_sandbox_pressed()
	if hud.settings_panel.visible or not hud.sandbox_panel.visible:
		failures.append("SettingsPanel: Sandbox button must close SettingsPanel and open SandboxPanel.")
	hud.sandbox_panel.close_panel()
	# Volume control updates SoundFX linear volume
	hud._on_settings_volume_changed(0.35, false)
	if not is_equal_approx(table.sound_fx.volume_linear, 0.35):
		failures.append("SettingsPanel: volume change must update table.sound_fx.volume_linear.")
	hud._on_settings_volume_changed(0.35, true)
	if not table.sound_fx.muted:
		failures.append("SettingsPanel: mute must set table.sound_fx.muted to true.")
	hud._on_settings_volume_changed(1.0, false)
	# PowerPlunger handle height tracks two ball diameters (4 * ball_radius_px)
	hud.power_plunger.set_ball_radius_px(32.0)
	if not is_equal_approx(hud.power_plunger.ball_radius_px, 32.0):
		failures.append("PowerPlunger: set_ball_radius_px must update ball_radius_px.")
	# Fine-tune lever leans up/down to adjust aim and springs back to center on release
	var angle_before: float = table.aim_angle
	hud.vernier_wheel._begin_drag(100.0)
	hud.vernier_wheel._step_drag(32.0)
	if hud.vernier_wheel.lever_deflection > -0.9:
		failures.append("Fine lever: dragging up should lean lever negative, got %.2f." % hud.vernier_wheel.lever_deflection)
	hud.vernier_wheel._process(0.25)
	if is_equal_approx(table.aim_angle, angle_before):
		failures.append("Fine lever: holding lever off-center must rotate aim_angle.")
	hud.vernier_wheel._end_drag()
	for _step in range(25):
		hud.vernier_wheel._process(0.05)
	if absf(hud.vernier_wheel.lever_deflection) > 0.01:
		failures.append("Fine lever: releasing lever must return it to center (got %.3f)." % hud.vernier_wheel.lever_deflection)
	# English SpinWidget opens SpinDialog on tap instead of direct drag, and SpinDialog updates spin
	if not hud.spin_widget.dialog_mode:
		failures.append("SpinWidget: footer widget must run in dialog_mode.")
	var touch_open := InputEventMouseButton.new()
	touch_open.button_index = MOUSE_BUTTON_LEFT
	touch_open.pressed = true
	touch_open.position = Vector2(140.0, 60.0)
	hud.spin_widget._gui_input(touch_open)
	if not hud.spin_dialog.visible or hud.spin_widget.spin_offset != Vector2.ZERO:
		failures.append("SpinWidget: tapping footer English control must open SpinDialog without moving spin.")
	hud.spin_dialog._spin_pad.size = Vector2(700.0, 700.0)
	# Relative drag: touch down in bottom-left corner away from target, then drag up-right
	hud.spin_dialog._spin_pad._begin_relative_drag(Vector2(100.0, 560.0))
	if hud.spin_widget.spin_offset != Vector2.ZERO:
		failures.append("SpinDialog: initial touch-down in relative drag mode must not jump spin_offset.")
	hud.spin_dialog._spin_pad._step_relative_drag(Vector2(180.0, 480.0))
	if hud.spin_widget.spin_offset.x <= 0.0 or hud.spin_widget.spin_offset.y <= 0.0 or table.spin_offset != hud.spin_widget.spin_offset:
		failures.append("SpinDialog: relative drag up-right must steer spin_offset positive X/Y and sync Table.")
	hud.spin_dialog.close_dialog()
	if hud.spin_dialog.visible:
		failures.append("SpinDialog: close_dialog must hide the dialog.")
	# After each shot completes, English / spin resets to default (Vector2.ZERO)
	table.shot_completed.emit({})
	if hud.spin_widget.spin_offset != Vector2.ZERO or table.spin_offset != Vector2.ZERO:
		failures.append("Spin reset: spin_offset must reset to Vector2.ZERO after shot_completed.")

	# CueStick mirrors PowerPlunger pull_ratio and returning to zero restores default prediction power
	hud.power_plunger.size = Vector2(114.0, 596.0)
	var track_h: float = hud.power_plunger._get_track_height()
	hud.power_plunger._begin_pull(hud.power_plunger.BAR_TOP_PX + track_h * 0.75) # 0.75 pull
	if absf(table._cue_stick.pull_ratio - 0.75) > 0.02:
		failures.append("CueStick sync: expected pull_ratio ~0.75, got %.3f." % table._cue_stick.pull_ratio)
	hud.power_plunger._update_pull(10.0) # Return to top (zero) -> resets cue stick & prediction power
	if table._cue_stick.pull_ratio != 0.0:
		failures.append("CueStick sync: expected pull_ratio 0.0 after returning plunger to zero.")
	if not is_equal_approx(table.preview_power_mps, Table.DEFAULT_PREVIEW_POWER_MPS):
		failures.append("PowerPlunger zero: expected preview_power_mps %.2f after returning to zero, got %.2f." % [Table.DEFAULT_PREVIEW_POWER_MPS, table.preview_power_mps])

	# Pocketed ball bounce animation scales duration with entry speed
	var ball_node = table._ball_nodes[1]
	ball_node.play_pocket_animation(Vector2(100, 100), Vector2(90, 90), Vector2(-1.0, -1.0), 34.0)
	var slow_dur: float = ball_node._pocket_bounce_dur
	ball_node.play_pocket_animation(Vector2(100, 100), Vector2(90, 90), Vector2(-5.0, -5.0), 34.0)
	var fast_dur: float = ball_node._pocket_bounce_dur
	if fast_dur <= slow_dur:
		failures.append("Pocket animation: fast entry bounce duration (%.2fs) should exceed slow entry (%.2fs)." % [fast_dur, slow_dur])
	# Pocket animation must start continuously at entry_pos_px without jumping to pocket center
	ball_node.play_pocket_animation(Vector2(140, 140), Vector2(90, 90), Vector2(-3.0, -3.0), 34.0)
	ball_node._process(0.001)
	if ball_node.position.distance_to(Vector2(140, 140)) > 6.0:
		failures.append("Pocket animation: ball jumped on entry instead of falling smoothly from entry_pos_px.")

	tree.root.remove_child(table)
	table.free()


func _test_start_screen_and_save_restore(failures: Array[String]) -> void:
	var start = StartScreenScene.instantiate()
	var hud = HUDScene.instantiate()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(start)
	tree.root.add_child(hud)

	if start.background_rect == null or start.background_rect.texture == null:
		failures.append("StartScreen: background_rect must load the start screen background image.")
	if start.bottom_third == null or start.bottom_third.anchor_top < 0.65:
		failures.append("StartScreen: controls must be placed in the bottom third (anchor_top >= 0.65).")
	if start.settings_button == null or hud.settings_button == null or start.settings_button.icon != hud.settings_button.icon:
		failures.append("StartScreen: settings_button must share the exact same icon as the game screen.")

	# Mode dialog open / close
	start.open_mode_dialog()
	if not start.mode_dialog.visible or not start.modal_backdrop.visible:
		failures.append("StartScreen: open_mode_dialog() must reveal ModeDialog and ModalBackdrop.")
	start._select_mode(Table.GameMode.EIGHT_BALL)
	if not start._player_row.visible:
		failures.append("StartScreen: 8-Ball mode must show 1P/2P player count options.")
	start.close_mode_dialog()
	if start.mode_dialog.visible or start.modal_backdrop.visible:
		failures.append("StartScreen: close_mode_dialog() must hide ModeDialog and ModalBackdrop.")

	# Settings dialog in start_screen_mode
	start._on_settings_button_pressed()
	if not start.settings_panel.visible or not start.settings_panel.start_screen_mode:
		failures.append("StartScreen: pressing SettingsButton must open SettingsPanel in start_screen_mode.")
	if start.settings_panel._forfeit_btn.visible:
		failures.append("StartScreen: Forfeit button must stay hidden in start_screen_mode.")
	start.settings_panel.close_panel()
	if start.settings_panel.visible or start.settings_button.button_pressed:
		failures.append("StartScreen: closing SettingsPanel must hide it and untoggle SettingsButton.")

	# Settings dialog in active-game mode: Forfeit button visible + 2-tap confirmation emits forfeit_requested
	if not hud.settings_panel.forfeit_requested.is_connected(hud._on_settings_forfeit_requested):
		failures.append("HUD: settings_panel.forfeit_requested must be wired to _on_settings_forfeit_requested.")
	var sp_test := SettingsPanel.new()
	tree.root.add_child(sp_test)
	var forfeit_count := [0]
	sp_test.forfeit_requested.connect(func() -> void: forfeit_count[0] += 1)
	sp_test.open_panel(Table.GameMode.SOLO_CLEAR, true, 1.0, false)
	if not sp_test._forfeit_btn.visible:
		failures.append("SettingsPanel: Forfeit button must be visible during an active game.")
	if sp_test._forfeit_confirm_box.visible:
		failures.append("SettingsPanel: Forfeit confirmation box must start hidden.")
	sp_test._on_forfeit_clicked()
	if not sp_test._forfeit_confirm_box.visible or forfeit_count[0] != 0:
		failures.append("SettingsPanel: clicking Forfeit must reveal confirmation box before emitting forfeit_requested.")
	sp_test._on_forfeit_confirmed()
	if forfeit_count[0] != 1 or sp_test.visible:
		failures.append("SettingsPanel: confirming Forfeit must emit forfeit_requested and close SettingsPanel.")
	tree.root.remove_child(sp_test)
	sp_test.free()

	# Save & Continue round-trip
	var test_save_path: String = "user://test_start_save.json"
	GameStateStore.clear_saved_game(test_save_path)
	start.refresh_continue_state(test_save_path)
	if not start.continue_button.disabled:
		failures.append("StartScreen: ContinueButton must be disabled when no save exists.")

	var table = TableScene.instantiate()
	tree.root.add_child(table)
	table.vs_ai = false
	table.start_mode(Table.GameMode.NINE_BALL)
	table.balls[0].position = Vector2(0.42, 0.77)
	table.balls[1].is_pocketed = true
	table.balls[1].pocketed_in_id = 2
	if not GameStateStore.save_game(table, 4, test_save_path):
		failures.append("GameStateStore: save_game() should succeed.")

	start.refresh_continue_state(test_save_path)
	if start.continue_button.disabled:
		failures.append("StartScreen: ContinueButton must be enabled when a saved game exists.")

	var table2 = TableScene.instantiate()
	tree.root.add_child(table2)
	var loaded: Dictionary = GameStateStore.load_game(test_save_path)
	if not table2.restore_saved_game(loaded):
		failures.append("Table: restore_saved_game() failed on saved data.")
	if table2.game_mode != Table.GameMode.NINE_BALL or table2.vs_ai != false:
		failures.append("Table: restore_saved_game() did not restore game_mode and vs_ai.")
	if table2.balls[0].position.distance_to(Vector2(0.42, 0.77)) > 0.001 or not table2.balls[1].is_pocketed:
		failures.append("Table: restore_saved_game() did not restore ball positions and pocketed state.")

	# Default aim on new game points directly at the closest object ball
	table2.set_aim_angle(0.4)
	table2.start_mode(Table.GameMode.EIGHT_BALL)
	var cue_b = table2.balls[0]
	var closest_b = table2.balls[1]
	for b in table2.balls:
		if b.id != 0 and cue_b.position.distance_squared_to(b.position) < cue_b.position.distance_squared_to(closest_b.position):
			closest_b = b
	var expected_ang: float = (closest_b.position - cue_b.position).angle()
	if absf(angle_difference(table2.aim_angle, expected_ang)) > 0.001:
		failures.append("Default aim: expected aim_angle %.4f toward closest ball, got %.4f." % [expected_ang, table2.aim_angle])

	GameStateStore.pending_restored_shots = -1
	GameStateStore.clear_saved_game(test_save_path)
	tree.root.remove_child(table2)
	table2.free()
	tree.root.remove_child(table)
	table.free()
	tree.root.remove_child(hud)
	hud.free()
	tree.root.remove_child(start)
	start.free()
