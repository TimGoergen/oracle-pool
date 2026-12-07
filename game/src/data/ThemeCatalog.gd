class_name ThemeCatalog
extends RefCounted

## Data-driven catalog of OLED-validated Table Themes (static & semi-animated),
## Cue Stick Styles, Decoupled Ball Contact FX, Solo Ball Skins, and per-item
## unlockable Color Variations.
##
## Every felt color variation preserves crisp OLED contrast (luminance >= 0.16)
## for dark 8-balls, maroon/navy balls, and white/gold trajectory lines.

const CAT_THEME: String = "theme"
const CAT_CUE: String = "cue"
const CAT_FX: String = "fx"
const CAT_BALL: String = "ball"

const DEFAULT_THEME_ID: String = "classic_emerald"
const DEFAULT_CUE_ID: String = "classic_maple"
const DEFAULT_FX_ID: String = "fx_none"
const DEFAULT_BALL_SKIN_ID: String = "standard_classic"

const THEME_IDS: Array[String] = [
	"classic_emerald",
	"neon_deep_space",
	"tournament_blue",
	"midnight_gold",
	"cyber_violet",
	"pulse_circuit",
	"velocity_trails",
	"aurora_drift",
	"solar_filigree",
]

const CUE_IDS: Array[String] = [
	"classic_maple",
	"neon_oracle",
	"carbon_pro",
	"royal_gold",
	"astral_prism",
	"stormbreaker",
	"obsidian_viper",
]

const FX_IDS: Array[String] = [
	"fx_none",
	"fx_electric",
	"fx_sparks",
	"fx_smoke",
	"fx_flames",
	"fx_vapor",
]

const BALL_SKIN_IDS: Array[String] = [
	"standard_classic",
	"random_unlocked",
	"jewel_solids",
	"pro_stripes",
	"equatorial_rings",
	"two_tone_split",
	"marbled_swirl",
	"constellation_dots",
	"neon_circuit",
	"solar_nova",
]

const FREE_THEME_IDS: Array[String] = [
	"classic_emerald",
	"neon_deep_space",
]

const FREE_CUE_IDS: Array[String] = [
	"classic_maple",
	"neon_oracle",
]

const FREE_FX_IDS: Array[String] = [
	"fx_none",
]

const FREE_BALL_SKIN_IDS: Array[String] = [
	"standard_classic",
	"random_unlocked",
]

const CUE_COLOR_ORDER: Array[String] = ["teal", "blue", "green", "red", "gold", "violet"]

const CUE_COLOR_PALETTE: Dictionary = {
	"teal": {
		"id": "teal",
		"name": "Electric Teal",
		"swatch": Color(0.18, 0.94, 0.84, 1.0),
		"tip": Color(0.20, 0.92, 0.86, 1.0),
		"ring": Color(0.24, 0.96, 0.88, 1.0),
		"band": Color(0.22, 0.94, 0.86, 0.96),
	},
	"blue": {
		"id": "blue",
		"name": "Cobalt Blue",
		"swatch": Color(0.22, 0.58, 1.0, 1.0),
		"tip": Color(0.18, 0.52, 0.94, 1.0),
		"ring": Color(0.36, 0.72, 1.0, 1.0),
		"band": Color(0.28, 0.66, 1.0, 0.96),
	},
	"green": {
		"id": "green",
		"name": "Venom Green",
		"swatch": Color(0.24, 0.92, 0.44, 1.0),
		"tip": Color(0.20, 0.88, 0.42, 1.0),
		"ring": Color(0.32, 0.96, 0.52, 1.0),
		"band": Color(0.26, 0.92, 0.46, 0.96),
	},
	"red": {
		"id": "red",
		"name": "Crimson Red",
		"swatch": Color(0.98, 0.24, 0.30, 1.0),
		"tip": Color(0.94, 0.22, 0.28, 1.0),
		"ring": Color(1.0, 0.32, 0.36, 1.0),
		"band": Color(0.96, 0.26, 0.30, 0.96),
	},
	"gold": {
		"id": "gold",
		"name": "Solar Gold",
		"swatch": Color(1.0, 0.82, 0.28, 1.0),
		"tip": Color(0.94, 0.76, 0.24, 1.0),
		"ring": Color(1.0, 0.84, 0.34, 1.0),
		"band": Color(1.0, 0.82, 0.32, 0.96),
	},
	"violet": {
		"id": "violet",
		"name": "Plasma Violet",
		"swatch": Color(0.78, 0.38, 1.0, 1.0),
		"tip": Color(0.74, 0.36, 1.0, 1.0),
		"ring": Color(0.86, 0.48, 1.0, 1.0),
		"band": Color(0.82, 0.42, 1.0, 0.96),
	},
}

const FX_COLOR_ORDER: Array[String] = ["teal", "blue", "green", "red", "amber", "violet"]

const FX_COLOR_PALETTE: Dictionary = {
	"teal": {
		"id": "teal",
		"name": "Electric Teal",
		"swatch": Color(0.18, 0.96, 0.88, 1.0),
		"primary": Color(0.18, 0.96, 0.88, 1.0),
		"secondary": Color(0.76, 1.0, 0.98, 1.0),
	},
	"blue": {
		"id": "blue",
		"name": "Electric Blue",
		"swatch": Color(0.24, 0.62, 1.0, 1.0),
		"primary": Color(0.24, 0.62, 1.0, 1.0),
		"secondary": Color(0.76, 0.92, 1.0, 1.0),
	},
	"green": {
		"id": "green",
		"name": "Electric Green",
		"swatch": Color(0.26, 0.94, 0.46, 1.0),
		"primary": Color(0.26, 0.94, 0.46, 1.0),
		"secondary": Color(0.80, 1.0, 0.84, 1.0),
	},
	"red": {
		"id": "red",
		"name": "Electric Red",
		"swatch": Color(1.0, 0.26, 0.24, 1.0),
		"primary": Color(1.0, 0.26, 0.24, 1.0),
		"secondary": Color(1.0, 0.80, 0.44, 1.0),
	},
	"amber": {
		"id": "amber",
		"name": "Solar Amber",
		"swatch": Color(1.0, 0.74, 0.20, 1.0),
		"primary": Color(1.0, 0.74, 0.20, 1.0),
		"secondary": Color(1.0, 0.96, 0.70, 1.0),
	},
	"violet": {
		"id": "violet",
		"name": "Plasma Violet",
		"swatch": Color(0.78, 0.36, 1.0, 1.0),
		"primary": Color(0.78, 0.36, 1.0, 1.0),
		"secondary": Color(0.95, 0.78, 1.0, 1.0),
	},
}

const BALL_PALETTE_ORDER: Array[String] = ["mix", "royal_fire", "arctic_tide", "neon_nebula", "obsidian_gold"]

const BALL_PALETTE_DEFS: Dictionary = {
	"mix": {
		"id": "mix",
		"name": "Curated Mix",
		"swatch": Color(0.32, 0.92, 0.78, 1.0),
		"cost": 0,
		"preview_colors": [Color(0.86, 0.14, 0.18), Color(0.14, 0.37, 0.86), Color(0.96, 0.78, 0.12)],
		"swatch_ids": [], # Empty => all curated swatches in BallStyleCatalog.SWATCHES
	},
	"royal_fire": {
		"id": "royal_fire",
		"name": "Crimson & Gold",
		"swatch": Color(0.92, 0.24, 0.22, 1.0),
		"cost": 100,
		"preview_colors": [Color(0.86, 0.14, 0.18), Color(0.96, 0.78, 0.12), Color(0.96, 0.44, 0.10)],
		"swatch_ids": ["crimson", "gold", "tangerine", "maroon", "coral"],
	},
	"arctic_tide": {
		"id": "arctic_tide",
		"name": "Cobalt & Sky",
		"swatch": Color(0.20, 0.62, 0.96, 1.0),
		"cost": 100,
		"preview_colors": [Color(0.14, 0.37, 0.86), Color(0.24, 0.68, 0.91), Color(0.56, 0.20, 0.78)],
		"swatch_ids": ["cobalt", "sky", "violet", "obsidian"],
	},
	"neon_nebula": {
		"id": "neon_nebula",
		"name": "Violet & Magenta",
		"swatch": Color(0.82, 0.24, 0.78, 1.0),
		"cost": 100,
		"preview_colors": [Color(0.56, 0.20, 0.78), Color(0.88, 0.18, 0.58), Color(0.24, 0.68, 0.91)],
		"swatch_ids": ["violet", "magenta", "sky", "coral"],
	},
	"obsidian_gold": {
		"id": "obsidian_gold",
		"name": "Obsidian & Gold",
		"swatch": Color(0.95, 0.80, 0.26, 1.0),
		"cost": 100,
		"preview_colors": [Color(0.11, 0.12, 0.15), Color(0.96, 0.78, 0.12), Color(0.86, 0.14, 0.18)],
		"swatch_ids": ["obsidian", "gold", "crimson", "sky"],
	},
}

const TABLE_THEMES: Dictionary = {
	"classic_emerald": {
		"id": "classic_emerald",
		"name": "Classic Tournament",
		"description": "Walnut rails, brushed chrome castings & worsted tournament cloth.",
		"cost": 0,
		"anim_type": "",
		"ball_trails": false,
		"default_color": "emerald",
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
		"trail_secondary": Color(0.70, 1.0, 0.92, 1.0),
		"colors": [
			{"id": "emerald", "name": "Emerald", "swatch": Color(0.07, 0.54, 0.42), "cost": 0, "overrides": {}},
			{
				"id": "pro_blue", "name": "Pro Blue", "swatch": Color(0.08, 0.46, 0.68), "cost": 100,
				"overrides": {
					"felt": Color(0.08, 0.45, 0.64, 1.0),
					"cushion_top": Color(0.06, 0.36, 0.53, 1.0),
					"cushion_shadow": Color(0.025, 0.20, 0.32, 1.0),
					"cushion_highlight": Color(0.24, 0.66, 0.88, 0.86),
					"accent": Color(0.34, 0.82, 1.0, 1.0),
				},
			},
			{
				"id": "spruce", "name": "Spruce", "swatch": Color(0.06, 0.44, 0.34), "cost": 100,
				"overrides": {
					"felt": Color(0.06, 0.44, 0.34, 1.0),
					"cushion_top": Color(0.045, 0.35, 0.27, 1.0),
					"cushion_shadow": Color(0.02, 0.20, 0.16, 1.0),
					"cushion_highlight": Color(0.20, 0.58, 0.46, 0.85),
					"accent": Color(0.34, 0.88, 0.66, 1.0),
				},
			},
			{
				"id": "royal_slate", "name": "Royal Slate", "swatch": Color(0.18, 0.36, 0.52), "cost": 100,
				"overrides": {
					"felt": Color(0.15, 0.36, 0.52, 1.0),
					"cushion_top": Color(0.11, 0.28, 0.42, 1.0),
					"cushion_shadow": Color(0.05, 0.16, 0.26, 1.0),
					"cushion_highlight": Color(0.32, 0.58, 0.78, 0.85),
					"accent": Color(0.48, 0.78, 1.0, 1.0),
				},
			},
			{
				"id": "midnight_teal", "name": "Midnight Teal", "swatch": Color(0.05, 0.42, 0.48), "cost": 100,
				"overrides": {
					"felt": Color(0.05, 0.42, 0.48, 1.0),
					"cushion_top": Color(0.035, 0.33, 0.39, 1.0),
					"cushion_shadow": Color(0.015, 0.19, 0.24, 1.0),
					"cushion_highlight": Color(0.20, 0.68, 0.76, 0.86),
					"accent": Color(0.24, 0.90, 0.96, 1.0),
				},
			},
		],
	},
	"neon_deep_space": {
		"id": "neon_deep_space",
		"name": "Neon Deep Space",
		"description": "Obsidian cosmos frame, glowing neon bevels & deep cosmic cloth.",
		"cost": 0,
		"anim_type": "",
		"ball_trails": false,
		"default_color": "cosmic_cyan",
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
		"trail_secondary": Color(0.74, 0.96, 1.0, 1.0),
		"colors": [
			{"id": "cosmic_cyan", "name": "Cosmic Cyan", "swatch": Color(0.24, 0.92, 1.0), "cost": 0, "overrides": {}},
			{
				"id": "plasma_violet", "name": "Plasma Violet", "swatch": Color(0.78, 0.40, 1.0), "cost": 100,
				"overrides": {
					"backdrop": Color(0.045, 0.028, 0.085, 1.0),
					"star_color": Color(0.88, 0.72, 1.0, 0.64),
					"rail_accent_line": Color(0.80, 0.42, 1.0, 0.68),
					"diamond": Color(0.88, 0.54, 1.0, 0.92),
					"felt": Color(0.14, 0.36, 0.56, 1.0),
					"cushion_top": Color(0.10, 0.28, 0.44, 1.0),
					"cushion_highlight": Color(0.76, 0.46, 1.0, 0.88),
					"accent": Color(0.82, 0.44, 1.0, 1.0),
				},
			},
			{
				"id": "emerald_pulse", "name": "Emerald Pulse", "swatch": Color(0.24, 0.94, 0.58), "cost": 100,
				"overrides": {
					"backdrop": Color(0.025, 0.06, 0.055, 1.0),
					"star_color": Color(0.68, 1.0, 0.84, 0.62),
					"rail_accent_line": Color(0.26, 0.96, 0.62, 0.68),
					"diamond": Color(0.34, 1.0, 0.68, 0.92),
					"felt": Color(0.05, 0.46, 0.38, 1.0),
					"cushion_top": Color(0.035, 0.36, 0.30, 1.0),
					"cushion_highlight": Color(0.26, 0.94, 0.64, 0.88),
					"accent": Color(0.26, 0.96, 0.64, 1.0),
				},
			},
			{
				"id": "crimson_nova", "name": "Crimson Nova", "swatch": Color(1.0, 0.30, 0.36), "cost": 100,
				"overrides": {
					"backdrop": Color(0.065, 0.025, 0.045, 1.0),
					"star_color": Color(1.0, 0.72, 0.76, 0.62),
					"rail_accent_line": Color(1.0, 0.32, 0.38, 0.68),
					"diamond": Color(1.0, 0.44, 0.48, 0.92),
					"felt": Color(0.22, 0.30, 0.42, 1.0),
					"cushion_top": Color(0.17, 0.23, 0.34, 1.0),
					"cushion_highlight": Color(1.0, 0.36, 0.42, 0.88),
					"accent": Color(1.0, 0.34, 0.40, 1.0),
				},
			},
			{
				"id": "solar_gold", "name": "Solar Gold", "swatch": Color(1.0, 0.82, 0.30), "cost": 100,
				"overrides": {
					"backdrop": Color(0.055, 0.045, 0.03, 1.0),
					"star_color": Color(1.0, 0.92, 0.68, 0.64),
					"rail_accent_line": Color(1.0, 0.82, 0.30, 0.66),
					"diamond": Color(1.0, 0.88, 0.42, 0.92),
					"felt": Color(0.09, 0.40, 0.44, 1.0),
					"cushion_top": Color(0.07, 0.31, 0.35, 1.0),
					"cushion_highlight": Color(1.0, 0.82, 0.34, 0.88),
					"accent": Color(1.0, 0.84, 0.34, 1.0),
				},
			},
		],
	},
	"tournament_blue": {
		"id": "tournament_blue",
		"name": "Pro Tournament",
		"description": "Matte ebony rails, satin silver corners & Simonis tournament cloth.",
		"cost": 250,
		"anim_type": "",
		"ball_trails": false,
		"default_color": "simonis_blue",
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
		"trail_secondary": Color(0.74, 0.92, 1.0, 1.0),
		"colors": [
			{"id": "simonis_blue", "name": "Simonis Blue", "swatch": Color(0.08, 0.44, 0.64), "cost": 0, "overrides": {}},
			{
				"id": "emerald", "name": "Emerald", "swatch": Color(0.07, 0.52, 0.40), "cost": 100,
				"overrides": {
					"felt": Color(0.07, 0.52, 0.40, 1.0),
					"cushion_top": Color(0.05, 0.42, 0.32, 1.0),
					"cushion_highlight": Color(0.22, 0.72, 0.58, 0.86),
					"rail_accent_line": Color(0.30, 0.88, 0.70, 0.28),
					"accent": Color(0.32, 0.94, 0.76, 1.0),
				},
			},
			{
				"id": "charcoal_teal", "name": "Charcoal Teal", "swatch": Color(0.11, 0.38, 0.44), "cost": 100,
				"overrides": {
					"felt": Color(0.11, 0.38, 0.44, 1.0),
					"cushion_top": Color(0.08, 0.30, 0.35, 1.0),
					"cushion_highlight": Color(0.28, 0.64, 0.70, 0.86),
					"accent": Color(0.36, 0.84, 0.90, 1.0),
				},
			},
			{
				"id": "steel_indigo", "name": "Steel Indigo", "swatch": Color(0.18, 0.34, 0.58), "cost": 100,
				"overrides": {
					"felt": Color(0.16, 0.34, 0.58, 1.0),
					"cushion_top": Color(0.12, 0.27, 0.46, 1.0),
					"cushion_highlight": Color(0.36, 0.58, 0.88, 0.86),
					"accent": Color(0.50, 0.72, 1.0, 1.0),
				},
			},
			{
				"id": "cobalt_frost", "name": "Cobalt Frost", "swatch": Color(0.12, 0.52, 0.74), "cost": 100,
				"overrides": {
					"felt": Color(0.10, 0.50, 0.72, 1.0),
					"cushion_top": Color(0.075, 0.40, 0.59, 1.0),
					"cushion_highlight": Color(0.36, 0.78, 0.96, 0.88),
					"accent": Color(0.44, 0.88, 1.0, 1.0),
				},
			},
		],
	},
	"midnight_gold": {
		"id": "midnight_gold",
		"name": "Midnight Club",
		"description": "Espresso-obsidian wood, brushed champagne gold hardware & luxe cloth.",
		"cost": 450,
		"anim_type": "",
		"ball_trails": false,
		"default_color": "spruce_gold",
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
		"trail_secondary": Color(1.0, 0.94, 0.72, 1.0),
		"colors": [
			{"id": "spruce_gold", "name": "Spruce & Gold", "swatch": Color(0.92, 0.76, 0.34), "cost": 0, "overrides": {}},
			{
				"id": "obsidian_blue", "name": "Obsidian Blue", "swatch": Color(0.14, 0.42, 0.64), "cost": 125,
				"overrides": {
					"felt": Color(0.10, 0.40, 0.58, 1.0),
					"cushion_top": Color(0.075, 0.32, 0.47, 1.0),
					"cushion_highlight": Color(0.32, 0.64, 0.84, 0.86),
					"accent": Color(0.96, 0.82, 0.42, 1.0),
				},
			},
			{
				"id": "emerald_brass", "name": "Emerald Brass", "swatch": Color(0.10, 0.54, 0.40), "cost": 125,
				"overrides": {
					"felt": Color(0.08, 0.52, 0.38, 1.0),
					"cushion_top": Color(0.06, 0.42, 0.30, 1.0),
					"cushion_highlight": Color(0.28, 0.72, 0.56, 0.86),
				},
			},
			{
				"id": "midnight_slate", "name": "Midnight Slate", "swatch": Color(0.26, 0.34, 0.42), "cost": 125,
				"overrides": {
					"felt": Color(0.20, 0.32, 0.40, 1.0),
					"cushion_top": Color(0.15, 0.25, 0.32, 1.0),
					"cushion_highlight": Color(0.76, 0.64, 0.34, 0.84),
				},
			},
			{
				"id": "sapphire_club", "name": "Sapphire Club", "swatch": Color(0.14, 0.34, 0.62), "cost": 125,
				"overrides": {
					"felt": Color(0.12, 0.34, 0.60, 1.0),
					"cushion_top": Color(0.09, 0.27, 0.49, 1.0),
					"cushion_highlight": Color(0.40, 0.62, 0.90, 0.86),
				},
			},
		],
	},
	"cyber_violet": {
		"id": "cyber_violet",
		"name": "Astral Prism",
		"description": "Smoked gunmetal rails, luminous prism trim & starfield astral cloth.",
		"cost": 650,
		"anim_type": "",
		"ball_trails": false,
		"default_color": "orchid_indigo",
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
		"trail_secondary": Color(0.95, 0.80, 1.0, 1.0),
		"colors": [
			{"id": "orchid_indigo", "name": "Orchid Indigo", "swatch": Color(0.86, 0.46, 1.0), "cost": 0, "overrides": {}},
			{
				"id": "cyan_prism", "name": "Cyan Prism", "swatch": Color(0.24, 0.92, 1.0), "cost": 125,
				"overrides": {
					"backdrop": Color(0.025, 0.045, 0.085, 1.0),
					"star_color": Color(0.70, 0.94, 1.0, 0.64),
					"rail_accent_line": Color(0.24, 0.92, 1.0, 0.68),
					"diamond": Color(0.34, 0.96, 1.0, 0.92),
					"felt": Color(0.07, 0.44, 0.56, 1.0),
					"cushion_top": Color(0.05, 0.34, 0.45, 1.0),
					"cushion_highlight": Color(0.28, 0.92, 1.0, 0.88),
					"accent": Color(0.26, 0.94, 1.0, 1.0),
				},
			},
			{
				"id": "emerald_matrix", "name": "Emerald Matrix", "swatch": Color(0.24, 0.94, 0.56), "cost": 125,
				"overrides": {
					"backdrop": Color(0.025, 0.06, 0.05, 1.0),
					"star_color": Color(0.70, 1.0, 0.82, 0.64),
					"rail_accent_line": Color(0.24, 0.94, 0.56, 0.68),
					"diamond": Color(0.32, 1.0, 0.64, 0.92),
					"felt": Color(0.07, 0.46, 0.38, 1.0),
					"cushion_top": Color(0.05, 0.36, 0.30, 1.0),
					"cushion_highlight": Color(0.28, 0.94, 0.60, 0.88),
					"accent": Color(0.26, 0.96, 0.60, 1.0),
				},
			},
			{
				"id": "crimson_pulse", "name": "Crimson Pulse", "swatch": Color(1.0, 0.30, 0.42), "cost": 125,
				"overrides": {
					"backdrop": Color(0.065, 0.025, 0.055, 1.0),
					"star_color": Color(1.0, 0.72, 0.80, 0.64),
					"rail_accent_line": Color(1.0, 0.30, 0.42, 0.68),
					"diamond": Color(1.0, 0.44, 0.54, 0.92),
					"felt": Color(0.22, 0.30, 0.44, 1.0),
					"cushion_top": Color(0.16, 0.23, 0.35, 1.0),
					"cushion_highlight": Color(1.0, 0.36, 0.48, 0.88),
					"accent": Color(1.0, 0.34, 0.46, 1.0),
				},
			},
			{
				"id": "amber_starlight", "name": "Amber Starlight", "swatch": Color(1.0, 0.80, 0.30), "cost": 125,
				"overrides": {
					"backdrop": Color(0.055, 0.042, 0.028, 1.0),
					"star_color": Color(1.0, 0.92, 0.70, 0.66),
					"rail_accent_line": Color(1.0, 0.80, 0.30, 0.68),
					"diamond": Color(1.0, 0.88, 0.44, 0.92),
					"felt": Color(0.13, 0.40, 0.46, 1.0),
					"cushion_top": Color(0.10, 0.31, 0.37, 1.0),
					"cushion_highlight": Color(1.0, 0.82, 0.36, 0.88),
					"accent": Color(1.0, 0.82, 0.34, 1.0),
				},
			},
		],
	},
	"pulse_circuit": {
		"id": "pulse_circuit",
		"name": "Neon Pulse Grid",
		"description": "Breathing diamond circuit cloth & twin chasing perimeter rail lights.",
		"cost": 800,
		"anim_type": "pulse_circuit",
		"ball_trails": false,
		"default_color": "cyan",
		"backdrop": Color(0.022, 0.035, 0.068, 1.0),
		"starfield": true,
		"star_color": Color(0.56, 0.92, 1.0, 0.58),
		"rail_outer": Color(0.07, 0.09, 0.16, 1.0),
		"rail_mid": Color(0.11, 0.14, 0.23, 1.0),
		"rail_inner": Color(0.06, 0.08, 0.14, 1.0),
		"rail_accent_line": Color(0.18, 0.94, 1.0, 0.78),
		"casting_light": Color(0.54, 0.74, 0.88, 1.0),
		"casting_dark": Color(0.20, 0.30, 0.44, 1.0),
		"diamond": Color(0.28, 0.98, 1.0, 0.96),
		"felt": Color(0.05, 0.38, 0.48, 1.0),
		"cushion_top": Color(0.035, 0.29, 0.38, 1.0),
		"cushion_shadow": Color(0.015, 0.16, 0.23, 1.0),
		"cushion_highlight": Color(0.22, 0.94, 1.0, 0.92),
		"rail_under_shadow": Color(0.01, 0.08, 0.13, 0.42),
		"marking_line": Color(0.68, 0.96, 1.0, 0.28),
		"marking_spot": Color(0.76, 0.98, 1.0, 0.54),
		"cue_line": Color(0.96, 0.99, 1.0, 0.95),
		"object_line": Color(1.0, 0.84, 0.30, 0.94),
		"accent": Color(0.18, 0.96, 1.0, 1.0),
		"trail_secondary": Color(0.74, 1.0, 1.0, 1.0),
		"colors": [
			{"id": "cyan", "name": "Electric Cyan", "swatch": Color(0.18, 0.96, 1.0), "cost": 0, "overrides": {}},
			{
				"id": "blue", "name": "Electric Blue", "swatch": Color(0.26, 0.64, 1.0), "cost": 150,
				"overrides": {
					"backdrop": Color(0.025, 0.038, 0.085, 1.0),
					"star_color": Color(0.64, 0.82, 1.0, 0.60),
					"rail_accent_line": Color(0.28, 0.68, 1.0, 0.82),
					"diamond": Color(0.38, 0.76, 1.0, 0.96),
					"felt": Color(0.08, 0.38, 0.60, 1.0),
					"cushion_top": Color(0.06, 0.29, 0.48, 1.0),
					"cushion_highlight": Color(0.30, 0.72, 1.0, 0.92),
					"accent": Color(0.28, 0.68, 1.0, 1.0),
				},
			},
			{
				"id": "green", "name": "Electric Green", "swatch": Color(0.24, 0.96, 0.50), "cost": 150,
				"overrides": {
					"backdrop": Color(0.02, 0.055, 0.04, 1.0),
					"star_color": Color(0.64, 1.0, 0.76, 0.60),
					"rail_accent_line": Color(0.26, 0.96, 0.52, 0.82),
					"diamond": Color(0.38, 1.0, 0.62, 0.96),
					"felt": Color(0.05, 0.44, 0.34, 1.0),
					"cushion_top": Color(0.035, 0.34, 0.26, 1.0),
					"cushion_highlight": Color(0.28, 0.96, 0.56, 0.92),
					"accent": Color(0.26, 0.96, 0.52, 1.0),
				},
			},
			{
				"id": "red", "name": "Electric Red", "swatch": Color(1.0, 0.26, 0.32), "cost": 150,
				"overrides": {
					"backdrop": Color(0.065, 0.022, 0.035, 1.0),
					"star_color": Color(1.0, 0.68, 0.72, 0.60),
					"rail_accent_line": Color(1.0, 0.28, 0.34, 0.82),
					"diamond": Color(1.0, 0.40, 0.44, 0.96),
					"felt": Color(0.22, 0.29, 0.39, 1.0),
					"cushion_top": Color(0.16, 0.22, 0.31, 1.0),
					"cushion_highlight": Color(1.0, 0.34, 0.38, 0.92),
					"accent": Color(1.0, 0.30, 0.34, 1.0),
				},
			},
			{
				"id": "gold", "name": "Solar Gold", "swatch": Color(1.0, 0.82, 0.26), "cost": 150,
				"overrides": {
					"backdrop": Color(0.055, 0.044, 0.022, 1.0),
					"star_color": Color(1.0, 0.90, 0.62, 0.60),
					"rail_accent_line": Color(1.0, 0.82, 0.28, 0.80),
					"diamond": Color(1.0, 0.88, 0.40, 0.96),
					"felt": Color(0.11, 0.38, 0.42, 1.0),
					"cushion_top": Color(0.08, 0.30, 0.34, 1.0),
					"cushion_highlight": Color(1.0, 0.82, 0.30, 0.92),
					"accent": Color(1.0, 0.84, 0.30, 1.0),
				},
			},
		],
	},
	"velocity_trails": {
		"id": "velocity_trails",
		"name": "Synth Velocity",
		"description": "Fading luminous ball-travel lines, synth grid & pulsing pocket halos.",
		"cost": 950,
		"anim_type": "velocity_trails",
		"ball_trails": true,
		"default_color": "cyan",
		"backdrop": Color(0.032, 0.022, 0.068, 1.0),
		"starfield": true,
		"star_color": Color(0.68, 0.88, 1.0, 0.56),
		"rail_outer": Color(0.09, 0.08, 0.18, 1.0),
		"rail_mid": Color(0.14, 0.12, 0.26, 1.0),
		"rail_inner": Color(0.07, 0.06, 0.15, 1.0),
		"rail_accent_line": Color(0.24, 0.92, 1.0, 0.78),
		"casting_light": Color(0.66, 0.76, 0.94, 1.0),
		"casting_dark": Color(0.26, 0.30, 0.48, 1.0),
		"diamond": Color(0.32, 0.96, 1.0, 0.96),
		"felt": Color(0.08, 0.37, 0.54, 1.0),
		"cushion_top": Color(0.06, 0.28, 0.43, 1.0),
		"cushion_shadow": Color(0.025, 0.15, 0.26, 1.0),
		"cushion_highlight": Color(0.28, 0.92, 1.0, 0.92),
		"rail_under_shadow": Color(0.015, 0.07, 0.14, 0.42),
		"marking_line": Color(0.76, 0.96, 1.0, 0.26),
		"marking_spot": Color(0.84, 0.98, 1.0, 0.54),
		"cue_line": Color(1.0, 1.0, 1.0, 0.95),
		"object_line": Color(1.0, 0.84, 0.30, 0.94),
		"accent": Color(0.24, 0.94, 1.0, 1.0),
		"trail_secondary": Color(1.0, 0.36, 0.82, 1.0),
		"colors": [
			{"id": "cyan", "name": "Hyper Cyan", "swatch": Color(0.24, 0.94, 1.0), "cost": 0, "overrides": {}},
			{
				"id": "blue", "name": "Cobalt Surge", "swatch": Color(0.28, 0.64, 1.0), "cost": 150,
				"overrides": {
					"rail_accent_line": Color(0.28, 0.66, 1.0, 0.82),
					"diamond": Color(0.40, 0.76, 1.0, 0.96),
					"felt": Color(0.09, 0.38, 0.60, 1.0),
					"cushion_top": Color(0.065, 0.29, 0.48, 1.0),
					"cushion_highlight": Color(0.32, 0.72, 1.0, 0.92),
					"accent": Color(0.28, 0.66, 1.0, 1.0),
					"trail_secondary": Color(0.60, 0.94, 1.0, 1.0),
				},
			},
			{
				"id": "green", "name": "Acid Mint", "swatch": Color(0.26, 0.96, 0.58), "cost": 150,
				"overrides": {
					"backdrop": Color(0.022, 0.055, 0.048, 1.0),
					"rail_accent_line": Color(0.26, 0.96, 0.58, 0.82),
					"diamond": Color(0.38, 1.0, 0.68, 0.96),
					"felt": Color(0.06, 0.44, 0.38, 1.0),
					"cushion_top": Color(0.04, 0.34, 0.30, 1.0),
					"cushion_highlight": Color(0.28, 0.96, 0.62, 0.92),
					"accent": Color(0.26, 0.96, 0.58, 1.0),
					"trail_secondary": Color(0.84, 1.0, 0.38, 1.0),
				},
			},
			{
				"id": "red", "name": "Crimson Drift", "swatch": Color(1.0, 0.28, 0.36), "cost": 150,
				"overrides": {
					"backdrop": Color(0.065, 0.02, 0.04, 1.0),
					"rail_accent_line": Color(1.0, 0.30, 0.38, 0.82),
					"diamond": Color(1.0, 0.44, 0.48, 0.96),
					"felt": Color(0.22, 0.29, 0.40, 1.0),
					"cushion_top": Color(0.16, 0.22, 0.32, 1.0),
					"cushion_highlight": Color(1.0, 0.34, 0.42, 0.92),
					"accent": Color(1.0, 0.30, 0.38, 1.0),
					"trail_secondary": Color(1.0, 0.72, 0.28, 1.0),
				},
			},
			{
				"id": "violet", "name": "Synth Violet", "swatch": Color(0.84, 0.38, 1.0), "cost": 150,
				"overrides": {
					"backdrop": Color(0.045, 0.02, 0.075, 1.0),
					"rail_accent_line": Color(0.86, 0.40, 1.0, 0.82),
					"diamond": Color(0.92, 0.54, 1.0, 0.96),
					"felt": Color(0.15, 0.35, 0.54, 1.0),
					"cushion_top": Color(0.11, 0.27, 0.43, 1.0),
					"cushion_highlight": Color(0.86, 0.44, 1.0, 0.92),
					"accent": Color(0.86, 0.40, 1.0, 1.0),
					"trail_secondary": Color(0.28, 0.92, 1.0, 1.0),
				},
			},
		],
	},
	"aurora_drift": {
		"id": "aurora_drift",
		"name": "Aurora Cosmos",
		"description": "Drifting starfield, sweeping aurora cloth ribbons & starlight ball wakes.",
		"cost": 1100,
		"anim_type": "aurora_drift",
		"ball_trails": true,
		"default_color": "teal",
		"backdrop": Color(0.02, 0.042, 0.068, 1.0),
		"starfield": true,
		"star_color": Color(0.62, 0.98, 0.90, 0.74),
		"rail_outer": Color(0.07, 0.11, 0.17, 1.0),
		"rail_mid": Color(0.11, 0.17, 0.25, 1.0),
		"rail_inner": Color(0.06, 0.09, 0.15, 1.0),
		"rail_accent_line": Color(0.24, 0.96, 0.80, 0.74),
		"casting_light": Color(0.62, 0.84, 0.86, 1.0),
		"casting_dark": Color(0.24, 0.38, 0.44, 1.0),
		"diamond": Color(0.44, 1.0, 0.88, 0.95),
		"felt": Color(0.06, 0.41, 0.46, 1.0),
		"cushion_top": Color(0.045, 0.32, 0.37, 1.0),
		"cushion_shadow": Color(0.02, 0.18, 0.22, 1.0),
		"cushion_highlight": Color(0.32, 0.96, 0.82, 0.90),
		"rail_under_shadow": Color(0.01, 0.09, 0.13, 0.40),
		"marking_line": Color(0.76, 1.0, 0.94, 0.26),
		"marking_spot": Color(0.84, 1.0, 0.96, 0.54),
		"cue_line": Color(0.98, 1.0, 1.0, 0.95),
		"object_line": Color(1.0, 0.86, 0.34, 0.94),
		"accent": Color(0.24, 0.96, 0.82, 1.0),
		"trail_secondary": Color(0.56, 0.74, 1.0, 1.0),
		"colors": [
			{"id": "teal", "name": "Aurora Teal", "swatch": Color(0.24, 0.96, 0.82), "cost": 0, "overrides": {}},
			{
				"id": "blue", "name": "Glacier Blue", "swatch": Color(0.30, 0.70, 1.0), "cost": 150,
				"overrides": {
					"backdrop": Color(0.02, 0.036, 0.082, 1.0),
					"star_color": Color(0.70, 0.88, 1.0, 0.76),
					"rail_accent_line": Color(0.32, 0.72, 1.0, 0.78),
					"diamond": Color(0.48, 0.84, 1.0, 0.95),
					"felt": Color(0.08, 0.40, 0.60, 1.0),
					"cushion_top": Color(0.06, 0.31, 0.48, 1.0),
					"cushion_highlight": Color(0.38, 0.78, 1.0, 0.90),
					"accent": Color(0.32, 0.74, 1.0, 1.0),
					"trail_secondary": Color(0.76, 0.94, 1.0, 1.0),
				},
			},
			{
				"id": "green", "name": "Borealis Green", "swatch": Color(0.28, 0.96, 0.52), "cost": 150,
				"overrides": {
					"backdrop": Color(0.02, 0.056, 0.044, 1.0),
					"star_color": Color(0.72, 1.0, 0.80, 0.76),
					"rail_accent_line": Color(0.28, 0.96, 0.54, 0.78),
					"diamond": Color(0.46, 1.0, 0.68, 0.95),
					"felt": Color(0.06, 0.45, 0.36, 1.0),
					"cushion_top": Color(0.045, 0.35, 0.28, 1.0),
					"cushion_highlight": Color(0.34, 0.96, 0.58, 0.90),
					"accent": Color(0.28, 0.96, 0.54, 1.0),
					"trail_secondary": Color(0.32, 0.92, 0.96, 1.0),
				},
			},
			{
				"id": "red", "name": "Nebula Red", "swatch": Color(1.0, 0.32, 0.40), "cost": 150,
				"overrides": {
					"backdrop": Color(0.062, 0.022, 0.046, 1.0),
					"star_color": Color(1.0, 0.76, 0.80, 0.76),
					"rail_accent_line": Color(1.0, 0.34, 0.42, 0.78),
					"diamond": Color(1.0, 0.50, 0.56, 0.95),
					"felt": Color(0.22, 0.30, 0.42, 1.0),
					"cushion_top": Color(0.16, 0.23, 0.34, 1.0),
					"cushion_highlight": Color(1.0, 0.40, 0.48, 0.90),
					"accent": Color(1.0, 0.34, 0.42, 1.0),
					"trail_secondary": Color(1.0, 0.76, 0.38, 1.0),
				},
			},
			{
				"id": "gold", "name": "Starlight Gold", "swatch": Color(1.0, 0.84, 0.32), "cost": 150,
				"overrides": {
					"backdrop": Color(0.052, 0.044, 0.026, 1.0),
					"star_color": Color(1.0, 0.94, 0.70, 0.76),
					"rail_accent_line": Color(1.0, 0.84, 0.34, 0.78),
					"diamond": Color(1.0, 0.90, 0.48, 0.95),
					"felt": Color(0.10, 0.40, 0.44, 1.0),
					"cushion_top": Color(0.075, 0.31, 0.35, 1.0),
					"cushion_highlight": Color(1.0, 0.84, 0.38, 0.90),
					"accent": Color(1.0, 0.84, 0.34, 1.0),
					"trail_secondary": Color(0.98, 0.96, 0.82, 1.0),
				},
			},
		],
	},
	"solar_filigree": {
		"id": "solar_filigree",
		"name": "Imperial Chrono",
		"description": "Rotating celestial compass filigree in the cloth & gliding rail glints.",
		"cost": 1250,
		"anim_type": "solar_filigree",
		"ball_trails": false,
		"default_color": "gold",
		"backdrop": Color(0.052, 0.042, 0.032, 1.0),
		"starfield": false,
		"star_color": Color(1.0, 0.92, 0.68, 0.60),
		"rail_outer": Color(0.15, 0.095, 0.06, 1.0),
		"rail_mid": Color(0.22, 0.14, 0.088, 1.0),
		"rail_inner": Color(0.12, 0.075, 0.048, 1.0),
		"rail_accent_line": Color(0.98, 0.82, 0.34, 0.68),
		"casting_light": Color(0.94, 0.80, 0.42, 1.0),
		"casting_dark": Color(0.54, 0.41, 0.16, 1.0),
		"diamond": Color(1.0, 0.88, 0.46, 0.95),
		"felt": Color(0.07, 0.43, 0.38, 1.0),
		"cushion_top": Color(0.05, 0.34, 0.30, 1.0),
		"cushion_shadow": Color(0.02, 0.19, 0.17, 1.0),
		"cushion_highlight": Color(0.96, 0.80, 0.36, 0.88),
		"rail_under_shadow": Color(0.01, 0.10, 0.08, 0.40),
		"marking_line": Color(1.0, 0.92, 0.68, 0.26),
		"marking_spot": Color(1.0, 0.90, 0.56, 0.54),
		"cue_line": Color(1.0, 0.99, 0.94, 0.95),
		"object_line": Color(1.0, 0.84, 0.30, 0.94),
		"accent": Color(1.0, 0.84, 0.34, 1.0),
		"trail_secondary": Color(1.0, 0.95, 0.74, 1.0),
		"colors": [
			{"id": "gold", "name": "Imperial Gold", "swatch": Color(1.0, 0.84, 0.34), "cost": 0, "overrides": {}},
			{
				"id": "silver_ice", "name": "Silver Ice", "swatch": Color(0.80, 0.92, 1.0), "cost": 150,
				"overrides": {
					"backdrop": Color(0.036, 0.048, 0.068, 1.0),
					"rail_outer": Color(0.11, 0.13, 0.18, 1.0),
					"rail_mid": Color(0.17, 0.20, 0.27, 1.0),
					"rail_inner": Color(0.09, 0.11, 0.15, 1.0),
					"rail_accent_line": Color(0.80, 0.92, 1.0, 0.68),
					"casting_light": Color(0.86, 0.92, 0.98, 1.0),
					"casting_dark": Color(0.44, 0.52, 0.62, 1.0),
					"diamond": Color(0.86, 0.95, 1.0, 0.95),
					"felt": Color(0.11, 0.40, 0.54, 1.0),
					"cushion_top": Color(0.08, 0.31, 0.43, 1.0),
					"cushion_highlight": Color(0.76, 0.90, 1.0, 0.88),
					"accent": Color(0.78, 0.92, 1.0, 1.0),
				},
			},
			{
				"id": "emerald", "name": "Royal Emerald", "swatch": Color(0.24, 0.92, 0.58), "cost": 150,
				"overrides": {
					"rail_accent_line": Color(0.32, 0.94, 0.64, 0.68),
					"diamond": Color(0.46, 0.98, 0.72, 0.95),
					"felt": Color(0.06, 0.48, 0.36, 1.0),
					"cushion_top": Color(0.045, 0.38, 0.28, 1.0),
					"cushion_highlight": Color(0.32, 0.92, 0.62, 0.88),
					"accent": Color(0.30, 0.94, 0.62, 1.0),
				},
			},
			{
				"id": "sapphire", "name": "Sapphire Crown", "swatch": Color(0.30, 0.66, 1.0), "cost": 150,
				"overrides": {
					"backdrop": Color(0.03, 0.04, 0.075, 1.0),
					"rail_accent_line": Color(0.38, 0.74, 1.0, 0.68),
					"diamond": Color(0.50, 0.82, 1.0, 0.95),
					"felt": Color(0.09, 0.38, 0.62, 1.0),
					"cushion_top": Color(0.065, 0.29, 0.50, 1.0),
					"cushion_highlight": Color(0.40, 0.74, 1.0, 0.88),
					"accent": Color(0.36, 0.72, 1.0, 1.0),
				},
			},
			{
				"id": "crimson", "name": "Ruby Crest", "swatch": Color(1.0, 0.32, 0.38), "cost": 150,
				"overrides": {
					"backdrop": Color(0.06, 0.028, 0.036, 1.0),
					"rail_accent_line": Color(1.0, 0.36, 0.40, 0.70),
					"diamond": Color(1.0, 0.48, 0.52, 0.95),
					"felt": Color(0.22, 0.31, 0.39, 1.0),
					"cushion_top": Color(0.16, 0.24, 0.31, 1.0),
					"cushion_highlight": Color(1.0, 0.40, 0.44, 0.88),
					"accent": Color(1.0, 0.36, 0.40, 1.0),
				},
			},
		],
	},
}

const CUE_STYLES: Dictionary = {
	"classic_maple": {
		"id": "classic_maple",
		"name": "Classic Maple",
		"description": "Blue chalk tip, ivory ferrule, maple shaft & ebony linen wrap.",
		"cost": 0,
		"default_color": "blue",
		"color_cost": 100,
		"pattern": "classic",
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
		"description": "Luminous chalk tip, graphite shaft & indigo grip with glowing energy rings.",
		"cost": 0,
		"default_color": "teal",
		"color_cost": 100,
		"pattern": "dual_band",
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
		"description": "Low-deflection matte carbon shaft, sight ferrule & machined trim.",
		"cost": 200,
		"default_color": "red",
		"color_cost": 100,
		"pattern": "dual_band",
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
		"description": "Honey birdseye shaft, rosewood forearm & double brushed metallic inlays.",
		"cost": 350,
		"default_color": "gold",
		"color_cost": 100,
		"pattern": "dual_band",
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
		"description": "Starlight-silver shaft, royal violet grip & luminous prism inlays.",
		"cost": 550,
		"default_color": "violet",
		"color_cost": 125,
		"pattern": "dual_band",
		"tip": Color(0.72, 0.44, 1.0, 1.0),
		"ferrule": Color(0.94, 0.92, 1.0, 1.0),
		"shaft": Color(0.78, 0.82, 0.92, 1.0),
		"wrap": Color(0.18, 0.12, 0.32, 1.0),
		"ring": Color(1.0, 0.84, 0.38, 1.0),
		"butt": Color(0.28, 0.16, 0.46, 1.0),
		"band": Color(0.86, 0.46, 1.0, 0.96),
	},
	"stormbreaker": {
		"id": "stormbreaker",
		"name": "Stormbreaker Alloy",
		"description": "Titanium-alloy tri-band tech shaft with dual luminous collar rings.",
		"cost": 600,
		"default_color": "teal",
		"color_cost": 125,
		"pattern": "tri_band",
		"tip": Color(0.20, 0.94, 0.86, 1.0),
		"ferrule": Color(0.86, 0.96, 0.98, 1.0),
		"shaft": Color(0.56, 0.64, 0.74, 1.0),
		"wrap": Color(0.10, 0.14, 0.20, 1.0),
		"ring": Color(0.24, 0.96, 0.88, 1.0),
		"butt": Color(0.16, 0.22, 0.30, 1.0),
		"band": Color(0.24, 0.96, 0.88, 0.98),
	},
	"obsidian_viper": {
		"id": "obsidian_viper",
		"name": "Obsidian Viper",
		"description": "Matte-black stealth shaft with glowing accent ferrule & triple grip bands.",
		"cost": 750,
		"default_color": "green",
		"color_cost": 125,
		"pattern": "viper",
		"tip": Color(0.24, 0.92, 0.46, 1.0),
		"ferrule": Color(0.28, 0.96, 0.52, 1.0),
		"shaft": Color(0.12, 0.14, 0.16, 1.0),
		"wrap": Color(0.06, 0.07, 0.09, 1.0),
		"ring": Color(0.30, 0.96, 0.54, 1.0),
		"butt": Color(0.10, 0.12, 0.15, 1.0),
		"band": Color(0.28, 0.96, 0.50, 0.98),
	},
}

const BALL_FX: Dictionary = {
	"fx_none": {
		"id": "fx_none",
		"name": "No Ball FX",
		"description": "Clean traditional roll & chalk puff only.",
		"cost": 0,
		"vfx_type": "",
		"default_color": "",
		"color_cost": 0,
	},
	"fx_electric": {
		"id": "fx_electric",
		"name": "Electric Arcs",
		"description": "Jagged lightning arcs hug the cue ball and crackle onto contacted object balls.",
		"cost": 500,
		"vfx_type": "electric",
		"default_color": "teal",
		"color_cost": 125,
	},
	"fx_sparks": {
		"id": "fx_sparks",
		"name": "Kinetic Sparks",
		"description": "Crisp shimmering sparks stream behind struck balls and burst on contact.",
		"cost": 500,
		"vfx_type": "sparks",
		"default_color": "amber",
		"color_cost": 125,
	},
	"fx_smoke": {
		"id": "fx_smoke",
		"name": "Billowing Smoke",
		"description": "Soft swirling smoke plumes curl off rolling balls and spread on collision.",
		"cost": 550,
		"vfx_type": "smoke",
		"default_color": "green",
		"color_cost": 125,
	},
	"fx_flames": {
		"id": "fx_flames",
		"name": "Blazing Flames",
		"description": "Flickering flame tongues and glowing embers ignite every contacted ball.",
		"cost": 600,
		"vfx_type": "flames",
		"default_color": "red",
		"color_cost": 125,
	},
	"fx_vapor": {
		"id": "fx_vapor",
		"name": "Arcane Vapor",
		"description": "Luminous translucent mist ribbons and rim halos trail energized balls.",
		"cost": 650,
		"vfx_type": "vapor",
		"default_color": "violet",
		"color_cost": 125,
	},
}

const BALL_SKINS: Dictionary = {
	"standard_classic": {
		"id": "standard_classic",
		"name": "Classic Regulation",
		"description": "Traditional tournament solids & stripes with numbered medallions.",
		"cost": 0,
		"ball_style": "standard",
		"default_color": "",
		"color_cost": 0,
	},
	"random_unlocked": {
		"id": "random_unlocked",
		"name": "Random Unlocked Mix",
		"description": "Automatically shuffles every Solo rack across only the Ball Skins & palettes you own.",
		"cost": 0,
		"ball_style": "random",
		"default_color": "",
		"color_cost": 0,
	},
	"jewel_solids": {
		"id": "jewel_solids",
		"name": "Jewel Gloss Solids",
		"description": "Deep lacquered jewel-toned solids with clean ivory medallions.",
		"cost": 200,
		"ball_style": "solid",
		"default_color": "mix",
		"color_cost": 100,
	},
	"pro_stripes": {
		"id": "pro_stripes",
		"name": "Tournament Stripes",
		"description": "Crisp high-contrast equatorial stripes with dark trim bands.",
		"cost": 250,
		"ball_style": "stripe",
		"default_color": "mix",
		"color_cost": 100,
	},
	"equatorial_rings": {
		"id": "equatorial_rings",
		"name": "Equatorial Rings",
		"description": "Dual precision racing rings framing bold color cores.",
		"cost": 300,
		"ball_style": "rings",
		"default_color": "mix",
		"color_cost": 100,
	},
	"two_tone_split": {
		"id": "two_tone_split",
		"name": "Two-Tone Split",
		"description": "Hemisphere dual-tone shells divided by a metallic gold equator.",
		"cost": 350,
		"ball_style": "split",
		"default_color": "mix",
		"color_cost": 100,
	},
	"marbled_swirl": {
		"id": "marbled_swirl",
		"name": "Marbled Swirl",
		"description": "Seam-free 3D marbled ribbons flowing smoothly across every spin axis.",
		"cost": 450,
		"ball_style": "swirl",
		"default_color": "mix",
		"color_cost": 100,
	},
	"constellation_dots": {
		"id": "constellation_dots",
		"name": "Constellation Dots",
		"description": "Six cardinal medallions accented by eight diagonal starlight pips.",
		"cost": 500,
		"ball_style": "dots",
		"default_color": "mix",
		"color_cost": 100,
	},
	"neon_circuit": {
		"id": "neon_circuit",
		"name": "Neon Plasma Bands",
		"description": "Obsidian shells inlaid with glowing tri-axis neon plasma bands & nodes.",
		"cost": 650,
		"ball_style": "neon_circuit",
		"default_color": "mix",
		"color_cost": 100,
	},
	"solar_nova": {
		"id": "solar_nova",
		"name": "Solar Starburst",
		"description": "Radiant starburst flares erupting across glossy jewel-core spheres.",
		"cost": 750,
		"ball_style": "solar_nova",
		"default_color": "mix",
		"color_cost": 100,
	},
}


static func make_color_key(category: String, item_id: String) -> String:
	return "%s:%s" % [category, item_id]


static func is_valid_theme(theme_id: String) -> bool:
	return TABLE_THEMES.has(theme_id)


static func is_valid_cue(cue_id: String) -> bool:
	return CUE_STYLES.has(cue_id)


static func is_valid_fx(fx_id: String) -> bool:
	return BALL_FX.has(fx_id)


static func is_valid_ball_skin(skin_id: String) -> bool:
	return BALL_SKINS.has(skin_id)


static func is_valid_item(category: String, item_id: String) -> bool:
	match category:
		CAT_THEME:
			return is_valid_theme(item_id)
		CAT_CUE:
			return is_valid_cue(item_id)
		CAT_FX:
			return is_valid_fx(item_id)
		CAT_BALL:
			return is_valid_ball_skin(item_id)
		_:
			return false


static func get_theme(theme_id: String) -> Dictionary:
	if TABLE_THEMES.has(theme_id):
		return TABLE_THEMES[theme_id]
	return TABLE_THEMES[DEFAULT_THEME_ID]


static func get_cue(cue_id: String) -> Dictionary:
	if CUE_STYLES.has(cue_id):
		return CUE_STYLES[cue_id]
	return CUE_STYLES[DEFAULT_CUE_ID]


static func get_fx(fx_id: String) -> Dictionary:
	if BALL_FX.has(fx_id):
		return BALL_FX[fx_id]
	return BALL_FX[DEFAULT_FX_ID]


static func get_ball_skin(skin_id: String) -> Dictionary:
	if BALL_SKINS.has(skin_id):
		return BALL_SKINS[skin_id]
	return BALL_SKINS[DEFAULT_BALL_SKIN_ID]


static func get_theme_cost(theme_id: String) -> int:
	return int(get_theme(theme_id).get("cost", 0))


static func get_cue_cost(cue_id: String) -> int:
	return int(get_cue(cue_id).get("cost", 0))


static func get_fx_cost(fx_id: String) -> int:
	return int(get_fx(fx_id).get("cost", 0))


static func get_ball_skin_cost(skin_id: String) -> int:
	return int(get_ball_skin(skin_id).get("cost", 0))


static func is_theme_animated(theme_id: String) -> bool:
	return String(get_theme(theme_id).get("anim_type", "")) != ""


static func does_theme_have_trails(theme_id: String) -> bool:
	return bool(get_theme(theme_id).get("ball_trails", false))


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


static func get_free_fx_ids() -> Array[String]:
	var out: Array[String] = []
	for fid in FREE_FX_IDS:
		out.append(fid)
	return out


static func get_free_ball_skin_ids() -> Array[String]:
	var out: Array[String] = []
	for bid in FREE_BALL_SKIN_IDS:
		out.append(bid)
	return out


static func get_default_color_id(category: String, item_id: String) -> String:
	match category:
		CAT_THEME:
			return String(get_theme(item_id).get("default_color", ""))
		CAT_CUE:
			return String(get_cue(item_id).get("default_color", ""))
		CAT_FX:
			return String(get_fx(item_id).get("default_color", ""))
		CAT_BALL:
			return String(get_ball_skin(item_id).get("default_color", ""))
		_:
			return ""


## Returns the ordered array of per-item color options: [{id, name, swatch, cost}, ...].
## Starter color always appears first with cost = 0.
static func get_item_colors(category: String, item_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	match category:
		CAT_THEME:
			if not TABLE_THEMES.has(item_id):
				return out
			var raw: Array = TABLE_THEMES[item_id].get("colors", []) as Array
			for entry in raw:
				var d: Dictionary = entry as Dictionary
				out.append({
					"id": String(d["id"]),
					"name": String(d["name"]),
					"swatch": d["swatch"],
					"cost": int(d["cost"]),
				})
		CAT_CUE:
			if not CUE_STYLES.has(item_id):
				return out
			var st: Dictionary = CUE_STYLES[item_id]
			var def_c: String = String(st.get("default_color", "teal"))
			var extra_cost: int = int(st.get("color_cost", 100))
			if CUE_COLOR_PALETTE.has(def_c):
				var dc: Dictionary = CUE_COLOR_PALETTE[def_c]
				out.append({"id": def_c, "name": String(dc["name"]), "swatch": dc["swatch"], "cost": 0})
			for cid in CUE_COLOR_ORDER:
				if cid == def_c:
					continue
				var cdef: Dictionary = CUE_COLOR_PALETTE[cid]
				out.append({"id": cid, "name": String(cdef["name"]), "swatch": cdef["swatch"], "cost": extra_cost})
		CAT_FX:
			if not BALL_FX.has(item_id):
				return out
			var fx: Dictionary = BALL_FX[item_id]
			var def_f: String = String(fx.get("default_color", ""))
			if def_f == "":
				return out
			var fx_cost: int = int(fx.get("color_cost", 125))
			if FX_COLOR_PALETTE.has(def_f):
				var df: Dictionary = FX_COLOR_PALETTE[def_f]
				out.append({"id": def_f, "name": String(df["name"]), "swatch": df["swatch"], "cost": 0})
			for fid in FX_COLOR_ORDER:
				if fid == def_f:
					continue
				var fdef: Dictionary = FX_COLOR_PALETTE[fid]
				out.append({"id": fid, "name": String(fdef["name"]), "swatch": fdef["swatch"], "cost": fx_cost})
		CAT_BALL:
			if not BALL_SKINS.has(item_id):
				return out
			var bsk: Dictionary = BALL_SKINS[item_id]
			var def_b: String = String(bsk.get("default_color", ""))
			if def_b == "":
				return out
			var b_cost: int = int(bsk.get("color_cost", 100))
			for pid in BALL_PALETTE_ORDER:
				var pdef: Dictionary = BALL_PALETTE_DEFS[pid]
				out.append({
					"id": pid,
					"name": String(pdef["name"]),
					"swatch": pdef["swatch"],
					"cost": 0 if pid == def_b else b_cost,
				})
	return out


static func is_valid_color(category: String, item_id: String, color_id: String) -> bool:
	if color_id == "":
		return false
	for entry in get_item_colors(category, item_id):
		if String(entry["id"]) == color_id:
			return true
	return false


static func get_color_cost(category: String, item_id: String, color_id: String) -> int:
	for entry in get_item_colors(category, item_id):
		if String(entry["id"]) == color_id:
			return int(entry["cost"])
	return -1


static func get_color_name(category: String, item_id: String, color_id: String) -> String:
	for entry in get_item_colors(category, item_id):
		if String(entry["id"]) == color_id:
			return String(entry["name"])
	return ""


## Resolves a Table Theme dictionary merged with the selected color variant overrides.
static func get_resolved_theme(theme_id: String, color_id: String = "") -> Dictionary:
	var base: Dictionary = get_theme(theme_id)
	var out: Dictionary = base.duplicate(false)
	var chosen: String = color_id if color_id != "" else String(base.get("default_color", ""))
	var colors: Array = base.get("colors", []) as Array
	for entry in colors:
		var cd: Dictionary = entry as Dictionary
		if String(cd["id"]) == chosen:
			var ov: Dictionary = cd.get("overrides", {}) as Dictionary
			for k in ov.keys():
				out[k] = ov[k]
			out["active_color_id"] = chosen
			out["active_color_name"] = String(cd["name"])
			return out
	out["active_color_id"] = String(base.get("default_color", ""))
	out["active_color_name"] = String((colors[0] as Dictionary)["name"]) if not colors.is_empty() else ""
	return out


## Resolves a Cue Stick style dictionary merged with the selected color trim.
static func get_resolved_cue(cue_id: String, color_id: String = "") -> Dictionary:
	var base: Dictionary = get_cue(cue_id)
	var out: Dictionary = base.duplicate(false)
	var def_c: String = String(base.get("default_color", "teal"))
	var chosen: String = color_id if (color_id != "" and CUE_COLOR_PALETTE.has(color_id)) else def_c
	out["active_color_id"] = chosen
	out["active_color_name"] = String((CUE_COLOR_PALETTE[chosen] as Dictionary)["name"]) if CUE_COLOR_PALETTE.has(chosen) else ""
	if chosen != def_c and CUE_COLOR_PALETTE.has(chosen):
		var pal: Dictionary = CUE_COLOR_PALETTE[chosen]
		out["tip"] = pal["tip"]
		out["ring"] = pal["ring"]
		out["band"] = pal["band"]
		if String(base.get("id", "")) == "obsidian_viper" or String(base.get("id", "")) == "carbon_pro":
			out["ferrule"] = pal["ring"]
	return out


## Resolves a Ball Contact FX definition merged with the selected color's primary/secondary tints.
static func get_resolved_fx(fx_id: String, color_id: String = "") -> Dictionary:
	var base: Dictionary = get_fx(fx_id)
	var out: Dictionary = base.duplicate(false)
	var def_c: String = String(base.get("default_color", ""))
	if def_c == "":
		out["active_color_id"] = ""
		out["active_color_name"] = ""
		out["primary"] = Color(0.75, 0.85, 0.90, 1.0)
		out["secondary"] = Color(0.95, 0.98, 1.0, 1.0)
		return out
	var chosen: String = color_id if (color_id != "" and FX_COLOR_PALETTE.has(color_id)) else def_c
	var pal: Dictionary = FX_COLOR_PALETTE[chosen]
	out["active_color_id"] = chosen
	out["active_color_name"] = String(pal["name"])
	out["primary"] = pal["primary"]
	out["secondary"] = pal["secondary"]
	return out


static func get_ball_palette_swatch_ids(palette_id: String) -> Array[String]:
	var out: Array[String] = []
	if not BALL_PALETTE_DEFS.has(palette_id):
		return out
	var raw: Array = (BALL_PALETTE_DEFS[palette_id] as Dictionary).get("swatch_ids", []) as Array
	for item in raw:
		out.append(String(item))
	return out


## Draws a crisp proportional table-bed preview swatch inside `rect` for the Style Shop tab.
## When `time_s > 0.0` on animated themes, renders live cloth & rail-chase animations!
static func draw_theme_swatch(
	canvas: CanvasItem,
	theme_id: String,
	rect: Rect2,
	color_id: String = "",
	time_s: float = 0.0
) -> void:
	var th: Dictionary = get_resolved_theme(theme_id, color_id)
	var backdrop: Color = th["backdrop"]
	var rail_outer: Color = th["rail_outer"]
	var rail_mid: Color = th["rail_mid"]
	var casting: Color = th["casting_light"]
	var felt: Color = th["felt"]
	var cushion: Color = th["cushion_top"]
	var highlight: Color = th["cushion_highlight"]
	var diamond: Color = th["diamond"]
	var accent_line: Color = th["rail_accent_line"]
	var accent: Color = th["accent"]
	var anim_type: String = String(th.get("anim_type", ""))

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

	# Animated table overlay previews inside swatch
	var pulse: float = 0.5 + 0.5 * sin(time_s * 2.6)
	if anim_type == "pulse_circuit":
		var fc: Vector2 = felt_r.get_center()
		var grid_col := Color(accent.r, accent.g, accent.b, lerpf(0.22, 0.55, pulse))
		var rx: float = felt_r.size.x * 0.34
		var ry: float = felt_r.size.y * 0.36
		var dia := PackedVector2Array([
			fc + Vector2(0.0, -ry),
			fc + Vector2(rx, 0.0),
			fc + Vector2(0.0, ry),
			fc + Vector2(-rx, 0.0),
			fc + Vector2(0.0, -ry),
		])
		canvas.draw_polyline(dia, grid_col, 1.8, true)
		canvas.draw_line(Vector2(felt_r.position.x + 6.0, fc.y), Vector2(felt_r.end.x - 6.0, fc.y), Color(accent.r, accent.g, accent.b, 0.24), 1.2)
		# Traveling chase dots around inner rail
		var chase_u: float = fposmod(time_s * 0.32, 1.0)
		for k in range(2):
			var p: Vector2 = _sample_rect_perimeter(inner.grow(-rail_w * 0.48), fposmod(chase_u + float(k) * 0.5, 1.0))
			canvas.draw_circle(p, 4.4, Color(accent.r, accent.g, accent.b, 0.36))
			canvas.draw_circle(p, 2.4, Color(0.96, 1.0, 1.0, 0.95))
	elif anim_type == "velocity_trails":
		var trail_sec: Color = th.get("trail_secondary", accent)
		var p0 := Vector2(lerpf(felt_r.position.x, felt_r.end.x, 0.18), lerpf(felt_r.position.y, felt_r.end.y, 0.72))
		var p1 := Vector2(lerpf(felt_r.position.x, felt_r.end.x, 0.54), lerpf(felt_r.position.y, felt_r.end.y, 0.28))
		var p2 := Vector2(lerpf(felt_r.position.x, felt_r.end.x, 0.84), lerpf(felt_r.position.y, felt_r.end.y, 0.58))
		canvas.draw_line(p0, p1, Color(accent.r, accent.g, accent.b, 0.38), 6.0, true)
		canvas.draw_line(p0, p1, Color(accent.r, accent.g, accent.b, 0.88), 2.4, true)
		canvas.draw_line(p1, p2, Color(trail_sec.r, trail_sec.g, trail_sec.b, 0.38), 5.5, true)
		canvas.draw_line(p1, p2, Color(trail_sec.r, trail_sec.g, trail_sec.b, 0.86), 2.2, true)
		canvas.draw_circle(p2, 4.0, Color(0.98, 0.98, 1.0, 0.95))
	elif anim_type == "aurora_drift":
		var sec: Color = th.get("trail_secondary", accent)
		var shift: float = sin(time_s * 1.4) * felt_r.size.y * 0.14
		var pts_a := PackedVector2Array()
		var pts_b := PackedVector2Array()
		for i in range(9):
			var u: float = float(i) / 8.0
			var x: float = lerpf(felt_r.position.x + 4.0, felt_r.end.x - 4.0, u)
			var y_a: float = felt_r.get_center().y + sin(u * PI * 2.0 + time_s * 1.8) * felt_r.size.y * 0.18 + shift * 0.5
			var y_b: float = felt_r.get_center().y + cos(u * PI * 1.8 - time_s * 1.3) * felt_r.size.y * 0.20 - shift * 0.5
			pts_a.append(Vector2(x, clampf(y_a, felt_r.position.y + 4.0, felt_r.end.y - 4.0)))
			pts_b.append(Vector2(x, clampf(y_b, felt_r.position.y + 4.0, felt_r.end.y - 4.0)))
		canvas.draw_polyline(pts_a, Color(accent.r, accent.g, accent.b, 0.42), 7.0, true)
		canvas.draw_polyline(pts_b, Color(sec.r, sec.g, sec.b, 0.34), 5.0, true)
		# Tiny twinkling stars inside swatch
		for s in range(5):
			var sx: float = lerpf(felt_r.position.x + 10.0, felt_r.end.x - 10.0, fposmod(float(s) * 0.23 + 0.11, 1.0))
			var sy: float = lerpf(felt_r.position.y + 10.0, felt_r.end.y - 10.0, fposmod(float(s) * 0.37 + 0.17, 1.0))
			var tw: float = 0.4 + 0.6 * absf(sin(time_s * 2.2 + float(s) * 1.4))
			canvas.draw_circle(Vector2(sx, sy), 1.6, Color(0.95, 1.0, 1.0, tw * 0.85))
	elif anim_type == "solar_filigree":
		var fc: Vector2 = felt_r.get_center()
		var rr: float = minf(felt_r.size.x, felt_r.size.y) * 0.34
		var fil_col := Color(accent.r, accent.g, accent.b, lerpf(0.32, 0.62, pulse))
		canvas.draw_arc(fc, rr, 0.0, TAU, 28, fil_col, 1.8, true)
		canvas.draw_arc(fc, rr * 0.62, 0.0, TAU, 24, Color(accent.r, accent.g, accent.b, 0.32), 1.3, true)
		var rot: float = time_s * 0.45
		for sp in range(8):
			var ang: float = rot + float(sp) * (TAU / 8.0)
			var p_in: Vector2 = fc + Vector2(cos(ang), sin(ang)) * (rr * 0.30)
			var p_out: Vector2 = fc + Vector2(cos(ang), sin(ang)) * (rr * 1.08)
			canvas.draw_line(p_in, p_out, fil_col, 1.4, true)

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
	var pk_pts: Array[Vector2] = [
		inner.position + Vector2(pk_off, pk_off),
		Vector2(inner.end.x - pk_off, inner.position.y + pk_off),
		Vector2(inner.position.x + pk_off, inner.end.y - pk_off),
		inner.end - Vector2(pk_off, pk_off),
	]
	for pp in pk_pts:
		if anim_type == "velocity_trails":
			canvas.draw_arc(pp, pocket_r + 2.2, 0.0, TAU, 16, Color(accent.r, accent.g, accent.b, lerpf(0.35, 0.85, pulse)), 1.6, true)
		canvas.draw_circle(pp, pocket_r, well_col)

	var dia_r: float = maxf(2.4, min_dim * 0.024)
	var rail_mid_off: float = rail_w * 0.45
	for frac in [0.35, 0.5, 0.65]:
		var dx: float = lerpf(inner.position.x, inner.end.x, frac)
		canvas.draw_circle(Vector2(dx, inner.position.y + rail_mid_off), dia_r, diamond)
		canvas.draw_circle(Vector2(dx, inner.end.y - rail_mid_off), dia_r, diamond)


## Draws a crisp proportional horizontal cue stick preview inside `rect` for the Style Shop tab.
static func draw_cue_preview(canvas: CanvasItem, cue_id: String, rect: Rect2, color_id: String = "") -> void:
	var st: Dictionary = get_resolved_cue(cue_id, color_id)
	var cy: float = rect.get_center().y
	var pad_x: float = maxf(12.0, rect.size.x * 0.025)
	var x0: float = rect.position.x + pad_x
	var x1: float = rect.end.x - pad_x
	var span: float = maxf(40.0, x1 - x0)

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

	canvas.draw_line(Vector2(x0, cy + 4.0 * scale_r), Vector2(x1, cy + 4.0 * scale_r), Color(0.0, 0.0, 0.0, 0.38), 11.0 * scale_r, true)

	_draw_cue_bar(canvas, x0, tip_x1, cy, r_tip, r_tip + 0.3 * scale_r, st["tip"])
	_draw_cue_bar(canvas, tip_x1, ferr_x1, cy, r_tip + 0.3 * scale_r, r_ferr, st["ferrule"])
	_draw_cue_bar(canvas, ferr_x1, shaft_x1, cy, r_ferr, r_mid, st["shaft"])
	_draw_cue_bar(canvas, shaft_x1, wrap_x1, cy, r_mid, r_wrap, st["wrap"])

	var band: Color = st["band"]
	var pattern: String = String(st.get("pattern", "dual_band"))
	if band.a > 0.01:
		var fracs: Array[float] = [0.14, 0.72]
		if pattern == "tri_band" or pattern == "viper":
			fracs = [0.10, 0.44, 0.78]
		for f in fracs:
			var bx0: float = lerpf(shaft_x1, wrap_x1, f)
			var bx1: float = lerpf(shaft_x1, wrap_x1, f + 0.075)
			_draw_cue_bar(canvas, bx0, bx1, cy, lerpf(r_mid, r_wrap, f), lerpf(r_mid, r_wrap, f + 0.075), band)
		if pattern == "tri_band":
			# Dual luminous collar ring near joint
			var cx0: float = shaft_x1 - span * 0.032
			var cx1: float = shaft_x1 - span * 0.008
			_draw_cue_bar(canvas, cx0, cx1, cy, r_mid - 0.25 * scale_r, r_mid, st["ring"])

	_draw_cue_bar(canvas, wrap_x1, ring_x1, cy, r_wrap, r_wrap + 0.3 * scale_r, st["ring"])
	_draw_cue_bar(canvas, ring_x1, x1, cy, r_wrap + 0.3 * scale_r, r_butt, st["butt"])

	canvas.draw_line(
		Vector2(ferr_x1, cy - r_ferr * 0.45),
		Vector2(wrap_x1, cy - r_wrap * 0.45),
		Color(1.0, 1.0, 1.0, 0.26),
		maxf(1.5, 1.3 * scale_r),
		true
	)


## Draws an animated/stylized Ball Contact FX preview badge inside `rect` for the `[ FX ]` sub-tab.
static func draw_fx_preview(
	canvas: CanvasItem,
	fx_id: String,
	rect: Rect2,
	color_id: String = "",
	time_s: float = 0.0
) -> void:
	var fx: Dictionary = get_resolved_fx(fx_id, color_id)
	var vfx_type: String = String(fx.get("vfx_type", ""))
	var primary: Color = fx["primary"]
	var secondary: Color = fx["secondary"]

	canvas.draw_rect(rect, Color(0.035, 0.06, 0.09, 0.96), true)
	var c: Vector2 = rect.get_center()
	var ball_r: float = minf(rect.size.x, rect.size.y) * 0.25

	# Subtle background glow behind the preview ball
	if vfx_type != "":
		var pulse: float = 0.78 + 0.22 * sin(time_s * 3.8)
		canvas.draw_circle(c, ball_r * 1.75, Color(primary.r, primary.g, primary.b, 0.16 * pulse))
		canvas.draw_circle(c, ball_r * 1.32, Color(primary.r, primary.g, primary.b, 0.26 * pulse))

	# Draw iconic ivory cue ball in center
	canvas.draw_circle(c + Vector2(3.0, 4.0), ball_r * 1.02, Color(0.0, 0.0, 0.0, 0.38))
	canvas.draw_circle(c, ball_r, Color(0.96, 0.95, 0.91, 1.0))
	canvas.draw_circle(c - Vector2(ball_r * 0.30, ball_r * 0.32), ball_r * 0.28, Color(1.0, 1.0, 1.0, 0.62))
	canvas.draw_circle(c + Vector2(ball_r * 0.22, -ball_r * 0.06), maxf(2.4, ball_r * 0.13), Color(0.86, 0.14, 0.18, 1.0))

	match vfx_type:
		"electric":
			for b_idx in range(3):
				var base_ang: float = time_s * 2.4 + float(b_idx) * (TAU / 3.0)
				var pts := PackedVector2Array()
				for s in range(6):
					var u: float = float(s) / 5.0
					var ang: float = base_ang + u * 1.35
					var jig: float = sin(time_s * 18.0 + float(s * 7 + b_idx * 13)) * ball_r * 0.24
					var rr: float = ball_r * 1.18 + jig
					pts.append(c + Vector2(cos(ang), sin(ang)) * rr)
				canvas.draw_polyline(pts, Color(primary.r, primary.g, primary.b, 0.72), 4.2, true)
				canvas.draw_polyline(pts, secondary, 1.8, true)
		"flames":
			for f_idx in range(7):
				var u: float = float(f_idx) / 7.0
				var ang: float = -PI * 0.5 + (u - 0.5) * 2.6 + sin(time_s * 5.0 + float(f_idx)) * 0.16
				var flame_len: float = ball_r * (0.65 + 0.32 * absf(sin(time_s * 7.5 + float(f_idx) * 1.7)))
				var base_p: Vector2 = c + Vector2(cos(ang), sin(ang)) * (ball_r * 0.90)
				var tip_p: Vector2 = base_p + Vector2(cos(ang - 0.12), sin(ang - 0.12) - 0.35).normalized() * flame_len
				var side := Vector2(-sin(ang), cos(ang)) * (ball_r * 0.22)
				canvas.draw_colored_polygon(PackedVector2Array([base_p - side, tip_p, base_p + side]), Color(primary.r, primary.g, primary.b, 0.78))
				canvas.draw_colored_polygon(PackedVector2Array([base_p - side * 0.5, base_p.lerp(tip_p, 0.68), base_p + side * 0.5]), Color(secondary.r, secondary.g, secondary.b, 0.85))
		"smoke":
			for s_idx in range(6):
				var phase: float = fposmod(time_s * 0.65 + float(s_idx) / 6.0, 1.0)
				var ox: float = -ball_r * (0.6 + phase * 1.25) + sin(phase * 5.0 + float(s_idx)) * 7.0
				var oy: float = -ball_r * 0.15 + cos(phase * 4.0 + float(s_idx) * 2.0) * ball_r * 0.55
				var sr: float = ball_r * lerpf(0.28, 0.64, phase)
				var sa: float = (1.0 - phase) * 0.48
				canvas.draw_circle(c + Vector2(ox, oy), sr, Color(primary.r, primary.g, primary.b, sa))
				canvas.draw_circle(c + Vector2(ox + 2.0, oy - 2.0), sr * 0.58, Color(secondary.r, secondary.g, secondary.b, sa * 0.55))
		"vapor":
			for r_idx in range(2):
				var pts := PackedVector2Array()
				var sign_y: float = -1.0 if r_idx == 0 else 1.0
				for s in range(9):
					var u: float = float(s) / 8.0
					var x: float = c.x + ball_r * 0.3 - u * (rect.size.x * 0.44)
					var y: float = c.y + sign_y * ball_r * (0.45 + u * 0.35) + sin(u * 5.0 - time_s * 4.5 + float(r_idx)) * 6.5
					pts.append(Vector2(x, y))
				canvas.draw_polyline(pts, Color(primary.r, primary.g, primary.b, 0.52), 7.5, true)
				canvas.draw_polyline(pts, Color(secondary.r, secondary.g, secondary.b, 0.82), 2.5, true)
			canvas.draw_arc(c, ball_r * 1.18, 0.0, TAU, 28, Color(primary.r, primary.g, primary.b, 0.72), 2.8, true)
		"sparks":
			for k in range(10):
				var phase: float = fposmod(time_s * 1.35 + float(k) * 0.17, 1.0)
				var ang: float = float(k) * 0.64 + sin(float(k) * 2.1) * 0.25
				var d0: float = ball_r * lerpf(0.95, 1.85, phase)
				var d1: float = d0 + ball_r * 0.34 * (1.0 - phase * 0.5)
				var p0: Vector2 = c + Vector2(cos(ang), sin(ang)) * d0
				var p1: Vector2 = c + Vector2(cos(ang), sin(ang)) * d1
				var a: float = (1.0 - phase) * 0.95
				canvas.draw_line(p0, p1, Color(primary.r, primary.g, primary.b, a), 3.0, true)
				canvas.draw_circle(p1, 2.0, Color(secondary.r, secondary.g, secondary.b, a))
		_:
			canvas.draw_arc(c, ball_r * 1.24, 0.0, TAU, 24, Color(0.45, 0.58, 0.66, 0.45), 1.8, true)


## Draws a 3-ball preview showcase inside `rect` for the `[ BALLS ]` sub-tab.
static func draw_ball_skin_preview(
	canvas: CanvasItem,
	skin_id: String,
	rect: Rect2,
	palette_id: String = "mix"
) -> void:
	canvas.draw_rect(rect, Color(0.035, 0.065, 0.09, 0.96), true)
	var bsk: Dictionary = get_ball_skin(skin_id)
	var style: String = String(bsk.get("ball_style", "standard"))
	var pal_key: String = palette_id if BALL_PALETTE_DEFS.has(palette_id) else "mix"
	var p_colors: Array = (BALL_PALETTE_DEFS[pal_key] as Dictionary)["preview_colors"] as Array

	var cy: float = rect.get_center().y
	var r: float = minf(rect.size.y * 0.33, rect.size.x * 0.145)
	var xs: Array[float] = [
		lerpf(rect.position.x, rect.end.x, 0.22),
		lerpf(rect.position.x, rect.end.x, 0.50),
		lerpf(rect.position.x, rect.end.x, 0.78),
	]

	for i in range(3):
		var c := Vector2(xs[i], cy)
		var col: Color = p_colors[i % p_colors.size()] as Color
		var draw_style: String = style
		if style == "standard":
			col = Color(0.95, 0.78, 0.12) if i == 0 else (Color(0.08, 0.09, 0.11) if i == 1 else Color(0.84, 0.16, 0.16))
			draw_style = "stripe" if i == 2 else "solid"
		elif style == "random":
			var cycle_styles: Array[String] = ["rings", "swirl", "neon_circuit"]
			draw_style = cycle_styles[i % cycle_styles.size()]
		_draw_preview_ball(canvas, c, r, col, draw_style)


static func _draw_preview_ball(canvas: CanvasItem, c: Vector2, r: float, base: Color, style: String) -> void:
	var ivory := Color(0.96, 0.95, 0.91, 1.0)
	var dark := Color(0.10, 0.11, 0.14, 1.0)
	canvas.draw_circle(c + Vector2(2.5, 3.5), r * 1.02, Color(0.0, 0.0, 0.0, 0.38))

	match style:
		"stripe":
			canvas.draw_circle(c, r, ivory)
			canvas.draw_rect(Rect2(Vector2(c.x - r * 0.92, c.y - r * 0.44), Vector2(r * 1.84, r * 0.88)), base, true)
			canvas.draw_arc(c, r, 0.0, TAU, 24, dark, 1.4, true)
			canvas.draw_circle(c, r * 0.34, ivory)
		"rings":
			canvas.draw_circle(c, r, base)
			canvas.draw_line(Vector2(c.x - r * 0.88, c.y - r * 0.30), Vector2(c.x + r * 0.88, c.y - r * 0.30), ivory, maxf(2.4, r * 0.15), true)
			canvas.draw_line(Vector2(c.x - r * 0.88, c.y + r * 0.30), Vector2(c.x + r * 0.88, c.y + r * 0.30), ivory, maxf(2.4, r * 0.15), true)
		"split":
			canvas.draw_circle(c, r, ivory)
			var top_pts := PackedVector2Array()
			for s in range(15):
				var ang: float = lerpf(PI, TAU, float(s) / 14.0)
				top_pts.append(c + Vector2(cos(ang), sin(ang)) * r)
			canvas.draw_colored_polygon(top_pts, base)
			canvas.draw_line(Vector2(c.x - r, c.y), Vector2(c.x + r, c.y), Color(0.96, 0.84, 0.38), maxf(2.6, r * 0.16), true)
		"swirl":
			canvas.draw_circle(c, r, base.darkened(0.22))
			canvas.draw_arc(c + Vector2(-r * 0.18, r * 0.10), r * 0.56, -0.4, 2.5, 16, base.lightened(0.38), maxf(3.0, r * 0.24), true)
			canvas.draw_arc(c + Vector2(r * 0.16, -r * 0.12), r * 0.44, 2.2, 5.1, 16, ivory.lerp(base, 0.35), maxf(2.4, r * 0.18), true)
		"dots":
			canvas.draw_circle(c, r, base)
			canvas.draw_circle(c, r * 0.30, ivory)
			for d_off in [Vector2(-0.56, -0.42), Vector2(0.56, -0.42), Vector2(-0.56, 0.42), Vector2(0.56, 0.42)]:
				canvas.draw_circle(c + (d_off as Vector2) * r, maxf(2.2, r * 0.14), ivory)
		"neon_circuit":
			var glow: Color = base.lightened(0.28)
			canvas.draw_circle(c, r, Color(0.08, 0.10, 0.14, 1.0))
			canvas.draw_arc(c, r * 0.82, 0.0, TAU, 24, glow, maxf(2.4, r * 0.14), true)
			canvas.draw_line(Vector2(c.x - r * 0.84, c.y), Vector2(c.x + r * 0.84, c.y), glow, maxf(2.2, r * 0.13), true)
			canvas.draw_line(Vector2(c.x, c.y - r * 0.84), Vector2(c.x, c.y + r * 0.84), glow, maxf(2.2, r * 0.13), true)
			canvas.draw_circle(c, r * 0.24, Color(0.95, 1.0, 1.0, 0.95))
		"solar_nova":
			var flare: Color = base.lightened(0.45)
			canvas.draw_circle(c, r, base.darkened(0.28))
			for sp in range(8):
				var ang: float = float(sp) * (TAU / 8.0)
				canvas.draw_line(c, c + Vector2(cos(ang), sin(ang)) * (r * 0.88), flare, maxf(2.0, r * 0.12), true)
			canvas.draw_circle(c, r * 0.34, Color(1.0, 0.96, 0.82, 0.96))
		_:
			canvas.draw_circle(c, r, base)
			canvas.draw_circle(c, r * 0.34, ivory)
			canvas.draw_circle(c, r * 0.14, base.darkened(0.35))

	# Gloss highlight
	canvas.draw_circle(c - Vector2(r * 0.32, r * 0.32), r * 0.24, Color(1.0, 1.0, 1.0, 0.44))


static func _sample_rect_perimeter(r: Rect2, u: float) -> Vector2:
	var perim: float = (r.size.x + r.size.y) * 2.0
	var d: float = fposmod(u, 1.0) * perim
	if d < r.size.x:
		return Vector2(r.position.x + d, r.position.y)
	d -= r.size.x
	if d < r.size.y:
		return Vector2(r.end.x, r.position.y + d)
	d -= r.size.y
	if d < r.size.x:
		return Vector2(r.end.x - d, r.end.y)
	d -= r.size.x
	return Vector2(r.position.x, r.end.y - d)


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
