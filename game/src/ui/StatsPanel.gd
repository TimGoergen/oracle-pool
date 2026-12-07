class_name StatsPanel
extends PanelContainer

## Shared Trophies & Career Stats modal opened from StartScreen or in-game SettingsPanel.
## - Tab 1: ACHIEVEMENTS (14 trophies with procedural icons, CR rewards & live progress bars)
## - Tab 2: CAREER STATS (2-column grid for Match Record & Shot Mastery)
## Uses SkillShopPanel.TouchScrollContainer for smooth touch scrolling on mobile.

signal closed


class TrophyBadge extends Control:
	var unlocked: bool = false
	var accent: Color = Color(1.0, 0.84, 0.30, 1.0)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(82.0, 82.0)

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.45
		draw_circle(c, r, Color(0.05, 0.08, 0.12, 0.96))
		if unlocked:
			draw_circle(c, r - 2.0, Color(accent.r, accent.g, accent.b, 0.22))
			draw_arc(c, r, 0.0, TAU, 28, accent, 2.8, true)
		else:
			draw_arc(c, r, 0.0, TAU, 24, Color(0.28, 0.36, 0.44, 0.65), 2.0, true)
		AchievementCatalog.draw_trophy_icon(self, c, r * 0.64, unlocked, accent)


class ProgressMeter extends Control:
	var ratio: float = 0.0
	var fill_color: Color = Color(0.31, 0.94, 0.78, 1.0)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(0.0, 14.0)

	func _draw() -> void:
		var bg_rect := Rect2(Vector2.ZERO, size)
		draw_rect(bg_rect, Color(0.04, 0.07, 0.10, 0.95), true)
		var fill_w: float = clampf(ratio, 0.0, 1.0) * size.x
		if fill_w > 1.0:
			draw_rect(Rect2(Vector2.ZERO, Vector2(fill_w, size.y)), fill_color, true)
		draw_rect(bg_rect, Color(0.26, 0.40, 0.48, 0.75), false, 1.5)


var _stats: Dictionary = StatsManager.default_stats()
var _active_tab: String = "achievements" # "achievements" or "stats"

var _summary_label: Label
var _ach_tab_btn: Button
var _stats_tab_btn: Button
var _ach_scroll: SkillShopPanel.TouchScrollContainer
var _stats_scroll: SkillShopPanel.TouchScrollContainer
var _ach_rows: Dictionary = {} # achievement_id -> Dictionary of controls
var _stat_value_labels: Dictionary = {} # key -> Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func open_panel(stats: Dictionary, initial_tab: String = "achievements") -> void:
	_stats = StatsManager.sanitize_stats(stats)
	_active_tab = "stats" if initial_tab == "stats" else "achievements"
	if _ach_scroll != null:
		_ach_scroll.reset_scroll()
	if _stats_scroll != null:
		_stats_scroll.reset_scroll()
	_refresh_ui()
	visible = true


func close_panel() -> void:
	visible = false
	closed.emit()


func set_active_tab(tab_name: String) -> void:
	_active_tab = "stats" if tab_name == "stats" else "achievements"
	if _ach_scroll != null:
		_ach_scroll.reset_scroll()
	if _stats_scroll != null:
		_stats_scroll.reset_scroll()
	_refresh_ui()


func get_active_tab() -> String:
	return _active_tab


func get_achievements_scroll() -> ScrollContainer:
	return _ach_scroll


func _build_ui() -> void:
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.05, 0.08, 0.12, 0.98)
	panel_style.border_color = Color(1.0, 0.84, 0.30, 0.90)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(18)
	panel_style.set_content_margin_all(22)
	add_theme_stylebox_override("panel", panel_style)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 14)
	add_child(root_vbox)

	# 1. Header Row: Title | Summary | CLOSE
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	var title := Label.new()
	title.text = "TROPHIES"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 50)
	title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.34))
	header.add_child(title)

	_summary_label = Label.new()
	_summary_label.text = "0 / 14"
	_summary_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_summary_label.add_theme_font_size_override("font_size", 38)
	_summary_label.add_theme_color_override("font_color", Color(0.31, 0.94, 0.78))
	header.add_child(_summary_label)

	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	close_btn.custom_minimum_size = Vector2(180, 74)
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.add_theme_font_size_override("font_size", 36)
	close_btn.pressed.connect(close_panel)
	header.add_child(close_btn)
	root_vbox.add_child(header)

	# 2. Segmented Tabs: ACHIEVEMENTS | CAREER STATS
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 14)
	_ach_tab_btn = Button.new()
	_ach_tab_btn.text = "ACHIEVEMENTS (0/14)"
	_ach_tab_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ach_tab_btn.custom_minimum_size = Vector2(0, 76)
	_ach_tab_btn.focus_mode = Control.FOCUS_NONE
	_ach_tab_btn.add_theme_font_size_override("font_size", 32)
	_ach_tab_btn.pressed.connect(func() -> void: set_active_tab("achievements"))
	tab_row.add_child(_ach_tab_btn)

	_stats_tab_btn = Button.new()
	_stats_tab_btn.text = "CAREER STATS"
	_stats_tab_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stats_tab_btn.custom_minimum_size = Vector2(0, 76)
	_stats_tab_btn.focus_mode = Control.FOCUS_NONE
	_stats_tab_btn.add_theme_font_size_override("font_size", 32)
	_stats_tab_btn.pressed.connect(func() -> void: set_active_tab("stats"))
	tab_row.add_child(_stats_tab_btn)
	root_vbox.add_child(tab_row)

	var hint_lbl := Label.new()
	hint_lbl.text = "Unlocked achievements grant bonus CR automatically. Sandbox & 2P Local excluded."
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_lbl.add_theme_font_size_override("font_size", 25)
	hint_lbl.add_theme_color_override("font_color", Color(0.66, 0.84, 0.88))
	root_vbox.add_child(hint_lbl)

	# 3. ACHIEVEMENTS TAB (Touch-scrollable list of 14 cards)
	_ach_scroll = SkillShopPanel.TouchScrollContainer.new()
	_ach_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_ach_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(_ach_scroll)

	var ach_vbox := VBoxContainer.new()
	ach_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ach_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	ach_vbox.add_theme_constant_override("separation", 12)
	_ach_scroll.add_child(ach_vbox)

	_ach_rows.clear()
	for aid in AchievementCatalog.ACHIEVEMENT_IDS:
		ach_vbox.add_child(_build_achievement_card(aid))

	var ach_pad := Control.new()
	ach_pad.custom_minimum_size = Vector2(0, 16)
	ach_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ach_vbox.add_child(ach_pad)

	# 4. CAREER STATS TAB (Touch-scrollable 2-column grid)
	_stats_scroll = SkillShopPanel.TouchScrollContainer.new()
	_stats_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stats_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stats_scroll.visible = false
	root_vbox.add_child(_stats_scroll)

	var stats_vbox := VBoxContainer.new()
	stats_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	stats_vbox.add_theme_constant_override("separation", 14)
	_stats_scroll.add_child(stats_vbox)

	_stat_value_labels.clear()
	stats_vbox.add_child(_make_section_heading("MATCH RECORD", Color(1.0, 0.86, 0.34)))
	var match_grid := _make_stat_grid([
		{"key": "solo_record", "label": "Solo Cleared / Played"},
		{"key": "solo_flawless", "label": "Clean Sweeps (0 Lives Lost)"},
		{"key": "best_solo_15_shots", "label": "Best 15-Ball Solo Shots"},
		{"key": "eight_ball_record", "label": "8-Ball AI Wins / Played"},
		{"key": "nine_ball_record", "label": "9-Ball AI Wins / Played"},
		{"key": "break_and_runs", "label": "Break & Runs"},
	])
	stats_vbox.add_child(match_grid)

	stats_vbox.add_child(_make_section_heading("SHOT MASTERY", Color(0.31, 0.94, 0.78)))
	var shot_grid := _make_stat_grid([
		{"key": "shots_taken", "label": "Shots Taken"},
		{"key": "balls_pocketed", "label": "Balls Pocketed"},
		{"key": "best_streak", "label": "Longest Pocketing Streak"},
		{"key": "bank_shots", "label": "True Bank Shots"},
		{"key": "combo_shots", "label": "Combo Shots"},
		{"key": "carom_shots", "label": "Carom Shots"},
		{"key": "multi_pots", "label": "Multi-Pot Shots"},
		{"key": "skills_used", "label": "Active Skills Used"},
		{"key": "fouls", "label": "Fouls / Scratches"},
		{"key": "achievements_earned", "label": "Achievements Unlocked"},
	])
	stats_vbox.add_child(shot_grid)

	var st_pad := Control.new()
	st_pad.custom_minimum_size = Vector2(0, 16)
	st_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_vbox.add_child(st_pad)


func _make_section_heading(text: String, col: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 32)
	lbl.add_theme_color_override("font_color", col)
	return lbl


func _make_stat_grid(items: Array[Dictionary]) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.mouse_filter = Control.MOUSE_FILTER_PASS
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)

	for item in items:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.08, 0.12, 0.16, 0.94)
		st.border_color = Color(0.24, 0.38, 0.44, 0.72)
		st.set_border_width_all(2)
		st.set_corner_radius_all(14)
		st.set_content_margin_all(16)
		card.add_theme_stylebox_override("panel", st)

		var vb := VBoxContainer.new()
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_theme_constant_override("separation", 6)
		card.add_child(vb)

		var lbl := Label.new()
		lbl.text = String(item["label"])
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 25)
		lbl.add_theme_color_override("font_color", Color(0.72, 0.86, 0.90))
		vb.add_child(lbl)

		var val_lbl := Label.new()
		val_lbl.text = "0"
		val_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		val_lbl.add_theme_font_size_override("font_size", 42)
		val_lbl.add_theme_color_override("font_color", Color(0.96, 1.0, 0.99))
		vb.add_child(val_lbl)

		_stat_value_labels[String(item["key"])] = val_lbl
		grid.add_child(card)
	return grid


func _build_achievement_card(achievement_id: String) -> PanelContainer:
	var def: Dictionary = AchievementCatalog.get_def(achievement_id)
	var accent: Color = AchievementCatalog.get_tier_color(String(def.get("tier", "bronze")))

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_PASS

	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_PASS
	hbox.add_theme_constant_override("separation", 16)
	card.add_child(hbox)

	var badge := TrophyBadge.new()
	badge.accent = accent
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hbox.add_child(badge)

	var info_vbox := VBoxContainer.new()
	info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_vbox.add_theme_constant_override("separation", 5)
	hbox.add_child(info_vbox)

	var name_lbl := Label.new()
	name_lbl.text = String(def.get("name", achievement_id))
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.add_theme_font_size_override("font_size", 35)
	name_lbl.add_theme_color_override("font_color", Color(0.95, 0.99, 0.99))
	info_vbox.add_child(name_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = String(def.get("description", ""))
	desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_font_size_override("font_size", 26)
	desc_lbl.add_theme_color_override("font_color", Color(0.74, 0.86, 0.90))
	info_vbox.add_child(desc_lbl)

	var progress_row := HBoxContainer.new()
	progress_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress_row.add_theme_constant_override("separation", 12)
	var meter := ProgressMeter.new()
	meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meter.fill_color = accent
	progress_row.add_child(meter)
	var prog_lbl := Label.new()
	prog_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prog_lbl.add_theme_font_size_override("font_size", 24)
	prog_lbl.add_theme_color_override("font_color", Color(0.80, 0.92, 0.94))
	progress_row.add_child(prog_lbl)
	progress_row.visible = bool(def.get("show_bar", false))
	info_vbox.add_child(progress_row)

	var status_col := VBoxContainer.new()
	status_col.custom_minimum_size = Vector2(210, 0)
	status_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_col.add_theme_constant_override("separation", 4)
	hbox.add_child(status_col)

	var state_lbl := Label.new()
	state_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	state_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	state_lbl.add_theme_font_size_override("font_size", 24)
	status_col.add_child(state_lbl)

	var cr_lbl := Label.new()
	cr_lbl.text = "✦ +%d CR" % int(def.get("reward_cr", 0))
	cr_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cr_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cr_lbl.add_theme_font_size_override("font_size", 32)
	status_col.add_child(cr_lbl)

	_ach_rows[achievement_id] = {
		"card": card,
		"badge": badge,
		"meter": meter,
		"prog_lbl": prog_lbl,
		"progress_row": progress_row,
		"state_lbl": state_lbl,
		"cr_lbl": cr_lbl,
		"accent": accent,
	}
	return card


func _apply_btn_style(btn: Button, bg: Color, border: Color, font_col: Color) -> void:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(2)
	st.set_corner_radius_all(10)
	st.set_content_margin_all(8)
	btn.add_theme_stylebox_override("normal", st)
	btn.add_theme_stylebox_override("hover", st)
	btn.add_theme_stylebox_override("pressed", st)
	btn.add_theme_stylebox_override("disabled", st)
	btn.add_theme_color_override("font_color", font_col)


func _refresh_ui() -> void:
	var unlocked_n: int = StatsManager.get_unlocked_count(_stats)
	var total_n: int = AchievementCatalog.ACHIEVEMENT_IDS.size()
	var earned_cr: int = 0
	for aid in AchievementCatalog.ACHIEVEMENT_IDS:
		if StatsManager.is_unlocked(_stats, aid):
			earned_cr += AchievementCatalog.get_reward_cr(aid)

	if _summary_label != null:
		_summary_label.text = "%d/%d · ✦ %d CR" % [unlocked_n, total_n, earned_cr]
	if _ach_tab_btn != null:
		_ach_tab_btn.text = "ACHIEVEMENTS (%d/%d)" % [unlocked_n, total_n]
	if _ach_scroll != null:
		_ach_scroll.visible = (_active_tab == "achievements")
	if _stats_scroll != null:
		_stats_scroll.visible = (_active_tab == "stats")

	if _ach_tab_btn != null and _stats_tab_btn != null:
		if _active_tab == "achievements":
			_apply_btn_style(_ach_tab_btn, Color(0.18, 0.16, 0.06, 0.96), Color(1.0, 0.84, 0.30, 0.98), Color(1.0, 0.97, 0.86))
			_apply_btn_style(_stats_tab_btn, Color(0.06, 0.10, 0.14, 0.86), Color(0.24, 0.36, 0.44, 0.65), Color(0.72, 0.84, 0.88))
		else:
			_apply_btn_style(_ach_tab_btn, Color(0.06, 0.10, 0.14, 0.86), Color(0.24, 0.36, 0.44, 0.65), Color(0.72, 0.84, 0.88))
			_apply_btn_style(_stats_tab_btn, Color(0.11, 0.30, 0.28, 0.96), Color(0.31, 0.94, 0.78, 0.98), Color(0.96, 1.0, 0.99))

	# Refresh 14 Achievement cards
	for aid in AchievementCatalog.ACHIEVEMENT_IDS:
		if not _ach_rows.has(aid):
			continue
		var row: Dictionary = _ach_rows[aid]
		var is_done: bool = StatsManager.is_unlocked(_stats, aid)
		var accent: Color = row["accent"]
		var prog: Dictionary = AchievementCatalog.get_progress(aid, _stats)

		var card: PanelContainer = row["card"]
		var cstyle := StyleBoxFlat.new()
		cstyle.bg_color = Color(0.09, 0.14, 0.18, 0.96) if is_done else Color(0.07, 0.10, 0.14, 0.90)
		cstyle.border_color = Color(accent.r, accent.g, accent.b, 0.90) if is_done else Color(0.22, 0.34, 0.42, 0.65)
		cstyle.set_border_width_all(2)
		cstyle.set_corner_radius_all(14)
		cstyle.set_content_margin_all(16)
		card.add_theme_stylebox_override("panel", cstyle)

		var badge: TrophyBadge = row["badge"]
		badge.unlocked = is_done
		badge.queue_redraw()

		var meter: ProgressMeter = row["meter"]
		meter.ratio = 1.0 if is_done else float(prog["ratio"])
		meter.queue_redraw()
		(row["prog_lbl"] as Label).text = "%d / %d" % [int(prog["target"]) if is_done else int(prog["current"]), int(prog["target"])]

		var state_lbl: Label = row["state_lbl"]
		var cr_lbl: Label = row["cr_lbl"]
		if is_done:
			state_lbl.text = "UNLOCKED"
			state_lbl.add_theme_color_override("font_color", accent)
			cr_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.40))
		else:
			state_lbl.text = "LOCKED"
			state_lbl.add_theme_color_override("font_color", Color(0.50, 0.60, 0.66))
			cr_lbl.add_theme_color_override("font_color", Color(0.66, 0.74, 0.78))

	# Refresh Career Stats grid
	var best15: int = int(_stats.get("best_solo_15_shots", 0))
	var values := {
		"solo_record": "%d / %d" % [int(_stats.get("solo_cleared", 0)), int(_stats.get("solo_played", 0))],
		"solo_flawless": str(int(_stats.get("solo_flawless", 0))),
		"best_solo_15_shots": ("%d shots" % best15) if best15 > 0 else "—",
		"eight_ball_record": "%d / %d" % [int(_stats.get("eight_ball_wins", 0)), int(_stats.get("eight_ball_played", 0))],
		"nine_ball_record": "%d / %d" % [int(_stats.get("nine_ball_wins", 0)), int(_stats.get("nine_ball_played", 0))],
		"break_and_runs": str(int(_stats.get("break_and_runs", 0))),
		"shots_taken": str(int(_stats.get("shots_taken", 0))),
		"balls_pocketed": str(int(_stats.get("balls_pocketed", 0))),
		"best_streak": str(int(_stats.get("best_streak", 0))),
		"bank_shots": str(int(_stats.get("bank_shots", 0))),
		"combo_shots": str(int(_stats.get("combo_shots", 0))),
		"carom_shots": str(int(_stats.get("carom_shots", 0))),
		"multi_pots": str(int(_stats.get("multi_pots", 0))),
		"skills_used": str(int(_stats.get("skills_used", 0))),
		"fouls": str(int(_stats.get("fouls", 0))),
		"achievements_earned": "%d / %d" % [unlocked_n, total_n],
	}
	for key in values.keys():
		if _stat_value_labels.has(key):
			(_stat_value_labels[key] as Label).text = String(values[key])
