class_name BrokenSanctumArena
extends Node2D

# Root controller for the Broken Sanctum arena providing fighter staging, camera framing/zoom/pan controls, and atmosphere integration.
signal arena_ready(arena_node: Node2D)
signal camera_updated(center: Vector2, zoom: Vector2)

const ARENA_ID: StringName = &"broken_sanctum"
const BASE_VIEWPORT_SIZE: Vector2 = Vector2(1280.0, 720.0)
const GROUND_Y: float = 560.0
const STAGE_CENTER_X: float = 640.0
const DEFAULT_CAMERA_CENTER: Vector2 = Vector2(640.0, 360.0)
const MAX_PAN_OFFSET: float = 260.0
const MIN_ZOOM: float = 0.85
const MAX_ZOOM: float = 1.25

@export var default_zoom: float = 1.0
@export var pan_smoothing: float = 10.0

@onready var _parallax: SanctumParallax = $SanctumParallax
@onready var _atmosphere: SanctumAtmosphere = $SanctumAtmosphere
@onready var _camera: Camera2D = $ArenaCamera
@onready var _fighter_container: Node2D = $FighterContainer
@onready var _spawn_1: Marker2D = $SpawnPoints/Fighter1Spawn
@onready var _spawn_2: Marker2D = $SpawnPoints/Fighter2Spawn
@onready var _stage_center: Marker2D = $SpawnPoints/StageCenter
@onready var _lights_root: Node2D = $SanctumLights

var _target_camera_center: Vector2 = DEFAULT_CAMERA_CENTER
var _target_camera_zoom: Vector2 = Vector2.ONE
var _preview_fighters: Array[Node2D] = []

# Configures initial camera framing, parallax alignment, and notifies listeners that the arena is ready.
func _ready() -> void:
	_target_camera_zoom = Vector2(default_zoom, default_zoom)
	if _camera != null:
		_camera.position = DEFAULT_CAMERA_CENTER
		_camera.zoom = _target_camera_zoom
		_camera.position_smoothing_speed = pan_smoothing
	if _parallax != null:
		_parallax.update_framing(DEFAULT_CAMERA_CENTER, _target_camera_zoom)
	if _atmosphere != null:
		_atmosphere.enforce_light_budget()
	arena_ready.emit(self)

# Updates smooth camera motion and keeps parallax coverage synced with pan, zoom, and viewport aspect ratio.
func _process(delta: float) -> void:
	if _camera == null:
		return

	if not _camera.position_smoothing_enabled:
		_camera.position = _camera.position.lerp(_target_camera_center, clampf(pan_smoothing * delta, 0.0, 1.0))
	_camera.zoom = _camera.zoom.lerp(_target_camera_zoom, clampf(pan_smoothing * delta, 0.0, 1.0))

	if _parallax != null:
		_parallax.update_framing(_camera.position, _camera.zoom)

# Entry point for external game flow/combat controllers to mount fighters into the arena.
# get_spawn_position returns a GLOBAL (world) position, but the fighter
# is parented to _fighter_container, so its position is LOCAL to the
# container. The global spawn must be converted to container-local
# space; assigning the global position directly double-counts the
# container offset (640, 560) and lands the fighter off-screen.
func mount_fighter(fighter_node: Node2D, slot_index: int = 0) -> void:
	if fighter_node == null or _fighter_container == null:
		return

	if fighter_node.get_parent() != null:
		fighter_node.get_parent().remove_child(fighter_node)
	_fighter_container.add_child(fighter_node)
	fighter_node.position = _fighter_container.to_local(get_spawn_position(slot_index))

# Returns world coordinates for fighter slots (0 = left spawn, 1 = right spawn, otherwise stage center).
func get_spawn_position(slot_index: int) -> Vector2:
	if slot_index == 0 and _spawn_1 != null:
		return _spawn_1.global_position
	if slot_index == 1 and _spawn_2 != null:
		return _spawn_2.global_position
	if _stage_center != null:
		return _stage_center.global_position
	return Vector2(STAGE_CENTER_X, GROUND_Y)

# Sets desired camera center and zoom while clamping within safe arena bounds so void edges never appear.
func set_camera_framing(world_center: Vector2, zoom_scalar: float, snap_immediate: bool = false) -> void:
	var clamped_zoom: float = clampf(zoom_scalar, MIN_ZOOM, MAX_ZOOM)
	var min_x: float = STAGE_CENTER_X - MAX_PAN_OFFSET
	var max_x: float = STAGE_CENTER_X + MAX_PAN_OFFSET
	var clamped_x: float = clampf(world_center.x, min_x, max_x)
	var clamped_y: float = clampf(world_center.y, 290.0, 410.0)

	_target_camera_center = Vector2(clamped_x, clamped_y)
	_target_camera_zoom = Vector2(clamped_zoom, clamped_zoom)

	if _camera != null and snap_immediate:
		var prev_smooth: bool = _camera.position_smoothing_enabled
		_camera.position_smoothing_enabled = false
		_camera.position = _target_camera_center
		_camera.zoom = _target_camera_zoom
		_camera.position_smoothing_enabled = prev_smooth

	if _parallax != null:
		_parallax.update_framing(_target_camera_center, _target_camera_zoom)

	camera_updated.emit(_target_camera_center, _target_camera_zoom)

# Spawns temporary placeholder silhouette fighters (210 px reference height) for standalone arena or visual testing.
func spawn_temporary_silhouettes() -> void:
	clear_temporary_silhouettes()
	if _fighter_container == null:
		return

	var left_dummy: Node2D = _create_placeholder_silhouette("TempSilhouette_Left", Color(0.035, 0.043, 0.075, 1.0), Color(0.259, 0.914, 1.0, 1.0))
	var right_dummy: Node2D = _create_placeholder_silhouette("TempSilhouette_Right", Color(0.035, 0.043, 0.075, 1.0), Color(1.0, 0.71, 0.278, 1.0))

	mount_fighter(left_dummy, 0)
	mount_fighter(right_dummy, 1)
	_preview_fighters.append(left_dummy)
	_preview_fighters.append(right_dummy)

# Removes any temporary silhouette nodes created for standalone preview/testing.
func clear_temporary_silhouettes() -> void:
	for node: Node2D in _preview_fighters:
		if is_instance_valid(node):
			node.queue_free()
	_preview_fighters.clear()

# Builds a lightweight 210 px tall silhouette stand-in without depending on Package 1 assets.
func _create_placeholder_silhouette(node_name: String, body_color: Color, accent_color: Color) -> Node2D:
	var root := Node2D.new()
	root.name = node_name

	# Head + torso + legs approximated to the 210 px character height contract.
	var torso := Polygon2D.new()
	torso.name = "TorsoSilhouette"
	torso.color = body_color
	torso.polygon = PackedVector2Array([
		Vector2(-18, -158),
		Vector2(18, -158),
		Vector2(12, -82),
		Vector2(-12, -82),
	])
	root.add_child(torso)

	var head := Polygon2D.new()
	head.name = "HeadSilhouette"
	head.color = body_color
	head.polygon = PackedVector2Array([
		Vector2(-11, -210),
		Vector2(11, -210),
		Vector2(13, -182),
		Vector2(-13, -182),
	])
	root.add_child(head)

	var left_leg := Polygon2D.new()
	left_leg.name = "LeftLegSilhouette"
	left_leg.color = body_color
	left_leg.polygon = PackedVector2Array([
		Vector2(-13, -82),
		Vector2(-2, -82),
		Vector2(-6, 0),
		Vector2(-20, 0),
	])
	root.add_child(left_leg)

	var right_leg := Polygon2D.new()
	right_leg.name = "RightLegSilhouette"
	right_leg.color = body_color
	right_leg.polygon = PackedVector2Array([
		Vector2(2, -82),
		Vector2(13, -82),
		Vector2(20, 0),
		Vector2(6, 0),
	])
	root.add_child(right_leg)

	var accent_line := Line2D.new()
	accent_line.name = "EnergyAccent"
	accent_line.width = 3.0
	accent_line.default_color = accent_color
	accent_line.points = PackedVector2Array([
		Vector2(-14, -148),
		Vector2(14, -148),
	])
	root.add_child(accent_line)

	return root

# Counts active PointLight2D nodes in the arena for mobile budget verification.
func get_active_light_count() -> int:
	if _lights_root == null:
		return 0
	return _count_enabled_lights(_lights_root)

# Recursively counts enabled and visible PointLight2D nodes under a parent node.
func _count_enabled_lights(node: Node) -> int:
	var total: int = 0
	for child: Node in node.get_children():
		if child is PointLight2D:
			var light := child as PointLight2D
			if light.enabled and light.visible:
				total += 1
		total += _count_enabled_lights(child)
	return total
