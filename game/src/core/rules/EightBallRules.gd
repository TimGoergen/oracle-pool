class_name EightBallRules
extends BaseRuleset

## Standard WPA / BCA 8-Ball Rule State Machine (Section 3.2).
## Handles open/closed table assignment, legal first contact, rail-after-contact,
## fouls -> BALL_IN_HAND, and called-pocket / early-8-ball win/loss outcomes.

enum Group {
	OPEN = 0,
	SOLIDS = 1,  # Balls 1..7
	STRIPES = 2, # Balls 9..15
}

var player_groups: Array[int] = [Group.OPEN, Group.OPEN]
var called_pocket_id: int = -1 # -1 = any pocket (auto), 0..5 = explicit called pocket for 8-ball


func get_mode_name() -> String:
	return "8-Ball"


func reset_match() -> void:
	super.reset_match()
	player_groups = [Group.OPEN, Group.OPEN]
	called_pocket_id = -1


func is_table_open() -> bool:
	return player_groups[PlayerId.PLAYER_1] == Group.OPEN


func get_player_group(player: int = -1) -> int:
	var p: int = current_player if player == -1 else player
	return player_groups[p]


static func get_ball_group(ball_id: int) -> int:
	if ball_id >= 1 and ball_id <= 7:
		return Group.SOLIDS
	if ball_id >= 9 and ball_id <= 15:
		return Group.STRIPES
	return Group.OPEN


func has_cleared_group(player: int, balls: Array[BallState]) -> bool:
	var grp: int = player_groups[player]
	if grp == Group.OPEN:
		return false
	for b in balls:
		if b.is_active and not b.is_pocketed and get_ball_group(b.id) == grp:
			return false
	return true


func get_legal_target_ids(balls: Array[BallState]) -> Array[int]:
	var targets: Array[int] = []
	var grp: int = player_groups[current_player]

	if grp == Group.OPEN:
		for b in balls:
			if b.id != 0 and b.id != 8 and b.is_active and not b.is_pocketed:
				targets.append(b.id)
		return targets

	for b in balls:
		if b.is_active and not b.is_pocketed and get_ball_group(b.id) == grp:
			targets.append(b.id)

	if targets.is_empty():
		for b in balls:
			if b.id == 8 and b.is_active and not b.is_pocketed:
				targets.append(8)
	return targets


func evaluate_shot(summary: Dictionary, balls: Array[BallState]) -> ShotOutcome:
	var out := ShotOutcome.new()
	shot_count += 1

	var first_contact: int = summary.get("first_contact_id", -1)
	var rail_after_contact: bool = summary.get("rail_after_contact", false)
	var pocketed_ids: Array = summary.get("pocketed_ids", [])
	var cue_scratched: bool = summary.get("cue_scratched", false) or pocketed_ids.has(0)
	var pocketed_map: Dictionary = summary.get("pocketed_pockets", {}) # ball_id -> pocket_id
	var rail_ball_ids: Array = summary.get("rail_contact_ball_ids", [])

	var was_break: bool = (turn_state == TurnState.BREAK)
	var shooter: int = current_player
	var opp: int = get_opponent(shooter)

	# --- 1. Evaluate 8-ball pocketing ---
	var eight_pocketed: bool = pocketed_ids.has(8)
	if was_break:
		# Break shot rules
		if cue_scratched:
			if eight_pocketed:
				return _finish_match(out, opp, "Scratched while pocketing 8-ball on break.")
			out.is_foul = true
			out.foul_reason = "Scratch on break."
			return _end_turn_with_foul(out, opp)

		if eight_pocketed:
			out.next_player = shooter
			out.next_state = TurnState.PLAY
			out.turn_continues = true
			out.respot_ball_ids.append(8)
			out.message = "8-ball on break — re-spotted, shooter continues."
			turn_state = TurnState.PLAY
			return out

		var any_obj_pocketed: bool = _has_any_object_ball(pocketed_ids)
		var enough_rails: bool = rail_ball_ids.size() >= 4 or (rail_ball_ids.is_empty() and rail_after_contact)
		if not any_obj_pocketed and not enough_rails:
			out.is_foul = true
			out.foul_reason = "Illegal break (fewer than 4 balls to rails and none pocketed)."
			return _end_turn_with_foul(out, opp)

		# Table stays OPEN after break
		turn_state = TurnState.PLAY
		if any_obj_pocketed:
			out.next_player = shooter
			out.next_state = TurnState.PLAY
			out.turn_continues = true
			out.message = "Legal break! Table remains open."
		else:
			current_player = opp
			out.next_player = opp
			out.next_state = TurnState.PLAY
			out.turn_continues = false
			out.message = "Legal break. Opponent's turn (Open Table)."
		return out

	# --- 2. Standard play: determine whether shooter was legally on the 8-ball BEFORE this shot ---
	var shooter_group: int = player_groups[shooter]
	var was_on_eight: bool = _was_shooter_on_eight_before_shot(shooter_group, balls, pocketed_ids)

	# --- 3. Foul checks ---
	var foul_reason: String = ""
	if cue_scratched:
		foul_reason = "Cue ball scratched."
	elif first_contact == -1:
		foul_reason = "Cue ball failed to contact any object ball."
	elif shooter_group == Group.OPEN:
		if first_contact == 8:
			foul_reason = "Illegal first contact: hit 8-ball on an open table."
	elif was_on_eight:
		if first_contact != 8:
			foul_reason = "Illegal first contact: must hit the 8-ball first."
	else:
		if get_ball_group(first_contact) != shooter_group:
			foul_reason = "Illegal first contact: hit opponent's ball or 8-ball first."

	var any_object_pocketed: bool = _has_any_object_ball(pocketed_ids)
	if foul_reason == "" and not any_object_pocketed and not rail_after_contact:
		foul_reason = "No rail contacted after ball collision."

	var is_foul: bool = (foul_reason != "")

	# --- 4. Resolve 8-ball win/loss ---
	if eight_pocketed:
		if is_foul:
			return _finish_match(out, opp, "Loss: 8-ball pocketed on a foul (%s)." % foul_reason)
		if not was_on_eight:
			return _finish_match(out, opp, "Loss: 8-ball pocketed early before clearing group.")
		if called_pocket_id >= 0 and pocketed_map.has(8) and int(pocketed_map[8]) != called_pocket_id:
			return _finish_match(out, opp, "Loss: 8-ball pocketed in wrong pocket.")
		return _finish_match(out, shooter, "Player %d wins the 8-Ball rack!" % (shooter + 1))

	# --- 5. Resolve standard fouls ---
	if is_foul:
		out.is_foul = true
		out.foul_reason = foul_reason
		return _end_turn_with_foul(out, opp)

	# --- 6. Group assignment on open table ---
	var pocketed_own_ball: bool = false
	if shooter_group == Group.OPEN:
		for bid in pocketed_ids:
			var bg: int = get_ball_group(int(bid))
			if bg != Group.OPEN:
				player_groups[shooter] = bg
				player_groups[opp] = Group.STRIPES if bg == Group.SOLIDS else Group.SOLIDS
				pocketed_own_ball = true
				out.message = "Player %d takes %s." % [
					shooter + 1, "Solids" if bg == Group.SOLIDS else "Stripes"
				]
				break
	else:
		for bid in pocketed_ids:
			if get_ball_group(int(bid)) == shooter_group:
				pocketed_own_ball = true
				break

	# --- 7. Continue or pass turn ---
	turn_state = TurnState.PLAY
	if pocketed_own_ball:
		out.next_player = shooter
		out.next_state = TurnState.PLAY
		out.turn_continues = true
		if out.message == "":
			out.message = "Good shot! Player %d continues." % (shooter + 1)
	else:
		current_player = opp
		out.next_player = opp
		out.next_state = TurnState.PLAY
		out.turn_continues = false
		out.message = "Turn passes to Player %d." % (opp + 1)
	return out


func _was_shooter_on_eight_before_shot(shooter_group: int, balls: Array[BallState], pocketed_ids: Array) -> bool:
	if shooter_group == Group.OPEN:
		return false
	# Check if any ball in shooter's group is STILL on table OR was pocketed during THIS shot
	for b in balls:
		if b.is_active and not b.is_pocketed and get_ball_group(b.id) == shooter_group:
			return false
	for bid in pocketed_ids:
		if get_ball_group(int(bid)) == shooter_group:
			return false
	return true


func _has_any_object_ball(pocketed_ids: Array) -> bool:
	for bid in pocketed_ids:
		if int(bid) != 0:
			return true
	return false


func _end_turn_with_foul(out: ShotOutcome, next_p: int) -> ShotOutcome:
	current_player = next_p
	turn_state = TurnState.BALL_IN_HAND
	out.next_player = next_p
	out.next_state = TurnState.BALL_IN_HAND
	out.turn_continues = false
	out.message = "FOUL: %s — Player %d gets Ball-in-Hand." % [out.foul_reason, next_p + 1]
	return out


func _finish_match(out: ShotOutcome, win_player: int, msg: String) -> ShotOutcome:
	winner = win_player
	turn_state = TurnState.MATCH_OVER
	out.match_over = true
	out.winner = win_player
	out.next_player = win_player
	out.next_state = TurnState.MATCH_OVER
	out.message = msg
	return out
