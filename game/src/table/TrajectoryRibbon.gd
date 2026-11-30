class_name TrajectoryRibbon
extends Node2D

## Renders the Oracle Foresight trajectory ribbon:
## - Curved cue-ball path (shader-animated Line2D)
## - Ghost-ball contact circle & impact ring
## - Predicted object-ball path
## - Rail bounce markers

const RIBBON_SHADER := preload("res://src/shaders/trajectory_ribbon.gdshader")

@export var cue_line_width: float = 5.0
@export var object_line_width: float = 4.0

var _cue_line: Line2D
var _object_line: Line2D
var _ghost_pos_px: Vector2 = Vector2.ZERO
var _has_ghost: bool = false
var _ghost_radius_px: float = 13.7
var _rail_points_px: PackedVector2Array = PackedVector2Array()
var _cue_pocketed: bool = false


func _ready() -> void:
	_cue_line = Line2D.new()
	_cue_line.width = cue_line_width
	_cue_line.default_color = Color(0.31, 0.94, 0.78, 0.92)
	_cue_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_cue_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	_cue_line.joint_mode = Line2D.LINE_JOINT_ROUND
	_cue_line.texture_mode = Line2D.LINE_TEXTURE_STRETCH
	_cue_line.antialiased = true
	var cue_mat := ShaderMaterial.new()
	cue_mat.shader = RIBBON_SHADER
	cue_mat.set_shader_parameter("u_tint", Color(0.31, 0.94, 0.78, 0.92))
	_cue_line.material = cue_mat
	add_child(_cue_line)

	_object_line = Line2D.new()
	_object_line.width = object_line_width
	_object_line.default_color = Color(1.0, 0.78, 0.28, 0.88)
	_object_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_object_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	_object_line.joint_mode = Line2D.LINE_JOINT_ROUND
	_object_line.texture_mode = Line2D.LINE_TEXTURE_STRETCH
	_object_line.antialiased = true
	var obj_mat := ShaderMaterial.new()
	obj_mat.shader = RIBBON_SHADER
	obj_mat.set_shader_parameter("u_tint", Color(1.0, 0.78, 0.28, 0.88))
	obj_mat.set_shader_parameter("u_scroll_speed", 3.4)
	_object_line.material = obj_mat
	add_child(_object_line)


func update_trajectory(
	result: TrajectoryPredictor.TrajectoryResult,
	meters_to_local: Callable,
	ball_radius_px: float,
	show_object_path: bool = true
) -> void:
	_ghost_radius_px = ball_radius_px
	_has_ghost = result.has_object_collision
	_cue_pocketed = result.cue_pocketed

	var cue_pts := PackedVector2Array()
	cue_pts.resize(result.cue_path.size())
	for i in range(result.cue_path.size()):
		cue_pts[i] = meters_to_local.call(result.cue_path[i])
	_cue_line.points = cue_pts

	if _has_ghost:
		_ghost_pos_px = meters_to_local.call(result.ghost_ball_position)

	if show_object_path and not result.object_ball_path.is_empty():
		var obj_pts := PackedVector2Array()
		obj_pts.resize(result.object_ball_path.size())
		for i in range(result.object_ball_path.size()):
			obj_pts[i] = meters_to_local.call(result.object_ball_path[i])
		_object_line.points = obj_pts
	else:
		_object_line.clear_points()

	_rail_points_px = PackedVector2Array()
	_rail_points_px.resize(result.rail_bounce_points.size())
	for i in range(result.rail_bounce_points.size()):
		_rail_points_px[i] = meters_to_local.call(result.rail_bounce_points[i])

	visible = true
	queue_redraw()


func clear_trajectory() -> void:
	if _cue_line != null:
		_cue_line.clear_points()
	if _object_line != null:
		_object_line.clear_points()
	_has_ghost = false
	_rail_points_px = PackedVector2Array()
	visible = false
	queue_redraw()


func _draw() -> void:
	# Ghost-ball contact circle
	if _has_ghost:
		var ghost_color := Color(0.95, 0.35, 0.35, 0.85) if _cue_pocketed else Color(0.31, 0.94, 0.78, 0.85)
		draw_circle(_ghost_pos_px, _ghost_radius_px, Color(ghost_color.r, ghost_color.g, ghost_color.b, 0.14))
		draw_arc(_ghost_pos_px, _ghost_radius_px, 0.0, TAU, 36, ghost_color, 2.2, true)
		draw_circle(_ghost_pos_px, 3.0, ghost_color)

	# Rail bounce impact markers
	for pt in _rail_points_px:
		draw_arc(pt, 7.0, 0.0, TAU, 20, Color(0.55, 0.98, 0.88, 0.75), 1.8, true)
		draw_circle(pt, 2.5, Color(1.0, 1.0, 1.0, 0.9))
