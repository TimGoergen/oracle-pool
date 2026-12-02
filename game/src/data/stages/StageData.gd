class_name StageData
extends Resource

## Data resource describing an Arcade Campaign stage (Section 3.1).
## Supports Clear-in-N-Shots puzzles, Hazard Tables (with bumper blocks),
## and Rival Duel matches against the deterministic BilliardAI.

enum StageType {
	CLEAR_IN_N_SHOTS,
	HAZARD_TABLE,
	RIVAL_DUEL,
}

@export var stage_id: int = 1
@export var title: String = "Stage 1"
@export var description: String = ""
@export var stage_type: int = StageType.CLEAR_IN_N_SHOTS
@export var shot_budget: int = 3
@export var ai_difficulty: int = 1 # BilliardAI.Difficulty index (used for RIVAL_DUEL)

# Ball layout encoded as parallel arrays for clean .tres serialization
# ball_ids[i] corresponds to ball_positions[i] in table meters (1.27 x 2.54)
@export var ball_ids: PackedInt32Array = PackedInt32Array()
@export var ball_positions: PackedVector2Array = PackedVector2Array()

# Static hazard bumper blocks on the felt in table meters (Rect2)
@export var obstacles: Array[Rect2] = []


func build_ball_states() -> Array[BallState]:
	var result: Array[BallState] = []
	var n: int = mini(ball_ids.size(), ball_positions.size())
	for i in range(n):
		result.append(BallState.new(ball_ids[i], ball_positions[i]))
	return result
