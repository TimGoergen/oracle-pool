class_name StatsManager
extends RefCounted

## Deterministic Career Stats tracker and 14-Achievement unlock evaluator.
## Strictly enforces integrity rules:
## - Sandbox-tainted racks and 2P Local hotseat matches NEVER update career stats
##   or unlock achievements.
## - Unlocking an achievement automatically grants its CR bonus into `progression`.

const STAT_KEYS: Array[String] = [
	"solo_played",
	"solo_cleared",
	"solo_flawless",
	"best_solo_15_shots",
	"eight_ball_played",
	"eight_ball_wins",
	"nine_ball_played",
	"nine_ball_wins",
	"break_and_runs",
	"shots_taken",
	"balls_pocketed",
	"best_streak",
	"bank_shots",
	"combo_shots",
	"carom_shots",
	"multi_pots",
	"skills_used",
	"fouls",
]


static func default_stats() -> Dictionary:
	var d: Dictionary = {"version": 1}
	for k in STAT_KEYS:
		d[k] = 0
	var empty_ach: Array[String] = []
	d["unlocked_achievements"] = empty_ach
	return d


static func sanitize_stats(raw: Dictionary) -> Dictionary:
	var clean: Dictionary = default_stats()
	for k in STAT_KEYS:
		clean[k] = maxi(0, int(raw.get(k, 0)))

	var clean_ach: Array[String] = []
	var raw_ach: Variant = raw.get("unlocked_achievements", [])
	if typeof(raw_ach) == TYPE_ARRAY:
		for item in (raw_ach as Array):
			var aid: String = String(item)
			if AchievementCatalog.is_valid(aid) and not clean_ach.has(aid):
				clean_ach.append(aid)
	clean["unlocked_achievements"] = clean_ach
	return clean


static func is_unlocked(stats: Dictionary, achievement_id: String) -> bool:
	var arr: Array = stats.get("unlocked_achievements", []) as Array
	return arr.has(achievement_id)


static func get_unlocked_count(stats: Dictionary) -> int:
	var arr: Array = stats.get("unlocked_achievements", []) as Array
	return arr.size()


## Evaluates all 14 achievements against `stats`. For each newly unlocked achievement:
## records it in `stats["unlocked_achievements"]`, credits its CR bonus directly into
## `progression["credits"]`, and returns an ordered list of newly unlocked achievement dicts.
static func evaluate_achievements(stats: Dictionary, progression: Dictionary) -> Array[Dictionary]:
	var newly_unlocked: Array[Dictionary] = []
	var owned: Array[String] = []
	for item in (stats.get("unlocked_achievements", []) as Array):
		var s: String = String(item)
		if AchievementCatalog.is_valid(s) and not owned.has(s):
			owned.append(s)

	var total_bonus_cr: int = 0
	for aid in AchievementCatalog.ACHIEVEMENT_IDS:
		if owned.has(aid):
			continue
		var prog_info: Dictionary = AchievementCatalog.get_progress(aid, stats)
		if bool(prog_info.get("met", false)):
			var def: Dictionary = AchievementCatalog.get_def(aid)
			var reward_cr: int = int(def.get("reward_cr", 0))
			owned.append(aid)
			total_bonus_cr += reward_cr
			newly_unlocked.append({
				"id": aid,
				"name": String(def.get("name", aid)),
				"description": String(def.get("description", "")),
				"reward_cr": reward_cr,
				"tier": String(def.get("tier", "bronze")),
			})

	stats["unlocked_achievements"] = owned
	if total_bonus_cr > 0 and progression != null:
		progression["credits"] = maxi(0, int(progression.get("credits", 0))) + total_bonus_cr
	return newly_unlocked


## Records an active skill activation by Player 1 in an eligible match.
static func record_skill_activated(
	stats: Dictionary,
	progression: Dictionary,
	eligible: bool
) -> Array[Dictionary]:
	if not eligible:
		return []
	stats["skills_used"] = maxi(0, int(stats.get("skills_used", 0))) + 1
	return evaluate_achievements(stats, progression)


## Records one completed shot by `shooter_id` into career stats & evaluates unlocks.
static func record_shot(
	stats: Dictionary,
	progression: Dictionary,
	eligible: bool,
	game_mode: int,
	shooter_id: int,
	was_break: bool,
	player_group_before: int,
	summary: Dictionary,
	outcome: BaseRuleset.ShotOutcome,
	current_streak: int,
	shield_triggered: bool = false
) -> Array[Dictionary]:
	if not eligible or shooter_id != BaseRuleset.PlayerId.PLAYER_1:
		return []

	stats["shots_taken"] = maxi(0, int(stats.get("shots_taken", 0))) + 1

	var is_foul: bool = outcome != null and outcome.is_foul
	var cue_scratched: bool = bool(summary.get("cue_scratched", false)) and not shield_triggered
	if is_foul or cue_scratched:
		stats["fouls"] = maxi(0, int(stats.get("fouls", 0))) + 1
		return evaluate_achievements(stats, progression)

	var lost_on_shot: bool = outcome != null and outcome.match_over and outcome.winner != BaseRuleset.PlayerId.PLAYER_1
	if lost_on_shot and game_mode == 1:
		return evaluate_achievements(stats, progression)

	var pocketed_raw: Array = summary.get("pocketed_ids", []) as Array
	var counted_ids: Array[int] = []
	for item in pocketed_raw:
		var bid: int = int(item)
		if bid == 0:
			continue
		if game_mode == 1 and player_group_before != 0:
			var is_own: bool = (
				(player_group_before == EightBallRules.Group.SOLIDS and bid >= 1 and bid <= 7)
				or (player_group_before == EightBallRules.Group.STRIPES and bid >= 9 and bid <= 15)
				or bid == 8
			)
			if not is_own:
				continue
		counted_ids.append(bid)

	if not counted_ids.is_empty():
		stats["balls_pocketed"] = maxi(0, int(stats.get("balls_pocketed", 0))) + counted_ids.size()
		stats["best_streak"] = maxi(int(stats.get("best_streak", 0)), maxi(0, current_streak))

		if not was_break:
			var bank_ids: Array = summary.get("bank_shot_ball_ids", []) as Array
			var combo_ids: Array = summary.get("combo_ball_ids", []) as Array
			var carom_ids: Array = summary.get("carom_ball_ids", []) as Array

			var banks: int = 0
			var combos: int = 0
			var caroms: int = 0
			for bid in counted_ids:
				if bank_ids.has(bid):
					banks += 1
				if combo_ids.has(bid):
					combos += 1
				if carom_ids.has(bid):
					caroms += 1

			if banks > 0:
				stats["bank_shots"] = maxi(0, int(stats.get("bank_shots", 0))) + banks
			if combos > 0:
				stats["combo_shots"] = maxi(0, int(stats.get("combo_shots", 0))) + combos
			if caroms > 0:
				stats["carom_shots"] = maxi(0, int(stats.get("carom_shots", 0))) + caroms
			if counted_ids.size() >= 2:
				stats["multi_pots"] = maxi(0, int(stats.get("multi_pots", 0))) + 1

	return evaluate_achievements(stats, progression)


## Records end-of-match outcomes (Solo Clear, Clean Sweep, Best 15-Ball Shots,
## 8-Ball / 9-Ball AI Wins, Break & Run) and evaluates achievements.
static func record_match_finished(
	stats: Dictionary,
	progression: Dictionary,
	eligible: bool,
	game_mode: int,
	won: bool,
	shots_taken: int,
	initial_ball_count: int,
	lives_lost: int,
	is_break_and_run: bool
) -> Array[Dictionary]:
	if not eligible:
		return []

	match game_mode:
		0: # SOLO_CLEAR
			stats["solo_played"] = maxi(0, int(stats.get("solo_played", 0))) + 1
			if won:
				stats["solo_cleared"] = maxi(0, int(stats.get("solo_cleared", 0))) + 1
				if lives_lost <= 0:
					stats["solo_flawless"] = maxi(0, int(stats.get("solo_flawless", 0))) + 1
				if initial_ball_count == 15 and shots_taken > 0:
					var prev_best: int = int(stats.get("best_solo_15_shots", 0))
					if prev_best <= 0 or shots_taken < prev_best:
						stats["best_solo_15_shots"] = shots_taken
		1: # EIGHT_BALL
			stats["eight_ball_played"] = maxi(0, int(stats.get("eight_ball_played", 0))) + 1
			if won:
				stats["eight_ball_wins"] = maxi(0, int(stats.get("eight_ball_wins", 0))) + 1
				if is_break_and_run:
					stats["break_and_runs"] = maxi(0, int(stats.get("break_and_runs", 0))) + 1
		2: # NINE_BALL
			stats["nine_ball_played"] = maxi(0, int(stats.get("nine_ball_played", 0))) + 1
			if won:
				stats["nine_ball_wins"] = maxi(0, int(stats.get("nine_ball_wins", 0))) + 1
				if is_break_and_run:
					stats["break_and_runs"] = maxi(0, int(stats.get("break_and_runs", 0))) + 1

	return evaluate_achievements(stats, progression)
