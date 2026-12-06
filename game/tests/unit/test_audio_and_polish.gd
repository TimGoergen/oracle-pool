extends RefCounted

const BallStateScript = preload("res://src/core/physics/BallState.gd")
const BilliardsPhysicsScript = preload("res://src/core/physics/BilliardsPhysics.gd")
const SoundFXScript = preload("res://src/audio/SoundFX.gd")
const TableScene = preload("res://src/table/Table.tscn")


func run() -> Array[String]:
	var failures: Array[String] = []
	_test_obstacle_bumper_rebound(failures)
	_test_sound_fx_synthesis_and_proportional_haptics(failures)
	_test_audio_settings_persistence(failures)
	_test_visual_grounding_and_roll_cadence(failures)
	return failures


func _test_obstacle_bumper_rebound(failures: Array[String]) -> void:
	var bounds: Rect2 = BilliardsPhysicsScript.get_default_table_bounds()
	var pockets: PackedVector2Array = BilliardsPhysicsScript.get_default_pockets(bounds)
	var obs := Rect2(Vector2(0.45, 1.00), Vector2(0.37, 0.14))
	var obstacles: Array[Rect2] = [obs]

	var b0 := BallState.new(0, Vector2(0.635, 1.50))
	BilliardsPhysicsScript.apply_cue_strike(b0, Vector2(0.0, -4.5), Vector2.ZERO)
	var balls: Array[BallState] = [b0]

	var hit_obstacle: bool = false
	var events := BilliardsPhysicsScript.StepEvents.new()
	for _i in range(600):
		events.rail_collisions.clear()
		BilliardsPhysicsScript.step_simulation(balls, bounds, pockets, BilliardsPhysicsScript.DEFAULT_POCKET_RADIUS, events, obstacles)
		for rc in events.rail_collisions:
			if bool(rc.get("is_obstacle", false)):
				hit_obstacle = true
				break
		if hit_obstacle:
			break

	if not hit_obstacle:
		failures.append("Obstacle physics: cue ball fired straight at obstacle never triggered is_obstacle collision.")
	elif b0.velocity.y <= 0.0:
		failures.append("Obstacle physics: ball did not rebound downward off horizontal obstacle (vy=%.3f)." % b0.velocity.y)


func _test_sound_fx_synthesis_and_proportional_haptics(failures: Array[String]) -> void:
	var required_cues: Array[String] = [
		"cue_strike",
		"ball_clack",
		"rail_thud",
		"pocket_drop",
		"win_chime",
		"upgrade_chime",
		"skill_activate",
	]
	for cue in required_cues:
		var wav: AudioStreamWAV = SoundFXScript.get_sample(cue)
		if wav == null or wav.data.size() < 200:
			failures.append("SoundFX: sample '%s' is missing or too short." % cue)

	var clacks: Array[AudioStreamWAV] = SoundFXScript.get_ball_clack_samples()
	if clacks.size() < 4:
		failures.append("SoundFX: expected at least 4 ball clack WAV variants, got %d." % clacks.size())
	else:
		for idx in range(clacks.size()):
			var cw: AudioStreamWAV = clacks[idx]
			if cw == null or cw.data.size() < 4000 or cw.mix_rate != 44100:
				failures.append("SoundFX: clack variant %d is missing, too short, or unexpected sample rate." % idx)

	var sfx = SoundFXScript.new()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(sfx)

	sfx.play_cue_strike(1.2)
	sfx.play_cue_strike(9.5)
	sfx.play_ball_collision(0.8)
	sfx.play_ball_collision(7.8)
	sfx.play_rail_impact(1.0)
	sfx.play_rail_impact(7.5)
	sfx.play_pocket_drop()
	sfx.play_win_chime()
	sfx.play_upgrade_chime()
	sfx.play_skill_activate()

	if sfx.trigger_log.size() != 10:
		failures.append("SoundFX: expected 10 logged triggers, got %d." % sfx.trigger_log.size())
	else:
		# Verify proportional volume & haptic scaling with speed
		var soft_strike: Dictionary = sfx.trigger_log[0]
		var hard_strike: Dictionary = sfx.trigger_log[1]
		if float(hard_strike["volume_db"]) <= float(soft_strike["volume_db"]) or int(hard_strike["haptic_ms"]) <= int(soft_strike["haptic_ms"]):
			failures.append("SoundFX: hard cue strike must produce louder dB & longer haptics than soft strike.")

		var soft_clack: Dictionary = sfx.trigger_log[2]
		var hard_clack: Dictionary = sfx.trigger_log[3]
		if float(hard_clack["volume_db"]) <= float(soft_clack["volume_db"]) or int(hard_clack["haptic_ms"]) <= int(soft_clack["haptic_ms"]):
			failures.append("SoundFX: hard ball clack must produce louder dB & longer haptics than soft clack.")

		var soft_rail: Dictionary = sfx.trigger_log[4]
		var hard_rail: Dictionary = sfx.trigger_log[5]
		if float(hard_rail["volume_db"]) <= float(soft_rail["volume_db"]) or int(hard_rail["haptic_ms"]) <= int(soft_rail["haptic_ms"]):
			failures.append("SoundFX: hard rail impact must produce louder dB & longer haptics than soft impact.")

	# Verify clack variant selection never repeats back-to-back
	sfx.trigger_log.clear()
	sfx.set_volume_linear(1.0)
	var prev_variant: int = -1
	var seen_variants: Dictionary = {}
	for _k in range(16):
		sfx.play_ball_collision(4.0)
		var v: int = int(sfx.trigger_log[-1].get("variant", -1))
		if v < 0 or v >= 4:
			failures.append("SoundFX: invalid ball clack variant index %d." % v)
			break
		if v == prev_variant:
			failures.append("SoundFX: ball clack repeated variant %d back-to-back." % v)
			break
		prev_variant = v
		seen_variants[v] = true
	if seen_variants.size() < 2:
		failures.append("SoundFX: expected ball clack to cycle across multiple variants.")

	# Verify volume scaling attenuates effective_db
	sfx.trigger_log.clear()
	sfx.set_volume_linear(0.25)
	sfx.play_pocket_drop()
	if sfx.trigger_log.is_empty() or float(sfx.trigger_log[0]["volume_db"]) >= -6.0:
		failures.append("SoundFX: lowering volume_linear to 0.25 must attenuate effective volume_db.")

	tree.root.remove_child(sfx)
	sfx.free()


func _test_audio_settings_persistence(failures: Array[String]) -> void:
	var path: String = "user://test_audio_settings.json"
	GameStateStore.clear_saved_game(path)

	var defs: Dictionary = GameStateStore.load_audio_settings(path)
	if not is_equal_approx(float(defs["volume_linear"]), 1.0) or bool(defs["muted"]):
		failures.append("Audio settings default: expected volume_linear=1.0, muted=false.")

	GameStateStore.save_audio_settings(0.45, true, path)
	var loaded: Dictionary = GameStateStore.load_audio_settings(path)
	if not is_equal_approx(float(loaded["volume_linear"]), 0.45) or not bool(loaded["muted"]):
		failures.append("Audio settings round-trip: expected volume_linear=0.45, muted=true, got %s." % str(loaded))

	GameStateStore.clear_saved_game(path)


func _test_visual_grounding_and_roll_cadence(failures: Array[String]) -> void:
	# 1. Verify orientation integration uses true 1:1 physical angular velocity (no artificial roll slip)
	var roll_ball := BallState.new(0, Vector2(0.635, 1.27))
	var test_w := Vector3(12.0, 0.0, 0.0)
	roll_ball.angular_velocity = test_w
	var dt: float = 0.01
	BilliardsPhysicsScript._integrate_orientation(roll_ball, dt)
	var measured_angle: float = 2.0 * acos(clampf(absf(roll_ball.orientation.w), 0.0, 1.0))
	var expected_angle: float = test_w.length() * dt
	if absf(measured_angle - expected_angle) > 1e-5:
		failures.append(
			"Physical 1:1 roll: expected angle %.6f rad, got %.6f rad." % [expected_angle, measured_angle]
		)

	# 2. Physics invariance check: integrate_orientation=true vs false must yield identical trajectories
	var bounds: Rect2 = BilliardsPhysicsScript.get_default_table_bounds()
	var pockets: PackedVector2Array = BilliardsPhysicsScript.get_default_pockets(bounds)
	var balls_vis: Array[BallState] = [
		BallState.new(0, Vector2(0.635, 1.90)),
		BallState.new(1, Vector2(0.660, 1.10)),
	]
	var balls_novis: Array[BallState] = [
		BallState.new(0, Vector2(0.635, 1.90)),
		BallState.new(1, Vector2(0.660, 1.10)),
	]
	BilliardsPhysicsScript.apply_cue_strike(balls_vis[0], Vector2(0.45, -5.8), Vector2(0.5, -0.45))
	BilliardsPhysicsScript.apply_cue_strike(balls_novis[0], Vector2(0.45, -5.8), Vector2(0.5, -0.45))

	for _step in range(360):
		BilliardsPhysicsScript.step_substep(balls_vis, bounds, BilliardsPhysicsScript.DELTA_TIME, pockets, BilliardsPhysicsScript.DEFAULT_POCKET_RADIUS, null, true)
		BilliardsPhysicsScript.step_substep(balls_novis, bounds, BilliardsPhysicsScript.DELTA_TIME, pockets, BilliardsPhysicsScript.DEFAULT_POCKET_RADIUS, null, false)

	for i in range(balls_vis.size()):
		var a: BallState = balls_vis[i]
		var b: BallState = balls_novis[i]
		if a.position.distance_to(b.position) > 1e-12:
			failures.append("Visual roll invariance: ball %d position diverged (%.3e m)." % [i, a.position.distance_to(b.position)])
		if a.velocity.distance_to(b.velocity) > 1e-12:
			failures.append("Visual roll invariance: ball %d velocity diverged (%.3e m/s)." % [i, a.velocity.distance_to(b.velocity)])
		if a.angular_velocity.distance_to(b.angular_velocity) > 1e-12:
			failures.append("Visual roll invariance: ball %d angular_velocity diverged." % i)
	if balls_vis[0].orientation.is_equal_approx(Quaternion.IDENTITY):
		failures.append("Visual roll cadence: cue ball orientation did not rotate when integrate_orientation=true.")
	if not balls_novis[0].orientation.is_equal_approx(Quaternion.IDENTITY):
		failures.append("Visual roll invariance: cue ball orientation rotated when integrate_orientation=false.")

	# 3. Procedural worsted felt grain & overhead lamp vignette textures (headless + deterministic + subtle)
	var grain_a: ImageTexture = Table._get_felt_grain_texture()
	var grain_b: ImageTexture = Table._get_felt_grain_texture()
	if grain_a == null or grain_a != grain_b:
		failures.append("Felt grain: expected cached singleton ImageTexture.")
	elif grain_a.get_width() != 256 or grain_a.get_height() != 256:
		failures.append("Felt grain: expected 256x256 texture, got %dx%d." % [grain_a.get_width(), grain_a.get_height()])
	else:
		var img_a: Image = grain_a.get_image()
		var data_a: PackedByteArray = img_a.get_data()
		var max_alpha_byte: int = 0
		var non_zero_pixels: int = 0
		for p in range(0, data_a.size(), 4):
			var ab: int = data_a[p + 3]
			if ab > max_alpha_byte:
				max_alpha_byte = ab
			if ab > 0:
				non_zero_pixels += 1
		if non_zero_pixels < 1000 or max_alpha_byte == 0:
			failures.append("Felt grain: generated texture is empty or lacks visible grain variation.")
		elif max_alpha_byte > 30:
			failures.append("Felt grain: max alpha byte %d exceeds subtle ceiling (30) and may reduce contrast." % max_alpha_byte)

		# Clear static cache and verify byte-identical deterministic regeneration
		Table._felt_grain_texture = null
		var grain_regen: ImageTexture = Table._get_felt_grain_texture()
		if grain_regen.get_image().get_data() != data_a:
			failures.append("Felt grain: regenerated procedural texture was not deterministic.")

	var lamp_a: ImageTexture = Table._get_lamp_vignette_texture()
	var lamp_b: ImageTexture = Table._get_lamp_vignette_texture()
	if lamp_a == null or lamp_a != lamp_b:
		failures.append("Lamp vignette: expected cached singleton ImageTexture.")
	elif lamp_a.get_width() != 128 or lamp_a.get_height() != 256:
		failures.append("Lamp vignette: expected 128x256 texture, got %dx%d." % [lamp_a.get_width(), lamp_a.get_height()])
	else:
		var lamp_img: Image = lamp_a.get_image()
		var center_px: Color = lamp_img.get_pixel(56, 108) # Near overhead lamp center (0.44, 0.42)
		var corner_px: Color = lamp_img.get_pixel(2, 250)  # Bottom-left rail corner
		if center_px.g <= corner_px.g or center_px.a <= 0.01 or corner_px.a <= 0.03:
			failures.append("Lamp vignette: expected bright center lift and subtle dark emerald rail vignette.")
		if corner_px.a > 0.22:
			failures.append("Lamp vignette: corner alpha %.3f exceeds subtle limit (0.22)." % corner_px.a)

	# 4. Smooth radial ball shadow textures (headless + cached + feathered zero-alpha border)
	var cast_tex: ImageTexture = Ball._get_shadow_cast_texture()
	var contact_tex: ImageTexture = Ball._get_shadow_contact_texture()
	if cast_tex == null or cast_tex != Ball._get_shadow_cast_texture() or cast_tex.get_width() != 64 or cast_tex.get_height() != 64:
		failures.append("Ball shadow cast: expected cached 64x64 ImageTexture.")
	else:
		var cast_img: Image = cast_tex.get_image()
		if cast_img.get_pixel(32, 32).a < 0.25 or cast_img.get_pixel(0, 0).a > 0.01:
			failures.append("Ball shadow cast: expected opaque center and feathered zero-alpha border.")

	if contact_tex == null or contact_tex != Ball._get_shadow_contact_texture() or contact_tex.get_width() != 64 or contact_tex.get_height() != 64:
		failures.append("Ball shadow contact AO: expected cached 64x64 ImageTexture.")
	else:
		var ao_img: Image = contact_tex.get_image()
		if ao_img.get_pixel(32, 32).a < 0.45 or ao_img.get_pixel(0, 0).a > 0.01:
			failures.append("Ball shadow contact AO: expected strong grounded center and feathered zero-alpha border.")

	# 5. Headless Table scene instantiation + texture repeat & draw smoke check
	var table: Table = TableScene.instantiate()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(table)
	if table.texture_repeat != CanvasItem.TEXTURE_REPEAT_ENABLED:
		failures.append("Table visual grounding: expected Table.texture_repeat == TEXTURE_REPEAT_ENABLED for tiled felt.")
	table.queue_redraw()
	tree.root.remove_child(table)
	table.free()
