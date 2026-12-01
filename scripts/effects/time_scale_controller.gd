class_name TimeScaleController
extends Node
## The single writer of Engine.time_scale for hit-stop and slow motion.
##
## Every request is timed with the real clock (never the scaled game clock), so
## a frozen simulation can always un-freeze itself. Overlapping requests are
## merged instead of stacked, and the speed the game had before the first
## request is restored when the last one ends, on scene change and on app pause.

## Emitted once the simulation is back at its original speed.
signal time_scale_restored

## Engine speed used while a hit-stop is active (simulation frozen).
const HIT_STOP_TIME_SCALE: float = 0.0
## Hit-stop requests are expressed in frames of a 60 FPS simulation.
const FRAMES_PER_SECOND: float = 60.0
## Safety ceiling so a bad request can never freeze the game for long.
const MAX_HIT_STOP_SECONDS: float = 0.5
## Safety ceiling for one slow-motion request.
const MAX_SLOW_MOTION_SECONDS: float = 2.0

# Only one controller may drive Engine.time_scale; later instances disable themselves.
static var _owner_instance: TimeScaleController = null

var _base_time_scale: float = 1.0
var _hit_stop_remaining: float = 0.0
var _slow_motion_remaining: float = 0.0
var _slow_motion_scale: float = 1.0
var _is_modifying: bool = false
var _last_ticks_usec: int = 0


## Claims ownership of the engine time scale; a duplicate controller refuses to run.
func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _owner_instance != null and _owner_instance != self and is_instance_valid(_owner_instance):
		push_error("TimeScaleController: a second controller was created; only one may write Engine.time_scale.")
		set_process(false)
		return
	_owner_instance = self
	_last_ticks_usec = Time.get_ticks_usec()


## Restores the original speed when the controller leaves the tree (scene change, quit).
func _exit_tree() -> void:
	reset()
	if _owner_instance == self:
		_owner_instance = null


## Measures real elapsed time (unaffected by time scale or pause) and advances the timers.
func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var real_delta: float = float(now - _last_ticks_usec) / 1000000.0
	_last_ticks_usec = now
	advance(real_delta)


## Restores normal speed when Android/iOS sends the app to the background.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		reset()


## Freezes the simulation for the given number of 60 FPS frames.
## An overlapping request extends the freeze to the longer of the two, never the sum.
func request_hit_stop(frames: int) -> void:
	if frames <= 0 or not _can_modify():
		return
	var seconds: float = minf(float(frames) / FRAMES_PER_SECOND, MAX_HIT_STOP_SECONDS)
	_begin_modification()
	_hit_stop_remaining = maxf(_hit_stop_remaining, seconds)
	_apply()


## Slows the simulation to `scale` for `duration` real seconds (after any hit-stop).
## When requests overlap, the slower speed wins and the longer duration is kept.
func request_slow_motion(scale: float, duration: float) -> void:
	if scale >= 1.0 or scale <= 0.0 or duration <= 0.0 or not _can_modify():
		return
	_begin_modification()
	var is_active: bool = _slow_motion_remaining > 0.0
	_slow_motion_scale = minf(_slow_motion_scale, scale) if is_active else scale
	_slow_motion_remaining = maxf(_slow_motion_remaining, minf(duration, MAX_SLOW_MOTION_SECONDS))
	_apply()


## Advances the timers by real seconds. Public so tests can step time deterministically.
func advance(real_delta: float) -> void:
	if not _is_modifying:
		return
	if _hit_stop_remaining > 0.0:
		# Slow motion only starts counting once the freeze is over.
		_hit_stop_remaining = maxf(_hit_stop_remaining - real_delta, 0.0)
	elif _slow_motion_remaining > 0.0:
		_slow_motion_remaining = maxf(_slow_motion_remaining - real_delta, 0.0)
	if _hit_stop_remaining <= 0.0 and _slow_motion_remaining <= 0.0:
		reset()
	else:
		_apply()


## Cancels every request and puts the engine back at the speed it had before.
func reset() -> void:
	_hit_stop_remaining = 0.0
	_slow_motion_remaining = 0.0
	_slow_motion_scale = 1.0
	if _is_modifying:
		_is_modifying = false
		Engine.time_scale = _base_time_scale
		time_scale_restored.emit()


## True while a hit-stop or slow motion is changing the engine speed.
func is_active() -> bool:
	return _is_modifying


## True while the simulation is frozen by a hit-stop.
func is_hit_stopped() -> bool:
	return _hit_stop_remaining > 0.0


## Real seconds left in the current hit-stop.
func get_hit_stop_remaining() -> float:
	return _hit_stop_remaining


## The speed that will be restored when all effects end.
func get_base_time_scale() -> float:
	return _base_time_scale if _is_modifying else Engine.time_scale


## Only the owning controller, inside the tree, may touch the engine speed.
func _can_modify() -> bool:
	return _owner_instance == self and is_inside_tree()


## Remembers the current engine speed the first time an effect starts.
func _begin_modification() -> void:
	if _is_modifying:
		return
	_base_time_scale = Engine.time_scale
	_is_modifying = true


## Writes the speed for the current state: frozen, slowed, or (via reset) normal.
func _apply() -> void:
	if _hit_stop_remaining > 0.0:
		Engine.time_scale = HIT_STOP_TIME_SCALE
	elif _slow_motion_remaining > 0.0:
		Engine.time_scale = _base_time_scale * _slow_motion_scale
