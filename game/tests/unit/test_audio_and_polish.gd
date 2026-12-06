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
