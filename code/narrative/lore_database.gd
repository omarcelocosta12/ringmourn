class_name LoreDatabase
extends RefCounted
## Every story file, read once and checked. Whatever else reads the story may trust its IDs.

const FOLDER := "res://data/narrative/"
const FILES := [
	"world",
	"characters",
	"factions",
	"lore",
	"quests",
	"decisions",
	"dialogues",
	"objects",
	"endings"
]
## Word -> what its value is. A table name is an ID in that table; "" is free text.
const CONDITIONS := {
	"flag": [""],
	"not_flag": [""],
	"my_flag": [""],
	"quest_done": ["quests"],
	"quest_active": ["quests"],
	"stage": ["quests", 0],
	"class": ["classes"],
	"lore": ["lore"],
	"relationship": ["characters", 0],
	"reputation": ["factions", 0],
	"decided": ["decisions", "option"],
}
const EFFECTS := {
	"flag": [""],
	"my_flag": [""],
	"lore": ["lore"],
	"start_quest": ["quests"],
	"chapter": ["chapters"],
	"relationship": ["characters", 0],
	"reputation": ["factions", 0],
	"trade": [""],
}

## Effects that may come again without harm: what is stepped on or struck can be so many times.
const MARKS := {
	"flag": [""],
	"my_flag": [""],
	"lore": ["lore"],
	"start_quest": ["quests"],
}
## What an object may do -> the effects it may have. Those of ONCE never come twice.
const EVENTS := {
	"on_enter": MARKS,
	"on_hit": MARKS,
	"on_take": MARKS,
	"on_away": MARKS,
	"on_hurt": MARKS,
	"on_unmask": MARKS,
	"on_fit": EFFECTS,
	"on_clear": EFFECTS
}
const ONCE := ["on_fit", "on_clear"]
const OBJECT_FIELDS := [
	"if",
	"prompt",
	"item",
	"fits",
	"foes",
	"calm",
	"hold",
	"echo",
	"leads_to",
	"on_block",
	"leaves",
	"walk",
	"rhythm"
]
## What only makes sense beside the foes of an encounter.
const OF_FOES := ["on_block", "on_hurt", "on_unmask", "leaves"]
## An object is at most one of these.
const ROLES := ["foes", "hold", "echo", "leads_to", "walk", "rhythm"]
const LEG_FIELDS := ["if", "done", "alone"]
## The monsters the story may name. World has a scene for each.
const FOES := [
	"rootbound",
	"gnawer",
	"mourner",
	"masked_gnawer",
	"grieving_mourner",
	"root_guard",
	"watch_stone",
	"watcher",
	"gnawer_pup",
	"two_shadows",
	"hedge_boar",
	"ninth_door",
	"ring_jackdaw",
	"root_sprout",
	"repeated_stag",
	"stag_copy",
	"bark_bear"
]
## Places a quest may name before their scene exists. Take them out as they enter `Places`.
const PLACES_TO_COME := ["orvelune"]

var tables: Dictionary[String, Dictionary] = {}
var problems := PackedStringArray()

var _flags_set: Dictionary[String, bool] = {}


static func from_files(folder := FOLDER) -> LoreDatabase:
	var all := {}
	var unreadable := PackedStringArray()
	for file: String in FILES:
		var content: Variant = JSON.parse_string(
			FileAccess.get_file_as_string(folder + file + ".json")
		)
		if content is Dictionary:
			all.merge(content)
		else:
			unreadable.append("%s.json cannot be read" % file)
	var database := LoreDatabase.new(all)
	database.problems.append_array(unreadable)
	return database


func _init(content: Dictionary) -> void:
	for table: String in [
		"classes",
		"regions",
		"chapters",
		"characters",
		"factions",
		"ranks",
		"lore",
		"quests",
		"decisions",
		"dialogues",
		"objects",
		"endings"
	]:
		tables[table] = content.get(table, {})
	_check()


func has(table: String, id: String) -> bool:
	return tables[table].has(id)


func entry(table: String, id: String) -> Dictionary:
	return tables[table].get(id, {})


func name_of(table: String, id: String) -> String:
	return entry(table, id).get("name", id)


# --- Checks ------------------------------------------------------------------


func _check() -> void:
	for id: String in tables.lore:
		_need_text(tables.lore[id], ["title", "text"], "lore " + id)
		for variant: Dictionary in tables.lore[id].get("variants", []):
			_need_text(variant, ["text"], "lore " + id)
			_check_words(variant.get("if", []), CONDITIONS, "lore " + id)
	for id: String in tables.dialogues:
		_check_dialogue(tables.dialogues[id], "dialogue " + id)
	for id: String in tables.decisions:
		var decision: Dictionary = tables.decisions[id]
		if decision.get("options", {}).size() < 2:
			_report("decision " + id, "needs two options")
		for option: String in decision.get("options", {}):
			var where := "decision %s, %s" % [id, option]
			_need_text(decision.options[option], ["text"], where)
			_check_words(decision.options[option].get("effects", []), EFFECTS, where)
	for id: String in tables.endings:
		_check_words(tables.endings[id].get("requires", []), CONDITIONS, "ending " + id)
	for id: String in tables.objects:
		_check_object(tables.objects[id], "object " + id)
	for id: String in tables.quests:
		_check_words(tables.quests[id].get("rewards", []), EFFECTS, "quest " + id)
	# Last: by now every flag the story can raise is known.
	for id: String in tables.quests:
		_check_quest(tables.quests[id], "quest " + id)


func _check_dialogue(dialogue: Dictionary, where: String) -> void:
	_need_text(dialogue, ["prompt"], where)
	var nodes: Dictionary = dialogue.get("nodes", {})
	var entries: Array = dialogue.get("entries", [])
	if entries.is_empty() or entries[-1].has("if"):
		_report(where, "the last entry must have no condition")
	var waiting: Array = []
	for start: Dictionary in entries:
		_check_words(start.get("if", []), CONDITIONS, where)
		waiting.append(start.get("node", ""))
	var reached := {}
	while not waiting.is_empty():
		var id: String = waiting.pop_back()
		if reached.has(id):
			continue
		reached[id] = true
		if not nodes.has(id):
			_report(where, "there is no node '%s'" % id)
			continue
		var node: Dictionary = nodes[id]
		_check_node(node, "%s, node %s" % [where, id])
		for step: Dictionary in [node] + node.get("choices", []):
			if step.has("next"):
				waiting.append(step.next)
	for id: String in nodes:
		if not reached.has(id):
			_report(where, "nothing leads to node '%s'" % id)


func _check_node(node: Dictionary, where: String) -> void:
	_need_text(node, ["text"], where)
	if node.has("speaker") and not has("characters", node.speaker):
		_report(where, "unknown speaker '%s'" % node.speaker)
	for variant: Dictionary in node.get("variants", []):
		_need_text(variant, ["text"], where)
		_check_words(variant.get("if", []), CONDITIONS, where)
	_check_words(node.get("effects", []), EFFECTS, where)
	var always := false
	for choice: Dictionary in node.get("choices", []):
		_check_words(choice.get("if", []), CONDITIONS, where)
		_check_words(choice.get("effects", []), EFFECTS, where)
		if choice.has("vote"):
			_check_words([{"decided": choice.vote}], CONDITIONS, where)
		else:
			_need_text(choice, ["text"], where)
		always = always or not choice.has("if")
	if node.has("choices") and not always:
		_report(where, "every choice has a condition: the player could be stuck")


func _check_object(object: Dictionary, where: String) -> void:
	for field: String in object:
		if not OBJECT_FIELDS.has(field) and not EVENTS.has(field):
			_report(where, "unknown field '%s'" % field)
	_check_words(object.get("if", []), CONDITIONS, where)
	for event: String in EVENTS:
		_check_words(object.get(event, []), EVENTS[event], where)
	if object.has("item") or object.has("fits"):
		_need_text(object, ["prompt"], where)
	if object.has("fits"):
		_need_flag(object, "on_fit", where)
		var things := tables.objects.values()
		if not things.any(func(o: Dictionary) -> bool: return o.get("item") == object.fits):
			_report(where, "nothing is a '%s'" % object.fits)
	if object.has("foes"):
		_need_flag(object, "on_clear", where)
		_need_some(object, "foes", where)
		for foe: String in object.foes:
			_need_foe(foe, where)
	_check_of_foes(object, where)
	if object.has("hold"):
		_need_flag(object, "on_clear", where)
		_check_hold(object.hold, where)
	if object.has("echo"):
		_need_flag(object, "on_clear", where)
		_check_seconds(object.echo, "echo", where)
	if object.has("rhythm"):
		_need_flag(object, "on_clear", where)
	if object.has("walk"):
		_need_some(object, "walk", where)
		for leg: Dictionary in object.walk:
			_check_leg(leg, where)
	if object.has("leads_to"):
		_check_way(object.leads_to, where)
	var roles := ROLES.filter(func(role: String) -> bool: return object.has(role))
	if roles.size() > 1 or (object.has("leads_to") and (object.has("item") or object.has("fits"))):
		_report(where, "does too many things: %s" % ", ".join(roles))


## What happens to the foes happens once, so each step has to leave a flag behind.
func _check_of_foes(object: Dictionary, where: String) -> void:
	for field: String in OF_FOES:
		if object.has(field) and not object.has("foes"):
			_report(where, "'%s' needs foes" % field)
	for event: String in ["on_hurt", "on_unmask"]:
		if object.has(event):
			_need_flag(object, event, where)
	for effects: Array in object.get("on_block", []):
		_check_words(effects, MARKS, where)
		_need_flag({"on_block": effects}, "on_block", where)
	if object.has("leaves") and not has("objects", object.leaves):
		_report(where, "leaves unknown object '%s'" % object.leaves)


## Each stretch leaves a flag, so that a campaign opened later goes on from there.
func _check_leg(leg: Dictionary, where: String) -> void:
	for field: String in leg:
		if not LEG_FIELDS.has(field):
			_report(where, "unknown field '%s' in 'walk'" % field)
	_check_words(leg.get("if", []), CONDITIONS, where)
	_check_words(leg.get("done", []), MARKS, where)
	_need_flag(leg, "done", where)


func _check_hold(hold: Dictionary, where: String) -> void:
	_check_seconds(hold, "hold", where)
	var groups: Array = hold.get("foes", [])
	if groups.is_empty():
		_report(where, "'hold' has no foes")
	for group: Array in groups:
		if group.is_empty():
			_report(where, "'hold' has an empty group")
		for foe: String in group:
			_need_foe(foe, where)


func _check_seconds(entry: Dictionary, role: String, where: String) -> void:
	var seconds: Variant = entry.get("seconds")
	if not (seconds is float or seconds is int) or seconds <= 0:
		_report(where, "'%s' needs seconds" % role)


## [place, entry]
func _check_way(way: Variant, where: String) -> void:
	if not way is Array or way.size() != 2:
		_report(where, "'leads_to' needs a place and an entry")
	elif _need_place(way[0], where) and not Places.entries_of(way[0]).has(way[1]):
		_report(where, "'%s' has no entry '%s'" % way)


func _need_place(place: String, where: String) -> bool:
	if not Places.has(place):
		_report(where, "unknown place '%s'" % place)
	return Places.has(place)


## What happens once is remembered by the flag it sets.
func _need_flag(object: Dictionary, event: String, where: String) -> void:
	if not object.get(event, []).any(func(e: Dictionary) -> bool: return e.has("flag")):
		_report(where, "'%s' must set a flag" % event)


func _need_some(item: Dictionary, field: String, where: String) -> void:
	if item[field].is_empty():
		_report(where, "'%s' is empty" % field)


func _need_foe(foe: String, where: String) -> void:
	if not FOES.has(foe):
		_report(where, "unknown foe '%s'" % foe)


func _check_quest(quest: Dictionary, where: String) -> void:
	_need_text(quest, ["title"], where)
	if quest.get("scope") not in ["shared", "personal"]:
		_report(where, "scope must be shared or personal")
	if quest.has("class") and not has("classes", quest.class):
		_report(where, "unknown class '%s'" % quest.class)
	if not has("chapters", str(int(quest.get("chapter", 0)))):
		_report(where, "unknown chapter")
	if quest.get("stages", []).is_empty():
		_report(where, "has no stages")
	for stage: Dictionary in quest.get("stages", []):
		_need_text(stage, ["text"], where)
		var target: String = stage.get("where", "monsters")
		if target != "monsters" and not has("dialogues", target) and not has("objects", target):
			_report(where, "points at unknown place '%s'" % target)
		if not PLACES_TO_COME.has(stage.get("place", "")):
			_need_place(stage.get("place", Places.DEFAULT), where)
		_check_goal(stage.get("until", {}), where)


func _check_goal(goal: Dictionary, where: String) -> void:
	for list: String in ["flags", "my_flags"]:
		if goal.has(list):
			_need_some(goal, list, where)
	if goal.has("defeat"):
		_need_foe(goal.defeat[0], where)
	var flags: Array = goal.get("flags", goal.get("my_flags", []))
	if goal.has("flag"):
		flags = [goal.flag]
	for flag: String in flags:
		if not _flags_set.has(flag):
			_report(where, "waits for '%s', which nothing sets" % flag)
	if goal.has("decided") and not has("decisions", goal.decided):
		_report(where, "waits for unknown decision '%s'" % goal.decided)
	if goal.size() != 1 or goal.keys()[0] not in ["flag", "flags", "my_flags", "decided", "defeat"]:
		_report(where, "a stage needs exactly one known goal")


## Conditions and effects share one shape: {"word": value} or {"word": [value, value]}.
func _check_words(list: Array, vocabulary: Dictionary, where: String) -> void:
	for item: Dictionary in list:
		for word: String in item:
			if not vocabulary.has(word):
				_report(where, "unknown word '%s'" % word)
				continue
			var kinds: Array = vocabulary[word]
			var values: Array = item[word] if item[word] is Array else [item[word]]
			if values.size() != kinds.size():
				_report(where, "'%s' needs %d values" % [word, kinds.size()])
				continue
			_check_values(word, kinds, values, where)
			if vocabulary != CONDITIONS and word in ["flag", "my_flag"]:
				_flags_set[values[0]] = true


func _check_values(word: String, kinds: Array, values: Array, where: String) -> void:
	for index in kinds.size():
		var kind: Variant = kinds[index]
		var value: Variant = values[index]
		if kind is int:
			if not (value is float or value is int):
				_report(where, "'%s' needs a number" % word)
		elif kind == "option":
			if not entry("decisions", str(values[0])).get("options", {}).has(value):
				_report(where, "'%s' is not an option of '%s'" % [value, values[0]])
		elif kind != "" and not has(kind, str(value)):
			_report(where, "'%s' is not in %s" % [value, kind])


func _need_text(item: Dictionary, fields: Array, where: String) -> void:
	for field: String in fields:
		if str(item.get(field, "")).strip_edges().is_empty():
			_report(where, "has no %s" % field)


func _report(where: String, what: String) -> void:
	problems.append("%s: %s" % [where, what])
