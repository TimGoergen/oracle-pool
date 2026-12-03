class_name SkillBar
extends Control

## Top-half right-lane Oracle Charge & 3-Slot Active Skill Bar.
## - Background fills bottom-up to reflect % of MAX_CHARGE (150) collected.
## - When skill(s) are activated prior to striking, the top portion of the fill
##   corresponding to their reserved Charge glows brighter until spent on strike.
## - Displays 3 circular slots (equipped skills, empty unlocked slots, locked padlocks).
## - Each equipped circle fills left-to-right toward its Charge cost and displays
##   an identifiable procedural vector symbol; single-tap commits immediately.

signal skill_activated(skill_id: String)

const BAR_TOP_PX: float = 12.0
const BAR_BOTTOM_PADDING_PX: float = 42.0

var charge: int = 0
var reserved_charge: int = 0
var unlocked_slots: int = 1
var equipped_skills: Array[String] = []
var skill_ranks: Dictionary = {}
var active_skills: Array[String] = []
var can_interact: bool = true
var supports_second_wind: bool = false

var _slot_centers: Array[Vector2] = []
var _slot_radius: float = 38.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(108.0, 260.0)


func sync_from_session(session: ProgressionManager.MatchSession, interactive: bool) -> void:
	can_interact = interactive
	if session == null:
		charge = 0
		reserved_charge = 0
		unlocked_slots = 1
		equipped_skills.clear()
		skill_ranks.clear()
		active_skills.clear()
		supports_second_wind = false
		visible = false
		queue_redraw()
		return

	visible = not session.is_2p_local
	charge = clampi(session.charge, 0, SkillCatalog.MAX_CHARGE)
	reserved_charge = clampi(session.reserved_charge, 0, charge)
	unlocked_slots = clampi(session.unlocked_slots, 1, SkillCatalog.MAX_SLOTS)
	equipped_skills = session.match_loadout.duplicate()
	skill_ranks = session.match_ranks.duplicate()
	active_skills = session.active_skills.duplicate()
	supports_second_wind = session.supports_second_wind
	queue_redraw()


func get_slot_center(slot_idx: int) -> Vector2:
	_compute_slot_geometry()
	if slot_idx >= 0 and slot_idx < _slot_centers.size():
		return _slot_centers[slot_idx]
	return Vector2.ZERO


func get_slot_radius() -> float:
	_compute_slot_geometry()
	return _slot_radius


func _get_track_rect() -> Rect2:
	var pad_x: float = 6.0
	var track_h: float = maxf(120.0, size.y - BAR_TOP_PX - BAR_BOTTOM_PADDING_PX)
	return Rect2(Vector2(pad_x, BAR_TOP_PX), Vector2(maxf(24.0, size.x - pad_x * 2.0), track_h))


func _compute_slot_geometry() -> void:
	var track: Rect2 = _get_track_rect()
	var cx: float = size.x * 0.5
	var max_r_w: float = (track.size.x - 10.0) * 0.5
	var max_r_h: float = (track.size.y - 48.0) / 7.2
	_slot_radius = clampf(minf(max_r_w, max_r_h), 24.0, 44.0)

	# Distribute free vertical space equally across top margin, inter-icon gaps, and bottom margin
	_slot_centers.clear()
	var slot_count: int = SkillCatalog.MAX_SLOTS
	var total_diam: float = float(slot_count) * (_slot_radius * 2.0)
	var gap: float = maxf(12.0, (track.size.y - total_diam) / float(slot_count + 1))
	for i in range(slot_count):
		var cy: float = track.position.y + gap + _slot_radius + float(i) * (_slot_radius * 2.0 + gap)
		_slot_centers.append(Vector2(cx, cy))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event
		if touch.pressed:
			_handle_tap(touch.position)
		accept_event()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_handle_tap(mb.position)
			accept_event()


func _handle_tap(local_pos: Vector2) -> void:
	if not can_interact:
		return
	_compute_slot_geometry()
	var hit_r_sq: float = (_slot_radius + 8.0) * (_slot_radius + 8.0)
	var avail: int = maxi(0, charge - reserved_charge)
	for idx in range(equipped_skills.size()):
		if idx >= _slot_centers.size():
			break
		if local_pos.distance_squared_to(_slot_centers[idx]) <= hit_r_sq:
			var sid: String = equipped_skills[idx]
			if sid == "second_wind" and not supports_second_wind:
				return
			if not SkillCatalog.is_instant_skill(sid) and active_skills.has(sid):
				return
			var rk: int = clampi(int(skill_ranks.get(sid, 1)), 1, SkillCatalog.MAX_RANK)
			var cost: int = SkillCatalog.get_charge_cost(sid, rk)
			if avail >= cost:
				skill_activated.emit(sid)
			return


func _draw() -> void:
	_compute_slot_geometry()
	var track: Rect2 = _get_track_rect()

	# Outer container backing matching PowerPlunger visual framing
	draw_rect(Rect2(Vector2(2.0, 2.0), size - Vector2(4.0, 4.0)), Color(0.05, 0.08, 0.11, 0.86), true)
	draw_rect(Rect2(Vector2(2.0, 2.0), size - Vector2(4.0, 4.0)), Color(0.24, 0.42, 0.38, 0.68), false, 1.8)

	# Inner Charge track well
	draw_rect(track, Color(0.03, 0.05, 0.08, 0.95), true)
	draw_rect(track, Color(0.20, 0.32, 0.36, 0.80), false, 1.6)

	# Bottom-up total Charge fill:
	# - Lower segment (0 .. available): steady cyan-teal fill
	# - Upper segment (available .. total): brighter luminous pending-spend highlight
	var inner: Rect2 = track.grow(-2.0)
	var total_frac: float = clampf(float(charge) / float(SkillCatalog.MAX_CHARGE), 0.0, 1.0)
	var avail: int = maxi(0, charge - reserved_charge)
	var avail_frac: float = clampf(float(avail) / float(SkillCatalog.MAX_CHARGE), 0.0, 1.0)

	var total_h: float = inner.size.y * total_frac
	var avail_h: float = inner.size.y * avail_frac
	var reserved_h: float = maxf(0.0, total_h - avail_h)

	if avail_h > 0.5:
		var avail_rect := Rect2(
			Vector2(inner.position.x, inner.end.y - avail_h),
			Vector2(inner.size.x, avail_h)
		)
		draw_rect(avail_rect, Color(0.10, 0.46, 0.44, 0.56), true)
		var core_avail := Rect2(
			Vector2(inner.position.x + inner.size.x * 0.24, avail_rect.position.y),
			Vector2(inner.size.x * 0.52, avail_h)
		)
		draw_rect(core_avail, Color(0.26, 0.86, 0.76, 0.22), true)

	if reserved_h > 0.5:
		var res_top_y: float = inner.end.y - total_h
		var res_rect := Rect2(
			Vector2(inner.position.x, res_top_y),
			Vector2(inner.size.x, reserved_h)
		)
		# Brighter luminous highlight communicating exact Charge committed to active skill(s)
		draw_rect(res_rect, Color(0.42, 0.98, 0.86, 0.86), true)
		var core_res := Rect2(
			Vector2(inner.position.x + inner.size.x * 0.16, res_top_y),
			Vector2(inner.size.x * 0.68, reserved_h)
		)
		draw_rect(core_res, Color(1.0, 0.96, 0.72, 0.46), true)
		draw_line(
			Vector2(inner.position.x, res_top_y),
			Vector2(inner.end.x, res_top_y),
			Color(1.0, 0.98, 0.86, 0.98),
			2.4
		)
		if avail_h > 0.5:
			var split_y: float = inner.end.y - avail_h
			draw_line(
				Vector2(inner.position.x, split_y),
				Vector2(inner.end.x, split_y),
				Color(1.0, 0.96, 0.74, 0.88),
				2.0
			)
	elif avail_h > 0.5:
		var top_y: float = inner.end.y - avail_h
		draw_line(
			Vector2(inner.position.x, top_y),
			Vector2(inner.end.x, top_y),
			Color(0.45, 1.0, 0.90, 0.80),
			2.0
		)

	# Subtle 25% / 50% / 75% graduation ticks along inner track edges
	for frac in [0.25, 0.5, 0.75]:
		var ty: float = inner.end.y - inner.size.y * frac
		draw_line(Vector2(inner.position.x + 2.0, ty), Vector2(inner.position.x + 12.0, ty), Color(0.85, 0.98, 0.94, 0.30), 1.4)
		draw_line(Vector2(inner.end.x - 12.0, ty), Vector2(inner.end.x - 2.0, ty), Color(0.85, 0.98, 0.94, 0.30), 1.4)

	# Draw the 3 circular slots stacked vertically over the bar
	var font: Font = ThemeDB.fallback_font
	for idx in range(SkillCatalog.MAX_SLOTS):
		var c: Vector2 = _slot_centers[idx]
		if idx >= unlocked_slots:
			_draw_locked_slot(c)
		elif idx >= equipped_skills.size():
			_draw_empty_slot(c)
		else:
			_draw_skill_slot(c, equipped_skills[idx], avail, font)

	# Bottom Charge readout
	var readout: String = "%d/%d" % [charge, SkillCatalog.MAX_CHARGE]
	var readout_col := Color(1.0, 0.94, 0.64) if reserved_charge > 0 else Color(0.76, 0.96, 0.92)
	draw_string(
		font,
		Vector2(0.0, size.y - 10.0),
		readout,
		HORIZONTAL_ALIGNMENT_CENTER,
		size.x,
		24,
		readout_col
	)


func _draw_locked_slot(center: Vector2) -> void:
	draw_circle(center, _slot_radius, Color(0.05, 0.07, 0.10, 0.86))
	draw_arc(center, _slot_radius, 0.0, TAU, 32, Color(0.30, 0.38, 0.44, 0.55), 2.0, true)
	SkillCatalog.draw_lock_symbol(self, center, _slot_radius * 0.40, Color(0.46, 0.54, 0.60, 0.70))


func _draw_empty_slot(center: Vector2) -> void:
	draw_circle(center, _slot_radius, Color(0.05, 0.09, 0.12, 0.80))
	# Dashed circular border for empty unlocked slot
	var segments: int = 12
	var dash_arc: float = (TAU / float(segments)) * 0.55
	for s_idx in range(segments):
		var a0: float = float(s_idx) * (TAU / float(segments))
		draw_arc(center, _slot_radius, a0, a0 + dash_arc, 6, Color(0.31, 0.72, 0.66, 0.55), 2.0, true)
	var plus_r: float = _slot_radius * 0.26
	draw_line(center + Vector2(-plus_r, 0.0), center + Vector2(plus_r, 0.0), Color(0.44, 0.68, 0.66, 0.58), 2.4, true)
	draw_line(center + Vector2(0.0, -plus_r), center + Vector2(0.0, plus_r), Color(0.44, 0.68, 0.66, 0.58), 2.4, true)


func _draw_skill_slot(center: Vector2, skill_id: String, avail_charge: int, font: Font) -> void:
	var rk: int = clampi(int(skill_ranks.get(skill_id, 1)), 1, SkillCatalog.MAX_RANK)
	var cost: int = SkillCatalog.get_charge_cost(skill_id, rk)
	var applicable: bool = (skill_id != "second_wind") or supports_second_wind
	var is_active: bool = applicable and active_skills.has(skill_id)
	var fill_ratio: float = 0.0 if not applicable else (1.0 if is_active else clampf(float(avail_charge) / float(maxi(1, cost)), 0.0, 1.0))
	var is_ready: bool = applicable and (not is_active) and (avail_charge >= cost) and can_interact
	var accent: Color = SkillCatalog.get_accent_color(skill_id)

	# Dark opaque disc backing so circular left-to-right fill reads sharply over the bar
	draw_circle(center, _slot_radius, Color(0.05, 0.08, 0.11, 0.95))

	# Left-to-right circular background fill proportional to charge collected toward this skill's cost
	if applicable:
		var fill_r: float = _slot_radius - 2.5
		var fill_col: Color
		if is_active:
			fill_col = Color(accent.r, accent.g, accent.b, 0.54)
		elif is_ready:
			fill_col = Color(accent.r, accent.g, accent.b, 0.36)
		else:
			fill_col = Color(accent.r, accent.g, accent.b, 0.24)
		_draw_circle_fill_left_to_right(center, fill_r, fill_ratio, fill_col, accent, is_active or is_ready)

	# Outer ring / glow
	if is_active:
		draw_arc(center, _slot_radius + 2.5, 0.0, TAU, 36, Color(1.0, 0.92, 0.52, 0.90), 3.0, true)
		draw_arc(center, _slot_radius - 0.5, 0.0, TAU, 36, accent, 2.8, true)
	elif is_ready:
		draw_arc(center, _slot_radius, 0.0, TAU, 36, accent, 3.0, true)
		draw_arc(center, _slot_radius - 3.0, 0.0, TAU, 36, Color(1.0, 1.0, 1.0, 0.25), 1.4, true)
	elif not applicable:
		draw_arc(center, _slot_radius, 0.0, TAU, 32, Color(0.32, 0.38, 0.42, 0.42), 1.8, true)
	else:
		draw_arc(center, _slot_radius, 0.0, TAU, 32, Color(accent.r, accent.g, accent.b, 0.40), 2.0, true)

	# Identifiable procedural vector symbol slightly above center
	var icon_col: Color
	if not applicable:
		icon_col = Color(0.46, 0.52, 0.56, 0.48)
	elif is_active:
		icon_col = Color(1.0, 0.99, 0.90, 1.0)
	elif is_ready:
		icon_col = Color(0.96, 1.0, 0.99, 0.98)
	else:
		icon_col = Color(accent.r * 0.72 + 0.18, accent.g * 0.72 + 0.18, accent.b * 0.72 + 0.18, 0.65)
	SkillCatalog.draw_skill_symbol(self, skill_id, center + Vector2(0.0, -_slot_radius * 0.14), _slot_radius * 0.44, icon_col)

	# Compact cost / ACTIVE / N/A label inside bottom of circle
	var tag: String = "N/A" if not applicable else ("ON" if is_active else ("%d" % cost))
	var tag_col: Color = Color(0.50, 0.56, 0.60, 0.65) if not applicable else (Color(1.0, 0.95, 0.55) if is_active else (Color(0.94, 1.0, 0.98) if is_ready else Color(0.68, 0.76, 0.80, 0.82)))
	draw_string(
		font,
		Vector2(center.x - _slot_radius, center.y + _slot_radius * 0.72),
		tag,
		HORIZONTAL_ALIGNMENT_CENTER,
		_slot_radius * 2.0,
		20,
		tag_col
	)


func _draw_circle_fill_left_to_right(
	center: Vector2,
	radius: float,
	ratio: float,
	fill_col: Color,
	accent: Color,
	is_full_highlight: bool
) -> void:
	if ratio <= 0.002:
		return
	if ratio >= 0.998:
		draw_circle(center, radius, fill_col)
		return

	# Exact left-clipped circular segment bounded on the right by x = cx - r + 2*r*ratio
	var cos_alpha: float = clampf(ratio * 2.0 - 1.0, -1.0, 1.0)
	var alpha: float = acos(cos_alpha)
	var start_a: float = alpha
	var end_a: float = TAU - alpha
	var steps: int = 24
	var poly := PackedVector2Array()
	poly.resize(steps + 1)
	for i in range(steps + 1):
		var a: float = lerpf(start_a, end_a, float(i) / float(steps))
		poly[i] = center + Vector2(cos(a), sin(a)) * radius
	draw_colored_polygon(poly, fill_col)

	# Crisp bright leading edge along the vertical fill chord while charging
	if not is_full_highlight:
		var x_cut: float = center.x + radius * cos_alpha
		var half_y: float = radius * sin(alpha)
		draw_line(
			Vector2(x_cut, center.y - half_y),
			Vector2(x_cut, center.y + half_y),
			Color(accent.r, accent.g, accent.b, 0.75),
			1.8
		)
