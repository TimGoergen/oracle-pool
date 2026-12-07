class_name GameStateStore
extends RefCounted

## Handles launch routing between StartScreen and Table, plus persistent
## game-state saving/loading (for Continue) and audio settings in user://.

enum LaunchAction {
	DEFAULT,
	NEW_GAME,
	CONTINUE_GAME,
}

const SAVE_PATH: String = "user://save_game.json"
const SETTINGS_PATH: String = "user://settings.json"
const PROGRESSION_PATH: String = "user://progression.json"
const STATS_PATH: String = "user://stats.json"

static var pending_action: int = LaunchAction.DEFAULT
static var pending_mode: int = 0
static var pending_vs_ai: bool = true
static var pending_restored_shots: int = -1


static func request_new_game(mode: int, vs_ai: bool) -> void:
	pending_action = LaunchAction.NEW_GAME
	pending_mode = clampi(mode, 0, 2)
	pending_vs_ai = vs_ai
	pending_restored_shots = -1


static func request_continue_game() -> void:
	pending_action = LaunchAction.CONTINUE_GAME
	pending_restored_shots = -1


static func clear_pending_launch() -> void:
	pending_action = LaunchAction.DEFAULT


static func has_saved_game(save_path: String = SAVE_PATH) -> bool:
	if not FileAccess.file_exists(save_path):
		return false
	var data: Dictionary = load_game(save_path)
	if data.is_empty() or not data.has("balls") or not data.has("game_mode"):
		return false
	var gm: int = int(data.get("game_mode", -1))
	return gm >= 0 and gm <= 2


static func save_game(table: Table, shots_taken: int = 0, save_path: String = SAVE_PATH) -> bool:
	if table == null or table.balls.is_empty():
		return false

	var serialized_balls: Array = []
	for b in table.balls:
		serialized_balls.append({
			"id": b.id,
			"px": b.position.x,
			"py": b.position.y,
			"vx": b.velocity.x,
			"vy": b.velocity.y,
			"active": b.is_active,
			"pocketed": b.is_pocketed,
			"pocket_id": b.pocketed_in_id,
		})

	var rules_dict: Dictionary = {}
	if table.ruleset != null:
		rules_dict["current_player"] = table.ruleset.current_player
		rules_dict["turn_state"] = table.ruleset.turn_state
		rules_dict["winner"] = table.ruleset.winner
		rules_dict["shot_count"] = table.ruleset.shot_count

		if table.ruleset is SoloClearRules:
			var sr: SoloClearRules = table.ruleset as SoloClearRules
			rules_dict["layout_id"] = sr.layout_id
			rules_dict["layout_name"] = sr.layout_name
			rules_dict["initial_ball_count"] = sr.initial_ball_count
			rules_dict["is_clustered_rack"] = sr.is_clustered_rack
			rules_dict["balls_remaining"] = sr.balls_remaining
			rules_dict["lives_remaining"] = sr.lives_remaining
		elif table.ruleset is EightBallRules:
			var er: EightBallRules = table.ruleset as EightBallRules
			rules_dict["player_groups"] = [er.player_groups[0], er.player_groups[1]]
			rules_dict["called_pocket_id"] = er.called_pocket_id
		elif table.ruleset is NineBallRules:
			var nr: NineBallRules = table.ruleset as NineBallRules
			rules_dict["consecutive_fouls"] = [nr.consecutive_fouls[0], nr.consecutive_fouls[1]]
			rules_dict["push_out_available"] = nr.push_out_available
			rules_dict["push_out_declared"] = nr.push_out_declared

	var payload: Dictionary = {
		"version": 4,
		"game_mode": table.game_mode,
		"vs_ai": table.vs_ai,
		"solo_layout_id": table.current_solo_layout_id,
		"solo_ball_visuals": table.current_solo_ball_visuals.duplicate(true),
		"solo_lives_lost": table.match_lives_lost,
		"match_break_run_valid": table.match_break_run_valid,
		"aim_angle": table.aim_angle,
		"is_ball_in_hand": table.is_ball_in_hand,
		"shots_taken": shots_taken,
		"balls": serialized_balls,
		"ruleset": rules_dict,
	}
	if table.progression_session != null:
		payload["progression_session"] = table.progression_session.to_dict()

	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(payload))
	file.close()
	return true


static func load_game(save_path: String = SAVE_PATH) -> Dictionary:
	if not FileAccess.file_exists(save_path):
		return {}
	var file := FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		return {}
	var raw: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed as Dictionary


static func clear_saved_game(save_path: String = SAVE_PATH) -> void:
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)


static func save_audio_settings(
	volume_linear: float,
	muted: bool,
	path: String = SETTINGS_PATH,
	ambient_enabled: bool = false
) -> void:
	var payload: Dictionary = {
		"volume_linear": clampf(volume_linear, 0.0, 1.0),
		"muted": muted,
		"ambient_enabled": ambient_enabled,
	}
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(payload))
	file.close()


static func load_audio_settings(path: String = SETTINGS_PATH) -> Dictionary:
	var defaults := {"volume_linear": 1.0, "muted": false, "ambient_enabled": false}
	if not FileAccess.file_exists(path):
		return defaults
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return defaults
	var raw: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return defaults
	var d: Dictionary = parsed as Dictionary
	return {
		"volume_linear": clampf(float(d.get("volume_linear", 1.0)), 0.0, 1.0),
		"muted": bool(d.get("muted", false)),
		"ambient_enabled": bool(d.get("ambient_enabled", false)),
	}


static func load_progression(path: String = PROGRESSION_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return ProgressionManager.default_progression()
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ProgressionManager.default_progression()
	var raw: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return ProgressionManager.default_progression()
	return ProgressionManager.sanitize_progression(parsed as Dictionary)


static func save_progression(data: Dictionary, path: String = PROGRESSION_PATH) -> bool:
	var clean: Dictionary = ProgressionManager.sanitize_progression(data)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(clean))
	file.close()
	return true


static func load_stats(path: String = STATS_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return StatsManager.default_stats()
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return StatsManager.default_stats()
	var raw: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return StatsManager.default_stats()
	return StatsManager.sanitize_stats(parsed as Dictionary)


static func save_stats(data: Dictionary, path: String = STATS_PATH) -> bool:
	var clean: Dictionary = StatsManager.sanitize_stats(data)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(clean))
	file.close()
	return true


static func reset_progression(
	prog_path: String = PROGRESSION_PATH,
	save_path: String = SAVE_PATH,
	stats_path: String = STATS_PATH
) -> Dictionary:
	var fresh: Dictionary = ProgressionManager.default_progression()
	save_progression(fresh, prog_path)
	save_stats(StatsManager.default_stats(), stats_path)
	clear_saved_game(save_path)
	return fresh
