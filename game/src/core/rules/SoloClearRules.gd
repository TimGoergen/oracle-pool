class_name SoloClearRules
extends BaseRuleset

## Single-player Solo Table Clear mode (default play mode).
## Uses the full 15-ball 8-ball rack; the player simply clears all object balls
## in as few shots as possible with immediate Ball-in-Hand on any scratch.

var balls_remaining: int = 15


func get_mode_name() -> String:
	return "Solo Clear"


func reset_match() -> void:
	super.reset_match()
	turn_state = TurnState.BREAK
	current_player = PlayerId.PLAYER_1
	balls_remaining = 15


func evaluate_shot(summary: Dictionary, balls: Array[BallState]) -> ShotOutcome:
	var out := ShotOutcome.new()
	shot_count += 1

	var cue_scratched: bool = summary.get("cue_scratched", false)
	var pocketed_ids: Array = summary.get("pocketed_ids", [])

	var remaining: int = 0
	for b in balls:
		if b.id != 0 and b.is_active and not b.is_pocketed:
			remaining += 1
	balls_remaining = remaining

	var pocketed_objects: int = 0
	for bid in pocketed_ids:
		if int(bid) != 0:
			pocketed_objects += 1

	if remaining == 0:
		winner = PlayerId.PLAYER_1
		turn_state = TurnState.MATCH_OVER
		out.match_over = true
		out.winner = PlayerId.PLAYER_1
		out.next_player = PlayerId.PLAYER_1
		out.next_state = TurnState.MATCH_OVER
		out.message = "TABLE CLEARED IN %d SHOTS!" % shot_count
		return out

	if cue_scratched:
		turn_state = TurnState.BALL_IN_HAND
		out.is_foul = true
		out.foul_reason = "Cue ball scratched."
		out.next_player = PlayerId.PLAYER_1
		out.next_state = TurnState.BALL_IN_HAND
		out.turn_continues = true
		out.message = "SCRATCH — Drag cue ball to place (%d left)" % remaining
		return out

	turn_state = TurnState.PLAY
	out.next_player = PlayerId.PLAYER_1
	out.next_state = TurnState.PLAY
	out.turn_continues = true
	if pocketed_objects > 0:
		out.message = "NICE SHOT! — %d BALL%s LEFT" % [remaining, "" if remaining == 1 else "S"]
	else:
		out.message = "SOLO CLEAR — %d BALL%s LEFT" % [remaining, "" if remaining == 1 else "S"]
	return out
