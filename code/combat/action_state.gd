class_name ActionState
extends RefCounted
## What an actor is doing right now. Pure and counted in ticks, so the host and a predicting
## client that receive the same intents always agree.

enum Kind { FREE, ATTACK, BLOCK, STAGGER, DEAD, SKILL, DODGE }

## A roll, in ticks: how long it lasts, when nothing can touch it, from when a blow may cut it
## short, and how long until the next one.
const DODGE_TICKS := 28
const UNTOUCHABLE := Vector2i(1, 18)
const DODGE_OPENS := 20
const CATCHES_BREATH := 24
const WHOLE_POINT := 600

var kind := Kind.FREE
var ticks := 0
## Index of the attack or skill in progress, or how long the stagger lasts.
var detail := 0
var queued := false
## Ticks until each skill is ready again.
var cooldowns := PackedInt32Array()
## Ticks of protection left.
var ward := 0
## Ticks until it can roll again.
var winded := 0
## What skills are paid with, and what is gathered towards the next point: tenths of a
## point a second, one tick at a time.
var power := 100
var most_power := 100
var power_per_second := 0.0
var _gathered := 0


## `wants_skill` is an index into `skills`, or -1.
func step(
	wants_attack: bool,
	wants_block: bool,
	attacks: Array[AttackDefinition],
	wants_skill := -1,
	skills: Array[SkillDefinition] = [],
	wants_dodge := false
) -> void:
	ticks += 1
	winded = maxi(0, winded - 1)
	ward = maxi(0, ward - 1)
	_gathered += roundi(power_per_second * 10.0)
	gain(_gathered / WHOLE_POINT)
	_gathered %= WHOLE_POINT
	cooldowns.resize(skills.size())
	for index in cooldowns.size():
		cooldowns[index] = maxi(0, cooldowns[index] - 1)
	var casts := wants_skill >= 0 and wants_skill < skills.size() and may_cast(wants_skill, skills)
	if wants_dodge and winded == 0 and _may_dodge(attacks, skills):
		winded = DODGE_TICKS + CATCHES_BREATH
		_enter(Kind.DODGE)
		return
	match kind:
		Kind.DODGE:
			if ticks >= DODGE_OPENS and casts:
				_cast(wants_skill, skills)
			elif ticks >= DODGE_OPENS and wants_attack and not attacks.is_empty():
				_enter(Kind.ATTACK, 0)
			elif ticks >= DODGE_TICKS:
				_enter(Kind.FREE)
		Kind.FREE, Kind.BLOCK:
			if casts:
				_cast(wants_skill, skills)
			elif wants_attack and not attacks.is_empty():
				_enter(Kind.ATTACK, 0)
			elif wants_block != (kind == Kind.BLOCK):
				_enter(Kind.BLOCK if wants_block else Kind.FREE)
		Kind.ATTACK:
			var attack := attacks[detail]
			queued = queued or (wants_attack and ticks > attack.hit_tick)
			if ticks >= attack.chain_tick and casts:
				_cast(wants_skill, skills)
			elif ticks >= attack.chain_tick and queued:
				_enter(Kind.ATTACK, (detail + 1) % attacks.size())
			elif ticks >= attack.chain_tick and wants_block:
				_enter(Kind.BLOCK)
			elif ticks >= attack.duration:
				_enter(Kind.FREE)
		Kind.SKILL:
			if casts and ticks >= skills[detail].chain_tick:
				_cast(wants_skill, skills)
			else:
				_step_skill(wants_attack, wants_block, skills)
		Kind.STAGGER:
			if ticks >= detail:
				_enter(Kind.FREE)


## Out of a swing only once the blow has fallen: rolling is not a way to take it back.
func _may_dodge(attacks: Array[AttackDefinition], skills: Array[SkillDefinition]) -> bool:
	var move := move_from(attacks, skills)
	if move:
		return ticks > move.hit_tick
	return kind == Kind.FREE or kind == Kind.BLOCK


func is_untouchable() -> bool:
	return kind == Kind.DODGE and ticks >= UNTOUCHABLE.x and ticks <= UNTOUCHABLE.y


func _step_skill(wants_attack: bool, wants_block: bool, skills: Array[SkillDefinition]) -> void:
	var skill := skills[detail]
	if ticks == skill.hit_tick and skill.ward_ticks > 0:
		ward = skill.ward_ticks
	if ticks >= skill.chain_tick and wants_attack:
		_enter(Kind.ATTACK, 0)
	elif ticks >= skill.chain_tick and wants_block:
		_enter(Kind.BLOCK)
	elif ticks >= skill.duration:
		_enter(Kind.FREE)


func gain(amount: int) -> void:
	power = mini(most_power, power + amount)


## Rested enough and paid for. Not whether this is the moment for it.
func may_cast(index: int, skills: Array[SkillDefinition]) -> bool:
	var rested := index >= cooldowns.size() or cooldowns[index] == 0
	return rested and power >= skills[index].cost


## At once, whatever it was doing and whether or not it was ready.
func cast(index: int, skills: Array[SkillDefinition]) -> void:
	cooldowns.resize(skills.size())
	_cast(index, skills)


func _cast(index: int, skills: Array[SkillDefinition]) -> void:
	cooldowns[index] = skills[index].cooldown_ticks
	power = maxi(0, power - skills[index].cost)
	_enter(Kind.SKILL, index)


## The attack or skill in progress, or null.
func move_from(
	attacks: Array[AttackDefinition], skills: Array[SkillDefinition] = []
) -> AttackDefinition:
	match kind:
		Kind.ATTACK:
			return attacks[detail]
		Kind.SKILL:
			return skills[detail]
	return null


func stagger(duration: int) -> void:
	if kind != Kind.DEAD and duration > 0:
		_enter(Kind.STAGGER, duration)


func die() -> void:
	ward = 0
	_enter(Kind.DEAD)


func reset() -> void:
	_enter(Kind.FREE)


func strikes_now(attacks: Array[AttackDefinition], skills: Array[SkillDefinition] = []) -> bool:
	var move := move_from(attacks, skills)
	return move != null and ticks == move.hit_tick


func pack() -> PackedInt32Array:
	var data := PackedInt32Array([kind, ticks, detail, int(queued), ward, winded, power, _gathered])
	data.append_array(cooldowns)
	return data


func unpack(data: PackedInt32Array) -> void:
	kind = data[0] as Kind
	ticks = data[1]
	detail = data[2]
	queued = data[3] == 1
	ward = data[4]
	winded = data[5]
	power = data[6]
	_gathered = data[7]
	cooldowns = data.slice(8)


func _enter(next: Kind, next_detail: int = 0) -> void:
	kind = next
	ticks = 0
	detail = next_detail
	queued = false
