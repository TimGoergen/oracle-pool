class_name Ball
extends Node2D

## 2.5D Billiard Ball visual node driven by BallState + ball_spin.gdshader.
## Generates and caches equirectangular 2D textures per ball ID (0..15) so
## quaternion-based 3D rolling and side-spin render cleanly without 3D meshes.

const BALL_SPIN_SHADER := preload("res://src/shaders/ball_spin.gdshader")

const BALL_COLORS: Array[Color] = [
	Color(0.96, 0.95, 0.91), # 0: Cue (ivory)
	Color(0.95, 0.78, 0.12), # 1: Yellow
	Color(0.12, 0.34, 0.78), # 2: Blue
	Color(0.84, 0.16, 0.16), # 3: Red
	Color(0.45, 0.18, 0.62), # 4: Purple
	Color(0.94, 0.44, 0.10), # 5: Orange
	Color(0.11, 0.56, 0.28), # 6: Green
	Color(0.54, 0.12, 0.18), # 7: Maroon
	Color(0.08, 0.09, 0.11), # 8: Black
	Color(0.95, 0.78, 0.12), # 9: Yellow Stripe
	Color(0.12, 0.34, 0.78), # 10: Blue Stripe
	Color(0.84, 0.16, 0.16), # 11: Red Stripe
	Color(0.45, 0.18, 0.62), # 12: Purple Stripe
	Color(0.94, 0.44, 0.10), # 13: Orange Stripe
	Color(0.11, 0.56, 0.28), # 14: Green Stripe
	Color(0.54, 0.12, 0.18), # 15: Maroon Stripe
]

static var _texture_cache: Dictionary = {} # int -> ImageTexture
static var _quad_texture: ImageTexture = null

@export var ball_id: int = 0
@export var ball_radius_px: float = 13.7

@onready var _sprite: Sprite2D = $Sprite
var _shader_mat: ShaderMaterial = null

# Pocket bounce & roll-under animation state
var _pocket_anim_active: bool = false
var _pocket_anim_elapsed: float = 0.0
var _pocket_bounce_dur: float = 0.30
var _pocket_roll_dur: float = 0.24
var _pocket_bounce_count: float = 3.0
var _pocket_entry_px: Vector2 = Vector2.ZERO
var _pocket_center_px: Vector2 = Vector2.ZERO
var _pocket_dir: Vector2 = Vector2.UP
var _roll_under_dir: Vector2 = Vector2.DOWN
var _pocket_amp_px: float = 12.0


func _ready() -> void:
	_setup_visuals()


func setup(p_ball_id: int, p_radius_px: float) -> void:
	ball_id = p_ball_id
	ball_radius_px = p_radius_px
	if is_node_ready():
		_setup_visuals()


func cancel_pocket_animation() -> void:
	_pocket_anim_active = false
	_pocket_anim_elapsed = 0.0
	scale = Vector2.ONE
	modulate = Color.WHITE


func play_pocket_animation(
	entry_pos_px: Vector2,
	pocket_center_px: Vector2,
	entry_vel_m: Vector2,
	pocket_radius_px: float,
	table_center_px: Vector2 = Vector2.ZERO
) -> void:
	_pocket_anim_active = true
	_pocket_anim_elapsed = 0.0
	_pocket_entry_px = entry_pos_px
	_pocket_center_px = pocket_center_px
	position = entry_pos_px

	var speed: float = entry_vel_m.length()
	var speed_norm: float = clampf(speed / 7.5, 0.15, 1.0)
	_pocket_dir = entry_vel_m / speed if speed > 0.05 else (pocket_center_px - entry_pos_px).normalized()
	if _pocket_dir == Vector2.ZERO:
		_pocket_dir = Vector2.UP

	var to_center: Vector2 = table_center_px - pocket_center_px
	_roll_under_dir = to_center.normalized() if to_center.length_squared() > 1.0 else -_pocket_dir

	_pocket_bounce_dur = lerpf(0.18, 0.44, speed_norm)
	_pocket_roll_dur = 0.26
	_pocket_bounce_count = lerpf(1.5, 4.0, speed_norm)
	_pocket_amp_px = maxf(4.0, (pocket_radius_px - ball_radius_px * 0.35) * lerpf(0.45, 1.05, speed_norm))

	visible = true
	scale = Vector2.ONE
	modulate = Color.WHITE


func _process(delta: float) -> void:
	if not _pocket_anim_active:
		return

	_pocket_anim_elapsed += delta
	if _pocket_anim_elapsed < _pocket_bounce_dur:
		# Phase 1: Fall smoothly from entry_pos_px into the pocket well without jumping
		var t: float = _pocket_anim_elapsed / _pocket_bounce_dur
		var ease_in: float = 1.0 - (1.0 - t) * (1.0 - t)
		var decay: float = exp(-3.4 * t)
		var cup_bounce: float = sin(t * PI * _pocket_bounce_count) * _pocket_amp_px * 0.45 * decay
		var perp := Vector2(-_pocket_dir.y, _pocket_dir.x)
		var rattle: float = sin(t * TAU * _pocket_bounce_count * 0.65) * _pocket_amp_px * 0.14 * decay
		position = _pocket_entry_px.lerp(_pocket_center_px, ease_in) + _pocket_dir * cup_bounce + perp * rattle
		var s: float = lerpf(1.0, 0.78, ease_in)
		scale = Vector2(s, s)
		modulate = Color.WHITE.lerp(Color(0.58, 0.58, 0.58, 1.0), ease_in)
	else:
		# Phase 2: Roll under the table top toward the center of the table
		var rt: float = (_pocket_anim_elapsed - _pocket_bounce_dur) / _pocket_roll_dur
		if rt >= 1.0:
			cancel_pocket_animation()
			visible = false
			return
		var ease_t: float = rt * rt
		position = _pocket_center_px + _roll_under_dir * (_pocket_amp_px * 1.8 * ease_t)
		var s: float = lerpf(0.78, 0.42, ease_t)
		scale = Vector2(s, s)
		modulate = Color(0.58, 0.58, 0.58, 1.0).lerp(Color(0.08, 0.08, 0.08, 0.0), ease_t)


func _setup_visuals() -> void:
	if _quad_texture == null:
		var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_quad_texture = ImageTexture.create_from_image(img)

	_sprite.texture = _quad_texture
	var diameter: float = ball_radius_px * 2.0
	_sprite.scale = Vector2(diameter / 4.0, diameter / 4.0)

	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = BALL_SPIN_SHADER
	_shader_mat.set_shader_parameter("u_albedo_atlas", _get_or_create_ball_texture(ball_id))
	_shader_mat.set_shader_parameter("u_quaternion", Vector4(0.0, 0.0, 0.0, 1.0))
	_sprite.material = _shader_mat
	queue_redraw()


func _draw() -> void:
	# Soft, faint grounded table shadow beneath the ball
	draw_circle(Vector2(3.5, 5.5), ball_radius_px * 1.05, Color(0.0, 0.0, 0.0, 0.13))
	draw_circle(Vector2(2.5, 4.0), ball_radius_px * 0.94, Color(0.0, 0.0, 0.0, 0.22))


func sync_from_state(state: BallState, meters_to_local: Callable) -> void:
	if _pocket_anim_active:
		return
	var is_shown: bool = state.is_active and not state.is_pocketed
	visible = is_shown
	if not is_shown:
		return

	position = meters_to_local.call(state.position)
	if _shader_mat != null:
		var q: Quaternion = state.orientation
		_shader_mat.set_shader_parameter("u_quaternion", Vector4(q.x, q.y, q.z, q.w))


static func _get_or_create_ball_texture(id: int) -> ImageTexture:
	if _texture_cache.has(id):
		return _texture_cache[id]

	var w: int = 128
	var h: int = 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var base_color: Color = BALL_COLORS[clampi(id, 0, BALL_COLORS.size() - 1)]
	var ivory := Color(0.96, 0.95, 0.91)
	var dot_red := Color(0.86, 0.14, 0.18)
	var is_stripe: bool = id >= 9

	for y in range(h):
		var v: float = (float(y) + 0.5) / float(h)
		var lat: float = (v - 0.5) * PI # [-PI/2, PI/2]
		var cos_lat: float = cos(lat)
		var sin_lat: float = sin(lat)

		for x in range(w):
			var u: float = (float(x) + 0.5) / float(w)
			var lon: float = (u - 0.5) * TAU # [-PI, PI]
			var dir := Vector3(sin(lon) * cos_lat, sin_lat, -cos(lon) * cos_lat)

			var col: Color = ivory if is_stripe else base_color

			if id == 0:
				# Cue ball: 6 cardinal red Vibrio spin-tracking dots
				var max_axis: float = maxf(absf(dir.x), maxf(absf(dir.y), absf(dir.z)))
				if max_axis > 0.975:
					col = dot_red
			else:
				if is_stripe:
					# Colored equatorial stripe band
					if absf(dir.y) < 0.48:
						col = base_color

				# Two white number medallions on opposite equatorial poles (+Z and -Z)
				var pole_dot: float = absf(dir.z)
				if pole_dot > 0.90:
					col = ivory
					# Subtle dark ring / inner dot for visual rotation readability
					if pole_dot > 0.90 and pole_dot < 0.92:
						col = Color(0.15, 0.15, 0.18)
					elif pole_dot > 0.975:
						col = Color(0.12, 0.12, 0.15)

			img.set_pixel(x, y, col)

	var tex := ImageTexture.create_from_image(img)
	_texture_cache[id] = tex
	return tex
