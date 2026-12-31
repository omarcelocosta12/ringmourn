class_name MovementRules
extends RefCounted
## Pure movement maths. Host and predicting client run exactly this code.


## Anything a peer sends is reduced to a safe direction: finite, and never faster than 1.
static func sanitize(direction: Vector2) -> Vector2:
	return direction.limit_length(1.0) if direction.is_finite() else Vector2.ZERO


static func next_velocity(
	current: Vector3, direction: Vector2, stats: MovementStats, delta: float
) -> Vector3:
	var goal := Vector3(direction.x, 0.0, direction.y) * stats.run_speed
	var flat := Vector3(current.x, 0.0, current.z)
	var rate := stats.deceleration if direction.is_zero_approx() else stats.acceleration
	return flat.move_toward(goal, rate * delta)


static func next_yaw(yaw: float, direction: Vector2, stats: MovementStats, delta: float) -> float:
	if direction.is_zero_approx():
		return yaw
	var goal := atan2(direction.x, direction.y)
	return lerp_angle(yaw, goal, 1.0 - exp(-stats.turn_speed * delta))


## Turns "up on the stick" into "away from the camera".
static func to_world(stick: Vector2, camera_yaw: float) -> Vector2:
	return stick.rotated(-camera_yaw)


## Full speed until the feet are back on the ground, then it runs out.
static func dodge_speed(tick: int, stats: MovementStats) -> float:
	return stats.dodge_speed * lerpf(1.0, 0.3, smoothstep(15.0, ActionState.DODGE_TICKS, tick))
