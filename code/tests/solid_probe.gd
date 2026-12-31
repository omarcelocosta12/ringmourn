extends Node
## Can the hero walk into something that looks solid? Marks what every visible model fills between
## the knee and the chest, walks the body of the hero over all the ground that can be reached, and
## names each model it can enter by the middle. Leaves, cloth and light are told apart by name.
## PLACE=<scene path> looks at another place than the Vale.
## Needs a window: without one nobody knows where trees and rocks that repeat stand.
## Usage: godot --path . res://tests/visual/solid_probe.tscn

const CELL := 0.25
const LOW := 0.55
const HIGH := 1.35
const SMALLEST := 3  # cells: less than this is the edge of something
const SOFT := [
	"_horizon",  # only drawn from afar
	"_far",
	"_shade",  # only casts a shadow
	"grass",
	"tuft",
	"laundry",
	"asphodel",
	"bush",
	"fern",
	"flower",
	"leaf",
	"leaves",
	"ivy",
	"reed",
	"plant",
	"crop",
	"wheat",
	"glow",
	"light",
	"beam",
	"mist",
	"smoke",
	"dust",
	"water",
	"banner",
	"cloth",
	"mark",
	"trail",
	"ember",
	"fire",
	"spark",
	"meadow",
	"sprout",
	"vine",
	"root_web",
	"sky",
	"hud",
	"ring_wave"
]

var world: World
var _filled: Dictionary[Vector2i, String] = {}
var _named: Dictionary[String, int] = {}
var _where: Dictionary[String, Vector3] = {}


func _ready() -> void:
	ValePacks.asleep = true
	var asked := OS.get_environment("PLACE")
	world = load(asked if asked else Places.VALE).instantiate()
	add_child(world)
	var entry := OS.get_environment("ENTRY")
	world.arrive_at("clearing" if world is Vale else "", entry if entry else "start")
	world.start()
	for _tick in 60:
		await get_tree().physics_frame
	var hero := world.player_of(1)
	hero.set_physics_process(false)
	for node: Node in world.find_children("*", "GeometryInstance3D", true, false):
		if node.is_visible_in_tree() and not _is_alive(node) and not _is_soft(node):
			_mark(node)
	print("solid cells: ", _filled.size())
	var reached := _walk(hero)
	print("ground reached: %.0f m2" % (reached.size() * CELL * CELL))
	for cell in reached:
		if _filled.has(cell):
			var what := _filled[cell]
			_named[what] = _named.get(what, 0) + 1
			_where[what] = Vector3(cell.x * CELL, 0, cell.y * CELL)
			if world is Vale and OS.get_environment("DETAIL"):
				var ground := Vector2(cell) * CELL
				print("DETAIL %s h=%.2f %s" % [ground, world.land.height_at(ground), what.left(60)])
	var bad := 0
	for what in _named:
		if _named[what] >= SMALLEST:
			bad += 1
			print("ENTERED %4d cells  %s  near %s" % [_named[what], what, _where[what]])
	print("SOLID %s: %d things can be walked into" % ["OK" if bad == 0 else "FAIL", bad])
	get_tree().quit(mini(bad, 1))


func _is_alive(node: Node) -> bool:
	var at := node
	while at and at != world:
		if at is Actor or at is Skeleton3D:
			return true
		at = at.get_parent()
	return false


func _is_soft(node: Node) -> bool:
	if node is LightBeam:
		return true
	var called := _name_of(node).to_lower()
	return SOFT.any(func(word: String) -> bool: return word in called)


func _name_of(node: Node) -> String:
	var mesh: Mesh = null
	if node is MeshInstance3D:
		mesh = node.mesh
	elif node is MultiMeshInstance3D and node.multimesh:
		mesh = node.multimesh.mesh
	var file := mesh.resource_path.get_file() if mesh else ""
	var called := mesh.resource_name if mesh else ""
	return "%s [%s %s]" % [str(world.get_path_to(node)), file, called]


func _mark(node: Node) -> void:
	if node is MeshInstance3D and node.mesh:
		_mark_mesh(node.mesh, node.global_transform, _name_of(node))
	elif node is MultiMeshInstance3D and node.multimesh and node.multimesh.mesh:
		var many: MultiMesh = node.multimesh
		for index in many.instance_count:
			var stand: Transform3D = node.global_transform * many.get_instance_transform(index)
			_mark_mesh(many.mesh, stand, _name_of(node))


func _mark_mesh(mesh: Mesh, stand: Transform3D, called: String) -> void:
	var up := world.floor_at(stand.origin)
	var low := up + LOW - 0.5
	var high := up + HIGH + 0.5  # the foot of a bank is higher: each spot is measured on its own
	var box := stand * mesh.get_aabb()
	if box.position.y > high or box.end.y < low:
		return
	var faces := mesh.get_faces()
	for index in range(0, faces.size(), 3):
		var a := stand * faces[index]
		var b := stand * faces[index + 1]
		var c := stand * faces[index + 2]
		if maxf(a.y, maxf(b.y, c.y)) < low or minf(a.y, minf(b.y, c.y)) > high:
			continue
		var steps := clampi(ceili(maxf(a.distance_to(b), a.distance_to(c)) / (CELL * 0.6)), 1, 60)
		for i in steps + 1:
			for j in steps + 1 - i:
				var spot := a + (b - a) * i / steps + (c - a) * j / steps
				if spot.y < low or spot.y > high:
					continue
				var feet := world.floor_at(spot)
				if spot.y > feet + LOW and spot.y < feet + HIGH:
					_filled[Vector2i(roundi(spot.x / CELL), roundi(spot.z / CELL))] = called


func _walk(hero: Player) -> Dictionary[Vector2i, bool]:
	var space := hero.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	var body: CollisionShape3D = hero.get_node("Body")
	query.shape = body.shape
	query.collision_mask = Actor.WORLD_LAYER
	var start := Vector2i(roundi(hero.position.x / CELL), roundi(hero.position.z / CELL))
	var reached: Dictionary[Vector2i, bool] = {start: true}
	var edge: Array[Vector2i] = [start]
	while edge:
		var cell: Vector2i = edge.pop_back()
		for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := cell + side
			if reached.has(next) or absi(next.x) > 1200 or absi(next.y) > 1200:
				continue
			var spot := Vector3(next.x * CELL, 0, next.y * CELL)
			spot.y = world.floor_at(spot)
			query.transform = Transform3D(Basis.IDENTITY, spot + body.position)
			if space.intersect_shape(query, 1):
				continue
			reached[next] = true
			edge.append(next)
	return reached
