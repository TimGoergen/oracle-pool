class_name CueStick
extends Node2D

## Visual billiard cue stick that mirrors the PowerPlunger pull_ratio
## and plays a crisp forward strike thrust on release.

const REST_GAP_PX: float = 10.0
const MAX_PULLBACK_PX: float = 156.0
const STICK_LENGTH_PX: float = 520.0
const STRIKE_THRUST_DURATION_S: float = 0.07
const SLIDE_OFF_DURATION_S: float = 0.28
const SLIDE_OFF_DISTANCE_PX: float = 1500.0

var aim_angle: float = -PI * 0.5
var cue_ball_pos_px: Vector2 = Vector2.ZERO
var ball_radius_px: float = 18.0
var pull_ratio: float = 0.0
var spin_offset: Vector2 = Vector2.ZERO
var is_aiming_visible: bool = true

var _is_thrusting: bool = false
var _is_sliding_off: bool = false
var _thrust_elapsed: float = 0.0
var _slide_elapsed: float = 0.0
var _thrust_start_pull: float = 0.0


func set_aim_state(
	p_cue_pos_px: Vector2,
	p_aim_angle: float,
	p_ball_radius_px: float,
	p_spin_offset: Vector2,
	p_visible: bool
) -> void:
	cue_ball_pos_px = p_cue_pos_px
	aim_angle = p_aim_angle
	ball_radius_px = p_ball_radius_px
	spin_offset = p_spin_offset
	is_aiming_visible = p_visible
	if not _is_thrusting and not _is_sliding_off:
		visible = is_aiming_visible
	queue_redraw()


func set_pull_ratio(ratio: float) -> void:
	pull_ratio = clampf(ratio, 0.0, 1.0)
	if not _is_thrusting and not _is_sliding_off:
		queue_redraw()


func play_strike_thrust(from_pull_ratio: float) -> void:
	_is_thrusting = true
	_is_sliding_off = false
	_thrust_elapsed = 0.0
	_slide_elapsed = 0.0
	_thrust_start_pull = clampf(from_pull_ratio, 0.12, 1.0)
	visible = true
	queue_redraw()


func _process(delta: float) -> void:
	if _is_thrusting:
		_thrust_elapsed += delta
		if _thrust_elapsed >= STRIKE_THRUST_DURATION_S:
			_is_thrusting = false
			_is_sliding_off = true
			_slide_elapsed = 0.0
			pull_ratio = 0.0
		queue_redraw()
	elif _is_sliding_off:
		_slide_elapsed += delta
		if _slide_elapsed >= SLIDE_OFF_DURATION_S:
			_is_sliding_off = false
			visible = false
		queue_redraw()


func _draw() -> void:
	if not visible:
		return

	var dir: Vector2 = Vector2.from_angle(aim_angle)
	var back: Vector2 = -dir
	var perp: Vector2 = Vector2(-dir.y, dir.x)

	var current_pull_px: float
	if _is_thrusting:
		var t: float = clampf(_thrust_elapsed / STRIKE_THRUST_DURATION_S, 0.0, 1.0)
		var start_gap: float = ball_radius_px + REST_GAP_PX + _thrust_start_pull * MAX_PULLBACK_PX
		var end_gap: float = ball_radius_px * 0.55
		current_pull_px = lerpf(start_gap, end_gap, t * t)
	elif _is_sliding_off:
		var st: float = clampf(_slide_elapsed / SLIDE_OFF_DURATION_S, 0.0, 1.0)
		var ease_in: float = st * st
		current_pull_px = lerpf(ball_radius_px * 0.55, SLIDE_OFF_DISTANCE_PX, ease_in)
	else:
		current_pull_px = ball_radius_px + REST_GAP_PX + pull_ratio * MAX_PULLBACK_PX

	# Subtle lateral English offset preview on tip
	var lateral: Vector2 = perp * (spin_offset.x * ball_radius_px * 0.45)
	var tip_pos: Vector2 = cue_ball_pos_px + back * current_pull_px + lateral

	var tip_r: float = maxf(2.4, ball_radius_px * 0.16)
	var butt_r: float = maxf(6.2, ball_radius_px * 0.38)

	# Soft drop shadow on the felt
	var shadow_off := Vector2(4.0, 6.0)
	_draw_tapered_segment(
		tip_pos + shadow_off,
		tip_pos + back * STICK_LENGTH_PX + shadow_off,
		tip_r,
		butt_r,
		perp,
		Color(0.0, 0.0, 0.0, 0.25)
	)

	# 1. Blue chalked leather tip (0 .. 5px)
	_draw_tapered_segment(
		tip_pos,
		tip_pos + back * 5.0,
		tip_r,
		tip_r + 0.1,
		perp,
		Color(0.16, 0.46, 0.78)
	)
	# 2. Ivory ferrule (5 .. 16px)
	_draw_tapered_segment(
		tip_pos + back * 5.0,
		tip_pos + back * 16.0,
		tip_r + 0.1,
		tip_r + 0.25,
		perp,
		Color(0.95, 0.93, 0.87)
	)
	# 3. Maple shaft (16 .. 270px)
	var mid_r: float = lerpf(tip_r, butt_r, 270.0 / STICK_LENGTH_PX)
	_draw_tapered_segment(
		tip_pos + back * 16.0,
		tip_pos + back * 270.0,
		tip_r + 0.25,
		mid_r,
		perp,
		Color(0.87, 0.72, 0.49)
	)
	# 4. Ebony & Irish linen wrap forearm (270 .. 490px)
	var wrap_end_r: float = lerpf(tip_r, butt_r, 490.0 / STICK_LENGTH_PX)
	_draw_tapered_segment(
		tip_pos + back * 270.0,
		tip_pos + back * 490.0,
		mid_r,
		wrap_end_r,
		perp,
		Color(0.14, 0.16, 0.19)
	)
	# 5. Brass ring & butt cap (490 .. 520px)
	_draw_tapered_segment(
		tip_pos + back * 490.0,
		tip_pos + back * 496.0,
		wrap_end_r,
		wrap_end_r + 0.1,
		perp,
		Color(0.84, 0.68, 0.30)
	)
	_draw_tapered_segment(
		tip_pos + back * 496.0,
		tip_pos + back * STICK_LENGTH_PX,
		wrap_end_r + 0.1,
		butt_r,
		perp,
		Color(0.28, 0.15, 0.09)
	)

	# Subtle specular highlight line along the shaft
	draw_line(
		tip_pos + back * 16.0 + perp * (tip_r * 0.4),
		tip_pos + back * 490.0 + perp * (wrap_end_r * 0.35),
		Color(1.0, 1.0, 1.0, 0.22),
		1.2,
		true
	)


func _draw_tapered_segment(
	p0: Vector2,
	p1: Vector2,
	r0: float,
	r1: float,
	perp: Vector2,
	color: Color
) -> void:
	var pts := PackedVector2Array([
		p0 - perp * r0,
		p0 + perp * r0,
		p1 + perp * r1,
		p1 - perp * r1,
	])
	draw_colored_polygon(pts, color)
