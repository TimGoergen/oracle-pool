class_name SettingsPanel
extends PanelContainer

## Modal Settings screen opened from the bottom-right rack/cues button.
## Contains Volume controls, Game Restart (mode + player count -> single-click restart),
## and Sandbox access.

signal closed
signal skills_requested
signal trophies_requested
signal sandbox_requested
signal restart_requested(game_mode: int, vs_ai: bool)
signal return_to_start_requested
signal forfeit_requested
signal volume_changed(volume_linear: float, muted: bool)
signal ambient_toggled(enabled: bool)
signal reset_progression_requested

const MODE_LABELS: Array[String] = ["SOLO", "8-BALL", "9-BALL"]

var selected_mode: int = 0
var selected_vs_ai: bool = true
var current_volume: float = 1.0
var is_muted: bool = false
var is_ambient_enabled: bool = false
var start_screen_mode: bool = false

var _mode_buttons: Array[Button] = []
var _p1_btn: Button
var _p2_btn: Button
var _player_row: HBoxContainer
var _vol_slider: HSlider
var _vol_label: Label
var _mute_toggle: CheckButton
var _ambient_toggle: CheckButton
var _ingame_nodes: Array[Control] = []
var _start_only_nodes: Array[Control] = []
var _forfeit_btn: Button
var _forfeit_confirm_box: VBoxContainer
var _reset_btn: Button
var _reset_confirm_box: VBoxContainer
var _syncing: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func open_panel(mode: int, vs_ai: bool, vol: float = 1.0, muted: bool = false, ambient_enabled: bool = false) -> void:
	_syncing = true
	selected_mode = clampi(mode, 0, MODE_LABELS.size() - 1)
	selected_vs_ai = vs_ai
	current_volume = clampf(vol, 0.0, 1.0)
	is_muted = muted
	is_ambient_enabled = ambient_enabled
	if _vol_slider != null:
		_vol_slider.value = current_volume * 100.0
	if _mute_toggle != null:
		_mute_toggle.button_pressed = is_muted
	if _ambient_toggle != null:
		_ambient_toggle.button_pressed = is_ambient_enabled
	if _forfeit_confirm_box != null:
		_forfeit_confirm_box.visible = false
	if _reset_confirm_box != null:
		_reset_confirm_box.visible = false
	_refresh_selection_visuals()
	_syncing = false
	visible = true


func close_panel() -> void:
	if _forfeit_confirm_box != null:
		_forfeit_confirm_box.visible = false
	if _reset_confirm_box != null:
		_reset_confirm_box.visible = false
	visible = false
	closed.emit()


func _build_ui() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.09, 0.12, 0.97)
	style.border_color = Color(0.31, 0.94, 0.78, 0.88)
	style.set_border_width_all(2)
	style.set_corner_radius_all(18)
	style.set_content_margin_all(26)
	add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	add_child(vbox)

	# Title row
	var title_row := HBoxContainer.new()
	var title := Label.new()
	title.text = "GAME SETTINGS"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 54)
	title.add_theme_color_override("font_color", Color(0.31, 0.94, 0.78))
	title_row.add_child(title)

	var close_x := Button.new()
	close_x.text = "CLOSE"
	close_x.custom_minimum_size = Vector2(180, 72)
	close_x.focus_mode = Control.FOCUS_NONE
	close_x.add_theme_font_size_override("font_size", 40)
	close_x.pressed.connect(close_panel)
	title_row.add_child(close_x)
	vbox.add_child(title_row)

	# 1. Volume Controls
	var vol_header := HBoxContainer.new()
	var vol_title := Label.new()
	vol_title.text = "SFX Volume"
	vol_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vol_title.add_theme_font_size_override("font_size", 44)
	vol_header.add_child(vol_title)

	_vol_label = Label.new()
	_vol_label.text = "100%"
	_vol_label.add_theme_font_size_override("font_size", 44)
	_vol_label.add_theme_color_override("font_color", Color(0.31, 0.94, 0.78))
	vol_header.add_child(_vol_label)
	vbox.add_child(vol_header)

	_vol_slider = HSlider.new()
	_vol_slider.min_value = 0.0
	_vol_slider.max_value = 100.0
	_vol_slider.step = 5.0
	_vol_slider.value = 100.0
	_vol_slider.custom_minimum_size = Vector2(0, 48)
	_vol_slider.value_changed.connect(_on_volume_changed)
	vbox.add_child(_vol_slider)

	_mute_toggle = CheckButton.new()
	_mute_toggle.text = "Mute Audio"
	_mute_toggle.focus_mode = Control.FOCUS_NONE
	_mute_toggle.add_theme_font_size_override("font_size", 42)
	_mute_toggle.toggled.connect(_on_mute_toggled)
	vbox.add_child(_mute_toggle)

	_ambient_toggle = CheckButton.new()
	_ambient_toggle.text = "Ambient Space Lounge"
	_ambient_toggle.focus_mode = Control.FOCUS_NONE
	_ambient_toggle.add_theme_font_size_override("font_size", 40)
	_ambient_toggle.toggled.connect(_on_ambient_toggled)
	vbox.add_child(_ambient_toggle)

	var sep1 := HSeparator.new()
	vbox.add_child(sep1)
	_ingame_nodes.append(sep1)

	# 2. Game Restart (Mode + Player Count + Single-Click Restart)
	var mode_heading := Label.new()
	mode_heading.text = "New Game Mode"
	mode_heading.add_theme_font_size_override("font_size", 44)
	vbox.add_child(mode_heading)
	_ingame_nodes.append(mode_heading)

	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 10)
	_mode_buttons.clear()
	for i in range(MODE_LABELS.size()):
		var btn := Button.new()
		btn.text = MODE_LABELS[i]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 78)
		btn.focus_mode = Control.FOCUS_NONE
		btn.toggle_mode = true
		btn.add_theme_font_size_override("font_size", 38)
		var mode_idx: int = i
		btn.pressed.connect(func() -> void: _select_mode(mode_idx))
		mode_row.add_child(btn)
		_mode_buttons.append(btn)
	vbox.add_child(mode_row)
	_ingame_nodes.append(mode_row)

	_player_row = HBoxContainer.new()
	_player_row.add_theme_constant_override("separation", 12)
	var p_lbl := Label.new()
	p_lbl.text = "Players"
	p_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_lbl.add_theme_font_size_override("font_size", 44)
	_player_row.add_child(p_lbl)

	_p1_btn = Button.new()
	_p1_btn.text = "1P (vs AI)"
	_p1_btn.custom_minimum_size = Vector2(260, 76)
	_p1_btn.focus_mode = Control.FOCUS_NONE
	_p1_btn.toggle_mode = true
	_p1_btn.add_theme_font_size_override("font_size", 38)
	_p1_btn.pressed.connect(func() -> void: _select_vs_ai(true))
	_player_row.add_child(_p1_btn)

	_p2_btn = Button.new()
	_p2_btn.text = "2P (Local)"
	_p2_btn.custom_minimum_size = Vector2(260, 76)
	_p2_btn.focus_mode = Control.FOCUS_NONE
	_p2_btn.toggle_mode = true
	_p2_btn.add_theme_font_size_override("font_size", 38)
	_p2_btn.pressed.connect(func() -> void: _select_vs_ai(false))
	_player_row.add_child(_p2_btn)
	vbox.add_child(_player_row)
	_ingame_nodes.append(_player_row)

	var restart_btn := Button.new()
	restart_btn.text = "RESTART GAME"
	restart_btn.custom_minimum_size = Vector2(0, 88)
	restart_btn.focus_mode = Control.FOCUS_NONE
	restart_btn.add_theme_font_size_override("font_size", 48)
	var restart_style := StyleBoxFlat.new()
	restart_style.bg_color = Color(0.14, 0.42, 0.34, 0.95)
	restart_style.border_color = Color(0.31, 0.94, 0.78, 0.95)
	restart_style.set_border_width_all(2)
	restart_style.set_corner_radius_all(10)
	restart_btn.add_theme_stylebox_override("normal", restart_style)
	restart_btn.add_theme_stylebox_override("hover", restart_style)
	restart_btn.pressed.connect(_on_restart_pressed)
	vbox.add_child(restart_btn)
	_ingame_nodes.append(restart_btn)

	var sep2 := HSeparator.new()
	vbox.add_child(sep2)
	_ingame_nodes.append(sep2)

	# 3. Shop, Trophies & Sandbox buttons (in-game only)
	var meta_row := HBoxContainer.new()
	meta_row.add_theme_constant_override("separation", 14)

	var skills_btn := Button.new()
	skills_btn.text = "SHOP"
	skills_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skills_btn.custom_minimum_size = Vector2(0, 78)
	skills_btn.focus_mode = Control.FOCUS_NONE
	skills_btn.add_theme_font_size_override("font_size", 40)
	var skills_style := StyleBoxFlat.new()
	skills_style.bg_color = Color(0.08, 0.22, 0.24, 0.95)
	skills_style.border_color = Color(0.31, 0.94, 0.78, 0.88)
	skills_style.set_border_width_all(2)
	skills_style.set_corner_radius_all(10)
	skills_btn.add_theme_stylebox_override("normal", skills_style)
	skills_btn.add_theme_stylebox_override("hover", skills_style)
	skills_btn.pressed.connect(_on_skills_pressed)
	meta_row.add_child(skills_btn)

	var trophies_btn := Button.new()
	trophies_btn.text = "TROPHIES"
	trophies_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trophies_btn.custom_minimum_size = Vector2(0, 78)
	trophies_btn.focus_mode = Control.FOCUS_NONE
	trophies_btn.add_theme_font_size_override("font_size", 40)
	var trophies_style := StyleBoxFlat.new()
	trophies_style.bg_color = Color(0.18, 0.15, 0.06, 0.95)
	trophies_style.border_color = Color(1.0, 0.84, 0.30, 0.90)
	trophies_style.set_border_width_all(2)
	trophies_style.set_corner_radius_all(10)
	trophies_btn.add_theme_stylebox_override("normal", trophies_style)
	trophies_btn.add_theme_stylebox_override("hover", trophies_style)
	trophies_btn.add_theme_color_override("font_color", Color(1.0, 0.96, 0.80))
	trophies_btn.pressed.connect(_on_trophies_pressed)
	meta_row.add_child(trophies_btn)

	vbox.add_child(meta_row)
	_ingame_nodes.append(meta_row)

	var sandbox_btn := Button.new()
	sandbox_btn.text = "TOY SANDBOX SETTINGS"
	sandbox_btn.custom_minimum_size = Vector2(0, 76)
	sandbox_btn.focus_mode = Control.FOCUS_NONE
	sandbox_btn.add_theme_font_size_override("font_size", 40)
	sandbox_btn.pressed.connect(_on_sandbox_pressed)
	vbox.add_child(sandbox_btn)
	_ingame_nodes.append(sandbox_btn)

	# 3b. Save & Start Screen + Forfeit active game (in-game only)
	var sep_forfeit := HSeparator.new()
	vbox.add_child(sep_forfeit)
	_ingame_nodes.append(sep_forfeit)

	var save_return_btn := Button.new()
	save_return_btn.text = "SAVE & START SCREEN"
	save_return_btn.custom_minimum_size = Vector2(0, 78)
	save_return_btn.focus_mode = Control.FOCUS_NONE
	save_return_btn.add_theme_font_size_override("font_size", 38)
	var save_ret_style := StyleBoxFlat.new()
	save_ret_style.bg_color = Color(0.08, 0.16, 0.22, 0.95)
	save_ret_style.border_color = Color(0.42, 0.78, 0.92, 0.86)
	save_ret_style.set_border_width_all(2)
	save_ret_style.set_corner_radius_all(10)
	save_return_btn.add_theme_stylebox_override("normal", save_ret_style)
	save_return_btn.add_theme_stylebox_override("hover", save_ret_style)
	save_return_btn.add_theme_color_override("font_color", Color(0.90, 0.97, 1.0))
	save_return_btn.pressed.connect(_on_return_to_start_pressed)
	vbox.add_child(save_return_btn)
	_ingame_nodes.append(save_return_btn)

	_forfeit_btn = Button.new()
	_forfeit_btn.text = "FORFEIT GAME"
	_forfeit_btn.custom_minimum_size = Vector2(0, 76)
	_forfeit_btn.focus_mode = Control.FOCUS_NONE
	_forfeit_btn.add_theme_font_size_override("font_size", 38)
	var forfeit_style := StyleBoxFlat.new()
	forfeit_style.bg_color = Color(0.24, 0.08, 0.09, 0.94)
	forfeit_style.border_color = Color(0.96, 0.42, 0.36, 0.88)
	forfeit_style.set_border_width_all(2)
	forfeit_style.set_corner_radius_all(10)
	_forfeit_btn.add_theme_stylebox_override("normal", forfeit_style)
	_forfeit_btn.add_theme_stylebox_override("hover", forfeit_style)
	_forfeit_btn.add_theme_color_override("font_color", Color(1.0, 0.86, 0.84))
	_forfeit_btn.pressed.connect(_on_forfeit_clicked)
	vbox.add_child(_forfeit_btn)
	_ingame_nodes.append(_forfeit_btn)

	_forfeit_confirm_box = VBoxContainer.new()
	_forfeit_confirm_box.add_theme_constant_override("separation", 12)
	_forfeit_confirm_box.visible = false
	var forfeit_warn := Label.new()
	forfeit_warn.text = "End current game and return to Start Screen?"
	forfeit_warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	forfeit_warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	forfeit_warn.add_theme_font_size_override("font_size", 32)
	forfeit_warn.add_theme_color_override("font_color", Color(1.0, 0.78, 0.42))
	_forfeit_confirm_box.add_child(forfeit_warn)

	var forfeit_confirm_row := HBoxContainer.new()
	forfeit_confirm_row.add_theme_constant_override("separation", 14)
	var cancel_forfeit := Button.new()
	cancel_forfeit.text = "CANCEL"
	cancel_forfeit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_forfeit.custom_minimum_size = Vector2(0, 74)
	cancel_forfeit.focus_mode = Control.FOCUS_NONE
	cancel_forfeit.add_theme_font_size_override("font_size", 36)
	cancel_forfeit.pressed.connect(func() -> void: _forfeit_confirm_box.visible = false)
	forfeit_confirm_row.add_child(cancel_forfeit)

	var confirm_forfeit := Button.new()
	confirm_forfeit.text = "FORFEIT"
	confirm_forfeit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirm_forfeit.custom_minimum_size = Vector2(0, 74)
	confirm_forfeit.focus_mode = Control.FOCUS_NONE
	confirm_forfeit.add_theme_font_size_override("font_size", 36)
	var forfeit_confirm_style := StyleBoxFlat.new()
	forfeit_confirm_style.bg_color = Color(0.54, 0.14, 0.14, 0.98)
	forfeit_confirm_style.border_color = Color(1.0, 0.50, 0.42, 1.0)
	forfeit_confirm_style.set_border_width_all(2)
	forfeit_confirm_style.set_corner_radius_all(10)
	confirm_forfeit.add_theme_stylebox_override("normal", forfeit_confirm_style)
	confirm_forfeit.add_theme_stylebox_override("hover", forfeit_confirm_style)
	confirm_forfeit.pressed.connect(_on_forfeit_confirmed)
	forfeit_confirm_row.add_child(confirm_forfeit)
	_forfeit_confirm_box.add_child(forfeit_confirm_row)
	vbox.add_child(_forfeit_confirm_box)

	# 4. Reset Progression (Start Screen mode only, guarded by confirmation)
	var sep_start := HSeparator.new()
	vbox.add_child(sep_start)
	_start_only_nodes.append(sep_start)

	_reset_btn = Button.new()
	_reset_btn.text = "RESET PROGRESSION"
	_reset_btn.custom_minimum_size = Vector2(0, 80)
	_reset_btn.focus_mode = Control.FOCUS_NONE
	_reset_btn.add_theme_font_size_override("font_size", 40)
	var reset_style := StyleBoxFlat.new()
	reset_style.bg_color = Color(0.24, 0.08, 0.09, 0.94)
	reset_style.border_color = Color(0.96, 0.42, 0.36, 0.88)
	reset_style.set_border_width_all(2)
	reset_style.set_corner_radius_all(10)
	_reset_btn.add_theme_stylebox_override("normal", reset_style)
	_reset_btn.add_theme_stylebox_override("hover", reset_style)
	_reset_btn.add_theme_color_override("font_color", Color(1.0, 0.86, 0.84))
	_reset_btn.pressed.connect(_on_reset_progression_clicked)
	vbox.add_child(_reset_btn)
	_start_only_nodes.append(_reset_btn)

	_reset_confirm_box = VBoxContainer.new()
	_reset_confirm_box.add_theme_constant_override("separation", 12)
	_reset_confirm_box.visible = false
	var warn_lbl := Label.new()
	warn_lbl.text = "Reset all Credits, Skills, Trophies, Stats, and saved match?"
	warn_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warn_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	warn_lbl.add_theme_font_size_override("font_size", 32)
	warn_lbl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.42))
	_reset_confirm_box.add_child(warn_lbl)

	var confirm_row := HBoxContainer.new()
	confirm_row.add_theme_constant_override("separation", 14)
	var cancel_reset := Button.new()
	cancel_reset.text = "CANCEL"
	cancel_reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_reset.custom_minimum_size = Vector2(0, 74)
	cancel_reset.focus_mode = Control.FOCUS_NONE
	cancel_reset.add_theme_font_size_override("font_size", 36)
	cancel_reset.pressed.connect(func() -> void: _reset_confirm_box.visible = false)
	confirm_row.add_child(cancel_reset)

	var confirm_reset := Button.new()
	confirm_reset.text = "CONFIRM RESET"
	confirm_reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirm_reset.custom_minimum_size = Vector2(0, 74)
	confirm_reset.focus_mode = Control.FOCUS_NONE
	confirm_reset.add_theme_font_size_override("font_size", 36)
	var confirm_style := StyleBoxFlat.new()
	confirm_style.bg_color = Color(0.54, 0.14, 0.14, 0.98)
	confirm_style.border_color = Color(1.0, 0.50, 0.42, 1.0)
	confirm_style.set_border_width_all(2)
	confirm_style.set_corner_radius_all(10)
	confirm_reset.add_theme_stylebox_override("normal", confirm_style)
	confirm_reset.add_theme_stylebox_override("hover", confirm_style)
	confirm_reset.pressed.connect(_on_reset_progression_confirmed)
	confirm_row.add_child(confirm_reset)
	_reset_confirm_box.add_child(confirm_row)
	vbox.add_child(_reset_confirm_box)

	_refresh_selection_visuals()


func _select_mode(mode_idx: int) -> void:
	selected_mode = mode_idx
	_refresh_selection_visuals()


func _select_vs_ai(vs_ai_val: bool) -> void:
	selected_vs_ai = vs_ai_val
	_refresh_selection_visuals()


func set_start_screen_mode(enabled: bool) -> void:
	start_screen_mode = enabled
	_refresh_selection_visuals()


func _refresh_selection_visuals() -> void:
	for node in _ingame_nodes:
		if node != null:
			node.visible = not start_screen_mode
	for node in _start_only_nodes:
		if node != null:
			node.visible = start_screen_mode
	if start_screen_mode and _forfeit_confirm_box != null:
		_forfeit_confirm_box.visible = false
	if not start_screen_mode and _reset_confirm_box != null:
		_reset_confirm_box.visible = false
	for i in range(_mode_buttons.size()):
		_mode_buttons[i].button_pressed = (i == selected_mode)
	if _p1_btn != null:
		_p1_btn.button_pressed = selected_vs_ai
	if _p2_btn != null:
		_p2_btn.button_pressed = not selected_vs_ai
	if _player_row != null:
		# Player count applies to 8-Ball (1) and 9-Ball (2)
		_player_row.visible = (not start_screen_mode) and (selected_mode == 1 or selected_mode == 2)
	if _vol_label != null:
		_vol_label.text = "MUTED" if is_muted else ("%d%%" % int(roundf(current_volume * 100.0)))


func _on_volume_changed(val: float) -> void:
	if _syncing:
		return
	current_volume = clampf(val / 100.0, 0.0, 1.0)
	_refresh_selection_visuals()
	volume_changed.emit(current_volume, is_muted)


func _on_mute_toggled(toggled: bool) -> void:
	if _syncing:
		return
	is_muted = toggled
	_refresh_selection_visuals()
	volume_changed.emit(current_volume, is_muted)


func _on_ambient_toggled(toggled: bool) -> void:
	if _syncing:
		return
	is_ambient_enabled = toggled
	ambient_toggled.emit(is_ambient_enabled)


func _on_restart_pressed() -> void:
	visible = false
	restart_requested.emit(selected_mode, selected_vs_ai)
	closed.emit()


func _on_skills_pressed() -> void:
	visible = false
	closed.emit()
	skills_requested.emit()


func _on_trophies_pressed() -> void:
	visible = false
	closed.emit()
	trophies_requested.emit()


func _on_sandbox_pressed() -> void:
	visible = false
	closed.emit()
	sandbox_requested.emit()


func _on_return_to_start_pressed() -> void:
	visible = false
	closed.emit()
	return_to_start_requested.emit()


func _on_forfeit_clicked() -> void:
	if _forfeit_confirm_box != null:
		_forfeit_confirm_box.visible = not _forfeit_confirm_box.visible


func _on_forfeit_confirmed() -> void:
	if _forfeit_confirm_box != null:
		_forfeit_confirm_box.visible = false
	forfeit_requested.emit()
	close_panel()


func _on_reset_progression_clicked() -> void:
	if _reset_confirm_box != null:
		_reset_confirm_box.visible = not _reset_confirm_box.visible


func _on_reset_progression_confirmed() -> void:
	if _reset_confirm_box != null:
		_reset_confirm_box.visible = false
	reset_progression_requested.emit()
	close_panel()
