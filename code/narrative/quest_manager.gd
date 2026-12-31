class_name QuestManager
extends RefCounted
## Which quests are running and how far. Shared ones belong to the group, personal ones to a player.

signal started(quest: String, owner: String)
signal advanced(quest: String, owner: String)
signal completed(quest: String, owner: String)

const GROUP := "group"

## Owner -> quest -> {"stage": int, "count": int}
var active: Dictionary[String, Dictionary] = {}
## Owner -> finished quests. Everybody present is also credited with a shared quest.
var done: Dictionary[String, Array] = {}

var _database: LoreDatabase


func _init(database: LoreDatabase) -> void:
	_database = database


func start(quest: String, player: String) -> bool:
	if not _database.has("quests", quest):
		return false
	var owner := owner_of(quest, player)
	if is_active(quest, player) or is_done(quest, player):
		return false
	active.get_or_add(owner, {})[quest] = {"stage": 0, "count": 0}
	started.emit(quest, owner)
	return true


func owner_of(quest: String, player: String) -> String:
	return player if _database.entry("quests", quest).scope == "personal" else GROUP


func is_active(quest: String, player: String) -> bool:
	return active.get(owner_of(quest, player), {}).has(quest)


func is_done(quest: String, player: String) -> bool:
	return done.get(owner_of(quest, player), []).has(quest)


## -1 when it is not running.
func stage_of(quest: String, player: String) -> int:
	return active.get(owner_of(quest, player), {}).get(quest, {}).get("stage", -1)


## What the journal shows to this player: the group's quests first.
func running_for(player: String) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for owner in [GROUP, player]:
		for id: String in active.get(owner, {}):
			var quest := _database.entry("quests", id)
			var stage: Dictionary = quest.stages[active[owner][id].stage]
			list.append(
				{
					"id": id,
					"title": quest.title,
					"text": stage.text,
					"where": stage.get("where", ""),
					"place": stage.get("place", Places.DEFAULT if stage.has("where") else "")
				}
			)
	return list


## The quests that those already finished lead to. Starting them again does nothing, so a
## campaign that ended a quest before it led anywhere picks up the story from there.
func follow_ups(player: String) -> Array[Dictionary]:
	var starts: Array[Dictionary] = []
	for quest: String in done.get(GROUP, []) + done.get(player, []):
		for reward: Dictionary in _database.entry("quests", quest).get("rewards", []):
			if reward.has("start_quest"):
				starts.append({"start_quest": reward.start_quest})
	return starts


func count_defeat(kind: String) -> void:
	for owner in active:
		for id: String in active[owner]:
			var goal := _goal(owner, id)
			if goal.has("defeat") and goal.defeat[0] == kind:
				active[owner][id].count += 1


## What some quest is waiting to see fall, or "".
func awaited_foe() -> String:
	for owner in active:
		for id: String in active[owner]:
			var goal := _goal(owner, id)
			if goal.has("defeat") and active[owner][id].count < int(goal.defeat[1]):
				return goal.defeat[0]
	return ""


## Moves on every quest whose goal is met. Returns the rewards of those that ended.
func settle(world: WorldStateManager, present: Array[String]) -> Array[Dictionary]:
	var rewards: Array[Dictionary] = []
	for owner: String in active.keys():
		for id: String in active[owner].keys():
			while active[owner].has(id) and _is_met(owner, id, world):
				_move_on(owner, id, present, rewards)
	return rewards


func _move_on(
	owner: String, id: String, present: Array[String], rewards: Array[Dictionary]
) -> void:
	var quest := _database.entry("quests", id)
	var next: int = active[owner][id].stage + 1
	if next < quest.stages.size():
		active[owner][id] = {"stage": next, "count": 0}
		advanced.emit(id, owner)
		return
	active[owner].erase(id)
	done.get_or_add(owner, []).append(id)
	if owner == GROUP:
		for player in present:
			done.get_or_add(player, []).append(id)
	rewards.append({"owner": owner, "effects": quest.get("rewards", [])})
	completed.emit(id, owner)


func _goal(owner: String, id: String) -> Dictionary:
	return _database.entry("quests", id).stages[active[owner][id].stage].until


func _is_met(owner: String, id: String, world: WorldStateManager) -> bool:
	var goal := _goal(owner, id)
	if goal.has("flag"):
		return world.flags.has(goal.flag)
	if goal.has("flags"):
		return world.flags.has_all(goal.flags)
	if goal.has("my_flags"):
		return goal.my_flags.all(func(f: String) -> bool: return world.has_personal(owner, f))
	if goal.has("decided"):
		return world.decisions.has(goal.decided)
	return active[owner][id].count >= int(goal.defeat[1])


func pack() -> Dictionary:
	return {"active": active.duplicate(true), "done": done.duplicate(true)}


func unpack(state: Dictionary) -> void:
	var running: Dictionary = state.get("active", {})
	for owner: String in running:
		for id: String in running[owner]:
			var saved: Dictionary = running[owner][id]
			var stages: int = _database.entry("quests", id).get("stages", []).size()
			if stages > 0:
				var stage := clampi(int(saved.get("stage", 0)), 0, stages - 1)
				active.get_or_add(owner, {})[id] = {
					"stage": stage, "count": maxi(0, int(saved.get("count", 0)))
				}
	var ended: Dictionary = state.get("done", {})
	for owner: String in ended:
		for id: Variant in ended[owner]:
			if _database.has("quests", str(id)):
				done.get_or_add(owner, []).append(str(id))
