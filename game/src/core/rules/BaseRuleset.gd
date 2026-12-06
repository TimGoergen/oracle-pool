class_name BaseRuleset
extends RefCounted

## Abstract base class for Oracle Pool rule state machines (Solo Clear, 8-Ball, 9-Ball).

enum TurnState {
	BREAK,
	PLAY,
	BALL_IN_HAND,
	PUSH_OUT_OFFER,
	MATCH_OVER,
}

enum PlayerId {
	PLAYER_1 = 0,
	PLAYER_2 = 1,
}


class ShotOutcome extends RefCounted:
	var is_foul: bool = false
	var foul_reason: String = ""
	var next_player: int = PlayerId.PLAYER_1
	var next_state: int = TurnState.PLAY
	var turn_continues: bool = false
	var match_over: bool = false
	var winner: int = -1
	var respot_ball_ids: Array[int] = []
	var message: String = ""


var current_player: int = PlayerId.PLAYER_1
var turn_state: int = TurnState.BREAK
var winner: int = -1
var shot_count: int = 0


func get_mode_name() -> String:
	return "Free Play"


func reset_match() -> void:
	current_player = PlayerId.PLAYER_1
	turn_state = TurnState.BREAK
	winner = -1
	shot_count = 0


func get_opponent(player: int = -1) -> int:
	var p: int = current_player if player == -1 else player
	return PlayerId.PLAYER_2 if p == PlayerId.PLAYER_1 else PlayerId.PLAYER_1


func get_legal_target_ids(balls: Array[BallState]) -> Array[int]:
	var targets: Array[int] = []
	for b in balls:
		if b.id != 0 and b.is_active and not b.is_pocketed:
			targets.append(b.id)
	return targets


func evaluate_shot(_summary: Dictionary, _balls: Array[BallState]) -> ShotOutcome:
	var out := ShotOutcome.new()
	out.next_player = current_player
	out.next_state = TurnState.PLAY
	out.turn_continues = true
	return out


func is_ball_in_hand_position_valid(
	pos: Vector2,
	balls: Array[BallState],
	table_bounds: Rect2,
	behind_head_string_only: bool = false
) -> bool:
	var r: float = BilliardsPhysics.BALL_RADIUS
	if pos.x < table_bounds.position.x + r or pos.x > table_bounds.end.x - r:
		return false
	if pos.y < table_bounds.position.y + r or pos.y > table_bounds.end.y - r:
		return false

	if behind_head_string_only:
		var head_string_y: float = table_bounds.position.y + table_bounds.size.y * 0.75
		if pos.y < head_string_y:
			return false

	var min_dist_sq: float = (BilliardsPhysics.BALL_DIAMETER + 0.001) * (BilliardsPhysics.BALL_DIAMETER + 0.001)
	for b in balls:
		if b.id != 0 and b.is_active and not b.is_pocketed:
			if pos.distance_squared_to(b.position) < min_dist_sq:
				return false
	return true
