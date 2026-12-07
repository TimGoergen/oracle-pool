class_name ThemeCatalog
extends RefCounted

## Data-driven catalog of OLED-validated high-contrast Table Themes and Cue Stick Styles.
## Every felt palette preserves crisp contrast for all 16 pool balls (including dark 8-ball,
## maroon 7/15, navy 2/10) and white/gold Oracle Sight trajectory lines.

const DEFAULT_THEME_ID: String = "classic_emerald"
const DEFAULT_CUE_ID: String = "classic_maple"

const THEME_IDS: Array[String] = [
	"classic_emerald",
	"neon_deep_space",
	"tournament_blue",
	"midnight_gold",
	"cyber_violet",
]

const CUE_IDS: Array[String] = [
	"classic_maple",
	"neon_oracle",
	"carbon_pro",
	"royal_gold",
	"astral_prism",
]

const FREE_THEME_IDS: Array[String] = [
	"classic_emerald",
	"neon_deep_space",
]

const FREE_CUE_IDS: Array[String] = [
	"classic_maple",
	"neon_oracle",
]

const TABLE_THEMES: Dictionary = {
	"classic_emerald": {
		"id": "classic_emerald",
		"name": "Classic Tournament",
		"description": "Walnut rails, brushed chrome castings & emerald worsted cloth.",
		"cost": 0,
		"backdrop": Color(0.05, 0.06, 0.07, 1.0),
		"starfield": false,
		"star_color": Color(0.75, 0.90, 1.0, 0.55),
		"rail_outer": Color(0.36, 0.21, 0.12, 1.0),
		"rail_mid": Color(0.45, 0.27, 0.15, 1.0),
		"rail_inner": Color(0.38, 0.22, 0.12, 1.0),
		"rail_accent_line": Color(0.0, 0.0, 0.0, 0.0),
		"casting_light": Color(0.76, 0.79, 0.82, 1.0),
		"casting_dark": Color(0.40, 0.43, 0.46, 1.0),
		"diamond": Color(0.92, 0.90, 0.82, 0.84),
		"felt": Color(0.07, 0.54, 0.42, 1.0),
		"cushion_top": Color(0.05, 0.44, 0.34, 1.0),
		"cushion_shadow": Color(0.02, 0.26, 0.20, 1.0),
		"cushion_highlight": Color(0.14, 0.62, 0.50, 0.85),
		"rail_under_shadow": Color(0.01, 0.13, 0.09, 0.34),
		"marking_line": Color(0.90, 0.96, 0.94, 0.22),
		"marking_spot": Color(0.92, 0.96, 0.94, 0.42),
		"cue_line": Color(1.0, 1.0, 1.0, 0.92),
		"object_line": Color(1.0, 0.82, 0.28, 0.92),
		"accent": Color(0.31, 0.94, 0.78, 1.0),
	},
	"neon_deep_space": {
		"id": "neon_deep_space",
		"name": "Neon Deep Space",
		"description": "Obsidian cosmos frame, glowing cyan bevels & deep cosmic teal cloth.",
		"cost": 0,
		"backdrop": Color(0.03, 0.035, 0.08, 1.0),
		"starfield": true,
		"star_color": Color(0.68, 0.92, 1.0, 0.62),
		"rail_outer": Color(0.08, 0.10, 0.19, 1.0),
		"rail_mid": Color(0.12, 0.15, 0.27, 1.0),
		"rail_inner": Color(0.07, 0.09, 0.16, 1.0),
		"rail_accent_line": Color(0.24, 0.88, 1.0, 0.62),
		"casting_light": Color(0.56, 0.64, 0.82, 1.0),
		"casting_dark": Color(0.24, 0.28, 0.44, 1.0),
		"diamond": Color(0.34, 0.96, 1.0, 0.92),
		"felt": Color(0.05, 0.42, 0.48, 1.0),
		"cushion_top": Color(0.035, 0.32, 0.39, 1.0),
		"cushion_shadow": Color(0.015, 0.18, 0.24, 1.0),
		"cushion_highlight": Color(0.24, 0.88, 0.96, 0.88),
		"rail_under_shadow": Color(0.01, 0.09, 0.14, 0.40),
		"marking_line": Color(0.74, 0.96, 1.0, 0.24),
		"marking_spot": Color(0.78, 0.98, 1.0, 0.46),
		"cue_line": Color(0.96, 0.99, 1.0, 0.94),
		"object_line": Color(1.0, 0.85, 0.30, 0.94),
		"accent": Color(0.24, 0.92, 1.0, 1.0),
	},
	"tournament_blue": {
		"id": "tournament_blue",
		"name": "Pro Tournament Blue",
		"description": "Matte ebony rails, satin silver corners & Simonis electric blue cloth.",
		"cost": 250,
		"backdrop": Color(0.04, 0.055, 0.08, 1.0),
		"starfield": false,
		"star_color": Color(0.75, 0.90, 1.0, 0.55),
		"rail_outer": Color(0.12, 0.13, 0.16, 1.0),
		"rail_mid": Color(0.17, 0.19, 0.23, 1.0),
		"rail_inner": Color(0.10, 0.11, 0.14, 1.0),
		"rail_accent_line": Color(0.40, 0.76, 0.96, 0.25),
		"casting_light": Color(0.82, 0.85, 0.89, 1.0),
		"casting_dark": Color(0.44, 0.48, 0.54, 1.0),
		"diamond": Color(0.92, 0.96, 1.0, 0.88),
		"felt": Color(0.08, 0.44, 0.64, 1.0),
		"cushion_top": Color(0.06, 0.35, 0.53, 1.0),
		"cushion_shadow": Color(0.025, 0.19, 0.32, 1.0),
		"cushion_highlight": Color(0.26, 0.66, 0.88, 0.86),
		"rail_under_shadow": Color(0.01, 0.09, 0.16, 0.36),
		"marking_line": Color(0.88, 0.95, 1.0, 0.24),
		"marking_spot": Color(0.90, 0.97, 1.0, 0.45),
		"cue_line": Color(1.0, 1.0, 1.0, 0.94),
		"object_line": Color(1.0, 0.81, 0.25, 0.94),
		"accent": Color(0.36, 0.82, 1.0, 1.0),
	},
	"midnight_gold": {
		"id": "midnight_gold",
		"name": "Midnight Club Gold",
		"description": "Espresso-obsidian wood, brushed champagne gold hardware & spruce cloth.",
		"cost": 450,
		"backdrop": Color(0.055, 0.048, 0.042, 1.0),
		"starfield": false,
		"star_color": Color(1.0, 0.92, 0.72, 0.55),
		"rail_outer": Color(0.16, 0.10, 0.07, 1.0),
		"rail_mid": Color(0.23, 0.145, 0.095, 1.0),
		"rail_inner": Color(0.13, 0.08, 0.055, 1.0),
		"rail_accent_line": Color(0.88, 0.72, 0.34, 0.42),
		"casting_light": Color(0.86, 0.72, 0.38, 1.0),
		"casting_dark": Color(0.50, 0.39, 0.17, 1.0),
		"diamond": Color(0.98, 0.86, 0.48, 0.90),
		"felt": Color(0.06, 0.44, 0.36, 1.0),
		"cushion_top": Color(0.045, 0.35, 0.28, 1.0),
		"cushion_shadow": Color(0.02, 0.20, 0.16, 1.0),
		"cushion_highlight": Color(0.24, 0.62, 0.50, 0.84),
		"rail_under_shadow": Color(0.01, 0.10, 0.08, 0.38),
		"marking_line": Color(0.98, 0.94, 0.82, 0.22),
		"marking_spot": Color(0.98, 0.92, 0.76, 0.44),
		"cue_line": Color(1.0, 0.99, 0.95, 0.94),
		"object_line": Color(1.0, 0.84, 0.32, 0.94),
		"accent": Color(1.0, 0.84, 0.36, 1.0),
	},
	"cyber_violet": {
		"id": "cyber_violet",
		"name": "Astral Prism",
		"description": "Smoked gunmetal rails, neon orchid trim & deep astral slate-blue cloth.",
		"cost": 650,
		"backdrop": Color(0.045, 0.03, 0.085, 1.0),
		"starfield": true,
		"star_color": Color(0.88, 0.74, 1.0, 0.64),
		"rail_outer": Color(0.13, 0.10, 0.20, 1.0),
		"rail_mid": Color(0.19, 0.15, 0.28, 1.0),
		"rail_inner": Color(0.10, 0.08, 0.16, 1.0),
		"rail_accent_line": Color(0.84, 0.44, 1.0, 0.65),
		"casting_light": Color(0.76, 0.64, 0.88, 1.0),
		"casting_dark": Color(0.38, 0.28, 0.50, 1.0),
		"diamond": Color(0.92, 0.56, 1.0, 0.92),
		"felt": Color(0.11, 0.39, 0.56, 1.0),
		"cushion_top": Color(0.08, 0.30, 0.45, 1.0),
		"cushion_shadow": Color(0.04, 0.16, 0.27, 1.0),
		"cushion_highlight": Color(0.72, 0.48, 0.98, 0.86),
		"rail_under_shadow": Color(0.02, 0.08, 0.16, 0.40),
		"marking_line": Color(0.90, 0.88, 1.0, 0.24),
		"marking_spot": Color(0.94, 0.90, 1.0, 0.46),
		"cue_line": Color(1.0, 1.0, 1.0, 0.94),
		"object_line": Color(1.0, 0.84, 0.32, 0.94),
		"accent": Color(0.86, 0.46, 1.0, 1.0),
	},
}

const CUE_STYLES: Dictionary = {
	"classic_maple": {
		"id": "classic_maple",
		"name": "Classic Maple",
		"description": "Blue chalk tip, ivory ferrule, maple shaft & ebony linen wrap.",
		"cost": 0,
		"tip": Color(0.16, 0.46, 0.78, 1.0),
		"ferrule": Color(0.95, 0.93, 0.87, 1.0),
		"shaft": Color(0.87, 0.72, 0.49, 1.0),
		"wrap": Color(0.14, 0.16, 0.19, 1.0),
		"ring": Color(0.82, 0.68, 0.34, 1.0),
		"butt": Color(0.32, 0.18, 0.10, 1.0),
		"band": Color(0.0, 0.0, 0.0, 0.0),
	},
	"neon_oracle": {
		"id": "neon_oracle",
		"name": "Neon Oracle",
		"description": "Cyan chalk tip, graphite shaft & indigo grip with glowing energy rings.",
		"cost": 0,
		"tip": Color(0.24, 0.92, 1.0, 1.0),
		"ferrule": Color(0.86, 0.94, 0.98, 1.0),
		"shaft": Color(0.24, 0.30, 0.40, 1.0),
		"wrap": Color(0.09, 0.11, 0.22, 1.0),
		"ring": Color(0.24, 0.92, 1.0, 1.0),
		"butt": Color(0.14, 0.18, 0.34, 1.0),
		"band": Color(0.30, 0.94, 0.86, 0.95),
	},
	"carbon_pro": {
		"id": "carbon_pro",
		"name": "Carbon Pro",
		"description": "Low-deflection matte carbon shaft, crimson sight ferrule & steel trim.",
		"cost": 200,
		"tip": Color(0.26, 0.64, 0.92, 1.0),
		"ferrule": Color(0.88, 0.22, 0.24, 1.0),
		"shaft": Color(0.18, 0.20, 0.24, 1.0),
		"wrap": Color(0.09, 0.10, 0.12, 1.0),
		"ring": Color(0.76, 0.80, 0.86, 1.0),
		"butt": Color(0.14, 0.15, 0.18, 1.0),
		"band": Color(0.88, 0.24, 0.26, 0.90),
	},
	"royal_gold": {
		"id": "royal_gold",
		"name": "Royal Gold",
		"description": "Honey birdseye shaft, rosewood forearm & double brushed-gold inlays.",
		"cost": 350,
		"tip": Color(0.18, 0.56, 0.66, 1.0),
		"ferrule": Color(0.97, 0.95, 0.88, 1.0),
		"shaft": Color(0.92, 0.78, 0.50, 1.0),
		"wrap": Color(0.32, 0.13, 0.11, 1.0),
		"ring": Color(0.96, 0.80, 0.34, 1.0),
		"butt": Color(0.22, 0.09, 0.08, 1.0),
		"band": Color(0.98, 0.84, 0.40, 0.95),
	},
	"astral_prism": {
		"id": "astral_prism",
		"name": "Astral Prism",
		"description": "Starlight-silver shaft, royal violet grip & luminous orchid-gold rings.",
		"cost": 550,
		"tip": Color(0.72, 0.44, 1.0, 1.0),
		"ferrule": Color(0.94, 0.92, 1.0, 1.0),
		"shaft": Color(0.78, 0.82, 0.92, 1.0),
		"wrap": Color(0.18, 0.12, 0.32, 1.0),
		"ring": Color(1.0, 0.84, 0.38, 1.0),
		"butt": Color(0.28, 0.16, 0.46, 1.0),
		"band": Color(0.86, 0.46, 1.0, 0.96),
	},
}


static func is_valid_theme(theme_id: String) -> bool:
	return TABLE_THEMES.has(theme_id)


static func is_valid_cue(cue_id: String) -> bool:
	return CUE_STYLES.has(cue_id)


static func get_theme(theme_id: String) -> Dictionary:
	if TABLE_THEMES.has(theme_id):
		return TABLE_THEMES[theme_id]
	return TABLE_THEMES[DEFAULT_THEME_ID]


static func get_cue(cue_id: String) -> Dictionary:
	if CUE_STYLES.has(cue_id):
		return CUE_STYLES[cue_id]
	return CUE_STYLES[DEFAULT_CUE_ID]


static func get_theme_cost(theme_id: String) -> int:
	return int(get_theme(theme_id).get("cost", 0))


static func get_cue_cost(cue_id: String) -> int:
	return int(get_cue(cue_id).get("cost", 0))


static func get_free_theme_ids() -> Array[String]:
	var out: Array[String] = []
	for tid in FREE_THEME_IDS:
		out.append(tid)
	return out


static func get_free_cue_ids() -> Array[String]:
	var out: Array[String] = []
	for cid in FREE_CUE_IDS:
		out.append(cid)
	return out


## Draws a crisp proportional table-bed preview swatch inside `rect` for the Style Shop tab.
static func draw_theme_swatch(canvas: CanvasItem, theme_id: String, rect: Rect2) -> void:
	var th: Dictionary = get_theme(theme_id)
	var backdrop: Color = th["backdrop"]
	var rail_outer: Color = th["rail_outer"]
	var rail_mid: Color = th["rail_mid"]
	var casting: Color = th["casting_light"]
	var felt: Color = th["felt"]
	var cushion: Color = th["cushion_top"]
	var highlight: Color = th["cushion_highlight"]
	var diamond: Color = th["diamond"]
	var accent_line: Color = th["rail_accent_line"]

	var min_dim: float = minf(rect.size.x, rect.size.y)
	var pad: float = maxf(4.0, min_dim * 0.05)
	var rail_w: float = maxf(10.0, min_dim * 0.14)
	var cush_w: float = maxf(3.0, min_dim * 0.045)

	canvas.draw_rect(rect, backdrop, true)
	var inner: Rect2 = rect.grow(-pad)
	canvas.draw_rect(inner, rail_outer, true)
	canvas.draw_rect(inner.grow(-maxf(2.5, rail_w * 0.25)), rail_mid, true)
	if accent_line.a > 0.01:
		canvas.draw_rect(inner.grow(-2.0), accent_line, false, maxf(1.8, min_dim * 0.018))

	# Corner metal casting blocks
	var corner_s: float = min_dim * 0.24
	canvas.draw_rect(Rect2(inner.position, Vector2(corner_s, corner_s)), casting, true)
	canvas.draw_rect(Rect2(Vector2(inner.end.x - corner_s, inner.position.y), Vector2(corner_s, corner_s)), casting, true)
	canvas.draw_rect(Rect2(Vector2(inner.position.x, inner.end.y - corner_s), Vector2(corner_s, corner_s)), casting, true)
	canvas.draw_rect(Rect2(inner.end - Vector2(corner_s, corner_s), Vector2(corner_s, corner_s)), casting, true)

	# Cushion & felt center
	var felt_r: Rect2 = inner.grow(-rail_w)
	canvas.draw_rect(felt_r.grow(cush_w), cushion, true)
	canvas.draw_rect(felt_r, felt, true)
	canvas.draw_rect(felt_r, highlight, false, maxf(1.8, min_dim * 0.018))

	# Subtle head-string line + foot spot inside the felt preview
	var head_x: float = lerpf(felt_r.position.x, felt_r.end.x, 0.26)
	canvas.draw_line(
		Vector2(head_x, felt_r.position.y + 3.0),
		Vector2(head_x, felt_r.end.y - 3.0),
		th["marking_line"],
		maxf(1.2, min_dim * 0.014)
	)
	canvas.draw_circle(Vector2(lerpf(felt_r.position.x, felt_r.end.x, 0.72), felt_r.get_center().y), maxf(2.2, min_dim * 0.025), th["marking_spot"])

	# All 4 corner pockets + rail sight diamonds
	var pocket_r: float = maxf(4.0, corner_s * 0.36)
	var pk_off: float = pocket_r + maxf(2.0, min_dim * 0.02)
	var well_col := Color(0.02, 0.025, 0.03)
	canvas.draw_circle(inner.position + Vector2(pk_off, pk_off), pocket_r, well_col)
	canvas.draw_circle(Vector2(inner.end.x - pk_off, inner.position.y + pk_off), pocket_r, well_col)
	canvas.draw_circle(Vector2(inner.position.x + pk_off, inner.end.y - pk_off), pocket_r, well_col)
	canvas.draw_circle(inner.end - Vector2(pk_off, pk_off), pocket_r, well_col)

	var dia_r: float = maxf(2.4, min_dim * 0.024)
	var rail_mid_off: float = rail_w * 0.45
	for frac in [0.35, 0.5, 0.65]:
		var dx: float = lerpf(inner.position.x, inner.end.x, frac)
		canvas.draw_circle(Vector2(dx, inner.position.y + rail_mid_off), dia_r, diamond)
		canvas.draw_circle(Vector2(dx, inner.end.y - rail_mid_off), dia_r, diamond)


## Draws a crisp proportional horizontal cue stick preview inside `rect` for the Style Shop tab.
static func draw_cue_preview(canvas: CanvasItem, cue_id: String, rect: Rect2) -> void:
	var st: Dictionary = get_cue(cue_id)
	var cy: float = rect.get_center().y
	var pad_x: float = maxf(12.0, rect.size.x * 0.025)
	var x0: float = rect.position.x + pad_x
	var x1: float = rect.end.x - pad_x
	var span: float = maxf(40.0, x1 - x0)

	# Scale thickness proportionally to preview box height so larger Style cards show a bold, crisp cue
	var scale_r: float = clampf(rect.size.y / 38.0, 0.9, 2.2)
	var tip_x1: float = x0 + span * 0.045
	var ferr_x1: float = x0 + span * 0.105
	var shaft_x1: float = x0 + span * 0.55
	var wrap_x1: float = x0 + span * 0.89
	var ring_x1: float = x0 + span * 0.935

	var r_tip: float = 3.2 * scale_r
	var r_ferr: float = 3.8 * scale_r
	var r_mid: float = 5.8 * scale_r
	var r_wrap: float = 7.8 * scale_r
	var r_butt: float = 8.4 * scale_r

	# Soft drop shadow underneath cue
	canvas.draw_line(Vector2(x0, cy + 4.0 * scale_r), Vector2(x1, cy + 4.0 * scale_r), Color(0.0, 0.0, 0.0, 0.38), 11.0 * scale_r, true)

	_draw_cue_bar(canvas, x0, tip_x1, cy, r_tip, r_tip + 0.3 * scale_r, st["tip"])
	_draw_cue_bar(canvas, tip_x1, ferr_x1, cy, r_tip + 0.3 * scale_r, r_ferr, st["ferrule"])
	_draw_cue_bar(canvas, ferr_x1, shaft_x1, cy, r_ferr, r_mid, st["shaft"])
	_draw_cue_bar(canvas, shaft_x1, wrap_x1, cy, r_mid, r_wrap, st["wrap"])
	var band: Color = st["band"]
	if band.a > 0.01:
		var bx0: float = lerpf(shaft_x1, wrap_x1, 0.14)
		var bx1: float = lerpf(shaft_x1, wrap_x1, 0.22)
		_draw_cue_bar(canvas, bx0, bx1, cy, lerpf(r_mid, r_wrap, 0.14), lerpf(r_mid, r_wrap, 0.22), band)
		var bx2: float = lerpf(shaft_x1, wrap_x1, 0.72)
		var bx3: float = lerpf(shaft_x1, wrap_x1, 0.80)
		_draw_cue_bar(canvas, bx2, bx3, cy, lerpf(r_mid, r_wrap, 0.72), lerpf(r_mid, r_wrap, 0.80), band)
	_draw_cue_bar(canvas, wrap_x1, ring_x1, cy, r_wrap, r_wrap + 0.3 * scale_r, st["ring"])
	_draw_cue_bar(canvas, ring_x1, x1, cy, r_wrap + 0.3 * scale_r, r_butt, st["butt"])

	# Crisp specular gloss line along the upper edge of the cue stick
	canvas.draw_line(
		Vector2(ferr_x1, cy - r_ferr * 0.45),
		Vector2(wrap_x1, cy - r_wrap * 0.45),
		Color(1.0, 1.0, 1.0, 0.26),
		maxf(1.5, 1.3 * scale_r),
		true
	)


static func _draw_cue_bar(
	canvas: CanvasItem,
	x0: float,
	x1: float,
	cy: float,
	r0: float,
	r1: float,
	col: Color
) -> void:
	var pts := PackedVector2Array([
		Vector2(x0, cy - r0),
		Vector2(x1, cy - r1),
		Vector2(x1, cy + r1),
		Vector2(x0, cy + r0),
	])
	canvas.draw_colored_polygon(pts, col)
