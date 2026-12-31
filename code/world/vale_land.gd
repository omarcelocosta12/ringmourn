class_name ValeLand
extends RefCounted
## The baked land of the Vale: how high it is, what covers it, where one can stand. Ground spots
## are (x, z) in the world. Only reads, so any thread may ask.

const FOLDER := "res://assets/world/"
const PIXEL := 0.625
## A site plants its own trees up to here, and its own grass up to `SITE_GRASS`.
const SITE_TREES := 25.0
const SITE_GRASS := 19.0
## Nobody gets nearer than this to the end of the land.
const RIM := 14.0
## Further than this from a road is simply far.
const WAY_REACH := 8.0
## The swells are broad: one sample every so many pixels says all there is to say.
const SWELL_STEP := 8

## Worked out once for as long as the game runs.
static var _swell := PackedFloat32Array()
static var _relief: Image

var size: Vector2
## The banks and the bed of the river, over level ground: this alone says where one can stand.
var heights: Image = load(FOLDER + "orvelune_height.res")
var paint: Image = load(FOLDER + "orvelune_paint.res")
var ways: Image = load(FOLDER + "orvelune_ways.res")
var bake: ValeBake = load(FOLDER + "orvelune_bake.res")

var _wide := heights.get_width()
var _high := heights.get_data().to_float32_array()


func _init() -> void:
	size = Vector2(heights.get_width() - 1, heights.get_height() - 1) * PIXEL
	if _swell.is_empty():
		_work_out_the_swells()


## What the eye sees and the feet follow: the heights with the swells under them.
func relief() -> Image:
	return _relief


## Where a ground spot falls on the images, in pixels.
func _pixel(ground: Vector2) -> Vector2:
	var seen := ValePlan.to_screen(ground)
	return Vector2(seen.x + size.x * 0.5, size.y * 0.5 - seen.y) / PIXEL


## How high the ground really is.
func height_at(ground: Vector2) -> float:
	return bank_at(ground) + _read(_swell, ground)


## How far the land swells there, with everything on it.
func swell_at(ground: Vector2) -> float:
	return _read(_swell, ground)


## Where feet go: over the slabs of a ford, not on its bed.
func floor_at(ground: Vector2) -> float:
	return maxf(bank_at(ground), 0.0) + _read(_swell, ground)


## The way straight out of the ground.
func normal_at(ground: Vector2) -> Vector3:
	const NEAR := 0.8
	var east := floor_at(ground + Vector2(NEAR, 0)) - floor_at(ground - Vector2(NEAR, 0))
	var south := floor_at(ground + Vector2(0, NEAR)) - floor_at(ground - Vector2(0, NEAR))
	return Vector3(-east, NEAR * 2.0, -south).normalized()


## How high a bank is over the land around it. Below 0, water.
func bank_at(ground: Vector2) -> float:
	return _read(_high, ground)


func _read(from: PackedFloat32Array, ground: Vector2) -> float:
	var at := _pixel(ground).clamp(Vector2.ZERO, size / PIXEL - Vector2.ONE * 1.001)
	var corner := Vector2i(at)
	var part := at - Vector2(corner)
	var first := corner.y * _wide + corner.x
	var near := lerpf(from[first], from[first + 1], part.x)
	var far := lerpf(from[first + _wide], from[first + _wide + 1], part.x)
	return lerpf(near, far, part.y)


func _work_out_the_swells() -> void:
	var plan := ValePlan.new()
	var tall := heights.get_height()
	var few := Vector2i(ceili(_wide / float(SWELL_STEP)), ceili(tall / float(SWELL_STEP)))
	var samples := PackedFloat32Array()
	for y in few.y:
		for x in few.x:
			# The middle of the pixels this one grows into.
			var at := (Vector2(x, y) + Vector2.ONE * 0.5) * SWELL_STEP - Vector2.ONE * 0.5
			samples.append(plan.swell_at(at * Vector2(1, -1) * PIXEL + size * Vector2(-0.5, 0.5)))
	var broad := Image.create_from_data(
		few.x, few.y, false, Image.FORMAT_RF, samples.to_byte_array()
	)
	broad.resize(few.x * SWELL_STEP, few.y * SWELL_STEP, Image.INTERPOLATE_CUBIC)
	broad = broad.get_region(Rect2i(0, 0, _wide, tall))
	var swell := broad.get_data().to_float32_array()
	var whole := PackedFloat32Array()
	whole.resize(swell.size())
	for index in swell.size():
		swell[index] = maxf(swell[index], 0.0)
		whole[index] = _high[index] + swell[index]
	_relief = Image.create_from_data(_wide, tall, false, Image.FORMAT_RF, whole.to_byte_array())
	_swell = swell


## R = worn by feet, G = under trees, B = ploughed or stony, A = how near the water.
func paint_at(ground: Vector2) -> Color:
	var at := _pixel(ground).round().clamp(Vector2.ZERO, size / PIXEL)
	return paint.get_pixelv(Vector2i(at))


func can_stand(ground: Vector2) -> bool:
	var rim := size * 0.5 - ValePlan.to_screen(ground).abs()
	var height := bank_at(ground) if minf(rim.x, rim.y) > RIM else 9.0
	return height > -0.2 and height < 0.42


## A thing this wide on a bank can still be met from the flat ground beside it.
func can_stand_near(ground: Vector2, reach: float) -> bool:
	if can_stand(ground):
		return true
	for turn in 8:
		if can_stand(ground + Vector2.from_angle(turn * TAU / 8.0) * reach):
			return true
	return false


## The same for the middle of a pixel, where nothing has to be blended.
func can_stand_on(pixel: Vector2i) -> bool:
	var rim := size * 0.5 - (Vector2(pixel) * PIXEL - size * 0.5).abs()
	var height := _high[pixel.y * _wide + pixel.x] if minf(rim.x, rim.y) > RIM else 9.0
	return height > -0.2 and height < 0.42


## The ground spot in the middle of a pixel.
func spot_of(pixel: Vector2i) -> Vector3:
	var seen := Vector2(pixel) * PIXEL - size * 0.5
	var at := ValePlan.to_ground(Vector2(seen.x, -seen.y))
	return Vector3(at.x, swell_at(at), at.y)


## Metres from the side of the nearest road, faint ones too.
func off_road(ground: Vector2) -> float:
	var at := _pixel(ground).round().clamp(Vector2.ZERO, size / PIXEL)
	return ways.get_pixelv(Vector2i(at)).r * WAY_REACH
