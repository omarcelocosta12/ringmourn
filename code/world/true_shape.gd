class_name TrueShape
extends RefCounted
## What stops people is what they see: the faces of a model that meet a body, between the shin and
## the top of the head, as they stand in the world. Lower stones are stepped over, and what hangs
## higher is walked under.

const SHIN := 0.45
const CROWN := 1.75
## One can stand this much higher at the foot of a bank.
const BANK := 0.42


## The part of these models that meets whoever walks by, in the space of `body`. `land` says how
## high they walk there; without one, at height 0.
## Null when nothing does.
static func of(parts: Array[Node], body: Node3D, land: ValeLand = null) -> ConcavePolygonShape3D:
	var faces := PackedVector3Array()
	var back := body.global_transform.affine_inverse()
	for part: MeshInstance3D in parts:
		if String(part.name).begins_with("Glow") or part.mesh == null:
			continue
		_add(faces, part.mesh, part.global_transform, back, land)
	return _shape(faces)


static func of_many(
	mesh: Mesh, stands: Array, from: Node3D, body: Node3D, land: ValeLand = null
) -> ConcavePolygonShape3D:
	var faces := PackedVector3Array()
	var back := body.global_transform.affine_inverse()
	for stand: Transform3D in stands:
		_add(faces, mesh, from.global_transform * stand, back, land)
	return _shape(faces)


## Gives a body of its own to a model: `model` may move, and it goes along.
static func give_body(model: Node3D, layers: int) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = layers
	body.collision_mask = 0
	model.add_child(body)
	var shape := of(model.find_children("*", "MeshInstance3D", true, false), body)
	if shape == null:
		body.queue_free()
		return
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)


static func _add(
	faces: PackedVector3Array, mesh: Mesh, stand: Transform3D, back: Transform3D, land: ValeLand
) -> void:
	var floor_there := land.swell_at(Vector2(stand.origin.x, stand.origin.z)) if land else 0.0
	var shin := floor_there + SHIN
	var crown := floor_there + CROWN + (BANK if land else 0.0)
	var box := stand * mesh.get_aabb()
	if box.position.y > crown or box.end.y < shin:
		return
	var own := mesh.get_faces()
	for index in range(0, own.size(), 3):
		var a := stand * own[index]
		var b := stand * own[index + 1]
		var c := stand * own[index + 2]
		if maxf(a.y, maxf(b.y, c.y)) <= shin or minf(a.y, minf(b.y, c.y)) >= crown:
			continue
		if land:
			var middle := (a + b + c) / 3.0
			var feet := land.floor_at(Vector2(middle.x, middle.z))
			if minf(a.y, minf(b.y, c.y)) >= feet + CROWN:
				continue
		faces.append_array([back * a, back * b, back * c])


static func _shape(faces: PackedVector3Array) -> ConcavePolygonShape3D:
	if faces.is_empty():
		return null
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	return shape
