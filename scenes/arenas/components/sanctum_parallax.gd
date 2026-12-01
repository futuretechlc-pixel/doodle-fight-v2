class_name SanctumParallax
extends Node2D

# Configures and updates the six-layer parallax background so camera pan, zoom, and wide mobile aspect ratios never expose empty margins.
const DEFAULT_SCROLL_FACTORS: Array[float] = [0.05, 0.15, 0.30, 0.55, 0.85, 1.00]
const BASE_ART_WIDTH: float = 2560.0
const BASE_VIEWPORT_SIZE: Vector2 = Vector2(1280.0, 720.0)

@export var layer_paths: Array[NodePath] = []
@export var scroll_factors: Array[float] = [0.05, 0.15, 0.30, 0.55, 0.85, 1.00]
@export var max_horizontal_pan: float = 420.0
@export var min_camera_zoom: float = 0.85
@export var max_camera_zoom: float = 1.25

var _layers: Array[Parallax2D] = []
var _layer_sprites: Array[Sprite2D] = []
# True once _collect_layers has run. The public getters check it so the
# layer list is correct even when asked before _ready runs (see
# _ensure_layers).
var _layers_collected: bool = false
var _last_camera_pos: Vector2 = Vector2.INF
var _last_camera_zoom: Vector2 = Vector2.INF
var _last_viewport_size: Vector2 = Vector2.INF

# Resolves parallax layer references, applies target scroll factors, and fits layer coverage to the current viewport.
func _ready() -> void:
	_collect_layers()
	apply_scroll_factors()
	update_framing(Vector2(640.0, 360.0), Vector2.ONE)

# Collects Parallax2D nodes from explicit paths or direct child order.
func _collect_layers() -> void:
	_layers.clear()
	_layer_sprites.clear()
	_layers_collected = true

	if not layer_paths.is_empty():
		for path: NodePath in layer_paths:
			var node: Node = get_node_or_null(path)
			if node is Parallax2D:
				_register_layer(node as Parallax2D)
	else:
		for child: Node in get_children():
			if child is Parallax2D:
				_register_layer(child as Parallax2D)

# Registers a Parallax2D layer and caches its primary Sprite2D child for coverage scaling.
func _register_layer(layer: Parallax2D) -> void:
	_layers.append(layer)
	var sprite: Sprite2D = null
	for child: Node in layer.get_children():
		if child is Sprite2D:
			sprite = child as Sprite2D
			break
	_layer_sprites.append(sprite)

# Applies the six-layer VEILBREAK scroll speeds (0.05 through 1.00) to each Parallax2D node.
func apply_scroll_factors() -> void:
	var count: int = _layers.size()
	for i: int in range(count):
		var factor: float = 1.0
		if i < scroll_factors.size():
			factor = scroll_factors[i]
		elif i < DEFAULT_SCROLL_FACTORS.size():
			factor = DEFAULT_SCROLL_FACTORS[i]
		_layers[i].scroll_scale = Vector2(factor, factor * 0.35)

# Updates horizontal centering and minimum scale so zoomed-out or 20:9 cameras never reveal empty edges.
func update_framing(camera_center: Vector2, camera_zoom: Vector2) -> void:
	var viewport_size: Vector2 = get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		viewport_size = BASE_VIEWPORT_SIZE

	if camera_center.is_equal_approx(_last_camera_pos) and camera_zoom.is_equal_approx(_last_camera_zoom) and viewport_size.is_equal_approx(_last_viewport_size):
		return

	_last_camera_pos = camera_center
	_last_camera_zoom = camera_zoom
	_last_viewport_size = viewport_size

	var effective_zoom_x: float = maxf(camera_zoom.x, 0.25)
	var effective_zoom_y: float = maxf(camera_zoom.y, 0.25)
	var visible_width: float = viewport_size.x / effective_zoom_x
	var visible_height: float = viewport_size.y / effective_zoom_y

	# Ensure artwork width covers both ultra-wide aspect ratios (up to 20:9+) and maximum horizontal camera pan.
	var required_width: float = visible_width + (max_horizontal_pan * 2.0) + 128.0
	var width_scale: float = maxf(1.0, required_width / BASE_ART_WIDTH)
	var height_scale: float = maxf(1.0, (visible_height + 64.0) / BASE_VIEWPORT_SIZE.y)
	var cover_scale: float = maxf(width_scale, height_scale)

	for i: int in range(_layers.size()):
		var layer: Parallax2D = _layers[i]
		var factor: float = layer.scroll_scale.x
		# Anchor distant layers around the arena midpoint while preserving depth parallax offset.
		layer.scroll_offset.x = (BASE_VIEWPORT_SIZE.x * 0.5) * (1.0 - factor)
		var sprite: Sprite2D = _layer_sprites[i]
		if sprite != null and i < _layers.size() - 1:
			sprite.scale = Vector2(cover_scale, cover_scale)

# Makes sure the layers are collected even when a caller asks before
# _ready runs. A SceneTree harness (the graphics audit) instantiates the
# arena and queries it inside _initialize, where the root is not inside
# the tree yet and _ready has not fired — without this, get_layer_count()
# reports 0 even though all six layers exist in the scene. Collecting
# here is safe: the children are part of the instantiated scene, and
# get_node_or_null resolves them without the tree.
func _ensure_layers() -> void:
	if _layers_collected:
		return
	_collect_layers()
	apply_scroll_factors()


# Returns the configured layer count for validation and audit checks.
func get_layer_count() -> int:
	_ensure_layers()
	return _layers.size()

# Returns a copy of the active horizontal scroll scales for each parallax layer.
func get_scroll_scales() -> Array[float]:
	_ensure_layers()
	var scales: Array[float] = []
	for layer: Parallax2D in _layers:
		scales.append(layer.scroll_scale.x)
	return scales
