extends GdUnitTestSuite
## The rounds monsters walk while nobody is near.

const PEOPLE_KEEP := 10.0


func _round(open: Callable) -> Patrol:
	var random := RandomNumberGenerator.new()
	random.seed = 3
	return Patrol.around(Vector3.ZERO, 5.0, random, open)


func _everywhere(_from: Vector3, _to: Vector3) -> bool:
	return true


func _brain(patrol: Patrol) -> EnemyBrain:
	var random := RandomNumberGenerator.new()
	random.seed = 5
	var behaviour: EnemyBehaviour = load("res://data/enemies/gnawer_behaviour.tres")
	var brain := EnemyBrain.new(behaviour, Vector3.ZERO, random)
	brain.patrol = patrol
	return brain


func test_it_goes_round_and_never_far() -> void:
	var patrol := _round(_everywhere)
	var brain := _brain(patrol)
	var at := Vector3.ZERO
	var been := {}
	for tick in 60 * 120:
		var intent := brain.decide(at, 0.0, [], -1, false)
		at += Vector3(intent.direction.x, 0, intent.direction.y) * 4.0 / 60.0
		assert_float(at.length()).is_less(5.5)
		for index in patrol.stops.size():
			if at.distance_to(patrol.stops[index]) < 1.0:
				been[index] = true
	assert_int(been.size()).is_equal(patrol.stops.size())


func test_whoever_comes_near_ends_the_round() -> void:
	var brain := _brain(_round(_everywhere))
	var intent := brain.decide(Vector3.ZERO, 0.0, [Vector3(0, 0, 6)], -1, false)
	assert_int(brain.target).is_equal(0)
	assert_vector(intent.direction).is_equal(Vector2(0, 1))


func test_with_no_room_it_stands_at_home() -> void:
	var patrol := _round(func(_from: Vector3, _to: Vector3) -> bool: return false)
	assert_bool(patrol.is_walked()).is_false()
	var intent := _brain(patrol).decide(Vector3.ZERO, 0.0, [], -1, false)
	assert_vector(intent.direction).is_equal(Vector2.ZERO)


func test_something_in_the_way_does_not_hold_it_forever() -> void:
	var patrol := _round(_everywhere)
	var rested := false
	for tick in Patrol.GIVES_UP_AFTER + 5:
		rested = rested or patrol.step(Vector3.ZERO).is_zero_approx()
	assert_bool(rested).is_true()


func test_the_rounds_of_the_vale_can_be_walked_and_leave_people_alone() -> void:
	var plan := ValePlan.new()
	var land := ValeLand.new()
	var quiet: Array[Vector2] = []
	for person: Array in plan.people:
		quiet.append(plan.spot_in(person[2], person[3], person[4]))
	var walked := 0
	for pack: Array in plan.packs:
		var ground := ValePlan.to_ground(Vector2(pack[0], pack[1]))
		var home := Vector3(ground.x, 0, ground.y)
		var calm := minf(ValeTravels.FOES_NEAR, ValePacks._to_stone(plan, home)) - 0.02
		var patrol := ValePacks.round_of(plan, land, home, pack[2])
		if patrol == null or not patrol.is_walked():
			continue
		walked += 1
		for stop in patrol.stops:
			var on_ground := Vector2(stop.x, stop.z)
			assert_bool(land.can_stand(on_ground)).is_true()
			var spot := ValePlan.to_screen(on_ground)
			for person in quiet:
				assert_float(spot.distance_to(person)).is_greater(PEOPLE_KEEP)
			assert_float(ValePacks._to_stone(plan, stop)).is_greater(calm)
	assert_int(walked).is_greater_equal(20)
