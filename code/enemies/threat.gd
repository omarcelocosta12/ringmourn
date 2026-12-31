class_name Threat
extends RefCounted
## How much each opponent has angered a monster. It goes after whoever has most, and does not turn
## for a trifle: somebody else has to pass whoever it is after by a clear margin.

const MARGIN := 1.1

var _by: Dictionary[int, float] = {}


func add(who: int, amount: float) -> void:
	_by[who] = _by.get(who, 0.0) + amount


## Straight to the top, past the margin.
func taunt(who: int) -> void:
	var most := 1.0
	for other: float in _by.values():
		most = maxf(most, other)
	_by[who] = most * MARGIN + 1.0


func of(who: int) -> float:
	return _by.get(who, 0.0)


## Who to go after, when it is after `current` now.
func choose(current: int) -> int:
	var best := current
	var bar: float = of(current) * MARGIN
	for who in _by:
		if who != current and _by[who] > bar:
			best = who
			bar = _by[who]
	return best


func forget() -> void:
	_by.clear()
