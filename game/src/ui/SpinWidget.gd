class_name SpinWidget
extends Control

## Circular Cue-Ball Spin ("Vibrio") HUD widget.
## Drag inside the cue-ball face to set 2D normalized tip offset clamped to `safe_radius`.
## Double-tap to reset spin to dead center.

signal spin_changed(offset: Vector2)
signal open_requested

@export_range(0.35, 0.92) var safe_radius: float = 0.65
@export var dialog_mode: bool = false
@export var show_fine_grid: bool = false
@export var relative_drag: bool = false

var spin_offset: Vector2 = Vector2.ZERO

var _is_dragging: bool = false
var _active_touch_idx: int = -1
var _was_at_rim: bool = false
var _last_tap_ms: int = 0
var _drag_last_pos: Vector2 = Vector2.ZERO
var _drag_moved: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(220.0, 220.0)


func set_spin_offset(offset: Vector2) -> void:
	var clamped: Vector2 = offset
	if clamped.length() > safe_radius:
		clamped = clamped.normalized() * safe_radius
	spin_offset = clamped
	queue_redraw()


func set_safe_radius(new_radius: float) -> void:
	safe_radius = clampf(new_radius, 0.35, 0.92)
	if spin_offset.length() > safe_radius:
		spin_offset = spin_offset.normalized() * safe_radius
		spin_changed.emit(spin_offset)
	queue_redraw()


func reset_spin() -> void:
	spin_offset = Vector2.ZERO
	_was_at_rim = false
	spin_changed.emit(spin_offset)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if dialog_mode:
		if event is InputEventScreenTouch:
			var touch: InputEventScreenTouch = event
			if touch.pressed:
				open_requested.emit()
			accept_event()
		elif event is InputEventMouseButton:
			var mb: InputEventMouseButton = event
			if mb.device != InputEvent.DEVICE_ID_EMULATION and mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
				open_requested.emit()
			accept_event()
		return

	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event
		if touch.pressed and _active_touch_idx == -1:
			_active_touch_idx = touch.index
			_is_dragging = true
			if relative_drag:
				_begin_relative_drag(touch.position)
			else:
				_check_double_tap_or_update(touch.position)
			accept_event()
		elif not touch.pressed and touch.index == _active_touch_idx:
			_active_touch_idx = -1
			_is_dragging = false
			if relative_drag:
				_end_relative_drag()
			accept_event()
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event
		if _is_dragging and drag.index == _active_touch_idx:
			if relative_drag:
				_step_relative_drag(drag.position)
			else:
				_update_from_local_pos(drag.position)
			accept_event()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			accept_event()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_is_dragging = true
				if relative_drag:
					_begin_relative_drag(mb.position)
				else:
					_check_double_tap_or_update(mb.position)
			else:
				_is_dragging = false
				if relative_drag:
					_end_relative_drag()
			accept_event()
	elif event is InputEventMouseMotion:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			accept_event()
			return
		if _is_dragging:
			if relative_drag:
				_step_relative_drag(event.position)
			else:
				_update_from_local_pos(event.position)
			accept_event()


func _begin_relative_drag(local_pos: Vector2) -> void:
	_drag_last_pos = local_pos
	_drag_moved = false


func _step_relative_drag(local_pos: Vector2) -> void:
	var delta_px: Vector2 = local_pos - _drag_last_pos
	_drag_last_pos = local_pos
	if delta_px.length_squared() > 1.0:
		_drag_moved = true

	var radius: float = minf(size.x, size.y) * (0.44 if show_fine_grid else 0.40)
	if radius <= 1.0:
		return

	# 1.25x damping gives even finer control while keeping finger away from the red marker
	var delta_spin := Vector2(delta_px.x, -delta_px.y) / (radius * 1.25)
	var next_offset: Vector2 = spin_offset + delta_spin
	var len_val: float = next_offset.length()
	var at_rim: bool = false

	if len_val >= safe_radius:
		next_offset = next_offset.normalized() * safe_radius
		at_rim = true

	if at_rim and not _was_at_rim:
		_vibrate(8)
	_was_at_rim = at_rim

	if next_offset != spin_offset:
		spin_offset = next_offset
		spin_changed.emit(spin_offset)
		queue_redraw()


func _end_relative_drag() -> void:
	if not _drag_moved:
		var now_ms: int = Time.get_ticks_msec()
		if now_ms - _last_tap_ms < 280:
			_last_tap_ms = 0
			reset_spin()
			return
		_last_tap_ms = now_ms


func _check_double_tap_or_update(local_pos: Vector2) -> void:
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _last_tap_ms < 280:
		_last_tap_ms = 0
		reset_spin()
		return
	_last_tap_ms = now_ms
	_update_from_local_pos(local_pos)


func _update_from_local_pos(local_pos: Vector2) -> void:
	var center: Vector2 = size * 0.5
	var radius: float = minf(size.x, size.y) * 0.40
	if radius <= 1.0:
		return

	var rel: Vector2 = (local_pos - center) / radius
	# Invert Y so dragging UP = positive topspin/follow, dragging DOWN = negative backspin/draw
	var raw_offset := Vector2(rel.x, -rel.y)
	var len_val: float = raw_offset.length()
	var at_rim: bool = false

	if len_val >= safe_radius:
		raw_offset = raw_offset.normalized() * safe_radius
		at_rim = true
	elif len_val < 0.025:
		raw_offset = Vector2.ZERO

	if at_rim and not _was_at_rim:
		_vibrate(8)
	_was_at_rim = at_rim

	if raw_offset != spin_offset:
		spin_offset = raw_offset
		spin_changed.emit(spin_offset)
		queue_redraw()


func _vibrate(duration_ms: int) -> void:
	if DisplayServer.get_name() != "headless":
		Input.vibrate_handheld(duration_ms)


func _draw() -> void:
	var center: Vector2 = size * 0.5
	var radius: float = minf(size.x, size.y) * (0.44 if show_fine_grid else 0.40)

	# Outer dark housing
	draw_circle(center, radius + 12.0, Color(0.08, 0.11, 0.14, 0.92))
	draw_arc(center, radius + 12.0, 0.0, TAU, 48, Color(0.26, 0.36, 0.42, 0.8), 2.0, true)

	# Cue ball ivory face
	draw_circle(center, radius, Color(0.95, 0.94, 0.89))
	draw_arc(center, radius, 0.0, TAU, 64, Color(0.70, 0.68, 0.62), 2.0, true)

	# Safe radius ring (Vibrio Mastery limit)
	var safe_px: float = radius * safe_radius
	draw_arc(center, safe_px, 0.0, TAU, 64, Color(0.20, 0.78, 0.66, 0.75), 2.2, true)

	if show_fine_grid:
		for frac in [0.25, 0.50, 0.75]:
			draw_arc(center, safe_px * frac, 0.0, TAU, 48, Color(0.15, 0.25, 0.30, 0.18), 1.2, true)

	# Subtle crosshair guides
	draw_line(center + Vector2(-radius * 0.88, 0.0), center + Vector2(radius * 0.88, 0.0), Color(0.15, 0.20, 0.24, 0.24), 1.5)
	draw_line(center + Vector2(0.0, -radius * 0.88), center + Vector2(0.0, radius * 0.88), Color(0.15, 0.20, 0.24, 0.24), 1.5)

	if show_fine_grid:
		for step in range(-4, 5):
			if step == 0:
				continue
			var d: float = (float(step) / 4.0) * safe_px
			draw_line(center + Vector2(d, -7.0), center + Vector2(d, 7.0), Color(0.15, 0.22, 0.26, 0.30), 1.3)
			draw_line(center + Vector2(-7.0, d), center + Vector2(7.0, d), Color(0.15, 0.22, 0.26, 0.30), 1.3)

	# Red tip offset marker
	var marker_pos := center + Vector2(spin_offset.x, -spin_offset.y) * radius
	var dot_r: float = 12.0 if show_fine_grid else 10.0
	draw_circle(marker_pos, dot_r, Color(0.90, 0.18, 0.22, 0.95))
	draw_arc(marker_pos, dot_r + 4.0, 0.0, TAU, 24, Color(0.90, 0.18, 0.22, 0.55), 2.0, true)
	draw_circle(marker_pos, 3.0, Color.WHITE)

	# Bottom readout label (hidden inside SpinDialog which shows a dedicated rich readout)
	if not show_fine_grid:
		var font: Font = ThemeDB.fallback_font
		var label_text: String = "ENGLISH %.0f%%" % (spin_offset.length() * 100.0)
		if spin_offset.length() < 0.01:
			label_text = "ENGLISH (CENTER)"
		draw_string(
			font,
			Vector2(center.x - 68.0, size.y - 6.0),
			label_text,
			HORIZONTAL_ALIGNMENT_CENTER,
			136.0,
			15,
			Color(0.82, 0.92, 0.88)
		)
