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

static var _texture_cache: Dictionary = {} # String -> ImageTexture
static var _quad_texture: ImageTexture = null
static var _shadow_cast_texture: ImageTexture = null
static var _shadow_contact_texture: ImageTexture = null
const MAX_TEXTURE_CACHE_ENTRIES: int = 128

@export var ball_id: int = 0
@export var ball_radius_px: float = 13.7
var visual_spec: Dictionary = {}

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


func setup(p_ball_id: int, p_radius_px: float, p_visual_spec: Dictionary = {}) -> void:
	ball_id = p_ball_id
	ball_radius_px = p_radius_px
	visual_spec = p_visual_spec.duplicate() if p_ball_id != 0 else {}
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
		scale = Vector2.ONE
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
		scale = Vector2.ONE
		modulate = Color(0.58, 0.58, 0.58, 1.0).lerp(Color(0.08, 0.08, 0.08, 0.0), ease_t)


func _setup_visuals() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
	if _quad_texture == null:
		var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_quad_texture = ImageTexture.create_from_image(img)

	_sprite.texture = _quad_texture
	var diameter: float = ball_radius_px * 2.0
	_sprite.scale = Vector2(diameter / 4.0, diameter / 4.0)

	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = BALL_SPIN_SHADER
	_shader_mat.set_shader_parameter("u_albedo_atlas", _get_or_create_ball_texture(ball_id, visual_spec))
	_shader_mat.set_shader_parameter("u_quaternion", Vector4(0.0, 0.0, 0.0, 1.0))
	_sprite.material = _shader_mat
	queue_redraw()


func _draw() -> void:
	# Soft radial cast shadow + tight grounded contact AO (smooth cached textures, zero hard rings)
	var cast_center: Vector2 = Vector2(0.16, 0.24) * ball_radius_px
	var cast_half: float = ball_radius_px * 1.26
	draw_texture_rect(
		_get_shadow_cast_texture(),
		Rect2(cast_center - Vector2(cast_half, cast_half), Vector2(cast_half * 2.0, cast_half * 2.0)),
		false
	)

	var ao_center: Vector2 = Vector2(0.035, 0.055) * ball_radius_px
	var ao_half: float = ball_radius_px * 1.13
	draw_texture_rect(
		_get_shadow_contact_texture(),
		Rect2(ao_center - Vector2(ao_half, ao_half), Vector2(ao_half * 2.0, ao_half * 2.0)),
		false
	)


static func _build_radial_shadow_texture(inner_r: float, outer_r: float, max_alpha: float, gamma: float) -> ImageTexture:
	var sz: int = 64
	var bytes := PackedByteArray()
	bytes.resize(sz * sz * 4)
	var idx: int = 0
	var inv_half: float = 2.0 / float(sz)
	for y in range(sz):
		var ny: float = (float(y) + 0.5) * inv_half - 1.0
		for x in range(sz):
			var nx: float = (float(x) + 0.5) * inv_half - 1.0
			var r: float = sqrt(nx * nx + ny * ny)
			var u: float = clampf((r - inner_r) / maxf(0.001, outer_r - inner_r), 0.0, 1.0)
			var smooth_u: float = u * u * (3.0 - 2.0 * u)
			var falloff: float = pow(1.0 - smooth_u, gamma)
			var a: int = clampi(int(round(falloff * max_alpha * 255.0)), 0, 255)
			# Slight deep-emerald shadow tint blends naturally with billiard cloth without muddying colors
			bytes[idx] = 2
			bytes[idx + 1] = 10
			bytes[idx + 2] = 8
			bytes[idx + 3] = a
			idx += 4
	var img := Image.create_from_data(sz, sz, false, Image.FORMAT_RGBA8, bytes)
	return ImageTexture.create_from_image(img)


static func _get_shadow_cast_texture() -> ImageTexture:
	if _shadow_cast_texture == null:
		_shadow_cast_texture = _build_radial_shadow_texture(0.42, 0.96, 0.36, 1.5)
	return _shadow_cast_texture


static func _get_shadow_contact_texture() -> ImageTexture:
	if _shadow_contact_texture == null:
		_shadow_contact_texture = _build_radial_shadow_texture(0.66, 0.96, 0.56, 1.15)
	return _shadow_contact_texture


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


static func _get_or_create_ball_texture(id: int, spec: Dictionary = {}) -> ImageTexture:
	var style: String = ""
	var color_hex: String = ""
	var accent_hex: String = ""
	if id != 0 and not spec.is_empty():
		style = String(spec.get("style", ""))
		color_hex = String(spec.get("color", ""))
		accent_hex = String(spec.get("accent", "#f5f2e8"))

	var use_custom: bool = (id != 0 and style != "" and style != BallStyleCatalog.STYLE_STANDARD and color_hex != "")
	var cache_key: String = (
		"%s_%s_%s" % [style, color_hex, accent_hex]
		if use_custom
		else "std_%d" % id
	)
	if _texture_cache.has(cache_key):
		return _texture_cache[cache_key]

	if _texture_cache.size() >= MAX_TEXTURE_CACHE_ENTRIES:
		_texture_cache.clear()

	var w: int = 128
	var h: int = 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var ivory := Color(0.96, 0.95, 0.91)
	var dot_red := Color(0.86, 0.14, 0.18)
	var base_color: Color = Color.from_string(color_hex, BALL_COLORS[1]) if use_custom else BALL_COLORS[clampi(id, 0, BALL_COLORS.size() - 1)]
	var accent_color: Color = Color.from_string(accent_hex, ivory) if use_custom else ivory
	var is_stripe: bool = (id >= 9) if not use_custom else (style == BallStyleCatalog.STYLE_STRIPE)

	for y in range(h):
		var v: float = (float(y) + 0.5) / float(h)
		var lat: float = (v - 0.5) * PI # [-PI/2, PI/2]
		var cos_lat: float = cos(lat)
		var sin_lat: float = sin(lat)

		for x in range(w):
			var u: float = (float(x) + 0.5) / float(w)
			var lon: float = (u - 0.5) * TAU # [-PI, PI]
			var dir := Vector3(sin(lon) * cos_lat, sin_lat, -cos(lon) * cos_lat)

			var col: Color
			if id == 0:
				col = ivory
				# Cue ball: 6 cardinal red Vibrio spin-tracking dots
				var max_axis: float = maxf(absf(dir.x), maxf(absf(dir.y), absf(dir.z)))
				if max_axis > 0.975:
					col = dot_red
			elif not use_custom:
				col = ivory if is_stripe else base_color
				if is_stripe and absf(dir.y) < 0.48:
					col = base_color
				# Two white number medallions on opposite equatorial poles (+Z and -Z)
				var pole_dot: float = absf(dir.z)
				if pole_dot > 0.90:
					col = ivory
					if pole_dot < 0.92:
						col = Color(0.15, 0.15, 0.18)
					elif pole_dot > 0.975:
						col = Color(0.12, 0.12, 0.15)
			else:
				col = _sample_custom_style_pixel(style, dir, base_color, accent_color, ivory)

			img.set_pixel(x, y, col)

	var tex := ImageTexture.create_from_image(img)
	_texture_cache[cache_key] = tex
	return tex


static func _sample_custom_style_pixel(
	style: String,
	dir: Vector3,
	base_color: Color,
	accent_color: Color,
	ivory: Color
) -> Color:
	var dark_trim := Color(0.12, 0.13, 0.16)
	match style:
		BallStyleCatalog.STYLE_SOLID:
			var col: Color = base_color
			var pole_dot: float = absf(dir.z)
			if pole_dot > 0.91:
				col = ivory
				if pole_dot < 0.928:
					col = dark_trim
				elif pole_dot > 0.978:
					col = base_color.darkened(0.35)
			return col

		BallStyleCatalog.STYLE_STRIPE:
			var col: Color = ivory
			var ay: float = absf(dir.y)
			if ay < 0.47:
				col = base_color
			elif ay < 0.505:
				col = dark_trim
			var pole_dot: float = absf(dir.z)
			if pole_dot > 0.91:
				col = ivory
				if pole_dot < 0.928:
					col = dark_trim
				elif pole_dot > 0.978:
					col = base_color.darkened(0.30)
			return col

		BallStyleCatalog.STYLE_RINGS:
			var col: Color = base_color
			var ay: float = absf(dir.y)
			if ay > 0.25 and ay < 0.37:
				col = accent_color
			elif (ay >= 0.22 and ay <= 0.25) or (ay >= 0.37 and ay <= 0.40):
				col = dark_trim
			if absf(dir.z) > 0.945:
				col = accent_color
			return col

		BallStyleCatalog.STYLE_SWIRL:
			# Continuous 3D cartesian swirl (seam-free across poles and meridians)
			var w1: float = sin(dir.x * 5.4 + dir.y * 4.2 + sin(dir.z * 4.6) * 1.4)
			var w2: float = cos(dir.y * 6.2 - dir.x * 3.6 + dir.z * 3.2)
			var t: float = clampf(0.5 + 0.36 * w1 + 0.22 * w2, 0.0, 1.0)
			var deep_tone: Color = base_color.darkened(0.42)
			var highlight_target: Color = accent_color if accent_color.get_luminance() > 0.45 else ivory
			var ribbon_tone: Color = base_color.lerp(highlight_target, 0.72)
			if t < 0.38:
				return deep_tone.lerp(base_color, t / 0.38)
			elif t < 0.72:
				return base_color.lerp(base_color.lightened(0.18), (t - 0.38) / 0.34)
			else:
				return base_color.lightened(0.18).lerp(ribbon_tone, (t - 0.72) / 0.28)

		BallStyleCatalog.STYLE_SPLIT:
			var ay: float = absf(dir.y)
			if ay < 0.075:
				return Color(0.95, 0.84, 0.42) # Crisp metallic gold equator band
			if ay < 0.105:
				return dark_trim
			var top_half: Color = base_color
			var bot_half: Color = accent_color
			return top_half if dir.y >= 0.0 else bot_half

		BallStyleCatalog.STYLE_DOTS:
			var col: Color = base_color
			var max_axis: float = maxf(absf(dir.x), maxf(absf(dir.y), absf(dir.z)))
			if max_axis > 0.915:
				col = accent_color
				if max_axis < 0.932:
					col = dark_trim
				elif max_axis > 0.986:
					col = base_color.darkened(0.25)
			else:
				# 8 subtle constellation pips at diagonal octants
				var oct_prod: float = absf(dir.x * dir.y * dir.z)
				if oct_prod > 0.168:
					col = accent_color.lerp(base_color, 0.18)
			return col

		BallStyleCatalog.STYLE_NEON_CIRCUIT:
			# Deep obsidian shell inlaid with glowing tri-axis plasma bands and polar circuit nodes
			var shell := Color(0.08, 0.10, 0.14)
			var neon_col: Color = base_color.lightened(0.26)
			var hot_core: Color = neon_col.lerp(Color(0.96, 1.0, 1.0), 0.62)
			var min_plane: float = minf(absf(dir.x), minf(absf(dir.y), absf(dir.z)))
			var max_axis: float = maxf(absf(dir.x), maxf(absf(dir.y), absf(dir.z)))
			if max_axis > 0.945:
				return hot_core if max_axis > 0.975 else neon_col
			if min_plane < 0.038:
				return hot_core
			if min_plane < 0.088:
				return neon_col
			if min_plane < 0.13:
				return shell.lerp(neon_col, 0.32)
			# Subtle octagonal circuit traces on faces
			var oct_ring: float = absf(absf(dir.x) + absf(dir.y) + absf(dir.z) - 1.56)
			if oct_ring < 0.045:
				return shell.lerp(neon_col, 0.55)
			return shell

		BallStyleCatalog.STYLE_SOLAR_NOVA:
			# Glossy deep jewel sphere with seam-free 3D starburst flares radiating from 6 poles
			var deep: Color = base_color.darkened(0.32)
			var flare_mid: Color = base_color.lightened(0.32)
			var flare_hot: Color = base_color.lerp(Color(1.0, 0.97, 0.84), 0.72)
			var ax: float = absf(dir.x)
			var ay: float = absf(dir.y)
			var az: float = absf(dir.z)
			var max_axis: float = maxf(ax, maxf(ay, az))
			var ang: float = 0.0
			if ax >= ay and ax >= az:
				ang = atan2(dir.y, dir.z)
			elif ay >= ax and ay >= az:
				ang = atan2(dir.z, dir.x)
			else:
				ang = atan2(dir.y, dir.x)
			var ray_wave: float = 0.5 + 0.5 * cos(ang * 8.0)
			var ray_reach: float = lerpf(0.68, 0.88, ray_wave * ray_wave)
			if max_axis > 0.925:
				return flare_hot
			if max_axis > ray_reach:
				var u: float = clampf((max_axis - ray_reach) / maxf(0.01, 0.925 - ray_reach), 0.0, 1.0)
				return flare_mid.lerp(flare_hot, u * 0.75)
			var halo: float = clampf((max_axis - 0.52) / 0.36, 0.0, 1.0)
			return deep.lerp(base_color, halo * 0.85)

		_:
			return base_color
