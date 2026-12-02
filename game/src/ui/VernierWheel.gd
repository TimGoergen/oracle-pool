class_name VernierWheel
extends Control

## Spring-Centered Fine-Tune Lever HUD widget.
## Vertical drag leans the lever handle up or down from center to apply slow,
## proportional fine-aim rotation; releasing springs the handle back to center.

signal fine_aim_delta(delta_rad: float)
signal vernier_drag_ended

const MAX_DEFLECT_PX: float = 68.0
const DEADZONE: float = 0.05
const RETURN_SPEED: float = 14.0
const MAX_TILT_RAD: float = 0.56 # ~32 deg visual lean up/down

@export var deg_per_100px: float = 0.12

var _is_dragging: bool = false
var _active_touch_idx: int = -1
var _drag_origin_y: float = 0.0
var lever_deflection: float = 0.0 # -1.0 (leaned up) .. 0.0 (center) .. +1.0 (leaned down)
var _session_delta_deg: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(150.0, 220.0)


func set_deg_per_100px(new_ratio: float) -> void:
	deg_per_100px = clampf(new_ratio, 0.02, 2.0)
	queue_redraw()


func _process(delta: float) -> void:
	if _is_dragging:
		var mag: float = absf(lever_deflection)
		if mag > DEADZONE:
			var norm: float = (mag - DEADZONE) / (1.0 - DEADZONE)
			var curved: float = pow(norm, 1.65)
			var max_deg_per_sec: float = deg_per_100px * 6.0
			var delta_deg: float = signf(lever_deflection) * curved * max_deg_per_sec * delta
			_session_delta_deg += delta_deg
			fine_aim_delta.emit(deg_to_rad(delta_deg))
			queue_redraw()
	elif absf(lever_deflection) > 0.0:
		lever_deflection = lerpf(lever_deflection, 0.0, minf(1.0, delta * RETURN_SPEED))
		if absf(lever_deflection) < 0.005:
			lever_deflection = 0.0
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event
		if touch.pressed and _active_touch_idx == -1:
			_active_touch_idx = touch.index
			_begin_drag(touch.position.y)
			accept_event()
		elif not touch.pressed and touch.index == _active_touch_idx:
			_active_touch_idx = -1
			_end_drag()
			accept_event()
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event
		if _is_dragging and drag.index == _active_touch_idx:
			_step_drag(drag.position.y)
			accept_event()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_begin_drag(mb.position.y)
			else:
				_end_drag()
			accept_event()
	elif event is InputEventMouseMotion:
		if _is_dragging:
			_step_drag(event.position.y)
			accept_event()


func _begin_drag(y_pos: float) -> void:
	_is_dragging = true
	_drag_origin_y = y_pos
	lever_deflection = 0.0
	_session_delta_deg = 0.0
	queue_redraw()


func _step_drag(y_pos: float) -> void:
	var offset_y: float = y_pos - _drag_origin_y
	lever_deflection = clampf(offset_y / MAX_DEFLECT_PX, -1.0, 1.0)
	queue_redraw()


func _end_drag() -> void:
	_is_dragging = false
	_session_delta_deg = 0.0
	vernier_drag_ended.emit()
	queue_redraw()


func _draw() -> void:
	var housing_w: float = minf(size.x * 0.42, 66.0)
	var housing_h: float = size.y - 44.0
	var cx: float = size.x * 0.5
	var housing_rect := Rect2(Vector2(cx - housing_w * 0.5, 10.0), Vector2(housing_w, housing_h))
	var mid_y: float = housing_rect.get_center().y

	# Recessed lever housing
	draw_rect(housing_rect, Color(0.08, 0.11, 0.14, 0.94), true)
	var border_col := Color(0.31, 0.94, 0.78, 0.9) if _is_dragging else Color(0.28, 0.38, 0.44, 0.85)
	draw_rect(housing_rect, border_col, false, 2.2)

	# Vertical travel slot
	var slot_w: float = 12.0
	var slot_h: float = housing_h - 28.0
	var slot_rect := Rect2(Vector2(cx - slot_w * 0.5, mid_y - slot_h * 0.5), Vector2(slot_w, slot_h))
	draw_rect(slot_rect, Color(0.03, 0.05, 0.07, 0.98), true)
	draw_rect(slot_rect, Color(0.20, 0.28, 0.34, 0.8), false, 1.2)

	# Up / Center / Down reference ticks
	for step in range(-3, 4):
		var frac: float = float(step) / 3.0
		var ty: float = mid_y + frac * (slot_h * 0.44)
		var is_center: bool = (step == 0)
		var tick_len: float = housing_w * (0.44 if is_center else 0.24)
		var tick_col := Color(0.31, 0.94, 0.78, 0.95) if is_center else Color(0.50, 0.62, 0.68, 0.65)
		draw_line(Vector2(cx - tick_len, ty), Vector2(cx + tick_len, ty), tick_col, 2.4 if is_center else 1.4)

	# Pivot socket at center
	draw_circle(Vector2(cx, mid_y), 11.0, Color(0.22, 0.26, 0.31, 1.0))
	draw_circle(Vector2(cx, mid_y), 7.0, Color(0.11, 0.14, 0.18, 1.0))

	# Leaning lever arm & ergonomic handle knob
	var arm_len: float = slot_h * 0.44
	var tilt_angle: float = lever_deflection * MAX_TILT_RAD
	var handle_pos := Vector2(
		cx + sin(absf(tilt_angle)) * 6.0 * signf(lever_deflection),
		mid_y + sin(tilt_angle) * arm_len / sin(MAX_TILT_RAD)
	)
	# Clamp handle inside slot vertically
	handle_pos.y = clampf(mid_y + lever_deflection * (slot_h * 0.42), slot_rect.position.y + 12.0, slot_rect.end.y - 12.0)

	# Lever shaft connecting center pivot to leaning handle
	draw_line(Vector2(cx, mid_y), handle_pos, Color(0.76, 0.80, 0.86, 0.95), 7.0, true)
	draw_line(Vector2(cx, mid_y), handle_pos, Color(0.92, 0.95, 0.98, 0.65), 2.5, true)

	# Handle grip bar (wider than housing so thumb can lean it up or down)
	var knob_w: float = minf(size.x * 0.72, 108.0)
	var knob_h: float = 34.0
	var knob_rect := Rect2(handle_pos - Vector2(knob_w * 0.5, knob_h * 0.5), Vector2(knob_w, knob_h))
	var knob_fill := Color(0.22, 0.36, 0.34, 0.98) if _is_dragging else Color(0.68, 0.73, 0.79, 0.96)
	var knob_rim := Color(0.31, 0.94, 0.78, 1.0) if _is_dragging else Color(0.92, 0.95, 0.98, 0.9)
	draw_rect(knob_rect, knob_fill, true)
	draw_rect(knob_rect, knob_rim, false, 2.2)

	# Horizontal grip lines on handle
	for row in [-6.0, 0.0, 6.0]:
		var gy: float = handle_pos.y + row
		var line_col := Color(0.75, 0.96, 0.90, 0.7) if _is_dragging else Color(0.26, 0.30, 0.36, 0.75)
		draw_line(Vector2(knob_rect.position.x + 12.0, gy), Vector2(knob_rect.end.x - 12.0, gy), line_col, 1.6)

	# Readout label
	var font: Font = ThemeDB.fallback_font
	var readout: String
	if _is_dragging:
		readout = "%+.2f deg" % _session_delta_deg
	else:
		readout = "FINE LEVER"
	draw_string(
		font,
		Vector2(0.0, size.y - 4.0),
		readout,
		HORIZONTAL_ALIGNMENT_CENTER,
		size.x,
		28,
		Color(0.31, 0.94, 0.78) if _is_dragging else Color(0.82, 0.92, 0.88)
	)
