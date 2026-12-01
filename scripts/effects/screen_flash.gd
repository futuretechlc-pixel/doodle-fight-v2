class_name ScreenFlash
extends CanvasLayer
## Brief full-screen impact flash drawn above the game and below the HUD.
##
## Runs on the real clock so it still fades during hit-stop. Kept deliberately
## faint and can be disabled entirely (photosensitivity / low-end devices).

## Colour of the flash (Impact White from the shared palette).
const FLASH_COLOR: Color = Color("f4f7ff")
## Canvas layer index: above the arena and fighters, below Package 6's HUD layers.
const FLASH_LAYER: int = 5

## Set to false to turn the full-screen flash off (accessibility option).
var enabled: bool = true

var _rect: ColorRect
var _duration: float = 0.0
var _elapsed: float = 0.0
var _peak_alpha: float = 0.0
var _last_ticks_usec: int = 0


## Creates the full-screen rectangle; it never blocks touch input.
func _ready() -> void:
	layer = FLASH_LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rect = ColorRect.new()
	_rect.name = "FlashRect"
	_rect.color = FLASH_COLOR
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.visible = false
	add_child(_rect)
	set_process(false)


## Flashes the screen at `peak_alpha` and fades to nothing over `duration` real seconds.
## A fainter flash never replaces a stronger one that is still visible.
func flash(peak_alpha: float, duration: float) -> void:
	if not enabled or peak_alpha <= 0.0 or duration <= 0.0:
		return
	if is_flashing() and peak_alpha < get_strength():
		return
	_peak_alpha = clampf(peak_alpha, 0.0, 1.0)
	_duration = duration
	_elapsed = 0.0
	_last_ticks_usec = Time.get_ticks_usec()
	_rect.visible = true
	_rect.modulate.a = _peak_alpha
	set_process(true)


## Hides the flash immediately.
func reset() -> void:
	_duration = 0.0
	_rect.visible = false
	set_process(false)


## True while the flash is visible.
func is_flashing() -> bool:
	return _rect.visible


## Current opacity of the flash.
func get_strength() -> float:
	return _rect.modulate.a if _rect.visible else 0.0


## Fades the flash using real elapsed time.
func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	_elapsed += float(now - _last_ticks_usec) / 1000000.0
	_last_ticks_usec = now
	if _elapsed >= _duration:
		reset()
		return
	_rect.modulate.a = _peak_alpha * (1.0 - _elapsed / _duration)
