class_name Patrol
extends RefCounted
## The round a monster walks while nobody is near. Pure: it only knows points and time.
## Members of a pack share the round, each a little to its own side, so they keep together.

const POINTS := 7
## In a tight place the round draws in.
const DRAWS_IN := [1.0, 0.7, 0.45]
const NEAR := 0.7
## Of the pace it stalks with: nobody is being hunted.
const PACE := 0.7
const SHORTEST_REST := 100  # ticks
const LONGEST_REST := 330
## Without getting nearer for this long, something is in the way: on to the next point.
const GIVES_UP_AFTER := 90
const ENOUGH := 0.02

var stops: Array[Vector3] = []
var rests: Array[int] = []
var aside := Vector3.ZERO

var _next := 0
var _rest := 0
var _nearest := INF
var _stuck := 0


## `open` says whether a whole step from one place to another can be walked. Points it refuses
## are left out; with fewer than two there is no round, and the monster stands as before.
static func around(
	home: Vector3, reach: float, random: RandomNumberGenerator, open: Callable
) -> Patrol:
	var round_trip := Patrol.new()
	var turn := random.randf() * TAU
	var way := 1.0 if random.randf() < 0.5 else -1.0
	var last := home
	for index in POINTS:
		var angle := turn + way * TAU * index / POINTS + random.randf_range(-0.3, 0.3)
		var out := Vector3(sin(angle), 0, cos(angle)) * reach * random.randf_range(0.75, 1.0)
		var rest := random.randi_range(SHORTEST_REST, LONGEST_REST)
		for share: float in DRAWS_IN:
			if open.call(last, home + out * share):
				last = home + out * share
				round_trip.stops.append(last)
				round_trip.rests.append(rest)
				break
	while round_trip.stops.size() > 1 and not open.call(last, round_trip.stops[0]):
		round_trip.stops.pop_back()  # the way back to the start has to be open as well
		round_trip.rests.pop_back()
		last = round_trip.stops.back()
	return round_trip


## The same round for another of the pack.
func beside(offset: Vector3) -> Patrol:
	var other := Patrol.new()
	other.stops = stops
	other.rests = rests
	other.aside = offset
	return other


func is_walked() -> bool:
	return stops.size() > 1


## Where to go in this tick, as a direction of length 0 or 1.
func step(at: Vector3) -> Vector2:
	if _rest > 0:
		_rest -= 1
		return Vector2.ZERO
	var gap := stops[_next] + aside - at
	var away := Vector2(gap.x, gap.z)
	if away.length() < NEAR or _is_stuck(away.length()):
		_rest = rests[_next]
		_next = (_next + 1) % stops.size()
		_nearest = INF
		_stuck = 0
		return Vector2.ZERO
	return away.normalized()


func _is_stuck(away: float) -> bool:
	if away < _nearest - ENOUGH:
		_nearest = away
		_stuck = 0
	else:
		_stuck += 1
	return _stuck > GIVES_UP_AFTER
