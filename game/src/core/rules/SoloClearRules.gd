class_name SoloClearRules
extends BaseRuleset

## Single-player Solo Clear mode with random pool racks and symmetrical table setups.
## Starting lives scale by layout size (3 lives for <=10 balls, 4 for 11-15, 5 for 16+).
## Every shot — including the Break — that fails to pocket an object ball or scratches
## costs 1 life. Running out of lives ends the rack as a loss.

const DEFAULT_LIVES: int = 3

var layout_id: String = "eight_ball_rack"
var layout_name: String = "8-Ball Rack"
var initial_ball_count: int = 15
var is_clustered_rack: bool = true
var balls_remaining: int = 15
var lives_remaining: int = 4


static func get_starting_lives_for_ball_count(ball_count: int) -> int:
	if ball_count >= 16:
		return 5
	if ball_count >= 11:
		return 4
	return DEFAULT_LIVES


func get_mode_name() -> String:
	return layout_name if layout_name != "" else "Solo Clear"


func setup_layout(p_layout_id: String, p_layout_name: String, p_ball_count: int, p_clustered: bool) -> void:
	layout_id = p_layout_id
	layout_name = p_layout_name
	initial_ball_count = maxi(1, p_ball_count)
	is_clustered_rack = p_clustered
	reset_match()


func reset_match() -> void:
	super.reset_match()
	turn_state = TurnState.BREAK if is_clustered_rack else TurnState.PLAY
	current_player = PlayerId.PLAYER_1
	balls_remaining = initial_ball_count
	lives_remaining = get_starting_lives_for_ball_count(initial_ball_count)


func add_lives(amount: int) -> void:
	lives_remaining = maxi(0, lives_remaining + maxi(0, amount))


func evaluate_shot(summary: Dictionary, balls: Array[BallState]) -> ShotOutcome:
	var out := ShotOutcome.new()
	shot_count += 1

	var cue_scratched: bool = bool(summary.get("cue_scratched", false))
	var pocketed_ids: Array = summary.get("pocketed_ids", []) as Array

	var remaining: int = 0
	for b in balls:
		if b.id != 0 and b.is_active and not b.is_pocketed:
			remaining += 1
	balls_remaining = remaining

	var pocketed_objects: int = 0
	for bid in pocketed_ids:
		if int(bid) != 0:
			pocketed_objects += 1

	var cost_life: bool = cue_scratched or pocketed_objects == 0
	if cost_life:
		lives_remaining = maxi(0, lives_remaining - 1)

	# Out of lives -> rack loss (even if the final ball fell on a fatal scratch)
	if cost_life and lives_remaining <= 0:
		winner = PlayerId.PLAYER_2
		turn_state = TurnState.MATCH_OVER
		out.is_foul = cue_scratched
		out.foul_reason = "Cue ball scratched." if cue_scratched else ""
		out.match_over = true
		out.winner = PlayerId.PLAYER_2
		out.next_player = PlayerId.PLAYER_1
		out.next_state = TurnState.MATCH_OVER
		out.message = "OUT OF TURNS! (%d BALL%s LEFT)" % [remaining, "" if remaining == 1 else "S"]
		return out

	if remaining == 0:
		winner = PlayerId.PLAYER_1
		turn_state = TurnState.MATCH_OVER
		out.match_over = true
		out.winner = PlayerId.PLAYER_1
		out.next_player = PlayerId.PLAYER_1
		out.next_state = TurnState.MATCH_OVER
		out.message = "%s CLEARED IN %d SHOTS!" % [layout_name.to_upper(), shot_count]
		return out

	if cue_scratched:
		turn_state = TurnState.BALL_IN_HAND
		out.is_foul = true
		out.foul_reason = "Cue ball scratched."
		out.next_player = PlayerId.PLAYER_1
		out.next_state = TurnState.BALL_IN_HAND
		out.turn_continues = true
		out.message = "SCRATCH! — Ball In Hand (%d %s LEFT)" % [lives_remaining, "LIFE" if lives_remaining == 1 else "LIVES"]
		return out

	turn_state = TurnState.PLAY
	out.next_player = PlayerId.PLAYER_1
	out.next_state = TurnState.PLAY
	out.turn_continues = true
	if pocketed_objects > 0:
		out.message = "NICE SHOT! — %d BALL%s LEFT" % [remaining, "" if remaining == 1 else "S"]
	else:
		out.message = "MISS! — %d %s LEFT · %d BALL%s" % [
			lives_remaining,
			"LIFE" if lives_remaining == 1 else "LIVES",
			remaining,
			"" if remaining == 1 else "S",
		]
	return out
