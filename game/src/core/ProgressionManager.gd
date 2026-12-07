class_name ProgressionManager
extends RefCounted

## Deterministic Credit economy, Skill Shop & Loadout transactions,
## and in-match Oracle Charge / 1-shot Active Skill session manager.

# Meta-progression Credit (CR) payouts (~30-60 CR per strong game against 15,950 CR mastery)
const BALL_POCKET_CR: int = 1
const BANK_SHOT_CR: int = 5
const MULTI_POT_CR: int = 4
const STREAK_SHOT_CR: int = 1

const SOLO_CLEAR_BONUS_PER_BALL: float = 0.8 # 15 balls -> +12 CR, 6 balls -> +5 CR
const SOLO_EFFICIENCY_FAST_SLACK: int = 3    # shots <= N + 3 (<=18 for 15-ball)
const SOLO_EFFICIENCY_FAST_PER_BALL: float = 0.5334 # 15 balls -> +8 CR, 6 balls -> +3 CR
const SOLO_EFFICIENCY_GOOD_SLACK: int = 6    # shots <= N + 6 (<=21 for 15-ball)
const SOLO_EFFICIENCY_GOOD_PER_BALL: float = 0.2667 # 15 balls -> +4 CR, 6 balls -> +2 CR
const COMPETITIVE_WIN_BONUS_CR: int = 20

# In-match Oracle Charge (0..150) accrual (~3-5 good shots to activate Rank 1 skills)
const BALL_POCKET_CHARGE: int = 10
const BANK_SHOT_CHARGE: int = 15
const MULTI_POT_CHARGE: int = 15
const STREAK_STEP_CHARGE: int = 5
const STREAK_CAP_CHARGE: int = 25


static func default_progression() -> Dictionary:
	return {
		"version": 1,
		"credits": 0,
		"unlocked_slots": 1,
		"skill_ranks": {},
		"equipped_skills": [],
		"unlocked_themes": ThemeCatalog.get_free_theme_ids(),
		"unlocked_cues": ThemeCatalog.get_free_cue_ids(),
		"unlocked_fx": ThemeCatalog.get_free_fx_ids(),
		"unlocked_ball_skins": ThemeCatalog.get_free_ball_skin_ids(),
		"equipped_theme": ThemeCatalog.DEFAULT_THEME_ID,
		"equipped_cue": ThemeCatalog.DEFAULT_CUE_ID,
		"equipped_fx": ThemeCatalog.DEFAULT_FX_ID,
		"equipped_ball_skin": ThemeCatalog.DEFAULT_BALL_SKIN_ID,
		"unlocked_colors": {},
		"equipped_colors": {},
	}


static func sanitize_progression(raw: Dictionary) -> Dictionary:
	var credits: int = maxi(0, int(raw.get("credits", 0)))
	var unlocked_slots: int = clampi(int(raw.get("unlocked_slots", 1)), 1, SkillCatalog.MAX_SLOTS)

	var clean_ranks: Dictionary = {}
	var raw_ranks: Variant = raw.get("skill_ranks", {})
	if typeof(raw_ranks) == TYPE_DICTIONARY:
		for k in (raw_ranks as Dictionary).keys():
			var sid: String = String(k)
			if SkillCatalog.is_valid_skill(sid):
				var rk: int = clampi(int((raw_ranks as Dictionary)[k]), 0, SkillCatalog.MAX_RANK)
				if rk >= 1:
					clean_ranks[sid] = rk

	var clean_equipped: Array[String] = []
	var raw_eq: Variant = raw.get("equipped_skills", [])
	if typeof(raw_eq) == TYPE_ARRAY:
		for item in (raw_eq as Array):
			var sid: String = String(item)
			if clean_ranks.has(sid) and not clean_equipped.has(sid) and clean_equipped.size() < unlocked_slots:
				clean_equipped.append(sid)

	# Cosmetics: always guarantee free starter items exist (backwards-compatible save upgrade)
	var clean_themes: Array[String] = ThemeCatalog.get_free_theme_ids()
	var raw_themes: Variant = raw.get("unlocked_themes", [])
	if typeof(raw_themes) == TYPE_ARRAY:
		for item in (raw_themes as Array):
			var tid: String = String(item)
			if ThemeCatalog.is_valid_theme(tid) and not clean_themes.has(tid):
				clean_themes.append(tid)

	var clean_cues: Array[String] = ThemeCatalog.get_free_cue_ids()
	var raw_cues: Variant = raw.get("unlocked_cues", [])
	if typeof(raw_cues) == TYPE_ARRAY:
		for item in (raw_cues as Array):
			var cid: String = String(item)
			if ThemeCatalog.is_valid_cue(cid) and not clean_cues.has(cid):
				clean_cues.append(cid)

	var clean_fx: Array[String] = ThemeCatalog.get_free_fx_ids()
	var raw_fx: Variant = raw.get("unlocked_fx", [])
	if typeof(raw_fx) == TYPE_ARRAY:
		for item in (raw_fx as Array):
			var fid: String = String(item)
			if ThemeCatalog.is_valid_fx(fid) and not clean_fx.has(fid):
				clean_fx.append(fid)

	var clean_ball_skins: Array[String] = ThemeCatalog.get_free_ball_skin_ids()
	var raw_skins: Variant = raw.get("unlocked_ball_skins", [])
	if typeof(raw_skins) == TYPE_ARRAY:
		for item in (raw_skins as Array):
			var bid: String = String(item)
			if ThemeCatalog.is_valid_ball_skin(bid) and not clean_ball_skins.has(bid):
				clean_ball_skins.append(bid)

	var eq_theme: String = String(raw.get("equipped_theme", ThemeCatalog.DEFAULT_THEME_ID))
	if not clean_themes.has(eq_theme):
		eq_theme = ThemeCatalog.DEFAULT_THEME_ID

	var eq_cue: String = String(raw.get("equipped_cue", ThemeCatalog.DEFAULT_CUE_ID))
	if not clean_cues.has(eq_cue):
		eq_cue = ThemeCatalog.DEFAULT_CUE_ID

	var eq_fx: String = String(raw.get("equipped_fx", ThemeCatalog.DEFAULT_FX_ID))
	if not clean_fx.has(eq_fx):
		eq_fx = ThemeCatalog.DEFAULT_FX_ID

	var eq_ball_skin: String = String(raw.get("equipped_ball_skin", ThemeCatalog.DEFAULT_BALL_SKIN_ID))
	if not clean_ball_skins.has(eq_ball_skin):
		eq_ball_skin = ThemeCatalog.DEFAULT_BALL_SKIN_ID

	# Per-item color unlocks & equipped color selections
	var clean_unlocked_colors: Dictionary = {}
	var raw_uc: Variant = raw.get("unlocked_colors", {})
	if typeof(raw_uc) == TYPE_DICTIONARY:
		for composite_k in (raw_uc as Dictionary).keys():
			var key_str: String = String(composite_k)
			var parts: PackedStringArray = key_str.split(":", false, 1)
			if parts.size() != 2:
				continue
			var cat: String = parts[0]
			var item_id: String = parts[1]
			if not _is_item_in_clean_lists(cat, item_id, clean_themes, clean_cues, clean_fx, clean_ball_skins):
				continue
			var def_c: String = ThemeCatalog.get_default_color_id(cat, item_id)
			var arr_v: Variant = (raw_uc as Dictionary)[composite_k]
			if typeof(arr_v) != TYPE_ARRAY:
				continue
			var clean_list: Array[String] = []
			if def_c != "":
				clean_list.append(def_c)
			for c_item in (arr_v as Array):
				var cid: String = String(c_item)
				if ThemeCatalog.is_valid_color(cat, item_id, cid) and not clean_list.has(cid):
					clean_list.append(cid)
			if not clean_list.is_empty():
				clean_unlocked_colors[key_str] = clean_list

	var clean_equipped_colors: Dictionary = {}
	var raw_ec: Variant = raw.get("equipped_colors", {})
	if typeof(raw_ec) == TYPE_DICTIONARY:
		for composite_k in (raw_ec as Dictionary).keys():
			var key_str: String = String(composite_k)
			var parts: PackedStringArray = key_str.split(":", false, 1)
			if parts.size() != 2:
				continue
			var cat: String = parts[0]
			var item_id: String = parts[1]
			if not _is_item_in_clean_lists(cat, item_id, clean_themes, clean_cues, clean_fx, clean_ball_skins):
				continue
			var cid: String = String((raw_ec as Dictionary)[composite_k])
			var def_c: String = ThemeCatalog.get_default_color_id(cat, item_id)
			var owned_list: Array = clean_unlocked_colors.get(key_str, []) as Array
			if cid != "" and (cid == def_c or owned_list.has(cid)) and ThemeCatalog.is_valid_color(cat, item_id, cid):
				clean_equipped_colors[key_str] = cid

	return {
		"version": 1,
		"credits": credits,
		"unlocked_slots": unlocked_slots,
		"skill_ranks": clean_ranks,
		"equipped_skills": clean_equipped,
		"unlocked_themes": clean_themes,
		"unlocked_cues": clean_cues,
		"unlocked_fx": clean_fx,
		"unlocked_ball_skins": clean_ball_skins,
		"equipped_theme": eq_theme,
		"equipped_cue": eq_cue,
		"equipped_fx": eq_fx,
		"equipped_ball_skin": eq_ball_skin,
		"unlocked_colors": clean_unlocked_colors,
		"equipped_colors": clean_equipped_colors,
	}


static func _is_item_in_clean_lists(
	category: String,
	item_id: String,
	themes: Array[String],
	cues: Array[String],
	fx_list: Array[String],
	skins: Array[String]
) -> bool:
	match category:
		ThemeCatalog.CAT_THEME:
			return themes.has(item_id)
		ThemeCatalog.CAT_CUE:
			return cues.has(item_id)
		ThemeCatalog.CAT_FX:
			return fx_list.has(item_id)
		ThemeCatalog.CAT_BALL:
			return skins.has(item_id)
		_:
			return false


static func get_unlocked_skill_count(prog: Dictionary) -> int:
	var ranks: Dictionary = prog.get("skill_ranks", {}) as Dictionary
	var n: int = 0
	for k in ranks.keys():
		if SkillCatalog.is_valid_skill(String(k)) and int(ranks[k]) >= 1:
			n += 1
	return n


static func get_skill_rank(prog: Dictionary, skill_id: String) -> int:
	var ranks: Dictionary = prog.get("skill_ranks", {}) as Dictionary
	return clampi(int(ranks.get(skill_id, 0)), 0, SkillCatalog.MAX_RANK)


static func get_next_skill_cost(prog: Dictionary, skill_id: String) -> int:
	if not SkillCatalog.is_valid_skill(skill_id):
		return -1
	var rank: int = get_skill_rank(prog, skill_id)
	if rank >= SkillCatalog.MAX_RANK:
		return -1
	return SkillCatalog.get_upgrade_cost(rank, get_unlocked_skill_count(prog))


static func get_next_slot_cost(prog: Dictionary) -> int:
	var slots: int = clampi(int(prog.get("unlocked_slots", 1)), 1, SkillCatalog.MAX_SLOTS)
	return SkillCatalog.get_slot_unlock_cost(slots)


static func is_skill_equipped(prog: Dictionary, skill_id: String) -> bool:
	var eq: Array = prog.get("equipped_skills", []) as Array
	return eq.has(skill_id)


static func has_affordable_purchase(prog: Dictionary) -> bool:
	var credits: int = int(prog.get("credits", 0))
	var slot_cost: int = get_next_slot_cost(prog)
	if slot_cost > 0 and credits >= slot_cost:
		return true
	for sid in SkillCatalog.SKILL_IDS:
		var c: int = get_next_skill_cost(prog, sid)
		if c > 0 and credits >= c:
			return true
	for tid in ThemeCatalog.THEME_IDS:
		if not is_theme_unlocked(prog, tid):
			var tc: int = ThemeCatalog.get_theme_cost(tid)
			if tc > 0 and credits >= tc:
				return true
		elif _has_affordable_color(prog, ThemeCatalog.CAT_THEME, tid, credits):
			return true
	for cid in ThemeCatalog.CUE_IDS:
		if not is_cue_unlocked(prog, cid):
			var cc: int = ThemeCatalog.get_cue_cost(cid)
			if cc > 0 and credits >= cc:
				return true
		elif _has_affordable_color(prog, ThemeCatalog.CAT_CUE, cid, credits):
			return true
	for fid in ThemeCatalog.FX_IDS:
		if not is_fx_unlocked(prog, fid):
			var fc: int = ThemeCatalog.get_fx_cost(fid)
			if fc > 0 and credits >= fc:
				return true
		elif _has_affordable_color(prog, ThemeCatalog.CAT_FX, fid, credits):
			return true
	for bid in ThemeCatalog.BALL_SKIN_IDS:
		if not is_ball_skin_unlocked(prog, bid):
			var bc: int = ThemeCatalog.get_ball_skin_cost(bid)
			if bc > 0 and credits >= bc:
				return true
		elif _has_affordable_color(prog, ThemeCatalog.CAT_BALL, bid, credits):
			return true
	return false


static func _has_affordable_color(prog: Dictionary, category: String, item_id: String, credits: int) -> bool:
	for c_entry in ThemeCatalog.get_item_colors(category, item_id):
		var cid: String = String(c_entry["id"])
		var c_cost: int = int(c_entry["cost"])
		if c_cost > 0 and credits >= c_cost and not is_cosmetic_color_unlocked(prog, category, item_id, cid):
			return true
	return false


static func is_theme_unlocked(prog: Dictionary, theme_id: String) -> bool:
	if not ThemeCatalog.is_valid_theme(theme_id):
		return false
	if ThemeCatalog.get_theme_cost(theme_id) <= 0:
		return true
	var arr: Array = prog.get("unlocked_themes", []) as Array
	return arr.has(theme_id)


static func is_cue_unlocked(prog: Dictionary, cue_id: String) -> bool:
	if not ThemeCatalog.is_valid_cue(cue_id):
		return false
	if ThemeCatalog.get_cue_cost(cue_id) <= 0:
		return true
	var arr: Array = prog.get("unlocked_cues", []) as Array
	return arr.has(cue_id)


static func get_equipped_theme(prog: Dictionary) -> String:
	var tid: String = String(prog.get("equipped_theme", ThemeCatalog.DEFAULT_THEME_ID))
	return tid if is_theme_unlocked(prog, tid) else ThemeCatalog.DEFAULT_THEME_ID


static func get_equipped_cue(prog: Dictionary) -> String:
	var cid: String = String(prog.get("equipped_cue", ThemeCatalog.DEFAULT_CUE_ID))
	return cid if is_cue_unlocked(prog, cid) else ThemeCatalog.DEFAULT_CUE_ID


static func purchase_theme(prog: Dictionary, theme_id: String, auto_equip: bool = true) -> Dictionary:
	if not ThemeCatalog.is_valid_theme(theme_id):
		return {"ok": false, "reason": "invalid_theme"}
	if is_theme_unlocked(prog, theme_id):
		return {"ok": false, "reason": "already_unlocked"}
	var cost: int = ThemeCatalog.get_theme_cost(theme_id)
	var credits: int = int(prog.get("credits", 0))
	if credits < cost:
		return {"ok": false, "reason": "insufficient_credits", "cost": cost}
	prog["credits"] = credits - cost
	var unlocked: Array[String] = ThemeCatalog.get_free_theme_ids()
	for item in (prog.get("unlocked_themes", []) as Array):
		var s: String = String(item)
		if ThemeCatalog.is_valid_theme(s) and not unlocked.has(s):
			unlocked.append(s)
	if not unlocked.has(theme_id):
		unlocked.append(theme_id)
	prog["unlocked_themes"] = unlocked
	if auto_equip:
		prog["equipped_theme"] = theme_id
	return {
		"ok": true,
		"cost": cost,
		"theme_id": theme_id,
		"remaining_credits": int(prog["credits"]),
	}


static func equip_theme(prog: Dictionary, theme_id: String) -> Dictionary:
	if not is_theme_unlocked(prog, theme_id):
		return {"ok": false, "reason": "not_unlocked"}
	prog["equipped_theme"] = theme_id
	return {"ok": true, "equipped_theme": theme_id}


static func purchase_cue(prog: Dictionary, cue_id: String, auto_equip: bool = true) -> Dictionary:
	if not ThemeCatalog.is_valid_cue(cue_id):
		return {"ok": false, "reason": "invalid_cue"}
	if is_cue_unlocked(prog, cue_id):
		return {"ok": false, "reason": "already_unlocked"}
	var cost: int = ThemeCatalog.get_cue_cost(cue_id)
	var credits: int = int(prog.get("credits", 0))
	if credits < cost:
		return {"ok": false, "reason": "insufficient_credits", "cost": cost}
	prog["credits"] = credits - cost
	var unlocked: Array[String] = ThemeCatalog.get_free_cue_ids()
	for item in (prog.get("unlocked_cues", []) as Array):
		var s: String = String(item)
		if ThemeCatalog.is_valid_cue(s) and not unlocked.has(s):
			unlocked.append(s)
	if not unlocked.has(cue_id):
		unlocked.append(cue_id)
	prog["unlocked_cues"] = unlocked
	if auto_equip:
		prog["equipped_cue"] = cue_id
	return {
		"ok": true,
		"cost": cost,
		"cue_id": cue_id,
		"remaining_credits": int(prog["credits"]),
	}


static func equip_cue(prog: Dictionary, cue_id: String) -> Dictionary:
	if not is_cue_unlocked(prog, cue_id):
		return {"ok": false, "reason": "not_unlocked"}
	prog["equipped_cue"] = cue_id
	return {"ok": true, "equipped_cue": cue_id}


static func is_fx_unlocked(prog: Dictionary, fx_id: String) -> bool:
	if not ThemeCatalog.is_valid_fx(fx_id):
		return false
	if ThemeCatalog.get_fx_cost(fx_id) <= 0:
		return true
	var arr: Array = prog.get("unlocked_fx", []) as Array
	return arr.has(fx_id)


static func get_equipped_fx(prog: Dictionary) -> String:
	var fid: String = String(prog.get("equipped_fx", ThemeCatalog.DEFAULT_FX_ID))
	return fid if is_fx_unlocked(prog, fid) else ThemeCatalog.DEFAULT_FX_ID


static func purchase_fx(prog: Dictionary, fx_id: String, auto_equip: bool = true) -> Dictionary:
	if not ThemeCatalog.is_valid_fx(fx_id):
		return {"ok": false, "reason": "invalid_fx"}
	if is_fx_unlocked(prog, fx_id):
		return {"ok": false, "reason": "already_unlocked"}
	var cost: int = ThemeCatalog.get_fx_cost(fx_id)
	var credits: int = int(prog.get("credits", 0))
	if credits < cost:
		return {"ok": false, "reason": "insufficient_credits", "cost": cost}
	prog["credits"] = credits - cost
	var unlocked: Array[String] = ThemeCatalog.get_free_fx_ids()
	for item in (prog.get("unlocked_fx", []) as Array):
		var s: String = String(item)
		if ThemeCatalog.is_valid_fx(s) and not unlocked.has(s):
			unlocked.append(s)
	if not unlocked.has(fx_id):
		unlocked.append(fx_id)
	prog["unlocked_fx"] = unlocked
	if auto_equip:
		prog["equipped_fx"] = fx_id
	return {
		"ok": true,
		"cost": cost,
		"fx_id": fx_id,
		"remaining_credits": int(prog["credits"]),
	}


static func equip_fx(prog: Dictionary, fx_id: String) -> Dictionary:
	if not is_fx_unlocked(prog, fx_id):
		return {"ok": false, "reason": "not_unlocked"}
	prog["equipped_fx"] = fx_id
	return {"ok": true, "equipped_fx": fx_id}


static func is_ball_skin_unlocked(prog: Dictionary, skin_id: String) -> bool:
	if not ThemeCatalog.is_valid_ball_skin(skin_id):
		return false
	if ThemeCatalog.get_ball_skin_cost(skin_id) <= 0:
		return true
	var arr: Array = prog.get("unlocked_ball_skins", []) as Array
	return arr.has(skin_id)


static func get_equipped_ball_skin(prog: Dictionary) -> String:
	var bid: String = String(prog.get("equipped_ball_skin", ThemeCatalog.DEFAULT_BALL_SKIN_ID))
	return bid if is_ball_skin_unlocked(prog, bid) else ThemeCatalog.DEFAULT_BALL_SKIN_ID


static func purchase_ball_skin(prog: Dictionary, skin_id: String, auto_equip: bool = true) -> Dictionary:
	if not ThemeCatalog.is_valid_ball_skin(skin_id):
		return {"ok": false, "reason": "invalid_ball_skin"}
	if is_ball_skin_unlocked(prog, skin_id):
		return {"ok": false, "reason": "already_unlocked"}
	var cost: int = ThemeCatalog.get_ball_skin_cost(skin_id)
	var credits: int = int(prog.get("credits", 0))
	if credits < cost:
		return {"ok": false, "reason": "insufficient_credits", "cost": cost}
	prog["credits"] = credits - cost
	var unlocked: Array[String] = ThemeCatalog.get_free_ball_skin_ids()
	for item in (prog.get("unlocked_ball_skins", []) as Array):
		var s: String = String(item)
		if ThemeCatalog.is_valid_ball_skin(s) and not unlocked.has(s):
			unlocked.append(s)
	if not unlocked.has(skin_id):
		unlocked.append(skin_id)
	prog["unlocked_ball_skins"] = unlocked
	if auto_equip:
		prog["equipped_ball_skin"] = skin_id
	return {
		"ok": true,
		"cost": cost,
		"skin_id": skin_id,
		"remaining_credits": int(prog["credits"]),
	}


static func equip_ball_skin(prog: Dictionary, skin_id: String) -> Dictionary:
	if not is_ball_skin_unlocked(prog, skin_id):
		return {"ok": false, "reason": "not_unlocked"}
	prog["equipped_ball_skin"] = skin_id
	return {"ok": true, "equipped_ball_skin": skin_id}


static func is_cosmetic_item_unlocked(prog: Dictionary, category: String, item_id: String) -> bool:
	match category:
		ThemeCatalog.CAT_THEME:
			return is_theme_unlocked(prog, item_id)
		ThemeCatalog.CAT_CUE:
			return is_cue_unlocked(prog, item_id)
		ThemeCatalog.CAT_FX:
			return is_fx_unlocked(prog, item_id)
		ThemeCatalog.CAT_BALL:
			return is_ball_skin_unlocked(prog, item_id)
		_:
			return false


static func is_cosmetic_color_unlocked(prog: Dictionary, category: String, item_id: String, color_id: String) -> bool:
	if not is_cosmetic_item_unlocked(prog, category, item_id):
		return false
	if not ThemeCatalog.is_valid_color(category, item_id, color_id):
		return false
	if color_id == ThemeCatalog.get_default_color_id(category, item_id) or ThemeCatalog.get_color_cost(category, item_id, color_id) <= 0:
		return true
	var umap: Dictionary = prog.get("unlocked_colors", {}) as Dictionary
	var key: String = ThemeCatalog.make_color_key(category, item_id)
	var arr: Array = umap.get(key, []) as Array
	return arr.has(color_id)


static func get_unlocked_cosmetic_colors(prog: Dictionary, category: String, item_id: String) -> Array[String]:
	var out: Array[String] = []
	if not is_cosmetic_item_unlocked(prog, category, item_id):
		return out
	for entry in ThemeCatalog.get_item_colors(category, item_id):
		var cid: String = String(entry["id"])
		if is_cosmetic_color_unlocked(prog, category, item_id, cid):
			out.append(cid)
	return out


static func get_equipped_cosmetic_color(prog: Dictionary, category: String, item_id: String) -> String:
	var def_c: String = ThemeCatalog.get_default_color_id(category, item_id)
	if def_c == "":
		return ""
	var emap: Dictionary = prog.get("equipped_colors", {}) as Dictionary
	var key: String = ThemeCatalog.make_color_key(category, item_id)
	var chosen: String = String(emap.get(key, def_c))
	return chosen if is_cosmetic_color_unlocked(prog, category, item_id, chosen) else def_c


static func purchase_cosmetic_color(
	prog: Dictionary,
	category: String,
	item_id: String,
	color_id: String,
	auto_equip: bool = true
) -> Dictionary:
	if not ThemeCatalog.is_valid_item(category, item_id):
		return {"ok": false, "reason": "invalid_item"}
	if not is_cosmetic_item_unlocked(prog, category, item_id):
		return {"ok": false, "reason": "item_locked"}
	if not ThemeCatalog.is_valid_color(category, item_id, color_id):
		return {"ok": false, "reason": "invalid_color"}
	if is_cosmetic_color_unlocked(prog, category, item_id, color_id):
		return {"ok": false, "reason": "already_unlocked"}

	var cost: int = ThemeCatalog.get_color_cost(category, item_id, color_id)
	var credits: int = int(prog.get("credits", 0))
	if cost < 0 or credits < cost:
		return {"ok": false, "reason": "insufficient_credits", "cost": cost}

	prog["credits"] = credits - cost
	var umap: Dictionary = (prog.get("unlocked_colors", {}) as Dictionary).duplicate(true)
	var key: String = ThemeCatalog.make_color_key(category, item_id)
	var list: Array[String] = []
	var def_c: String = ThemeCatalog.get_default_color_id(category, item_id)
	if def_c != "":
		list.append(def_c)
	for existing in (umap.get(key, []) as Array):
		var s: String = String(existing)
		if ThemeCatalog.is_valid_color(category, item_id, s) and not list.has(s):
			list.append(s)
	if not list.has(color_id):
		list.append(color_id)
	umap[key] = list
	prog["unlocked_colors"] = umap

	if auto_equip:
		var emap: Dictionary = (prog.get("equipped_colors", {}) as Dictionary).duplicate(true)
		emap[key] = color_id
		prog["equipped_colors"] = emap

	return {
		"ok": true,
		"cost": cost,
		"category": category,
		"item_id": item_id,
		"color_id": color_id,
		"remaining_credits": int(prog["credits"]),
	}


static func equip_cosmetic_color(prog: Dictionary, category: String, item_id: String, color_id: String) -> Dictionary:
	if not is_cosmetic_color_unlocked(prog, category, item_id, color_id):
		return {"ok": false, "reason": "not_unlocked"}
	var emap: Dictionary = (prog.get("equipped_colors", {}) as Dictionary).duplicate(true)
	emap[ThemeCatalog.make_color_key(category, item_id)] = color_id
	prog["equipped_colors"] = emap
	return {"ok": true, "category": category, "item_id": item_id, "color_id": color_id}


static func purchase_skill(prog: Dictionary, skill_id: String, auto_equip: bool = false) -> Dictionary:
	if not SkillCatalog.is_valid_skill(skill_id):
		return {"ok": false, "reason": "invalid_skill"}
	var cur_rank: int = get_skill_rank(prog, skill_id)
	if cur_rank >= SkillCatalog.MAX_RANK:
		return {"ok": false, "reason": "max_rank"}

	var cost: int = get_next_skill_cost(prog, skill_id)
	var credits: int = int(prog.get("credits", 0))
	if cost < 0 or credits < cost:
		return {"ok": false, "reason": "insufficient_credits", "cost": cost}

	prog["credits"] = credits - cost
	var ranks: Dictionary = prog.get("skill_ranks", {}) as Dictionary
	var new_rank: int = cur_rank + 1
	ranks[skill_id] = new_rank
	prog["skill_ranks"] = ranks

	var equipped_now: bool = false
	if auto_equip and cur_rank == 0:
		var eq_res: Dictionary = equip_skill(prog, skill_id)
		equipped_now = bool(eq_res.get("ok", false))

	return {
		"ok": true,
		"cost": cost,
		"new_rank": new_rank,
		"remaining_credits": int(prog["credits"]),
		"auto_equipped": equipped_now,
	}


static func purchase_slot(prog: Dictionary) -> Dictionary:
	var slots: int = clampi(int(prog.get("unlocked_slots", 1)), 1, SkillCatalog.MAX_SLOTS)
	if slots >= SkillCatalog.MAX_SLOTS:
		return {"ok": false, "reason": "max_slots"}
	var cost: int = SkillCatalog.get_slot_unlock_cost(slots)
	var credits: int = int(prog.get("credits", 0))
	if cost < 0 or credits < cost:
		return {"ok": false, "reason": "insufficient_credits", "cost": cost}
	prog["credits"] = credits - cost
	prog["unlocked_slots"] = slots + 1
	return {
		"ok": true,
		"cost": cost,
		"unlocked_slots": slots + 1,
		"remaining_credits": int(prog["credits"]),
	}


static func equip_skill(prog: Dictionary, skill_id: String) -> Dictionary:
	if get_skill_rank(prog, skill_id) < 1:
		return {"ok": false, "reason": "not_unlocked"}
	var slots: int = clampi(int(prog.get("unlocked_slots", 1)), 1, SkillCatalog.MAX_SLOTS)
	var eq: Array = (prog.get("equipped_skills", []) as Array).duplicate()
	if eq.has(skill_id):
		return {"ok": true, "already_equipped": true}
	if eq.size() >= slots:
		return {"ok": false, "reason": "slots_full"}
	eq.append(skill_id)
	var typed_eq: Array[String] = []
	for item in eq:
		typed_eq.append(String(item))
	prog["equipped_skills"] = typed_eq
	return {"ok": true, "equipped_skills": typed_eq}


static func unequip_skill(prog: Dictionary, skill_id: String) -> bool:
	var eq: Array = prog.get("equipped_skills", []) as Array
	var idx: int = eq.find(skill_id)
	if idx == -1:
		return false
	var typed_eq: Array[String] = []
	for i in range(eq.size()):
		if i != idx:
			typed_eq.append(String(eq[i]))
	prog["equipped_skills"] = typed_eq
	return true


static func get_solo_clear_bonus(initial_balls: int) -> int:
	return maxi(4, int(roundf(float(maxi(1, initial_balls)) * SOLO_CLEAR_BONUS_PER_BALL)))


static func get_solo_fast_efficiency_bonus(initial_balls: int) -> int:
	return maxi(3, int(roundf(float(maxi(1, initial_balls)) * SOLO_EFFICIENCY_FAST_PER_BALL)))


static func get_solo_good_efficiency_bonus(initial_balls: int) -> int:
	return maxi(2, int(roundf(float(maxi(1, initial_balls)) * SOLO_EFFICIENCY_GOOD_PER_BALL)))


## Tracks one active rack's Credit ledger, Oracle Charge pool (0..150),
## snapshotted 3-slot skill loadout, active 1-shot skills, and Sandbox taint.
class MatchSession extends RefCounted:
	var game_mode: int = 0 # Table.GameMode
	var vs_ai: bool = true
	var initial_ball_count: int = 15
	var is_2p_local: bool = false
	var sandbox_tainted: bool = false
	var match_finalized: bool = false
	var supports_second_wind: bool = false

	# Loadout snapshotted at rack start (locked for the rack's duration)
	var unlocked_slots: int = 1
	var match_loadout: Array[String] = []
	var match_ranks: Dictionary = {} # skill_id -> int (1..3)

	# Shared Oracle Charge pool (resets to 0 on every new rack)
	var charge: int = 0
	var reserved_charge: int = 0
	var active_skills: Array[String] = [] # Armed before strike fires (non-refundable)
	var shot_active_skills: Array[String] = [] # Active during currently-simulating shot

	# End-of-match itemized Credit ledger
	var streak: int = 0
	var balls_pocketed: int = 0
	var balls_cr: int = 0
	var bank_shots: int = 0
	var bank_cr: int = 0
	var multi_pots: int = 0
	var multi_pot_cr: int = 0
	var streak_cr: int = 0
	var midas_bonus_cr: int = 0

	func begin_match(
		mode: int,
		is_vs_ai: bool,
		ball_count: int,
		prog: Dictionary,
		sandbox_active_at_start: bool = false
	) -> void:
		game_mode = mode
		vs_ai = is_vs_ai
		initial_ball_count = maxi(1, ball_count)
		is_2p_local = (mode == 1 or mode == 2) and not is_vs_ai
		sandbox_tainted = sandbox_active_at_start
		match_finalized = false
		supports_second_wind = (mode == 0)

		unlocked_slots = clampi(int(prog.get("unlocked_slots", 1)), 1, SkillCatalog.MAX_SLOTS)
		match_loadout.clear()
		match_ranks.clear()
		var eq: Array = prog.get("equipped_skills", []) as Array
		for item in eq:
			var sid: String = String(item)
			var rk: int = ProgressionManager.get_skill_rank(prog, sid)
			if rk >= 1 and not match_loadout.has(sid) and match_loadout.size() < unlocked_slots:
				match_loadout.append(sid)
				match_ranks[sid] = rk

		charge = 0
		reserved_charge = 0
		active_skills.clear()
		shot_active_skills.clear()

		streak = 0
		balls_pocketed = 0
		balls_cr = 0
		bank_shots = 0
		bank_cr = 0
		multi_pots = 0
		multi_pot_cr = 0
		streak_cr = 0
		midas_bonus_cr = 0

	func sync_ranks_from_progression(prog: Dictionary) -> void:
		unlocked_slots = clampi(int(prog.get("unlocked_slots", unlocked_slots)), 1, SkillCatalog.MAX_SLOTS)
		for sid in match_loadout:
			var rk: int = ProgressionManager.get_skill_rank(prog, sid)
			if rk >= 1:
				match_ranks[sid] = rk

	func mark_sandbox_tainted() -> void:
		sandbox_tainted = true

	func fill_charge_for_sandbox() -> void:
		sandbox_tainted = true
		charge = SkillCatalog.MAX_CHARGE
		if reserved_charge > charge:
			reserved_charge = charge

	func get_available_charge() -> int:
		return maxi(0, charge - reserved_charge)

	func get_skill_rank(skill_id: String) -> int:
		return clampi(int(match_ranks.get(skill_id, 0)), 0, SkillCatalog.MAX_RANK)

	func get_skill_charge_cost(skill_id: String) -> int:
		var rk: int = get_skill_rank(skill_id)
		if rk < 1:
			return SkillCatalog.MAX_CHARGE
		return SkillCatalog.get_charge_cost(skill_id, rk)

	func is_skill_active(skill_id: String) -> bool:
		return active_skills.has(skill_id)

	func has_shot_skill(skill_id: String) -> bool:
		return shot_active_skills.has(skill_id)

	func get_shot_skill_rank(skill_id: String) -> int:
		return get_skill_rank(skill_id) if has_shot_skill(skill_id) else 0

	func get_active_skill_rank(skill_id: String) -> int:
		return get_skill_rank(skill_id) if is_skill_active(skill_id) else 0

	func is_skill_applicable(skill_id: String) -> bool:
		if skill_id == "second_wind":
			return supports_second_wind
		return true

	func can_activate_skill(skill_id: String) -> bool:
		if is_2p_local or match_finalized:
			return false
		if not match_loadout.has(skill_id):
			return false
		if not is_skill_applicable(skill_id):
			return false
		if not SkillCatalog.is_instant_skill(skill_id) and active_skills.has(skill_id):
			return false
		var cost: int = get_skill_charge_cost(skill_id)
		return get_available_charge() >= cost

	## Immediate, non-refundable activation.
	## Instant utility skills (e.g. Second Wind) deduct Charge immediately;
	## 1-shot skills reserve Charge and apply on the upcoming shot.
	func activate_skill(skill_id: String) -> bool:
		if not can_activate_skill(skill_id):
			return false
		var cost: int = get_skill_charge_cost(skill_id)
		if SkillCatalog.is_instant_skill(skill_id):
			charge = maxi(reserved_charge, charge - cost)
			return true
		active_skills.append(skill_id)
		reserved_charge += cost
		return true

	## Called when the human player releases a strike; spends reserved Charge and locks buffs for this shot.
	func on_strike_started(shooter_id: int) -> void:
		shot_active_skills.clear()
		if shooter_id != BaseRuleset.PlayerId.PLAYER_1 or is_2p_local:
			return
		for sid in active_skills:
			shot_active_skills.append(sid)
		charge = maxi(0, charge - reserved_charge)
		reserved_charge = 0
		active_skills.clear()

	func _is_credit_eligible() -> bool:
		return not is_2p_local and not sandbox_tainted

	## Evaluates shot Credits and Oracle Charge deterministically from post-shot summary & outcome.
	func record_shot(
		shooter_id: int,
		was_break: bool,
		player_group_before: int,
		summary: Dictionary,
		outcome: BaseRuleset.ShotOutcome,
		shield_protected_streak: bool = false
	) -> Dictionary:
		var used_skill: bool = not shot_active_skills.is_empty()
		var midas_rank: int = get_shot_skill_rank("midas_shot")
		var result := {
			"shot_cr": 0,
			"charge_gained": 0,
			"used_skill": used_skill,
		}

		if shooter_id != BaseRuleset.PlayerId.PLAYER_1:
			shot_active_skills.clear()
			return result

		var is_foul: bool = outcome != null and outcome.is_foul
		var lost_on_shot: bool = outcome != null and outcome.match_over and outcome.winner != BaseRuleset.PlayerId.PLAYER_1
		var cue_scratched: bool = bool(summary.get("cue_scratched", false))

		if is_foul or (cue_scratched and not shield_protected_streak) or (lost_on_shot and game_mode == 1):
			if not shield_protected_streak:
				streak = 0
			shot_active_skills.clear()
			return result

		var pocketed_raw: Array = summary.get("pocketed_ids", []) as Array
		var counted_ids: Array[int] = []
		for item in pocketed_raw:
			var bid: int = int(item)
			if bid == 0:
				continue
			if game_mode == 1 and player_group_before != 0:
				# Assigned-group 8-Ball: only count player's own group + 8-ball
				var is_own: bool = (
					(player_group_before == EightBallRules.Group.SOLIDS and bid >= 1 and bid <= 7)
					or (player_group_before == EightBallRules.Group.STRIPES and bid >= 9 and bid <= 15)
					or bid == 8
				)
				if not is_own:
					continue
			counted_ids.append(bid)

		if counted_ids.is_empty():
			if not shield_protected_streak:
				streak = 0
			shot_active_skills.clear()
			return result

		streak += 1
		var bank_balls: Array = (
			summary.get("bank_shot_ball_ids", []) as Array
			if summary.has("bank_shot_ball_ids")
			else summary.get("rail_contact_ball_ids", []) as Array
		)
		var shot_bank_count: int = 0
		if not was_break:
			for bid in counted_ids:
				if bank_balls.has(bid):
					shot_bank_count += 1
		var shot_multi_count: int = 1 if (not was_break and counted_ids.size() >= 2) else 0

		# Credit (CR) earning (calibrated for multi-game progression)
		var shot_balls_cr: int = counted_ids.size() * ProgressionManager.BALL_POCKET_CR
		var shot_bank_cr: int = shot_bank_count * ProgressionManager.BANK_SHOT_CR
		var shot_multi_cr: int = shot_multi_count * ProgressionManager.MULTI_POT_CR
		var shot_streak_cr: int = ProgressionManager.STREAK_SHOT_CR if streak >= 2 else 0
		var raw_cr_total: int = shot_balls_cr + shot_bank_cr + shot_multi_cr + shot_streak_cr

		# In-match Oracle Charge accrual (calibrated to 3-5 good shots for Rank 1 skills)
		var charge_delta: int = (
			counted_ids.size() * ProgressionManager.BALL_POCKET_CHARGE
			+ shot_bank_count * ProgressionManager.BANK_SHOT_CHARGE
			+ shot_multi_count * ProgressionManager.MULTI_POT_CHARGE
			+ (mini(ProgressionManager.STREAK_CAP_CHARGE, (streak - 1) * ProgressionManager.STREAK_STEP_CHARGE) if streak >= 2 else 0)
		)
		if not is_2p_local and not used_skill:
			var prev_charge: int = charge
			charge = mini(SkillCatalog.MAX_CHARGE, charge + charge_delta)
			result["charge_gained"] = charge - prev_charge

		# Accumulate into match Credit ledger if mode/rack is Credit-eligible
		if _is_credit_eligible():
			balls_pocketed += counted_ids.size()
			balls_cr += shot_balls_cr
			bank_shots += shot_bank_count
			bank_cr += shot_bank_cr
			multi_pots += shot_multi_count
			multi_pot_cr += shot_multi_cr
			streak_cr += shot_streak_cr

			var extra_midas: int = 0
			if midas_rank >= 1:
				var mult: float = SkillCatalog.get_midas_multiplier(midas_rank)
				extra_midas = int(roundf(float(raw_cr_total) * (mult - 1.0)))
				midas_bonus_cr += extra_midas
			result["shot_cr"] = raw_cr_total + extra_midas

		shot_active_skills.clear()
		return result

	## Computes end-of-match mode bonuses, enforces Solo fail / 2P / Sandbox rules,
	## and banks total earned Credits directly into `prog`.
	func finalize_match(shots_taken: int, outcome: BaseRuleset.ShotOutcome, prog: Dictionary) -> Dictionary:
		if match_finalized:
			return {
				"earned_total": 0,
				"lines": [],
				"status_note": "",
				"new_balance": int(prog.get("credits", 0)),
			}
		match_finalized = true
		active_skills.clear()
		reserved_charge = 0
		shot_active_skills.clear()

		var won: bool = outcome != null and outcome.winner == BaseRuleset.PlayerId.PLAYER_1
		var balance: int = int(prog.get("credits", 0))

		if is_2p_local:
			return {
				"earned_total": 0,
				"lines": [],
				"status_note": "2P Local — No Credits",
				"new_balance": balance,
			}

		if sandbox_tainted:
			return {
				"earned_total": 0,
				"lines": [],
				"status_note": "Sandbox Active — No Credits",
				"new_balance": balance,
			}

		if game_mode == 0 and not won:
			return {
				"earned_total": 0,
				"lines": [],
				"status_note": "Rack Failed — 0 CR",
				"new_balance": balance,
			}

		var lines: Array[Dictionary] = []
		var total: int = 0
		if balls_cr > 0:
			lines.append({"label": "Balls Pocketed (%d)" % balls_pocketed, "amount": balls_cr})
			total += balls_cr
		if bank_cr > 0:
			lines.append({"label": "Bank Shots (%d)" % bank_shots, "amount": bank_cr})
			total += bank_cr
		if multi_pot_cr > 0:
			lines.append({"label": "Multi-Pot (%d)" % multi_pots, "amount": multi_pot_cr})
			total += multi_pot_cr
		if streak_cr > 0:
			lines.append({"label": "Run-Out Streak", "amount": streak_cr})
			total += streak_cr
		if midas_bonus_cr > 0:
			lines.append({"label": "Midas Shot Bonus", "amount": midas_bonus_cr})
			total += midas_bonus_cr

		var status_note: String = ""

		if game_mode == 0 and won:
			var clear_bonus: int = ProgressionManager.get_solo_clear_bonus(initial_ball_count)
			lines.append({"label": "Rack Clear Bonus", "amount": clear_bonus})
			total += clear_bonus
			var fast_limit: int = initial_ball_count + ProgressionManager.SOLO_EFFICIENCY_FAST_SLACK
			var good_limit: int = initial_ball_count + ProgressionManager.SOLO_EFFICIENCY_GOOD_SLACK
			if shots_taken > 0 and shots_taken <= fast_limit:
				var fast_bonus: int = ProgressionManager.get_solo_fast_efficiency_bonus(initial_ball_count)
				lines.append({"label": "Efficiency (<=%d shots)" % fast_limit, "amount": fast_bonus})
				total += fast_bonus
			elif shots_taken > 0 and shots_taken <= good_limit:
				var good_bonus: int = ProgressionManager.get_solo_good_efficiency_bonus(initial_ball_count)
				lines.append({"label": "Efficiency (<=%d shots)" % good_limit, "amount": good_bonus})
				total += good_bonus
		elif (game_mode == 1 or game_mode == 2):
			if won:
				lines.append({"label": "Match Win Bonus", "amount": ProgressionManager.COMPETITIVE_WIN_BONUS_CR})
				total += ProgressionManager.COMPETITIVE_WIN_BONUS_CR
			elif total > 0:
				status_note = "Consolation Shot Earnings"
			else:
				status_note = "No Credits Earned"

		prog["credits"] = balance + total
		return {
			"earned_total": total,
			"lines": lines,
			"status_note": status_note,
			"new_balance": int(prog["credits"]),
		}

	func to_dict() -> Dictionary:
		return {
			"initial_ball_count": initial_ball_count,
			"sandbox_tainted": sandbox_tainted,
			"streak": streak,
			"balls_pocketed": balls_pocketed,
			"balls_cr": balls_cr,
			"bank_shots": bank_shots,
			"bank_cr": bank_cr,
			"multi_pots": multi_pots,
			"multi_pot_cr": multi_pot_cr,
			"streak_cr": streak_cr,
			"midas_bonus_cr": midas_bonus_cr,
			"charge": charge,
			"reserved_charge": reserved_charge,
			"match_loadout": match_loadout.duplicate(),
			"active_skills": active_skills.duplicate(),
		}

	func from_dict(
		d: Dictionary,
		mode: int,
		is_vs_ai: bool,
		ball_count: int,
		prog: Dictionary
	) -> void:
		var saved_balls: int = maxi(1, int(d.get("initial_ball_count", ball_count)))
		begin_match(mode, is_vs_ai, saved_balls, prog, false)
		if d.is_empty():
			return
		sandbox_tainted = bool(d.get("sandbox_tainted", false))
		streak = maxi(0, int(d.get("streak", 0)))
		balls_pocketed = maxi(0, int(d.get("balls_pocketed", 0)))
		balls_cr = maxi(0, int(d.get("balls_cr", 0)))
		bank_shots = maxi(0, int(d.get("bank_shots", 0)))
		bank_cr = maxi(0, int(d.get("bank_cr", 0)))
		multi_pots = maxi(0, int(d.get("multi_pots", 0)))
		multi_pot_cr = maxi(0, int(d.get("multi_pot_cr", 0)))
		streak_cr = maxi(0, int(d.get("streak_cr", 0)))
		midas_bonus_cr = maxi(0, int(d.get("midas_bonus_cr", 0)))
		charge = clampi(int(d.get("charge", 0)), 0, SkillCatalog.MAX_CHARGE)

		var raw_loadout: Variant = d.get("match_loadout", null)
		if typeof(raw_loadout) == TYPE_ARRAY:
			match_loadout.clear()
			match_ranks.clear()
			for item in (raw_loadout as Array):
				var sid: String = String(item)
				var rk: int = ProgressionManager.get_skill_rank(prog, sid)
				if rk >= 1 and not match_loadout.has(sid) and match_loadout.size() < unlocked_slots:
					match_loadout.append(sid)
					match_ranks[sid] = rk

		active_skills.clear()
		reserved_charge = 0
		var raw_active: Variant = d.get("active_skills", [])
		if typeof(raw_active) == TYPE_ARRAY and not is_2p_local:
			for item in (raw_active as Array):
				var sid: String = String(item)
				if match_loadout.has(sid) and not active_skills.has(sid):
					var c: int = get_skill_charge_cost(sid)
					if reserved_charge + c <= charge:
						active_skills.append(sid)
						reserved_charge += c
