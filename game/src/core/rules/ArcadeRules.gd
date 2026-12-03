class_name ArcadeRules
extends BaseRuleset

## Arcade Campaign Rule State Machine (Section 3.1).
## Enforces Clear-in-N-Shots budgets, Hazard Table runs, and Rival Duel matches.

var stage_data: StageData = null
var shots_remaining: int = 3
var stage_cleared: bool = false


func setup_stage(data: StageData) -> void:
	stage_data = data
	reset_match()


func add_shots(amount: int) -> void:
	shots_remaining = maxi(0, shots_remaining + maxi(0, amount))


func get_mode_name() -> String:
	if stage_data != null:
		return stage_data.title
	return "Arcade"


func reset_match() -> void:
	super.reset_match()
	turn_state = TurnState.PLAY
	stage_cleared = false
	shots_remaining = stage_data.shot_budget if stage_data != null else 5


func evaluate_shot(summary: Dictionary, balls: Array[BallState]) -> ShotOutcome:
	var out := ShotOutcome.new()
	shot_count += 1
	shots_remaining = maxi(0, shots_remaining - 1)

	var cue_scratched: bool = summary.get("cue_scratched", false)
	var pocketed_ids: Array = summary.get("pocketed_ids", [])

	var remaining_objects: int = 0
	for b in balls:
		if b.id != 0 and b.is_active and not b.is_pocketed:
			remaining_objects += 1

	# Rival Duel mode: alternating turns between Player 1 (Human) and Player 2 (AI)
	if stage_data != null and stage_data.stage_type == StageData.StageType.RIVAL_DUEL:
		var shooter: int = current_player
		var opp: int = get_opponent(shooter)
		var pocketed_any: bool = false
		for bid in pocketed_ids:
			if int(bid) != 0:
				pocketed_any = true
				break

		if remaining_objects == 0:
			winner = opp if cue_scratched else shooter
			stage_cleared = (winner == PlayerId.PLAYER_1)
			turn_state = TurnState.MATCH_OVER
			out.match_over = true
			out.winner = winner
			out.next_state = TurnState.MATCH_OVER
			out.message = "Rival Duel Won!" if stage_cleared else "Rival AI Won the Duel!"
			return out

		if cue_scratched:
			current_player = opp
			turn_state = TurnState.BALL_IN_HAND
			out.is_foul = true
			out.foul_reason = "Scratch!"
			out.next_player = opp
			out.next_state = TurnState.BALL_IN_HAND
			out.message = "Scratch! Ball-in-Hand for %s." % ("You" if opp == 0 else "Rival AI")
			return out

		if pocketed_any:
			out.next_player = shooter
			out.next_state = TurnState.PLAY
			out.turn_continues = true
			out.message = "%s continues!" % ("You" if shooter == 0 else "Rival AI")
		else:
			current_player = opp
			out.next_player = opp
			out.next_state = TurnState.PLAY
			out.turn_continues = false
			out.message = "%s's turn." % ("Your" if opp == 0 else "Rival AI")
		return out

	# Clear-in-N-Shots / Hazard Table mode
	if remaining_objects == 0 and not cue_scratched:
		stage_cleared = true
		winner = PlayerId.PLAYER_1
		turn_state = TurnState.MATCH_OVER
		out.match_over = true
		out.winner = PlayerId.PLAYER_1
		out.next_state = TurnState.MATCH_OVER
		out.message = "STAGE CLEAR! (%d shots left)" % shots_remaining
		return out

	if shots_remaining <= 0:
		stage_cleared = false
		winner = PlayerId.PLAYER_2
		turn_state = TurnState.MATCH_OVER
		out.match_over = true
		out.winner = PlayerId.PLAYER_2
		out.next_state = TurnState.MATCH_OVER
		out.message = "OUT OF SHOTS — Tap Retry!"
		return out

	if cue_scratched:
		turn_state = TurnState.BALL_IN_HAND
		out.is_foul = true
		out.foul_reason = "Cue ball scratched."
		out.next_player = PlayerId.PLAYER_1
		out.next_state = TurnState.BALL_IN_HAND
		out.message = "Scratch! Place cue ball (%d shots left)" % shots_remaining
		return out

	turn_state = TurnState.PLAY
	out.next_player = PlayerId.PLAYER_1
	out.next_state = TurnState.PLAY
	out.turn_continues = true
	out.message = "%s — %d shots left" % [get_mode_name(), shots_remaining]
	return out
