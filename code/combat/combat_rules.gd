class_name CombatRules
extends RefCounted
## Pure combat maths. Only the host acts on the results.

const BLOCK_ARC_DEGREES := 150.0
const BLOCKED_SHARE := 0.2  # what still gets through a shield
const WARDED_SHARE := 0.5
const BLOCK_SPEED := 0.4
## An attacker whose blow lands on a shield is left open for this long.
const RECOIL_TICKS := 48
const PULLED_TO := 1.3


static func reaches(
	from: Vector3, yaw: float, attack: AttackDefinition, to: Vector3, radius: float
) -> bool:
	var gap := Vector2(to.x - from.x, to.z - from.z)
	if gap.length() > attack.reach + radius:
		return false
	return gap.length() < radius or _within(yaw, gap, attack.arc_degrees)


## A shield only covers the front.
static func blocks(defender_yaw: float, defender: Vector3, attacker: Vector3) -> bool:
	var gap := Vector2(attacker.x - defender.x, attacker.z - defender.z)
	return _within(defender_yaw, gap, BLOCK_ARC_DEGREES)


## `share` is what gets through: more for a weapon than for a shield.
static func damage_after_block(damage: int, blocked: bool, share := BLOCKED_SHARE) -> int:
	return maxi(1, roundi(damage * share)) if blocked else damage


## Everything that changes a blow before it is taken from somebody's health. `edge` is what comes
## from who strikes whom: levels, and a critical.
static func damage(
	attack: AttackDefinition,
	open: bool,
	blocked: bool,
	warded: bool,
	share := BLOCKED_SHARE,
	protection := 0.0,
	edge := 1.0
) -> int:
	var amount := attack.damage * (attack.opening_bonus if open else 1.0)
	if warded:
		amount *= WARDED_SHARE
	amount *= (1.0 - protection) * edge
	return maxi(1, damage_after_block(roundi(amount), blocked, share))


## How fast somebody that far away is sent off. A pull ends in front of whoever pulls, not behind.
static func push_speed(knockback: float, distance: float, drag: float) -> float:
	if knockback >= 0.0:
		return knockback
	return -minf(-knockback, sqrt(2.0 * drag * maxf(0.0, distance - PULLED_TO)))


static func _within(yaw: float, gap: Vector2, arc_degrees: float) -> bool:
	return absf(angle_difference(yaw, atan2(gap.x, gap.y))) <= deg_to_rad(arc_degrees) * 0.5
