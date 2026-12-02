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

## Hit-feel tiers (game-feel skill): every hit or death is one tier, and one
## feedback() call plays that tier's whole bundle, so the game stays
## proportional — a light jab never gets a death's shake. Normal hit =
## medium; boss hit and kill = large.
const TIER_SMALL: StringName = &"small"
const TIER_MEDIUM: StringName = &"medium"
const TIER_LARGE: StringName = &"large"
## Tier -> contract category used when the caller has no category of its own.
## Medium is the normal hit: the light bundle's 3-frame stop is 0.05 s, the
## skill's medium 0.04-0.06 s. Large is the critical bundle; a fatal hit
## overrides it with the kill bundle (see feedback()).
const TIER_CATEGORY: Dictionary = {
	TIER_SMALL: &"block",
	TIER_MEDIUM: &"light",
	TIER_LARGE: &"critical",
}
## Contract category -> tier, so the existing play_hit path keeps its frozen
## contract bundle while the tier still drives the new physical extras
## (knockback, squash). Heavy and parry are medium-tier hits with a heavier
## bundle; only critical hits and kills are large.
const CATEGORY_TIER: Dictionary = {
	&"light": TIER_MEDIUM,
	&"block": TIER_SMALL,
	&"heavy": TIER_MEDIUM,
	&"parry": TIER_MEDIUM,
	&"critical": TIER_LARGE,
	&"kill": TIER_LARGE,
}
## Knockback slide force in px/s per tier (the game-feel lab's numbers: 320
## force against 900 friction settles in about a third of a second; medium
## is a nudge, large is a shove, small does not move the body at all).
const TIER_KNOCKBACK_FORCE: Dictionary = {
	TIER_SMALL: 0.0,
	TIER_MEDIUM: 200.0,
	TIER_LARGE: 380.0,
}
## Squash amount per tier: how far the target stretches along the hit axis
## (1.0 = no deformation). Large is still well under the skill's 1.3 cartoon
## pop — a fighting game reads at a fraction of that.
const TIER_SQUASH: Dictionary = {
	TIER_SMALL: 0.0,
	TIER_MEDIUM: 0.10,
	TIER_LARGE: 0.20,
}
## Squash spring-back time in real seconds (the tween ignores time scale, so
## the pose settles even while the hit-stop freeze is still holding).
const SQUASH_DURATION: float = 0.18
## Real seconds after a kill bundle during which a second kill bundle on the
## same fighter is skipped: the death signal fires right after the killing
## hit in the same resolve_hit call, and replaying the whole bundle would
## double the flash, the sound and the shake.
const KILL_DEDUPE_WINDOW_SECONDS: float = 0.25
## Damage-flash strength while reduced flashing is on: the target tint stays
## readable, only the full-screen flash is dropped entirely.
const REDUCED_FLASH_DAMAGE_SCALE: float = 0.35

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
# Hit-feel toggles from the settings file (GameSettings): shake strength
# scales the shake and the zoom punch, reduced flashing drops the
# full-screen flash and dims the target flash. Loaded in _ready; the
# settings menu refreshes them through reload_hit_feel_settings().
var _shake_strength: float = 1.0
var _reduced_flashing: bool = false
# Fighter instance id -> real-time msec of its last kill bundle (dedupe, see
# KILL_DEDUPE_WINDOW_SECONDS above).
var _last_kill_feedback_msec: Dictionary = {}
# Fighter instance id -> last hit direction, so the death handler can shove
# the body the way the killing blow travelled (it has no attacker to ask).
var _last_hit_direction: Dictionary = {}
# Visual-node instance id -> { "tween": Tween, "base_scale": Vector2,
# "visual": Node2D } for squash tweens in flight. A retrigger kills the old
# tween first, so two hits never fight over the same scale.
var _active_squash: Dictionary = {}


## Loads configurations, builds the impact pool and connects to the EventBus if it exists.
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_random.randomize()
	reload_hit_feel_settings()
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
	# Deaths arrive on the same bus (CombatManager.fighter_defeated). A bus
	# without that signal (the Package 4 test mock, which only declares the
	# signals Package 4 consumed when it was written) simply has no deaths
	# to report, so this connection is optional, never an error.
	if event_bus.has_signal(&"fighter_defeated") and not event_bus.is_connected(&"fighter_defeated", _on_fighter_defeated):
		event_bus.connect(&"fighter_defeated", _on_fighter_defeated)


## EventBus.attack_connected(attacker, defender, hit_data) handler.
func _on_attack_connected(_attacker: Node, defender: Node, hit_data: Object) -> void:
	play_hit(hit_data, defender)


## EventBus.fighter_defeated(fighter) handler. The killing hit already
## played the large bundle a moment ago (attack_connected fires before
## fighter_defeated in the same resolve_hit call), so this replays nothing:
## it makes the same feedback() call, which dedupes the bundle and runs only
## the death extras — the shove, the squash and the ground dust — in the
## direction the killing blow travelled.
func _on_fighter_defeated(fighter: Node) -> void:
	if fighter == null:
		return
	var at_position: Vector2 = _fighter_feet_position(fighter) + Vector2(0, -110)
	var direction: Vector2 = _last_hit_direction.get(fighter.get_instance_id(), Vector2.RIGHT)
	feedback(TIER_LARGE, at_position, direction, fighter, IMPACT_WHITE, &"kill", true)


## Plays the full feedback for one resolved hit described by Package 3's HitData.
## A thin adapter over feedback(): the hit type maps to a tier (normal hit =
## medium, boss hit and kill = large) and the contract category is kept, so
## the frozen bundle values are unchanged. `defender_override` is the fighter
## handle the combat signal carried; it wins over HitData.defender, because
## HitData only stores Node2D defenders while the real fighter handle is the
## FighterController (a plain Node) — so HitData.defender is null in a real
## duel while the signal has the fighter. Returns false if the hit type is
## not one of the six categories.
func play_hit(hit_data: Object, defender_override: Node = null) -> bool:
	if hit_data == null:
		push_error("EffectsManager: play_hit called with null hit data.")
		return false
	var category: StringName = resolve_category(hit_data.get(&"hit_type"), hit_data.get(&"is_critical") == true)
	var attacker: Node = hit_data.get(&"attacker") as Node
	var defender: Node = defender_override if defender_override != null else hit_data.get(&"defender") as Node
	var hit_position: Vector2 = hit_data.get(&"hit_position")
	var hit_direction: Vector2 = hit_data.get(&"hit_direction")
	var accent: Color = get_accent_color(attacker, hit_data.get(&"weapon_id"))
	return feedback(tier_for_category(category), hit_position, hit_direction, defender, accent, category, category == &"kill")


## Maps HitData.hit_type to an effect category.
## Package 3 owns classification; the only adjustment made here is that a light or
## heavy hit flagged `is_critical` uses the critical feedback.
func resolve_category(hit_type: Variant, is_critical: bool) -> StringName:
	var category: StringName = StringName(str(hit_type)) if hit_type != null else &""
	if is_critical and (category == &"light" or category == &"heavy"):
		return &"critical"
	return category


## The tier for a contract category (normal hit = medium, boss hit and kill =
## large). Unknown categories fall back to medium rather than failing: the
## caller still gets a readable hit while the category error is reported by
## feedback().
func tier_for_category(category: StringName) -> StringName:
	return CATEGORY_TIER.get(category, TIER_MEDIUM)


## The single entry point for hit and death feedback (game-feel skill: one
## feedback(tier, pos) call per event, so the whole game stays proportional).
## Every hit and death path calls this: play_hit, play_hit_effect and the
## fighter_defeated handler are thin adapters over it.
## `tier` drives the physical extras (knockback force, squash amount) and,
## when `category` is empty, picks the contract bundle (medium -> light,
## large -> critical). `category`, when given, is the contract bundle to play
## (the frozen values are never retuned here). `fatal` marks a killing blow:
## the bundle becomes the kill bundle and the death extras (ground dust)
## run; it is implied when the category is "kill".
## A fatal call on a fighter that already got its kill bundle a moment ago
## (the death signal follows the killing hit in the same resolve_hit call)
## skips the bundle and runs only the physical extras, so the flash, sound
## and shake are never doubled. Returns false for an unknown category.
func feedback(tier: StringName, at_position: Vector2, direction: Vector2 = Vector2.RIGHT,
		defender: Node = null, accent: Color = IMPACT_WHITE, category: StringName = &"",
		fatal: bool = false) -> bool:
	# An explicit category is honoured as given (and an unknown one is
	# rejected, not silently swapped); with no category, a fatal hit plays
	# the kill bundle and any other hit plays its tier's bundle.
	var resolved_category: StringName
	if category != &"":
		if not _library.has_category(category):
			push_error("EffectsManager: unknown hit category '%s'; no effect played." % category)
			return false
		resolved_category = category
	elif fatal:
		resolved_category = &"kill"
	else:
		resolved_category = TIER_CATEGORY.get(tier, &"light")
	var is_fatal: bool = fatal or resolved_category == &"kill"
	var config: HitEffectConfig = _library.get_config(resolved_category)
	# The killing hit already played this bundle a moment ago (see the
	# dedupe window above): skip the bundle, run only the death extras.
	var duplicate_kill: bool = is_fatal and _is_recent_kill(defender)
	if not duplicate_kill:
		_play_bundle(config, at_position, direction, defender, accent)
		if is_fatal and defender != null:
			_last_kill_feedback_msec[defender.get_instance_id()] = Time.get_ticks_msec()
		hit_effect_played.emit(resolved_category, at_position)
	if defender != null and direction != Vector2.ZERO:
		_last_hit_direction[defender.get_instance_id()] = direction
	_play_physical_extras(tier, defender, direction, is_fatal)
	return true


## Plays the feedback for a category at a global position.
## `defender` (optional) receives the target flash; `accent` tints sparks and rings.
## Kept for the existing callers (and the Package 4 validators): it is the
## same feedback() call with the tier the category maps to.
func play_hit_effect(category: StringName, at_position: Vector2, direction: Vector2 = Vector2.RIGHT,
		defender: Node = null, accent: Color = IMPACT_WHITE) -> bool:
	return feedback(tier_for_category(category), at_position, direction, defender, accent, category, category == &"kill")


## Reloads the hit-feel toggles from the settings file. The settings menu
## calls this after the player saves, so a changed shake strength applies
## without restarting the duel.
func reload_hit_feel_settings() -> void:
	_shake_strength = GameSettings.get_shake_strength()
	_reduced_flashing = GameSettings.is_reduced_flashing()


## Overrides the hit-feel toggles in memory (tests and the settings menu use
## this so they do not need a settings file on disk). Values are clamped to
## their real ranges; this does not write the settings file.
func set_hit_feel_settings(shake_strength: float, reduced_flashing: bool) -> void:
	_shake_strength = clampf(shake_strength, 0.0, 1.0)
	_reduced_flashing = reduced_flashing


## The shake-strength multiplier in effect right now (0.0 = no shake).
func get_shake_strength() -> float:
	return _shake_strength


## True when reduced flashing is in effect right now.
func is_reduced_flashing() -> bool:
	return _reduced_flashing


## Plays the contract bundle for one category: hit-stop, slow motion, shake,
## zoom, impact particles, flashes and sound. The values come from the
## category's frozen contract config; only the accessibility toggles scale
## them — shake strength scales the shake and the zoom punch (at 0 the
## camera does not move at all), reduced flashing drops the full-screen
## flash and dims the target flash to a readable tint.
func _play_bundle(config: HitEffectConfig, at_position: Vector2, direction: Vector2, defender: Node, accent: Color) -> void:
	hit_stop.request_hit_stop(config.hit_stop_frames)
	if config.has_slow_motion():
		hit_stop.request_slow_motion(config.slow_motion_scale, config.slow_motion_duration)
	var shake: float = config.shake_intensity * _shake_strength
	if shake > 0.0:
		camera_effects.shake(shake, config.shake_duration)
	var zoom: float = 1.0 + (config.camera_zoom - 1.0) * _shake_strength
	camera_effects.zoom_punch(zoom, config.get_hit_stop_seconds() + config.slow_motion_duration)
	_spawn_impact(config, at_position, direction, accent)
	if not _reduced_flashing:
		screen_flash.flash(config.screen_flash_alpha, config.flash_duration)
	# The defender handle is the FighterController (a plain Node), so the
	# target flash needs the fighter's visual root — the same resolution the
	# squash uses. Checking `defender is CanvasItem` directly never fires
	# for a real fighter (the controller is not a CanvasItem), so without
	# this the damage flash silently never played in a real duel.
	var flash_target: CanvasItem = _visual_root_for(defender) as CanvasItem
	if flash_target == null and defender is CanvasItem:
		flash_target = defender as CanvasItem
	if flash_target != null:
		var damage_scale: float = REDUCED_FLASH_DAMAGE_SCALE if _reduced_flashing else 1.0
		damage_flash.flash(flash_target, IMPACT_WHITE, config.flash_duration, config.invert_target_flash, damage_scale)
	for sound_id: StringName in config.sound_ids:
		combat_audio.play(sound_id)


## The physical half of a hit: a positional shove, a squash-and-stretch pop
## on the target's visuals, and ground dust at a killing blow. These are the
## layers Package 4 never had — its knockback was only an animation clip and
## its squash did not exist. Every layer is duck-typed, so test doubles and
## non-fighter targets simply skip the layers they cannot do.
func _play_physical_extras(tier: StringName, defender: Node, direction: Vector2, fatal: bool) -> void:
	if defender == null:
		return
	var force: float = float(TIER_KNOCKBACK_FORCE.get(tier, 0.0))
	if force > 0.0 and direction != Vector2.ZERO and defender.has_method("apply_knockback"):
		defender.apply_knockback(direction, force)
	var squash: float = float(TIER_SQUASH.get(tier, 0.0))
	if squash > 0.0:
		_apply_squash(defender, squash)
	if fatal:
		play_ground_dust(_fighter_feet_position(defender))


## Stretches the target's SkeletonContainer along the hit axis and springs it
## back to its rest scale with an overshoot ease (game-feel skill: keep area
## roughly constant, spring back, end exactly at rest). Only the visual
## container scales — never the physics body — and the facing flip (+/-1 on
## x) is part of the rest scale, so a turned fighter squashes correctly too.
## A retrigger kills the running tween first, so two hits never fight over
## the same scale; the tween ignores time scale, so the pose settles even
## while the hit-stop freeze is still holding.
func _apply_squash(defender: Node, amount: float) -> void:
	var visual: Node2D = _visual_root_for(defender)
	if visual == null:
		return
	var key: int = visual.get_instance_id()
	var old_entry: Dictionary = _active_squash.get(key, {})
	var base_scale: Vector2 = old_entry.get("base_scale", visual.scale)
	if old_entry.has("tween") and is_instance_valid(old_entry["tween"]):
		(old_entry["tween"] as Tween).kill()
	visual.scale = Vector2(base_scale.x * (1.0 + amount), base_scale.y * (1.0 - amount * 0.6))
	var tween: Tween = visual.create_tween().set_ignore_time_scale(true)
	tween.tween_property(visual, "scale", base_scale, SQUASH_DURATION).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_active_squash[key] = {"tween": tween, "base_scale": base_scale, "visual": visual}
	tween.finished.connect(_on_squash_finished.bind(key, tween))


## A squash tween finished on its own: forget the entry (the tween already
## left the scale exactly at its rest value). A retrigger replaces the entry
## first, so only the tween that still owns the entry may clear it.
func _on_squash_finished(key: int, tween: Tween) -> void:
	var entry: Dictionary = _active_squash.get(key, {})
	if entry.is_empty() or entry.get("tween") != tween:
		return
	_active_squash.erase(key)


## The Node2D whose scale the squash may touch: the fighter's
## SkeletonContainer (visuals only — the physics body never scales, and the
## facing flip writes this same node's scale.x, so it is the one place a
## squash and a turn cannot disagree). Returns null for anything that is not
## a fighter (test sprites, mock doubles), so those targets skip squash.
func _visual_root_for(defender: Node) -> Node2D:
	var root: Node = null
	if defender is Node2D and defender.get_node_or_null("SkeletonContainer") != null:
		root = defender
	elif defender != null and defender.get_parent() != null:
		root = defender.get_parent()
	if root == null:
		return null
	return root.get_node_or_null("SkeletonContainer") as Node2D


## World position of a fighter's feet: the fighter root's origin sits on the
## floor (the pelvis rest is 81 px above it), so the root position is the
## dust position. Falls back to the origin when the defender has no body in
## the tree (a test double).
func _fighter_feet_position(defender: Node) -> Vector2:
	if defender is Node2D:
		return (defender as Node2D).global_position
	if defender != null and defender.get_parent() is Node2D:
		return (defender.get_parent() as Node2D).global_position
	return Vector2.ZERO


## True when this fighter got a kill bundle inside the dedupe window (the
## death signal follows the killing hit in the same resolve_hit call). A
## defender the manager cannot identify (null) never counts as recent, so
## bundle-less calls such as the category-value tests are unaffected.
func _is_recent_kill(defender: Node) -> bool:
	if defender == null:
		return false
	var last_msec: int = int(_last_kill_feedback_msec.get(defender.get_instance_id(), -1))
	if last_msec < 0:
		return false
	return Time.get_ticks_msec() - last_msec <= int(KILL_DEDUPE_WINDOW_SECONDS * 1000.0)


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
	# A squash left mid-tween would freeze the fighter at a stretched scale:
	# kill every squash tween and put each visual back at its rest scale.
	for key: int in _active_squash:
		var squash_entry: Dictionary = _active_squash[key]
		if squash_entry.has("tween") and is_instance_valid(squash_entry["tween"]):
			(squash_entry["tween"] as Tween).kill()
		var visual: Node2D = squash_entry.get("visual") as Node2D
		if visual != null and is_instance_valid(visual):
			visual.scale = squash_entry.get("base_scale", Vector2.ONE)
	_active_squash.clear()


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
