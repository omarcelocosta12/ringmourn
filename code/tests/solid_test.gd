extends GdUnitTestSuite
## Nobody walks straight through what looks solid. `tests/visual/solid_probe.tscn` looks at whole
## places; this holds the rules.


func _box(at: Vector3, size: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	part.mesh = box
	part.position = at
	return part


func _root(part: MeshInstance3D) -> Node3D:
	var root: Node3D = auto_free(Node3D.new())
	root.add_child(part)
	add_child(root)
	return root


func _shape_of(at: Vector3, size: Vector3) -> ConcavePolygonShape3D:
	var root := _root(_box(at, size))
	return TrueShape.of(root.get_children(), root)


func test_only_what_meets_a_body_stops_it() -> void:
	assert_object(_shape_of(Vector3(0, 1, 0), Vector3.ONE)).is_not_null()
	assert_object(_shape_of(Vector3(0, 0.1, 0), Vector3(1, 0.2, 1))).is_null()
	assert_object(_shape_of(Vector3(0, 3, 0), Vector3.ONE)).is_null()


func test_it_stands_where_the_model_does() -> void:
	var root := _root(_box(Vector3(5, 1, 0), Vector3.ONE))
	root.rotation.y = PI / 2.0
	var shape := TrueShape.of(root.get_children(), root)
	for corner in shape.get_faces():
		assert_float(corner.x).is_between(4.4, 5.6)


func test_an_open_door_is_still_a_door() -> void:
	var way: SlidingWay = auto_free(SlidingWay.new())
	way.swing_degrees = 90.0
	way.seconds = 0.05
	var leaf := Node3D.new()
	leaf.position = Vector3(-1.3, 0, 0)
	leaf.add_child(_box(Vector3(1.3, 1.2, 0), Vector3(2.6, 2.4, 0.15)))
	way.add_child(leaf)
	add_child(way)
	way.appear(true, false)
	way.appear(false, false)
	await get_tree().create_timer(0.2).timeout
	for _tick in 3:
		await get_tree().physics_frame
	assert_bool(_is_solid(Vector3(0, 1, 0))).override_failure_message("the doorway").is_false()
	assert_bool(_is_solid(Vector3(-1.3, 1, -1.3))).override_failure_message("the leaf").is_true()


func _is_solid(at: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.38
	query.shape = ball
	query.collision_mask = Actor.WORLD_LAYER
	query.transform.origin = at
	return not (
		get_tree().root.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
	)
