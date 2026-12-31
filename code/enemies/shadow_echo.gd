class_name ShadowEcho
extends RefCounted
## When the second shadow bites, counted in ticks. Pure: it is only told what the wolf is doing.
## Stopping the wolf before it bites stops both; after that the shadow is already on its way.

const BEHIND := 34

## Ticks into its own blow, or -1.
var ticks := -1

var _due := -1
var _owed := false


## Call once a tick.
func step(wolf: ActionState, own: AttackDefinition, wolfs: AttackDefinition) -> void:
	if wolf.kind == ActionState.Kind.DEAD:
		_due = -1
		ticks = -1
		return
	var attacks := wolf.kind == ActionState.Kind.ATTACK
	if attacks and not _owed:
		_due = BEHIND
	elif not attacks and _owed and ticks < wolfs.hit_tick - BEHIND:
		_due = -1
		ticks = -1
	_owed = attacks and wolf.ticks < wolfs.hit_tick or (attacks and _owed)
	if ticks >= 0:
		ticks += 1
		if ticks >= own.duration:
			ticks = -1
	if _due >= 0:
		_due -= 1
		if _due < 0:
			ticks = 0


func bites_now(own: AttackDefinition) -> bool:
	return ticks == own.hit_tick
