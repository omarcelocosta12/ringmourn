class_name ValePacks
extends Node
## Host only. Who lives where in the Vale. A pack is only there while somebody could meet it, and
## once beaten stays away for a while; nobody ever comes or goes in sight.

const EVERY := 0.4
const WAKES := 62.0
const SLEEPS := 84.0
const NOT_IN_SIGHT := 48.0
const APART := 1.7
const COMES_BACK_AFTER := 300.0
## These walk a round while nobody is near. The others have a reason to stay where they are.
const WALKERS := ["gnawer", "rootbound", "mourner"]
const ROUND := 5.5
const ALONE := 0.6

## Tests of the story turn this on, to walk the Vale undisturbed.
static var asleep := false

var _world: Vale
var _packs: Array[Dictionary] = []
var _since := 0.0
var _clock := 0.0


## Each pack: where it lives, who is in it, who of them is here, and when it may be back.
func begin(world: Vale) -> void:
	_world = world
	for pack: Array in world.plan.packs:
		var at := ValePlan.to_ground(Vector2(pack[0], pack[1]))
		var ends: Array = pack[3] if pack.size() > 3 else []
		_packs.append(
			{
				"at": Vector3(at.x, world.land.swell_at(at), at.y),
				"kinds": pack[2],
				"ends": ends,
				"here": [],
				"back": 0.0
			}
		)


func _physics_process(delta: float) -> void:
	_clock += delta
	_since += delta
	if asleep or _since < EVERY or not is_instance_valid(_world.hud.player):
		return
	_since = 0.0
	for pack in _packs:
		_look_at(pack, _world.hud.player.position.distance_to(pack.at))


func _look_at(pack: Dictionary, away: float) -> void:
	if pack.here.is_empty():
		# Right after opening a campaign there is nobody to surprise yet.
		if away < WAKES and (away > NOT_IN_SIGHT or _clock < 2.0) and _clock >= pack.back:
			if not _world.has_happened(pack.ends):
				_wake(pack)
		return
	pack.here = pack.here.filter(_stands)
	if pack.here.is_empty():
		pack.back = maxf(pack.back, _clock + COMES_BACK_AFTER)
	elif away > SLEEPS and pack.here.all(_is_far):
		for foe: Enemy in pack.here:
			foe.queue_free()
		pack.here = []


func _wake(pack: Dictionary) -> void:
	var patrol := round_of(_world.plan, _world.land, pack.at, pack.kinds)
	for index: int in pack.kinds.size():
		var side := _beside(index, pack.kinds.size())
		var at: Vector3 = pack.at + (side if pack.kinds.size() > 1 else Vector3.ZERO)
		var foe := _world.add_enemy(_world.free_spot(at), pack.kinds[index])
		pack.here.append(foe)
		if patrol:
			foe.walk_round(patrol.beside(foe.position - pack.at))
		if pack.ends:
			foe.died.connect(_end.bind(pack))


## The round of a pack, always the same one, or null when somebody in it does not walk.
static func round_of(plan: ValePlan, land: ValeLand, home: Vector3, kinds: Array) -> Patrol:
	if not kinds.all(func(kind: String) -> bool: return kind in WALKERS):
		return null
	var random := RandomNumberGenerator.new()
	random.seed = hash(home * Vector3(1, 0, 1))
	var room := APART if kinds.size() > 1 else ALONE
	var calm := minf(ValeTravels.FOES_NEAR, _to_stone(plan, home))
	var open := func(from: Vector3, to: Vector3) -> bool:
		return _to_stone(plan, to) >= calm - 0.01 and _is_open(from, to, land, room)
	return Patrol.around(home, ROUND, random, open)


## A round never takes them nearer to where heroes rest and arrive than they already live.
static func _to_stone(plan: ValePlan, at: Vector3) -> float:
	var spot := ValePlan.to_screen(Vector2(at.x, at.z))
	var nearest := INF
	for stone: Array in plan.stones.values():
		nearest = minf(nearest, spot.distance_to(plan.spot_in(stone[0], stone[1], stone[2])))
	return nearest


## Wide enough for all of them, all the way.
static func _is_open(from: Vector3, to: Vector3, land: ValeLand, room: float) -> bool:
	var steps := maxi(1, ceili(from.distance_to(to) / 0.5))
	for index in steps + 1:
		var at := from.lerp(to, float(index) / steps)
		for side: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			if not land.can_stand(Vector2(at.x, at.z) + side * room):
				return false
	return true


## Some only fall once: the story remembers it, and they never come back.
func _end(pack: Dictionary) -> void:
	pack.back = INF
	_world.happen(pack.ends)


## A few stand in a ring; a crowd fills the ground like seeds in a sunflower.
static func _beside(index: int, many: int) -> Vector3:
	if many <= 4:
		return Vector3(APART, 0, 0).rotated(Vector3.UP, TAU * index / many + 0.6)
	return Vector3(1.45 * sqrt(index + 0.5), 0, 0).rotated(Vector3.UP, index * 2.4)


func _stands(foe: Variant) -> bool:
	return is_instance_valid(foe) and not foe.is_dead() and not foe.is_leaving()


func _is_far(foe: Enemy) -> bool:
	return foe.position.distance_to(_world.hud.player.position) > NOT_IN_SIGHT
