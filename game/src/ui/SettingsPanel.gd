class_name SettingsPanel
extends PanelContainer

## Modal Settings screen opened from the bottom-right rack/cues button.
## Contains Volume controls, Game Restart (mode + player count -> single-click restart),
## and Sandbox access.

signal closed
signal sandbox_requested
signal restart_requested(game_mode: int, vs_ai: bool)
signal volume_changed(volume_linear: float, muted: bool)

const MODE_LABELS: Array[String] = ["SOLO", "8-BALL", "9-BALL", "ARCADE"]

var selected_mode: int = 0
var selected_vs_ai: bool = true
var current_volume: float = 1.0
var is_muted: bool = false
var start_screen_mode: bool = false

var _mode_buttons: Array[Button] = []
var _p1_btn: Button
var _p2_btn: Button
var _player_row: HBoxContainer
var _vol_slider: HSlider
var _vol_label: Label
var _mute_toggle: CheckButton
var _ingame_nodes: Array[Control] = []
var _syncing: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func open_panel(mode: int, vs_ai: bool, vol: float = 1.0, muted: bool = false) -> void:
	_syncing = true
	selected_mode = mode
	selected_vs_ai = vs_ai
	current_volume = clampf(vol, 0.0, 1.0)
	is_muted = muted
	if _vol_slider != null:
		_vol_slider.value = current_volume * 100.0
	if _mute_toggle != null:
		_mute_toggle.button_pressed = is_muted
	_refresh_selection_visuals()
	_syncing = false
	visible = true


func close_panel() -> void:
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
	vbox.add_theme_constant_override("separation", 20)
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

	# 3. Sandbox button
	var sandbox_btn := Button.new()
	sandbox_btn.text = "TOY SANDBOX SETTINGS"
	sandbox_btn.custom_minimum_size = Vector2(0, 82)
	sandbox_btn.focus_mode = Control.FOCUS_NONE
	sandbox_btn.add_theme_font_size_override("font_size", 44)
	sandbox_btn.pressed.connect(_on_sandbox_pressed)
	vbox.add_child(sandbox_btn)
	_ingame_nodes.append(sandbox_btn)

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


func _on_restart_pressed() -> void:
	visible = false
	restart_requested.emit(selected_mode, selected_vs_ai)
	closed.emit()


func _on_sandbox_pressed() -> void:
	visible = false
	closed.emit()
	sandbox_requested.emit()
