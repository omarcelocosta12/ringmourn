class_name ChaseView
extends Node
## Looks over the shoulder of whoever the camera follows: turned with the mouse, brought nearer by
## anything solid in between, and never under the ground. A child of the `IsoCamera` it takes over.

## Only the camera meets what is on this layer: trunks nobody can walk to, roofs, whole houses.
const LAYER := 1 << 6
const FOV := 58.0
const SEES := 260.0
const NEAREST := 1.8
const FURTHEST := 12.0
const PITCH := Vector2(-20.0, 68.0)
const TURN := 0.24  # degrees for each pixel of the mouse
const STICK := 700.0  # pixels of mouse a second, for a stick pushed all the way
const EYES := 1.55  # metres from the feet up to what is looked at
const BODY := 0.24  # of the camera, for whatever it meets
const OFF_THE_GROUND := 0.35
const COMES_BACK := 3.2
## Up to this many pixels it was a click and not a turn of the camera.
const STILL_A_CLICK := 7.0
## How fast it swings behind somebody who walks off to the side, at most, in radians per second.
const SWINGS := 1.3
## Whoever is nearer to the lens than y fades, and from x on only their shadow is left. A short way
## on purpose: somebody half seen who fills the picture costs more than everything behind them.
const TOO_NEAR := Vector2(0.95, 1.2)
## For monsters, from their skin; and how tall they are taken to be.
const FOE_TOO_NEAR := Vector2(0.3, 0.6)
const STANDS := 2.0
## In a fight the hero stands before whoever they fight. The camera goes this far to the side
## and up, and this many degrees round them: all of it within FIGHTS.x metres, none from FIGHTS.y.
## `yaw` stays what the player chose, and so do the steps that follow it.
const BESIDE := 0.85
const ABOVE := 0.3
const ROUND := 14.0
const FIGHTS := Vector2(4.0, 8.0)
## How many degrees off the middle of the picture the foe is plain to see anyway.
const PLAIN := Vector2(14.0, 34.0)
const STEPS_ASIDE := 2.6
## The gap opened in the leaves between the eye and the hero: whole inside x, none beyond y.
const GAP := Vector2(0.35, 0.95)
const GAP_FROM_ABOVE := Vector2(1.3, 3.0)

var yaw := 0.0
var pitch := 15.0
var distance := 5.7
## Turned off only to show what the picture was like without it.
var meets_things := true

var _beside := 0.0  # -1 to 1: how far to the side the fight has taken it
var _side := 1.0
var _held := MOUSE_BUTTON_NONE
var _moved := 0.0  # pixels since the button went down
var _clear := 5.7
var _shape := SphereShape3D.new()
var _shown: Dictionary[int, float] = {}  # how much is seen of those who are not whole
var _shadows: Dictionary[int, int] = {}  # how each of their parts threw its shadow
var _sky: SkyDome
var _shade := ShadeLight.new()

@onready var rig: IsoCamera = get_parent()


func _ready() -> void:
	_shape.radius = BODY
	rig.camera.fov = FOV
	rig.camera.far = SEES
	rig.camera.near = 0.08
	rig.camera.h_offset = 0.0
	rig.camera.v_offset = 0.0
	RenderingServer.global_shader_parameter_set("leaf_gap", GAP)
	_shade.top_level = true
	add_child(_shade)
	var valley := rig.get_parent().get_node_or_null("Valley")
	if valley:
		_sky = SkyDome.over(valley)
	if is_instance_valid(rig.target):
		yaw = rad_to_deg((rig.target as Actor).yaw)


func _exit_tree() -> void:
	rig.turned = 0.0
	_let_go()
	if is_instance_valid(_sky):
		_sky.queue_free()
	for actor in _everybody():
		_fade(actor, 1.0)
	RenderingServer.global_shader_parameter_set("leaf_gap", GAP_FROM_ABOVE)


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button and button.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		if button.pressed and _held == MOUSE_BUTTON_NONE:
			_held = button.button_index
			_moved = 0.0
		elif not button.pressed and _held == button.button_index:
			if _moved <= STILL_A_CLICK:
				rig.clicked.emit(button.position, button.button_index)
			_let_go()
	elif event is InputEventMouseMotion and _held != MOUSE_BUTTON_NONE:
		_moved += event.relative.length()
		if _moved > STILL_A_CLICK:
			# The pointer stays where it was, and comes back there.
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			turn(event.relative)


func turn(pixels: Vector2) -> void:
	yaw = wrapf(yaw - pixels.x * TURN, -180.0, 180.0)
	pitch = clampf(pitch + pixels.y * TURN, PITCH.x, PITCH.y)


func zoom_by(amount: float) -> void:
	distance = clampf(distance + amount * 0.6, NEAREST, FURTHEST)


## Straight behind, at once.
func snap() -> void:
	_clear = distance
	if is_instance_valid(rig.target):
		yaw = rad_to_deg((rig.target as Actor).yaw)
		place(0.0)


func _let_go() -> void:
	_held = MOUSE_BUTTON_NONE
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Called by the camera every frame, instead of what it does by itself.
func place(delta: float) -> void:
	var stick := Vector2(
		Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
	)
	if stick.length() > 0.2:
		turn(stick * STICK * delta)
	var hero := rig.target as Actor
	if not is_instance_valid(hero) or not hero.is_inside_tree():
		return
	_swing_behind(hero, delta)
	var feet := hero.get_global_transform_interpolated().origin
	var eyes := feet + Vector3.UP * EYES
	_beside = lerpf(_beside, _shows_the_foe(hero), 1.0 - exp(-STEPS_ASIDE * delta))
	rig.turned = deg_to_rad(_beside * ROUND)
	rig.rotation = Vector3(-deg_to_rad(pitch), deg_to_rad(yaw) + rig.turned + PI, 0.0)
	if absf(_beside) > 0.01:
		var aside := rig.global_basis.x * _beside * BESIDE + Vector3.UP * absf(_beside) * ABOVE
		eyes += aside * _free_share(eyes, aside)
	rig.global_position = eyes
	var free := _free_way(eyes, rig.global_basis.z)
	# In at once, so that it is never inside anything; out slowly, so that it does not pump.
	_clear = free if free < _clear else lerpf(_clear, free, 1.0 - exp(-COMES_BACK * delta))
	rig.camera.position = Vector3(0, 0, _clear)
	_fade(hero, smoothstep(TOO_NEAR.x, TOO_NEAR.y, _clear))
	var lens := rig.camera.global_position
	var everybody := _everybody()
	_shade.follow(feet + Vector3.UP * EYES, lens, everybody, delta)
	for actor in everybody:
		if actor != hero:
			var stands := actor.global_position
			stands.y = clampf(lens.y, stands.y, stands.y + STANDS)
			var gap := lens.distance_to(stands) - actor.combat.radius
			_fade(actor, smoothstep(FOE_TOO_NEAR.x, FOE_TOO_NEAR.y, gap))
	RenderingServer.global_shader_parameter_set("focus_position", feet + Vector3.UP)


## The side to look from, and how much of it, for the foe not to be behind the hero's back.
func _shows_the_foe(hero: Actor) -> float:
	var lock: TargetLock = hero.get("lock")
	if lock == null or not lock.engaged or not is_instance_valid(lock.target):
		return 0.0
	var gap := lock.target.global_position - hero.global_position
	var near := 1.0 - smoothstep(FIGHTS.x, FIGHTS.y, Vector2(gap.x, gap.z).length())
	var off := rad_to_deg(angle_difference(deg_to_rad(yaw), atan2(gap.x, gap.z)))
	if absf(off) > PLAIN.x * 0.5:  # near the middle it stays on the side it was
		_side = -signf(off)
	return _side * near * (1.0 - smoothstep(PLAIN.x, PLAIN.y, absf(off)))


## Walking towards the camera turns nothing: that is somebody who wants to see their hero's face.
func _swing_behind(hero: Actor, delta: float) -> void:
	if _held != MOUSE_BUTTON_NONE or Vector2(hero.velocity.x, hero.velocity.z).length() < 0.5:
		return
	var off := angle_difference(deg_to_rad(yaw), hero.yaw)
	yaw = wrapf(yaw + rad_to_deg(sin(off) * SWINGS * delta), -180.0, 180.0)


func _free_share(from: Vector3, way: Vector3) -> float:
	var cast := PhysicsShapeQueryParameters3D.new()
	cast.shape = _shape
	cast.transform = Transform3D(Basis.IDENTITY, from)
	cast.motion = way
	cast.collision_mask = LAYER
	return rig.get_world_3d().direct_space_state.cast_motion(cast)[0]


## How far back the camera can go from the eyes.
func _free_way(from: Vector3, way: Vector3) -> float:
	if not meets_things:
		return distance
	var space := rig.get_world_3d().direct_space_state
	var cast := PhysicsShapeQueryParameters3D.new()
	cast.shape = _shape
	cast.transform = Transform3D(Basis.IDENTITY, from)
	cast.motion = way * distance
	cast.collision_mask = LAYER
	var free := space.cast_motion(cast)[0] * distance
	const STEPS := 8
	var world := rig.get_parent()
	for step in STEPS:
		var gone := free * (step + 1) / STEPS
		var at := from + way * gone
		if at.y < world.ground_at(at) + OFF_THE_GROUND:
			return maxf(0.6, free * step / STEPS)
	return maxf(0.6, free)


func _everybody() -> Array[Actor]:
	var all: Array[Actor] = []
	for group: String in ["Players", "Enemies"]:
		var there := rig.get_parent().get_node_or_null(group)
		if there:
			for actor: Actor in there.get_children():
				all.append(actor)
	return all


func _fade(actor: Actor, share: float) -> void:
	var who := actor.get_instance_id()
	if is_equal_approx(share, _shown.get(who, 1.0)):
		return
	_shown[who] = share
	for part: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):
		var id := part.get_instance_id()
		var shadow: int = _shadows.get_or_add(id, part.cast_shadow)
		part.transparency = 1.0 - share if share > 0.0 else 0.0
		part.cast_shadow = (
			(shadow if share > 0.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
			as GeometryInstance3D.ShadowCastingSetting
		)
		if share == 1.0:
			_shadows.erase(id)
	if share == 1.0:
		_shown.erase(who)
