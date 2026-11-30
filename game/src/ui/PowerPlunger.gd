class_name PowerPlunger
extends Control

## Spring-loaded Pull-Back Power Plunger HUD widget.
## Touch down and drag downward to compress spring (quadratic force curve F = k * x^2).
## Release to fire; drag back within < 10px of origin / top Cancel zone to abort strike.

signal power_preview_changed(power_mps: float)
signal strike_released(power_mps: float)
signal strike_cancelled

const CANCEL_DEADZONE_PX: float = 10.0
const MIN_STRIKE_POWER_MPS: float = 0.6

@export var max_power_mps: float = 9.5

var pull_ratio: float = 0.0
var is_cancelled: bool = false

var _is_dragging: bool = false
var _active_touch_idx: int = -1
var _drag_origin_y: float = 0.0
var _last_haptic_bucket: int = -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(200.0, 220.0)


func set_max_power(new_max_mps: float) -> void:
	max_power_mps = clampf(new_max_mps, 6.5, 12.5)
	if _is_dragging and not is_cancelled:
		power_preview_changed.emit(get_current_power_mps())
	queue_redraw()


func get_current_power_mps() -> float:
	if is_cancelled or pull_ratio <= 0.0:
		return 0.0
	# Quadratic spring tension curve: F = k * x^2
	var quadratic_power: float = max_power_mps * (pull_ratio * pull_ratio)
	return maxf(MIN_STRIKE_POWER_MPS, quadratic_power)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event
		if touch.pressed and _active_touch_idx == -1:
			_active_touch_idx = touch.index
			_begin_pull(touch.position.y)
			accept_event()
		elif not touch.pressed and touch.index == _active_touch_idx:
			_active_touch_idx = -1
			_release_pull()
			accept_event()
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event
		if _is_dragging and drag.index == _active_touch_idx:
			_update_pull(drag.position.y)
			accept_event()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_begin_pull(mb.position.y)
			else:
				_release_pull()
			accept_event()
	elif event is InputEventMouseMotion:
		if _is_dragging:
			_update_pull(event.position.y)
			accept_event()


func _begin_pull(y_pos: float) -> void:
	_is_dragging = true
	_drag_origin_y = y_pos
	pull_ratio = 0.0
	is_cancelled = true
	_last_haptic_bucket = -1
	queue_redraw()


func _update_pull(y_pos: float) -> void:
	var travel_px: float = maxf(size.y - 76.0, 100.0)
	var delta_y: float = y_pos - _drag_origin_y

	if delta_y < CANCEL_DEADZONE_PX or y_pos < 32.0:
		if not is_cancelled:
			is_cancelled = true
			pull_ratio = 0.0
			_vibrate(25)
			strike_cancelled.emit()
	else:
		is_cancelled = false
		pull_ratio = clampf((delta_y - CANCEL_DEADZONE_PX) / travel_px, 0.0, 1.0)
		var power: float = get_current_power_mps()
		power_preview_changed.emit(power)

		var bucket: int = int(pull_ratio * 10.0)
		if bucket != _last_haptic_bucket:
			_last_haptic_bucket = bucket
			_vibrate(4 + bucket)

	queue_redraw()


func _release_pull() -> void:
	if not _is_dragging:
		return
	_is_dragging = false
	var final_power: float = get_current_power_mps()
	var cancelled: bool = is_cancelled or pull_ratio < 0.04

	pull_ratio = 0.0
	is_cancelled = false
	_last_haptic_bucket = -1
	queue_redraw()

	if cancelled:
		strike_cancelled.emit()
	else:
		strike_released.emit(final_power)


func _vibrate(duration_ms: int) -> void:
	if DisplayServer.get_name() != "headless":
		Input.vibrate_handheld(duration_ms)


func _draw() -> void:
	var bar_w: float = minf(size.x * 0.54, 92.0)
	var bar_x: float = (size.x - bar_w) * 0.5
	var bar_top: float = 34.0
	var bar_h: float = size.y - 68.0
	var bar_rect := Rect2(Vector2(bar_x, bar_top), Vector2(bar_w, bar_h))

	# Top Cancel zone banner
	var cancel_rect := Rect2(Vector2(bar_x, 6.0), Vector2(bar_w, 24.0))
	var cancel_bg := Color(0.18, 0.36, 0.62, 0.9) if (_is_dragging and is_cancelled) else Color(0.12, 0.16, 0.22, 0.85)
	draw_rect(cancel_rect, cancel_bg, true)
	draw_rect(cancel_rect, Color(0.35, 0.55, 0.78, 0.7), false, 1.5)
	var font: Font = ThemeDB.fallback_font
	draw_string(font, Vector2(bar_x, 23.0), "CANCEL", HORIZONTAL_ALIGNMENT_CENTER, bar_w, 13, Color(0.85, 0.92, 1.0))

	# Plunger housing
	draw_rect(bar_rect, Color(0.08, 0.11, 0.14, 0.94), true)
	draw_rect(bar_rect, Color(0.28, 0.38, 0.44, 0.85), false, 2.0)

	# Tension gradient fill (green -> yellow -> red; neutral blue when cancelled)
	if _is_dragging and is_cancelled:
		draw_rect(bar_rect.grow(-3.0), Color(0.20, 0.42, 0.75, 0.35), true)
	elif pull_ratio > 0.0:
		var fill_h: float = (bar_h - 6.0) * pull_ratio
		var fill_rect := Rect2(Vector2(bar_x + 3.0, bar_top + 3.0), Vector2(bar_w - 6.0, fill_h))
		var tension_col: Color
		if pull_ratio < 0.5:
			tension_col = Color(0.18, 0.86, 0.48).lerp(Color(0.98, 0.82, 0.16), pull_ratio * 2.0)
		else:
			tension_col = Color(0.98, 0.82, 0.16).lerp(Color(0.95, 0.20, 0.22), (pull_ratio - 0.5) * 2.0)
		draw_rect(fill_rect, tension_col, true)

	# Plunger handle bar
	var handle_y: float = bar_top + 10.0 + (bar_h - 20.0) * pull_ratio
	var handle_rect := Rect2(Vector2(bar_x - 8.0, handle_y - 8.0), Vector2(bar_w + 16.0, 16.0))
	draw_rect(handle_rect, Color(0.84, 0.72, 0.46), true)
	draw_rect(handle_rect, Color(0.32, 0.22, 0.10), false, 2.0)

	# Bottom velocity readout
	var readout: String
	if _is_dragging and is_cancelled:
		readout = "CANCELLED"
	elif _is_dragging:
		readout = "%.1f m/s" % get_current_power_mps()
	else:
		readout = "PULL (%.1f)" % max_power_mps
	draw_string(
		font,
		Vector2(0.0, size.y - 6.0),
		readout,
		HORIZONTAL_ALIGNMENT_CENTER,
		size.x,
		15,
		Color(0.58, 0.82, 1.0) if (_is_dragging and is_cancelled) else Color(0.92, 0.94, 0.90)
	)
