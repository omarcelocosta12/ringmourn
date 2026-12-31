extends GdUnitTestSuite
## The land swells and everybody walks over it, but nothing opens or closes because of it.

const STEEPEST := 22.0

var land := ValeLand.new()
var plan := ValePlan.new()


func _everywhere(step: int) -> Array[Vector2]:
	var spots: Array[Vector2] = []
	for x in range(-150, 151, step):
		for y in range(-110, 111, step):
			spots.append(Vector2(x, y))
	return spots


func test_no_slope_is_too_steep_to_walk() -> void:
	var worst := 0.0
	for spot in _everywhere(3):
		var ground := ValePlan.to_ground(spot)
		if land.can_stand(ground):
			var east := land.swell_at(ground + Vector2(0.5, 0)) - land.swell_at(ground)
			var south := land.swell_at(ground + Vector2(0, 0.5)) - land.swell_at(ground)
			worst = maxf(worst, rad_to_deg(atan(Vector2(east, south).length() * 2.0)))
	assert_float(worst).is_between(8.0, STEEPEST)


func test_places_houses_and_fords_stay_level() -> void:
	for id: String in plan.sites:
		for turn in 8:
			var spot: Vector2 = plan.sites[id].at + Vector2.from_angle(turn * TAU / 8.0) * 20.0
			assert_float(land.swell_at(ValePlan.to_ground(spot))).is_less(0.12)
	for home: Array in plan.homes:
		var at := ValePlan.to_ground(plan.spot_in(home[1], home[2], home[3]))
		assert_float(land.swell_at(at)).is_less(0.12)
	for id: String in plan.homesteads:
		var home := ValePlan.to_ground(plan.homesteads[id].at)
		assert_float(land.swell_at(home)).override_failure_message(id).is_less(0.12)
	for ford in plan.fords:
		assert_float(land.swell_at(ValePlan.to_ground(ford))).is_less(0.05)


func test_there_are_hills_to_climb() -> void:
	for hill: Dictionary in plan.hills:
		var top := ValePlan.to_ground(Vector2(hill.at[0], hill.at[1]))
		assert_float(land.floor_at(top)).is_greater(float(hill.high) - 0.3)
		assert_bool(land.can_stand(top)).is_true()


func test_feet_never_go_under_the_ground() -> void:
	for spot in _everywhere(4):
		var ground := ValePlan.to_ground(spot)
		assert_float(land.floor_at(ground)).is_greater_equal(land.height_at(ground) - 0.001)


func test_the_ground_of_a_hill_leans() -> void:
	var side := ValePlan.to_ground(Vector2(-45, 82 - 28))
	assert_float(land.normal_at(side).y).is_between(0.9, 0.998)
	assert_vector(land.normal_at(ValePlan.to_ground(Vector2(0, -60)))).is_equal_approx(
		Vector3.UP, Vector3.ONE * 0.1
	)
