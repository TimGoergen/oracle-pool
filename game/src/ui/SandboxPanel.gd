class_name SandboxPanel
extends PanelContainer

## Toy Sandbox / Quick-Upgrade Panel (Section 3.4).
## Live-updates foresight length, bounce depth limit, Vibrio safe tip radius,
## strike max power, and precision assist snap without resetting table state.

signal closed
signal fill_charge_requested
signal grant_credits_requested(amount: int)

const BOUNCE_CHOICES: Array[int] = [0, 1, 2, 3, 5, -1] # -1 = Unlimited
const SANDBOX_CREDIT_GRANT: int = 1000
const DEFAULT_NOTICE_TEXT: String = "Sandbox pauses Credit rewards for the active rack."

var _upgrade_data: UpgradeData = null
var _bounce_idx: int = 2
var _syncing_ui: bool = false

var _notice_label: Label
var _length_slider: HSlider
var _length_val_label: Label
var _bounce_val_label: Label
var _spin_slider: HSlider
var _spin_val_label: Label
var _power_slider: HSlider
var _power_val_label: Label
var _snap_toggle: CheckButton


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func bind_upgrade_data(data: UpgradeData) -> void:
	_upgrade_data = data
	if is_node_ready():
		sync_from_upgrade_data()


func open_panel() -> void:
	if _upgrade_data != null:
		sync_from_upgrade_data()
	if _notice_label != null:
		_notice_label.text = DEFAULT_NOTICE_TEXT
		_notice_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.34))
	visible = true


func set_status_feedback(msg: String) -> void:
	if _notice_label != null and msg != "":
		_notice_label.text = msg
		_notice_label.add_theme_color_override("font_color", Color(0.31, 0.94, 0.78))


func close_panel() -> void:
	visible = false
	closed.emit()


func sync_from_upgrade_data() -> void:
	if _upgrade_data == null or _length_slider == null:
		return
	_syncing_ui = true
	_length_slider.value = _upgrade_data.get_foresight_length_m()
	_spin_slider.value = _upgrade_data.get_vibrio_safe_radius() * 100.0
	_power_slider.value = _upgrade_data.get_max_strike_power_mps()
	_snap_toggle.button_pressed = _upgrade_data.is_precision_snap_enabled()

	var current_bounces: int = _upgrade_data.get_bounce_limit()
	_bounce_idx = BOUNCE_CHOICES.find(current_bounces)
	if _bounce_idx == -1:
		_bounce_idx = 2

	_refresh_labels()
	_syncing_ui = false


func _build_ui() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.09, 0.12, 0.96)
	style.border_color = Color(0.31, 0.94, 0.78, 0.85)
	style.set_border_width_all(2)
	style.set_corner_radius_all(16)
	style.set_content_margin_all(24)
	add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	add_child(vbox)

	var title := Label.new()
	title.text = "TOY SANDBOX CONTROL PANEL"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", Color(0.31, 0.94, 0.78))
	vbox.add_child(title)

	_notice_label = Label.new()
	_notice_label.text = DEFAULT_NOTICE_TEXT
	_notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice_label.add_theme_font_size_override("font_size", 30)
	_notice_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.34))
	vbox.add_child(_notice_label)

	# 1. Foresight Line Length
	var len_row := _make_slider_row("Foresight Line Length", 0.5, 4.5, 0.1, 2.2)
	_length_slider = len_row["slider"]
	_length_val_label = len_row["label"]
	_length_slider.value_changed.connect(_on_any_control_changed)
	vbox.add_child(len_row["container"])

	# 2. Bounce Depth Limit (< N Bounces >)
	var bounce_box := HBoxContainer.new()
	bounce_box.add_theme_constant_override("separation", 12)
	var bounce_title := Label.new()
	bounce_title.text = "Bounce Depth Limit"
	bounce_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bounce_title.add_theme_font_size_override("font_size", 38)
	bounce_box.add_child(bounce_title)

	var prev_btn := Button.new()
	prev_btn.text = " < "
	prev_btn.custom_minimum_size = Vector2(76, 68)
	prev_btn.add_theme_font_size_override("font_size", 38)
	prev_btn.pressed.connect(func() -> void: _step_bounce(-1))
	bounce_box.add_child(prev_btn)

	_bounce_val_label = Label.new()
	_bounce_val_label.custom_minimum_size = Vector2(240, 0)
	_bounce_val_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bounce_val_label.add_theme_font_size_override("font_size", 38)
	bounce_box.add_child(_bounce_val_label)

	var next_btn := Button.new()
	next_btn.text = " > "
	next_btn.custom_minimum_size = Vector2(76, 68)
	next_btn.add_theme_font_size_override("font_size", 38)
	next_btn.pressed.connect(func() -> void: _step_bounce(1))
	bounce_box.add_child(next_btn)
	vbox.add_child(bounce_box)

	# 3. Vibrio Spin Offset (35% - 92% R)
	var spin_row := _make_slider_row("Vibrio Spin Offset", 35.0, 92.0, 1.0, 65.0)
	_spin_slider = spin_row["slider"]
	_spin_val_label = spin_row["label"]
	_spin_slider.value_changed.connect(_on_any_control_changed)
	vbox.add_child(spin_row["container"])

	# 4. Strike Max Power (6.0 - 11.5 m/s)
	var power_row := _make_slider_row("Strike Max Power", 6.0, 11.5, 0.25, 8.5)
	_power_slider = power_row["slider"]
	_power_val_label = power_row["label"]
	_power_slider.value_changed.connect(_on_any_control_changed)
	vbox.add_child(power_row["container"])

	# 5. Precision Assist Snap
	_snap_toggle = CheckButton.new()
	_snap_toggle.text = "Precision Assist Snap"
	_snap_toggle.add_theme_font_size_override("font_size", 38)
	_snap_toggle.toggled.connect(func(_v: bool) -> void: _on_any_control_changed(0.0))
	vbox.add_child(_snap_toggle)

	# 5b. Quick Sandbox Skill Testing Controls (Fill Charge + Grant Credits)
	var test_row := HBoxContainer.new()
	test_row.add_theme_constant_override("separation", 16)

	var fill_btn := Button.new()
	fill_btn.text = "Fill Charge (150)"
	fill_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fill_btn.custom_minimum_size = Vector2(0, 74)
	fill_btn.focus_mode = Control.FOCUS_NONE
	fill_btn.add_theme_font_size_override("font_size", 34)
	var fill_style := StyleBoxFlat.new()
	fill_style.bg_color = Color(0.10, 0.32, 0.30, 0.95)
	fill_style.border_color = Color(0.31, 0.94, 0.78, 0.92)
	fill_style.set_border_width_all(2)
	fill_style.set_corner_radius_all(10)
	fill_btn.add_theme_stylebox_override("normal", fill_style)
	fill_btn.add_theme_stylebox_override("hover", fill_style)
	fill_btn.pressed.connect(func() -> void: fill_charge_requested.emit())
	test_row.add_child(fill_btn)

	var grant_btn := Button.new()
	grant_btn.text = "+1,000 Credits"
	grant_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grant_btn.custom_minimum_size = Vector2(0, 74)
	grant_btn.focus_mode = Control.FOCUS_NONE
	grant_btn.add_theme_font_size_override("font_size", 34)
	var grant_style := StyleBoxFlat.new()
	grant_style.bg_color = Color(0.28, 0.22, 0.08, 0.95)
	grant_style.border_color = Color(1.0, 0.84, 0.30, 0.95)
	grant_style.set_border_width_all(2)
	grant_style.set_corner_radius_all(10)
	grant_btn.add_theme_stylebox_override("normal", grant_style)
	grant_btn.add_theme_stylebox_override("hover", grant_style)
	grant_btn.add_theme_color_override("font_color", Color(1.0, 0.94, 0.74))
	grant_btn.pressed.connect(func() -> void: grant_credits_requested.emit(SANDBOX_CREDIT_GRANT))
	test_row.add_child(grant_btn)
	vbox.add_child(test_row)

	# 6. Action buttons
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 16)
	var reset_btn := Button.new()
	reset_btn.text = "Reset Standard"
	reset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_btn.custom_minimum_size = Vector2(0, 78)
	reset_btn.add_theme_font_size_override("font_size", 38)
	reset_btn.pressed.connect(_on_reset_pressed)
	btn_row.add_child(reset_btn)

	var close_btn := Button.new()
	close_btn.text = "Close Sandbox"
	close_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_btn.custom_minimum_size = Vector2(0, 78)
	close_btn.add_theme_font_size_override("font_size", 38)
	close_btn.pressed.connect(close_panel)
	btn_row.add_child(close_btn)
	vbox.add_child(btn_row)

	_refresh_labels()


func _make_slider_row(label_text: String, min_v: float, max_v: float, step_v: float, init_v: float) -> Dictionary:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 6)

	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = label_text
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 38)
	header.add_child(title)

	var val_lbl := Label.new()
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.add_theme_font_size_override("font_size", 38)
	val_lbl.add_theme_color_override("font_color", Color(0.31, 0.94, 0.78))
	header.add_child(val_lbl)
	row.add_child(header)

	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step_v
	slider.value = init_v
	slider.custom_minimum_size = Vector2(0, 36)
	row.add_child(slider)

	return {"container": row, "slider": slider, "label": val_lbl}


func _step_bounce(delta: int) -> void:
	_bounce_idx = posmod(_bounce_idx + delta, BOUNCE_CHOICES.size())
	_on_any_control_changed(0.0)


func _on_any_control_changed(_value: float) -> void:
	if _syncing_ui:
		return
	_refresh_labels()
	if _upgrade_data != null:
		_upgrade_data.set_sandbox_values(
			_length_slider.value,
			BOUNCE_CHOICES[_bounce_idx],
			_spin_slider.value / 100.0,
			_power_slider.value,
			_snap_toggle.button_pressed
		)


func _on_reset_pressed() -> void:
	if _upgrade_data != null:
		_upgrade_data.reset_to_standard()
		sync_from_upgrade_data()


func _refresh_labels() -> void:
	if _length_val_label != null:
		_length_val_label.text = "%.1fm" % _length_slider.value
	if _bounce_val_label != null:
		var b: int = BOUNCE_CHOICES[_bounce_idx]
		_bounce_val_label.text = "Unlimited" if b < 0 else ("%d Bounce%s" % [b, "" if b == 1 else "s"])
	if _spin_val_label != null:
		_spin_val_label.text = "%.0f%% R" % _spin_slider.value
	if _power_val_label != null:
		_power_val_label.text = "%.1f m/s" % _power_slider.value
