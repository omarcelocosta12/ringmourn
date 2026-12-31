class_name SteadyPace
extends Node
## A laptop without a fan gets slower as it warms up. While its graphics chip cannot keep up, the
## world is painted with a few less pixels; as soon as it can, they come back. Words and buttons
## never change.

## Longer than this and frames start to be missed at 60 a second; shorter, and there is room.
const TOO_LONG := 14.8
const ROOMY := 13.2
const SHARES := [1.0, 0.92, 0.84, 0.76]
## Seconds of trouble before giving in, and of calm before asking for more.
const PATIENCE := 1.5
const CALM := 20.0
const SETTLES := 0.12  # how much each new frame counts in the average

var _average := 0.0
var _trouble := 0.0
var _calm := 0.0
var _step := 0


func _ready() -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)


func _exit_tree() -> void:
	GraphicsSettings.relief = 1.0


func _process(delta: float) -> void:
	var view := get_viewport()
	var took := RenderingServer.viewport_get_measured_render_time_gpu(view.get_viewport_rid())
	if took > 0.0 and GraphicsSettings.may_relieve() and feel(took, delta):
		GraphicsSettings.relief = share()
		GraphicsSettings.fit(view)


func share() -> float:
	return SHARES[_step]


## Whether what this frame took, in milliseconds, asks for another size.
func feel(took: float, delta: float) -> bool:
	_average = took if _average == 0.0 else lerpf(_average, took, SETTLES)
	_trouble = _trouble + delta if _average > TOO_LONG else 0.0
	# What the bigger picture would take: nearly all of the cost goes with the pixels.
	var bigger: float = SHARES[maxi(_step - 1, 0)] / SHARES[_step]
	_calm = _calm + delta if _average * bigger * bigger < ROOMY else 0.0
	if _trouble > PATIENCE and _step < SHARES.size() - 1:
		return _move(1)
	if _calm > CALM and _step > 0:
		return _move(-1)
	return false


func _move(by: int) -> bool:
	_step += by
	_average = 0.0
	_trouble = 0.0
	_calm = 0.0
	return true
