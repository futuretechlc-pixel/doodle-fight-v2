extends Node2D
## Central entry point for all combat feedback (the `EffectsManager` autoload).
##
## Receives resolved hits from Package 3 (EventBus.attack_connected + HitData)
## and animation events from Package 1 (trail_enable, trail_disable,
## sound_whoosh), and turns them into hit-stop, slow motion, camera shake and
## zoom, impact particles, flashes, slash trails and sound.
## It is presentation only: it never changes health, stamina or positions.
##
## No class_name on purpose: the autoload is registered as `EffectsManager`,
## and a global class with the same name would clash with it.

## Emitted after the effects for one hit have been started.
signal hit_effect_played(category: StringName, at_position: Vector2)

const IMPACT_SCENE: PackedScene = preload("res://scenes/effects/impact_effect.tscn")
const TRAIL_SCENE: PackedScene = preload("res://scenes/effects/slash_trail.tscn")
const DUST_CONFIG_PATH: String = "res://assets/effects/dust_ground/dust_ground.tres"
const TRAIL_CONFIG_PATH: String = "res://assets/effects/%s/%s.tres"
## Contract location of weapon resources (COMBAT-CONTRACT.md §1), read only for `trail_color`.
const WEAPON_RESOURCE_PATH: String = "res://resources/weapons/%s.tres"

## Performance budget: most particles alive at once (COMBAT-CONTRACT.md §7).
const MAX_ACTIVE_PARTICLES: int = 120
## Impact nodes created up front and reused for every hit.
const IMPACT_POOL_SIZE: int = 8
## Colour used when the attacker's energy colour is not known.
const IMPACT_WHITE: Color = Color("f4f7ff")
## The three slash colour sets, keyed by identifier.
const TRAIL_SET_IDS: Array[StringName] = [&"slash_cyan", &"slash_amber", &"slash_red"]

## Trail geometry per weapon: Line2D width in pixels, and whether to use the wide Polygon2D sheet.
const WEAPON_TRAIL_PROFILES: Dictionary = {
	&"vesper_blade": {"width": 10.0, "wide": false},
	&"twin_fangs": {"width": 6.0, "wide": false},
	&"iron_reaver": {"width": 16.0, "wide": true},
}

## Animation events from Package 1's contract that need no effect response.
const IGNORED_ANIMATION_EVENTS: Array[StringName] = [
	&"attack_started", &"hitbox_enable", &"hitbox_disable", &"attack_recovery",
]

@onready var hit_stop: TimeScaleController = $HitStop
@onready var camera_effects: CameraEffects = $CameraEffects
@onready var screen_flash: ScreenFlash = $ScreenFlash
@onready var damage_flash: DamageFlash = $DamageFlash
@onready var combat_audio: CombatAudio = $CombatAudio
@onready var _impact_container: Node2D = $ImpactEffects
@onready var _trail_container: Node2D = $SlashTrails

var _library: HitEffectLibrary = HitEffectLibrary.new()
var _dust_config: HitEffectConfig = null
var _trail_configs: Dictionary = {}
var _weapon_colors: Dictionary = {}

var _free_impacts: Array[ImpactEffect] = []
# Oldest first, so the oldest effect is the one recycled under pressure.
var _active_impacts: Array[ImpactEffect] = []

# fighter instance id -> Array of { "trail": SlashTrail, "tip": Node2D, "base": Node2D, "weapon_id": StringName }
var _trails_by_fighter: Dictionary = {}
# Fighter instance ids whose tree_exiting signal is already being watched.
var _watched_fighters: Dictionary = {}
var _current_scene_id: int = 0
var _random: RandomNumberGenerator = RandomNumberGenerator.new()


## Loads configurations, builds the impact pool and connects to the EventBus if it exists.
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_random.randomize()
	if not _library.load_all():
		push_error("EffectsManager: hit effect configurations are invalid; see errors above.")
	_dust_config = load(DUST_CONFIG_PATH) as HitEffectConfig
	for trail_id: StringName in TRAIL_SET_IDS:
		_trail_configs[trail_id] = load(TRAIL_CONFIG_PATH % [trail_id, trail_id]) as SlashTrailConfig
	for index: int in IMPACT_POOL_SIZE:
		var impact: ImpactEffect = IMPACT_SCENE.instantiate() as ImpactEffect
		impact.name = "Impact%d" % index
		_impact_container.add_child(impact)
		impact.finished.connect(_on_impact_finished)
		_free_impacts.append(impact)
	var event_bus: Node = get_node_or_null("/root/EventBus")
	if event_bus != null:
		connect_event_bus(event_bus)


## Watches for scene changes so no effect, slow motion or camera offset outlives its scene.
func _process(_delta: float) -> void:
	var scene: Node = get_tree().current_scene
	var scene_id: int = scene.get_instance_id() if scene != null else 0
	if scene_id != _current_scene_id:
		if _current_scene_id != 0:
			reset_all()
		_current_scene_id = scene_id


## Leaves the engine and camera clean when the manager itself is removed.
func _exit_tree() -> void:
	reset_all()


# --- Combat events (Package 3) ---------------------------------------------

## Connects to the shared EventBus. Called automatically for the `EventBus` autoload.
func connect_event_bus(event_bus: Node) -> void:
	if not event_bus.has_signal(&"attack_connected"):
		push_error("EffectsManager: EventBus has no 'attack_connected' signal (COMBAT-CONTRACT.md §3.1).")
		return
	if not event_bus.is_connected(&"attack_connected", _on_attack_connected):
		event_bus.connect(&"attack_connected", _on_attack_connected)


## EventBus.attack_connected(attacker, defender, hit_data) handler.
func _on_attack_connected(_attacker: Node, _defender: Node, hit_data: Object) -> void:
	play_hit(hit_data)


## Plays the full feedback for one resolved hit described by Package 3's HitData.
## Only reads the contract fields; returns false if the hit type is not one of the six categories.
func play_hit(hit_data: Object) -> bool:
	if hit_data == null:
		push_error("EffectsManager: play_hit called with null hit data.")
		return false
	var category: StringName = resolve_category(hit_data.get(&"hit_type"), hit_data.get(&"is_critical") == true)
	var attacker: Node = hit_data.get(&"attacker") as Node
	var defender: Node = hit_data.get(&"defender") as Node
	var hit_position: Vector2 = hit_data.get(&"hit_position")
	var hit_direction: Vector2 = hit_data.get(&"hit_direction")
	var accent: Color = get_accent_color(attacker, hit_data.get(&"weapon_id"))
	return play_hit_effect(category, hit_position, hit_direction, defender, accent)


## Maps HitData.hit_type to an effect category.
## Package 3 owns classification; the only adjustment made here is that a light or
## heavy hit flagged `is_critical` uses the critical feedback.
func resolve_category(hit_type: Variant, is_critical: bool) -> StringName:
	var category: StringName = StringName(str(hit_type)) if hit_type != null else &""
	if is_critical and (category == &"light" or category == &"heavy"):
		return &"critical"
	return category


## Plays the feedback for a category at a global position.
## `defender` (optional) receives the target flash; `accent` tints sparks and rings.
func play_hit_effect(category: StringName, at_position: Vector2, direction: Vector2 = Vector2.RIGHT,
		defender: Node = null, accent: Color = IMPACT_WHITE) -> bool:
	if not _library.has_category(category):
		push_error("EffectsManager: unknown hit category '%s'; no effect played." % category)
		return false
	var config: HitEffectConfig = _library.get_config(category)

	hit_stop.request_hit_stop(config.hit_stop_frames)
	if config.has_slow_motion():
		hit_stop.request_slow_motion(config.slow_motion_scale, config.slow_motion_duration)
	camera_effects.shake(config.shake_intensity, config.shake_duration)
	camera_effects.zoom_punch(config.camera_zoom, config.get_hit_stop_seconds() + config.slow_motion_duration)

	_spawn_impact(config, at_position, direction, accent)
	screen_flash.flash(config.screen_flash_alpha, config.flash_duration)
	if defender is CanvasItem:
		damage_flash.flash(defender as CanvasItem, IMPACT_WHITE, config.flash_duration, config.invert_target_flash)
	for sound_id: StringName in config.sound_ids:
		combat_audio.play(sound_id)
	hit_effect_played.emit(category, at_position)
	return true


## Puffs dust at a ground position (landing, knockback, getting knocked down).
func play_ground_dust(at_position: Vector2) -> void:
	if _dust_config != null:
		_spawn_impact(_dust_config, at_position, Vector2.UP, IMPACT_WHITE)


# --- Animation events (Package 1) ------------------------------------------

## Registers a weapon's trail for a fighter. Call once when the weapon is equipped.
## `tip` is a node at the weapon tip; `base` (optional) sits at the blade base for wide trails.
## `trail_set_id` is slash_cyan / slash_amber / slash_red (see trail_set_for_color).
## Twin Fangs registers twice, once per blade.
func register_weapon_trail(fighter: Node, tip: Node2D, base: Node2D, weapon_id: StringName,
		trail_set_id: StringName = &"slash_cyan") -> SlashTrail:
	if fighter == null or tip == null:
		push_error("EffectsManager: register_weapon_trail needs a fighter and a weapon tip node.")
		return null
	var config: SlashTrailConfig = _trail_configs.get(trail_set_id) as SlashTrailConfig
	if config == null:
		push_error("EffectsManager: unknown trail set '%s'." % trail_set_id)
		return null
	if not WEAPON_TRAIL_PROFILES.has(weapon_id):
		push_error("EffectsManager: no trail profile for weapon '%s'." % weapon_id)
		return null
	var profile: Dictionary = WEAPON_TRAIL_PROFILES[weapon_id]
	var trail: SlashTrail = TRAIL_SCENE.instantiate() as SlashTrail
	_trail_container.add_child(trail)
	trail.apply_config(config)
	trail.weapon_id = weapon_id
	trail.width = profile["width"]
	trail.wide = profile["wide"] and base != null
	var fighter_id: int = fighter.get_instance_id()
	if not _trails_by_fighter.has(fighter_id):
		_trails_by_fighter[fighter_id] = []
	if not _watched_fighters.has(fighter_id):
		# Clean up automatically when the fighter leaves the tree; connected once per
		# fighter so re-equipping a weapon never connects the signal twice.
		_watched_fighters[fighter_id] = true
		fighter.tree_exiting.connect(_on_fighter_exiting.bind(fighter), CONNECT_ONE_SHOT)
	_trails_by_fighter[fighter_id].append({"trail": trail, "tip": tip, "base": base, "weapon_id": weapon_id})
	return trail


## Drops a fighter's trails when the fighter leaves the scene tree.
func _on_fighter_exiting(fighter: Node) -> void:
	_watched_fighters.erase(fighter.get_instance_id())
	unregister_fighter(fighter)


## Removes every trail registered for a fighter (weapon swap, fighter removed).
func unregister_fighter(fighter: Node) -> void:
	if fighter == null:
		return
	var fighter_id: int = fighter.get_instance_id()
	for entry: Dictionary in _trails_by_fighter.get(fighter_id, []):
		var trail: SlashTrail = entry["trail"]
		if is_instance_valid(trail):
			trail.queue_free()
	_trails_by_fighter.erase(fighter_id)


## Feeds one of Package 1's animation events for a fighter into the effects system.
## Handles trail_enable, trail_disable, sound_whoosh and attack_finished; returns true if handled.
func handle_animation_event(fighter: Node, event_name: StringName) -> bool:
	if fighter == null:
		return false
	var entries: Array = _trails_by_fighter.get(fighter.get_instance_id(), [])
	match event_name:
		&"trail_enable":
			for entry: Dictionary in entries:
				if is_instance_valid(entry["tip"]):
					(entry["trail"] as SlashTrail).begin(entry["tip"], entry["base"])
			return true
		&"trail_disable", &"attack_finished":
			# attack_finished also closes the trail in case an interrupted attack skipped trail_disable.
			for entry: Dictionary in entries:
				(entry["trail"] as SlashTrail).end()
			return true
		&"sound_whoosh":
			if entries.is_empty():
				push_warning("EffectsManager: sound_whoosh for '%s' but no weapon is registered." % fighter.name)
				return false
			combat_audio.play_swing(entries[0]["weapon_id"])
			return true
	if not IGNORED_ANIMATION_EVENTS.has(event_name):
		push_warning("EffectsManager: unknown animation event '%s'." % event_name)
	return false


## Picks the slash colour set closest to an energy colour (e.g. WeaponData.trail_color).
func trail_set_for_color(energy_color: Color) -> StringName:
	var best_id: StringName = TRAIL_SET_IDS[0]
	var best_distance: float = INF
	for trail_id: StringName in TRAIL_SET_IDS:
		var config: SlashTrailConfig = _trail_configs.get(trail_id) as SlashTrailConfig
		if config == null:
			continue
		var difference: Color = config.color - energy_color
		var distance: float = difference.r * difference.r + difference.g * difference.g + difference.b * difference.b
		if distance < best_distance:
			best_distance = distance
			best_id = trail_id
	return best_id


# --- Shared services -------------------------------------------------------

## Tells the camera controller which Camera2D to shake and zoom (the arena camera).
func register_camera(camera: Camera2D) -> void:
	camera_effects.set_camera(camera)


## Energy colour for an attacker: its registered trail colour, else the weapon resource's
## `trail_color`, else Impact White.
func get_accent_color(attacker: Node, weapon_id: Variant) -> Color:
	if attacker != null:
		var entries: Array = _trails_by_fighter.get(attacker.get_instance_id(), [])
		if not entries.is_empty() and is_instance_valid(entries[0]["trail"]):
			return (entries[0]["trail"] as SlashTrail).color
	var id: StringName = StringName(str(weapon_id)) if weapon_id != null else &""
	if id == &"":
		return IMPACT_WHITE
	if not _weapon_colors.has(id):
		var color: Color = IMPACT_WHITE
		var path: String = WEAPON_RESOURCE_PATH % id
		if ResourceLoader.exists(path):
			var trail_color: Variant = load(path).get(&"trail_color")
			if trail_color is Color:
				color = trail_color
		_weapon_colors[id] = color
	return _weapon_colors[id]


## Particles currently alive across all impact effects.
func get_active_particle_count() -> int:
	var total: int = 0
	for impact: ImpactEffect in _active_impacts:
		total += impact.get_particle_count()
	return total


## Number of impact effects currently playing.
func get_active_impact_count() -> int:
	return _active_impacts.size()


## Read-only access to a category's configuration (HUD, AI or tests may want timings).
func get_hit_config(category: StringName) -> HitEffectConfig:
	return _library.get_config(category) if _library.has_category(category) else null


## Stops everything: time scale, camera, flashes, particles, trails and sound.
## Called on scene change; safe to call at any time (round reset, pause to menu).
func reset_all() -> void:
	hit_stop.reset()
	camera_effects.reset()
	screen_flash.reset()
	damage_flash.reset()
	combat_audio.stop_all()
	for impact: ImpactEffect in _active_impacts.duplicate():
		impact.stop()
	for fighter_id: int in _trails_by_fighter:
		for entry: Dictionary in _trails_by_fighter[fighter_id]:
			if is_instance_valid(entry["trail"]):
				(entry["trail"] as SlashTrail).clear()


## Takes an impact node from the pool, keeps the particle budget, and plays it.
func _spawn_impact(config: HitEffectConfig, at_position: Vector2, direction: Vector2, accent: Color) -> void:
	var sparks: int = _random.randi_range(config.spark_min, config.spark_max)
	var shadow: int = config.shadow_amount
	var smoke: int = config.smoke_amount
	# The newest hit matters most: retire the oldest effects until the new one fits.
	while not _active_impacts.is_empty() and (
			_free_impacts.is_empty()
			or get_active_particle_count() + sparks + shadow + smoke > MAX_ACTIVE_PARTICLES):
		_active_impacts[0].stop()
	var impact: ImpactEffect = _free_impacts.pop_back()
	_active_impacts.append(impact)
	impact.play(config, at_position, direction, accent, sparks, shadow, smoke)


## Returns a finished impact node to the pool.
func _on_impact_finished(impact: ImpactEffect) -> void:
	_active_impacts.erase(impact)
	if not _free_impacts.has(impact):
		_free_impacts.append(impact)
