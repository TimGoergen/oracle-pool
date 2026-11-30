class_name NineBallRules
extends BaseRuleset

## Standard WPA 9-Ball Rotation Rule State Machine (Section 3.3).
## Implements lowest-ball-first rotation, early 9-ball wins, Push-Out after break,
## and the Three-Foul consecutive loss rule.

var consecutive_fouls: Array[int] = [0, 0]
var push_out_available: bool = false
var push_out_declared: bool = false


func get_mode_name() -> String:
	return "9-Ball"


func reset_match() -> void:
	super.reset_match()
	consecutive_fouls = [0, 0]
	push_out_available = false
	push_out_declared = false


func declare_push_out() -> bool:
	if not push_out_available or turn_state != TurnState.PLAY:
		return false
	push_out_declared = true
	push_out_available = false
	return true


func resolve_push_out(opponent_accepts: bool) -> void:
	if turn_state != TurnState.PUSH_OUT_OFFER:
		return
	if not opponent_accepts:
		# Opponent passes the shot back to the push-out shooter
		current_player = get_opponent(current_player)
	turn_state = TurnState.PLAY


func get_lowest_ball_id(balls: Array[BallState]) -> int:
	var lowest: int = 999
	for b in balls:
		if b.id >= 1 and b.id <= 9 and b.is_active and not b.is_pocketed:
			if b.id < lowest:
				lowest = b.id
	return -1 if lowest == 999 else lowest


func get_legal_target_ids(balls: Array[BallState]) -> Array[int]:
	var lowest: int = get_lowest_ball_id(balls)
	if lowest == -1:
		return []
	return [lowest]


func evaluate_shot(summary: Dictionary, balls: Array[BallState]) -> ShotOutcome:
	var out := ShotOutcome.new()
	shot_count += 1

	var first_contact: int = summary.get("first_contact_id", -1)
	var rail_after_contact: bool = summary.get("rail_after_contact", false)
	var pocketed_ids: Array = summary.get("pocketed_ids", [])
	var cue_scratched: bool = summary.get("cue_scratched", false) or pocketed_ids.has(0)

	var shooter: int = current_player
	var opp: int = get_opponent(shooter)
	var was_break: bool = (turn_state == TurnState.BREAK)

	# Determine the lowest ball that was on the table BEFORE this shot
	var lowest_before: int = summary.get("lowest_ball_before_shot", -1)
	if lowest_before == -1:
		lowest_before = _infer_lowest_before_shot(balls, pocketed_ids)

	var nine_pocketed: bool = pocketed_ids.has(9)
	var any_obj_pocketed: bool = false
	for bid in pocketed_ids:
		if int(bid) != 0:
			any_obj_pocketed = true
			break

	# --- Push-Out shot (exempt from first-contact and rail rules, still fouls on scratch) ---
	if push_out_declared:
		push_out_declared = false
		if cue_scratched:
			return _apply_foul(out, shooter, opp, "Scratch on Push-Out.", nine_pocketed)
		consecutive_fouls[shooter] = 0
		if nine_pocketed:
			out.respot_ball_ids.append(9)
		current_player = opp
		turn_state = TurnState.PUSH_OUT_OFFER
		out.next_player = opp
		out.next_state = TurnState.PUSH_OUT_OFFER
		out.message = "Push-Out complete. Player %d may shoot or pass back." % (opp + 1)
		return out

	push_out_available = false

	# --- Standard / Break foul checks ---
	var foul_reason: String = ""
	if cue_scratched:
		foul_reason = "Cue ball scratched."
	elif first_contact == -1:
		foul_reason = "No object ball contacted."
	elif lowest_before != -1 and first_contact != lowest_before:
		foul_reason = "Illegal first contact: must hit the %d-ball first." % lowest_before
	elif not any_obj_pocketed and not rail_after_contact:
		foul_reason = "No rail contacted after collision."

	if foul_reason != "":
		return _apply_foul(out, shooter, opp, foul_reason, nine_pocketed)

	# Legal shot resets shooter's consecutive foul streak
	consecutive_fouls[shooter] = 0

	# Legal 9-ball pocket (break, combo, carom, or final ball) wins immediately!
	if nine_pocketed:
		winner = shooter
		turn_state = TurnState.MATCH_OVER
		out.match_over = true
		out.winner = shooter
		out.next_player = shooter
		out.next_state = TurnState.MATCH_OVER
		out.message = "Player %d pockets the 9-ball and wins!" % (shooter + 1)
		return out

	turn_state = TurnState.PLAY
	if any_obj_pocketed:
		if was_break:
			push_out_available = true
		out.next_player = shooter
		out.next_state = TurnState.PLAY
		out.turn_continues = true
		out.message = "Good shot! Player %d continues." % (shooter + 1)
	else:
		if was_break:
			push_out_available = true
		current_player = opp
		out.next_player = opp
		out.next_state = TurnState.PLAY
		out.turn_continues = false
		out.message = "Turn passes to Player %d." % (opp + 1)
	return out


func _apply_foul(
	out: ShotOutcome,
	shooter: int,
	opp: int,
	reason: String,
	nine_pocketed: bool
) -> ShotOutcome:
	out.is_foul = true
	out.foul_reason = reason
	consecutive_fouls[shooter] += 1

	if consecutive_fouls[shooter] >= 3:
		winner = opp
		turn_state = TurnState.MATCH_OVER
		out.match_over = true
		out.winner = opp
		out.next_player = opp
		out.next_state = TurnState.MATCH_OVER
		out.message = "THREE-FOUL LOSS: Player %d wins!" % (opp + 1)
		return out

	if nine_pocketed:
		out.respot_ball_ids.append(9)

	current_player = opp
	turn_state = TurnState.BALL_IN_HAND
	out.next_player = opp
	out.next_state = TurnState.BALL_IN_HAND
	out.turn_continues = false
	out.message = "FOUL (%d/3): %s — Ball-in-Hand for Player %d." % [
		consecutive_fouls[shooter], reason, opp + 1
	]
	return out


func _infer_lowest_before_shot(balls: Array[BallState], pocketed_ids: Array) -> int:
	var lowest: int = get_lowest_ball_id(balls)
	if lowest == -1:
		lowest = 999
	for bid in pocketed_ids:
		var id: int = int(bid)
		if id >= 1 and id <= 9 and id < lowest:
			lowest = id
	return -1 if lowest == 999 else lowest
