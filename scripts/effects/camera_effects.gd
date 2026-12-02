class_name CameraEffects
extends Node
## The single controller for combat camera shake and zoom.
##
## Shake and zoom are applied as a removable layer on top of whatever the
## camera's owner (follow camera, arena) sets: each frame the previous
## contribution is taken off before the new one is added, so nothing can
## accumulate and the camera always ends exactly where it would have been.
## Runs on the real clock so it keeps moving during hit-stop.

## Zoom the camera rests at.
const DEFAULT_ZOOM: float = 1.0
## Furthest the combat camera may zoom out.
const MIN_ZOOM: float = 0.92
## Furthest the combat camera may zoom in.
const MAX_ZOOM: float = 1.04
## Largest allowed shake offset in logical pixels.
const MAX_SHAKE_PIXELS: float = 12.0
## How sharply the shake dies down (higher = faster decay).
const SHAKE_DAMPING: float = 3.0
## Seconds the zoom takes to reach its peak.
const ZOOM_IN_SECONDS: float = 0.05
## Seconds the zoom takes to ease back to normal.
const ZOOM_OUT_SECONDS: float = 0.22

var _camera: Camera2D = null
var _applied_offset: Vector2 = Vector2.ZERO
var _applied_zoom: float = 1.0
var _original_offset: Vector2 = Vector2.ZERO
var _original_zoom: Vector2 = Vector2.ONE

var _shake_intensity: float = 0.0
var _shake_duration: float = 0.0
var _shake_elapsed: float = 0.0

var _zoom_target: float = 1.0
var _zoom_hold: float = 0.0
var _zoom_elapsed: float = 0.0
var _zoom_active: bool = false

var _last_ticks_usec: int = 0
var _random: RandomNumberGenerator = RandomNumberGenerator.new()


## Keeps running while the tree is paused or frozen so effects can always finish.
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_last_ticks_usec = Time.get_ticks_usec()
	_random.randomize()


## Removes any leftover offset before the controller disappears.
func _exit_tree() -> void:
	reset()


## Steps the effects with real elapsed time.
func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var real_delta: float = float(now - _last_ticks_usec) / 1000000.0
	_last_ticks_usec = now
	advance(real_delta)


## Chooses which camera receives the effects; the previous one is restored first.
func set_camera(camera: Camera2D) -> void:
	if camera == _camera:
		return
	reset()
	_camera = camera


## The camera currently receiving effects (falls back to the viewport's active camera).
func get_camera() -> Camera2D:
	if _camera != null and is_instance_valid(_camera):
		return _camera
	_camera = null
	if is_inside_tree():
		return get_viewport().get_camera_2d()
	return null


## Starts a damped shake. A weaker request never interrupts a stronger shake in progress.
func shake(intensity: float, duration: float) -> void:
	if intensity <= 0.0 or duration <= 0.0:
		return
	var clamped: float = minf(intensity, MAX_SHAKE_PIXELS)
	if is_shaking() and clamped < _current_shake_amplitude():
		return
	_capture_original_if_idle()
	_shake_intensity = clamped
	_shake_duration = duration
	_shake_elapsed = 0.0


## Punches the zoom to `zoom_factor`, holds it for `hold_seconds`, then eases back.
## A smaller punch never interrupts a larger one in progress.
func zoom_punch(zoom_factor: float, hold_seconds: float) -> void:
	var clamped: float = clampf(zoom_factor, MIN_ZOOM, MAX_ZOOM)
	if is_equal_approx(clamped, DEFAULT_ZOOM):
		return
	if _zoom_active and absf(clamped - DEFAULT_ZOOM) < absf(_current_zoom_factor() - DEFAULT_ZOOM):
		return
	_capture_original_if_idle()
	_zoom_target = clamped
	_zoom_hold = maxf(hold_seconds, 0.0)
	_zoom_elapsed = 0.0
	_zoom_active = true


## Advances shake and zoom by real seconds. Public so tests can step time deterministically.
func advance(real_delta: float) -> void:
	if not is_active():
		return
	var camera: Camera2D = get_camera()
	if camera == null:
		_clear_state()
		return
	var shake_offset: Vector2 = Vector2.ZERO
	if is_shaking():
		_shake_elapsed += real_delta
		if _shake_elapsed >= _shake_duration:
			_shake_intensity = 0.0
		else:
			var angle: float = _random.randf_range(0.0, TAU)
			shake_offset = Vector2.from_angle(angle) * _current_shake_amplitude()
	var zoom_factor: float = DEFAULT_ZOOM
	if _zoom_active:
		_zoom_elapsed += real_delta
		if _zoom_elapsed >= ZOOM_IN_SECONDS + _zoom_hold + ZOOM_OUT_SECONDS:
			_zoom_active = false
		else:
			zoom_factor = _current_zoom_factor()
	_write(camera, shake_offset, zoom_factor)
	if not is_active():
		_finish(camera)


## Stops every effect immediately and puts the camera back.
func reset() -> void:
	var camera: Camera2D = _camera if _camera != null and is_instance_valid(_camera) else null
	if camera == null and is_inside_tree() and is_active():
		camera = get_viewport().get_camera_2d()
	if camera != null and is_active():
		_write(camera, Vector2.ZERO, DEFAULT_ZOOM)
		_finish(camera)
	else:
		_clear_state()


## True while a shake or zoom is running.
func is_active() -> bool:
	return is_shaking() or _zoom_active


## True while a shake is running.
func is_shaking() -> bool:
	return _shake_intensity > 0.0


## The shake offset amplitude right now, in logical pixels (0 when no shake
## is running). Validators and the hit-feel capture read this to prove the
## shake settles to exactly zero instead of freezing off-centre.
func get_shake_amplitude() -> float:
	if not is_shaking():
		return 0.0
	return _current_shake_amplitude()


## Damped decay curve: starts at full intensity and falls smoothly to zero at the end.
func _current_shake_amplitude() -> float:
	if _shake_duration <= 0.0:
		return 0.0
	var progress: float = clampf(_shake_elapsed / _shake_duration, 0.0, 1.0)
	return _shake_intensity * exp(-SHAKE_DAMPING * progress) * (1.0 - progress)


## Zoom envelope: quick ease in, hold at the peak, smooth ease back to 1.0.
func _current_zoom_factor() -> float:
	var weight: float = 1.0
	if _zoom_elapsed < ZOOM_IN_SECONDS:
		weight = smoothstep(0.0, 1.0, _zoom_elapsed / ZOOM_IN_SECONDS)
	elif _zoom_elapsed > ZOOM_IN_SECONDS + _zoom_hold:
		var out_progress: float = (_zoom_elapsed - ZOOM_IN_SECONDS - _zoom_hold) / ZOOM_OUT_SECONDS
		weight = 1.0 - smoothstep(0.0, 1.0, clampf(out_progress, 0.0, 1.0))
	return lerpf(DEFAULT_ZOOM, _zoom_target, weight)


## Replaces this controller's previous contribution with the new one (never additive drift).
func _write(camera: Camera2D, shake_offset: Vector2, zoom_factor: float) -> void:
	camera.offset = camera.offset - _applied_offset + shake_offset
	camera.zoom = camera.zoom / _applied_zoom * zoom_factor
	_applied_offset = shake_offset
	_applied_zoom = zoom_factor


## Remembers the untouched camera values when the first effect starts.
func _capture_original_if_idle() -> void:
	if is_active():
		return
	var camera: Camera2D = get_camera()
	if camera != null:
		_original_offset = camera.offset
		_original_zoom = camera.zoom


## Snaps away floating-point residue if nobody else moved the camera meanwhile.
func _finish(camera: Camera2D) -> void:
	if camera.offset.is_equal_approx(_original_offset):
		camera.offset = _original_offset
	if camera.zoom.is_equal_approx(_original_zoom):
		camera.zoom = _original_zoom
	_clear_state()


## Forgets all running effects and applied contributions.
func _clear_state() -> void:
	_shake_intensity = 0.0
	_shake_elapsed = 0.0
	_zoom_active = false
	_zoom_elapsed = 0.0
	_applied_offset = Vector2.ZERO
	_applied_zoom = 1.0
