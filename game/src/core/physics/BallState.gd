class_name BallState
extends RefCounted

## Lightweight, deterministic state container for a single billiard ball.
## Used identically by live simulation and headless TrajectoryPredictor lookahead.

const SLEEP_LINEAR_EPSILON: float = 0.006
const SLEEP_ANGULAR_EPSILON: float = 0.15

var id: int = 0
var position: Vector2 = Vector2.ZERO
var velocity: Vector2 = Vector2.ZERO
var angular_velocity: Vector3 = Vector3.ZERO
var orientation: Quaternion = Quaternion.IDENTITY
var is_active: bool = true
var is_pocketed: bool = false
var pocketed_in_id: int = -1


func _init(p_id: int = 0, p_position: Vector2 = Vector2.ZERO) -> void:
	id = p_id
	position = p_position


func duplicate_state() -> BallState:
	var copy := BallState.new(id, position)
	copy.velocity = velocity
	copy.angular_velocity = angular_velocity
	copy.orientation = orientation
	copy.is_active = is_active
	copy.is_pocketed = is_pocketed
	copy.pocketed_in_id = pocketed_in_id
	return copy


func is_asleep() -> bool:
	if not is_active or is_pocketed:
		return true
	return (
		velocity.length_squared() <= SLEEP_LINEAR_EPSILON * SLEEP_LINEAR_EPSILON
		and angular_velocity.length_squared() <= SLEEP_ANGULAR_EPSILON * SLEEP_ANGULAR_EPSILON
	)


func reset_motion() -> void:
	velocity = Vector2.ZERO
	angular_velocity = Vector3.ZERO
