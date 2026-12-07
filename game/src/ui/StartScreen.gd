class_name StartScreen
extends Control

## Start Screen for Oracle Pool.
## Displays the full-screen Neon Oracle Pool artwork with Continue, Start (mode
## options dialog), and Settings controls anchored in the bottom third.

const TABLE_SCENE_PATH: String = "res://src/table/Table.tscn"
const DEFAULT_BOTTOM_SAFE_INSET_PX: float = 96.0
const MODE_LABELS: Array[String] = ["SOLO", "8-BALL", "9-BALL"]
const MODE_DESCRIPTIONS: Array[String] = [
	"Random pool racks & symmetrical setups — misses & scratches cost a life.",
	"Classic solids vs stripes — pocket the 8-ball to win.",
	"Hit the lowest-numbered ball first to sink the 9-ball.",
]

var selected_mode: int = 0
var selected_vs_ai: bool = true
var progression: Dictionary = ProgressionManager.default_progression()
var stats: Dictionary = StatsManager.default_stats()
var sound_fx: SoundFX = null

var _mode_buttons: Array[Button] = []
var _mode_desc_label: Label
var _player_row: HBoxContainer
var _p1_btn: Button
var _p2_btn: Button

@onready var background_rect: TextureRect = $BackgroundRect
@onready var bottom_third: Control = $BottomThird
@onready var bottom_margin: MarginContainer = $BottomThird/BottomMargin
@onready var continue_button: Button = $BottomThird/BottomMargin/ButtonStack/ContinueButton
@onready var skills_button: Button = $BottomThird/BottomMargin/ButtonStack/MetaRow/SkillsButton
@onready var trophies_button: Button = $BottomThird/BottomMargin/ButtonStack/MetaRow/TrophiesButton
@onready var start_button: Button = $BottomThird/BottomMargin/ButtonStack/ActionRow/StartButton
@onready var settings_button: Button = $BottomThird/BottomMargin/ButtonStack/ActionRow/SettingsButton
@onready var modal_backdrop: ColorRect = $ModalBackdrop
@onready var mode_dialog: PanelContainer = $ModeDialog
@onready var settings_panel: SettingsPanel = $SettingsPanel
@onready var skill_shop_panel: SkillShopPanel = $SkillShopPanel
@onready var stats_panel: StatsPanel = get_node_or_null("StatsPanel")


func _ready() -> void:
	sound_fx = SoundFX.new()
	add_child(sound_fx)
	if DisplayServer.get_name() != "headless":
		var audio_cfg: Dictionary = GameStateStore.load_audio_settings()
		sound_fx.set_volume_linear(float(audio_cfg.get("volume_linear", 1.0)))
		sound_fx.set_muted(bool(audio_cfg.get("muted", false)))
		sound_fx.set_ambient_enabled(bool(audio_cfg.get("ambient_enabled", false)))
		progression = GameStateStore.load_progression()
		stats = GameStateStore.load_stats()
	else:
		progression = ProgressionManager.default_progression()
		stats = StatsManager.default_stats()

	_style_buttons()
	_build_mode_dialog()

	if settings_panel != null:
		settings_panel.set_start_screen_mode(true)
		settings_panel.closed.connect(_on_settings_panel_closed)
		settings_panel.volume_changed.connect(_on_settings_volume_changed)
		settings_panel.ambient_toggled.connect(_on_settings_ambient_toggled)
		settings_panel.reset_progression_requested.connect(_on_reset_progression_requested)

	if skill_shop_panel != null:
		skill_shop_panel.closed.connect(_on_skill_shop_closed)
		skill_shop_panel.progression_changed.connect(_on_shop_progression_changed)

	if stats_panel != null:
		stats_panel.closed.connect(_on_stats_panel_closed)

	continue_button.pressed.connect(_on_continue_pressed)
	skills_button.pressed.connect(_on_skills_button_pressed)
	if trophies_button != null:
		trophies_button.pressed.connect(_on_trophies_button_pressed)
	start_button.pressed.connect(_on_start_pressed)
	settings_button.pressed.connect(_on_settings_button_pressed)

	refresh_continue_state()
	refresh_skills_button()
	refresh_trophies_button()

	if get_viewport() != null:
		get_viewport().size_changed.connect(_on_viewport_size_changed)
		_on_viewport_size_changed()


func refresh_continue_state(save_path: String = GameStateStore.SAVE_PATH) -> void:
	if continue_button == null:
		return
	var can_continue: bool = GameStateStore.has_saved_game(save_path)
	continue_button.disabled = not can_continue
	continue_button.modulate = Color(1.0, 1.0, 1.0, 1.0) if can_continue else Color(0.7, 0.78, 0.84, 0.45)


func refresh_skills_button() -> void:
	if skills_button == null:
		return
	var credits: int = int(progression.get("credits", 0))
	var affordable: bool = ProgressionManager.has_affordable_purchase(progression)
	skills_button.text = "SHOP   ✦ %d CR%s" % [credits, "  ●" if affordable else ""]

	var sk_normal := StyleBoxFlat.new()
	sk_normal.bg_color = Color(0.08, 0.14, 0.20, 0.92) if affordable else Color(0.05, 0.09, 0.14, 0.88)
	sk_normal.border_color = Color(1.0, 0.84, 0.30, 0.95) if affordable else Color(0.31, 0.94, 0.78, 0.72)
	sk_normal.set_border_width_all(3 if affordable else 2)
	sk_normal.set_corner_radius_all(18)
	sk_normal.set_content_margin_all(14)

	var sk_pressed := StyleBoxFlat.new()
	sk_pressed.bg_color = Color(0.14, 0.26, 0.28, 0.96)
	sk_pressed.border_color = Color(1.0, 0.92, 0.48, 1.0)
	sk_pressed.set_border_width_all(3)
	sk_pressed.set_corner_radius_all(18)
	sk_pressed.set_content_margin_all(14)

	skills_button.focus_mode = Control.FOCUS_NONE
	skills_button.add_theme_font_size_override("font_size", 38)
	skills_button.add_theme_color_override("font_color", Color(1.0, 0.94, 0.74) if affordable else Color(0.88, 0.98, 0.96))
	skills_button.add_theme_stylebox_override("normal", sk_normal)
	skills_button.add_theme_stylebox_override("hover", sk_normal)
	skills_button.add_theme_stylebox_override("pressed", sk_pressed)
	skills_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func refresh_trophies_button() -> void:
	if trophies_button == null:
		return
	var unlocked_n: int = StatsManager.get_unlocked_count(stats)
	var total_n: int = AchievementCatalog.ACHIEVEMENT_IDS.size()
	trophies_button.text = "TROPHIES %d/%d" % [unlocked_n, total_n]

	var tr_normal := StyleBoxFlat.new()
	tr_normal.bg_color = Color(0.11, 0.10, 0.06, 0.90)
	tr_normal.border_color = Color(1.0, 0.84, 0.30, 0.86)
	tr_normal.set_border_width_all(2)
	tr_normal.set_corner_radius_all(18)
	tr_normal.set_content_margin_all(14)

	var tr_pressed := StyleBoxFlat.new()
	tr_pressed.bg_color = Color(0.22, 0.18, 0.08, 0.96)
	tr_pressed.border_color = Color(1.0, 0.92, 0.48, 1.0)
	tr_pressed.set_border_width_all(3)
	tr_pressed.set_corner_radius_all(18)
	tr_pressed.set_content_margin_all(14)

	trophies_button.focus_mode = Control.FOCUS_NONE
	trophies_button.add_theme_font_size_override("font_size", 34)
	trophies_button.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72))
	trophies_button.add_theme_stylebox_override("normal", tr_normal)
	trophies_button.add_theme_stylebox_override("hover", tr_normal)
	trophies_button.add_theme_stylebox_override("pressed", tr_pressed)
	trophies_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func apply_safe_area_insets(viewport_size: Vector2, safe_rect: Rect2i = Rect2i()) -> void:
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0 or bottom_margin == null:
		return

	var top_px: float = 0.0
	var bottom_px: float = 0.0
	if safe_rect.size.x > 0 and safe_rect.size.y > 0:
		top_px = maxf(0.0, float(safe_rect.position.y))
		bottom_px = maxf(0.0, viewport_size.y - float(safe_rect.position.y + safe_rect.size.y))
	else:
		var aspect: float = viewport_size.y / viewport_size.x
		if aspect >= 2.15:
			top_px = 132.0
			bottom_px = DEFAULT_BOTTOM_SAFE_INSET_PX
		elif aspect >= 1.95:
			top_px = 86.0
			bottom_px = DEFAULT_BOTTOM_SAFE_INSET_PX * 0.65
		else:
			top_px = 16.0
			bottom_px = 32.0

	bottom_margin.add_theme_constant_override("margin_bottom", int(roundf(bottom_px)) + 28)

	var top_y: float = maxf(top_px + 18.0, 24.0)
	var bottom_y: float = viewport_size.y - maxf(bottom_px + 18.0, 24.0)
	var shop_w: float = minf(1052.0, viewport_size.x - 28.0)
	var shop_h: float = maxf(760.0, bottom_y - top_y)
	var center_y_offset: float = (top_y + bottom_y) * 0.5 - viewport_size.y * 0.5

	if skill_shop_panel != null:
		skill_shop_panel.offset_left = -shop_w * 0.5
		skill_shop_panel.offset_right = shop_w * 0.5
		skill_shop_panel.offset_top = center_y_offset - shop_h * 0.5
		skill_shop_panel.offset_bottom = center_y_offset + shop_h * 0.5

	if stats_panel != null:
		stats_panel.offset_left = -shop_w * 0.5
		stats_panel.offset_right = shop_w * 0.5
		stats_panel.offset_top = center_y_offset - shop_h * 0.5
		stats_panel.offset_bottom = center_y_offset + shop_h * 0.5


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


func _style_buttons() -> void:
	var empty_focus := StyleBoxEmpty.new()

	# Continue button: sleek dark translucent glass with neon cyan border
	var cont_normal := StyleBoxFlat.new()
	cont_normal.bg_color = Color(0.05, 0.09, 0.14, 0.88)
	cont_normal.border_color = Color(0.31, 0.94, 0.78, 0.82)
	cont_normal.set_border_width_all(2)
	cont_normal.set_corner_radius_all(18)
	cont_normal.set_content_margin_all(16)

	var cont_pressed := StyleBoxFlat.new()
	cont_pressed.bg_color = Color(0.11, 0.24, 0.24, 0.95)
	cont_pressed.border_color = Color(0.45, 1.0, 0.88, 1.0)
	cont_pressed.set_border_width_all(3)
	cont_pressed.set_corner_radius_all(18)
	cont_pressed.set_content_margin_all(16)

	var cont_disabled := StyleBoxFlat.new()
	cont_disabled.bg_color = Color(0.05, 0.08, 0.11, 0.62)
	cont_disabled.border_color = Color(0.28, 0.42, 0.46, 0.35)
	cont_disabled.set_border_width_all(2)
	cont_disabled.set_corner_radius_all(18)
	cont_disabled.set_content_margin_all(16)

	continue_button.focus_mode = Control.FOCUS_NONE
	continue_button.add_theme_font_size_override("font_size", 46)
	continue_button.add_theme_color_override("font_color", Color(0.88, 0.98, 0.96))
	continue_button.add_theme_color_override("font_disabled_color", Color(0.55, 0.64, 0.68, 0.65))
	continue_button.add_theme_stylebox_override("normal", cont_normal)
	continue_button.add_theme_stylebox_override("hover", cont_normal)
	continue_button.add_theme_stylebox_override("pressed", cont_pressed)
	continue_button.add_theme_stylebox_override("disabled", cont_disabled)
	continue_button.add_theme_stylebox_override("focus", empty_focus)

	# Start button: primary vibrant teal-emerald CTA
	var start_normal := StyleBoxFlat.new()
	start_normal.bg_color = Color(0.10, 0.38, 0.33, 0.94)
	start_normal.border_color = Color(0.31, 0.94, 0.78, 0.98)
	start_normal.set_border_width_all(3)
	start_normal.set_corner_radius_all(18)
	start_normal.set_content_margin_all(16)

	var start_pressed := StyleBoxFlat.new()
	start_pressed.bg_color = Color(0.16, 0.50, 0.42, 0.98)
	start_pressed.border_color = Color(0.55, 1.0, 0.90, 1.0)
	start_pressed.set_border_width_all(3)
	start_pressed.set_corner_radius_all(18)
	start_pressed.set_content_margin_all(16)

	start_button.focus_mode = Control.FOCUS_NONE
	start_button.add_theme_font_size_override("font_size", 50)
	start_button.add_theme_color_override("font_color", Color(0.95, 1.0, 0.98))
	start_button.add_theme_stylebox_override("normal", start_normal)
	start_button.add_theme_stylebox_override("hover", start_normal)
	start_button.add_theme_stylebox_override("pressed", start_pressed)
	start_button.add_theme_stylebox_override("focus", empty_focus)

	# Settings button: matches HUD SettingsButton styling + icon
	var set_idle := StyleBoxFlat.new()
	set_idle.bg_color = Color(0.08, 0.11, 0.14, 0.92)
	set_idle.border_color = Color(0.31, 0.94, 0.78, 0.55)
	set_idle.set_border_width_all(2)
	set_idle.set_corner_radius_all(18)
	set_idle.set_content_margin_all(16)

	var set_active := StyleBoxFlat.new()
	set_active.bg_color = Color(0.14, 0.26, 0.24, 0.96)
	set_active.border_color = Color(0.31, 0.94, 0.78, 0.95)
	set_active.set_border_width_all(2)
	set_active.set_corner_radius_all(18)
	set_active.set_content_margin_all(16)

	settings_button.focus_mode = Control.FOCUS_NONE
	settings_button.add_theme_stylebox_override("normal", set_idle)
	settings_button.add_theme_stylebox_override("hover", set_idle)
	settings_button.add_theme_stylebox_override("pressed", set_active)
	settings_button.add_theme_stylebox_override("hover_pressed", set_active)
	settings_button.add_theme_stylebox_override("focus", empty_focus)


func _build_mode_dialog() -> void:
	if mode_dialog == null:
		return
	mode_dialog.mouse_filter = Control.MOUSE_FILTER_STOP
	mode_dialog.visible = false

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.06, 0.09, 0.12, 0.97)
	panel_style.border_color = Color(0.31, 0.94, 0.78, 0.88)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(18)
	panel_style.set_content_margin_all(28)
	mode_dialog.add_theme_stylebox_override("panel", panel_style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 22)
	mode_dialog.add_child(vbox)

	# Title row
	var title_row := HBoxContainer.new()
	var title := Label.new()
	title.text = "SELECT GAME MODE"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 50)
	title.add_theme_color_override("font_color", Color(0.31, 0.94, 0.78))
	title_row.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	close_btn.custom_minimum_size = Vector2(180, 72)
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.add_theme_font_size_override("font_size", 38)
	close_btn.pressed.connect(close_mode_dialog)
	title_row.add_child(close_btn)
	vbox.add_child(title_row)

	# 1x3 Mode selector row
	var mode_grid := GridContainer.new()
	mode_grid.columns = 3
	mode_grid.add_theme_constant_override("h_separation", 14)
	mode_grid.add_theme_constant_override("v_separation", 14)
	_mode_buttons.clear()
	for i in range(MODE_LABELS.size()):
		var btn := Button.new()
		btn.text = MODE_LABELS[i]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 96)
		btn.focus_mode = Control.FOCUS_NONE
		btn.toggle_mode = true
		btn.add_theme_font_size_override("font_size", 40)
		var mode_idx: int = i
		btn.pressed.connect(func() -> void: _select_mode(mode_idx))
		mode_grid.add_child(btn)
		_mode_buttons.append(btn)
	vbox.add_child(mode_grid)

	_mode_desc_label = Label.new()
	_mode_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mode_desc_label.custom_minimum_size = Vector2(0, 72)
	_mode_desc_label.add_theme_font_size_override("font_size", 34)
	_mode_desc_label.add_theme_color_override("font_color", Color(0.76, 0.86, 0.90))
	vbox.add_child(_mode_desc_label)

	# Player count row (8-Ball / 9-Ball)
	_player_row = HBoxContainer.new()
	_player_row.add_theme_constant_override("separation", 12)
	var p_lbl := Label.new()
	p_lbl.text = "Players"
	p_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_lbl.add_theme_font_size_override("font_size", 42)
	_player_row.add_child(p_lbl)

	_p1_btn = Button.new()
	_p1_btn.text = "1P (vs AI)"
	_p1_btn.custom_minimum_size = Vector2(260, 80)
	_p1_btn.focus_mode = Control.FOCUS_NONE
	_p1_btn.toggle_mode = true
	_p1_btn.add_theme_font_size_override("font_size", 38)
	_p1_btn.pressed.connect(func() -> void: _select_vs_ai(true))
	_player_row.add_child(_p1_btn)

	_p2_btn = Button.new()
	_p2_btn.text = "2P (Local)"
	_p2_btn.custom_minimum_size = Vector2(260, 80)
	_p2_btn.focus_mode = Control.FOCUS_NONE
	_p2_btn.toggle_mode = true
	_p2_btn.add_theme_font_size_override("font_size", 38)
	_p2_btn.pressed.connect(func() -> void: _select_vs_ai(false))
	_player_row.add_child(_p2_btn)
	vbox.add_child(_player_row)

	var launch_btn := Button.new()
	launch_btn.text = "START ROUND"
	launch_btn.custom_minimum_size = Vector2(0, 100)
	launch_btn.focus_mode = Control.FOCUS_NONE
	launch_btn.add_theme_font_size_override("font_size", 48)
	var launch_style := StyleBoxFlat.new()
	launch_style.bg_color = Color(0.14, 0.42, 0.34, 0.95)
	launch_style.border_color = Color(0.31, 0.94, 0.78, 0.95)
	launch_style.set_border_width_all(2)
	launch_style.set_corner_radius_all(12)
	launch_btn.add_theme_stylebox_override("normal", launch_style)
	launch_btn.add_theme_stylebox_override("hover", launch_style)
	launch_btn.pressed.connect(_on_launch_new_round_pressed)
	vbox.add_child(launch_btn)

	_refresh_mode_dialog_visuals()


func open_mode_dialog() -> void:
	if settings_panel != null and settings_panel.visible:
		settings_panel.close_panel()
	if skill_shop_panel != null and skill_shop_panel.visible:
		skill_shop_panel.close_panel()
	if stats_panel != null and stats_panel.visible:
		stats_panel.close_panel()
	_refresh_mode_dialog_visuals()
	if modal_backdrop != null:
		modal_backdrop.visible = true
	if mode_dialog != null:
		mode_dialog.visible = true


func close_mode_dialog() -> void:
	if mode_dialog != null:
		mode_dialog.visible = false
	_sync_modal_backdrop()


func open_skill_shop() -> void:
	if settings_panel != null and settings_panel.visible:
		settings_panel.close_panel()
	if stats_panel != null and stats_panel.visible:
		stats_panel.close_panel()
	if mode_dialog != null and mode_dialog.visible:
		mode_dialog.visible = false
	if modal_backdrop != null:
		modal_backdrop.visible = true
	if skill_shop_panel != null:
		skill_shop_panel.open_panel(progression, true)


func open_stats_panel(initial_tab: String = "achievements") -> void:
	if settings_panel != null and settings_panel.visible:
		settings_panel.close_panel()
	if skill_shop_panel != null and skill_shop_panel.visible:
		skill_shop_panel.close_panel()
	if mode_dialog != null and mode_dialog.visible:
		mode_dialog.visible = false
	if modal_backdrop != null:
		modal_backdrop.visible = true
	if stats_panel != null:
		stats_panel.open_panel(stats, initial_tab)


func _sync_modal_backdrop() -> void:
	if modal_backdrop == null:
		return
	var any_open: bool = (
		(mode_dialog != null and mode_dialog.visible)
		or (settings_panel != null and settings_panel.visible)
		or (skill_shop_panel != null and skill_shop_panel.visible)
		or (stats_panel != null and stats_panel.visible)
	)
	modal_backdrop.visible = any_open


func _select_mode(mode_idx: int) -> void:
	selected_mode = mode_idx
	_refresh_mode_dialog_visuals()


func _select_vs_ai(vs_ai_val: bool) -> void:
	selected_vs_ai = vs_ai_val
	_refresh_mode_dialog_visuals()


func _refresh_mode_dialog_visuals() -> void:
	for i in range(_mode_buttons.size()):
		_mode_buttons[i].button_pressed = (i == selected_mode)
	if _mode_desc_label != null and selected_mode >= 0 and selected_mode < MODE_DESCRIPTIONS.size():
		_mode_desc_label.text = MODE_DESCRIPTIONS[selected_mode]
	if _p1_btn != null:
		_p1_btn.button_pressed = selected_vs_ai
	if _p2_btn != null:
		_p2_btn.button_pressed = not selected_vs_ai
	if _player_row != null:
		_player_row.visible = (selected_mode == 1 or selected_mode == 2)


func _on_continue_pressed() -> void:
	if not GameStateStore.has_saved_game():
		refresh_continue_state()
		return
	GameStateStore.request_continue_game()
	get_tree().change_scene_to_file(TABLE_SCENE_PATH)


func _on_start_pressed() -> void:
	open_mode_dialog()


func _on_skills_button_pressed() -> void:
	open_skill_shop()


func _on_trophies_button_pressed() -> void:
	open_stats_panel()


func _on_launch_new_round_pressed() -> void:
	GameStateStore.request_new_game(selected_mode, selected_vs_ai)
	get_tree().change_scene_to_file(TABLE_SCENE_PATH)


func _on_settings_button_pressed() -> void:
	if settings_panel == null:
		return
	if settings_panel.visible:
		settings_panel.close_panel()
	else:
		close_mode_dialog()
		if skill_shop_panel != null and skill_shop_panel.visible:
			skill_shop_panel.close_panel()
		if stats_panel != null and stats_panel.visible:
			stats_panel.close_panel()
		var audio_cfg: Dictionary = GameStateStore.load_audio_settings()
		if modal_backdrop != null:
			modal_backdrop.visible = true
		settings_panel.open_panel(
			selected_mode,
			selected_vs_ai,
			float(audio_cfg.get("volume_linear", 1.0)),
			bool(audio_cfg.get("muted", false)),
			bool(audio_cfg.get("ambient_enabled", false))
		)
	settings_button.button_pressed = settings_panel.visible


func _on_settings_panel_closed() -> void:
	settings_button.button_pressed = false
	_sync_modal_backdrop()


func _on_skill_shop_closed() -> void:
	_sync_modal_backdrop()


func _on_stats_panel_closed() -> void:
	_sync_modal_backdrop()


func _on_shop_progression_changed(updated_prog: Dictionary, did_purchase: bool) -> void:
	progression = ProgressionManager.sanitize_progression(updated_prog)
	if DisplayServer.get_name() != "headless":
		GameStateStore.save_progression(progression)
	if did_purchase and sound_fx != null:
		sound_fx.play_upgrade_chime()
	refresh_skills_button()


func _on_reset_progression_requested() -> void:
	reset_progression_data()


func reset_progression_data(
	prog_path: String = GameStateStore.PROGRESSION_PATH,
	save_path: String = GameStateStore.SAVE_PATH,
	stats_path: String = GameStateStore.STATS_PATH
) -> void:
	if DisplayServer.get_name() != "headless" or prog_path != GameStateStore.PROGRESSION_PATH:
		progression = GameStateStore.reset_progression(prog_path, save_path, stats_path)
		stats = GameStateStore.load_stats(stats_path)
	else:
		progression = ProgressionManager.default_progression()
		stats = StatsManager.default_stats()
	refresh_continue_state(save_path)
	refresh_skills_button()
	refresh_trophies_button()


func _on_settings_volume_changed(vol_linear: float, is_muted: bool) -> void:
	var amb: bool = false
	if sound_fx != null:
		sound_fx.set_volume_linear(vol_linear)
		sound_fx.set_muted(is_muted)
		amb = sound_fx.ambient_enabled
	if DisplayServer.get_name() != "headless":
		GameStateStore.save_audio_settings(vol_linear, is_muted, GameStateStore.SETTINGS_PATH, amb)


func _on_settings_ambient_toggled(enabled: bool) -> void:
	var vol: float = 1.0
	var mut: bool = false
	if sound_fx != null:
		sound_fx.set_ambient_enabled(enabled)
		vol = sound_fx.volume_linear
		mut = sound_fx.muted
	if DisplayServer.get_name() != "headless":
		GameStateStore.save_audio_settings(vol, mut, GameStateStore.SETTINGS_PATH, enabled)
