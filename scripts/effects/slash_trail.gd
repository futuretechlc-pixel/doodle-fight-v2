class_name SlashTrail
extends Node2D
## Weapon slash trail that follows the weapon tip.
##
## Two geometries share one sampler: a Line2D ribbon traced by the tip alone
## (light weapons) and a Polygon2D sheet stretched between the blade base and
## the tip (wide trails for heavy weapons). Points are stored in global
## coordinates so the trail stays in the air while the fighter moves on.

## Emitted when the trail has completely faded after end().
signal finished

## Upper bound on stored samples; keeps geometry cost flat on mobile.
const MAX_POINTS: int = 24
## Minimum tip travel in pixels before a new sample is stored.
const MIN_SAMPLE_DISTANCE: float = 3.0

## Stable identifier of the weapon this trail belongs to (e.g. &"vesper_blade").
var weapon_id: StringName = &""
## Trail thickness in pixels (Line2D mode).
var width: float = 10.0
## Trail energy colour.
var color: Color = Color.WHITE
## Colour of the newest part of the trail.
var core_color: Color = Color.WHITE
## Seconds a sample stays visible.
var duration: float = 0.18
## Opacity over a sample's life; null means a linear fade.
var fade_curve: Curve = null
## When true the trail is a Polygon2D sheet between base and tip.
var wide: bool = false

var _line: Line2D
var _polygon: Polygon2D
var _gradient: Gradient = Gradient.new()
var _tip: Node2D = null
var _base: Node2D = null
var _emitting: bool = false
# Parallel arrays: sample positions (global) and their ages in seconds.
var _tip_points: PackedVector2Array = PackedVector2Array()
var _base_points: PackedVector2Array = PackedVector2Array()
var _ages: PackedFloat32Array = PackedFloat32Array()


## Builds the two geometry nodes once; the trail draws in global space.
func _ready() -> void:
	top_level = true
	global_position = Vector2.ZERO
	z_index = 10
	var additive: CanvasItemMaterial = CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_line = Line2D.new()
	_line.name = "Line"
	_line.joint_mode = Line2D.LINE_JOINT_ROUND
	_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	_line.material = additive
	_line.gradient = _gradient
	_line.width_curve = _build_taper_curve()
	add_child(_line)
	_polygon = Polygon2D.new()
	_polygon.name = "Sheet"
	_polygon.material = additive
	add_child(_polygon)
	set_process(false)


## Copies colour, duration and fade from a colour-set resource.
func apply_config(config: SlashTrailConfig) -> void:
	color = config.color
	core_color = config.core_color
	duration = config.duration
	fade_curve = config.fade_curve


## Starts sampling. `tip` is the weapon tip; `base` (optional) is the blade base for wide trails.
func begin(tip: Node2D, base: Node2D = null) -> void:
	_tip = tip
	_base = base
	_emitting = tip != null
	_clear_points()
	set_process(_emitting)
	if _emitting:
		_sample()
		_rebuild()


## Stops sampling; the existing trail keeps fading and then emits `finished`.
func end() -> void:
	_emitting = false


## Shows a ready-made arc between two points (used for the parry's defensive arc).
## `bulge` pushes the middle of the arc sideways, in pixels.
func play_arc(start_position: Vector2, end_position: Vector2, bulge: float = 0.0) -> void:
	_emitting = false
	_clear_points()
	var normal: Vector2 = (end_position - start_position).orthogonal().normalized()
	var steps: int = 10
	for step: int in steps + 1:
		var weight: float = float(step) / float(steps)
		var point: Vector2 = start_position.lerp(end_position, weight) + normal * bulge * sin(weight * PI)
		_tip_points.append(point)
		_base_points.append(point)
		# Earlier points are older so the arc dissolves from its start.
		_ages.append(duration * 0.5 * (1.0 - weight))
	set_process(true)
	_rebuild()


## Immediately removes the trail (scene change, fighter removed).
func clear() -> void:
	_emitting = false
	_clear_points()
	_rebuild()
	set_process(false)


## True while the trail is sampling the weapon.
func is_emitting() -> bool:
	return _emitting


## True while any part of the trail is still visible.
func is_trail_visible() -> bool:
	return _ages.size() > 0


## Global position of the newest sample (the weapon tip), or Vector2.ZERO if empty.
func get_head_position() -> Vector2:
	return _tip_points[_tip_points.size() - 1] if _tip_points.size() > 0 else Vector2.ZERO


## Number of samples currently stored.
func get_point_count() -> int:
	return _tip_points.size()


## Ages samples, drops expired ones, takes a new sample and rebuilds the geometry.
func _process(delta: float) -> void:
	if _emitting and (_tip == null or not is_instance_valid(_tip)):
		# The weapon disappeared mid-swing; let what is drawn fade out.
		_emitting = false
	for index: int in _ages.size():
		_ages[index] += delta
	while _ages.size() > 0 and _ages[0] >= duration:
		_remove_oldest()
	if _emitting:
		_sample()
	_rebuild()
	if not _emitting and _ages.size() == 0:
		set_process(false)
		finished.emit()


## Stores the current tip (and base) position if the weapon moved far enough.
func _sample() -> void:
	var tip_position: Vector2 = _tip.global_position
	var base_position: Vector2 = tip_position
	if _base != null and is_instance_valid(_base):
		base_position = _base.global_position
	var count: int = _tip_points.size()
	if count > 0 and _tip_points[count - 1].distance_to(tip_position) < MIN_SAMPLE_DISTANCE:
		# Keep the head glued to the tip without growing the arrays.
		_tip_points[count - 1] = tip_position
		_base_points[count - 1] = base_position
		return
	if count >= MAX_POINTS:
		_remove_oldest()
	_tip_points.append(tip_position)
	_base_points.append(base_position)
	_ages.append(0.0)


## Drops the oldest sample from all three parallel arrays.
func _remove_oldest() -> void:
	_tip_points.remove_at(0)
	_base_points.remove_at(0)
	_ages.remove_at(0)


## Empties the sample arrays.
func _clear_points() -> void:
	_tip_points.clear()
	_base_points.clear()
	_ages.clear()


## Opacity of a sample from its age, shaped by the fade curve.
func _alpha_for_age(age: float) -> float:
	var life: float = clampf(age / maxf(duration, 0.001), 0.0, 1.0)
	if fade_curve != null:
		return clampf(fade_curve.sample_baked(life), 0.0, 1.0)
	return 1.0 - life


## Rebuilds whichever geometry is active from the current samples.
func _rebuild() -> void:
	var count: int = _tip_points.size()
	_line.visible = not wide and count >= 2
	_polygon.visible = wide and count >= 2
	if count < 2:
		return
	if wide:
		_rebuild_sheet(count)
	else:
		_rebuild_line(count)


## Line2D mode: points follow the tip, colour fades along the line by sample age.
func _rebuild_line(count: int) -> void:
	_line.width = width
	_line.points = _tip_points
	var offsets: PackedFloat32Array = PackedFloat32Array()
	var colors: PackedColorArray = PackedColorArray()
	for index: int in count:
		var weight: float = float(index) / float(count - 1)
		offsets.append(weight)
		var tint: Color = color.lerp(core_color, weight * weight)
		tint.a *= _alpha_for_age(_ages[index])
		colors.append(tint)
	_gradient.offsets = offsets
	_gradient.colors = colors


## Polygon2D mode: a sheet whose outer edge follows the tip and inner edge the blade base.
func _rebuild_sheet(count: int) -> void:
	var vertices: PackedVector2Array = PackedVector2Array()
	var colors: PackedColorArray = PackedColorArray()
	for index: int in count:
		var tint: Color = color.lerp(core_color, float(index) / float(count - 1))
		tint.a *= _alpha_for_age(_ages[index])
		vertices.append(_tip_points[index])
		colors.append(tint)
	for index: int in range(count - 1, -1, -1):
		# The inner edge is fully transparent so the sheet feathers toward the hand.
		var inner: Color = color
		inner.a = 0.0
		var pulled: Vector2 = _tip_points[index].lerp(_base_points[index], 0.65)
		vertices.append(pulled)
		colors.append(inner)
	_polygon.polygon = vertices
	_polygon.vertex_colors = colors


## Width profile: thin at the old end, full width at the weapon.
func _build_taper_curve() -> Curve:
	var curve: Curve = Curve.new()
	curve.add_point(Vector2(0.0, 0.0))
	curve.add_point(Vector2(0.6, 0.8))
	curve.add_point(Vector2(1.0, 1.0))
	return curve
