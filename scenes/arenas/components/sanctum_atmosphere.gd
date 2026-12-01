class_name SanctumAtmosphere
extends Node2D

# Drives Broken Sanctum ambient modulation, capped dynamic lights (<= 4), distant lightning pulses, and wind-driven dust particles.
const MAX_ACTIVE_LIGHTS: int = 4

@export var canvas_modulate_path: NodePath
@export var dust_particles_path: NodePath
@export var lightning_light_path: NodePath
@export var energy_material_targets: Array[NodePath] = []
@export var base_ambient_color: Color = Color(0.86, 0.90, 0.98, 1.0)
@export var lightning_ambient_color: Color = Color(0.96, 0.98, 1.0, 1.0)
@export var lightning_interval_min: float = 5.5
@export var lightning_interval_max: float = 11.0
@export var enable_lightning: bool = true

var _canvas_modulate: CanvasModulate = null
var _dust_particles: CPUParticles2D = null
var _lightning_light: PointLight2D = null
var _energy_targets: Array[CanvasItem] = []
var _lightning_cooldown: float = 4.0
var _lightning_flash_timer: float = 0.0
var _lightning_peak_energy: float = 0.85
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

# Initializes atmosphere nodes, enforces the 4-light mobile cap, and schedules the first distant lightning pulse.
func _ready() -> void:
	_rng.randomize()
	_resolve_nodes()
	enforce_light_budget()
	if _canvas_modulate != null:
		_canvas_modulate.color = base_ambient_color
	if _lightning_light != null:
		_lightning_light.energy = 0.0
	_schedule_next_lightning()

# Updates distant lightning decay and subtle energy shader breathing each frame.
func _process(delta: float) -> void:
	_update_lightning(delta)
	_update_energy_pulse()

# Resolves optional child/exported references safely so the component works standalone or embedded.
func _resolve_nodes() -> void:
	if not canvas_modulate_path.is_empty():
		_canvas_modulate = get_node_or_null(canvas_modulate_path) as CanvasModulate
	if _canvas_modulate == null:
		_canvas_modulate = get_node_or_null("SanctumCanvasModulate") as CanvasModulate

	if not dust_particles_path.is_empty():
		_dust_particles = get_node_or_null(dust_particles_path) as CPUParticles2D
	if _dust_particles == null:
		_dust_particles = get_node_or_null("WindDustParticles") as CPUParticles2D

	if not lightning_light_path.is_empty():
		_lightning_light = get_node_or_null(lightning_light_path) as PointLight2D
	if _lightning_light == null:
		_lightning_light = get_node_or_null("SanctumLights/DistantLightningLight") as PointLight2D

	_energy_targets.clear()
	for target_path: NodePath in energy_material_targets:
		var item: CanvasItem = get_node_or_null(target_path) as CanvasItem
		if item != null:
			_energy_targets.append(item)

# Ensures no more than MAX_ACTIVE_LIGHTS (4) PointLight2D nodes are enabled inside this atmosphere subtree.
func enforce_light_budget() -> int:
	var lights: Array[PointLight2D] = []
	_collect_point_lights(self, lights)
	var active_count: int = 0
	for light: PointLight2D in lights:
		if light.enabled:
			active_count += 1
			if active_count > MAX_ACTIVE_LIGHTS:
				light.enabled = false
				light.visible = false
				active_count -= 1
	return active_count

# Recursively gathers PointLight2D nodes under the given root.
func _collect_point_lights(root: Node, out_lights: Array[PointLight2D]) -> void:
	for child: Node in root.get_children():
		if child is PointLight2D:
			out_lights.append(child as PointLight2D)
		_collect_point_lights(child, out_lights)

# Triggers an immediate distant storm flash without obscuring foreground silhouettes.
func trigger_lightning_pulse(peak_energy: float = 0.85, duration: float = 0.24) -> void:
	_lightning_peak_energy = clampf(peak_energy, 0.0, 1.4)
	_lightning_flash_timer = maxf(duration, 0.05)

# Advances the distant lightning timer and fades CanvasModulate and PointLight2D back to ambient levels.
func _update_lightning(delta: float) -> void:
	if _lightning_flash_timer > 0.0:
		_lightning_flash_timer = maxf(0.0, _lightning_flash_timer - delta)
		var pulse_ratio: float = clampf(_lightning_flash_timer / 0.24, 0.0, 1.0)
		# Double-flicker envelope typical of distant storm lightning.
		var flicker: float = pulse_ratio * (0.65 + 0.35 * sin(pulse_ratio * PI * 3.0))
		if _lightning_light != null and _lightning_light.enabled:
			_lightning_light.energy = _lightning_peak_energy * flicker
		if _canvas_modulate != null:
			_canvas_modulate.color = base_ambient_color.lerp(lightning_ambient_color, flicker * 0.45)
		return

	if _lightning_light != null:
		_lightning_light.energy = 0.0
	if _canvas_modulate != null and _canvas_modulate.color != base_ambient_color:
		_canvas_modulate.color = base_ambient_color

	if not enable_lightning:
		return

	_lightning_cooldown -= delta
	if _lightning_cooldown <= 0.0:
		trigger_lightning_pulse(_rng.randf_range(0.60, 0.95), _rng.randf_range(0.18, 0.30))
		_schedule_next_lightning()

# Modulates registered energy stream and floor crack materials smoothly over time.
func _update_energy_pulse() -> void:
	if _energy_targets.is_empty():
		return
	var wave: float = 0.65 + 0.15 * sin(float(Time.get_ticks_msec()) * 0.0024)
	for item: CanvasItem in _energy_targets:
		var shader_mat: ShaderMaterial = item.material as ShaderMaterial
		if shader_mat != null:
			shader_mat.set_shader_parameter("energy_intensity", wave)

# Picks the next randomized interval for distant storm lightning.
func _schedule_next_lightning() -> void:
	_lightning_cooldown = _rng.randf_range(minf(lightning_interval_min, lightning_interval_max), maxf(lightning_interval_min, lightning_interval_max))

# Returns the current count of enabled PointLight2D nodes under this atmosphere controller.
func get_active_light_count() -> int:
	var lights: Array[PointLight2D] = []
	_collect_point_lights(self, lights)
	var count: int = 0
	for light: PointLight2D in lights:
		if light.enabled and light.visible:
			count += 1
	return count
