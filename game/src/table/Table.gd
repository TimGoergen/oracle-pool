class_name Table
extends Node2D

## Interactive 2.5D Billiard Table scene controller.
## Bridges deterministic 480Hz BilliardsPhysics, synchronous TrajectoryPredictor,
## and 2.5D Ball/TrajectoryRibbon rendering inside the 1080x1920 portrait playfield.

signal shot_started(strike_vector: Vector2, spin_offset: Vector2)
signal ball_hit(ball_a: int, ball_b: int, speed: float)
signal rail_hit(ball_id: int, speed: float)
signal ball_pocketed(ball_id: int, pocket_id: int)
signal shot_completed(summary: Dictionary)
signal aim_changed(aim_angle_rad: float)
signal rules_updated(outcome: BaseRuleset.ShotOutcome)
signal skills_state_changed
signal skill_feedback_message(message: String)
signal match_rewards_finalized(receipt: Dictionary)
signal achievements_unlocked(achievements: Array[Dictionary])

const BALL_SCENE := preload("res://src/table/Ball.tscn")

enum GameMode {
	SOLO_CLEAR,
	EIGHT_BALL,
	NINE_BALL,
}

const RAIL_FRAME_WIDTH_M: float = 0.228
const POCKET_WELL_RADIUS_M: float = BilliardsPhysics.DEFAULT_POCKET_RADIUS
const CORNER_WELL_RECESS_M: float = BilliardsPhysics.CORNER_POCKET_RECESS
const SIDE_WELL_RECESS_M: float = BilliardsPhysics.SIDE_POCKET_RECESS

# Layout inside 1080x1920 portrait viewport (Center Playfield Zone: y = 230..1574)
@export var pixels_per_meter: float = 480.0
@export var table_center_px: Vector2 = Vector2(540.0, 902.0)
@export var rail_frame_width_px: float = 88.0

# Foresight parameters (dynamically updated by Upgrade System / Sandbox Panel)
var foresight_max_distance: float = 2.6
var foresight_max_bounces: int = 0
var foresight_show_object_path: bool = true
var foresight_show_post_contact_cue: bool = false
var foresight_object_length_m: float = 0.28
var foresight_allow_object_bounces: bool = false

const DEFAULT_PREVIEW_POWER_MPS: float = 4.6

const _FELT_GRAIN_SIZE: int = 256
const _LAMP_VIGNETTE_W: int = 128
const _LAMP_VIGNETTE_H: int = 256

static var _felt_grain_texture: ImageTexture = null
static var _lamp_vignette_texture: ImageTexture = null

# Current aiming state
var aim_angle: float = -PI * 0.5 # Straight up the portrait table
var spin_offset: Vector2 = Vector2.ZERO
var cue_elevation_rad: float = 0.0
var preview_power_mps: float = DEFAULT_PREVIEW_POWER_MPS

# Simulation & match state
var table_bounds: Rect2 = BilliardsPhysics.get_default_table_bounds()
var pockets: PackedVector2Array = PackedVector2Array()
var obstacles: Array[Rect2] = []
var balls: Array[BallState] = []
var is_simulating: bool = false
var game_mode: int = GameMode.SOLO_CLEAR
var vs_ai: bool = true
var ai_difficulty: int = BilliardAI.Difficulty.INTERMEDIATE
var current_solo_layout_id: String = ""
var current_solo_ball_visuals: Dictionary = {}
var active_theme_id: String = ThemeCatalog.DEFAULT_THEME_ID
var active_theme_color_id: String = ""
var active_cue_id: String = ThemeCatalog.DEFAULT_CUE_ID
var active_cue_color_id: String = ""
var active_fx_id: String = ThemeCatalog.DEFAULT_FX_ID
var active_fx_color_id: String = ""
var _theme_anim_time: float = 0.0
var _applied_solo_skin_key: String = ""
var ruleset: BaseRuleset = SoloClearRules.new()
var is_ball_in_hand: bool = false
var _bih_position_valid: bool = true
var _ai_turn_timer: float = -1.0
var sound_fx: SoundFX = null
var progression: Dictionary = ProgressionManager.default_progression()
var stats: Dictionary = StatsManager.default_stats()
var progression_session: ProgressionManager.MatchSession = ProgressionManager.MatchSession.new()
var match_lives_lost: int = 0
var match_break_run_valid: bool = false
var _shot_shooter_id: int = BaseRuleset.PlayerId.PLAYER_1
var _shot_was_break: bool = false
var _shot_player_group_before: int = 0
var _shot_pocket_radius: float = BilliardsPhysics.DEFAULT_POCKET_RADIUS

var _ball_nodes: Dictionary = {} # int -> Ball
var _felt_origin_px: Vector2 = Vector2.ZERO
var _playfield_rect: Rect2 = Rect2()
var _step_events := BilliardsPhysics.StepEvents.new()
var _shot_first_contact_id: int = -1
var _shot_rail_hit_after_contact: bool = false
var _shot_pocketed_ids: Array[int] = []
var _shot_pocketed_map: Dictionary = {}
var _shot_rail_ball_ids: Array[int] = []
var _shot_ball_cushion_impacts: Dictionary = {} # int ball_id -> Array[Dictionary] (non-facing impacts)
var _shot_obj_hit_ball_ids: Dictionary = {}     # int ball_id -> true (object-to-object contact)
var _shot_cue_after_first_hit_ids: Dictionary = {} # int ball_id -> true (cue hit after first contact)
const TAP_MAX_DURATION_MS: int = 250
const TAP_MAX_MOVE_PX: float = 12.0
const AIM_DRAG_DAMPING: float = 0.24 # Weighted drag damping for fluid, steady aiming

var _shot_lowest_ball_before: int = -1
var _is_dragging_aim: bool = false
var _is_dragging_cue_ball: bool = false
var _drag_start_pos: Vector2 = Vector2.ZERO
var _drag_last_pos: Vector2 = Vector2.ZERO
var _drag_start_ms: int = 0
var _drag_has_moved: bool = false
var _bih_grab_offset_m: Vector2 = Vector2.ZERO
var _aim_haptic_accum_deg: float = 0.0

@onready var _balls_container: Node2D = $BallsContainer
@onready var _trajectory_ribbon: TrajectoryRibbon = $TrajectoryRibbon
@onready var _cue_stick: CueStick = get_node_or_null("CueStick")
@onready var _table_vfx: TableVFX = get_node_or_null("TableVFX")
@onready var _hud: HUD = get_node_or_null("HUDLayer/HUD")


func _ready() -> void:
	# Enable repeat sampling so the cached 256x256 felt grain tiles seamlessly across cushion_rect.
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	sound_fx = SoundFX.new()
	add_child(sound_fx)
	var audio_cfg: Dictionary = GameStateStore.load_audio_settings()
	sound_fx.set_volume_linear(float(audio_cfg.get("volume_linear", 1.0)))
	sound_fx.set_muted(bool(audio_cfg.get("muted", false)))
	sound_fx.set_ambient_enabled(bool(audio_cfg.get("ambient_enabled", false)))
	if DisplayServer.get_name() != "headless":
		progression = GameStateStore.load_progression()
		stats = GameStateStore.load_stats()
	else:
		progression = ProgressionManager.default_progression()
		stats = StatsManager.default_stats()

	apply_equipped_cosmetics()

	pockets = BilliardsPhysics.get_default_pockets(table_bounds)
	var felt_size_px: Vector2 = table_bounds.size * pixels_per_meter
	_felt_origin_px = table_center_px - felt_size_px * 0.5

	var action: int = GameStateStore.pending_action
	if action == GameStateStore.LaunchAction.CONTINUE_GAME:
		GameStateStore.clear_pending_launch()
		if not restore_saved_game(GameStateStore.load_game()):
			start_mode(game_mode)
	elif action == GameStateStore.LaunchAction.NEW_GAME:
		vs_ai = GameStateStore.pending_vs_ai
		var target_mode: int = GameStateStore.pending_mode
		GameStateStore.clear_pending_launch()
		start_mode(target_mode)
		_auto_save_game()
	elif balls.is_empty():
		start_mode(game_mode)

	if _hud != null:
		_hud.bind_table(self)
	queue_redraw()


func start_mode(mode: int, forced_solo_layout_id: String = "", preserve_ball_visuals: bool = false) -> void:
	game_mode = clampi(mode, GameMode.SOLO_CLEAR, GameMode.NINE_BALL)
	obstacles = []
	_ai_turn_timer = -1.0

	match game_mode:
		GameMode.SOLO_CLEAR:
			var lid: String = (
				forced_solo_layout_id
				if SoloLayoutCatalog.is_valid_layout(forced_solo_layout_id)
				else SoloLayoutCatalog.pick_random_layout_id(current_solo_layout_id)
			)
			current_solo_layout_id = lid
			var solo_balls: Array[BallState] = SoloLayoutCatalog.build_ball_states(lid, table_bounds)
			if not preserve_ball_visuals or current_solo_ball_visuals.is_empty():
				var prev_sig: String = String(current_solo_ball_visuals.get("signature", ""))
				current_solo_ball_visuals = BallStyleCatalog.generate_solo_theme_for_progression(
					progression,
					solo_balls,
					table_bounds,
					SoloLayoutCatalog.is_symmetrical_setup(lid),
					prev_sig
				)
			var eq_skin: String = ProgressionManager.get_equipped_ball_skin(progression)
			var eq_skin_col: String = ProgressionManager.get_equipped_cosmetic_color(progression, ThemeCatalog.CAT_BALL, eq_skin)
			_applied_solo_skin_key = "%s:%s" % [eq_skin, eq_skin_col]
			var sr := SoloClearRules.new()
			sr.setup_layout(
				lid,
				SoloLayoutCatalog.get_layout_name(lid),
				maxi(1, solo_balls.size() - 1),
				SoloLayoutCatalog.is_clustered_rack(lid)
			)
			ruleset = sr
			is_ball_in_hand = false
			load_balls(solo_balls)
		GameMode.EIGHT_BALL:
			current_solo_layout_id = ""
			current_solo_ball_visuals = {}
			ruleset = EightBallRules.new()
			setup_eight_ball_rack()
		GameMode.NINE_BALL:
			current_solo_layout_id = ""
			current_solo_ball_visuals = {}
			ruleset = NineBallRules.new()
			setup_nine_ball_rack()

	var initial_obj_count: int = maxi(1, balls.size() - 1)
	var sb_active: bool = (_hud != null and _hud.upgrade_data != null and _hud.upgrade_data.sandbox_override_enabled)
	progression_session.begin_match(game_mode, vs_ai, initial_obj_count, progression, sb_active)
	match_lives_lost = 0
	match_break_run_valid = (game_mode == GameMode.EIGHT_BALL or game_mode == GameMode.NINE_BALL) and vs_ai
	_shot_pocket_radius = BilliardsPhysics.DEFAULT_POCKET_RADIUS
	if _hud != null and _hud.result_banner != null:
		_hud.result_banner.visible = false
	if _table_vfx != null:
		_table_vfx.clear_all()
	skills_state_changed.emit()
	rules_updated.emit(null)
	aim_at_closest_ball()
	queue_redraw()


func apply_equipped_cosmetics() -> void:
	var eq_theme: String = ProgressionManager.get_equipped_theme(progression)
	var eq_theme_col: String = ProgressionManager.get_equipped_cosmetic_color(progression, ThemeCatalog.CAT_THEME, eq_theme)
	var eq_cue: String = ProgressionManager.get_equipped_cue(progression)
	var eq_cue_col: String = ProgressionManager.get_equipped_cosmetic_color(progression, ThemeCatalog.CAT_CUE, eq_cue)
	var eq_fx: String = ProgressionManager.get_equipped_fx(progression)
	var eq_fx_col: String = ProgressionManager.get_equipped_cosmetic_color(progression, ThemeCatalog.CAT_FX, eq_fx)
	active_fx_id = eq_fx
	active_fx_color_id = eq_fx_col
	set_theme_and_cue(eq_theme, eq_cue, eq_theme_col, eq_cue_col)

	var eq_skin: String = ProgressionManager.get_equipped_ball_skin(progression)
	var eq_skin_col: String = ProgressionManager.get_equipped_cosmetic_color(progression, ThemeCatalog.CAT_BALL, eq_skin)
	var skin_key: String = "%s:%s" % [eq_skin, eq_skin_col]
	if game_mode == GameMode.SOLO_CLEAR and not balls.is_empty() and skin_key != _applied_solo_skin_key:
		_applied_solo_skin_key = skin_key
		var live_theme: Dictionary = BallStyleCatalog.generate_solo_theme_for_progression(
			progression,
			balls,
			table_bounds,
			SoloLayoutCatalog.is_symmetrical_setup(current_solo_layout_id),
			""
		)
		apply_solo_ball_visuals(live_theme)
	else:
		_applied_solo_skin_key = skin_key


func set_theme_and_cue(
	theme_id: String,
	cue_id: String,
	theme_color_id: String = "",
	cue_color_id: String = ""
) -> void:
	active_theme_id = theme_id if ThemeCatalog.is_valid_theme(theme_id) else ThemeCatalog.DEFAULT_THEME_ID
	active_theme_color_id = theme_color_id
	active_cue_id = cue_id if ThemeCatalog.is_valid_cue(cue_id) else ThemeCatalog.DEFAULT_CUE_ID
	active_cue_color_id = cue_color_id
	var th: Dictionary = ThemeCatalog.get_resolved_theme(active_theme_id, active_theme_color_id)
	if _cue_stick != null:
		_cue_stick.apply_cue_style(active_cue_id, active_cue_color_id)
	if _trajectory_ribbon != null:
		_trajectory_ribbon.apply_theme_colors(th["cue_line"], th["object_line"])
	queue_redraw()


func get_effective_pocket_radius() -> float:
	if is_simulating:
		return _shot_pocket_radius
	var grav_rank: int = progression_session.get_active_skill_rank("gravity_well") if progression_session != null else 0
	if grav_rank >= 1:
		return BilliardsPhysics.DEFAULT_POCKET_RADIUS * SkillCatalog.get_gravity_pocket_scale(grav_rank)
	return BilliardsPhysics.DEFAULT_POCKET_RADIUS


func activate_skill(skill_id: String) -> bool:
	if is_simulating or is_ai_turn() or progression_session == null:
		return false
	if ruleset != null and ruleset.turn_state == BaseRuleset.TurnState.MATCH_OVER:
		return false
	if not progression_session.activate_skill(skill_id):
		return false
	if skill_id == "second_wind":
		var sw_rank: int = progression_session.get_skill_rank("second_wind")
		var bonus: int = SkillCatalog.get_second_wind_bonus(sw_rank)
		if ruleset is SoloClearRules:
			var sr: SoloClearRules = ruleset as SoloClearRules
			sr.add_lives(bonus)
			skill_feedback_message.emit("SECOND WIND! +%d %s (%d LEFT)" % [
				bonus, "LIFE" if bonus == 1 else "LIVES", sr.lives_remaining
			])
	if sound_fx != null:
		sound_fx.play_skill_activate()
	if _is_stats_eligible():
		var unlocked_now: Array[Dictionary] = StatsManager.record_skill_activated(stats, progression, true)
		_handle_stats_updated(unlocked_now)
	skills_state_changed.emit()
	_auto_save_game()
	refresh_foresight()
	queue_redraw()
	return true


func _is_stats_eligible() -> bool:
	return (
		progression_session != null
		and not progression_session.is_2p_local
		and not progression_session.sandbox_tainted
	)


func _handle_stats_updated(newly_unlocked: Array[Dictionary]) -> void:
	if DisplayServer.get_name() != "headless":
		GameStateStore.save_stats(stats)
	if newly_unlocked.is_empty():
		return
	if DisplayServer.get_name() != "headless":
		GameStateStore.save_progression(progression)
	if sound_fx != null:
		sound_fx.play_upgrade_chime()
	skills_state_changed.emit()
	achievements_unlocked.emit(newly_unlocked)


func save_active_game(save_path: String = GameStateStore.SAVE_PATH) -> bool:
	var shots: int = _hud.get_shots_taken() if _hud != null else (ruleset.shot_count if ruleset != null else 0)
	return GameStateStore.save_game(self, shots, save_path)


func sync_progression_update(updated_prog: Dictionary, persist: bool = true) -> void:
	progression = ProgressionManager.sanitize_progression(updated_prog)
	apply_equipped_cosmetics()
	if progression_session != null:
		progression_session.sync_ranks_from_progression(progression)
	if persist and DisplayServer.get_name() != "headless":
		GameStateStore.save_progression(progression)
	skills_state_changed.emit()


func mark_sandbox_tainted() -> void:
	if progression_session == null or progression_session.sandbox_tainted:
		return
	progression_session.mark_sandbox_tainted()
	_auto_save_game()
	skills_state_changed.emit()


func fill_charge_for_sandbox() -> void:
	if progression_session == null:
		return
	progression_session.fill_charge_for_sandbox()
	_auto_save_game()
	skills_state_changed.emit()


func grant_credits_for_sandbox(amount: int = 1000) -> int:
	var grant: int = maxi(0, amount)
	if grant <= 0:
		return int(progression.get("credits", 0))
	progression["credits"] = int(progression.get("credits", 0)) + grant
	progression = ProgressionManager.sanitize_progression(progression)
	if progression_session != null:
		progression_session.mark_sandbox_tainted()
	if DisplayServer.get_name() != "headless":
		GameStateStore.save_progression(progression)
	if sound_fx != null:
		sound_fx.play_upgrade_chime()
	_auto_save_game()
	skills_state_changed.emit()
	return int(progression.get("credits", 0))


func restore_saved_game(data: Dictionary) -> bool:
	if data.is_empty() or not data.has("balls") or not data.has("game_mode"):
		return false
	var saved_balls: Variant = data.get("balls", [])
	if typeof(saved_balls) != TYPE_ARRAY or (saved_balls as Array).is_empty():
		return false

	var saved_mode: int = int(data.get("game_mode", -1))
	if saved_mode < GameMode.SOLO_CLEAR or saved_mode > GameMode.NINE_BALL:
		return false

	game_mode = saved_mode
	vs_ai = bool(data.get("vs_ai", true))
	current_solo_layout_id = String(data.get("solo_layout_id", ""))
	aim_angle = float(data.get("aim_angle", -PI * 0.5))
	is_ball_in_hand = bool(data.get("is_ball_in_hand", false))
	_bih_position_valid = true
	obstacles = []
	_ai_turn_timer = -1.0

	match game_mode:
		GameMode.SOLO_CLEAR:
			current_solo_ball_visuals = BallStyleCatalog.sanitize_theme(data.get("solo_ball_visuals", {}))
			ruleset = SoloClearRules.new()
		GameMode.EIGHT_BALL:
			current_solo_layout_id = ""
			current_solo_ball_visuals = {}
			ruleset = EightBallRules.new()
		GameMode.NINE_BALL:
			current_solo_layout_id = ""
			current_solo_ball_visuals = {}
			ruleset = NineBallRules.new()

	var rules_dict: Dictionary = data.get("ruleset", {}) as Dictionary
	if ruleset != null and not rules_dict.is_empty():
		ruleset.current_player = int(rules_dict.get("current_player", 0))
		ruleset.turn_state = int(rules_dict.get("turn_state", BaseRuleset.TurnState.PLAY))
		ruleset.winner = int(rules_dict.get("winner", -1))
		ruleset.shot_count = int(rules_dict.get("shot_count", 0))
		if ruleset is SoloClearRules:
			var sr: SoloClearRules = ruleset as SoloClearRules
			var saved_lid: String = String(rules_dict.get("layout_id", current_solo_layout_id))
			if not SoloLayoutCatalog.is_valid_layout(saved_lid):
				saved_lid = "eight_ball_rack"
			current_solo_layout_id = saved_lid
			sr.layout_id = saved_lid
			sr.layout_name = String(rules_dict.get("layout_name", SoloLayoutCatalog.get_layout_name(saved_lid)))
			sr.initial_ball_count = maxi(1, int(rules_dict.get("initial_ball_count", 15)))
			sr.is_clustered_rack = bool(rules_dict.get("is_clustered_rack", SoloLayoutCatalog.is_clustered_rack(saved_lid)))
			sr.balls_remaining = int(rules_dict.get("balls_remaining", sr.initial_ball_count))
			sr.lives_remaining = maxi(0, int(rules_dict.get("lives_remaining", SoloClearRules.get_starting_lives_for_ball_count(sr.initial_ball_count))))
		elif ruleset is EightBallRules:
			var er: EightBallRules = ruleset as EightBallRules
			var groups: Array = rules_dict.get("player_groups", [0, 0]) as Array
			if groups.size() >= 2:
				er.player_groups = [int(groups[0]), int(groups[1])]
			er.called_pocket_id = int(rules_dict.get("called_pocket_id", -1))
		elif ruleset is NineBallRules:
			var nr: NineBallRules = ruleset as NineBallRules
			var fouls: Array = rules_dict.get("consecutive_fouls", [0, 0]) as Array
			if fouls.size() >= 2:
				nr.consecutive_fouls = [int(fouls[0]), int(fouls[1])]
			nr.push_out_available = bool(rules_dict.get("push_out_available", false))
			nr.push_out_declared = bool(rules_dict.get("push_out_declared", false))
	elif ruleset is SoloClearRules:
		var sr_def: SoloClearRules = ruleset as SoloClearRules
		var fallback_lid: String = current_solo_layout_id if SoloLayoutCatalog.is_valid_layout(current_solo_layout_id) else "eight_ball_rack"
		current_solo_layout_id = fallback_lid
		sr_def.layout_id = fallback_lid
		sr_def.layout_name = SoloLayoutCatalog.get_layout_name(fallback_lid)

	var restored_balls: Array[BallState] = []
	for item in (saved_balls as Array):
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var bd: Dictionary = item as Dictionary
		var bs := BallState.new(int(bd.get("id", 0)), Vector2(float(bd.get("px", 0.0)), float(bd.get("py", 0.0))))
		bs.velocity = Vector2(float(bd.get("vx", 0.0)), float(bd.get("vy", 0.0)))
		bs.is_active = bool(bd.get("active", true))
		bs.is_pocketed = bool(bd.get("pocketed", false))
		bs.pocketed_in_id = int(bd.get("pocket_id", -1))
		restored_balls.append(bs)

	if restored_balls.is_empty():
		return false

	GameStateStore.pending_restored_shots = int(data.get("shots_taken", 0))
	match_lives_lost = maxi(0, int(data.get("solo_lives_lost", 0)))
	match_break_run_valid = bool(data.get("match_break_run_valid", false))
	var saved_session: Variant = data.get("progression_session", {})
	var session_dict: Dictionary = saved_session as Dictionary if typeof(saved_session) == TYPE_DICTIONARY else {}
	var initial_obj_count: int = maxi(1, restored_balls.size() - 1)
	if ruleset is SoloClearRules:
		initial_obj_count = (ruleset as SoloClearRules).initial_ball_count
	progression_session.from_dict(session_dict, game_mode, vs_ai, initial_obj_count, progression)
	_shot_pocket_radius = BilliardsPhysics.DEFAULT_POCKET_RADIUS
	load_balls(restored_balls)
	skills_state_changed.emit()
	rules_updated.emit(null)
	queue_redraw()
	if is_ai_turn():
		_ai_turn_timer = 0.65
	return true


func _auto_save_game() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var shots: int = _hud.get_shots_taken() if _hud != null else (ruleset.shot_count if ruleset != null else 0)
	GameStateStore.save_game(self, shots)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_auto_save_game()


func is_ai_turn() -> bool:
	if ruleset == null or ruleset.turn_state == BaseRuleset.TurnState.MATCH_OVER:
		return false
	if game_mode == GameMode.SOLO_CLEAR:
		return false
	return vs_ai and ruleset.current_player == BaseRuleset.PlayerId.PLAYER_2


func update_playfield_layout(playfield_rect: Rect2) -> void:
	if playfield_rect.size.x <= 40.0 or playfield_rect.size.y <= 40.0:
		return

	_playfield_rect = playfield_rect

	# Size table + wood rail frame proportionally in meters so recessed circular pockets always fit cleanly inside the rail
	var total_w_m: float = table_bounds.size.x + RAIL_FRAME_WIDTH_M * 2.0
	var total_h_m: float = table_bounds.size.y + RAIL_FRAME_WIDTH_M * 2.0
	var ppm_x: float = playfield_rect.size.x / total_w_m
	var ppm_y: float = playfield_rect.size.y / total_h_m
	pixels_per_meter = minf(ppm_x, ppm_y)
	rail_frame_width_px = RAIL_FRAME_WIDTH_M * pixels_per_meter
	table_center_px = playfield_rect.get_center()

	var felt_size_px: Vector2 = table_bounds.size * pixels_per_meter
	_felt_origin_px = table_center_px - felt_size_px * 0.5

	var radius_px: float = get_ball_radius_px()
	for id in _ball_nodes.keys():
		var node: Ball = _ball_nodes[id]
		if is_instance_valid(node):
			node.setup(id, radius_px, _get_ball_visual_spec(id))

	_sync_all_ball_nodes()
	refresh_foresight()
	queue_redraw()


func meters_to_local(pos_m: Vector2) -> Vector2:
	return _felt_origin_px + (pos_m - table_bounds.position) * pixels_per_meter


func local_to_meters(pos_px: Vector2) -> Vector2:
	return table_bounds.position + (pos_px - _felt_origin_px) / pixels_per_meter


func get_ball_radius_px() -> float:
	return BilliardsPhysics.BALL_RADIUS * pixels_per_meter


func get_table_outer_rect() -> Rect2:
	var felt_rect := Rect2(_felt_origin_px, table_bounds.size * pixels_per_meter)
	return felt_rect.grow(rail_frame_width_px)


func setup_eight_ball_rack() -> void:
	var new_balls: Array[BallState] = []
	var cx: float = table_bounds.size.x * 0.5
	# Cue ball behind head string (bottom quarter of portrait table)
	new_balls.append(BallState.new(0, Vector2(cx, table_bounds.size.y * 0.75)))

	# Standard 15-ball triangle at foot spot (top quarter)
	var apex := Vector2(cx, table_bounds.size.y * 0.25)
	var r: float = BilliardsPhysics.BALL_RADIUS
	var spacing_x: float = r * 2.0 + 0.0005
	var spacing_y: float = r * sqrt(3.0) + 0.0005
	# Standard 8-ball rack order (8-ball in center, solid & stripe in rear corners)
	var order: Array[int] = [1, 9, 2, 10, 8, 3, 11, 4, 12, 5, 13, 6, 14, 7, 15]
	var idx: int = 0
	for row in range(5):
		for col in range(row + 1):
			var ox: float = (float(col) - float(row) * 0.5) * spacing_x
			var oy: float = -float(row) * spacing_y
			new_balls.append(BallState.new(order[idx], apex + Vector2(ox, oy)))
			idx += 1

	load_balls(new_balls)
	if ruleset != null:
		ruleset.reset_match()
	is_ball_in_hand = false


func setup_nine_ball_rack() -> void:
	var new_balls: Array[BallState] = []
	var cx: float = table_bounds.size.x * 0.5
	new_balls.append(BallState.new(0, Vector2(cx, table_bounds.size.y * 0.75)))

	# Standard 9-ball diamond rack (1 at apex, 9 in center)
	var apex := Vector2(cx, table_bounds.size.y * 0.28)
	var r: float = BilliardsPhysics.BALL_RADIUS
	var sx: float = r * 2.0 + 0.0005
	var sy: float = r * sqrt(3.0) + 0.0005
	var diamond: Array = [
		[1, 0.0, 0.0],
		[2, -0.5, -1.0], [3, 0.5, -1.0],
		[4, -1.0, -2.0], [9, 0.0, -2.0], [5, 1.0, -2.0],
		[6, -0.5, -3.0], [7, 0.5, -3.0],
		[8, 0.0, -4.0],
	]
	for entry in diamond:
		new_balls.append(BallState.new(int(entry[0]), apex + Vector2(float(entry[1]) * sx, float(entry[2]) * sy)))

	load_balls(new_balls)
	if ruleset != null:
		ruleset.reset_match()
	is_ball_in_hand = false


func respot_ball(ball_id: int) -> void:
	for b in balls:
		if b.id == ball_id:
			b.is_pocketed = false
			b.pocketed_in_id = -1
			b.reset_motion()
			var spot := Vector2(table_bounds.size.x * 0.5, table_bounds.size.y * 0.25)
			if ball_id == 0:
				spot = Vector2(table_bounds.size.x * 0.5, table_bounds.size.y * 0.75)
			b.position = spot
			if _ball_nodes.has(ball_id):
				var node: Ball = _ball_nodes[ball_id]
				node.cancel_pocket_animation()
			break
	_sync_all_ball_nodes()


func load_balls(new_balls: Array[BallState]) -> void:
	balls = new_balls
	is_simulating = false
	_rebuild_ball_nodes()
	_sync_all_ball_nodes()
	refresh_foresight()


func apply_solo_ball_visuals(theme: Dictionary) -> void:
	if game_mode != GameMode.SOLO_CLEAR:
		return
	current_solo_ball_visuals = BallStyleCatalog.sanitize_theme(theme)
	var radius_px: float = get_ball_radius_px()
	for id in _ball_nodes.keys():
		var node: Ball = _ball_nodes[id]
		if is_instance_valid(node):
			node.setup(id, radius_px, _get_ball_visual_spec(id))
	queue_redraw()


func _get_ball_visual_spec(ball_id: int) -> Dictionary:
	if ball_id == 0 or game_mode != GameMode.SOLO_CLEAR or current_solo_ball_visuals.is_empty():
		return {}
	if bool(current_solo_ball_visuals.get("is_standard", true)):
		return {}
	var balls_map: Variant = current_solo_ball_visuals.get("balls", {})
	if typeof(balls_map) != TYPE_DICTIONARY:
		return {}
	var entry: Variant = (balls_map as Dictionary).get(str(ball_id), {})
	return entry as Dictionary if typeof(entry) == TYPE_DICTIONARY else {}


func _rebuild_ball_nodes() -> void:
	for child in _balls_container.get_children():
		child.queue_free()
	_ball_nodes.clear()

	var radius_px: float = get_ball_radius_px()
	for state in balls:
		var node: Ball = BALL_SCENE.instantiate()
		_balls_container.add_child(node)
		node.setup(state.id, radius_px, _get_ball_visual_spec(state.id))
		_ball_nodes[state.id] = node


func _sync_all_ball_nodes() -> void:
	for state in balls:
		if _ball_nodes.has(state.id):
			var node: Ball = _ball_nodes[state.id]
			node.sync_from_state(state, meters_to_local)


func set_aim_angle(angle_rad: float) -> void:
	aim_angle = angle_rad
	aim_changed.emit(aim_angle)
	refresh_foresight()


func aim_at_closest_ball() -> void:
	var cue: BallState = _get_cue_ball()
	if cue == null or cue.is_pocketed:
		return
	var best_dist_sq: float = INF
	var best_ball: BallState = null
	for b in balls:
		if b.id != 0 and b.is_active and not b.is_pocketed:
			var d_sq: float = cue.position.distance_squared_to(b.position)
			if d_sq < best_dist_sq:
				best_dist_sq = d_sq
				best_ball = b
	if best_ball != null and best_dist_sq > 0.000001:
		set_aim_angle((best_ball.position - cue.position).angle())


func adjust_aim_angle(delta_rad: float) -> void:
	set_aim_angle(aim_angle + delta_rad)


func set_spin_offset(offset: Vector2) -> void:
	spin_offset = offset
	refresh_foresight()


func set_preview_power(power_mps: float) -> void:
	preview_power_mps = maxf(0.5, power_mps)
	refresh_foresight()


func reset_preview_power() -> void:
	preview_power_mps = DEFAULT_PREVIEW_POWER_MPS
	refresh_foresight()


func set_cue_pull_ratio(ratio: float) -> void:
	if _cue_stick != null:
		_cue_stick.set_pull_ratio(ratio)


func _sync_cue_stick() -> void:
	if _cue_stick == null:
		return
	var cue: BallState = _get_cue_ball()
	var can_show: bool = (
		not is_simulating
		and cue != null
		and cue.is_active
		and not cue.is_pocketed
		and (ruleset == null or ruleset.turn_state != BaseRuleset.TurnState.MATCH_OVER)
	)
	var cue_px: Vector2 = meters_to_local(cue.position) if cue != null else Vector2.ZERO
	_cue_stick.set_aim_state(cue_px, aim_angle, get_ball_radius_px(), spin_offset, can_show)


func set_foresight_params(
	max_distance: float,
	max_bounces: int,
	show_object_path: bool = true,
	show_post_contact_cue: bool = false,
	object_length_m: float = 0.28,
	allow_object_bounces: bool = false
) -> void:
	foresight_max_distance = max_distance
	foresight_max_bounces = max_bounces
	foresight_show_object_path = show_object_path
	foresight_show_post_contact_cue = show_post_contact_cue
	foresight_object_length_m = object_length_m
	foresight_allow_object_bounces = allow_object_bounces
	refresh_foresight()


func refresh_foresight() -> void:
	if is_simulating or balls.is_empty():
		if _trajectory_ribbon != null:
			_trajectory_ribbon.clear_trajectory()
		_sync_cue_stick()
		return

	var strike_vec: Vector2 = Vector2.from_angle(aim_angle) * preview_power_mps
	var result: TrajectoryPredictor.TrajectoryResult = TrajectoryPredictor.generate_foresight(
		balls,
		strike_vec,
		spin_offset,
		foresight_max_distance,
		foresight_max_bounces,
		table_bounds,
		pockets,
		get_effective_pocket_radius(),
		cue_elevation_rad,
		TrajectoryPredictor.DEFAULT_MAX_SUBSTEPS,
		obstacles,
		foresight_show_post_contact_cue,
		foresight_object_length_m,
		foresight_allow_object_bounces
	)
	_trajectory_ribbon.update_trajectory(
		result,
		meters_to_local,
		get_ball_radius_px(),
		foresight_show_object_path
	)
	_sync_cue_stick()


func execute_strike(power_mps: float) -> void:
	if is_simulating or balls.is_empty():
		return

	var cue: BallState = _get_cue_ball()
	if cue == null or cue.is_pocketed:
		return

	var strike_vec: Vector2 = Vector2.from_angle(aim_angle) * power_mps
	BilliardsPhysics.apply_cue_strike(cue, strike_vec, spin_offset, cue_elevation_rad)

	_shot_shooter_id = ruleset.current_player if ruleset != null else BaseRuleset.PlayerId.PLAYER_1
	_shot_was_break = (ruleset != null and ruleset.turn_state == BaseRuleset.TurnState.BREAK)
	_shot_player_group_before = (ruleset as EightBallRules).get_player_group(_shot_shooter_id) if (ruleset is EightBallRules) else 0
	_shot_pocket_radius = get_effective_pocket_radius()
	if progression_session != null:
		progression_session.on_strike_started(_shot_shooter_id)
		skills_state_changed.emit()

	_shot_first_contact_id = -1
	_shot_rail_hit_after_contact = false
	_shot_pocketed_ids.clear()
	_shot_pocketed_map.clear()
	_shot_rail_ball_ids.clear()
	_shot_ball_cushion_impacts.clear()
	_shot_obj_hit_ball_ids.clear()
	_shot_cue_after_first_hit_ids.clear()
	_shot_lowest_ball_before = _find_lowest_active_ball_id()
	is_ball_in_hand = false
	_ai_turn_timer = -1.0
	is_simulating = true
	_trajectory_ribbon.clear_trajectory()
	queue_redraw()
	if _cue_stick != null:
		_cue_stick.play_strike_thrust(maxf(_cue_stick.pull_ratio, power_mps / 11.5))
	if _table_vfx != null:
		var strike_dir: Vector2 = Vector2.from_angle(aim_angle)
		var cue_px: Vector2 = meters_to_local(cue.position)
		var r_px: float = get_ball_radius_px()
		var contact_px: Vector2 = cue_px - strike_dir * (r_px * 0.92)
		var chalk_col: Color = (
			_cue_stick.get_chalk_color()
			if _cue_stick != null
			else ThemeCatalog.get_resolved_cue(active_cue_id, active_cue_color_id)["tip"]
		)
		_table_vfx.spawn_chalk_puff(contact_px, strike_dir, chalk_col, clampf(power_mps / 10.5, 0.15, 1.0))
		if active_fx_id != ThemeCatalog.DEFAULT_FX_ID:
			var fx_res: Dictionary = ThemeCatalog.get_resolved_fx(active_fx_id, active_fx_color_id)
			var vfx_type: String = String(fx_res.get("vfx_type", ""))
			if vfx_type != "":
				_table_vfx.charge_ball(
					0,
					cue_px,
					r_px,
					vfx_type,
					fx_res["primary"],
					fx_res["secondary"],
					clampf(0.75 + power_mps * 0.04, 0.80, 1.0)
				)
	if sound_fx != null:
		sound_fx.play_cue_strike(power_mps)
	shot_started.emit(strike_vec, spin_offset)


func _find_lowest_active_ball_id() -> int:
	var lowest: int = 999
	for b in balls:
		if b.id >= 1 and b.is_active and not b.is_pocketed and b.id < lowest:
			lowest = b.id
	return -1 if lowest == 999 else lowest


## Returns true if a flat main cushion rail (identified by its inward unit normal)
## borders `pocket_id`. Used to exclude rail-runners skimming along a rail into an
## adjacent pocket on that same rail from counting as true Bank Shots.
static func is_rail_adjacent_to_pocket(rail_normal: Vector2, pocket_id: int) -> bool:
	if rail_normal.x > 0.5: # Left rail -> Top-Left (0), Mid-Left (2), Bottom-Left (4)
		return pocket_id == 0 or pocket_id == 2 or pocket_id == 4
	if rail_normal.x < -0.5: # Right rail -> Top-Right (1), Mid-Right (3), Bottom-Right (5)
		return pocket_id == 1 or pocket_id == 3 or pocket_id == 5
	if rail_normal.y > 0.5: # Top rail -> Top-Left (0), Top-Right (1)
		return pocket_id == 0 or pocket_id == 1
	if rail_normal.y < -0.5: # Bottom rail -> Bottom-Left (4), Bottom-Right (5)
		return pocket_id == 4 or pocket_id == 5
	return false


## Filters pocketed object balls to genuine Bank Shots only:
## - Excludes all pocket-facing / jaw corner bounces (is_pocket_facing == true)
## - Excludes rail-runners that only brushed a cushion rail bordering the pocket they entered
## - Counts rebounds off any non-adjacent main cushion rail or bumper obstacle
func _compute_true_bank_ball_ids() -> Array[int]:
	var banked: Array[int] = []
	for bid in _shot_pocketed_ids:
		if bid == 0 or banked.has(bid):
			continue
		if not _shot_ball_cushion_impacts.has(bid):
			continue
		var pk_id: int = int(_shot_pocketed_map.get(bid, -1))
		var impacts: Array = _shot_ball_cushion_impacts[bid] as Array
		for imp in impacts:
			var imp_d: Dictionary = imp as Dictionary
			if bool(imp_d.get("is_obstacle", false)):
				banked.append(bid)
				break
			var n: Vector2 = imp_d.get("normal", Vector2.ZERO) as Vector2
			if pk_id < 0 or not is_rail_adjacent_to_pocket(n, pk_id):
				banked.append(bid)
				break
	return banked


## Classifies non-break pocketed object balls (excluding first_contact_id) into:
## - carom_ball_ids: struck directly by the cue ball AFTER contacting first_contact_id.
## - combo_ball_ids: driven by an object-to-object ball collision rather than directly by cue ball.
func _compute_combo_and_carom_ball_ids() -> Dictionary:
	var combos: Array[int] = []
	var caroms: Array[int] = []
	if _shot_was_break or _shot_first_contact_id <= 0:
		return {"combo_ball_ids": combos, "carom_ball_ids": caroms}
	for bid in _shot_pocketed_ids:
		if bid == 0 or bid == _shot_first_contact_id:
			continue
		if _shot_cue_after_first_hit_ids.has(bid):
			if not caroms.has(bid):
				caroms.append(bid)
		elif _shot_obj_hit_ball_ids.has(bid):
			if not combos.has(bid):
				combos.append(bid)
	return {"combo_ball_ids": combos, "carom_ball_ids": caroms}


func _is_modal_blocking_game() -> bool:
	return _hud != null and _hud.is_any_modal_open()


func _process(delta: float) -> void:
	if _is_modal_blocking_game():
		return
	var is_anim: bool = ThemeCatalog.is_theme_animated(active_theme_id)
	var has_trails: bool = _table_vfx != null and _table_vfx.has_active_trails()
	if is_anim or has_trails:
		_theme_anim_time += delta
		queue_redraw()


func _physics_process(delta: float) -> void:
	if _is_modal_blocking_game():
		return
	if not is_simulating:
		if _ai_turn_timer >= 0.0:
			_ai_turn_timer -= delta
			if _ai_turn_timer <= 0.0:
				_ai_turn_timer = -1.0
				_execute_ai_turn()
		return

	_step_events.ball_collisions.clear()
	_step_events.rail_collisions.clear()
	_step_events.pocketed_balls.clear()

	BilliardsPhysics.step_simulation(
		balls,
		table_bounds,
		pockets,
		_shot_pocket_radius,
		_step_events,
		obstacles
	)

	var active_theme: Dictionary = ThemeCatalog.get_resolved_theme(active_theme_id, active_theme_color_id)
	var r_px: float = get_ball_radius_px()
	for col in _step_events.ball_collisions:
		var a: int = col["a"]
		var b: int = col["b"]
		if a == 0 or b == 0:
			var other: int = b if a == 0 else a
			if _shot_first_contact_id == -1:
				_shot_first_contact_id = other
			elif other != _shot_first_contact_id:
				_shot_cue_after_first_hit_ids[other] = true
		elif a >= 1 and b >= 1:
			_shot_obj_hit_ball_ids[a] = true
			_shot_obj_hit_ball_ids[b] = true
		if _table_vfx != null:
			var col_px: Vector2 = meters_to_local(col["pos"])
			_table_vfx.spawn_impact_sparks(col_px, float(col["speed"]), active_theme["accent"])
			_table_vfx.transfer_ball_fx(a, b, col_px, r_px, float(col["speed"]))
		if sound_fx != null:
			sound_fx.play_ball_collision(col["speed"])
		ball_hit.emit(a, b, col["speed"])

	for rail in _step_events.rail_collisions:
		var rbid: int = rail["ball"]
		var is_facing: bool = bool(rail.get("is_pocket_facing", false))
		var is_obs: bool = bool(rail.get("is_obstacle", false))
		if _shot_first_contact_id != -1:
			_shot_rail_hit_after_contact = true
		if rbid != 0:
			if not _shot_rail_ball_ids.has(rbid):
				_shot_rail_ball_ids.append(rbid)
			if not is_facing:
				if not _shot_ball_cushion_impacts.has(rbid):
					_shot_ball_cushion_impacts[rbid] = []
				(_shot_ball_cushion_impacts[rbid] as Array).append({
					"normal": rail.get("normal", Vector2.ZERO),
					"is_obstacle": is_obs,
				})
		if sound_fx != null:
			sound_fx.play_rail_impact(rail["speed"], is_facing, is_obs)
		rail_hit.emit(rbid, rail["speed"])

	for pock in _step_events.pocketed_balls:
		var bid: int = pock["ball"]
		var pkid: int = pock["pocket_id"]
		var entry_vel: Vector2 = pock.get("velocity", Vector2.ZERO)
		_shot_pocketed_ids.append(bid)
		_shot_pocketed_map[bid] = pkid
		if pkid >= 0 and pkid < pockets.size():
			var pk_px: Vector2 = meters_to_local(_get_visual_pocket_center_m(pkid))
			var pk_r_px: float = POCKET_WELL_RADIUS_M * pixels_per_meter
			if _ball_nodes.has(bid):
				var p_node: Ball = _ball_nodes[bid]
				p_node.play_pocket_animation(p_node.position, pk_px, entry_vel, pk_r_px, table_center_px)
			if _table_vfx != null:
				var pulse_col: Color = Color(1.0, 0.32, 0.30) if bid == 0 else _get_ball_pulse_color(bid, active_theme["accent"])
				_table_vfx.spawn_pocket_pulse(pk_px, pk_r_px, pulse_col)
		if sound_fx != null:
			sound_fx.play_pocket_drop()
		ball_pocketed.emit(bid, pkid)

	_sync_all_ball_nodes()

	if _table_vfx != null:
		var record_trails: bool = ThemeCatalog.does_theme_have_trails(active_theme_id)
		var trail_style: String = String(active_theme.get("anim_type", ""))
		var trail_primary: Color = active_theme["accent"]
		var trail_secondary: Color = active_theme.get("trail_secondary", trail_primary)
		for b_state in balls:
			var b_px: Vector2 = meters_to_local(b_state.position)
			var spd: float = b_state.velocity.length()
			_table_vfx.update_charged_ball(
				b_state.id,
				b_px,
				spd,
				b_state.velocity,
				r_px,
				b_state.is_pocketed or not b_state.is_active
			)
			if record_trails and b_state.is_active and not b_state.is_pocketed:
				_table_vfx.record_ball_trail(
					b_state.id,
					b_px,
					spd,
					trail_primary,
					trail_secondary,
					trail_style,
					r_px
				)

	if BilliardsPhysics.are_all_balls_asleep(balls):
		is_simulating = false
		if _table_vfx != null:
			_table_vfx.begin_settle_ball_fx()
		var cc: Dictionary = _compute_combo_and_carom_ball_ids()
		var summary := {
			"first_contact_id": _shot_first_contact_id,
			"rail_after_contact": _shot_rail_hit_after_contact,
			"pocketed_ids": _shot_pocketed_ids.duplicate(),
			"pocketed_pockets": _shot_pocketed_map.duplicate(),
			"rail_contact_ball_ids": _shot_rail_ball_ids.duplicate(),
			"bank_shot_ball_ids": _compute_true_bank_ball_ids(),
			"combo_ball_ids": cc["combo_ball_ids"],
			"carom_ball_ids": cc["carom_ball_ids"],
			"lowest_ball_before_shot": _shot_lowest_ball_before,
			"cue_scratched": _shot_pocketed_ids.has(0),
		}
		if ruleset != null:
			var shield_rank: int = (
				progression_session.get_shot_skill_rank("scratch_shield")
				if (progression_session != null and _shot_shooter_id == BaseRuleset.PlayerId.PLAYER_1)
				else 0
			)
			var shield_triggered: bool = (shield_rank >= 1 and bool(summary["cue_scratched"]))
			var eval_summary: Dictionary = summary
			if shield_triggered:
				respot_ball(0)
				eval_summary = summary.duplicate()
				eval_summary["cue_scratched"] = false
				var filtered_pockets: Array[int] = []
				for pid_item in (summary["pocketed_ids"] as Array):
					if int(pid_item) != 0:
						filtered_pockets.append(int(pid_item))
				eval_summary["pocketed_ids"] = filtered_pockets

			var lives_before: int = (ruleset as SoloClearRules).lives_remaining if (ruleset is SoloClearRules) else 0
			var outcome: BaseRuleset.ShotOutcome = ruleset.evaluate_shot(eval_summary, balls)
			if ruleset is SoloClearRules:
				var lives_after: int = (ruleset as SoloClearRules).lives_remaining
				if lives_after < lives_before:
					match_lives_lost += (lives_before - lives_after)
			if shield_triggered:
				var is_vs_opponent: bool = (ruleset is EightBallRules or ruleset is NineBallRules)
				if shield_rank == 1 and is_vs_opponent and not outcome.match_over and outcome.turn_continues:
					var opp_id: int = ruleset.get_opponent(_shot_shooter_id)
					ruleset.current_player = opp_id
					ruleset.turn_state = BaseRuleset.TurnState.PLAY
					outcome.next_player = opp_id
					outcome.next_state = BaseRuleset.TurnState.PLAY
					outcome.turn_continues = false
				outcome.message = "SHIELDED! %s" % outcome.message

			# Track Break & Run validity in 8-Ball / 9-Ball vs AI
			if game_mode == GameMode.EIGHT_BALL or game_mode == GameMode.NINE_BALL:
				if _shot_shooter_id != BaseRuleset.PlayerId.PLAYER_1:
					match_break_run_valid = false
				elif outcome.is_foul or (bool(summary["cue_scratched"]) and not shield_triggered):
					match_break_run_valid = false
				elif not outcome.match_over and outcome.next_player != BaseRuleset.PlayerId.PLAYER_1:
					match_break_run_valid = false

			for r_id in outcome.respot_ball_ids:
				respot_ball(r_id)
			if (summary["cue_scratched"] and not shield_triggered) or outcome.next_state == BaseRuleset.TurnState.BALL_IN_HAND:
				respot_ball(0)
				is_ball_in_hand = (outcome.next_state == BaseRuleset.TurnState.BALL_IN_HAND) and not is_ai_turn()
				_bih_position_valid = true

			var shield_keeps_streak: bool = shield_triggered and shield_rank >= 3
			if progression_session != null:
				progression_session.record_shot(
					_shot_shooter_id,
					_shot_was_break,
					_shot_player_group_before,
					summary,
					outcome,
					shield_keeps_streak
				)

			var newly_unlocked: Array[Dictionary] = []
			if _is_stats_eligible():
				var cur_streak: int = progression_session.streak if progression_session != null else 0
				newly_unlocked.append_array(StatsManager.record_shot(
					stats,
					progression,
					true,
					game_mode,
					_shot_shooter_id,
					_shot_was_break,
					_shot_player_group_before,
					summary,
					outcome,
					cur_streak,
					shield_triggered
				))

			_emit_shot_vfx_callouts(summary, outcome)

			_shot_pocket_radius = BilliardsPhysics.DEFAULT_POCKET_RADIUS
			if outcome.match_over:
				if outcome.winner == BaseRuleset.PlayerId.PLAYER_1 and sound_fx != null:
					sound_fx.play_win_chime()
				var shots_for_bonus: int = _hud.get_shots_taken() if _hud != null else ruleset.shot_count
				if _is_stats_eligible():
					var init_balls: int = progression_session.initial_ball_count if progression_session != null else maxi(1, balls.size() - 1)
					var won_match: bool = outcome.winner == BaseRuleset.PlayerId.PLAYER_1
					newly_unlocked.append_array(StatsManager.record_match_finished(
						stats,
						progression,
						true,
						game_mode,
						won_match,
						shots_for_bonus,
						init_balls,
						match_lives_lost,
						won_match and match_break_run_valid
					))
				if progression_session != null:
					var receipt: Dictionary = progression_session.finalize_match(shots_for_bonus, outcome, progression)
					if DisplayServer.get_name() != "headless":
						GameStateStore.save_progression(progression)
					match_rewards_finalized.emit(receipt)
			if _is_stats_eligible():
				_handle_stats_updated(newly_unlocked)
			rules_updated.emit(outcome)
		elif summary["cue_scratched"]:
			respot_ball(0)
			_shot_pocket_radius = BilliardsPhysics.DEFAULT_POCKET_RADIUS
		else:
			_shot_pocket_radius = BilliardsPhysics.DEFAULT_POCKET_RADIUS
		skills_state_changed.emit()
		shot_completed.emit(summary)
		_auto_save_game()
		preview_power_mps = DEFAULT_PREVIEW_POWER_MPS
		refresh_foresight()
		queue_redraw()
		if is_ai_turn():
			_ai_turn_timer = 0.65


func _execute_ai_turn() -> void:
	if is_simulating or not is_ai_turn() or ruleset == null:
		return
	var legal_ids: Array[int] = ruleset.get_legal_target_ids(balls)
	if legal_ids.is_empty():
		return
	var plan: BilliardAI.AIShotPlan = BilliardAI.compute_shot(
		balls,
		legal_ids,
		table_bounds,
		pockets,
		ai_difficulty
	)
	aim_angle = plan.aim_angle
	spin_offset = plan.spin_offset
	execute_strike(plan.power_mps)


func _unhandled_input(event: InputEvent) -> void:
	if is_simulating or is_ai_turn() or _is_modal_blocking_game():
		return

	# Hybrid aiming: quick tap jumps reticle to tapped spot; hold or drag uses relative drag model.
	if event is InputEventScreenTouch:
		if event.pressed:
			_begin_table_drag(event.position)
		else:
			_end_table_drag(event.position)
	elif event is InputEventScreenDrag and _is_dragging_aim:
		_update_table_drag(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_begin_table_drag(event.position)
		else:
			_end_table_drag(event.position)
	elif event is InputEventMouseMotion and _is_dragging_aim:
		_update_table_drag(event.position)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_SPACE:
		execute_strike(preview_power_mps)


func _begin_table_drag(screen_pos: Vector2) -> void:
	# Never allow touches in the header/footer bands or while a modal overlay is open to affect aiming
	if _playfield_rect.size.y > 0.0 and (screen_pos.y < _playfield_rect.position.y or screen_pos.y > _playfield_rect.end.y):
		return
	if _is_modal_blocking_game():
		return

	_is_dragging_aim = true
	_is_dragging_cue_ball = false
	_drag_start_pos = screen_pos
	_drag_last_pos = screen_pos
	_drag_start_ms = Time.get_ticks_msec()
	_drag_has_moved = false
	_aim_haptic_accum_deg = 0.0
	if is_ball_in_hand:
		var cue: BallState = _get_cue_ball()
		if cue != null and not cue.is_pocketed:
			var cue_px: Vector2 = meters_to_local(cue.position)
			var grab_r_px: float = maxf(get_ball_radius_px() * 2.4, 48.0)
			if screen_pos.distance_squared_to(cue_px) <= grab_r_px * grab_r_px:
				_is_dragging_cue_ball = true
				_bih_grab_offset_m = cue.position - local_to_meters(screen_pos)


func _end_table_drag(screen_pos: Vector2) -> void:
	if not _is_dragging_aim:
		return
	var was_dragging_ball: bool = _is_dragging_cue_ball
	_is_dragging_aim = false
	_is_dragging_cue_ball = false

	# Quick tap (short press without drag, and not grabbing cue ball) snaps aim reticle directly
	var held_ms: int = Time.get_ticks_msec() - _drag_start_ms
	if not was_dragging_ball and not _drag_has_moved and held_ms < TAP_MAX_DURATION_MS:
		var cue: BallState = _get_cue_ball()
		if cue != null and not cue.is_pocketed:
			var cue_px: Vector2 = meters_to_local(cue.position)
			var to_tap: Vector2 = screen_pos - cue_px
			if to_tap.length_squared() > 16.0:
				set_aim_angle(to_tap.angle())


func _update_table_drag(screen_pos: Vector2) -> void:
	if not _is_dragging_aim:
		return
	var cue: BallState = _get_cue_ball()
	if cue == null or cue.is_pocketed:
		return

	if not _drag_has_moved and screen_pos.distance_squared_to(_drag_start_pos) >= TAP_MAX_MOVE_PX * TAP_MAX_MOVE_PX:
		_drag_has_moved = true

	# Only reposition the cue ball when the player placed their finger directly on it
	if is_ball_in_hand and _is_dragging_cue_ball:
		var target_m: Vector2 = local_to_meters(screen_pos) + _bih_grab_offset_m
		var valid: bool = ruleset.is_ball_in_hand_position_valid(target_m, balls, table_bounds)
		_bih_position_valid = valid
		if valid:
			cue.position = target_m
			_sync_all_ball_nodes()
			refresh_foresight()
		elif DisplayServer.get_name() != "headless":
			Input.vibrate_handheld(15)
		_drag_last_pos = screen_pos
		queue_redraw()
		return

	var delta_px: Vector2 = screen_pos - _drag_last_pos
	if delta_px == Vector2.ZERO:
		return

	var cue_px: Vector2 = meters_to_local(cue.position)
	var prev_vec: Vector2 = _drag_last_pos - cue_px
	var curr_vec: Vector2 = screen_pos - cue_px
	var delta_angle: float

	# Smooth damped relative angular sweep around the cue ball for accurate, weighted aiming;
	# falls back to smooth linear drag very close to the cue ball.
	var dist_sq: float = curr_vec.length_squared()
	if prev_vec.length_squared() >= 2304.0 and dist_sq >= 2304.0:
		var raw_delta: float = angle_difference(prev_vec.angle(), curr_vec.angle())
		var dist_norm: float = clampf(sqrt(dist_sq) / 520.0, 0.70, 1.05)
		delta_angle = clampf(raw_delta * dist_norm * AIM_DRAG_DAMPING, -0.06, 0.06)
	else:
		delta_angle = clampf(delta_px.x * 0.0012, -0.04, 0.04)

	_drag_last_pos = screen_pos

	if absf(delta_angle) > 1e-6:
		set_aim_angle(aim_angle + delta_angle)


func _get_cue_ball() -> BallState:
	for b in balls:
		if b.id == 0:
			return b
	return balls[0] if not balls.is_empty() else null


func _draw() -> void:
	# Deep warm-slate backdrop covering expanded portrait aspect ratios
	draw_rect(Rect2(Vector2(-600.0, -600.0), Vector2(2280.0, 3120.0)), Color(0.05, 0.06, 0.08), true)

	var felt_rect := Rect2(_felt_origin_px, table_bounds.size * pixels_per_meter)
	var cushion_depth_px: float = BilliardsPhysics.POCKET_FACING_DEPTH * pixels_per_meter
	var cushion_rect := felt_rect.grow(cushion_depth_px)
	var outer_rect := felt_rect.grow(rail_frame_width_px)
	var outer_corner_r: float = rail_frame_width_px * 0.68
	var th: Dictionary = ThemeCatalog.get_resolved_theme(active_theme_id, active_theme_color_id)
	var anim_type: String = String(th.get("anim_type", ""))

	# 0. Full-viewport themed studio / deep-space backdrop behind the table
	var vp_rect: Rect2 = get_viewport_rect()
	if vp_rect.size.x > 0.0 and vp_rect.size.y > 0.0:
		draw_rect(vp_rect, th["backdrop"], true)
		if bool(th["starfield"]):
			_draw_theme_starfield(vp_rect, outer_rect, th["star_color"], anim_type == "aurora_drift")

	var fx0: float = felt_rect.position.x
	var fx1: float = felt_rect.end.x
	var fy0: float = felt_rect.position.y
	var fy1: float = felt_rect.end.y
	var fym: float = (fy0 + fy1) * 0.5

	var s_jaw_px: float = BilliardsPhysics.SIDE_JAW_OFFSET * pixels_per_meter
	var c_jaw_px: float = BilliardsPhysics.CORNER_JAW_OFFSET * pixels_per_meter

	# 1. Outer table drop shadow & rounded wood / cosmic rail frame
	_draw_rounded_rect(outer_rect.grow(6.0), outer_corner_r + 4.0, Color(0.0, 0.0, 0.0, 0.45))
	_draw_rounded_rect(outer_rect, outer_corner_r, th["rail_outer"])
	_draw_rounded_rect(outer_rect.grow(-4.0), maxf(4.0, outer_corner_r - 4.0), th["rail_mid"])
	_draw_rounded_rect(outer_rect.grow(-9.0), maxf(4.0, outer_corner_r - 9.0), th["rail_inner"])
	var rail_accent: Color = th["rail_accent_line"]
	if rail_accent.a > 0.01:
		_draw_rounded_rect_outline(outer_rect.grow(-3.0), maxf(4.0, outer_corner_r - 3.0), rail_accent, 2.0)

	# 2. Flush corner castings & side pocket plates (following outer_rect silhouette cleanly)
	var chrome_light: Color = th["casting_light"]
	var chrome_dark: Color = th["casting_dark"]
	var corner_arm: float = rail_frame_width_px + c_jaw_px * 0.62
	_draw_corner_casting(outer_rect, outer_corner_r, 0, corner_arm, chrome_dark, chrome_light)
	_draw_corner_casting(outer_rect, outer_corner_r, 1, corner_arm, chrome_dark, chrome_light)
	_draw_corner_casting(outer_rect, outer_corner_r, 2, corner_arm, chrome_dark, chrome_light)
	_draw_corner_casting(outer_rect, outer_corner_r, 3, corner_arm, chrome_dark, chrome_light)

	# Side-pocket metal plates flush inside left & right rails
	var side_plate_h: float = s_jaw_px * 2.15
	var side_plate_w: float = rail_frame_width_px - cushion_depth_px - 4.0
	var left_plate := Rect2(Vector2(outer_rect.position.x + 2.0, fym - side_plate_h * 0.5), Vector2(side_plate_w + 6.0, side_plate_h))
	var right_plate := Rect2(Vector2(outer_rect.end.x - side_plate_w - 8.0, fym - side_plate_h * 0.5), Vector2(side_plate_w + 6.0, side_plate_h))
	_draw_rounded_rect(left_plate, 6.0, chrome_dark)
	_draw_rounded_rect(left_plate.grow(-2.5), 4.0, chrome_light)
	_draw_rounded_rect(right_plate, 6.0, chrome_dark)
	_draw_rounded_rect(right_plate.grow(-2.5), 4.0, chrome_light)

	# 3. Themed tournament felt bed + cached neutral worsted cloth grain + subtle overhead lamp lighting
	var felt_color: Color = th["felt"]
	draw_rect(cushion_rect, felt_color, true)
	draw_texture_rect(_get_felt_grain_texture(), cushion_rect, true)
	draw_texture_rect_region(
		_get_lamp_vignette_texture(),
		cushion_rect,
		Rect2(1.0, 1.0, float(_LAMP_VIGNETTE_W - 2), float(_LAMP_VIGNETTE_H - 2))
	)
	if anim_type != "":
		_draw_animated_felt_overlay(felt_rect, th, anim_type)
	if _table_vfx != null and _table_vfx.has_active_trails():
		_table_vfx.draw_trails_on(self)

	# 4. Uniform pure-circle recessed pocket wells meeting cushion backs (back_a/back_b) seamlessly,
	#    with a curved leather liner wrapping the back arc inside the rail frame.
	var leather_rim := Color(0.11, 0.11, 0.12)
	var well_black := Color(0.02, 0.025, 0.03)
	var facings: PackedVector2Array = BilliardsPhysics.get_pocket_facings(table_bounds)
	var felt_mid_px: Vector2 = felt_rect.get_center()
	for i in range(pockets.size()):
		var back_a: Vector2 = meters_to_local(facings[i * 4 + 1])
		var back_b: Vector2 = meters_to_local(facings[i * 4 + 3])
		var c_px: Vector2 = meters_to_local(_get_visual_pocket_center_m(i))
		var is_side: bool = (i == 2 or i == 3)
		var outward_dir: Vector2 = (Vector2(-1.0, 0.0) if i == 2 else Vector2(1.0, 0.0)) if is_side else (c_px - felt_mid_px).normalized()
		var r_exact: float = c_px.distance_to(back_a)

		# Curved leather liner along the back arc inside the wood/chrome frame
		var mid_ang: float = outward_dir.angle()
		var da: float = wrapf((back_a - c_px).angle() - mid_ang, -PI, PI)
		var db: float = wrapf((back_b - c_px).angle() - mid_ang, -PI, PI)
		var rim_pts := PackedVector2Array()
		var back_segs: int = 28
		for s in range(back_segs + 1):
			var t: float = float(s) / float(back_segs)
			var ang: float = mid_ang + lerpf(da, db, t)
			rim_pts.append(c_px + Vector2(cos(ang), sin(ang)) * (r_exact + 4.5))
		draw_colored_polygon(rim_pts, leather_rim)

		# Clean, pure circular pocket hole
		draw_circle(c_px, r_exact, well_black)

	# 5. Six straight-edged cushion rail segments built directly from BilliardsPhysics.get_pocket_facings()
	#    so the visible straight pocket side walls match the physical collision walls 1:1.
	var cushion_top: Color = th["cushion_top"]
	var cushion_shadow: Color = th["cushion_shadow"]
	var cushion_highlight: Color = th["cushion_highlight"]

	# Facing index pairs from BilliardsPhysics.get_pocket_facings():
	# 0: TL_top (nose=0, back=1)    1: TL_left (nose=2, back=3)
	# 2: TR_top (nose=4, back=5)    3: TR_right (nose=6, back=7)
	# 4: ML_top (nose=8, back=9)    5: ML_bot (nose=10, back=11)
	# 6: MR_top (nose=12, back=13)  7: MR_bot (nose=14, back=15)
	# 8: BL_bot (nose=16, back=17)  9: BL_left (nose=18, back=19)
	# 10: BR_bot (nose=20, back=21) 11: BR_right (nose=22, back=23)
	var rail_quads: Array = [
		# Ordered consistently as [back_a, back_b, nose_b, nose_a]
		# Top rail
		[facings[1], facings[5], facings[4], facings[0]],
		# Bottom rail
		[facings[17], facings[21], facings[20], facings[16]],
		# Top-Left rail
		[facings[3], facings[9], facings[8], facings[2]],
		# Bottom-Left rail
		[facings[11], facings[19], facings[18], facings[10]],
		# Top-Right rail
		[facings[7], facings[13], facings[12], facings[6]],
		# Bottom-Right rail
		[facings[15], facings[23], facings[22], facings[14]],
	]

	var felt_mid: Vector2 = felt_rect.get_center()
	var rail_under_shadow: Color = th["rail_under_shadow"]
	for quad in rail_quads:
		var poly := PackedVector2Array([
			meters_to_local(quad[0]),
			meters_to_local(quad[1]),
			meters_to_local(quad[2]),
			meters_to_local(quad[3]),
		])
		# Slight shadow under the inside (felt-facing) edge of the rail on all sides
		var nose_dir: Vector2 = (poly[2] - poly[3]).normalized()
		var inward_n := Vector2(-nose_dir.y, nose_dir.x)
		if inward_n.dot(felt_mid - poly[3]) < 0.0:
			inward_n = -inward_n
		draw_line(poly[3] + inward_n * 3.5, poly[2] + inward_n * 3.5, rail_under_shadow, 7.0, true)

		draw_colored_polygon(poly, cushion_top)
		# Crisp felt-facing & angled pocket-facing edge highlight
		draw_polyline(PackedVector2Array([poly[0], poly[3], poly[2], poly[1]]), cushion_highlight, 2.0, true)
		draw_line(poly[0], poly[1], cushion_shadow, 2.5, true)

	# 6. Rail sight diamonds inlaid along the rails
	var rail_mid_offset: float = (cushion_depth_px + rail_frame_width_px) * 0.5
	var diamond_col: Color = th["diamond"]
	if anim_type == "pulse_circuit" or anim_type == "aurora_drift":
		var dp: float = 0.72 + 0.28 * sin(_theme_anim_time * 3.0)
		diamond_col = Color(diamond_col.r, diamond_col.g, diamond_col.b, clampf(diamond_col.a * dp, 0.4, 1.0))
	for frac in [0.25, 0.5, 0.75]:
		var dx: float = lerpf(fx0, fx1, frac)
		draw_circle(Vector2(dx, fy0 - rail_mid_offset), 3.2, diamond_col)
		draw_circle(Vector2(dx, fy1 + rail_mid_offset), 3.2, diamond_col)
	for frac in [0.125, 0.25, 0.375, 0.625, 0.75, 0.875]:
		var dy: float = lerpf(fy0, fy1, frac)
		draw_circle(Vector2(fx0 - rail_mid_offset, dy), 3.2, diamond_col)
		draw_circle(Vector2(fx1 + rail_mid_offset, dy), 3.2, diamond_col)

	if anim_type != "":
		_draw_animated_rail_overlay(outer_rect, felt_rect, rail_mid_offset, th, anim_type)

	# 7. Head string (baulk line) & foot/head spots
	var head_y: float = _felt_origin_px.y + felt_rect.size.y * 0.75
	draw_line(
		Vector2(felt_rect.position.x + 8.0, head_y),
		Vector2(felt_rect.end.x - 8.0, head_y),
		th["marking_line"],
		2.0
	)
	var foot_spot := meters_to_local(Vector2(table_bounds.size.x * 0.5, table_bounds.size.y * 0.25))
	var head_spot := meters_to_local(Vector2(table_bounds.size.x * 0.5, table_bounds.size.y * 0.75))
	draw_circle(foot_spot, 4.5, th["marking_spot"])
	draw_circle(head_spot, 4.5, th["marking_spot"])

	# 8. Custom Obstacle Blocks (if any)
	for rect_m in obstacles:
		var tl: Vector2 = meters_to_local(rect_m.position)
		var br: Vector2 = meters_to_local(rect_m.end)
		var r_px := Rect2(tl, br - tl)
		_draw_rounded_rect(r_px, 8.0, Color(0.14, 0.17, 0.22, 0.96))
		draw_rect(r_px, Color(0.98, 0.72, 0.22, 0.92), false, 3.0)

	# 8b. Active 1-Shot Skill Overlays (Gravity Well pocket rings, Scratch Shield & Midas cue halos)
	if progression_session != null:
		var grav_on: bool = (
			progression_session.has_shot_skill("gravity_well") if is_simulating else progression_session.is_skill_active("gravity_well")
		)
		if grav_on:
			var grav_r_px: float = get_effective_pocket_radius() * pixels_per_meter
			var grav_col: Color = SkillCatalog.get_accent_color("gravity_well")
			for pk_m in pockets:
				var pk_px: Vector2 = meters_to_local(pk_m)
				draw_circle(pk_px, grav_r_px, Color(grav_col.r, grav_col.g, grav_col.b, 0.14))
				draw_arc(pk_px, grav_r_px, 0.0, TAU, 36, Color(grav_col.r, grav_col.g, grav_col.b, 0.85), 3.0, true)

		var shield_on: bool = (
			progression_session.has_shot_skill("scratch_shield") if is_simulating else progression_session.is_skill_active("scratch_shield")
		)
		var midas_on: bool = (
			progression_session.has_shot_skill("midas_shot") if is_simulating else progression_session.is_skill_active("midas_shot")
		)
		if shield_on or midas_on:
			var cue_s: BallState = _get_cue_ball()
			if cue_s != null and not cue_s.is_pocketed:
				var cue_s_px: Vector2 = meters_to_local(cue_s.position)
				var base_r_px: float = get_ball_radius_px()
				if shield_on:
					var sh_col: Color = SkillCatalog.get_accent_color("scratch_shield")
					draw_arc(cue_s_px, base_r_px + 7.0, 0.0, TAU, 36, Color(sh_col.r, sh_col.g, sh_col.b, 0.90), 3.2, true)
				if midas_on:
					var md_col: Color = SkillCatalog.get_accent_color("midas_shot")
					var halo_r: float = base_r_px + (13.0 if shield_on else 7.0)
					draw_arc(cue_s_px, halo_r, 0.0, TAU, 36, Color(md_col.r, md_col.g, md_col.b, 0.92), 3.2, true)

	# 9. Ball-in-Hand corner triangles around cue ball (4 corners of a box, tips pointing inward)
	if is_ball_in_hand and not is_simulating:
		var cue: BallState = _get_cue_ball()
		if cue != null and not cue.is_pocketed:
			var cue_px: Vector2 = meters_to_local(cue.position)
			var r_px: float = get_ball_radius_px()
			var tri_col := Color(0.22, 0.92, 0.52, 0.92) if _bih_position_valid else Color(0.96, 0.22, 0.22, 0.95)
			var tip_dist: float = r_px + 3.0
			var base_dist: float = r_px + 18.0
			var half_w: float = maxf(6.5, r_px * 0.28)
			for corner_dir in [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(1.0, 1.0), Vector2(-1.0, 1.0)]:
				var dir_n: Vector2 = (corner_dir as Vector2).normalized()
				var perp := Vector2(-dir_n.y, dir_n.x)
				var tip: Vector2 = cue_px + dir_n * tip_dist
				var base_center: Vector2 = cue_px + dir_n * base_dist
				var pts := PackedVector2Array([
					tip,
					base_center + perp * half_w,
					base_center - perp * half_w,
				])
				draw_colored_polygon(pts, tri_col)


func _get_visual_pocket_center_m(pocket_idx: int) -> Vector2:
	var x0: float = table_bounds.position.x
	var x1: float = table_bounds.end.x
	var y0: float = table_bounds.position.y
	var y1: float = table_bounds.end.y
	var ym: float = (y0 + y1) * 0.5
	match pocket_idx:
		0:
			return Vector2(x0 - CORNER_WELL_RECESS_M, y0 - CORNER_WELL_RECESS_M)
		1:
			return Vector2(x1 + CORNER_WELL_RECESS_M, y0 - CORNER_WELL_RECESS_M)
		2:
			return Vector2(x0 - SIDE_WELL_RECESS_M, ym)
		3:
			return Vector2(x1 + SIDE_WELL_RECESS_M, ym)
		4:
			return Vector2(x0 - CORNER_WELL_RECESS_M, y1 + CORNER_WELL_RECESS_M)
		_:
			return Vector2(x1 + CORNER_WELL_RECESS_M, y1 + CORNER_WELL_RECESS_M)


func _draw_corner_casting(
	outer_rect: Rect2,
	corner_r: float,
	corner_idx: int,
	arm: float,
	dark_col: Color,
	light_col: Color
) -> void:
	# Draws a flush L-shaped corner metal casting following outer_rect's rounded corner exactly
	var segs: int = 12
	for pass_idx in range(2):
		var inset: float = 0.0 if pass_idx == 0 else 2.5
		var col: Color = dark_col if pass_idx == 0 else light_col
		var r_rect: Rect2 = outer_rect.grow(-inset)
		var r: float = maxf(4.0, corner_r - inset)
		var a_len: float = maxf(r + 4.0, arm - inset)
		var pts := PackedVector2Array()
		var arc_c: Vector2
		var a0: float
		var a1: float
		var p_horiz: Vector2
		var p_vert: Vector2
		var p_inner: Vector2
		match corner_idx:
			0: # Top-Left
				arc_c = Vector2(r_rect.position.x + r, r_rect.position.y + r)
				a0 = PI
				a1 = PI * 1.5
				p_horiz = Vector2(r_rect.position.x + a_len, r_rect.position.y)
				p_vert = Vector2(r_rect.position.x, r_rect.position.y + a_len)
				p_inner = Vector2(r_rect.position.x + a_len, r_rect.position.y + a_len)
			1: # Top-Right
				arc_c = Vector2(r_rect.end.x - r, r_rect.position.y + r)
				a0 = -PI * 0.5
				a1 = 0.0
				p_horiz = Vector2(r_rect.end.x - a_len, r_rect.position.y)
				p_vert = Vector2(r_rect.end.x, r_rect.position.y + a_len)
				p_inner = Vector2(r_rect.end.x - a_len, r_rect.position.y + a_len)
			2: # Bottom-Left
				arc_c = Vector2(r_rect.position.x + r, r_rect.end.y - r)
				a0 = PI * 0.5
				a1 = PI
				p_horiz = Vector2(r_rect.position.x + a_len, r_rect.end.y)
				p_vert = Vector2(r_rect.position.x, r_rect.end.y - a_len)
				p_inner = Vector2(r_rect.position.x + a_len, r_rect.end.y - a_len)
			_: # Bottom-Right
				arc_c = Vector2(r_rect.end.x - r, r_rect.end.y - r)
				a0 = 0.0
				a1 = PI * 0.5
				p_horiz = Vector2(r_rect.end.x - a_len, r_rect.end.y)
				p_vert = Vector2(r_rect.end.x, r_rect.end.y - a_len)
				p_inner = Vector2(r_rect.end.x - a_len, r_rect.end.y - a_len)

		if corner_idx == 0 or corner_idx == 3:
			pts.append(p_vert)
			for s in range(segs + 1):
				var a: float = lerpf(a0, a1, float(s) / float(segs))
				pts.append(arc_c + Vector2(cos(a), sin(a)) * r)
			pts.append(p_horiz)
			pts.append(p_inner)
		else:
			pts.append(p_horiz)
			for s in range(segs + 1):
				var a: float = lerpf(a0, a1, float(s) / float(segs))
				pts.append(arc_c + Vector2(cos(a), sin(a)) * r)
			pts.append(p_vert)
			pts.append(p_inner)
		draw_colored_polygon(pts, col)


func _draw_rounded_rect(rect: Rect2, radius: float, color: Color) -> void:
	var r: float = clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5)
	if r <= 0.5:
		draw_rect(rect, color, true)
		return
	var pts := PackedVector2Array()
	var segs: int = 6
	var corners: Array = [
		[Vector2(rect.end.x - r, rect.position.y + r), -PI * 0.5, 0.0],
		[Vector2(rect.end.x - r, rect.end.y - r), 0.0, PI * 0.5],
		[Vector2(rect.position.x + r, rect.end.y - r), PI * 0.5, PI],
		[Vector2(rect.position.x + r, rect.position.y + r), PI, PI * 1.5],
	]
	for c in corners:
		var center: Vector2 = c[0]
		var a0: float = c[1]
		var a1: float = c[2]
		for s in range(segs + 1):
			var a: float = lerpf(a0, a1, float(s) / float(segs))
			pts.append(center + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(pts, color)


func _draw_cushion_segment(
	jaw_a: Vector2,
	jaw_b: Vector2,
	back_b: Vector2,
	back_a: Vector2,
	jaw_r: float,
	a_start: float,
	a_end: float,
	b_start: float,
	b_end: float,
	fill_col: Color,
	shadow_col: Color,
	highlight_col: Color
) -> void:
	var pts := PackedVector2Array()
	var segs: int = 7
	# Smooth rounded arc around jaw_a nose
	for s in range(segs + 1):
		var a: float = lerpf(a_end, a_start, float(s) / float(segs))
		pts.append(jaw_a + Vector2(cos(a), sin(a)) * jaw_r)
	# Smooth rounded arc around jaw_b nose
	for s in range(segs + 1):
		var a: float = lerpf(b_end, b_start, float(s) / float(segs))
		pts.append(jaw_b + Vector2(cos(a), sin(a)) * jaw_r)
	pts.append(back_b)
	pts.append(back_a)

	draw_colored_polygon(pts, fill_col)

	# Subtle cushion nose highlight along the felt-facing edge
	var nose_pts := PackedVector2Array()
	for s in range(segs + 1):
		var a: float = lerpf(a_end, a_start, float(s) / float(segs))
		nose_pts.append(jaw_a + Vector2(cos(a), sin(a)) * jaw_r)
	for s in range(segs + 1):
		var a: float = lerpf(b_end, b_start, float(s) / float(segs))
		nose_pts.append(jaw_b + Vector2(cos(a), sin(a)) * jaw_r)
	draw_polyline(nose_pts, highlight_col, 2.0, true)

	# Subtle dark wood-edge seam along back of cushion
	draw_line(back_a, back_b, shadow_col, 2.5, true)


static func _felt_hash01(x: int, y: int, seed_val: int) -> float:
	var n: int = ((x * 374761393) + (y * 668265263) + seed_val) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	n = n ^ (n >> 16)
	return float(n & 0xffff) / 65535.0


static func _get_felt_grain_texture() -> ImageTexture:
	if _felt_grain_texture != null:
		return _felt_grain_texture

	var sz: int = _FELT_GRAIN_SIZE
	var grid_sz: int = 32 # 8px bilinear coarse nap cells tiling seamlessly across 256px
	var grid := PackedFloat32Array()
	grid.resize(grid_sz * grid_sz)
	for gy in range(grid_sz):
		for gx in range(grid_sz):
			grid[gy * grid_sz + gx] = _felt_hash01(gx, gy, 1442695041) - 0.5

	var bytes := PackedByteArray()
	bytes.resize(sz * sz * 4)
	var idx: int = 0
	for y in range(sz):
		var gy0: int = (y >> 3) & (grid_sz - 1)
		var gy1: int = (gy0 + 1) & (grid_sz - 1)
		var fy: float = float(y & 7) / 8.0
		var sy: float = fy * fy * (3.0 - 2.0 * fy)
		var row0: int = gy0 * grid_sz
		var row1: int = gy1 * grid_sz

		for x in range(sz):
			var gx0: int = (x >> 3) & (grid_sz - 1)
			var gx1: int = (gx0 + 1) & (grid_sz - 1)
			var fx: float = float(x & 7) / 8.0
			var sx: float = fx * fx * (3.0 - 2.0 * fx)

			# Smooth tileable wool nap mottling
			var n00: float = grid[row0 + gx0]
			var n10: float = grid[row0 + gx1]
			var n01: float = grid[row1 + gx0]
			var n11: float = grid[row1 + gx1]
			var nap: float = lerpf(lerpf(n00, n10, sx), lerpf(n01, n11, sx), sy)

			# Subtle worsted 4-thread diagonal twill micro-weave
			var diag_phase: int = (x + y) & 3
			var cross_phase: int = (x - y) & 3
			var diag_val: float = 0.28 if diag_phase == 0 else (0.08 if diag_phase == 1 else (-0.22 if diag_phase == 2 else -0.14))
			var cross_val: float = 0.12 if (cross_phase == 0 or cross_phase == 1) else -0.12
			var twill: float = diag_val + cross_val * 0.45

			# Crisp deterministic per-texel wool fiber micro-grain
			var micro: float = _felt_hash01(x, y, 668265263) - 0.5

			# Neutral warm-white highlights & deep charcoal shadows work across all felt themes
			var grain_val: float = micro * 0.46 + twill * 0.24 + nap * 0.30
			if grain_val >= 0.0:
				var a_hi: int = clampi(int(round(grain_val * 2.0 * 13.0)), 0, 15)
				bytes[idx] = 245
				bytes[idx + 1] = 252
				bytes[idx + 2] = 250
				bytes[idx + 3] = a_hi
			else:
				var a_lo: int = clampi(int(round((-grain_val) * 2.0 * 16.0)), 0, 18)
				bytes[idx] = 6
				bytes[idx + 1] = 12
				bytes[idx + 2] = 14
				bytes[idx + 3] = a_lo
			idx += 4

	var img := Image.create_from_data(sz, sz, false, Image.FORMAT_RGBA8, bytes)
	_felt_grain_texture = ImageTexture.create_from_image(img)
	return _felt_grain_texture


static func _get_lamp_vignette_texture() -> ImageTexture:
	if _lamp_vignette_texture != null:
		return _lamp_vignette_texture

	var w: int = _LAMP_VIGNETTE_W
	var h: int = _LAMP_VIGNETTE_H
	var bytes := PackedByteArray()
	bytes.resize(w * h * 4)
	var idx: int = 0
	for y in range(h):
		var v: float = (float(y) + 0.5) / float(h)
		# Lamp slightly up-left to match ball_spin.gdshader light_dir = normalize(-0.25, -0.35, -0.9)
		var dy: float = (v - 0.42) / 0.64
		for x in range(w):
			var u: float = (float(x) + 0.5) / float(w)
			var dx: float = (u - 0.44) / 0.58
			var r2: float = dx * dx + dy * dy

			# Soft warm-bright overhead center lift (~+4%) tapering to subtle rail vignette (~-7%) across any felt color
			var center_t: float = clampf(1.0 - r2 * 1.15, 0.0, 1.0)
			center_t = center_t * center_t * (3.0 - 2.0 * center_t)
			var edge_t: float = clampf((r2 - 0.42) / 1.35, 0.0, 1.0)
			edge_t = edge_t * edge_t * (3.0 - 2.0 * edge_t)

			var net: float = center_t * 0.052 - edge_t * 0.135
			if net >= 0.0:
				bytes[idx] = 248
				bytes[idx + 1] = 252
				bytes[idx + 2] = 246
				bytes[idx + 3] = clampi(int(round(net * 255.0)), 0, 22)
			else:
				bytes[idx] = 4
				bytes[idx + 1] = 10
				bytes[idx + 2] = 12
				bytes[idx + 3] = clampi(int(round((-net) * 255.0)), 0, 42)
			idx += 4

	var img := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, bytes)
	_lamp_vignette_texture = ImageTexture.create_from_image(img)
	return _lamp_vignette_texture


func _get_ball_pulse_color(ball_id: int, fallback: Color) -> Color:
	var spec: Dictionary = _get_ball_visual_spec(ball_id)
	var col_hex: String = String(spec.get("color", ""))
	if col_hex != "":
		return Color.from_string(col_hex, fallback).lerp(Color.WHITE, 0.25)
	if ball_id >= 1 and ball_id < Ball.BALL_COLORS.size():
		if ball_id == 8:
			return fallback
		return Ball.BALL_COLORS[ball_id].lerp(Color.WHITE, 0.22)
	return fallback


func _emit_shot_vfx_callouts(summary: Dictionary, outcome: BaseRuleset.ShotOutcome) -> void:
	if _table_vfx == null or outcome == null or outcome.match_over:
		return
	if outcome.is_foul or bool(summary.get("cue_scratched", false)):
		return
	if _shot_shooter_id != BaseRuleset.PlayerId.PLAYER_1 and vs_ai:
		return

	var felt_rect := Rect2(_felt_origin_px, table_bounds.size * pixels_per_meter)
	var pock_ids: Array = summary.get("pocketed_ids", []) as Array
	var obj_pocked: Array[int] = []
	for item in pock_ids:
		var bid: int = int(item)
		if bid != 0:
			obj_pocked.append(bid)
	if obj_pocked.is_empty():
		return

	var anchor_px: Vector2 = felt_rect.get_center()
	var pock_map: Dictionary = summary.get("pocketed_pockets", {}) as Dictionary
	var last_bid: int = obj_pocked[obj_pocked.size() - 1]
	if pock_map.has(last_bid):
		var pk_idx: int = int(pock_map[last_bid])
		if pk_idx >= 0 and pk_idx < pockets.size():
			anchor_px = meters_to_local(_get_visual_pocket_center_m(pk_idx)).lerp(felt_rect.get_center(), 0.28)

	var bank_ids: Array = summary.get("bank_shot_ball_ids", []) as Array
	var combo_ids: Array = summary.get("combo_ball_ids", []) as Array
	var carom_ids: Array = summary.get("carom_ball_ids", []) as Array
	if not bank_ids.is_empty():
		_table_vfx.spawn_callout(anchor_px, "BANK SHOT!", Color(1.0, 0.86, 0.32), felt_rect)
	if not combo_ids.is_empty():
		_table_vfx.spawn_callout(anchor_px + Vector2(0.0, -38.0), "COMBO SHOT!", Color(0.74, 0.56, 1.0), felt_rect)
	elif not carom_ids.is_empty():
		_table_vfx.spawn_callout(anchor_px + Vector2(0.0, -38.0), "CAROM SHOT!", Color(1.0, 0.56, 0.80), felt_rect)
	if not _shot_was_break and obj_pocked.size() >= 2:
		_table_vfx.spawn_callout(anchor_px + Vector2(0.0, -40.0), "MULTI-POT ×%d!" % obj_pocked.size(), Color(0.32, 0.94, 1.0), felt_rect)
	if progression_session != null and progression_session.streak >= 3:
		_table_vfx.spawn_callout(felt_rect.get_center() + Vector2(0.0, -32.0), "STREAK ×%d!" % progression_session.streak, Color(0.42, 1.0, 0.78), felt_rect)


func _draw_rounded_rect_outline(rect: Rect2, radius: float, color: Color, width: float) -> void:
	var r: float = clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5)
	if r <= 0.5:
		draw_rect(rect, color, false, width)
		return
	var pts := PackedVector2Array()
	var segs: int = 6
	var corners: Array = [
		[Vector2(rect.end.x - r, rect.position.y + r), -PI * 0.5, 0.0],
		[Vector2(rect.end.x - r, rect.end.y - r), 0.0, PI * 0.5],
		[Vector2(rect.position.x + r, rect.end.y - r), PI * 0.5, PI],
		[Vector2(rect.position.x + r, rect.position.y + r), PI, PI * 1.5],
	]
	for c in corners:
		var center: Vector2 = c[0]
		var a0: float = c[1]
		var a1: float = c[2]
		for s in range(segs + 1):
			var a: float = lerpf(a0, a1, float(s) / float(segs))
			pts.append(center + Vector2(cos(a), sin(a)) * r)
	pts.append(pts[0])
	draw_polyline(pts, color, width, true)


func _draw_theme_starfield(
	vp_rect: Rect2,
	table_outer_rect: Rect2,
	star_tint: Color,
	drifting: bool = false
) -> void:
	var expanded_table: Rect2 = table_outer_rect.grow(10.0)
	var count: int = 84 if drifting else 76
	for i in range(count):
		var bx: float = _felt_hash01(i, 17, 918273)
		var by: float = _felt_hash01(i, 53, 372819)
		var bright: float = _felt_hash01(i, 97, 551199)
		if drifting:
			var speed_f: float = lerpf(0.008, 0.022, bright)
			by = fposmod(by + _theme_anim_time * speed_f, 1.0)
			bx = fposmod(bx + sin(_theme_anim_time * 0.25 + float(i)) * 0.004, 1.0)
		var pt := Vector2(vp_rect.position.x + bx * vp_rect.size.x, vp_rect.position.y + by * vp_rect.size.y)
		if expanded_table.has_point(pt):
			continue
		var r: float = lerpf(0.9, 2.4, bright * bright)
		var twinkle: float = (0.55 + 0.45 * sin(_theme_anim_time * lerpf(1.6, 3.6, bright) + float(i) * 1.7)) if drifting else 1.0
		var a: float = star_tint.a * lerpf(0.28, 1.0, bright) * twinkle
		draw_circle(pt, r, Color(star_tint.r, star_tint.g, star_tint.b, a))


func _draw_animated_felt_overlay(felt_rect: Rect2, th: Dictionary, anim_type: String) -> void:
	var accent: Color = th["accent"]
	var sec: Color = th.get("trail_secondary", accent)
	var fc: Vector2 = felt_rect.get_center()
	var pulse: float = 0.5 + 0.5 * sin(_theme_anim_time * 2.1)

	match anim_type:
		"pulse_circuit":
			var grid_a: float = lerpf(0.08, 0.19, pulse)
			var line_col := Color(accent.r, accent.g, accent.b, grid_a)
			var soft_col := Color(accent.r, accent.g, accent.b, grid_a * 0.55)
			# Subtle central circuit diamond & twin upper/lower diamonds
			var dx: float = felt_rect.size.x * 0.36
			var dy: float = felt_rect.size.y * 0.16
			for y_frac in [0.25, 0.50, 0.75]:
				var cy: float = lerpf(felt_rect.position.y, felt_rect.end.y, y_frac)
				var scale_m: float = 1.0 if absf(y_frac - 0.50) < 0.05 else 0.72
				var pts := PackedVector2Array([
					Vector2(fc.x, cy - dy * scale_m),
					Vector2(fc.x + dx * scale_m, cy),
					Vector2(fc.x, cy + dy * scale_m),
					Vector2(fc.x - dx * scale_m, cy),
					Vector2(fc.x, cy - dy * scale_m),
				])
				draw_polyline(pts, line_col, 2.2, true)
			# Vertical spine trace & glowing breathing node pulses
			draw_line(
				Vector2(fc.x, felt_rect.position.y + 30.0),
				Vector2(fc.x, felt_rect.end.y - 30.0),
				soft_col,
				1.8,
				true
			)
			var wave_y: float = lerpf(felt_rect.position.y + 24.0, felt_rect.end.y - 24.0, fposmod(_theme_anim_time * 0.22, 1.0))
			draw_line(
				Vector2(felt_rect.position.x + 12.0, wave_y),
				Vector2(felt_rect.end.x - 12.0, wave_y),
				Color(accent.r, accent.g, accent.b, 0.16),
				3.0,
				true
			)
			draw_circle(fc, lerpf(6.0, 12.0, pulse), Color(accent.r, accent.g, accent.b, 0.22))

		"velocity_trails":
			# Sleek synthwave grid lines subtly inlaid into the felt
			var grid_col := Color(accent.r, accent.g, accent.b, lerpf(0.06, 0.13, pulse))
			for gx in range(1, 4):
				var x: float = lerpf(felt_rect.position.x, felt_rect.end.x, float(gx) / 4.0)
				draw_line(Vector2(x, felt_rect.position.y + 8.0), Vector2(x, felt_rect.end.y - 8.0), grid_col, 1.5, true)
			var scroll_y: float = fposmod(_theme_anim_time * 0.12, 1.0)
			for gy in range(8):
				var u: float = fposmod((float(gy) / 8.0) + scroll_y, 1.0)
				var y: float = lerpf(felt_rect.position.y + 10.0, felt_rect.end.y - 10.0, u)
				var edge_fade: float = sin(u * PI)
				draw_line(
					Vector2(felt_rect.position.x + 10.0, y),
					Vector2(felt_rect.end.x - 10.0, y),
					Color(accent.r, accent.g, accent.b, 0.12 * edge_fade),
					1.6,
					true
				)

		"aurora_drift":
			# Dual smooth undulating translucent aurora curtains sweeping softly across the cloth
			for ribbon in range(2):
				var col: Color = accent if ribbon == 0 else sec
				var pts := PackedVector2Array()
				var phase: float = _theme_anim_time * (0.95 if ribbon == 0 else -0.72) + float(ribbon) * 2.1
				for i in range(41):
					var u: float = float(i) / 40.0
					var y: float = lerpf(felt_rect.position.y + 18.0, felt_rect.end.y - 18.0, u)
					var env: float = sin(u * PI)
					var x_off: float = sin(u * PI * 2.2 + phase) * felt_rect.size.x * 0.24 * lerpf(0.55, 1.0, env)
					pts.append(Vector2(fc.x + x_off, y))
				draw_polyline(pts, Color(col.r, col.g, col.b, 0.08), 54.0, true)
				draw_polyline(pts, Color(col.r, col.g, col.b, 0.13), 24.0, true)
				draw_polyline(pts, Color(col.r, col.g, col.b, 0.16), 7.0, true)

		"solar_filigree":
			# Slowly rotating celestial compass rose & nested filigree medallions in center cloth
			var rr: float = felt_rect.size.x * 0.34
			var fil_a: float = lerpf(0.11, 0.22, pulse)
			var fil_col := Color(accent.r, accent.g, accent.b, fil_a)
			var soft_col := Color(accent.r, accent.g, accent.b, fil_a * 0.65)
			draw_arc(fc, rr, 0.0, TAU, 48, fil_col, 2.2, true)
			draw_arc(fc, rr * 0.72, 0.0, TAU, 40, soft_col, 1.6, true)
			draw_arc(fc, rr * 0.24, 0.0, TAU, 28, fil_col, 1.8, true)
			var rot: float = _theme_anim_time * 0.24
			for sp in range(12):
				var ang: float = rot + float(sp) * (TAU / 12.0)
				var is_major: bool = (sp % 3) == 0
				var inner_r: float = rr * (0.24 if is_major else 0.72)
				var outer_r: float = rr * (1.12 if is_major else 0.96)
				draw_line(
					fc + Vector2(cos(ang), sin(ang)) * inner_r,
					fc + Vector2(cos(ang), sin(ang)) * outer_r,
					fil_col if is_major else soft_col,
					2.2 if is_major else 1.4,
					true
				)
			# Subtle counter-rotating diamond ring
			var c_rot: float = -_theme_anim_time * 0.18
			var oct := PackedVector2Array()
			for k in range(9):
				var a: float = c_rot + float(k) * (TAU / 8.0)
				oct.append(fc + Vector2(cos(a), sin(a)) * (rr * 0.86))
			draw_polyline(oct, soft_col, 1.5, true)


func _draw_animated_rail_overlay(
	outer_rect: Rect2,
	felt_rect: Rect2,
	rail_mid_offset: float,
	th: Dictionary,
	anim_type: String
) -> void:
	var accent: Color = th["accent"]
	var sec: Color = th.get("trail_secondary", accent)
	var track_rect: Rect2 = felt_rect.grow(rail_mid_offset)
	var pulse: float = 0.5 + 0.5 * sin(_theme_anim_time * 2.8)

	match anim_type:
		"pulse_circuit":
			# Twin chasing neon light comets gliding around the rail perimeter
			var base_u: float = fposmod(_theme_anim_time * 0.14, 1.0)
			for comet in range(2):
				var head_u: float = fposmod(base_u + float(comet) * 0.5, 1.0)
				var pts := PackedVector2Array()
				for s in range(10):
					var sample_u: float = fposmod(head_u - float(s) * 0.011, 1.0)
					pts.append(_sample_rail_perimeter(track_rect, sample_u))
				draw_polyline(pts, Color(accent.r, accent.g, accent.b, 0.32), 10.0, true)
				draw_polyline(pts, Color(accent.r, accent.g, accent.b, 0.85), 3.6, true)
				var head_p: Vector2 = pts[0]
				draw_circle(head_p, 8.5, Color(accent.r, accent.g, accent.b, 0.36))
				draw_circle(head_p, 4.0, Color(0.96, 1.0, 1.0, 0.96))

		"velocity_trails":
			# Pulsing neon halos hugging every pocket rim
			var pk_r: float = POCKET_WELL_RADIUS_M * pixels_per_meter
			for i in range(pockets.size()):
				var c_px: Vector2 = meters_to_local(_get_visual_pocket_center_m(i))
				var ring_col: Color = accent if (i % 2 == 0) else sec
				draw_arc(
					c_px,
					pk_r + lerpf(3.0, 7.0, pulse),
					0.0,
					TAU,
					28,
					Color(ring_col.r, ring_col.g, ring_col.b, lerpf(0.28, 0.68, pulse)),
					3.0,
					true
				)

		"aurora_drift":
			var rim_a: float = lerpf(0.24, 0.58, pulse)
			_draw_rounded_rect_outline(outer_rect.grow(-4.0), maxf(4.0, rail_frame_width_px * 0.68 - 4.0), Color(accent.r, accent.g, accent.b, rim_a), 3.0)

		"solar_filigree":
			# Two gliding golden metallic glints sweeping along the outer trim
			var g_u: float = fposmod(_theme_anim_time * 0.09, 1.0)
			for k in range(2):
				var u: float = fposmod(g_u + float(k) * 0.5, 1.0)
				var gp: Vector2 = _sample_rail_perimeter(track_rect, u)
				draw_circle(gp, 11.0, Color(accent.r, accent.g, accent.b, 0.22))
				draw_circle(gp, 4.5, Color(1.0, 0.97, 0.84, 0.88))


static func _sample_rail_perimeter(r: Rect2, u: float) -> Vector2:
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
