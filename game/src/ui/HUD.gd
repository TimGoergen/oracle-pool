class_name HUD
extends Control

## Portrait 1080x1920 Tactile HUD controller (Section 2).
## Manages Safe-Area Insets, Top HUD (Mode/Shots/Rack Status/Sandbox button),
## Bottom Thumb Controls (SpinWidget, VernierWheel, PowerPlunger), and live
## UpgradeData hot-swapping without resetting Table state.

const DEFAULT_UPGRADE_TREE := preload("res://src/data/upgrades/UpgradeTree.tres")
const DEFAULT_TOP_SAFE_INSET_PX: float = 132.0
const DEFAULT_BOTTOM_SAFE_INSET_PX: float = 96.0
const TOP_HEADER_BASE_HEIGHT_PX: float = 228.0
const BOTTOM_PANEL_CONTENT_HEIGHT_PX: float = 284.0
const PLUNGER_WIDTH_PX: float = 114.0
const PLUNGER_RIGHT_MARGIN_PX: float = 12.0

@export var upgrade_data: UpgradeData

var _table: Table = null
var _shots_taken: int = 0
var _top_safe_inset_px: float = 0.0
var _bottom_safe_inset_px: float = 0.0

@onready var top_safe_margin: MarginContainer = $TopSafeMargin
@onready var bottom_safe_margin: MarginContainer = $BottomSafeMargin
@onready var top_vbox: VBoxContainer = $TopSafeMargin/TopPanel/TopVBox
@onready var cutout_spacer: Control = $TopSafeMargin/TopPanel/TopVBox/HeaderRow/CutoutSpacer
@onready var mode_label: Label = $TopSafeMargin/TopPanel/TopVBox/ModeLabel
@onready var shot_label: Label = $TopSafeMargin/TopPanel/TopVBox/HeaderRow/ShotLabel

@onready var spin_widget: SpinWidget = $BottomSafeMargin/BottomPanel/ThumbRow/SpinWidget
@onready var vernier_wheel: VernierWheel = $BottomSafeMargin/BottomPanel/ThumbRow/VernierWheel
@onready var settings_button: Button = $BottomSafeMargin/BottomPanel/ThumbRow/SettingsButton
@onready var power_plunger: PowerPlunger = $PowerPlunger
@onready var sandbox_panel: SandboxPanel = $SandboxPanel
@onready var settings_panel: SettingsPanel = $SettingsPanel
@onready var spin_dialog: SpinDialog = $SpinDialog
@onready var result_banner: PanelContainer = $ResultBanner
@onready var result_title: Label = $ResultBanner/ResultVBox/ResultTitle
@onready var result_action_button: Button = $ResultBanner/ResultVBox/ResultActionButton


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

	if GameStateStore.pending_restored_shots >= 0:
		_shots_taken = GameStateStore.pending_restored_shots
		GameStateStore.pending_restored_shots = -1

	_apply_upgrade_data()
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

	# Compute exact playfield area between Top HUD and Bottom HUD, reserving right-side lane for PowerPlunger
	var playfield_top: float = top_panel_h + 10.0
	var playfield_bottom: float = viewport_size.y - (bottom_px + BOTTOM_PANEL_CONTENT_HEIGHT_PX) - 12.0
	var playfield_h: float = maxf(240.0, playfield_bottom - playfield_top)

	if power_plunger != null:
		var plunger_h: float = clampf(playfield_h * 0.59, 260.0, playfield_h * 0.68)
		var plunger_y: float = playfield_top + (playfield_h - plunger_h) * 0.5
		var plunger_x: float = viewport_size.x - PLUNGER_WIDTH_PX - PLUNGER_RIGHT_MARGIN_PX
		power_plunger.position = Vector2(plunger_x, plunger_y)
		power_plunger.size = Vector2(PLUNGER_WIDTH_PX, plunger_h)
		power_plunger.queue_redraw()

	if _table != null:
		var table_left: float = 12.0
		var table_right: float = viewport_size.x - PLUNGER_WIDTH_PX - PLUNGER_RIGHT_MARGIN_PX - 12.0
		var table_rect := Rect2(
			Vector2(table_left, playfield_top),
			Vector2(maxf(200.0, table_right - table_left), playfield_h)
		)
		_table.update_playfield_layout(table_rect)
		if power_plunger != null:
			power_plunger.set_ball_radius_px(_table.get_ball_radius_px())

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
	settings_panel.sandbox_requested.connect(_on_settings_sandbox_requested)
	settings_panel.restart_requested.connect(_on_settings_restart_requested)
	settings_panel.volume_changed.connect(_on_settings_volume_changed)
	result_action_button.pressed.connect(_on_result_action_pressed)


func _apply_upgrade_data() -> void:
	if upgrade_data == null:
		return

	if spin_widget != null:
		spin_widget.set_safe_radius(upgrade_data.get_vibrio_safe_radius())
	if spin_dialog != null:
		spin_dialog.set_safe_radius(upgrade_data.get_vibrio_safe_radius())
	if vernier_wheel != null:
		vernier_wheel.set_deg_per_100px(upgrade_data.get_vernier_deg_per_100px())
	if power_plunger != null:
		power_plunger.set_max_power(upgrade_data.get_max_strike_power_mps())

	if _table != null:
		_table.set_foresight_params(
			upgrade_data.get_foresight_length_m(),
			upgrade_data.get_bounce_limit(),
			upgrade_data.should_show_object_path(),
			upgrade_data.should_show_post_contact_cue_path(),
			upgrade_data.get_object_path_length_m(),
			upgrade_data.should_allow_object_bounces()
		)


func _format_turn_context() -> String:
	if _table == null or _table.ruleset == null:
		return "PLAYER 1'S TURN"

	var r: BaseRuleset = _table.ruleset
	if r is SoloClearRules:
		var sr: SoloClearRules = r as SoloClearRules
		if sr.turn_state == BaseRuleset.TurnState.BREAK:
			return "SOLO CLEAR — BREAK (%d BALLS)" % sr.balls_remaining
		return "SOLO CLEAR — %d BALL%s LEFT" % [sr.balls_remaining, "" if sr.balls_remaining == 1 else "S"]

	if r is ArcadeRules:
		var ar: ArcadeRules = r as ArcadeRules
		if ar.stage_data != null and ar.stage_data.stage_type == StageData.StageType.RIVAL_DUEL:
			var who: String = "YOUR TURN" if ar.current_player == 0 else "RIVAL AI'S TURN"
			return "%s — %s" % [ar.get_mode_name().to_upper(), who]
		return "%s — %d SHOTS LEFT" % [ar.get_mode_name().to_upper(), ar.shots_remaining]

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
	shot_label.text = "SHOTS: %d" % _shots_taken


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
		if _table != null and _table.game_mode == Table.GameMode.ARCADE_CAMPAIGN:
			var ar: ArcadeRules = _table.ruleset as ArcadeRules
			result_action_button.text = "NEXT STAGE" if (ar != null and ar.stage_cleared) else "RETRY STAGE"
		else:
			result_action_button.text = "NEW RACK"
		result_banner.visible = true


func _on_result_action_pressed() -> void:
	result_banner.visible = false
	if _table == null:
		return
	_shots_taken = 0
	spin_widget.reset_spin()
	if _table.game_mode == Table.GameMode.ARCADE_CAMPAIGN:
		var ar: ArcadeRules = _table.ruleset as ArcadeRules
		if ar != null and ar.stage_cleared:
			_table.advance_arcade_stage()
		else:
			_table.start_mode(Table.GameMode.ARCADE_CAMPAIGN, _table.current_stage_index)
	else:
		_table.start_mode(_table.game_mode, 0)
	_sync_mode_buttons()
	_refresh_shot_label()


func _sync_mode_buttons() -> void:
	if _table == null:
		return
	mode_label.text = _format_turn_context()


func _refresh_shot_label() -> void:
	if _table != null and _table.ruleset is ArcadeRules:
		var ar: ArcadeRules = _table.ruleset as ArcadeRules
		shot_label.text = "LEFT: %d" % ar.shots_remaining
	else:
		shot_label.text = "SHOTS: %d" % _shots_taken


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
		var cur_mode: int = _table.game_mode if _table != null else 0
		var cur_ai: bool = _table.vs_ai if _table != null else true
		var cur_vol: float = _table.sound_fx.volume_linear if (_table != null and _table.sound_fx != null) else 1.0
		var cur_mute: bool = _table.sound_fx.muted if (_table != null and _table.sound_fx != null) else false
		settings_panel.open_panel(cur_mode, cur_ai, cur_vol, cur_mute)
	settings_button.button_pressed = settings_panel.visible


func _on_settings_panel_closed() -> void:
	settings_button.button_pressed = false


func _on_settings_sandbox_requested() -> void:
	sandbox_panel.open_panel()


func _on_settings_restart_requested(new_mode: int, new_vs_ai: bool) -> void:
	result_banner.visible = false
	_shots_taken = 0
	spin_widget.reset_spin()
	if _table != null:
		_table.vs_ai = new_vs_ai
		_table.start_mode(new_mode, 0)
		_sync_mode_buttons()
		_refresh_shot_label()


func _on_settings_volume_changed(vol_linear: float, is_muted: bool) -> void:
	if _table != null and _table.sound_fx != null:
		_table.sound_fx.set_volume_linear(vol_linear)
		_table.sound_fx.muted = is_muted
	if DisplayServer.get_name() != "headless":
		GameStateStore.save_audio_settings(vol_linear, is_muted)


func _on_spin_dialog_open_requested() -> void:
	if spin_dialog.visible:
		return
	sandbox_panel.close_panel()
	settings_panel.close_panel()
	spin_dialog.open_dialog(spin_widget.spin_offset, spin_widget.safe_radius)


func _on_spin_dialog_spin_changed(offset: Vector2) -> void:
	spin_widget.set_spin_offset(offset)
	_on_spin_changed(offset)
