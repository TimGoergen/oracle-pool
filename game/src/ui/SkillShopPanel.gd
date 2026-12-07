class_name SkillShopPanel
extends PanelContainer

## Shared Skill Shop & 3-Slot Loadout modal opened from StartScreen,
## post-match ResultBanner, or in-game SettingsPanel.
## - Inline 2-tap confirm on all purchases (skills, ranks, slots).
## - Escalating Rank 1 unlock costs (150 + 50 * unlocked_count).
## - Loadout editing (equip/unequip) is locked during an active rack.

signal closed
signal progression_changed(progression: Dictionary, did_purchase: bool)


class SkillIconBadge extends Control:
	var skill_id: String = ""
	var accent: Color = Color(0.31, 0.94, 0.78)
	var unlocked: bool = false
	var equipped: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(76.0, 76.0)

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.45
		draw_circle(c, r, Color(0.05, 0.08, 0.11, 0.95))
		if unlocked:
			draw_circle(c, r - 2.0, Color(accent.r, accent.g, accent.b, 0.26 if equipped else 0.16))
			draw_arc(c, r, 0.0, TAU, 28, accent if equipped else Color(accent.r, accent.g, accent.b, 0.70), 2.6, true)
			SkillCatalog.draw_skill_symbol(self, skill_id, c, r * 0.54, Color(0.96, 1.0, 0.99) if equipped else accent)
		else:
			draw_arc(c, r, 0.0, TAU, 24, Color(0.34, 0.42, 0.48, 0.65), 2.0, true)
			SkillCatalog.draw_skill_symbol(self, skill_id, c, r * 0.54, Color(0.54, 0.62, 0.68, 0.65))


class TouchScrollContainer extends ScrollContainer:
	## Touch-friendly ScrollContainer supporting smooth finger drag + momentum scrolling
	## anywhere inside its rect (including over cards and buttons) without triggering
	## accidental taps on release.
	const DRAG_THRESHOLD_PX: float = 14.0

	var _dragging: bool = false
	var _drag_moved: bool = false
	var _suppress_next_mouse_release: bool = false
	var _touch_index: int = -1
	var _start_y: float = 0.0
	var _last_y: float = 0.0
	var _velocity_y: float = 0.0
	var _scroll_f: float = 0.0

	func _ready() -> void:
		horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		scroll_deadzone = 16
		follow_focus = false
		mouse_filter = Control.MOUSE_FILTER_PASS

	func reset_scroll() -> void:
		_dragging = false
		_drag_moved = false
		_suppress_next_mouse_release = false
		_touch_index = -1
		_velocity_y = 0.0
		_scroll_f = 0.0
		scroll_vertical = 0

	func _max_scroll_y() -> float:
		var vbar: VScrollBar = get_v_scroll_bar()
		if vbar != null and vbar.max_value > vbar.page:
			return maxf(0.0, vbar.max_value - vbar.page)
		if get_child_count() > 0:
			var child_ctrl: Control = get_child(0) as Control
			if child_ctrl != null:
				return maxf(0.0, maxf(child_ctrl.size.y, child_ctrl.get_combined_minimum_size().y) - size.y)
		return 0.0

	func _apply_scroll_delta(delta_y: float) -> void:
		var max_y: float = _max_scroll_y()
		_scroll_f = clampf(_scroll_f + delta_y, 0.0, max_y)
		scroll_vertical = int(roundf(_scroll_f))

	func _input(event: InputEvent) -> void:
		if not is_visible_in_tree():
			return

		if event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed and _suppress_next_mouse_release:
				_suppress_next_mouse_release = false
				get_viewport().set_input_as_handled()
				return
		elif event is InputEventMouseMotion and _drag_moved:
			get_viewport().set_input_as_handled()
			return

		if event is InputEventScreenTouch:
			var st: InputEventScreenTouch = event as InputEventScreenTouch
			if st.pressed:
				if not _dragging and get_global_rect().has_point(st.position):
					_dragging = true
					_drag_moved = false
					_suppress_next_mouse_release = false
					_touch_index = st.index
					_start_y = st.position.y
					_last_y = st.position.y
					_velocity_y = 0.0
					_scroll_f = float(scroll_vertical)
			elif _dragging and st.index == _touch_index:
				var was_moved: bool = _drag_moved
				_dragging = false
				_drag_moved = false
				_touch_index = -1
				if was_moved:
					_suppress_next_mouse_release = true
					get_viewport().set_input_as_handled()
		elif event is InputEventScreenDrag and _dragging:
			var sd: InputEventScreenDrag = event as InputEventScreenDrag
			if sd.index != _touch_index:
				return
			if not _drag_moved and absf(sd.position.y - _start_y) >= DRAG_THRESHOLD_PX:
				_drag_moved = true
				get_viewport().gui_release_focus()
			var dy: float = sd.position.y - _last_y
			_last_y = sd.position.y
			if _drag_moved:
				_apply_scroll_delta(-dy)
				_velocity_y = lerpf(_velocity_y, -dy * 60.0, 0.45)
				get_viewport().set_input_as_handled()

	func _process(delta: float) -> void:
		if _dragging or absf(_velocity_y) < 12.0 or not is_visible_in_tree():
			if not _dragging and absf(_velocity_y) < 12.0:
				_velocity_y = 0.0
			return
		_scroll_f = float(scroll_vertical)
		_apply_scroll_delta(_velocity_y * delta)
		_velocity_y *= pow(0.88, delta * 60.0)


class ThemeSwatchBadge extends Control:
	var theme_id: String = ThemeCatalog.DEFAULT_THEME_ID
	var equipped: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(168.0, 124.0)

	func _draw() -> void:
		ThemeCatalog.draw_theme_swatch(self, theme_id, Rect2(Vector2.ZERO, size))
		var border_col: Color = ThemeCatalog.get_theme(theme_id)["accent"] if equipped else Color(0.30, 0.44, 0.52, 0.72)
		draw_rect(Rect2(Vector2.ZERO, size), border_col, false, 3.5 if equipped else 2.0)


class CuePreviewBadge extends Control:
	var cue_id: String = ThemeCatalog.DEFAULT_CUE_ID

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(360.0, 68.0)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.07, 0.10, 0.94), true)
		ThemeCatalog.draw_cue_preview(self, cue_id, Rect2(Vector2.ZERO, size))
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.26, 0.40, 0.48, 0.65), false, 1.6)


var _progression: Dictionary = ProgressionManager.default_progression()
var _allow_loadout_edit: bool = true
var _active_tab: String = "skills" # "skills" or "style"
var _pending_confirm_key: String = "" # "skill:<id>", "slot:<n>", "theme:<id>", or "cue:<id>"

var _balance_label: Label
var _skills_tab_btn: Button
var _style_tab_btn: Button
var _skills_container: VBoxContainer
var _style_container: VBoxContainer
var _skills_scroll: TouchScrollContainer
var _style_scroll: TouchScrollContainer
var _lock_notice_label: Label
var _slot_buttons: Array[Button] = []
var _skill_rows: Dictionary = {} # skill_id -> Dictionary of controls
var _theme_rows: Dictionary = {} # theme_id -> Dictionary of controls
var _cue_rows: Dictionary = {}   # cue_id -> Dictionary of controls


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func open_panel(progression: Dictionary, allow_loadout_edit: bool = true) -> void:
	_progression = ProgressionManager.sanitize_progression(progression)
	_allow_loadout_edit = allow_loadout_edit
	_active_tab = "skills"
	_pending_confirm_key = ""
	if _skills_scroll != null:
		_skills_scroll.reset_scroll()
	if _style_scroll != null:
		_style_scroll.reset_scroll()
	_refresh_ui()
	visible = true


func set_active_tab(tab_name: String) -> void:
	_active_tab = "style" if tab_name == "style" else "skills"
	_pending_confirm_key = ""
	if _skills_scroll != null:
		_skills_scroll.reset_scroll()
	if _style_scroll != null:
		_style_scroll.reset_scroll()
	_refresh_ui()


func get_active_tab() -> String:
	return _active_tab


func get_style_scroll() -> ScrollContainer:
	return _style_scroll


func get_skills_scroll() -> ScrollContainer:
	return _skills_scroll


func close_panel() -> void:
	_pending_confirm_key = ""
	visible = false
	closed.emit()


func get_pending_confirm_key() -> String:
	return _pending_confirm_key


func get_progression_snapshot() -> Dictionary:
	return _progression.duplicate(true)


func _build_ui() -> void:
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.05, 0.08, 0.12, 0.98)
	panel_style.border_color = Color(0.31, 0.94, 0.78, 0.90)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(18)
	panel_style.set_content_margin_all(22)
	add_theme_stylebox_override("panel", panel_style)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 14)
	add_child(root_vbox)

	# 1. Header Row: Title | Credits Balance | CLOSE
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	var title := Label.new()
	title.text = "SHOP"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", Color(0.31, 0.94, 0.78))
	header.add_child(title)

	_balance_label = Label.new()
	_balance_label.text = "✦ 0 CR"
	_balance_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_balance_label.add_theme_font_size_override("font_size", 44)
	_balance_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.34))
	header.add_child(_balance_label)

	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	close_btn.custom_minimum_size = Vector2(180, 74)
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.add_theme_font_size_override("font_size", 36)
	close_btn.pressed.connect(close_panel)
	header.add_child(close_btn)
	root_vbox.add_child(header)

	# 1b. Top Segmented Tabs: SKILLS | STYLE
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 14)
	_skills_tab_btn = Button.new()
	_skills_tab_btn.text = "SKILLS & LOADOUT"
	_skills_tab_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_skills_tab_btn.custom_minimum_size = Vector2(0, 76)
	_skills_tab_btn.focus_mode = Control.FOCUS_NONE
	_skills_tab_btn.add_theme_font_size_override("font_size", 33)
	_skills_tab_btn.pressed.connect(func() -> void: set_active_tab("skills"))
	tab_row.add_child(_skills_tab_btn)

	_style_tab_btn = Button.new()
	_style_tab_btn.text = "STYLE (TABLES & CUES)"
	_style_tab_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_tab_btn.custom_minimum_size = Vector2(0, 76)
	_style_tab_btn.focus_mode = Control.FOCUS_NONE
	_style_tab_btn.add_theme_font_size_override("font_size", 33)
	_style_tab_btn.pressed.connect(func() -> void: set_active_tab("style"))
	tab_row.add_child(_style_tab_btn)
	root_vbox.add_child(tab_row)

	# 2. SKILLS TAB CONTAINER
	_skills_container = VBoxContainer.new()
	_skills_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_skills_container.add_theme_constant_override("separation", 12)
	root_vbox.add_child(_skills_container)

	var slot_heading := Label.new()
	slot_heading.text = "EQUIPPED LOADOUT (UP TO 3 SKILLS)"
	slot_heading.add_theme_font_size_override("font_size", 30)
	slot_heading.add_theme_color_override("font_color", Color(0.72, 0.84, 0.88))
	_skills_container.add_child(slot_heading)

	var slot_row := HBoxContainer.new()
	slot_row.add_theme_constant_override("separation", 12)
	_slot_buttons.clear()
	for i in range(SkillCatalog.MAX_SLOTS):
		var sbtn := Button.new()
		sbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sbtn.custom_minimum_size = Vector2(0, 96)
		sbtn.focus_mode = Control.FOCUS_NONE
		sbtn.add_theme_font_size_override("font_size", 29)
		var slot_idx: int = i
		sbtn.pressed.connect(func() -> void: _on_slot_pressed(slot_idx))
		slot_row.add_child(sbtn)
		_slot_buttons.append(sbtn)
	_skills_container.add_child(slot_row)

	_lock_notice_label = Label.new()
	_lock_notice_label.text = "Active rack in progress — loadout swaps apply between racks."
	_lock_notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lock_notice_label.add_theme_font_size_override("font_size", 28)
	_lock_notice_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.34))
	_lock_notice_label.visible = false
	_skills_container.add_child(_lock_notice_label)

	var sep := HSeparator.new()
	_skills_container.add_child(sep)

	_skills_scroll = TouchScrollContainer.new()
	_skills_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_skills_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_skills_container.add_child(_skills_scroll)

	var catalog_vbox := VBoxContainer.new()
	catalog_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	catalog_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	catalog_vbox.add_theme_constant_override("separation", 12)
	_skills_scroll.add_child(catalog_vbox)

	_skill_rows.clear()
	for sid in SkillCatalog.SKILL_IDS:
		var card := _build_skill_card(sid)
		catalog_vbox.add_child(card)

	# 3. STYLE TAB CONTAINER (Tables & Cues — live mid-rack equip)
	_style_container = VBoxContainer.new()
	_style_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_style_container.add_theme_constant_override("separation", 12)
	_style_container.visible = false
	root_vbox.add_child(_style_container)

	var style_hint := Label.new()
	style_hint.text = "Table themes & cue styles equip live anytime. Swipe to browse."
	style_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	style_hint.add_theme_font_size_override("font_size", 28)
	style_hint.add_theme_color_override("font_color", Color(0.68, 0.88, 0.90))
	_style_container.add_child(style_hint)

	_style_scroll = TouchScrollContainer.new()
	_style_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_style_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_container.add_child(_style_scroll)

	var style_vbox := VBoxContainer.new()
	style_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	style_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	style_vbox.add_theme_constant_override("separation", 14)
	_style_scroll.add_child(style_vbox)

	var themes_hdr := Label.new()
	themes_hdr.text = "TABLE THEMES"
	themes_hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	themes_hdr.add_theme_font_size_override("font_size", 36)
	themes_hdr.add_theme_color_override("font_color", Color(0.31, 0.94, 0.78))
	style_vbox.add_child(themes_hdr)

	_theme_rows.clear()
	for tid in ThemeCatalog.THEME_IDS:
		style_vbox.add_child(_build_theme_card(tid))

	var cues_hdr := Label.new()
	cues_hdr.text = "CUE STICKS"
	cues_hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cues_hdr.add_theme_font_size_override("font_size", 36)
	cues_hdr.add_theme_color_override("font_color", Color(1.0, 0.86, 0.34))
	style_vbox.add_child(cues_hdr)

	_cue_rows.clear()
	for cid in ThemeCatalog.CUE_IDS:
		style_vbox.add_child(_build_cue_card(cid))

	# Small bottom spacer so the last Cue card scrolls comfortably clear of the bottom frame
	var bottom_pad := Control.new()
	bottom_pad.custom_minimum_size = Vector2(0, 16)
	bottom_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	style_vbox.add_child(bottom_pad)


func _build_skill_card(skill_id: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.08, 0.12, 0.16, 0.94)
	card_style.border_color = Color(0.24, 0.38, 0.44, 0.75)
	card_style.set_border_width_all(2)
	card_style.set_corner_radius_all(14)
	card_style.set_content_margin_all(14)
	card.add_theme_stylebox_override("panel", card_style)

	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_PASS
	hbox.add_theme_constant_override("separation", 14)
	card.add_child(hbox)

	var badge := SkillIconBadge.new()
	badge.skill_id = skill_id
	badge.accent = SkillCatalog.get_accent_color(skill_id)
	badge.custom_minimum_size = Vector2(84.0, 84.0)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hbox.add_child(badge)

	var info_vbox := VBoxContainer.new()
	info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_vbox.add_theme_constant_override("separation", 4)
	hbox.add_child(info_vbox)

	var name_lbl := Label.new()
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.add_theme_font_size_override("font_size", 35)
	name_lbl.add_theme_color_override("font_color", Color(0.94, 0.98, 0.98))
	info_vbox.add_child(name_lbl)

	var desc_lbl := Label.new()
	desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_font_size_override("font_size", 26)
	desc_lbl.add_theme_color_override("font_color", Color(0.76, 0.88, 0.90))
	info_vbox.add_child(desc_lbl)

	var next_lbl := Label.new()
	next_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	next_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	next_lbl.add_theme_font_size_override("font_size", 24)
	next_lbl.add_theme_color_override("font_color", Color(0.56, 0.74, 0.78))
	info_vbox.add_child(next_lbl)

	var action_vbox := VBoxContainer.new()
	action_vbox.custom_minimum_size = Vector2(256, 0)
	action_vbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	action_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	action_vbox.add_theme_constant_override("separation", 8)
	hbox.add_child(action_vbox)

	var buy_btn := Button.new()
	buy_btn.custom_minimum_size = Vector2(256, 64)
	buy_btn.focus_mode = Control.FOCUS_NONE
	buy_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	buy_btn.add_theme_font_size_override("font_size", 28)
	buy_btn.pressed.connect(func() -> void: _on_buy_skill_pressed(skill_id))
	action_vbox.add_child(buy_btn)

	var equip_btn := Button.new()
	equip_btn.custom_minimum_size = Vector2(256, 56)
	equip_btn.focus_mode = Control.FOCUS_NONE
	equip_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	equip_btn.add_theme_font_size_override("font_size", 26)
	equip_btn.pressed.connect(func() -> void: _on_equip_skill_pressed(skill_id))
	action_vbox.add_child(equip_btn)

	_skill_rows[skill_id] = {
		"card": card,
		"badge": badge,
		"name_lbl": name_lbl,
		"desc_lbl": desc_lbl,
		"next_lbl": next_lbl,
		"buy_btn": buy_btn,
		"equip_btn": equip_btn,
	}
	return card


func _build_theme_card(theme_id: String) -> PanelContainer:
	var th: Dictionary = ThemeCatalog.get_theme(theme_id)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.08, 0.12, 0.16, 0.94)
	card_style.border_color = Color(0.24, 0.38, 0.44, 0.75)
	card_style.set_border_width_all(2)
	card_style.set_corner_radius_all(14)
	card_style.set_content_margin_all(16)
	card.add_theme_stylebox_override("panel", card_style)

	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_PASS
	hbox.add_theme_constant_override("separation", 18)
	card.add_child(hbox)

	var swatch := ThemeSwatchBadge.new()
	swatch.theme_id = theme_id
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hbox.add_child(swatch)

	var info_vbox := VBoxContainer.new()
	info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_vbox.add_theme_constant_override("separation", 6)
	hbox.add_child(info_vbox)

	var name_lbl := Label.new()
	name_lbl.text = String(th["name"])
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.add_theme_font_size_override("font_size", 38)
	name_lbl.add_theme_color_override("font_color", Color(0.95, 0.99, 0.99))
	info_vbox.add_child(name_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = String(th["description"])
	desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_font_size_override("font_size", 28)
	desc_lbl.add_theme_color_override("font_color", Color(0.76, 0.88, 0.90))
	info_vbox.add_child(desc_lbl)

	var action_btn := Button.new()
	action_btn.custom_minimum_size = Vector2(256, 78)
	action_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	action_btn.focus_mode = Control.FOCUS_NONE
	action_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	action_btn.add_theme_font_size_override("font_size", 30)
	action_btn.pressed.connect(func() -> void: _on_theme_action_pressed(theme_id))
	hbox.add_child(action_btn)

	_theme_rows[theme_id] = {
		"card": card,
		"swatch": swatch,
		"action_btn": action_btn,
	}
	return card


func _build_cue_card(cue_id: String) -> PanelContainer:
	var st: Dictionary = ThemeCatalog.get_cue(cue_id)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.08, 0.12, 0.16, 0.94)
	card_style.border_color = Color(0.24, 0.38, 0.44, 0.75)
	card_style.set_border_width_all(2)
	card_style.set_corner_radius_all(14)
	card_style.set_content_margin_all(16)
	card.add_theme_stylebox_override("panel", card_style)

	var outer_vbox := VBoxContainer.new()
	outer_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	outer_vbox.add_theme_constant_override("separation", 10)
	card.add_child(outer_vbox)

	var top_row := HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_PASS
	top_row.add_theme_constant_override("separation", 14)
	outer_vbox.add_child(top_row)

	var name_lbl := Label.new()
	name_lbl.text = String(st["name"])
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.add_theme_font_size_override("font_size", 38)
	name_lbl.add_theme_color_override("font_color", Color(0.95, 0.99, 0.99))
	top_row.add_child(name_lbl)

	var action_btn := Button.new()
	action_btn.custom_minimum_size = Vector2(256, 74)
	action_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	action_btn.focus_mode = Control.FOCUS_NONE
	action_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	action_btn.add_theme_font_size_override("font_size", 30)
	action_btn.pressed.connect(func() -> void: _on_cue_action_pressed(cue_id))
	top_row.add_child(action_btn)

	var preview := CuePreviewBadge.new()
	preview.cue_id = cue_id
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer_vbox.add_child(preview)

	var desc_lbl := Label.new()
	desc_lbl.text = String(st["description"])
	desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_font_size_override("font_size", 28)
	desc_lbl.add_theme_color_override("font_color", Color(0.74, 0.86, 0.88))
	outer_vbox.add_child(desc_lbl)

	_cue_rows[cue_id] = {
		"card": card,
		"preview": preview,
		"action_btn": action_btn,
	}
	return card


func _make_btn_style(bg: Color, border: Color, border_w: int = 2) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(border_w)
	st.set_corner_radius_all(10)
	st.set_content_margin_all(8)
	return st


func _apply_btn_style(btn: Button, bg: Color, border: Color, font_col: Color) -> void:
	var st := _make_btn_style(bg, border)
	btn.add_theme_stylebox_override("normal", st)
	btn.add_theme_stylebox_override("hover", st)
	btn.add_theme_stylebox_override("pressed", st)
	btn.add_theme_stylebox_override("disabled", st)
	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_color_override("font_disabled_color", font_col)


func _refresh_ui() -> void:
	var credits: int = int(_progression.get("credits", 0))
	var unlocked_slots: int = clampi(int(_progression.get("unlocked_slots", 1)), 1, SkillCatalog.MAX_SLOTS)
	var equipped: Array = _progression.get("equipped_skills", []) as Array

	if _balance_label != null:
		_balance_label.text = "✦ %d CR" % credits
	if _skills_container != null:
		_skills_container.visible = (_active_tab == "skills")
	if _style_container != null:
		_style_container.visible = (_active_tab == "style")
	if _skills_tab_btn != null and _style_tab_btn != null:
		if _active_tab == "skills":
			_apply_btn_style(_skills_tab_btn, Color(0.11, 0.30, 0.28, 0.96), Color(0.31, 0.94, 0.78, 0.98), Color(0.96, 1.0, 0.99))
			_apply_btn_style(_style_tab_btn, Color(0.06, 0.10, 0.14, 0.86), Color(0.24, 0.36, 0.44, 0.65), Color(0.72, 0.84, 0.88))
		else:
			_apply_btn_style(_skills_tab_btn, Color(0.06, 0.10, 0.14, 0.86), Color(0.24, 0.36, 0.44, 0.65), Color(0.72, 0.84, 0.88))
			_apply_btn_style(_style_tab_btn, Color(0.14, 0.24, 0.36, 0.96), Color(1.0, 0.84, 0.34, 0.98), Color(1.0, 0.97, 0.86))
	if _lock_notice_label != null:
		_lock_notice_label.visible = not _allow_loadout_edit

	# Update 3 Loadout Slot buttons
	for i in range(_slot_buttons.size()):
		var btn: Button = _slot_buttons[i]
		if i < unlocked_slots:
			if i < equipped.size():
				var sid: String = String(equipped[i])
				var rk: int = ProgressionManager.get_skill_rank(_progression, sid)
				var accent: Color = SkillCatalog.get_accent_color(sid)
				var short_name: String = String(SkillCatalog.get_def(sid).get("short", sid))
				btn.text = "SLOT %d: %s R%d\n%s" % [i + 1, short_name, rk, "Tap to Unequip" if _allow_loadout_edit else "Locked (In Rack)"]
				btn.disabled = not _allow_loadout_edit
				_apply_btn_style(btn, Color(0.10, 0.24, 0.22, 0.96), accent, Color(0.95, 1.0, 0.98))
			else:
				btn.text = "SLOT %d\nEMPTY" % (i + 1)
				btn.disabled = true
				_apply_btn_style(btn, Color(0.06, 0.10, 0.13, 0.85), Color(0.26, 0.44, 0.46, 0.70), Color(0.66, 0.78, 0.80))
		elif i == unlocked_slots:
			# Next unlockable slot
			var slot_cost: int = SkillCatalog.get_slot_unlock_cost(unlocked_slots)
			var confirm_key: String = "slot:%d" % (i + 1)
			var can_afford: bool = credits >= slot_cost
			if _pending_confirm_key == confirm_key and can_afford:
				btn.text = "CONFIRM SLOT %d?\n%d CR" % [i + 1, slot_cost]
				btn.disabled = false
				_apply_btn_style(btn, Color(0.42, 0.28, 0.06, 0.98), Color(1.0, 0.78, 0.22, 1.0), Color(1.0, 0.96, 0.82))
			elif can_afford:
				btn.text = "UNLOCK SLOT %d\n%d CR" % [i + 1, slot_cost]
				btn.disabled = false
				_apply_btn_style(btn, Color(0.10, 0.30, 0.28, 0.95), Color(0.31, 0.94, 0.78, 0.95), Color(0.95, 1.0, 0.98))
			else:
				btn.text = "LOCKED SLOT %d\n%d CR" % [i + 1, slot_cost]
				btn.disabled = true
				_apply_btn_style(btn, Color(0.06, 0.08, 0.11, 0.80), Color(0.24, 0.30, 0.35, 0.60), Color(0.52, 0.60, 0.64))
		else:
			btn.text = "SLOT %d\nUNLOCK SLOT 2 FIRST" % (i + 1)
			btn.disabled = true
			_apply_btn_style(btn, Color(0.05, 0.07, 0.09, 0.75), Color(0.20, 0.24, 0.28, 0.50), Color(0.45, 0.50, 0.54))

	# Update 6 Skill Catalog cards
	for sid in SkillCatalog.SKILL_IDS:
		var row: Dictionary = _skill_rows[sid]
		var rk: int = ProgressionManager.get_skill_rank(_progression, sid)
		var is_eq: bool = ProgressionManager.is_skill_equipped(_progression, sid)
		var next_cost: int = ProgressionManager.get_next_skill_cost(_progression, sid)
		var accent: Color = SkillCatalog.get_accent_color(sid)

		var badge: SkillIconBadge = row["badge"]
		badge.unlocked = rk >= 1
		badge.equipped = is_eq
		badge.queue_redraw()

		var pips: String = ""
		for p in range(1, SkillCatalog.MAX_RANK + 1):
			pips += "●" if p <= rk else "○"
		var name_lbl: Label = row["name_lbl"]
		name_lbl.text = "%s   %s" % [SkillCatalog.get_display_name(sid), pips]

		var desc_lbl: Label = row["desc_lbl"]
		var next_lbl: Label = row["next_lbl"]
		if rk == 0:
			var r1_charge: int = SkillCatalog.get_charge_cost(sid, 1)
			desc_lbl.text = "R1: %s  (Charge: %d)" % [SkillCatalog.get_rank_description(sid, 1), r1_charge]
			next_lbl.text = "Max R3: %s  (Charge: %d)" % [
				SkillCatalog.get_rank_description(sid, 3),
				SkillCatalog.get_charge_cost(sid, 3),
			]
			next_lbl.visible = true
		elif rk < SkillCatalog.MAX_RANK:
			var cur_charge: int = SkillCatalog.get_charge_cost(sid, rk)
			var nxt_charge: int = SkillCatalog.get_charge_cost(sid, rk + 1)
			desc_lbl.text = "R%d: %s  (Charge: %d)" % [rk, SkillCatalog.get_rank_description(sid, rk), cur_charge]
			next_lbl.text = "Next R%d: %s  (Charge: %d)" % [rk + 1, SkillCatalog.get_rank_description(sid, rk + 1), nxt_charge]
			next_lbl.visible = true
		else:
			var max_charge: int = SkillCatalog.get_charge_cost(sid, SkillCatalog.MAX_RANK)
			desc_lbl.text = "MAX R3: %s  (Charge: %d)" % [SkillCatalog.get_rank_description(sid, SkillCatalog.MAX_RANK), max_charge]
			next_lbl.visible = false

		var buy_btn: Button = row["buy_btn"]
		var confirm_key: String = "skill:%s" % sid
		if rk >= SkillCatalog.MAX_RANK:
			buy_btn.text = "MAXED"
			buy_btn.disabled = true
			_apply_btn_style(buy_btn, Color(0.08, 0.22, 0.18, 0.85), Color(0.24, 0.68, 0.56, 0.70), Color(0.64, 0.96, 0.86))
		else:
			var can_afford: bool = credits >= next_cost
			if _pending_confirm_key == confirm_key and can_afford:
				buy_btn.text = "CONFIRM %d CR?" % next_cost
				buy_btn.disabled = false
				_apply_btn_style(buy_btn, Color(0.44, 0.28, 0.06, 0.98), Color(1.0, 0.80, 0.22, 1.0), Color(1.0, 0.96, 0.82))
			elif can_afford:
				buy_btn.text = ("UNLOCK %d CR" % next_cost) if rk == 0 else ("RANK %d · %d CR" % [rk + 1, next_cost])
				buy_btn.disabled = false
				_apply_btn_style(buy_btn, Color(0.11, 0.34, 0.30, 0.96), Color(0.31, 0.94, 0.78, 0.95), Color(0.96, 1.0, 0.98))
			else:
				buy_btn.text = ("LOCKED · %d CR" % next_cost) if rk == 0 else ("R%d · %d CR" % [rk + 1, next_cost])
				buy_btn.disabled = true
				_apply_btn_style(buy_btn, Color(0.07, 0.09, 0.12, 0.82), Color(0.24, 0.30, 0.35, 0.55), Color(0.54, 0.62, 0.66))

		var equip_btn: Button = row["equip_btn"]
		if rk < 1:
			equip_btn.visible = false
		else:
			equip_btn.visible = true
			if is_eq:
				equip_btn.text = "EQUIPPED"
				equip_btn.disabled = not _allow_loadout_edit
				_apply_btn_style(equip_btn, Color(0.12, 0.28, 0.24, 0.95), accent, Color(0.95, 1.0, 0.98))
			elif equipped.size() >= unlocked_slots:
				equip_btn.text = "SLOTS FULL"
				equip_btn.disabled = true
				_apply_btn_style(equip_btn, Color(0.07, 0.09, 0.12, 0.80), Color(0.26, 0.32, 0.36, 0.55), Color(0.54, 0.60, 0.64))
			else:
				equip_btn.text = "EQUIP"
				equip_btn.disabled = not _allow_loadout_edit
				_apply_btn_style(equip_btn, Color(0.08, 0.18, 0.24, 0.94), Color(0.38, 0.78, 0.96, 0.85), Color(0.90, 0.97, 1.0))

	# Update Table Theme cards
	var eq_theme: String = ProgressionManager.get_equipped_theme(_progression)
	for tid in ThemeCatalog.THEME_IDS:
		if not _theme_rows.has(tid):
			continue
		var trow: Dictionary = _theme_rows[tid]
		var unlocked: bool = ProgressionManager.is_theme_unlocked(_progression, tid)
		var is_eq: bool = (tid == eq_theme)
		var sw: ThemeSwatchBadge = trow["swatch"]
		sw.equipped = is_eq
		sw.queue_redraw()
		var btn: Button = trow["action_btn"]
		var cost: int = ThemeCatalog.get_theme_cost(tid)
		var ckey: String = "theme:%s" % tid
		_update_cosmetic_button(btn, unlocked, is_eq, cost, credits, ckey, ThemeCatalog.get_theme(tid)["accent"])

	# Update Cue Stick cards
	var eq_cue: String = ProgressionManager.get_equipped_cue(_progression)
	for cid in ThemeCatalog.CUE_IDS:
		if not _cue_rows.has(cid):
			continue
		var crow: Dictionary = _cue_rows[cid]
		var unlocked: bool = ProgressionManager.is_cue_unlocked(_progression, cid)
		var is_eq: bool = (cid == eq_cue)
		var btn: Button = crow["action_btn"]
		var cost: int = ThemeCatalog.get_cue_cost(cid)
		var ckey: String = "cue:%s" % cid
		_update_cosmetic_button(btn, unlocked, is_eq, cost, credits, ckey, ThemeCatalog.get_cue(cid)["ring"])


func _update_cosmetic_button(
	btn: Button,
	unlocked: bool,
	is_eq: bool,
	cost: int,
	credits: int,
	confirm_key: String,
	accent: Color
) -> void:
	if is_eq:
		btn.text = "EQUIPPED"
		btn.disabled = true
		_apply_btn_style(btn, Color(0.11, 0.28, 0.24, 0.95), accent, Color(0.96, 1.0, 0.98))
	elif unlocked:
		btn.text = "EQUIP"
		btn.disabled = false
		_apply_btn_style(btn, Color(0.08, 0.18, 0.26, 0.95), Color(0.38, 0.80, 0.98, 0.88), Color(0.92, 0.98, 1.0))
	else:
		var can_afford: bool = credits >= cost
		if _pending_confirm_key == confirm_key and can_afford:
			btn.text = "CONFIRM %d CR?" % cost
			btn.disabled = false
			_apply_btn_style(btn, Color(0.44, 0.28, 0.06, 0.98), Color(1.0, 0.80, 0.22, 1.0), Color(1.0, 0.96, 0.82))
		elif can_afford:
			btn.text = "UNLOCK %d CR" % cost
			btn.disabled = false
			_apply_btn_style(btn, Color(0.11, 0.34, 0.30, 0.96), Color(0.31, 0.94, 0.78, 0.95), Color(0.96, 1.0, 0.98))
		else:
			btn.text = "LOCKED · %d CR" % cost
			btn.disabled = true
			_apply_btn_style(btn, Color(0.07, 0.09, 0.12, 0.82), Color(0.24, 0.30, 0.35, 0.55), Color(0.54, 0.62, 0.66))


func _on_slot_pressed(slot_idx: int) -> void:
	var unlocked_slots: int = clampi(int(_progression.get("unlocked_slots", 1)), 1, SkillCatalog.MAX_SLOTS)
	var equipped: Array = _progression.get("equipped_skills", []) as Array

	if slot_idx < unlocked_slots:
		if not _allow_loadout_edit or slot_idx >= equipped.size():
			return
		_pending_confirm_key = ""
		var sid: String = String(equipped[slot_idx])
		if ProgressionManager.unequip_skill(_progression, sid):
			_refresh_ui()
			progression_changed.emit(_progression.duplicate(true), false)
		return

	if slot_idx == unlocked_slots:
		var confirm_key: String = "slot:%d" % (slot_idx + 1)
		if _pending_confirm_key != confirm_key:
			_pending_confirm_key = confirm_key
			_refresh_ui()
			return
		_pending_confirm_key = ""
		var res: Dictionary = ProgressionManager.purchase_slot(_progression)
		_refresh_ui()
		if bool(res.get("ok", false)):
			progression_changed.emit(_progression.duplicate(true), true)


func _on_buy_skill_pressed(skill_id: String) -> void:
	var confirm_key: String = "skill:%s" % skill_id
	if _pending_confirm_key != confirm_key:
		_pending_confirm_key = confirm_key
		_refresh_ui()
		return
	_pending_confirm_key = ""
	var res: Dictionary = ProgressionManager.purchase_skill(_progression, skill_id, _allow_loadout_edit)
	_refresh_ui()
	if bool(res.get("ok", false)):
		progression_changed.emit(_progression.duplicate(true), true)


func _on_equip_skill_pressed(skill_id: String) -> void:
	if not _allow_loadout_edit:
		return
	_pending_confirm_key = ""
	if ProgressionManager.is_skill_equipped(_progression, skill_id):
		if ProgressionManager.unequip_skill(_progression, skill_id):
			_refresh_ui()
			progression_changed.emit(_progression.duplicate(true), false)
	else:
		var res: Dictionary = ProgressionManager.equip_skill(_progression, skill_id)
		if bool(res.get("ok", false)):
			_refresh_ui()
			progression_changed.emit(_progression.duplicate(true), false)


func _on_theme_action_pressed(theme_id: String) -> void:
	if ProgressionManager.is_theme_unlocked(_progression, theme_id):
		_pending_confirm_key = ""
		var eq_res: Dictionary = ProgressionManager.equip_theme(_progression, theme_id)
		if bool(eq_res.get("ok", false)):
			_refresh_ui()
			progression_changed.emit(_progression.duplicate(true), false)
		return
	var confirm_key: String = "theme:%s" % theme_id
	if _pending_confirm_key != confirm_key:
		_pending_confirm_key = confirm_key
		_refresh_ui()
		return
	_pending_confirm_key = ""
	var res: Dictionary = ProgressionManager.purchase_theme(_progression, theme_id, true)
	_refresh_ui()
	if bool(res.get("ok", false)):
		progression_changed.emit(_progression.duplicate(true), true)


func _on_cue_action_pressed(cue_id: String) -> void:
	if ProgressionManager.is_cue_unlocked(_progression, cue_id):
		_pending_confirm_key = ""
		var eq_res: Dictionary = ProgressionManager.equip_cue(_progression, cue_id)
		if bool(eq_res.get("ok", false)):
			_refresh_ui()
			progression_changed.emit(_progression.duplicate(true), false)
		return
	var confirm_key: String = "cue:%s" % cue_id
	if _pending_confirm_key != confirm_key:
		_pending_confirm_key = confirm_key
		_refresh_ui()
		return
	_pending_confirm_key = ""
	var res: Dictionary = ProgressionManager.purchase_cue(_progression, cue_id, true)
	_refresh_ui()
	if bool(res.get("ok", false)):
		progression_changed.emit(_progression.duplicate(true), true)
