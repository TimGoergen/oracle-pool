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


func _ready() -> void:
	_setup_visuals()


func setup(p_ball_id: int, p_radius_px: float) -> void:
	ball_id = p_ball_id
	ball_radius_px = p_radius_px
	if is_node_ready():
		_setup_visuals()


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
