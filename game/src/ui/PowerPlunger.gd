class_name PowerPlunger
extends Control

## Spring-loaded Pull-Back Power Plunger HUD widget.
## Touch down and drag downward to compress spring (quadratic force curve F = k * x^2).
## Release to fire; drag back within < 10px of origin / top Cancel zone to abort strike.

signal power_preview_changed(power_mps: float)
signal strike_released(power_mps: float)
signal strike_cancelled

const CANCEL_THRESHOLD_RATIO: float = 0.04
const BAR_TOP_PX: float = 54.0
const BAR_BOTTOM_PADDING_PX: float = 42.0
const MIN_STRIKE_POWER_MPS: float = 0.6

@export var max_power_mps: float = 9.5

var pull_ratio: float = 0.0
var is_cancelled: bool = false
var ball_radius_px: float = 34.0

var _is_dragging: bool = false
var _active_touch_idx: int = -1
var _last_y: float = 0.0
var _last_haptic_bucket: int = -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(108.0, 480.0)


func set_max_power(new_max_mps: float) -> void:
	max_power_mps = clampf(new_max_mps, 6.5, 12.5)
	if _is_dragging and not is_cancelled:
		power_preview_changed.emit(get_current_power_mps())
	queue_redraw()


func set_ball_radius_px(r_px: float) -> void:
	ball_radius_px = maxf(14.0, r_px)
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


func _get_track_height() -> float:
	return maxf(size.y - (BAR_TOP_PX + BAR_BOTTOM_PADDING_PX), 120.0)


func _begin_pull(y_pos: float) -> void:
	_is_dragging = true
	_last_y = y_pos
	_last_haptic_bucket = -1

	# Jump immediately to the finger's position along the bar, then adjust relatively on drag
	var bar_h: float = _get_track_height()
	if y_pos < BAR_TOP_PX:
		is_cancelled = true
		pull_ratio = 0.0
	else:
		pull_ratio = clampf((y_pos - BAR_TOP_PX) / bar_h, 0.0, 1.0)
		is_cancelled = (pull_ratio < CANCEL_THRESHOLD_RATIO)
		if not is_cancelled:
			_last_haptic_bucket = int(pull_ratio * 10.0)
			_vibrate(6)
			power_preview_changed.emit(get_current_power_mps())
	queue_redraw()


func _update_pull(y_pos: float) -> void:
	var bar_h: float = _get_track_height()
	var dy: float = y_pos - _last_y
	_last_y = y_pos

	if y_pos < BAR_TOP_PX:
		if not is_cancelled:
			is_cancelled = true
			pull_ratio = 0.0
			_vibrate(25)
			strike_cancelled.emit()
	else:
		var next_ratio: float = clampf(pull_ratio + (dy / bar_h), 0.0, 1.0)
		if next_ratio < CANCEL_THRESHOLD_RATIO:
			if not is_cancelled:
				is_cancelled = true
				pull_ratio = 0.0
				_vibrate(25)
				strike_cancelled.emit()
		else:
			is_cancelled = false
			pull_ratio = next_ratio
			power_preview_changed.emit(get_current_power_mps())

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
	var bar_w: float = minf(size.x - 16.0, 82.0)
	var bar_x: float = (size.x - bar_w) * 0.5
	var bar_top: float = 54.0
	var bar_h: float = maxf(size.y - 96.0, 120.0)
	var bar_rect := Rect2(Vector2(bar_x, bar_top), Vector2(bar_w, bar_h))

	# Outer backing container for clear visibility over the playfield
	draw_rect(Rect2(Vector2(2.0, 2.0), size - Vector2(4.0, 4.0)), Color(0.05, 0.08, 0.11, 0.84), true)
	draw_rect(Rect2(Vector2(2.0, 2.0), size - Vector2(4.0, 4.0)), Color(0.24, 0.42, 0.38, 0.65), false, 1.8)

	# Top Cancel zone banner
	var cancel_rect := Rect2(Vector2(bar_x, 10.0), Vector2(bar_w, 36.0))
	var cancel_bg := Color(0.18, 0.38, 0.68, 0.95) if (_is_dragging and is_cancelled) else Color(0.12, 0.16, 0.22, 0.9)
	draw_rect(cancel_rect, cancel_bg, true)
	draw_rect(cancel_rect, Color(0.38, 0.60, 0.85, 0.75), false, 1.5)
	var font: Font = ThemeDB.fallback_font
	draw_string(font, Vector2(bar_x, 34.0), "CANCEL", HORIZONTAL_ALIGNMENT_CENTER, bar_w, 24, Color(0.88, 0.94, 1.0))

	# Plunger housing
	draw_rect(bar_rect, Color(0.10, 0.03, 0.04, 0.96), true)
	draw_rect(bar_rect, Color(0.38, 0.22, 0.24, 0.88), false, 2.2)

	# Plunger handle geometry
	var handle_h: float = clampf(ball_radius_px * 4.0, 88.0, minf(160.0, bar_h * 0.42))
	var half_h: float = handle_h * 0.5
	var handle_y: float = bar_top + half_h + (bar_h - handle_h) * pull_ratio

	# Textured red light-bar background:
	# - Below handle: dark red (inactive light)
	# - Above handle: bright red (lit / active light)
	var inner_rect := bar_rect.grow(-3.0)
	if _is_dragging and is_cancelled:
		draw_rect(inner_rect, Color(0.18, 0.36, 0.66, 0.55), true)
	else:
		var split_y: float = clampf(handle_y, inner_rect.position.y, inner_rect.end.y)
		var below_h: float = inner_rect.end.y - split_y
		if below_h > 0.0:
			var below_rect := Rect2(Vector2(inner_rect.position.x, split_y), Vector2(inner_rect.size.x, below_h))
			draw_rect(below_rect, Color(0.24, 0.04, 0.05, 0.96), true)
		var above_h: float = split_y - inner_rect.position.y
		if above_h > 0.0:
			var above_rect := Rect2(inner_rect.position, Vector2(inner_rect.size.x, above_h))
			draw_rect(above_rect, Color(0.95, 0.14, 0.16, 0.98), true)
			# Subtle bright core glow down the center of the lit section
			var core_rect := Rect2(
				Vector2(inner_rect.position.x + inner_rect.size.x * 0.22, inner_rect.position.y),
				Vector2(inner_rect.size.x * 0.56, above_h)
			)
			draw_rect(core_rect, Color(1.0, 0.42, 0.36, 0.36), true)

		# Shared diffuser / ribbed light texture across both inactive & active halves
		var tex_y: float = inner_rect.position.y + 6.0
		var tx0: float = inner_rect.position.x + 2.0
		var tx1: float = inner_rect.end.x - 2.0
		while tex_y < inner_rect.end.y - 4.0:
			var is_lit: bool = tex_y < split_y
			var dark_rib: Color = Color(0.45, 0.04, 0.05, 0.42) if is_lit else Color(0.08, 0.01, 0.02, 0.68)
			var sheen_rib: Color = Color(1.0, 0.68, 0.62, 0.34) if is_lit else Color(0.46, 0.10, 0.12, 0.30)
			draw_line(Vector2(tx0, tex_y), Vector2(tx1, tex_y), dark_rib, 2.2)
			draw_line(Vector2(tx0, tex_y + 2.5), Vector2(tx1, tex_y + 2.5), sheen_rib, 1.4)
			tex_y += 10.0

	# Power graduation ticks along the track (25%, 50%, 75%)
	for frac in [0.25, 0.5, 0.75]:
		var ty: float = bar_top + bar_h * frac
		draw_line(Vector2(bar_x + 4.0, ty), Vector2(bar_x + bar_w * 0.30, ty), Color(1.0, 1.0, 1.0, 0.40), 1.8)
		draw_line(Vector2(bar_x + bar_w * 0.70, ty), Vector2(bar_x + bar_w - 4.0, ty), Color(1.0, 1.0, 1.0, 0.40), 1.8)

	# Plunger handle button (height of two balls, with horizontal grip texture lines)
	var handle_rect := Rect2(Vector2(bar_x - 6.0, handle_y - half_h), Vector2(bar_w + 12.0, handle_h))
	draw_rect(handle_rect, Color(0.86, 0.73, 0.46), true)
	draw_rect(handle_rect, Color(0.32, 0.22, 0.10), false, 2.5)

	# Horizontal texture grip lines across the handle face
	var line_x0: float = handle_rect.position.x + 8.0
	var line_x1: float = handle_rect.end.x - 8.0
	var y_line: float = handle_rect.position.y + 10.0
	while y_line < handle_rect.end.y - 8.0:
		draw_line(Vector2(line_x0, y_line), Vector2(line_x1, y_line), Color(0.28, 0.18, 0.08, 0.58), 2.0)
		draw_line(Vector2(line_x0, y_line + 2.0), Vector2(line_x1, y_line + 2.0), Color(0.98, 0.90, 0.72, 0.38), 1.2)
		y_line += 9.0

	# Bottom velocity readout
	var readout: String
	if _is_dragging and is_cancelled:
		readout = "CANCEL"
	elif _is_dragging:
		readout = "%.1f m/s" % get_current_power_mps()
	else:
		readout = "PULL"
	draw_string(
		font,
		Vector2(0.0, size.y - 10.0),
		readout,
		HORIZONTAL_ALIGNMENT_CENTER,
		size.x,
		28,
		Color(0.58, 0.82, 1.0) if (_is_dragging and is_cancelled) else Color(0.92, 0.96, 0.92)
	)
