class_name BallStyleCatalog
extends RefCounted

## Procedural ball color & style generator for Solo mode visual variety.
##
## Rules enforced on every generated Solo theme:
## - Cue ball (id == 0) is always the standard ivory Vibrio cue ball.
## - Either standard pool balls ("standard") OR a custom palette of K >= 1 colors is used.
## - Whenever a non-standard palette is used, EVERY color present in the rack appears on
##   at least 2 object balls (count >= 2, so K <= floor(object_ball_count / 2)).
## - On symmetrical Solo layouts, colors & styles are placed symmetrically across
##   horizontal mirror pairs while still strictly enforcing count >= 2 per color.

const STYLE_STANDARD: String = "standard"
const STYLE_SOLID: String = "solid"
const STYLE_STRIPE: String = "stripe"
const STYLE_RINGS: String = "rings"
const STYLE_SWIRL: String = "swirl"
const STYLE_SPLIT: String = "split"
const STYLE_DOTS: String = "dots"
const STYLE_NEON_CIRCUIT: String = "neon_circuit"
const STYLE_SOLAR_NOVA: String = "solar_nova"

const CUSTOM_STYLES: Array[String] = [
	STYLE_SOLID,
	STYLE_STRIPE,
	STYLE_RINGS,
	STYLE_SWIRL,
	STYLE_SPLIT,
	STYLE_DOTS,
	STYLE_NEON_CIRCUIT,
	STYLE_SOLAR_NOVA,
]

# High-contrast jewel/billiard swatches curated to pop clearly against the emerald-teal felt
# and remain unmistakably distinct from the ivory cue ball.
const SWATCHES: Array[Dictionary] = [
	{"id": "crimson", "hue": "red", "color": "#dc242e", "accent": "#f5f2e8"},
	{"id": "gold", "hue": "yellow", "color": "#f5c71f", "accent": "#1c1f26"},
	{"id": "cobalt", "hue": "blue", "color": "#245edc", "accent": "#f5f2e8"},
	{"id": "violet", "hue": "purple", "color": "#8f33c7", "accent": "#f5e8ff"},
	{"id": "tangerine", "hue": "orange", "color": "#f5701a", "accent": "#f5f2e8"},
	{"id": "magenta", "hue": "pink", "color": "#e02e94", "accent": "#f5f2e8"},
	{"id": "obsidian", "hue": "dark", "color": "#1a1d24", "accent": "#f2cf5c"},
	{"id": "maroon", "hue": "red", "color": "#8f1f38", "accent": "#f5e6d0"},
	{"id": "sky", "hue": "blue", "color": "#3dade8", "accent": "#132030"},
	{"id": "coral", "hue": "red", "color": "#f55c69", "accent": "#f5f2e8"},
]

const STANDARD_THEME_CHANCE: float = 0.40


static func is_valid_custom_style(style_name: String) -> bool:
	return CUSTOM_STYLES.has(style_name)


static func get_swatch_by_id(swatch_id: String) -> Dictionary:
	for s in SWATCHES:
		if String(s["id"]) == swatch_id:
			return s
	return SWATCHES[0]


## Generates a complete visual theme dictionary for a Solo rack:
## {
##   "is_standard": bool,
##   "signature": String,
##   "color_count": int, # 0 if standard, else 1..5
##   "balls": { "<ball_id>": { "style": String, "color": String, "accent": String, "color_id": String } }
## }
static func generate_solo_theme(
	balls: Array[BallState],
	bounds: Rect2,
	is_symmetrical: bool,
	exclude_signature: String = "",
	forced_standard: int = -1, # -1 = random, 0 = force custom, 1 = force standard
	forced_color_count: int = 0, # 0 = random valid K >= 1
	forced_style: String = "", # "" = random single or mixed style
	allowed_swatch_ids: Array[String] = [] # empty = all curated SWATCHES
) -> Dictionary:
	var obj_balls: Array[BallState] = []
	for b in balls:
		if b.id != 0:
			obj_balls.append(b)

	var n: int = obj_balls.size()
	if n < 2:
		return {"is_standard": true, "signature": "standard", "color_count": 0, "balls": {}}

	var use_standard: bool = false
	if forced_standard == 1:
		use_standard = true
	elif forced_standard == 0:
		use_standard = false
	else:
		# Allow standard balls 40% of the time when previous was custom, avoiding back-to-back standard repeats
		use_standard = (exclude_signature != "standard") and (randf() < STANDARD_THEME_CHANCE)

	if use_standard:
		return {"is_standard": true, "signature": "standard", "color_count": 0, "balls": {}}

	var swatch_pool: Array[Dictionary] = _get_filtered_swatches(allowed_swatch_ids)
	var max_k: int = mini(mini(5, swatch_pool.size()), int(n / 2))
	max_k = maxi(1, max_k)
	var k: int = 1
	if forced_color_count >= 1:
		k = clampi(forced_color_count, 1, max_k)
	else:
		k = _pick_color_count(max_k)

	# Pick K distinct swatches (avoiding identical signature back-to-back when possible)
	var picked_swatches: Array[Dictionary] = _pick_distinct_swatches(k, swatch_pool)
	var style_per_color: Array[String] = _pick_styles_for_colors(k, forced_style)

	var sig_parts: PackedStringArray = PackedStringArray()
	for idx in range(k):
		sig_parts.append("%s:%s" % [String(picked_swatches[idx]["id"]), style_per_color[idx]])
	var signature: String = "|".join(sig_parts)

	# Re-roll once if we accidentally matched the exact previous signature
	if signature == exclude_signature and forced_style == "" and forced_color_count == 0:
		picked_swatches = _pick_distinct_swatches(k, swatch_pool)
		style_per_color = _pick_styles_for_colors(k, "")
		sig_parts.clear()
		for idx in range(k):
			sig_parts.append("%s:%s" % [String(picked_swatches[idx]["id"]), style_per_color[idx]])
		signature = "|".join(sig_parts)

	# Assign each object ball to a color index [0..k-1] with strict count >= 2 guarantee
	var ball_color_idx: Dictionary = {} # int ball_id -> int color_idx
	if is_symmetrical:
		ball_color_idx = _assign_colors_symmetrically(obj_balls, bounds, k)
	else:
		ball_color_idx = _assign_colors_for_rack(obj_balls, k)

	var balls_map: Dictionary = {}
	for b in obj_balls:
		var c_idx: int = clampi(int(ball_color_idx.get(b.id, 0)), 0, k - 1)
		var sw: Dictionary = picked_swatches[c_idx]
		balls_map[str(b.id)] = {
			"style": style_per_color[c_idx],
			"color": String(sw["color"]),
			"accent": String(sw["accent"]),
			"color_id": String(sw["id"]),
		}

	return {
		"is_standard": false,
		"signature": signature,
		"color_count": k,
		"balls": balls_map,
	}


static func _pick_color_count(max_k: int) -> int:
	if max_k <= 1:
		return 1
	# Weighted toward punchy 2, 3, 4 color themes while still including sleek 1-color and rich 5-color sets
	var weights: Array[float] = [0.14, 0.34, 0.26, 0.18, 0.08]
	var total_w: float = 0.0
	for i in range(max_k):
		total_w += weights[mini(i, weights.size() - 1)]
	var roll: float = randf() * total_w
	var accum: float = 0.0
	for i in range(max_k):
		accum += weights[mini(i, weights.size() - 1)]
		if roll <= accum:
			return i + 1
	return max_k


## Generates a Solo ball visual theme strictly honoring the player's CR-unlocked
## Ball Skins and per-skin color palettes (used in Solo mode; 8-Ball/9-Ball stay classic).
static func generate_solo_theme_for_progression(
	prog: Dictionary,
	balls: Array[BallState],
	bounds: Rect2,
	is_symmetrical: bool,
	exclude_signature: String = ""
) -> Dictionary:
	var equipped_skin: String = ProgressionManager.get_equipped_ball_skin(prog)
	if equipped_skin == "standard_classic":
		return {
			"is_standard": true,
			"signature": "standard",
			"color_count": 0,
			"balls": {},
			"skin_id": "standard_classic",
			"palette_id": "",
		}

	var chosen_skin: String = equipped_skin
	var chosen_palette: String = ""

	if equipped_skin == "random_unlocked":
		var owned_custom_skins: Array[String] = []
		for sid in ThemeCatalog.BALL_SKIN_IDS:
			if sid == "standard_classic" or sid == "random_unlocked":
				continue
			if ProgressionManager.is_ball_skin_unlocked(prog, sid):
				owned_custom_skins.append(sid)

		if owned_custom_skins.is_empty():
			return {
				"is_standard": true,
				"signature": "standard",
				"color_count": 0,
				"balls": {},
				"skin_id": "standard_classic",
				"palette_id": "",
			}

		# 20% chance of classic regulation inside Random Unlocked Mix (never back-to-back)
		if exclude_signature != "standard" and randf() < 0.20:
			return {
				"is_standard": true,
				"signature": "standard",
				"color_count": 0,
				"balls": {},
				"skin_id": "standard_classic",
				"palette_id": "",
			}

		chosen_skin = owned_custom_skins[randi() % owned_custom_skins.size()]
		var owned_pals: Array[String] = ProgressionManager.get_unlocked_cosmetic_colors(prog, ThemeCatalog.CAT_BALL, chosen_skin)
		if not owned_pals.is_empty():
			chosen_palette = owned_pals[randi() % owned_pals.size()]
		else:
			chosen_palette = ThemeCatalog.get_default_color_id(ThemeCatalog.CAT_BALL, chosen_skin)
	else:
		chosen_palette = ProgressionManager.get_equipped_cosmetic_color(prog, ThemeCatalog.CAT_BALL, chosen_skin)

	var skin_def: Dictionary = ThemeCatalog.get_ball_skin(chosen_skin)
	var style_name: String = String(skin_def.get("ball_style", STYLE_SOLID))
	if not is_valid_custom_style(style_name):
		return {
			"is_standard": true,
			"signature": "standard",
			"color_count": 0,
			"balls": {},
			"skin_id": "standard_classic",
			"palette_id": "",
		}

	var swatch_ids: Array[String] = ThemeCatalog.get_ball_palette_swatch_ids(chosen_palette)
	var result: Dictionary = generate_solo_theme(
		balls,
		bounds,
		is_symmetrical,
		exclude_signature,
		0,
		0,
		style_name,
		swatch_ids
	)
	result["skin_id"] = chosen_skin
	result["palette_id"] = chosen_palette
	return result


static func _get_filtered_swatches(allowed_ids: Array[String]) -> Array[Dictionary]:
	if allowed_ids.is_empty():
		return SWATCHES.duplicate()
	var filtered: Array[Dictionary] = []
	for sw in SWATCHES:
		if allowed_ids.has(String(sw["id"])):
			filtered.append(sw)
	return filtered if not filtered.is_empty() else SWATCHES.duplicate()


static func _pick_distinct_swatches(k: int, source_pool: Array[Dictionary] = []) -> Array[Dictionary]:
	var pool: Array[Dictionary] = source_pool.duplicate() if not source_pool.is_empty() else SWATCHES.duplicate()
	pool.shuffle()
	var result: Array[Dictionary] = []
	var used_hues: Dictionary = {}
	# First pass: maximize color contrast by picking distinct hue families
	for sw in pool:
		if result.size() >= k:
			break
		var h: String = String(sw.get("hue", sw["id"]))
		if not used_hues.has(h):
			used_hues[h] = true
			result.append(sw)
	# Second pass (if k > unique hue count): fill remaining from unused swatches
	for sw in pool:
		if result.size() >= k:
			break
		if not result.has(sw):
			result.append(sw)
	return result


static func _pick_styles_for_colors(k: int, forced_style: String) -> Array[String]:
	var styles: Array[String] = []
	if forced_style != "" and is_valid_custom_style(forced_style):
		for _i in range(k):
			styles.append(forced_style)
		return styles

	var pool: Array[String] = CUSTOM_STYLES.duplicate()
	pool.shuffle()

	# ~55% cohesive single style across the rack; ~45% complementary distinct style per color (when k >= 2)
	var mix_styles: bool = (k >= 2) and (randf() < 0.45)
	if not mix_styles:
		var chosen: String = pool[0]
		for _i in range(k):
			styles.append(chosen)
	else:
		for i in range(k):
			styles.append(pool[i % pool.size()])
	return styles


## Partitions object balls into horizontal mirror pairs + paired opposite centerline balls,
## guaranteeing both left-right mirror symmetry AND count(c) >= 2 for every color c in [0..k-1].
static func _assign_colors_symmetrically(
	obj_balls: Array[BallState],
	bounds: Rect2,
	k: int
) -> Dictionary:
	var cx: float = bounds.get_center().x
	var used: Dictionary = {} # int index -> bool
	var pair_groups: Array = [] # Array of Array[int] (each of length 2)
	var center_indices: Array[int] = []

	for i in range(obj_balls.size()):
		if used.has(i):
			continue
		var p: Vector2 = obj_balls[i].position
		if absf(p.x - cx) <= 0.002:
			used[i] = true
			center_indices.append(i)
			continue

		var mirror := Vector2(cx * 2.0 - p.x, p.y)
		var partner: int = -1
		var best_d: float = 0.005
		for j in range(i + 1, obj_balls.size()):
			if used.has(j):
				continue
			var d: float = obj_balls[j].position.distance_to(mirror)
			if d < best_d:
				best_d = d
				partner = j

		used[i] = true
		if partner >= 0:
			used[partner] = true
			pair_groups.append([obj_balls[i].id, obj_balls[partner].id])
		else:
			center_indices.append(i)

	# Sort centerline balls top-to-bottom and pair outer-most top/bottom together symmetrically
	center_indices.sort_custom(func(a: int, b: int) -> bool:
		return obj_balls[a].position.y < obj_balls[b].position.y
	)
	var left_ptr: int = 0
	var right_ptr: int = center_indices.size() - 1
	while left_ptr < right_ptr:
		pair_groups.append([obj_balls[center_indices[left_ptr]].id, obj_balls[center_indices[right_ptr]].id])
		left_ptr += 1
		right_ptr -= 1

	var odd_center_id: int = obj_balls[center_indices[left_ptr]].id if left_ptr == right_ptr else -1

	# Clamp k safely in case a future layout had unusual geometry
	var eff_k: int = clampi(k, 1, maxi(1, pair_groups.size()))

	# Randomly pick between banded (contiguous) or alternating symmetry rhythms
	var use_banded: bool = randf() < 0.5
	var assignments: Dictionary = {}
	var g_count: int = pair_groups.size()
	for g_idx in range(g_count):
		var c_idx: int = (g_idx * eff_k) / g_count if use_banded else (g_idx % eff_k)
		var pair: Array = pair_groups[g_idx] as Array
		assignments[int(pair[0])] = c_idx
		assignments[int(pair[1])] = c_idx

	if odd_center_id >= 0:
		# Assign the lone middle ball to color 0 (already guaranteed >= 2 balls -> becomes >= 3)
		assignments[odd_center_id] = 0

	return assignments


## Distributes N object balls across K colors as evenly as possible (every color gets >= 2 balls).
static func _assign_colors_for_rack(obj_balls: Array[BallState], k: int) -> Dictionary:
	var n: int = obj_balls.size()
	var eff_k: int = clampi(k, 1, maxi(1, int(n / 2)))
	var slots: Array[int] = []
	var base: int = int(n / eff_k)
	var rem: int = n % eff_k
	for c_idx in range(eff_k):
		var count_for_c: int = base + (1 if c_idx < rem else 0)
		for _m in range(count_for_c):
			slots.append(c_idx)

	# ~50% tidy row-striped order, ~50% shuffled mosaic across the rack
	if randf() < 0.5:
		slots.shuffle()

	var assignments: Dictionary = {}
	for i in range(n):
		assignments[obj_balls[i].id] = slots[i]
	return assignments


## Sanitizes a deserialized solo_ball_visuals dictionary loaded from disk.
static func sanitize_theme(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = raw as Dictionary
	if d.is_empty():
		return {}
	var is_std: bool = bool(d.get("is_standard", true))
	if is_std:
		return {"is_standard": true, "signature": "standard", "color_count": 0, "balls": {}}
	var raw_balls: Variant = d.get("balls", {})
	if typeof(raw_balls) != TYPE_DICTIONARY or (raw_balls as Dictionary).is_empty():
		return {}
	var clean_balls: Dictionary = {}
	for key in (raw_balls as Dictionary).keys():
		var entry_v: Variant = (raw_balls as Dictionary)[key]
		if typeof(entry_v) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = entry_v as Dictionary
		var st: String = String(entry.get("style", STYLE_SOLID))
		if not is_valid_custom_style(st):
			st = STYLE_SOLID
		clean_balls[str(key)] = {
			"style": st,
			"color": String(entry.get("color", "#dc242e")),
			"accent": String(entry.get("accent", "#f5f2e8")),
			"color_id": String(entry.get("color_id", "crimson")),
		}
	return {
		"is_standard": false,
		"signature": String(d.get("signature", "")),
		"color_count": maxi(1, int(d.get("color_count", 1))),
		"balls": clean_balls,
		"skin_id": String(d.get("skin_id", "")),
		"palette_id": String(d.get("palette_id", "")),
	}
