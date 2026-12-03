class_name SkillCatalog
extends RefCounted

## Single source of truth for Oracle Pool's 6 Chargeable Active Skills,
## Credit shop pricing, Oracle Charge costs (0..150), and procedural vector icons.

const MAX_RANK: int = 3
const MAX_SLOTS: int = 3
const MAX_CHARGE: int = 150

const BASE_UNLOCK_COST: int = 150
const UNLOCK_COST_STEP: int = 50
const RANK_2_COST: int = 500
const RANK_3_COST: int = 1250
const SLOT_UNLOCK_COSTS: Array[int] = [0, 400, 1200] # index = current unlocked_slots (1->400, 2->1200)

const SKILL_IDS: Array[String] = [
	"oracle_sight",
	"vibrio_overdrive",
	"power_surge",
	"gravity_well",
	"scratch_shield",
	"midas_shot",
	"second_wind",
]

const SKILL_DEFS: Dictionary = {
	"oracle_sight": {
		"name": "Oracle Sight",
		"short": "SIGHT",
		"color": Color(0.31, 0.94, 0.78),
		"charge_costs": [55, 45, 35],
		"length_m": [3.5, 4.0, 4.5],
		"bounces": [2, 3, -1],
		"post_cue": [true, true, true],
		"obj_length_m": [1.0, 1.8, 3.0],
		"obj_bounces": [false, true, true],
		"rank_desc": [
			"3.5m · 2 bounces · 1.0m obj + cue",
			"4.0m · 3 bounces · 1.8m obj bounces",
			"4.5m · Unlimited · 3.0m full path",
		],
	},
	"vibrio_overdrive": {
		"name": "Vibrio Overdrive",
		"short": "SPIN",
		"color": Color(0.38, 0.78, 1.0),
		"charge_costs": [45, 35, 25],
		"safe_radius": [0.80, 0.86, 0.92],
		"rank_desc": [
			"80% R extreme English tip range",
			"86% R extreme English tip range",
			"92% R maximum English tip range",
		],
	},
	"power_surge": {
		"name": "Power Surge",
		"short": "POWER",
		"color": Color(1.0, 0.44, 0.30),
		"charge_costs": [45, 35, 25],
		"max_power_mps": [11.0, 11.8, 12.5],
		"rank_desc": [
			"11.0 m/s overdrive strike power",
			"11.8 m/s overdrive strike power",
			"12.5 m/s maximum strike power",
		],
	},
	"gravity_well": {
		"name": "Gravity Well",
		"short": "WELL",
		"color": Color(0.74, 0.48, 1.0),
		"charge_costs": [70, 55, 45],
		"pocket_scale": [1.15, 1.22, 1.30],
		"rank_desc": [
			"+15% pocket capture radius (1 shot)",
			"+22% pocket capture radius (1 shot)",
			"+30% pocket capture radius (1 shot)",
		],
	},
	"scratch_shield": {
		"name": "Scratch Shield",
		"short": "WARD",
		"color": Color(0.36, 0.96, 0.62),
		"charge_costs": [65, 55, 45],
		"rank_desc": [
			"Negates scratch foul & Ball-in-Hand",
			"Negates scratch + keeps turn on pot",
			"Full ward + protects run-out streak",
		],
	},
	"midas_shot": {
		"name": "Midas Shot",
		"short": "MIDAS",
		"color": Color(1.0, 0.84, 0.28),
		"charge_costs": [55, 45, 35],
		"credit_mult": [2.0, 2.5, 3.0],
		"rank_desc": [
			"2.0x Credits earned on this shot",
			"2.5x Credits earned on this shot",
			"3.0x Credits earned on this shot",
		],
	},
	"second_wind": {
		"name": "Second Wind",
		"short": "LIFE",
		"color": Color(1.0, 0.38, 0.62),
		"instant": true,
		"charge_costs": [65, 55, 45],
		"extra_turns": [1, 1, 2],
		"rank_desc": [
			"+1 Life in Solo / +1 Shot in Arcade",
			"+1 Life in Solo / +1 Shot in Arcade",
			"+2 Lives in Solo / +2 Shots in Arcade",
		],
	},
}


static func is_valid_skill(skill_id: String) -> bool:
	return SKILL_DEFS.has(skill_id)


static func get_def(skill_id: String) -> Dictionary:
	return SKILL_DEFS.get(skill_id, {}) as Dictionary


static func get_display_name(skill_id: String) -> String:
	var d: Dictionary = get_def(skill_id)
	return String(d.get("name", skill_id))


static func get_accent_color(skill_id: String) -> Color:
	var d: Dictionary = get_def(skill_id)
	return d.get("color", Color(0.31, 0.94, 0.78)) as Color


static func get_charge_cost(skill_id: String, rank: int) -> int:
	var d: Dictionary = get_def(skill_id)
	if d.is_empty():
		return MAX_CHARGE
	var costs: Array = d.get("charge_costs", [55, 45, 35]) as Array
	var idx: int = clampi(rank, 1, MAX_RANK) - 1
	return int(costs[idx])


static func get_rank_description(skill_id: String, rank: int) -> String:
	var d: Dictionary = get_def(skill_id)
	if d.is_empty():
		return ""
	var descs: Array = d.get("rank_desc", []) as Array
	var idx: int = clampi(rank, 1, MAX_RANK) - 1
	if idx >= 0 and idx < descs.size():
		return String(descs[idx])
	return ""


static func get_unlock_cost(already_unlocked_count: int) -> int:
	return BASE_UNLOCK_COST + UNLOCK_COST_STEP * maxi(0, already_unlocked_count)


static func get_upgrade_cost(current_rank: int, already_unlocked_count: int) -> int:
	if current_rank <= 0:
		return get_unlock_cost(already_unlocked_count)
	if current_rank == 1:
		return RANK_2_COST
	if current_rank == 2:
		return RANK_3_COST
	return -1


static func get_slot_unlock_cost(current_unlocked_slots: int) -> int:
	if current_unlocked_slots < 1 or current_unlocked_slots >= MAX_SLOTS:
		return -1
	return SLOT_UNLOCK_COSTS[current_unlocked_slots]


static func get_oracle_sight_params(rank: int) -> Dictionary:
	var d: Dictionary = get_def("oracle_sight")
	var idx: int = clampi(rank, 1, MAX_RANK) - 1
	return {
		"length_m": float((d["length_m"] as Array)[idx]),
		"bounces": int((d["bounces"] as Array)[idx]),
		"post_cue": bool((d["post_cue"] as Array)[idx]),
		"obj_length_m": float((d["obj_length_m"] as Array)[idx]),
		"obj_bounces": bool((d["obj_bounces"] as Array)[idx]),
	}


static func get_vibrio_safe_radius(rank: int) -> float:
	var d: Dictionary = get_def("vibrio_overdrive")
	var idx: int = clampi(rank, 1, MAX_RANK) - 1
	return float((d["safe_radius"] as Array)[idx])


static func get_power_surge_mps(rank: int) -> float:
	var d: Dictionary = get_def("power_surge")
	var idx: int = clampi(rank, 1, MAX_RANK) - 1
	return float((d["max_power_mps"] as Array)[idx])


static func get_gravity_pocket_scale(rank: int) -> float:
	var d: Dictionary = get_def("gravity_well")
	var idx: int = clampi(rank, 1, MAX_RANK) - 1
	return float((d["pocket_scale"] as Array)[idx])


static func get_midas_multiplier(rank: int) -> float:
	var d: Dictionary = get_def("midas_shot")
	var idx: int = clampi(rank, 1, MAX_RANK) - 1
	return float((d["credit_mult"] as Array)[idx])


static func is_instant_skill(skill_id: String) -> bool:
	var d: Dictionary = get_def(skill_id)
	return bool(d.get("instant", false))


static func get_second_wind_bonus(rank: int) -> int:
	var d: Dictionary = get_def("second_wind")
	var idx: int = clampi(rank, 1, MAX_RANK) - 1
	return int((d["extra_turns"] as Array)[idx])


## Draws a crisp, identifiable procedural vector icon for each skill centered at `center`.
static func draw_skill_symbol(canvas: CanvasItem, skill_id: String, center: Vector2, radius: float, color: Color) -> void:
	var s: float = radius
	var stroke: float = maxf(2.0, s * 0.14)
	match skill_id:
		"oracle_sight":
			# Cosmic eye almond + iris + trajectory ray
			var top_pts := PackedVector2Array()
			var bot_pts := PackedVector2Array()
			for k in range(13):
				var t: float = float(k) / 12.0
				var x: float = lerpf(-s * 0.88, s * 0.88, t)
				var arch: float = sin(t * PI) * s * 0.50
				top_pts.append(center + Vector2(x, -arch))
				bot_pts.append(center + Vector2(x, arch))
			canvas.draw_polyline(top_pts, color, stroke, true)
			canvas.draw_polyline(bot_pts, color, stroke, true)
			canvas.draw_arc(center, s * 0.30, 0.0, TAU, 24, color, stroke, true)
			canvas.draw_circle(center, s * 0.13, color)
			# Small aiming ray dots extending right
			canvas.draw_line(center + Vector2(s * 0.42, -s * 0.42), center + Vector2(s * 0.80, -s * 0.72), color, stroke * 0.85, true)

		"vibrio_overdrive":
			# Cue ball + curved English spin orbit arcs with arrowheads
			canvas.draw_arc(center, s * 0.44, 0.0, TAU, 28, color, stroke, true)
			canvas.draw_circle(center + Vector2(s * 0.14, -s * 0.12), s * 0.11, color)
			canvas.draw_arc(center, s * 0.76, -PI * 0.80, -PI * 0.10, 18, color, stroke, true)
			canvas.draw_arc(center, s * 0.76, PI * 0.20, PI * 0.90, 18, color, stroke, true)
			# Arrowheads
			var tip_a: Vector2 = center + Vector2.from_angle(-PI * 0.10) * (s * 0.76)
			canvas.draw_line(tip_a, tip_a + Vector2(-s * 0.22, -s * 0.14), color, stroke, true)
			canvas.draw_line(tip_a, tip_a + Vector2(-s * 0.06, -s * 0.26), color, stroke, true)
			var tip_b: Vector2 = center + Vector2.from_angle(PI * 0.90) * (s * 0.76)
			canvas.draw_line(tip_b, tip_b + Vector2(s * 0.22, s * 0.14), color, stroke, true)
			canvas.draw_line(tip_b, tip_b + Vector2(s * 0.06, s * 0.26), color, stroke, true)

		"power_surge":
			# Bold kinetic lightning bolt
			var bolt := PackedVector2Array([
				center + Vector2(s * 0.16, -s * 0.86),
				center + Vector2(-s * 0.56, s * 0.06),
				center + Vector2(-s * 0.04, s * 0.06),
				center + Vector2(-s * 0.22, s * 0.86),
				center + Vector2(s * 0.58, -s * 0.10),
				center + Vector2(s * 0.04, -s * 0.10),
			])
			canvas.draw_colored_polygon(bolt, color)

		"gravity_well":
			# Pocket well core + swirling inward gravity arcs
			canvas.draw_circle(center, s * 0.22, color)
			canvas.draw_arc(center, s * 0.48, 0.0, TAU, 24, Color(color.r, color.g, color.b, color.a * 0.65), stroke * 0.8, true)
			for i in range(3):
				var base_a: float = float(i) * (TAU / 3.0) - PI * 0.5
				var pts := PackedVector2Array()
				for k in range(10):
					var f: float = float(k) / 9.0
					var ang: float = base_a + f * 1.15
					var rad: float = lerpf(s * 0.86, s * 0.42, f)
					pts.append(center + Vector2.from_angle(ang) * rad)
				canvas.draw_polyline(pts, color, stroke, true)

		"scratch_shield":
			# Heraldic shield with crisp inner check/cue emblem
			var shield := PackedVector2Array([
				center + Vector2(0.0, -s * 0.82),
				center + Vector2(s * 0.68, -s * 0.52),
				center + Vector2(s * 0.58, s * 0.16),
				center + Vector2(0.0, s * 0.84),
				center + Vector2(-s * 0.58, s * 0.16),
				center + Vector2(-s * 0.68, -s * 0.52),
				center + Vector2(0.0, -s * 0.82),
			])
			canvas.draw_colored_polygon(shield.slice(0, 6), Color(color.r, color.g, color.b, color.a * 0.22))
			canvas.draw_polyline(shield, color, stroke, true)
			canvas.draw_circle(center + Vector2(0.0, -s * 0.02), s * 0.22, color)

		"midas_shot":
			# Radiant 4-point credit star + corner sparkles
			var star := PackedVector2Array([
				center + Vector2(0.0, -s * 0.86),
				center + Vector2(s * 0.22, -s * 0.22),
				center + Vector2(s * 0.86, 0.0),
				center + Vector2(s * 0.22, s * 0.22),
				center + Vector2(0.0, s * 0.86),
				center + Vector2(-s * 0.22, s * 0.22),
				center + Vector2(-s * 0.86, 0.0),
				center + Vector2(-s * 0.22, -s * 0.22),
			])
			canvas.draw_colored_polygon(star, color)
			canvas.draw_circle(center + Vector2(s * 0.54, -s * 0.54), s * 0.11, color)
			canvas.draw_circle(center + Vector2(-s * 0.54, s * 0.54), s * 0.11, color)

		"second_wind":
			# Stylized cosmic heart outline with crisp centered '+' extra-life cross
			var heart := PackedVector2Array([
				center + Vector2(0.0, s * 0.78),
				center + Vector2(-s * 0.68, s * 0.10),
				center + Vector2(-s * 0.78, -s * 0.34),
				center + Vector2(-s * 0.44, -s * 0.68),
				center + Vector2(-s * 0.12, -s * 0.58),
				center + Vector2(0.0, -s * 0.36),
				center + Vector2(s * 0.12, -s * 0.58),
				center + Vector2(s * 0.44, -s * 0.68),
				center + Vector2(s * 0.78, -s * 0.34),
				center + Vector2(s * 0.68, s * 0.10),
				center + Vector2(0.0, s * 0.78),
			])
			canvas.draw_colored_polygon(heart.slice(0, heart.size() - 1), Color(color.r, color.g, color.b, color.a * 0.24))
			canvas.draw_polyline(heart, color, stroke, true)
			var plus_r: float = s * 0.26
			canvas.draw_line(center + Vector2(-plus_r, s * 0.04), center + Vector2(plus_r, s * 0.04), color, stroke * 1.15, true)
			canvas.draw_line(center + Vector2(0.0, s * 0.04 - plus_r), center + Vector2(0.0, s * 0.04 + plus_r), color, stroke * 1.15, true)

		_:
			canvas.draw_arc(center, s * 0.55, 0.0, TAU, 20, color, stroke, true)


## Draws a small padlock icon for locked loadout slots on SkillBar and SkillShopPanel.
static func draw_lock_symbol(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	var s: float = radius
	var stroke: float = maxf(2.0, s * 0.15)
	var body_w: float = s * 1.05
	var body_h: float = s * 0.82
	var body_rect := Rect2(center + Vector2(-body_w * 0.5, -s * 0.06), Vector2(body_w, body_h))
	canvas.draw_rect(body_rect, Color(color.r, color.g, color.b, color.a * 0.25), true)
	canvas.draw_rect(body_rect, color, false, stroke)
	canvas.draw_arc(center + Vector2(0.0, -s * 0.12), s * 0.34, PI, TAU, 16, color, stroke, true)
	canvas.draw_circle(center + Vector2(0.0, s * 0.32), s * 0.12, color)
