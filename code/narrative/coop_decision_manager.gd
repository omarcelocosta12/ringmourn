class_name CoopDecisionManager
extends RefCounted
## One group vote at a time. Most votes wins; the host settles a tie among the tied options.
## Alone, the only voter is the host, so a decision is settled at once.

signal resolved(decision: String, option: String)
signal tied(decision: String, options: Array[String])

var decision := ""
var options: Array[String] = []
var seconds_left := 0.0

var _host := ""
var _voters: Array[String] = []
var _votes: Dictionary[String, String] = {}
var _host_must_choose := false


func is_open() -> bool:
	return decision != ""


func open(
	id: String, among: Array[String], voters: Array[String], host: String, seconds: float
) -> bool:
	if is_open() or among.is_empty() or not voters.has(host):
		return false
	decision = id
	options = among.duplicate()
	seconds_left = seconds
	_voters = voters.duplicate()
	_host = host
	_votes.clear()
	_host_must_choose = false
	return true


## A player may change their mind until everybody has voted.
func vote(player: String, option: String) -> bool:
	if not is_open() or not _voters.has(player) or not options.has(option):
		return false
	if _host_must_choose:
		if player != _host:
			return false
		_resolve(option)
		return true
	_votes[player] = option
	_count_if_complete()
	return true


## Somebody left: the vote no longer waits for them, nor counts them.
func remove_voter(player: String) -> void:
	_voters.erase(player)
	_votes.erase(player)
	if is_open() and not _host_must_choose:
		_count_if_complete()


func step(delta: float) -> void:
	if not is_open() or _host_must_choose:
		return
	seconds_left = maxf(0.0, seconds_left - delta)
	if seconds_left == 0.0:
		_count()


func _count_if_complete() -> void:
	if not _voters.is_empty() and _votes.size() == _voters.size():
		_count()


func _count() -> void:
	var most := 0
	var leading: Array[String] = []
	for option in options:
		var count := _votes.values().count(option)
		if count > most:
			most = count
			leading = [option]
		elif count == most:
			leading.append(option)
	if leading.size() == 1:
		_resolve(leading[0])
		return
	options = leading
	_host_must_choose = true
	tied.emit(decision, leading)


func _resolve(option: String) -> void:
	var settled := decision
	decision = ""
	resolved.emit(settled, option)
