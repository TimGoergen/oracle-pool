class_name TrajectoryRibbon
extends Node2D

## Renders the Oracle Foresight trajectory lines:
## - Solid white cue-ball path (no gradient, no pulse, no color shifts)
## - Full ball-size white ghost circle at the end of every cue trajectory
## - Solid white object-ball direction path

@export var cue_line_width: float = 4.7
@export var object_line_width: float = 4.7

var _cue_line: Line2D
var _object_line: Line2D
var _cue_color: Color = Color(1.0, 1.0, 1.0, 0.92)
var _object_color: Color = Color(1.0, 0.82, 0.28, 0.92)
var _ghost_pos_px: Vector2 = Vector2.ZERO
var _has_ghost: bool = false
var _ghost_radius_px: float = 18.0


func _ready() -> void:
	_cue_line = Line2D.new()
	_cue_line.width = cue_line_width
	_cue_line.default_color = _cue_color
	_cue_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_cue_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	_cue_line.joint_mode = Line2D.LINE_JOINT_ROUND
	_cue_line.antialiased = true
	add_child(_cue_line)

	_object_line = Line2D.new()
	_object_line.width = object_line_width
	_object_line.default_color = _object_color
	_object_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_object_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	_object_line.joint_mode = Line2D.LINE_JOINT_ROUND
	_object_line.antialiased = true
	add_child(_object_line)


func apply_theme_colors(cue_col: Color, obj_col: Color) -> void:
	_cue_color = cue_col
	_object_color = obj_col
	if _cue_line != null:
		_cue_line.default_color = _cue_color
	if _object_line != null:
		_object_line.default_color = _object_color
	queue_redraw()


func update_trajectory(
	result: TrajectoryPredictor.TrajectoryResult,
	meters_to_local: Callable,
	ball_radius_px: float,
	show_object_path: bool = true
) -> void:
	_ghost_radius_px = ball_radius_px

	var cue_pts := PackedVector2Array()
	cue_pts.resize(result.cue_path.size())
	for i in range(result.cue_path.size()):
		cue_pts[i] = meters_to_local.call(result.cue_path[i])
	_cue_line.points = cue_pts

	# Always show the full ball-size ghost circle at the contact/end point
	if result.has_object_collision:
		_has_ghost = true
		_ghost_pos_px = meters_to_local.call(result.ghost_ball_position)
	elif cue_pts.size() >= 2:
		_has_ghost = true
		_ghost_pos_px = cue_pts[cue_pts.size() - 1]
	else:
		_has_ghost = false

	if show_object_path and not result.object_ball_path.is_empty():
		var obj_pts := PackedVector2Array()
		obj_pts.resize(result.object_ball_path.size())
		for i in range(result.object_ball_path.size()):
			obj_pts[i] = meters_to_local.call(result.object_ball_path[i])
		_object_line.points = obj_pts
	else:
		_object_line.clear_points()

	visible = true
	queue_redraw()


func clear_trajectory() -> void:
	if _cue_line != null:
		_cue_line.clear_points()
	if _object_line != null:
		_object_line.clear_points()
	_has_ghost = false
	visible = false
	queue_redraw()


func _draw() -> void:
	# Full ball-size ghost circle at every impact/end point matching active theme cue line
	if _has_ghost:
		var ring_col: Color = _cue_color
		draw_circle(_ghost_pos_px, _ghost_radius_px, Color(ring_col.r, ring_col.g, ring_col.b, 0.10))
		draw_arc(_ghost_pos_px, _ghost_radius_px, 0.0, TAU, 40, ring_col, 2.5, true)
		draw_circle(_ghost_pos_px, 3.0, ring_col)
