class_name VernierWheel
extends Control

## Vertical Fine-Tune Vernier Wheel HUD widget.
## Vertical drag rotates aim angle with damped gear ratio (`deg_per_100px`),
## providing 0.05 deg micro-adjustment precision and visual tick rotation.

signal fine_aim_delta(delta_rad: float)
signal vernier_drag_ended

const MAX_DISPLAY_DEG: float = 5.0
const HAPTIC_STEP_DEG: float = 0.1

@export var deg_per_100px: float = 0.5

var _is_dragging: bool = false
var _active_touch_idx: int = -1
var _last_y: float = 0.0
var _scroll_offset_px: float = 0.0
var _session_delta_deg: float = 0.0
var _haptic_accum_deg: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(150.0, 220.0)


func set_deg_per_100px(new_ratio: float) -> void:
	deg_per_100px = clampf(new_ratio, 0.1, 2.0)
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
	_last_y = y_pos
	_session_delta_deg = 0.0
	_haptic_accum_deg = 0.0
	queue_redraw()


func _step_drag(y_pos: float) -> void:
	var dy: float = y_pos - _last_y
	_last_y = y_pos
	if absf(dy) < 0.01:
		return

	_scroll_offset_px = fposmod(_scroll_offset_px + dy, 24.0)
	var delta_deg: float = (dy / 100.0) * deg_per_100px
	_session_delta_deg = clampf(_session_delta_deg + delta_deg, -MAX_DISPLAY_DEG, MAX_DISPLAY_DEG)

	_haptic_accum_deg += absf(delta_deg)
	if _haptic_accum_deg >= HAPTIC_STEP_DEG:
		_haptic_accum_deg = fmod(_haptic_accum_deg, HAPTIC_STEP_DEG)
		if DisplayServer.get_name() != "headless":
			Input.vibrate_handheld(3)

	fine_aim_delta.emit(deg_to_rad(delta_deg))
	queue_redraw()


func _end_drag() -> void:
	_is_dragging = false
	_session_delta_deg = 0.0
	vernier_drag_ended.emit()
	queue_redraw()


func _draw() -> void:
	var track_w: float = minf(size.x * 0.56, 86.0)
	var track_h: float = size.y - 44.0
	var track_rect := Rect2(Vector2((size.x - track_w) * 0.5, 10.0), Vector2(track_w, track_h))

	# Wheel barrel background
	draw_rect(track_rect, Color(0.09, 0.12, 0.15, 0.94), true)
	var border_col := Color(0.31, 0.94, 0.78, 0.9) if _is_dragging else Color(0.28, 0.38, 0.44, 0.85)
	draw_rect(track_rect, border_col, false, 2.2)

	# Scrolling vernier graduation ticks
	var tick_spacing: float = 12.0
	var y_start: float = track_rect.position.y + fposmod(_scroll_offset_px, tick_spacing)
	var tick_idx: int = 0
	var y: float = y_start
	while y < track_rect.end.y - 4.0:
		var is_major: bool = (tick_idx % 2) == 0
		var half_len: float = track_w * (0.36 if is_major else 0.20)
		var cx: float = track_rect.get_center().x
		var tick_col := Color(0.75, 0.88, 0.84, 0.75) if is_major else Color(0.45, 0.58, 0.62, 0.55)
		draw_line(Vector2(cx - half_len, y), Vector2(cx + half_len, y), tick_col, 2.0 if is_major else 1.2)
		y += tick_spacing
		tick_idx += 1

	# Center precision needle
	var mid_y: float = track_rect.get_center().y
	draw_line(
		Vector2(track_rect.position.x - 6.0, mid_y),
		Vector2(track_rect.end.x + 6.0, mid_y),
		Color(0.31, 0.94, 0.78, 0.95),
		2.5
	)

	# Micro-degree readout
	var font: Font = ThemeDB.fallback_font
	var readout: String
	if _is_dragging:
		var quantized: float = snappedf(_session_delta_deg, 0.05)
		readout = "%+.2f deg" % quantized
	else:
		readout = "FINE %.1fx" % deg_per_100px
	draw_string(
		font,
		Vector2(0.0, size.y - 6.0),
		readout,
		HORIZONTAL_ALIGNMENT_CENTER,
		size.x,
		15,
		Color(0.31, 0.94, 0.78) if _is_dragging else Color(0.82, 0.92, 0.88)
	)
