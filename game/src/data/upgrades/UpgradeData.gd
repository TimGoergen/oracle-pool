class_name UpgradeData
extends Resource

## Upgrade progression & Toy Sandbox override model for Oracle Pool.
## Implements the 5-tier configuration matrix for Oracle Sight, Vibrio Mastery,
## Strike Power, and Vernier Precision, plus live hot-swappable Sandbox overrides.

const ORACLE_LENGTH_BY_TIER: Array[float] = [2.6, 3.0, 3.5, 4.0, 4.5]
const ORACLE_BOUNCES_BY_TIER: Array[int] = [0, 1, 2, 3, -1] # -1 = unlimited
const ORACLE_POST_CONTACT_CUE_BY_TIER: Array[bool] = [false, false, true, true, true]
const ORACLE_OBJECT_PATH_LEN_BY_TIER: Array[float] = [0.28, 0.55, 1.0, 1.8, 3.0]
const ORACLE_OBJECT_BOUNCES_BY_TIER: Array[bool] = [false, false, false, true, true]

const VIBRIO_SAFE_RADIUS_BY_TIER: Array[float] = [0.35, 0.50, 0.65, 0.80, 0.92]
const STRIKE_MAX_POWER_BY_TIER: Array[float] = [6.0, 7.25, 8.5, 9.75, 11.0]
const VERNIER_DEG_PER_100PX_BY_TIER: Array[float] = [0.22, 0.16, 0.12, 0.08, 0.05]

# Active progression tiers (1..5); Oracle Sight defaults to Tier 1 (clean Billiard Hero baseline)
@export_range(1, 5) var oracle_sight_tier: int = 1:
	set(value):
		oracle_sight_tier = clampi(value, 1, 5)
		emit_changed()

@export_range(1, 5) var vibrio_mastery_tier: int = 3:
	set(value):
		vibrio_mastery_tier = clampi(value, 1, 5)
		emit_changed()

@export_range(1, 5) var strike_power_tier: int = 3:
	set(value):
		strike_power_tier = clampi(value, 1, 5)
		emit_changed()

@export_range(1, 5) var vernier_precision_tier: int = 3:
	set(value):
		vernier_precision_tier = clampi(value, 1, 5)
		emit_changed()

# Live Toy Sandbox overrides (hot-swappable without resetting table state)
var sandbox_override_enabled: bool = false
var sandbox_foresight_length_m: float = 2.2
var sandbox_bounce_limit: int = 2
var sandbox_vibrio_safe_radius: float = 0.65
var sandbox_max_power_mps: float = 8.5
var sandbox_precision_snap: bool = false


func get_foresight_length_m() -> float:
	if sandbox_override_enabled:
		return clampf(sandbox_foresight_length_m, 0.5, 4.5)
	return ORACLE_LENGTH_BY_TIER[oracle_sight_tier - 1]


func get_bounce_limit() -> int:
	if sandbox_override_enabled:
		return sandbox_bounce_limit
	return ORACLE_BOUNCES_BY_TIER[oracle_sight_tier - 1]


func should_show_object_path() -> bool:
	return get_object_path_length_m() > 0.0


func should_show_post_contact_cue_path() -> bool:
	if sandbox_override_enabled:
		return sandbox_foresight_length_m >= 3.0 or sandbox_bounce_limit >= 2 or sandbox_bounce_limit < 0
	return ORACLE_POST_CONTACT_CUE_BY_TIER[oracle_sight_tier - 1]


func get_object_path_length_m() -> float:
	if sandbox_override_enabled:
		return clampf(sandbox_foresight_length_m * 0.55, 0.28, 3.0)
	return ORACLE_OBJECT_PATH_LEN_BY_TIER[oracle_sight_tier - 1]


func should_allow_object_bounces() -> bool:
	if sandbox_override_enabled:
		return sandbox_bounce_limit >= 3 or sandbox_bounce_limit < 0
	return ORACLE_OBJECT_BOUNCES_BY_TIER[oracle_sight_tier - 1]


func get_vibrio_safe_radius() -> float:
	if sandbox_override_enabled:
		return clampf(sandbox_vibrio_safe_radius, 0.35, 0.92)
	return VIBRIO_SAFE_RADIUS_BY_TIER[vibrio_mastery_tier - 1]


func get_max_strike_power_mps() -> float:
	if sandbox_override_enabled:
		return clampf(sandbox_max_power_mps, 6.0, 11.5)
	return STRIKE_MAX_POWER_BY_TIER[strike_power_tier - 1]


func get_vernier_deg_per_100px() -> float:
	return VERNIER_DEG_PER_100PX_BY_TIER[vernier_precision_tier - 1]


func is_precision_snap_enabled() -> bool:
	if sandbox_override_enabled:
		return sandbox_precision_snap
	return vernier_precision_tier >= 5


func enable_sandbox_from_current_tiers() -> void:
	if not sandbox_override_enabled:
		sandbox_foresight_length_m = ORACLE_LENGTH_BY_TIER[oracle_sight_tier - 1]
		sandbox_bounce_limit = ORACLE_BOUNCES_BY_TIER[oracle_sight_tier - 1]
		sandbox_vibrio_safe_radius = VIBRIO_SAFE_RADIUS_BY_TIER[vibrio_mastery_tier - 1]
		sandbox_max_power_mps = STRIKE_MAX_POWER_BY_TIER[strike_power_tier - 1]
		sandbox_precision_snap = vernier_precision_tier >= 5
		sandbox_override_enabled = true
		emit_changed()


func set_sandbox_values(
	length_m: float,
	bounces: int,
	safe_radius: float,
	max_power: float,
	precision_snap: bool
) -> void:
	sandbox_override_enabled = true
	sandbox_foresight_length_m = clampf(length_m, 0.5, 4.5)
	sandbox_bounce_limit = bounces
	sandbox_vibrio_safe_radius = clampf(safe_radius, 0.35, 0.92)
	sandbox_max_power_mps = clampf(max_power, 6.0, 11.5)
	sandbox_precision_snap = precision_snap
	emit_changed()


func reset_to_standard() -> void:
	sandbox_override_enabled = false
	sandbox_foresight_length_m = ORACLE_LENGTH_BY_TIER[oracle_sight_tier - 1]
	sandbox_bounce_limit = ORACLE_BOUNCES_BY_TIER[oracle_sight_tier - 1]
	sandbox_vibrio_safe_radius = VIBRIO_SAFE_RADIUS_BY_TIER[vibrio_mastery_tier - 1]
	sandbox_max_power_mps = STRIKE_MAX_POWER_BY_TIER[strike_power_tier - 1]
	sandbox_precision_snap = vernier_precision_tier >= 5
	emit_changed()
