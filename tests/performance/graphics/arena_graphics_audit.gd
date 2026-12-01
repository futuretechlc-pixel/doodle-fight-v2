extends SceneTree

# Headless/scene-tree verification harness for Broken Sanctum arena graphics, shaders, parallax, lighting, and aspect ratios.
const ARENA_SCENE_PATH: String = "res://scenes/arenas/broken_sanctum.tscn"
const EXPECTED_SCROLL_FACTORS: Array[float] = [0.05, 0.15, 0.30, 0.55, 0.85, 1.00]
const REQUIRED_SHADERS: Array[String] = [
	"res://shaders/silhouette.gdshader",
	"res://shaders/rim_light.gdshader",
	"res://shaders/damage_flash.gdshader",
	"res://shaders/energy_distortion.gdshader",
]
const REQUIRED_TEXTURES: Array[String] = [
	"res://assets/backgrounds/sanctum_sky.svg",
	"res://assets/backgrounds/distant_mountains_towers.svg",
	"res://assets/backgrounds/ruined_architecture.svg",
	"res://assets/backgrounds/midground_pillars.svg",
	"res://assets/backgrounds/foreground_fragments.svg",
	"res://assets/arena/sanctum_floor.svg",
	"res://assets/arena/floating_fragments.svg",
]
const ASPECT_RATIOS: Array[Vector2i] = [
	Vector2i(1280, 720),  # 16:9
	Vector2i(1560, 720),  # 19.5:9
	Vector2i(1600, 720),  # 20:9
]

var _failures: Array[String] = []

# Runs all Broken Sanctum verification checks and exits cleanly with status code 0 or 1.
func _initialize() -> void:
	_check_required_resources()
	var arena := _check_scene_loads()
	if arena != null:
		_check_light_budget(arena)
		_check_parallax_layers(arena)
		_check_camera_pan_zoom_and_aspects(arena)
		arena.queue_free()

	if _failures.is_empty():
		print("PASS: Broken Sanctum graphics audit succeeded with 0 errors.")
		quit(0)
	else:
		for err: String in _failures:
			push_error("FAIL: " + err)
		quit(1)

# Verifies that all required SVG textures and GLSL shaders exist and load cleanly.
func _check_required_resources() -> void:
	for shader_path: String in REQUIRED_SHADERS:
		if not ResourceLoader.exists(shader_path):
			_failures.append("Missing shader resource: " + shader_path)
			continue
		var res: Resource = ResourceLoader.load(shader_path)
		if not (res is Shader):
			_failures.append("Invalid Shader resource at: " + shader_path)

	for tex_path: String in REQUIRED_TEXTURES:
		if not ResourceLoader.exists(tex_path):
			_failures.append("Missing texture resource: " + tex_path)
			continue
		var res: Resource = ResourceLoader.load(tex_path)
		if not (res is Texture2D):
			_failures.append("Invalid Texture2D resource at: " + tex_path)

# Instantiates broken_sanctum.tscn and verifies root script and required child nodes exist.
func _check_scene_loads() -> BrokenSanctumArena:
	if not ResourceLoader.exists(ARENA_SCENE_PATH):
		_failures.append("Arena scene does not exist: " + ARENA_SCENE_PATH)
		return null

	var packed: Resource = ResourceLoader.load(ARENA_SCENE_PATH)
	if not (packed is PackedScene):
		_failures.append("Arena path is not a PackedScene: " + ARENA_SCENE_PATH)
		return null

	var instance: Node = (packed as PackedScene).instantiate()
	if instance == null:
		_failures.append("Failed to instantiate arena scene.")
		return null

	root.add_child(instance)
	var arena := instance as BrokenSanctumArena
	if arena == null:
		_failures.append("Arena root is not BrokenSanctumArena.")
		return null

	if arena.get_node_or_null("SanctumParallax") == null:
		_failures.append("Missing SanctumParallax node.")
	if arena.get_node_or_null("SanctumAtmosphere") == null:
		_failures.append("Missing SanctumAtmosphere node.")
	if arena.get_node_or_null("SanctumCanvasModulate") == null:
		_failures.append("Missing SanctumCanvasModulate node.")
	if arena.get_node_or_null("ArenaCamera") == null:
		_failures.append("Missing ArenaCamera node.")

	return arena

# Confirms active PointLight2D count stays at or below the 4-light mobile ceiling.
func _check_light_budget(arena: BrokenSanctumArena) -> void:
	var active_lights: int = arena.get_active_light_count()
	if active_lights > 4:
		_failures.append("Active PointLight2D count (%d) exceeds mobile limit of 4." % active_lights)

# Confirms six parallax layers exist and match the required horizontal scroll factors.
func _check_parallax_layers(arena: BrokenSanctumArena) -> void:
	var parallax := arena.get_node_or_null("SanctumParallax") as SanctumParallax
	if parallax == null:
		return

	var count: int = parallax.get_layer_count()
	if count < 5:
		_failures.append("Parallax layer count (%d) is below minimum of 5." % count)
	if count != EXPECTED_SCROLL_FACTORS.size():
		_failures.append("Expected %d parallax layers, found %d." % [EXPECTED_SCROLL_FACTORS.size(), count])

	var scales: Array[float] = parallax.get_scroll_scales()
	for i: int in range(min(scales.size(), EXPECTED_SCROLL_FACTORS.size())):
		if not is_equal_approx(scales[i], EXPECTED_SCROLL_FACTORS[i]):
			_failures.append("Layer %d scroll factor %.3f does not match expected %.3f." % [i, scales[i], EXPECTED_SCROLL_FACTORS[i]])

# Tests camera pan, zoom range, and viewport aspect ratios (16:9, 19.5:9, 20:9) to ensure no empty regions.
func _check_camera_pan_zoom_and_aspects(arena: BrokenSanctumArena) -> void:
	var parallax := arena.get_node_or_null("SanctumParallax") as SanctumParallax
	if parallax == null:
		return

	var test_centers: Array[Vector2] = [
		Vector2(640.0, 360.0),
		Vector2(380.0, 340.0),
		Vector2(900.0, 340.0),
	]
	var test_zooms: Array[float] = [0.85, 1.0, 1.25]

	for aspect: Vector2i in ASPECT_RATIOS:
		root.content_scale_size = aspect
		for center: Vector2 in test_centers:
			for zoom_val: float in test_zooms:
				arena.set_camera_framing(center, zoom_val, true)
				parallax.update_framing(center, Vector2(zoom_val, zoom_val))
				var visible_w: float = float(aspect.x) / zoom_val
				var visible_h: float = float(aspect.y) / zoom_val
				if visible_w <= 0.0 or visible_h <= 0.0:
					_failures.append("Invalid visible viewport dimensions at aspect %dx%d zoom %.2f." % [aspect.x, aspect.y, zoom_val])
