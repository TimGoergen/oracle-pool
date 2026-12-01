class_name SpinDialog
extends PanelContainer

## Modal English / Cue-Spin dialog opened from the footer SpinWidget.
## Presents a large cue-ball face with fine concentric rings and axis ticks
## for precise tip-offset placement.

signal spin_changed(offset: Vector2)
signal closed

var _spin_pad: SpinWidget
var _readout_label: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func open_dialog(current_offset: Vector2, current_safe_radius: float) -> void:
	if _spin_pad != null:
		_spin_pad.set_safe_radius(current_safe_radius)
		_spin_pad.set_spin_offset(current_offset)
	_refresh_readout(current_offset)
	visible = true


func close_dialog() -> void:
	visible = false
	closed.emit()


func set_safe_radius(new_radius: float) -> void:
	if _spin_pad != null:
		_spin_pad.set_safe_radius(new_radius)


func set_pad_size(pad_px: float) -> void:
	if _spin_pad != null:
		var clamped: float = clampf(pad_px, 420.0, 760.0)
		_spin_pad.custom_minimum_size = Vector2(clamped, clamped)


func _build_ui() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.09, 0.12, 0.97)
	style.border_color = Color(0.31, 0.94, 0.78, 0.88)
	style.set_border_width_all(2)
	style.set_corner_radius_all(20)
	style.set_content_margin_all(28)
	add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	add_child(vbox)

	var title := Label.new()
	title.text = "ENGLISH / CUE SPIN"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.31, 0.94, 0.78))
	vbox.add_child(title)

	var hint := Label.new()
	hint.text = "Drag anywhere on the ball to steer tip offset"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 20)
	hint.add_theme_color_override("font_color", Color(0.76, 0.84, 0.88))
	vbox.add_child(hint)

	_spin_pad = SpinWidget.new()
	_spin_pad.dialog_mode = false
	_spin_pad.show_fine_grid = true
	_spin_pad.relative_drag = true
	_spin_pad.custom_minimum_size = Vector2(700.0, 700.0)
	_spin_pad.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_spin_pad.spin_changed.connect(_on_pad_spin_changed)
	vbox.add_child(_spin_pad)

	_readout_label = Label.new()
	_readout_label.text = "CENTER (0%, 0%)"
	_readout_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_readout_label.add_theme_font_size_override("font_size", 22)
	_readout_label.add_theme_color_override("font_color", Color(0.92, 0.96, 0.94))
	vbox.add_child(_readout_label)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 16)
	vbox.add_child(btn_row)

	var reset_btn := Button.new()
	reset_btn.text = "CENTER"
	reset_btn.custom_minimum_size = Vector2(0.0, 62.0)
	reset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_btn.focus_mode = Control.FOCUS_NONE
	reset_btn.add_theme_font_size_override("font_size", 24)
	reset_btn.pressed.connect(_on_reset_pressed)
	btn_row.add_child(reset_btn)

	var done_btn := Button.new()
	done_btn.text = "DONE"
	done_btn.custom_minimum_size = Vector2(0.0, 62.0)
	done_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	done_btn.focus_mode = Control.FOCUS_NONE
	done_btn.add_theme_font_size_override("font_size", 24)
	var done_style := StyleBoxFlat.new()
	done_style.bg_color = Color(0.16, 0.44, 0.36, 0.98)
	done_style.border_color = Color(0.31, 0.94, 0.78, 0.95)
	done_style.set_border_width_all(2)
	done_style.set_corner_radius_all(12)
	done_btn.add_theme_stylebox_override("normal", done_style)
	done_btn.add_theme_stylebox_override("hover", done_style)
	done_btn.add_theme_stylebox_override("pressed", done_style)
	done_btn.pressed.connect(close_dialog)
	btn_row.add_child(done_btn)


func _on_pad_spin_changed(offset: Vector2) -> void:
	_refresh_readout(offset)
	spin_changed.emit(offset)


func _on_reset_pressed() -> void:
	if _spin_pad != null:
		_spin_pad.reset_spin()


func _refresh_readout(offset: Vector2) -> void:
	if _readout_label == null:
		return
	if offset.length() < 0.01:
		_readout_label.text = "CENTER (0%, 0%)"
		return
	var v_dir: String = "TOP" if offset.y >= 0.0 else "DRAW"
	var h_dir: String = "RIGHT" if offset.x >= 0.0 else "LEFT"
	_readout_label.text = "%s %.0f%%   •   %s %.0f%%" % [
		v_dir, absf(offset.y) * 100.0,
		h_dir, absf(offset.x) * 100.0,
	]
