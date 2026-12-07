class_name HUD
extends Control

## Portrait 1080x1920 Tactile HUD controller (Section 2).
## Manages Safe-Area Insets, Top HUD (Mode/Shots/Rack Status/Sandbox button),
## Bottom Thumb Controls (SpinWidget, VernierWheel, PowerPlunger), and live
## UpgradeData hot-swapping without resetting Table state.

const DEFAULT_UPGRADE_TREE := preload("res://src/data/upgrades/UpgradeTree.tres")
const START_SCREEN_SCENE_PATH: String = "res://src/ui/StartScreen.tscn"
const DEFAULT_TOP_SAFE_INSET_PX: float = 132.0
const DEFAULT_BOTTOM_SAFE_INSET_PX: float = 96.0
const TOP_HEADER_BASE_HEIGHT_PX: float = 228.0
const BOTTOM_PANEL_CONTENT_HEIGHT_PX: float = 284.0
const PLUNGER_WIDTH_PX: float = 114.0
const PLUNGER_RIGHT_MARGIN_PX: float = 12.0
const RIGHT_LANE_GAP_PX: float = 40.0
const SKILL_BAR_HEIGHT_RATIO: float = 0.35

@export var upgrade_data: UpgradeData

var _table: Table = null
var _shots_taken: int = 0
var _top_safe_inset_px: float = 0.0
var _bottom_safe_inset_px: float = 0.0
var _last_receipt: Dictionary = {}

@onready var top_safe_margin: MarginContainer = $TopSafeMargin
@onready var bottom_safe_margin: MarginContainer = $BottomSafeMargin
@onready var top_vbox: VBoxContainer = $TopSafeMargin/TopPanel/TopVBox
@onready var cutout_spacer: Control = $TopSafeMargin/TopPanel/TopVBox/HeaderRow/CutoutSpacer
@onready var mode_label: Label = $TopSafeMargin/TopPanel/TopVBox/ModeLabel
@onready var shot_label: Label = $TopSafeMargin/TopPanel/TopVBox/HeaderRow/ShotLabel
@onready var credit_label: Label = $TopSafeMargin/TopPanel/TopVBox/HeaderRow/CreditLabel

@onready var spin_widget: SpinWidget = $BottomSafeMargin/BottomPanel/ThumbRow/SpinWidget
@onready var vernier_wheel: VernierWheel = $BottomSafeMargin/BottomPanel/ThumbRow/VernierWheel
@onready var settings_button: Button = $BottomSafeMargin/BottomPanel/ThumbRow/SettingsButton
@onready var skill_bar: SkillBar = $SkillBar
@onready var power_plunger: PowerPlunger = $PowerPlunger
@onready var modal_backdrop: ColorRect = get_node_or_null("ModalBackdrop")
@onready var sandbox_panel: SandboxPanel = $SandboxPanel
@onready var settings_panel: SettingsPanel = $SettingsPanel
@onready var spin_dialog: SpinDialog = $SpinDialog
@onready var skill_shop_panel: SkillShopPanel = $SkillShopPanel
@onready var stats_panel: StatsPanel = get_node_or_null("StatsPanel")
@onready var achievement_toast: AchievementToast = get_node_or_null("AchievementToast")
@onready var result_banner: PanelContainer = $ResultBanner
@onready var result_title: Label = $ResultBanner/ResultVBox/ResultTitle
@onready var reward_breakdown_box: VBoxContainer = $ResultBanner/ResultVBox/RewardBreakdownBox
@onready var result_skills_button: Button = $ResultBanner/ResultVBox/ResultButtonRow/ResultSkillsButton
@onready var result_action_button: Button = $ResultBanner/ResultVBox/ResultButtonRow/ResultActionButton
@onready var result_start_screen_button: Button = $ResultBanner/ResultVBox/ResultStartScreenButton


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	if upgrade_data == null:
		upgrade_data = DEFAULT_UPGRADE_TREE.duplicate()

	_wire_controls()
	_style_settings_button()
	sandbox_panel.bind_upgrade_data(upgrade_data)
	upgrade_data.changed.connect(_apply_upgrade_data)
	_apply_upgrade_data()

	if get_viewport() != null:
		get_viewport().size_changed.connect(_on_viewport_size_changed)
		_on_viewport_size_changed()


func bind_table(table: Table) -> void:
	_table = table
	if _table == null:
		return

	if not _table.shot_started.is_connected(_on_table_shot_started):
		_table.shot_started.connect(_on_table_shot_started)
	if not _table.shot_completed.is_connected(_on_table_shot_completed):
		_table.shot_completed.connect(_on_table_shot_completed)
	if not _table.ball_pocketed.is_connected(_on_table_ball_pocketed):
		_table.ball_pocketed.connect(_on_table_ball_pocketed)
	if not _table.rules_updated.is_connected(_on_table_rules_updated):
		_table.rules_updated.connect(_on_table_rules_updated)
	if not _table.skills_state_changed.is_connected(_on_table_skills_state_changed):
		_table.skills_state_changed.connect(_on_table_skills_state_changed)
	if not _table.skill_feedback_message.is_connected(_on_table_skill_feedback_message):
		_table.skill_feedback_message.connect(_on_table_skill_feedback_message)
	if not _table.match_rewards_finalized.is_connected(_on_match_rewards_finalized):
		_table.match_rewards_finalized.connect(_on_match_rewards_finalized)
	if not _table.achievements_unlocked.is_connected(_on_table_achievements_unlocked):
		_table.achievements_unlocked.connect(_on_table_achievements_unlocked)

	if GameStateStore.pending_restored_shots >= 0:
		_shots_taken = GameStateStore.pending_restored_shots
		GameStateStore.pending_restored_shots = -1

	_apply_upgrade_data()
	_refresh_skill_bar()
	_refresh_credit_label()
	_sync_mode_buttons()
	_refresh_shot_label()
	_on_viewport_size_changed()


func get_shots_taken() -> int:
	return _shots_taken


func get_top_safe_inset_px() -> float:
	return _top_safe_inset_px


func get_bottom_safe_inset_px() -> float:
	return _bottom_safe_inset_px


## Computes and applies safe-area top and bottom margins across varying device aspect ratios
## (e.g. 16:9, 19.5:9, 20:9). Uses DisplayServer safe_rect when available and falls back to
## aspect-ratio-aware defaults so notch/gesture areas are always protected.
func apply_safe_area_insets(viewport_size: Vector2, safe_rect: Rect2i = Rect2i()) -> void:
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return

	var top_px: float = 0.0
	var bottom_px: float = 0.0

	if safe_rect.size.x > 0 and safe_rect.size.y > 0:
		top_px = maxf(0.0, float(safe_rect.position.y))
		bottom_px = maxf(0.0, viewport_size.y - float(safe_rect.position.y + safe_rect.size.y))
	else:
		# Aspect-ratio fallback when OS reports full screen (e.g. desktop / headless preview)
		var aspect: float = viewport_size.y / viewport_size.x
		if aspect >= 2.15:
			# 19.5:9 / 20:9 modern notched mobile displays
			top_px = DEFAULT_TOP_SAFE_INSET_PX
			bottom_px = DEFAULT_BOTTOM_SAFE_INSET_PX
		elif aspect >= 1.95:
			top_px = DEFAULT_TOP_SAFE_INSET_PX * 0.65
			bottom_px = DEFAULT_BOTTOM_SAFE_INSET_PX * 0.65
		else:
			# Standard 16:9 displays
			top_px = 16.0
			bottom_px = 16.0

	_top_safe_inset_px = top_px
	_bottom_safe_inset_px = bottom_px

	# Header fills from y=0 down below the cutout; HeaderRow starts comfortably below the rounded
	# top screen edge while flanking CutoutSpacer, and ModeLabel sits cleanly below top_px.
	var header_sep: int = maxi(10, int(roundf(top_px)) - 96)
	var top_panel_h: float = TOP_HEADER_BASE_HEIGHT_PX + float(header_sep - 10)
	if top_vbox != null:
		top_vbox.add_theme_constant_override("separation", header_sep)
	if top_safe_margin != null:
		top_safe_margin.add_theme_constant_override("margin_top", 0)
		top_safe_margin.offset_bottom = top_panel_h
	if bottom_safe_margin != null:
		bottom_safe_margin.add_theme_constant_override("margin_bottom", int(roundf(bottom_px)))
		bottom_safe_margin.offset_top = -(bottom_px + BOTTOM_PANEL_CONTENT_HEIGHT_PX)

	# Compute exact playfield area between Top HUD and Bottom HUD, reserving right-side lane
	# aligned strictly to the table's outer top/bottom edges (35% SkillBar, 65% PowerPlunger).
	var playfield_top: float = top_panel_h + 10.0
	var playfield_bottom: float = viewport_size.y - (bottom_px + BOTTOM_PANEL_CONTENT_HEIGHT_PX) - 12.0
	var playfield_h: float = maxf(240.0, playfield_bottom - playfield_top)
	var right_lane_x: float = viewport_size.x - PLUNGER_WIDTH_PX - PLUNGER_RIGHT_MARGIN_PX

	var lane_top: float = playfield_top
	var lane_bottom: float = playfield_bottom

	if _table != null:
		var table_left: float = 12.0
		var table_right: float = viewport_size.x - PLUNGER_WIDTH_PX - PLUNGER_RIGHT_MARGIN_PX - 12.0
		var table_rect := Rect2(
			Vector2(table_left, playfield_top),
			Vector2(maxf(200.0, table_right - table_left), playfield_h)
		)
		_table.update_playfield_layout(table_rect)
		var table_outer: Rect2 = _table.get_table_outer_rect()
		if table_outer.size.y > 100.0:
			lane_top = table_outer.position.y
			lane_bottom = table_outer.end.y
		if power_plunger != null:
			power_plunger.set_ball_radius_px(_table.get_ball_radius_px())

	var usable_lane_h: float = maxf(220.0, (lane_bottom - lane_top) - RIGHT_LANE_GAP_PX)
	var skill_bar_h: float = usable_lane_h * SKILL_BAR_HEIGHT_RATIO
	var plunger_h: float = usable_lane_h - skill_bar_h

	if skill_bar != null:
		skill_bar.position = Vector2(right_lane_x, lane_top)
		skill_bar.size = Vector2(PLUNGER_WIDTH_PX, skill_bar_h)
		skill_bar.queue_redraw()

	if power_plunger != null:
		var plunger_y: float = lane_top + skill_bar_h + RIGHT_LANE_GAP_PX
		power_plunger.position = Vector2(right_lane_x, plunger_y)
		power_plunger.size = Vector2(PLUNGER_WIDTH_PX, plunger_h)
		power_plunger.queue_redraw()

	if spin_dialog != null:
		var dialog_w: float = viewport_size.x * 0.85
		var half_w: float = dialog_w * 0.5
		var pad_px: float = minf(dialog_w - 96.0, playfield_h * 0.72)
		spin_dialog.set_pad_size(pad_px)
		var half_h: float = (pad_px + 340.0) * 0.5
		spin_dialog.offset_left = -half_w
		spin_dialog.offset_right = half_w
		spin_dialog.offset_top = -half_h
		spin_dialog.offset_bottom = half_h

	var top_y: float = maxf(top_px + 18.0, 24.0)
	var bottom_y: float = viewport_size.y - maxf(bottom_px + 18.0, 24.0)
	var modal_w: float = minf(1052.0, viewport_size.x - 28.0)
	var modal_h: float = maxf(760.0, bottom_y - top_y)
	var center_y_offset: float = (top_y + bottom_y) * 0.5 - viewport_size.y * 0.5

	if skill_shop_panel != null:
		skill_shop_panel.offset_left = -modal_w * 0.5
		skill_shop_panel.offset_right = modal_w * 0.5
		skill_shop_panel.offset_top = center_y_offset - modal_h * 0.5
		skill_shop_panel.offset_bottom = center_y_offset + modal_h * 0.5

	if stats_panel != null:
		stats_panel.offset_left = -modal_w * 0.5
		stats_panel.offset_right = modal_w * 0.5
		stats_panel.offset_top = center_y_offset - modal_h * 0.5
		stats_panel.offset_bottom = center_y_offset + modal_h * 0.5

	if achievement_toast != null:
		achievement_toast.set_anchor_top(top_panel_h + 12.0)


func _on_viewport_size_changed() -> void:
	if get_viewport() == null:
		return
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	var safe_rect: Rect2i = Rect2i()
	if DisplayServer.get_name() != "headless":
		var raw_safe: Rect2i = DisplayServer.get_display_safe_area()
		var win_size: Vector2i = DisplayServer.window_get_size()
		if raw_safe.size.x > 0 and win_size.y > 0 and raw_safe.size != win_size:
			var scale_y: float = vp_size.y / float(win_size.y)
			safe_rect = Rect2i(
				int(roundf(float(raw_safe.position.x) * scale_y)),
				int(roundf(float(raw_safe.position.y) * scale_y)),
				int(roundf(float(raw_safe.size.x) * scale_y)),
				int(roundf(float(raw_safe.size.y) * scale_y))
			)
	apply_safe_area_insets(vp_size, safe_rect)


func _wire_controls() -> void:
	spin_widget.dialog_mode = true
	spin_widget.spin_changed.connect(_on_spin_changed)
	spin_widget.open_requested.connect(_on_spin_dialog_open_requested)
	spin_dialog.spin_changed.connect(_on_spin_dialog_spin_changed)
	vernier_wheel.fine_aim_delta.connect(_on_fine_aim_delta)
	power_plunger.power_preview_changed.connect(_on_power_preview_changed)
	power_plunger.strike_released.connect(_on_strike_released)
	power_plunger.strike_cancelled.connect(_on_strike_cancelled)
	settings_button.pressed.connect(_on_settings_button_pressed)
	settings_panel.closed.connect(_on_settings_panel_closed)
	settings_panel.skills_requested.connect(_on_settings_skills_requested)
	settings_panel.trophies_requested.connect(_on_settings_trophies_requested)
	settings_panel.sandbox_requested.connect(_on_settings_sandbox_requested)
	settings_panel.restart_requested.connect(_on_settings_restart_requested)
	settings_panel.return_to_start_requested.connect(_on_settings_return_to_start_requested)
	settings_panel.forfeit_requested.connect(_on_settings_forfeit_requested)
	settings_panel.volume_changed.connect(_on_settings_volume_changed)
	settings_panel.ambient_toggled.connect(_on_settings_ambient_toggled)
	sandbox_panel.fill_charge_requested.connect(_on_sandbox_fill_charge_requested)
	sandbox_panel.grant_credits_requested.connect(_on_sandbox_grant_credits_requested)
	if skill_bar != null:
		skill_bar.skill_activated.connect(_on_skill_bar_activated)
	if skill_shop_panel != null:
		skill_shop_panel.progression_changed.connect(_on_skill_shop_progression_changed)
	if result_skills_button != null:
		result_skills_button.pressed.connect(_on_result_skills_pressed)
	result_action_button.pressed.connect(_on_result_action_pressed)
	if result_start_screen_button != null:
		result_start_screen_button.pressed.connect(_on_result_start_screen_pressed)
	for modal_node in [sandbox_panel, settings_panel, spin_dialog, result_banner, skill_shop_panel, stats_panel]:
		if modal_node != null:
			(modal_node as Control).visibility_changed.connect(_sync_modal_backdrop)
	_sync_modal_backdrop()


func is_any_modal_open() -> bool:
	return (
		(sandbox_panel != null and sandbox_panel.visible)
		or (settings_panel != null and settings_panel.visible)
		or (spin_dialog != null and spin_dialog.visible)
		or (result_banner != null and result_banner.visible)
		or (skill_shop_panel != null and skill_shop_panel.visible)
		or (stats_panel != null and stats_panel.visible)
	)


func _sync_modal_backdrop() -> void:
	if modal_backdrop != null:
		modal_backdrop.visible = is_any_modal_open()


func _apply_upgrade_data() -> void:
	if upgrade_data == null:
		return

	if upgrade_data.sandbox_override_enabled and _table != null:
		_table.mark_sandbox_tainted()

	var safe_radius: float = upgrade_data.get_vibrio_safe_radius()
	var max_power: float = upgrade_data.get_max_strike_power_mps()
	var foresight_len: float = upgrade_data.get_foresight_length_m()
	var bounce_lim: int = upgrade_data.get_bounce_limit()
	var show_obj: bool = upgrade_data.should_show_object_path()
	var show_post_cue: bool = upgrade_data.should_show_post_contact_cue_path()
	var obj_len: float = upgrade_data.get_object_path_length_m()
	var allow_obj_bounces: bool = upgrade_data.should_allow_object_bounces()
	var power_boosted: bool = false

	# Layer active 1-shot skills from the current match session on top of baseline
	if _table != null and _table.progression_session != null:
		var sess: ProgressionManager.MatchSession = _table.progression_session
		var sight_rk: int = sess.get_active_skill_rank("oracle_sight")
		if sight_rk >= 1:
			var sp: Dictionary = SkillCatalog.get_oracle_sight_params(sight_rk)
			foresight_len = maxf(foresight_len, float(sp["length_m"]))
			var sk_bounces: int = int(sp["bounces"])
			if sk_bounces < 0 or (bounce_lim >= 0 and sk_bounces > bounce_lim):
				bounce_lim = sk_bounces
			show_post_cue = show_post_cue or bool(sp["post_cue"])
			obj_len = maxf(obj_len, float(sp["obj_length_m"]))
			allow_obj_bounces = allow_obj_bounces or bool(sp["obj_bounces"])
			show_obj = true

		var spin_rk: int = sess.get_active_skill_rank("vibrio_overdrive")
		if spin_rk >= 1:
			safe_radius = maxf(safe_radius, SkillCatalog.get_vibrio_safe_radius(spin_rk))

		var pow_rk: int = sess.get_active_skill_rank("power_surge")
		if pow_rk >= 1:
			max_power = maxf(max_power, SkillCatalog.get_power_surge_mps(pow_rk))
			power_boosted = true

	if spin_widget != null:
		spin_widget.set_safe_radius(safe_radius)
	if spin_dialog != null:
		spin_dialog.set_safe_radius(safe_radius)
	if vernier_wheel != null:
		vernier_wheel.set_deg_per_100px(upgrade_data.get_vernier_deg_per_100px())
	if power_plunger != null:
		power_plunger.set_max_power(max_power)
		power_plunger.set_power_boost_active(power_boosted)

	if _table != null:
		_table.set_foresight_params(
			foresight_len,
			bounce_lim,
			show_obj,
			show_post_cue,
			obj_len,
			allow_obj_bounces
		)
	_refresh_credit_label()


func _format_turn_context() -> String:
	if _table == null or _table.ruleset == null:
		return "PLAYER 1'S TURN"

	var r: BaseRuleset = _table.ruleset
	if r is SoloClearRules:
		var sr: SoloClearRules = r as SoloClearRules
		var lname: String = sr.get_mode_name().to_upper()
		if sr.turn_state == BaseRuleset.TurnState.BREAK:
			return "%s — BREAK (%d BALLS)" % [lname, sr.balls_remaining]
		return "%s — %d BALL%s LEFT" % [lname, sr.balls_remaining, "" if sr.balls_remaining == 1 else "S"]

	var player_name: String = "PLAYER 1" if r.current_player == 0 else ("AI" if _table.vs_ai else "PLAYER 2")
	if r is EightBallRules:
		var er: EightBallRules = r as EightBallRules
		if er.turn_state == BaseRuleset.TurnState.BREAK:
			return "%s'S TURN — BREAK" % player_name
		var grp: int = er.get_player_group()
		var grp_str: String = "OPEN TABLE"
		if grp == EightBallRules.Group.SOLIDS:
			grp_str = "SOLIDS (1-7)"
		elif grp == EightBallRules.Group.STRIPES:
			grp_str = "STRIPES (9-15)"
		return "%s'S TURN — %s" % [player_name, grp_str]

	if r is NineBallRules:
		var nr: NineBallRules = r as NineBallRules
		var lowest: int = nr.get_lowest_ball_id(_table.balls)
		if lowest > 0:
			return "%s'S TURN — TARGET: %d-BALL" % [player_name, lowest]

	return "%s'S TURN" % player_name


func _on_spin_changed(offset: Vector2) -> void:
	if _table != null:
		_table.set_spin_offset(offset)


func _on_fine_aim_delta(delta_rad: float) -> void:
	if _table != null:
		_table.adjust_aim_angle(delta_rad)


func _on_power_preview_changed(power_mps: float) -> void:
	if _table != null:
		_table.set_preview_power(power_mps)
		_table.set_cue_pull_ratio(power_plunger.pull_ratio)


func _on_strike_released(power_mps: float) -> void:
	if _table != null:
		_table.execute_strike(power_mps)


func _on_strike_cancelled() -> void:
	if _table != null:
		_table.set_cue_pull_ratio(0.0)
		_table.reset_preview_power()


func _on_table_shot_started(_strike_vec: Vector2, _spin: Vector2) -> void:
	_shots_taken += 1
	_refresh_shot_label()


func _on_table_shot_completed(_summary: Dictionary) -> void:
	if spin_widget != null:
		spin_widget.reset_spin()


func _on_table_ball_pocketed(_ball_id: int, _pocket_id: int) -> void:
	pass


func _on_table_rules_updated(outcome: BaseRuleset.ShotOutcome) -> void:
	if outcome != null and outcome.message != "":
		mode_label.text = outcome.message
	else:
		mode_label.text = _format_turn_context()
	_refresh_shot_label()

	if outcome != null and outcome.match_over:
		result_title.text = outcome.message
		if _table != null and _table.game_mode == Table.GameMode.SOLO_CLEAR and outcome.winner != BaseRuleset.PlayerId.PLAYER_1:
			result_action_button.text = "RETRY RACK"
		else:
			result_action_button.text = "NEW RACK"
		_populate_reward_breakdown(_last_receipt)
		_refresh_result_skills_button()
		result_banner.visible = true
	_refresh_skill_bar()
	_refresh_credit_label()


func _on_result_action_pressed() -> void:
	result_banner.visible = false
	_last_receipt = {}
	if skill_shop_panel != null:
		skill_shop_panel.close_panel()
	if _table == null:
		return
	_shots_taken = 0
	spin_widget.reset_spin()
	if _table.game_mode == Table.GameMode.SOLO_CLEAR:
		var failed_solo: bool = (
			_table.ruleset != null
			and _table.ruleset.winner != BaseRuleset.PlayerId.PLAYER_1
		)
		if failed_solo:
			# Replay the exact rack/setup and ball color/style theme that was just failed
			_table.start_mode(Table.GameMode.SOLO_CLEAR, _table.current_solo_layout_id, true)
		else:
			# Fresh random rack or symmetrical setup with fresh ball style variety
			_table.start_mode(Table.GameMode.SOLO_CLEAR, "", false)
	else:
		_table.start_mode(_table.game_mode)
	_sync_mode_buttons()
	_refresh_shot_label()
	_refresh_skill_bar()
	_refresh_credit_label()


func _on_table_skills_state_changed() -> void:
	_apply_upgrade_data()
	_refresh_skill_bar()
	_refresh_credit_label()
	_refresh_shot_label()


func _on_table_skill_feedback_message(msg: String) -> void:
	if mode_label != null and msg != "":
		mode_label.text = msg
	_refresh_shot_label()


func _on_match_rewards_finalized(receipt: Dictionary) -> void:
	_last_receipt = receipt
	_refresh_credit_label()


func _on_table_achievements_unlocked(achievements: Array[Dictionary]) -> void:
	if achievement_toast != null and not achievements.is_empty():
		achievement_toast.enqueue(achievements)
	_refresh_credit_label()
	_refresh_result_skills_button()


func _on_skill_bar_activated(skill_id: String) -> void:
	if _table != null:
		_table.activate_skill(skill_id)


func _on_sandbox_fill_charge_requested() -> void:
	if _table != null:
		_table.fill_charge_for_sandbox()
		sandbox_panel.set_status_feedback("Oracle Charge filled to 150/150!")


func _on_sandbox_grant_credits_requested(amount: int) -> void:
	if _table != null:
		var new_bal: int = _table.grant_credits_for_sandbox(amount)
		sandbox_panel.set_status_feedback("Granted +%d CR · Balance: ✦ %d CR" % [amount, new_bal])


func _on_settings_skills_requested() -> void:
	if skill_shop_panel == null or _table == null:
		return
	sandbox_panel.close_panel()
	spin_dialog.close_dialog()
	if stats_panel != null:
		stats_panel.close_panel()
	var match_over: bool = _table.ruleset != null and _table.ruleset.turn_state == BaseRuleset.TurnState.MATCH_OVER
	skill_shop_panel.open_panel(_table.progression, match_over)


func _on_settings_trophies_requested() -> void:
	if stats_panel == null or _table == null:
		return
	sandbox_panel.close_panel()
	spin_dialog.close_dialog()
	if skill_shop_panel != null:
		skill_shop_panel.close_panel()
	stats_panel.open_panel(_table.stats)


func _on_result_skills_pressed() -> void:
	if skill_shop_panel == null or _table == null:
		return
	sandbox_panel.close_panel()
	settings_panel.close_panel()
	spin_dialog.close_dialog()
	skill_shop_panel.open_panel(_table.progression, true)


func _on_result_start_screen_pressed() -> void:
	result_banner.visible = false
	_last_receipt = {}
	if skill_shop_panel != null:
		skill_shop_panel.close_panel()
	if DisplayServer.get_name() != "headless":
		GameStateStore.clear_saved_game()
	GameStateStore.clear_pending_launch()
	if get_tree() != null:
		get_tree().change_scene_to_file(START_SCREEN_SCENE_PATH)


func _on_skill_shop_progression_changed(updated_prog: Dictionary, did_purchase: bool) -> void:
	if _table == null:
		return
	_table.sync_progression_update(updated_prog, true)
	if did_purchase and _table.sound_fx != null:
		_table.sound_fx.play_upgrade_chime()
	_refresh_credit_label()
	_refresh_result_skills_button()
	if result_banner != null and result_banner.visible and not _last_receipt.is_empty():
		var refreshed_receipt: Dictionary = _last_receipt.duplicate(true)
		refreshed_receipt["new_balance"] = int(_table.progression.get("credits", 0))
		_populate_reward_breakdown(refreshed_receipt)


func _refresh_skill_bar() -> void:
	if skill_bar == null:
		return
	if _table == null or _table.progression_session == null:
		skill_bar.sync_from_session(null, false)
		return
	var can_use: bool = (
		not _table.is_simulating
		and not _table.is_ai_turn()
		and (_table.ruleset == null or _table.ruleset.turn_state != BaseRuleset.TurnState.MATCH_OVER)
	)
	skill_bar.sync_from_session(_table.progression_session, can_use)


func _refresh_credit_label() -> void:
	if credit_label == null:
		return
	var is_sandbox_tainted: bool = (
		(upgrade_data != null and upgrade_data.sandbox_override_enabled)
		or (_table != null and _table.progression_session != null and _table.progression_session.sandbox_tainted)
	)
	if is_sandbox_tainted:
		credit_label.text = "SANDBOX"
		credit_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.24))
	else:
		var credits: int = int(_table.progression.get("credits", 0)) if _table != null else 0
		credit_label.text = "✦ %d" % credits
		credit_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.34))


func _refresh_result_skills_button() -> void:
	if result_skills_button == null or _table == null:
		return
	var affordable: bool = ProgressionManager.has_affordable_purchase(_table.progression)
	result_skills_button.text = "SKILLS  ●" if affordable else "SKILLS"
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.10, 0.26, 0.26, 0.96) if affordable else Color(0.08, 0.13, 0.18, 0.94)
	st.border_color = Color(1.0, 0.84, 0.30, 0.96) if affordable else Color(0.31, 0.94, 0.78, 0.75)
	st.set_border_width_all(3 if affordable else 2)
	st.set_corner_radius_all(12)
	st.set_content_margin_all(10)
	result_skills_button.add_theme_stylebox_override("normal", st)
	result_skills_button.add_theme_stylebox_override("hover", st)
	result_skills_button.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72) if affordable else Color(0.90, 0.98, 0.96))

	if result_action_button != null:
		var act_st := StyleBoxFlat.new()
		act_st.bg_color = Color(0.10, 0.38, 0.33, 0.96)
		act_st.border_color = Color(0.31, 0.94, 0.78, 0.96)
		act_st.set_border_width_all(3)
		act_st.set_corner_radius_all(12)
		act_st.set_content_margin_all(10)
		result_action_button.add_theme_stylebox_override("normal", act_st)
		result_action_button.add_theme_stylebox_override("hover", act_st)
		result_action_button.add_theme_color_override("font_color", Color(0.96, 1.0, 0.98))

	if result_start_screen_button != null:
		var menu_st := StyleBoxFlat.new()
		menu_st.bg_color = Color(0.06, 0.10, 0.14, 0.92)
		menu_st.border_color = Color(0.42, 0.60, 0.64, 0.72)
		menu_st.set_border_width_all(2)
		menu_st.set_corner_radius_all(12)
		menu_st.set_content_margin_all(10)
		result_start_screen_button.add_theme_stylebox_override("normal", menu_st)
		result_start_screen_button.add_theme_stylebox_override("hover", menu_st)
		result_start_screen_button.add_theme_color_override("font_color", Color(0.84, 0.92, 0.94))


func _populate_reward_breakdown(receipt: Dictionary) -> void:
	if reward_breakdown_box == null:
		return
	for child in reward_breakdown_box.get_children():
		reward_breakdown_box.remove_child(child)
		child.queue_free()

	if receipt.is_empty():
		return

	var status_note: String = String(receipt.get("status_note", ""))
	var lines: Array = receipt.get("lines", []) as Array
	var earned_total: int = int(receipt.get("earned_total", 0))
	var new_balance: int = int(receipt.get("new_balance", 0))

	if lines.is_empty() and status_note != "":
		var note_lbl := Label.new()
		note_lbl.text = status_note
		note_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note_lbl.add_theme_font_size_override("font_size", 32)
		note_lbl.add_theme_color_override("font_color", Color(1.0, 0.76, 0.34))
		reward_breakdown_box.add_child(note_lbl)
	else:
		if status_note != "":
			var sub_lbl := Label.new()
			sub_lbl.text = status_note
			sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			sub_lbl.add_theme_font_size_override("font_size", 28)
			sub_lbl.add_theme_color_override("font_color", Color(0.76, 0.88, 0.90))
			reward_breakdown_box.add_child(sub_lbl)
		for entry in lines:
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var row := HBoxContainer.new()
			var lbl := Label.new()
			lbl.text = String((entry as Dictionary).get("label", ""))
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.add_theme_font_size_override("font_size", 30)
			lbl.add_theme_color_override("font_color", Color(0.84, 0.92, 0.94))
			row.add_child(lbl)

			var val := Label.new()
			val.text = "+%d CR" % int((entry as Dictionary).get("amount", 0))
			val.add_theme_font_size_override("font_size", 30)
			val.add_theme_color_override("font_color", Color(0.31, 0.94, 0.78))
			row.add_child(val)
			reward_breakdown_box.add_child(row)

		var sep := HSeparator.new()
		reward_breakdown_box.add_child(sep)

		var total_row := HBoxContainer.new()
		var t_lbl := Label.new()
		t_lbl.text = "TOTAL EARNED"
		t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_lbl.add_theme_font_size_override("font_size", 36)
		t_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.84))
		total_row.add_child(t_lbl)

		var t_val := Label.new()
		t_val.text = "+%d CR" % earned_total
		t_val.add_theme_font_size_override("font_size", 38)
		t_val.add_theme_color_override("font_color", Color(1.0, 0.86, 0.34))
		total_row.add_child(t_val)
		reward_breakdown_box.add_child(total_row)

	var bal_lbl := Label.new()
	bal_lbl.text = "Balance: ✦ %d CR" % new_balance
	bal_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bal_lbl.add_theme_font_size_override("font_size", 30)
	bal_lbl.add_theme_color_override("font_color", Color(0.82, 0.90, 0.92))
	reward_breakdown_box.add_child(bal_lbl)


func _sync_mode_buttons() -> void:
	if _table == null:
		return
	mode_label.text = _format_turn_context()


func _refresh_shot_label() -> void:
	if _table != null and _table.ruleset is SoloClearRules:
		var sr: SoloClearRules = _table.ruleset as SoloClearRules
		shot_label.text = "LIVES: %d" % sr.lives_remaining
		var life_col: Color = Color(0.86, 0.96, 0.94)
		if sr.lives_remaining <= 1:
			life_col = Color(1.0, 0.36, 0.34)
		elif sr.lives_remaining == 2:
			life_col = Color(1.0, 0.84, 0.34)
		shot_label.add_theme_color_override("font_color", life_col)
	else:
		shot_label.text = "SHOTS: %d" % _shots_taken
		shot_label.add_theme_color_override("font_color", Color(0.86, 0.92, 0.90))


func _style_settings_button() -> void:
	if settings_button == null:
		return
	var idle_style := StyleBoxFlat.new()
	idle_style.bg_color = Color(0.08, 0.11, 0.14, 0.92)
	idle_style.set_border_width_all(0)
	idle_style.set_corner_radius_all(14)
	idle_style.set_content_margin_all(12)

	var active_style := StyleBoxFlat.new()
	active_style.bg_color = Color(0.14, 0.26, 0.24, 0.96)
	active_style.border_color = Color(0.31, 0.94, 0.78, 0.95)
	active_style.set_border_width_all(2)
	active_style.set_corner_radius_all(14)
	active_style.set_content_margin_all(12)

	var empty_focus := StyleBoxEmpty.new()
	settings_button.focus_mode = Control.FOCUS_NONE
	settings_button.add_theme_stylebox_override("normal", idle_style)
	settings_button.add_theme_stylebox_override("hover", idle_style)
	settings_button.add_theme_stylebox_override("pressed", active_style)
	settings_button.add_theme_stylebox_override("hover_pressed", active_style)
	settings_button.add_theme_stylebox_override("focus", empty_focus)


func _on_settings_button_pressed() -> void:
	if settings_panel.visible:
		settings_panel.close_panel()
	else:
		sandbox_panel.close_panel()
		spin_dialog.close_dialog()
		if skill_shop_panel != null:
			skill_shop_panel.close_panel()
		if stats_panel != null:
			stats_panel.close_panel()
		var cur_mode: int = _table.game_mode if _table != null else 0
		var cur_ai: bool = _table.vs_ai if _table != null else true
		var cur_vol: float = _table.sound_fx.volume_linear if (_table != null and _table.sound_fx != null) else 1.0
		var cur_mute: bool = _table.sound_fx.muted if (_table != null and _table.sound_fx != null) else false
		var cur_ambient: bool = _table.sound_fx.ambient_enabled if (_table != null and _table.sound_fx != null) else false
		settings_panel.open_panel(cur_mode, cur_ai, cur_vol, cur_mute, cur_ambient)
	settings_button.button_pressed = settings_panel.visible


func _on_settings_panel_closed() -> void:
	settings_button.button_pressed = false


func _on_settings_sandbox_requested() -> void:
	sandbox_panel.open_panel()


func _on_settings_restart_requested(new_mode: int, new_vs_ai: bool) -> void:
	result_banner.visible = false
	_last_receipt = {}
	if skill_shop_panel != null:
		skill_shop_panel.close_panel()
	_shots_taken = 0
	spin_widget.reset_spin()
	if _table != null:
		_table.vs_ai = new_vs_ai
		_table.start_mode(new_mode)
		_sync_mode_buttons()
		_refresh_shot_label()
		_refresh_skill_bar()
		_refresh_credit_label()


func save_and_return_to_start(save_path: String = GameStateStore.SAVE_PATH, change_scene: bool = true) -> bool:
	result_banner.visible = false
	_last_receipt = {}
	sandbox_panel.close_panel()
	spin_dialog.close_dialog()
	if skill_shop_panel != null:
		skill_shop_panel.close_panel()
	if stats_panel != null:
		stats_panel.close_panel()
	var saved_ok: bool = false
	if _table != null:
		_table.is_simulating = false
		saved_ok = _table.save_active_game(save_path)
	GameStateStore.clear_pending_launch()
	if change_scene and get_tree() != null:
		get_tree().change_scene_to_file(START_SCREEN_SCENE_PATH)
	return saved_ok


func _on_settings_return_to_start_requested() -> void:
	save_and_return_to_start()


func _on_settings_forfeit_requested() -> void:
	result_banner.visible = false
	_last_receipt = {}
	sandbox_panel.close_panel()
	spin_dialog.close_dialog()
	if skill_shop_panel != null:
		skill_shop_panel.close_panel()
	if stats_panel != null:
		stats_panel.close_panel()
	if _table != null:
		_table.is_simulating = false
	if DisplayServer.get_name() != "headless":
		GameStateStore.clear_saved_game()
	GameStateStore.clear_pending_launch()
	if get_tree() != null:
		get_tree().change_scene_to_file(START_SCREEN_SCENE_PATH)


func _on_settings_volume_changed(vol_linear: float, is_muted: bool) -> void:
	var amb: bool = false
	if _table != null and _table.sound_fx != null:
		_table.sound_fx.set_volume_linear(vol_linear)
		_table.sound_fx.set_muted(is_muted)
		amb = _table.sound_fx.ambient_enabled
	if DisplayServer.get_name() != "headless":
		GameStateStore.save_audio_settings(vol_linear, is_muted, GameStateStore.SETTINGS_PATH, amb)


func _on_settings_ambient_toggled(enabled: bool) -> void:
	var vol: float = 1.0
	var mut: bool = false
	if _table != null and _table.sound_fx != null:
		_table.sound_fx.set_ambient_enabled(enabled)
		vol = _table.sound_fx.volume_linear
		mut = _table.sound_fx.muted
	if DisplayServer.get_name() != "headless":
		GameStateStore.save_audio_settings(vol, mut, GameStateStore.SETTINGS_PATH, enabled)


func _on_spin_dialog_open_requested() -> void:
	if spin_dialog.visible:
		return
	sandbox_panel.close_panel()
	settings_panel.close_panel()
	if skill_shop_panel != null:
		skill_shop_panel.close_panel()
	spin_dialog.open_dialog(spin_widget.spin_offset, spin_widget.safe_radius)


func _on_spin_dialog_spin_changed(offset: Vector2) -> void:
	spin_widget.set_spin_offset(offset)
	_on_spin_changed(offset)
