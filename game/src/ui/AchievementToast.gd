class_name AchievementToast
extends PanelContainer

## Non-intrusive queued toast banner displayed cleanly below the HUD top header
## whenever one or more achievements unlock. Uses MOUSE_FILTER_IGNORE across its
## entire subtree so aiming, skill buttons, and the power plunger are never blocked.

const IN_DURATION_S: float = 0.22
const HOLD_DURATION_S: float = 2.60
const OUT_DURATION_S: float = 0.35
const SLIDE_OFFSET_PX: float = 28.0


class ToastTrophyIcon extends Control:
	var accent: Color = Color(1.0, 0.84, 0.30, 1.0)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(72.0, 72.0)

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.45
		draw_circle(c, r, Color(0.06, 0.09, 0.14, 0.96))
		draw_circle(c, r - 2.0, Color(accent.r, accent.g, accent.b, 0.22))
		draw_arc(c, r, 0.0, TAU, 28, accent, 2.8, true)
		AchievementCatalog.draw_trophy_icon(self, c, r * 0.64, true, accent)


var _queue: Array[Dictionary] = []
var _current: Dictionary = {}
var _elapsed: float = 0.0
var _base_top_y: float = 240.0

var _icon: ToastTrophyIcon
var _eyebrow_lbl: Label
var _title_lbl: Label
var _desc_lbl: Label
var _reward_lbl: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_build_ui()


func set_anchor_top(top_y_px: float) -> void:
	_base_top_y = maxf(24.0, top_y_px)
	_apply_vertical_offset(0.0)


func enqueue(achievements: Array[Dictionary]) -> void:
	for ach in achievements:
		enqueue_one(ach)


func enqueue_one(ach: Dictionary) -> void:
	if ach.is_empty():
		return
	_queue.append(ach.duplicate())
	if _current.is_empty():
		_show_next()


func clear_all() -> void:
	_queue.clear()
	_current.clear()
	_elapsed = 0.0
	visible = false


func is_showing() -> bool:
	return not _current.is_empty() and visible


func get_queue_size() -> int:
	return _queue.size()


func get_current_achievement_id() -> String:
	return String(_current.get("id", ""))


func step(delta: float) -> void:
	if _current.is_empty():
		return
	_elapsed += delta
	var total_dur: float = IN_DURATION_S + HOLD_DURATION_S + OUT_DURATION_S
	if _elapsed >= total_dur:
		_show_next()
		return

	if _elapsed < IN_DURATION_S:
		var t: float = clampf(_elapsed / IN_DURATION_S, 0.0, 1.0)
		var ease_out: float = 1.0 - (1.0 - t) * (1.0 - t)
		modulate.a = ease_out
		_apply_vertical_offset(lerpf(-SLIDE_OFFSET_PX, 0.0, ease_out))
	elif _elapsed < IN_DURATION_S + HOLD_DURATION_S:
		modulate.a = 1.0
		_apply_vertical_offset(0.0)
	else:
		var t_out: float = clampf((_elapsed - IN_DURATION_S - HOLD_DURATION_S) / OUT_DURATION_S, 0.0, 1.0)
		var ease_in: float = t_out * t_out
		modulate.a = 1.0 - ease_in
		_apply_vertical_offset(lerpf(0.0, -SLIDE_OFFSET_PX * 0.75, ease_in))


func _process(delta: float) -> void:
	step(delta)


func _show_next() -> void:
	if _queue.is_empty():
		_current.clear()
		_elapsed = 0.0
		visible = false
		return

	_current = _queue.pop_front() as Dictionary
	_elapsed = 0.0
	var tier: String = String(_current.get("tier", "gold"))
	var accent: Color = AchievementCatalog.get_tier_color(tier)

	if _icon != null:
		_icon.accent = accent
		_icon.queue_redraw()
	if _eyebrow_lbl != null:
		_eyebrow_lbl.add_theme_color_override("font_color", accent)
	if _title_lbl != null:
		_title_lbl.text = String(_current.get("name", "Achievement"))
	if _desc_lbl != null:
		_desc_lbl.text = String(_current.get("description", ""))
	if _reward_lbl != null:
		var cr: int = int(_current.get("reward_cr", 0))
		_reward_lbl.text = "+%d CR" % cr if cr > 0 else "UNLOCKED"

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.09, 0.14, 0.96)
	style.border_color = Color(accent.r, accent.g, accent.b, 0.95)
	style.set_border_width_all(3)
	style.set_corner_radius_all(16)
	style.set_content_margin_all(14)
	add_theme_stylebox_override("panel", style)

	modulate.a = 0.0
	_apply_vertical_offset(-SLIDE_OFFSET_PX)
	visible = true


func _apply_vertical_offset(slide_px: float) -> void:
	var h: float = maxf(114.0, custom_minimum_size.y)
	offset_top = _base_top_y + slide_px
	offset_bottom = offset_top + h


func _build_ui() -> void:
	custom_minimum_size = Vector2(0.0, 114.0)
	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 14)
	add_child(hbox)

	_icon = ToastTrophyIcon.new()
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hbox.add_child(_icon)

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_col.add_theme_constant_override("separation", 2)
	hbox.add_child(text_col)

	_eyebrow_lbl = Label.new()
	_eyebrow_lbl.text = "ACHIEVEMENT UNLOCKED"
	_eyebrow_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_eyebrow_lbl.add_theme_font_size_override("font_size", 22)
	_eyebrow_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.30))
	text_col.add_child(_eyebrow_lbl)

	_title_lbl = Label.new()
	_title_lbl.text = ""
	_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_lbl.add_theme_font_size_override("font_size", 34)
	_title_lbl.add_theme_color_override("font_color", Color(0.96, 1.0, 0.99))
	text_col.add_child(_title_lbl)

	_desc_lbl = Label.new()
	_desc_lbl.text = ""
	_desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_lbl.add_theme_font_size_override("font_size", 23)
	_desc_lbl.add_theme_color_override("font_color", Color(0.76, 0.88, 0.92))
	text_col.add_child(_desc_lbl)

	var badge_panel := PanelContainer.new()
	badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var b_style := StyleBoxFlat.new()
	b_style.bg_color = Color(0.22, 0.17, 0.05, 0.94)
	b_style.border_color = Color(1.0, 0.84, 0.32, 0.92)
	b_style.set_border_width_all(2)
	b_style.set_corner_radius_all(12)
	b_style.content_margin_left = 14.0
	b_style.content_margin_right = 14.0
	b_style.content_margin_top = 8.0
	b_style.content_margin_bottom = 8.0
	badge_panel.add_theme_stylebox_override("panel", b_style)
	hbox.add_child(badge_panel)

	_reward_lbl = Label.new()
	_reward_lbl.text = "+50 CR"
	_reward_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reward_lbl.add_theme_font_size_override("font_size", 32)
	_reward_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.38))
	badge_panel.add_child(_reward_lbl)
