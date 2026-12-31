class_name EnemyBrain
extends RefCounted
## Turns what a monster sees into an intent. Pure: no nodes, and its dice are handed to it.

## Longer than any shot flies, and long enough to get there.
const FOLLOWS_ROUSED := 34.0
const ROUSED_FOR := 300

var behaviour: EnemyBehaviour
var home := Vector3.ZERO
var target := -1  # index into the last `foes`, or -1
## What it does while nobody is near. Null, it stands at home.
var patrol: Patrol
## Its next blow gets this far, when that is further than its usual distance to attack.
var arm := 0.0
## How long it rests between blows, as a share of what its behaviour says.
var rests := 1.0

var _random: RandomNumberGenerator
var _pause := 0
var _roused := 0  # ticks
var _side := 1.0


func _init(how: EnemyBehaviour, start: Vector3, random: RandomNumberGenerator) -> void:
	behaviour = how
	home = start
	_random = random


## Somebody hurt it: for a while it goes after them however far they are.
func rouse() -> void:
	_roused = ROUSED_FOR


func is_resting() -> bool:
	return _pause > 0


## Which way round it goes: 1 or -1.
func side() -> float:
	return _side


## `foes` holds positions of living opponents; `current` is the index of the one being
## chased, or -1 when it is gone.
func decide(at: Vector3, yaw: float, foes: Array[Vector3], current: int, busy: bool) -> Intent:
	_roused = maxi(0, _roused - 1)
	target = _choose(at, foes, current)
	if target < 0 and patrol and patrol.is_walked():
		return Intent.create(0, patrol.step(at) * behaviour.stalk_speed * Patrol.PACE, yaw, 0)
	if target < 0:
		var way_home := _flat(home - at)
		var walk := way_home.normalized() * behaviour.stalk_speed
		return Intent.create(0, walk if way_home.length() > 1.0 else Vector2.ZERO, yaw, 0)
	var gap := _flat(foes[target] - at)
	var aim := atan2(gap.x, gap.y)
	if busy:
		return Intent.create(0, Vector2.ZERO, aim, 0)
	_pause = maxi(0, _pause - 1)
	if gap.length() > _comfort():
		# Runs while far, stalks while catching its breath.
		var hurry := 1.0 if _pause == 0 else behaviour.stalk_speed
		return Intent.create(0, gap.normalized() * hurry, aim, 0)
	if _pause == 0:
		_pause = _random.randi_range(behaviour.min_pause, behaviour.max_pause)
		_pause = roundi(_pause * rests)
		_side = 1.0 if _random.randf() < 0.5 else -1.0
		var blow := Intent.ATTACK
		if behaviour.skill_share > 0.0 and _random.randf() < behaviour.skill_share:
			blow |= Intent.FIRST_SKILL
		return Intent.create(0, Vector2.ZERO, aim, blow)
	var way := gap.normalized().orthogonal() * _side
	if gap.length() < behaviour.keep_away:
		# Backs off along a curve, so that chasing it straight does not corner it.
		way = -gap.normalized().rotated(0.6 * _side)
	elif gap.length() < behaviour.too_close:
		way = -gap.normalized()
	return Intent.create(0, way * behaviour.stalk_speed, aim, 0)


## How near it wants to be: in reach to attack, a little beyond its distance to rest.
func _comfort() -> float:
	if _pause == 0 and arm > 0.0:
		return arm
	if _pause == 0 or behaviour.keep_away == 0.0:
		return behaviour.attack_distance
	return maxf(behaviour.attack_distance, behaviour.keep_away + 1.0)


func _choose(at: Vector3, foes: Array[Vector3], current: int) -> int:
	var follows := maxf(behaviour.give_up_distance, FOLLOWS_ROUSED if _roused > 0 else 0.0)
	if current >= 0 and _flat(foes[current] - at).length() < follows:
		return current
	var best := -1
	var nearest := behaviour.sight
	for index in foes.size():
		var distance := _flat(foes[index] - at).length()
		if distance < nearest:
			nearest = distance
			best = index
	return best


func _flat(gap: Vector3) -> Vector2:
	return Vector2(gap.x, gap.z)
