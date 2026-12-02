class_name DamageFlash
extends Node
## Flashes a hit target by driving the damage-flash shader parameters.
##
## Works with any ShaderMaterial under the target that declares the shared
## uniforms `damage_flash`, `flash_color` and `flash_strength` (Package 2's
## damage_flash shader). Flash strength goes from 1 to 0 over the category's
## flash duration, on the real clock so it completes during hit-stop.
## This node never replaces a material: fighters keep their own shaders.

## Uniform that switches the flash on in the shader.
const PARAM_ENABLED: StringName = &"damage_flash"
## Uniform holding the flash colour.
const PARAM_COLOR: StringName = &"flash_color"
## Uniform holding the current flash amount (1 = full, 0 = none).
const PARAM_STRENGTH: StringName = &"flash_strength"
## Optional uniform: when present, critical hits invert the target's colours.
const PARAM_INVERT: StringName = &"flash_invert"

# Each entry: { "materials": Array[ShaderMaterial], "elapsed": float, "duration": float }
var _active_flashes: Array[Dictionary] = []
var _last_ticks_usec: int = 0
var _warned_targets: Dictionary = {}


## Keeps fading flashes while the simulation is paused or frozen.
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)


## Clears every flash before the node leaves the tree.
func _exit_tree() -> void:
	reset()


## Flashes `target` (and its children) in `flash_color` for `duration` real seconds.
## Returns how many materials were driven; 0 means the target has no compatible shader.
## `strength_scale` (0.0-1.0) dims the flash: reduced-flashing mode plays the
## target tint at a fraction of full strength instead of dropping it entirely
## (the full-screen flash is the one that goes away completely).
func flash(target: CanvasItem, flash_color: Color, duration: float, invert: bool = false, strength_scale: float = 1.0) -> int:
	if target == null or not is_instance_valid(target) or duration <= 0.0:
		return 0
	var materials: Array[ShaderMaterial] = []
	_collect_materials(target, materials)
	if materials.is_empty():
		_warn_missing_shader(target)
		return 0
	_end_flashes_using(materials)
	for flash_material: ShaderMaterial in materials:
		flash_material.set_shader_parameter(PARAM_COLOR, flash_color)
		_set_enabled(flash_material, true)
		flash_material.set_shader_parameter(PARAM_STRENGTH, clampf(strength_scale, 0.0, 1.0))
		if _has_uniform(flash_material, PARAM_INVERT):
			flash_material.set_shader_parameter(PARAM_INVERT, invert)
	_active_flashes.append({"materials": materials, "elapsed": 0.0, "duration": duration, "strength_scale": clampf(strength_scale, 0.0, 1.0)})
	if not is_processing():
		_last_ticks_usec = Time.get_ticks_usec()
		set_process(true)
	return materials.size()


## Ends every flash immediately and leaves all materials un-flashed.
func reset() -> void:
	for entry: Dictionary in _active_flashes:
		_finish(entry["materials"])
	_active_flashes.clear()
	set_process(false)


## True while any target is still flashing.
func is_flashing() -> bool:
	return not _active_flashes.is_empty()


## Lowers flash strength over real time and switches finished flashes off.
func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var real_delta: float = float(now - _last_ticks_usec) / 1000000.0
	_last_ticks_usec = now
	advance(real_delta)


## Advances all flashes by real seconds. Public so tests can step time deterministically.
func advance(real_delta: float) -> void:
	for index: int in range(_active_flashes.size() - 1, -1, -1):
		var entry: Dictionary = _active_flashes[index]
		entry["elapsed"] += real_delta
		var materials: Array[ShaderMaterial] = entry["materials"]
		if entry["elapsed"] >= entry["duration"]:
			_finish(materials)
			_active_flashes.remove_at(index)
			continue
		var strength: float = float(entry["strength_scale"]) * (1.0 - entry["elapsed"] / entry["duration"])
		for flash_material: ShaderMaterial in materials:
			flash_material.set_shader_parameter(PARAM_STRENGTH, strength)
	if _active_flashes.is_empty():
		set_process(false)


## Gathers every compatible ShaderMaterial on the target and below it.
func _collect_materials(node: Node, into: Array[ShaderMaterial]) -> void:
	var item: CanvasItem = node as CanvasItem
	if item != null:
		var shader_material: ShaderMaterial = item.material as ShaderMaterial
		if shader_material != null and not into.has(shader_material) and _has_uniform(shader_material, PARAM_STRENGTH):
			into.append(shader_material)
	for child: Node in node.get_children():
		_collect_materials(child, into)


## True when the material's shader declares the named uniform.
func _has_uniform(shader_material: ShaderMaterial, uniform_name: StringName) -> bool:
	return _uniform_type(shader_material, uniform_name) != TYPE_NIL


## Variant type of a shader uniform, or TYPE_NIL when the shader does not declare it.
func _uniform_type(shader_material: ShaderMaterial, uniform_name: StringName) -> int:
	if shader_material.shader == null:
		return TYPE_NIL
	for uniform: Dictionary in shader_material.shader.get_shader_uniform_list():
		if uniform["name"] == uniform_name:
			return uniform["type"]
	return TYPE_NIL


## Writes the on/off uniform in whichever type the shader declared it (bool or float).
func _set_enabled(shader_material: ShaderMaterial, enabled: bool) -> void:
	match _uniform_type(shader_material, PARAM_ENABLED):
		TYPE_BOOL:
			shader_material.set_shader_parameter(PARAM_ENABLED, enabled)
		TYPE_FLOAT, TYPE_INT:
			shader_material.set_shader_parameter(PARAM_ENABLED, 1.0 if enabled else 0.0)


## A new flash on the same materials replaces the old one instead of fighting it.
func _end_flashes_using(materials: Array[ShaderMaterial]) -> void:
	for index: int in range(_active_flashes.size() - 1, -1, -1):
		var existing: Array[ShaderMaterial] = _active_flashes[index]["materials"]
		for flash_material: ShaderMaterial in materials:
			if existing.has(flash_material):
				_active_flashes.remove_at(index)
				break


## Leaves the materials exactly un-flashed.
func _finish(materials: Array[ShaderMaterial]) -> void:
	for flash_material: ShaderMaterial in materials:
		flash_material.set_shader_parameter(PARAM_STRENGTH, 0.0)
		_set_enabled(flash_material, false)
		if _has_uniform(flash_material, PARAM_INVERT):
			flash_material.set_shader_parameter(PARAM_INVERT, false)


## Warns once per target when no damage-flash shader is present (integration gap, not a crash).
func _warn_missing_shader(target: CanvasItem) -> void:
	var id: int = target.get_instance_id()
	if _warned_targets.has(id):
		return
	_warned_targets[id] = true
	push_warning("DamageFlash: '%s' has no material with the '%s' uniform; target flash skipped." % [
		target.name, PARAM_STRENGTH])
