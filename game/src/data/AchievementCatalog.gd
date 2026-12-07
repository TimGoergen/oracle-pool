class_name AchievementCatalog
extends RefCounted

## Data-driven catalog of all 14 Oracle Pool Achievements (1,050 CR total bonus pool),
## progress evaluators, and procedural golden trophy rendering for StatsPanel & AchievementToast.

const ACHIEVEMENT_IDS: Array[String] = [
	"first_pot",
	"sharpshooter_50",
	"century_potter",
	"bank_specialist",
	"combo_artist",
	"multi_pot_pro",
	"streak_5",
	"streak_10",
	"solo_first_clear",
	"solo_flawless",
	"eight_ball_victor",
	"nine_ball_victor",
	"oracle_adept",
	"break_and_run",
]

const ACHIEVEMENTS: Dictionary = {
	"first_pot": {
		"id": "first_pot",
		"name": "First Blood",
		"description": "Pocket your first object ball.",
		"reward_cr": 25,
		"stat": "balls_pocketed",
		"target": 1,
		"show_bar": false,
		"tier": "bronze",
	},
	"sharpshooter_50": {
		"id": "sharpshooter_50",
		"name": "Table Regular",
		"description": "Pocket 50 total object balls.",
		"reward_cr": 50,
		"stat": "balls_pocketed",
		"target": 50,
		"show_bar": true,
		"tier": "silver",
	},
	"century_potter": {
		"id": "century_potter",
		"name": "Century Club",
		"description": "Pocket 250 total object balls.",
		"reward_cr": 100,
		"stat": "balls_pocketed",
		"target": 250,
		"show_bar": true,
		"tier": "gold",
	},
	"bank_specialist": {
		"id": "bank_specialist",
		"name": "Bank Teller",
		"description": "Score 5 true Bank Shots.",
		"reward_cr": 75,
		"stat": "bank_shots",
		"target": 5,
		"show_bar": true,
		"tier": "silver",
	},
	"combo_artist": {
		"id": "combo_artist",
		"name": "Chain Reaction",
		"description": "Score a Combo or Carom shot.",
		"reward_cr": 50,
		"stat": "combo_or_carom",
		"target": 1,
		"show_bar": false,
		"tier": "bronze",
	},
	"multi_pot_pro": {
		"id": "multi_pot_pro",
		"name": "Double Trouble",
		"description": "Sink 2+ object balls in one non-break shot.",
		"reward_cr": 50,
		"stat": "multi_pots",
		"target": 1,
		"show_bar": false,
		"tier": "bronze",
	},
	"streak_5": {
		"id": "streak_5",
		"name": "In the Zone",
		"description": "Reach a 5-shot pocketing streak in one rack.",
		"reward_cr": 75,
		"stat": "best_streak",
		"target": 5,
		"show_bar": true,
		"tier": "silver",
	},
	"streak_10": {
		"id": "streak_10",
		"name": "Unstoppable",
		"description": "Reach a 10-shot pocketing streak in one rack.",
		"reward_cr": 125,
		"stat": "best_streak",
		"target": 10,
		"show_bar": true,
		"tier": "gold",
	},
	"solo_first_clear": {
		"id": "solo_first_clear",
		"name": "Solo Finisher",
		"description": "Clear your first Solo layout.",
		"reward_cr": 50,
		"stat": "solo_cleared",
		"target": 1,
		"show_bar": false,
		"tier": "bronze",
	},
	"solo_flawless": {
		"id": "solo_flawless",
		"name": "Clean Sweep",
		"description": "Clear a Solo layout with zero lives lost.",
		"reward_cr": 100,
		"stat": "solo_flawless",
		"target": 1,
		"show_bar": false,
		"tier": "gold",
	},
	"eight_ball_victor": {
		"id": "eight_ball_victor",
		"name": "8-Ball Champion",
		"description": "Defeat the AI in 8-Ball.",
		"reward_cr": 75,
		"stat": "eight_ball_wins",
		"target": 1,
		"show_bar": false,
		"tier": "silver",
	},
	"nine_ball_victor": {
		"id": "nine_ball_victor",
		"name": "9-Ball Shark",
		"description": "Defeat the AI in 9-Ball.",
		"reward_cr": 75,
		"stat": "nine_ball_wins",
		"target": 1,
		"show_bar": false,
		"tier": "silver",
	},
	"oracle_adept": {
		"id": "oracle_adept",
		"name": "Oracle Adept",
		"description": "Activate 10 Active Skills in matches.",
		"reward_cr": 50,
		"stat": "skills_used",
		"target": 10,
		"show_bar": true,
		"tier": "silver",
	},
	"break_and_run": {
		"id": "break_and_run",
		"name": "Break & Run",
		"description": "Win an 8-Ball or 9-Ball match vs. AI without missing after the break.",
		"reward_cr": 150,
		"stat": "break_and_runs",
		"target": 1,
		"show_bar": false,
		"tier": "gold",
	},
}


static func is_valid(achievement_id: String) -> bool:
	return ACHIEVEMENTS.has(achievement_id)


static func get_def(achievement_id: String) -> Dictionary:
	if ACHIEVEMENTS.has(achievement_id):
		return ACHIEVEMENTS[achievement_id]
	return {}


static func get_reward_cr(achievement_id: String) -> int:
	return int(get_def(achievement_id).get("reward_cr", 0))


static func get_total_reward_pool() -> int:
	var total: int = 0
	for aid in ACHIEVEMENT_IDS:
		total += get_reward_cr(aid)
	return total


static func get_tier_color(tier: String) -> Color:
	match tier:
		"gold":
			return Color(1.0, 0.84, 0.30, 1.0)
		"silver":
			return Color(0.34, 0.92, 0.98, 1.0)
		_:
			return Color(0.31, 0.94, 0.72, 1.0)


## Evaluates current career-stat progress toward `achievement_id`.
static func get_progress(achievement_id: String, stats: Dictionary) -> Dictionary:
	var def: Dictionary = get_def(achievement_id)
	if def.is_empty():
		return {"current": 0, "target": 1, "ratio": 0.0, "show_bar": false, "met": false}

	var stat_key: String = String(def["stat"])
	var target: int = maxi(1, int(def["target"]))
	var current: int = 0
	if stat_key == "combo_or_carom":
		current = maxi(0, int(stats.get("combo_shots", 0))) + maxi(0, int(stats.get("carom_shots", 0)))
	else:
		current = maxi(0, int(stats.get(stat_key, 0)))

	var clamped: int = mini(current, target)
	return {
		"current": clamped,
		"raw_current": current,
		"target": target,
		"ratio": clampf(float(clamped) / float(target), 0.0, 1.0),
		"show_bar": bool(def.get("show_bar", false)),
		"met": current >= target,
	}


## Draws a crisp procedural chalice trophy emblem centered at `center` with scale `radius`.
static func draw_trophy_icon(
	canvas: CanvasItem,
	center: Vector2,
	radius: float,
	unlocked: bool,
	accent: Color = Color(1.0, 0.84, 0.30, 1.0)
) -> void:
	var cup_col: Color = accent if unlocked else Color(0.34, 0.42, 0.48, 0.65)
	var shine_col: Color = Color(1.0, 0.97, 0.84, 0.90) if unlocked else Color(0.50, 0.58, 0.64, 0.45)
	var base_col: Color = cup_col.darkened(0.28) if unlocked else Color(0.24, 0.30, 0.36, 0.70)

	# Side handles
	var handle_r: float = radius * 0.34
	var handle_y: float = center.y - radius * 0.22
	canvas.draw_arc(
		Vector2(center.x - radius * 0.52, handle_y),
		handle_r,
		PI * 0.55,
		PI * 1.48,
		12,
		cup_col,
		maxf(2.4, radius * 0.12),
		true
	)
	canvas.draw_arc(
		Vector2(center.x + radius * 0.52, handle_y),
		handle_r,
		-PI * 0.48,
		PI * 0.45,
		12,
		cup_col,
		maxf(2.4, radius * 0.12),
		true
	)

	# Chalice bowl polygon
	var cup_pts := PackedVector2Array([
		center + Vector2(-radius * 0.56, -radius * 0.62),
		center + Vector2(radius * 0.56, -radius * 0.62),
		center + Vector2(radius * 0.44, -radius * 0.06),
		center + Vector2(radius * 0.18, radius * 0.24),
		center + Vector2(-radius * 0.18, radius * 0.24),
		center + Vector2(-radius * 0.44, -radius * 0.06),
	])
	canvas.draw_colored_polygon(cup_pts, cup_col)

	# Rim highlight
	canvas.draw_line(
		center + Vector2(-radius * 0.54, -radius * 0.60),
		center + Vector2(radius * 0.54, -radius * 0.60),
		shine_col,
		maxf(2.0, radius * 0.10),
		true
	)

	# Stem & tiered pedestal
	var stem := Rect2(center + Vector2(-radius * 0.13, radius * 0.22), Vector2(radius * 0.26, radius * 0.32))
	canvas.draw_rect(stem, cup_col, true)
	var ped_top := Rect2(center + Vector2(-radius * 0.34, radius * 0.48), Vector2(radius * 0.68, radius * 0.14))
	canvas.draw_rect(ped_top, base_col, true)
	var ped_bot := Rect2(center + Vector2(-radius * 0.46, radius * 0.60), Vector2(radius * 0.92, radius * 0.16))
	canvas.draw_rect(ped_bot, cup_col, true)

	# Center star / gleam when unlocked
	if unlocked:
		var sc: Vector2 = center + Vector2(0.0, -radius * 0.24)
		var sr: float = radius * 0.20
		var star := PackedVector2Array([
			sc + Vector2(0.0, -sr),
			sc + Vector2(sr * 0.34, -sr * 0.34),
			sc + Vector2(sr, 0.0),
			sc + Vector2(sr * 0.34, sr * 0.34),
			sc + Vector2(0.0, sr),
			sc + Vector2(-sr * 0.34, sr * 0.34),
			sc + Vector2(-sr, 0.0),
			sc + Vector2(-sr * 0.34, -sr * 0.34),
		])
		canvas.draw_colored_polygon(star, shine_col)
