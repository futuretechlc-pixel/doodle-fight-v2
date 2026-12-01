class_name ImpactEffect
extends Node2D
## One pooled, reusable impact visual.
##
## The same node renders all six hit categories; a HitEffectConfig decides how
## many sparks and ink fragments fly and which shapes (slash mark, energy ring,
## ink burst, contact flash) appear. Everything is blood-free: sparks, ink,
## shadow fragments and energy only.

## Emitted when every part of the effect has finished and the node can be reused.
signal finished(effect: ImpactEffect)

const SPARK_TEXTURE: Texture2D = preload("res://assets/effects/weapon_sparks/spark.png")
const GLOW_TEXTURE: Texture2D = preload("res://assets/effects/weapon_sparks/glow_dot.png")
const SLASH_TEXTURE: Texture2D = preload("res://assets/effects/weapon_sparks/slash_mark.png")
const INK_TEXTURE: Texture2D = preload("res://assets/effects/shadow_splash/ink_splat.png")
const SHARD_TEXTURE: Texture2D = preload("res://assets/effects/shadow_splash/shadow_shard.png")
const RING_TEXTURE: Texture2D = preload("res://assets/effects/energy_ring/energy_ring.png")
const BURST_TEXTURE: Texture2D = preload("res://assets/effects/defeat_burst/defeat_burst.png")
const SMOKE_TEXTURE: Texture2D = preload("res://assets/effects/dust_ground/smoke_puff.png")

## Palette colours from the shared visual direction.
const IMPACT_WHITE: Color = Color("f4f7ff")
const SILHOUETTE: Color = Color("090b13")
const SECONDARY_SHADOW: Color = Color("171c2b")
const METAL_SPARK: Color = Color("e5eaf2")

## Seconds the slash mark, burst and contact flash stay on screen.
const SHAPE_SECONDS: float = 0.16
## Half-size of the ring texture in pixels, used to convert a radius into a scale.
const RING_TEXTURE_RADIUS: float = 128.0

var _sparks: CPUParticles2D
var _shadow: CPUParticles2D
var _shards: CPUParticles2D
var _smoke: CPUParticles2D
var _ring: Sprite2D
var _slash: Sprite2D
var _burst: Sprite2D
var _contact: Sprite2D

var _elapsed: float = 0.0
var _total_seconds: float = 0.0
var _ring_seconds: float = 0.0
var _ring_scale: float = 0.0
var _slash_scale: float = 0.0
var _burst_scale: float = 0.0
var _contact_scale: float = 0.0
var _particle_count: int = 0
var _is_playing: bool = false


## Builds the emitters and shape sprites once; they are reconfigured on every play().
func _ready() -> void:
	z_index = 10
	var additive: CanvasItemMaterial = CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_burst = _make_sprite("Burst", BURST_TEXTURE, null)
	_shadow = _make_emitter("ShadowParticles", INK_TEXTURE, null, false)
	_shards = _make_emitter("ShadowShards", SHARD_TEXTURE, null, false)
	_smoke = _make_emitter("Smoke", SMOKE_TEXTURE, null, false)
	_ring = _make_sprite("EnergyRing", RING_TEXTURE, additive)
	_slash = _make_sprite("SlashMark", SLASH_TEXTURE, additive)
	_sparks = _make_emitter("ImpactParticles", SPARK_TEXTURE, additive, true)
	_contact = _make_sprite("ContactFlash", GLOW_TEXTURE, additive)
	visible = false
	set_process(false)


## Plays the effect for `config` at a global position.
## `direction` is the hit direction (sparks fly along it); `accent` is the attacker's energy colour.
## The three particle counts are decided by the manager so the particle budget holds.
func play(config: HitEffectConfig, at_position: Vector2, direction: Vector2, accent: Color,
		spark_count: int, shadow_count: int, smoke_count: int) -> void:
	global_position = at_position
	var hit_direction: Vector2 = direction.normalized() if direction.length_squared() > 0.0 else Vector2.RIGHT
	var spark_color: Color = accent if config.sparks_use_accent_color else METAL_SPARK
	_configure_sparks(config, hit_direction, spark_color, spark_count)
	_configure_shadow(config, hit_direction, accent, shadow_count)
	_configure_smoke(config, smoke_count)
	_particle_count = spark_count + shadow_count + smoke_count

	_ring_seconds = config.ring_duration
	_ring_scale = config.ring_radius / RING_TEXTURE_RADIUS
	_slash_scale = config.slash_scale
	_burst_scale = config.burst_scale
	_contact_scale = config.contact_flash_scale
	_ring.modulate = accent
	_slash.modulate = accent.lerp(IMPACT_WHITE, 0.5)
	_slash.rotation = hit_direction.angle() + PI * 0.5
	_burst.modulate = SILHOUETTE
	_burst.rotation = randf_range(0.0, TAU)
	_contact.modulate = IMPACT_WHITE

	_elapsed = 0.0
	var longest_particle: float = maxf(config.spark_lifetime, _shadow.lifetime if shadow_count > 0 else 0.0)
	if smoke_count > 0:
		longest_particle = maxf(longest_particle, _smoke.lifetime)
	_total_seconds = maxf(longest_particle, maxf(_ring_seconds, SHAPE_SECONDS)) + 0.05
	_is_playing = true
	visible = true
	_update_shapes()
	set_process(true)


## Stops the effect immediately and frees it for reuse (scene change, pool recycling).
func stop() -> void:
	if not _is_playing:
		return
	_sparks.emitting = false
	_shadow.emitting = false
	_shards.emitting = false
	_smoke.emitting = false
	_is_playing = false
	_particle_count = 0
	visible = false
	set_process(false)
	finished.emit(self)


## True while the effect is on screen.
func is_playing() -> bool:
	return _is_playing


## Particles this effect currently owns (counted against the 120 particle budget).
func get_particle_count() -> int:
	return _particle_count if _is_playing else 0


## Seconds since play() was called (scaled time, so it freezes during hit-stop).
func get_elapsed() -> float:
	return _elapsed


## Animates the shape sprites and ends the effect when everything has faded.
func _process(delta: float) -> void:
	_elapsed += delta
	_update_shapes()
	if _elapsed >= _total_seconds:
		stop()


## Sets up the spark emitter for this hit and fires it.
func _configure_sparks(config: HitEffectConfig, hit_direction: Vector2, spark_color: Color, count: int) -> void:
	_sparks.emitting = false
	if count <= 0:
		return
	_sparks.amount = count
	_sparks.lifetime = config.spark_lifetime
	_sparks.direction = hit_direction
	_sparks.spread = config.spark_spread
	_sparks.gravity = Vector2(0.0, config.spark_gravity)
	_sparks.initial_velocity_min = config.spark_velocity * 0.55
	_sparks.initial_velocity_max = config.spark_velocity
	_sparks.scale_amount_min = config.spark_scale * 0.6
	_sparks.scale_amount_max = config.spark_scale
	_sparks.color_ramp = _build_ramp(IMPACT_WHITE, spark_color)
	_sparks.restart()


## Sets up the ink splash and shadow fragment emitters and fires them.
func _configure_shadow(config: HitEffectConfig, hit_direction: Vector2, accent: Color, count: int) -> void:
	_shadow.emitting = false
	_shards.emitting = false
	if count <= 0:
		return
	# Roughly two thirds soft ink, one third hard fragments.
	var shard_count: int = count / 3
	var ink_count: int = count - shard_count
	for emitter: CPUParticles2D in [_shadow, _shards]:
		emitter.lifetime = config.spark_lifetime * 1.4
		emitter.direction = hit_direction
		emitter.spread = minf(config.spark_spread + 30.0, 180.0)
		emitter.gravity = Vector2(0.0, config.spark_gravity * 2.0)
		emitter.initial_velocity_min = config.spark_velocity * 0.25
		emitter.initial_velocity_max = config.spark_velocity * 0.6
		emitter.scale_amount_min = config.shadow_scale * 0.5
		emitter.scale_amount_max = config.shadow_scale
		# Fragments start faintly lit by the attacker's energy so dark ink reads against a dark arena.
		emitter.color_ramp = _build_ramp(accent.darkened(0.5), SILHOUETTE)
	_shadow.amount = maxi(ink_count, 1)
	_shadow.restart()
	if shard_count > 0:
		_shards.amount = shard_count
		_shards.restart()


## Sets up the slow rising smoke / dust puff and fires it.
func _configure_smoke(config: HitEffectConfig, count: int) -> void:
	_smoke.emitting = false
	if count <= 0:
		return
	_smoke.amount = count
	_smoke.lifetime = maxf(config.spark_lifetime * 1.6, 0.4)
	_smoke.direction = Vector2.UP
	_smoke.spread = 80.0
	_smoke.gravity = Vector2(0.0, -30.0)
	_smoke.initial_velocity_min = 20.0
	_smoke.initial_velocity_max = 70.0
	_smoke.scale_amount_min = config.smoke_scale * 0.6
	_smoke.scale_amount_max = config.smoke_scale
	var start: Color = SECONDARY_SHADOW
	start.a = 0.7
	_smoke.color_ramp = _build_ramp(start, SECONDARY_SHADOW)
	_smoke.restart()


## Drives ring expansion and the short-lived slash, burst and contact flash.
func _update_shapes() -> void:
	var shape_progress: float = clampf(_elapsed / SHAPE_SECONDS, 0.0, 1.0)
	var ease_out: float = 1.0 - pow(1.0 - shape_progress, 3.0)

	_slash.visible = _slash_scale > 0.0 and shape_progress < 1.0
	_slash.scale = Vector2(lerpf(0.6, 1.15, ease_out), lerpf(1.0, 0.35, shape_progress)) * _slash_scale
	_slash.modulate.a = 1.0 - shape_progress

	_burst.visible = _burst_scale > 0.0 and shape_progress < 1.0
	_burst.scale = Vector2.ONE * _burst_scale * lerpf(0.35, 1.0, ease_out)
	_burst.modulate.a = 1.0 - shape_progress * shape_progress

	_contact.visible = _contact_scale > 0.0 and shape_progress < 1.0
	_contact.scale = Vector2.ONE * _contact_scale * lerpf(1.0, 1.6, ease_out)
	_contact.modulate.a = 1.0 - shape_progress

	var ring_progress: float = clampf(_elapsed / maxf(_ring_seconds, 0.001), 0.0, 1.0)
	_ring.visible = _ring_scale > 0.0 and ring_progress < 1.0
	_ring.scale = Vector2.ONE * _ring_scale * (1.0 - pow(1.0 - ring_progress, 2.0))
	_ring.modulate.a = 1.0 - ring_progress


## Creates a one-shot burst emitter that is idle until restart() is called.
func _make_emitter(emitter_name: String, texture: Texture2D, emitter_material: Material, align: bool) -> CPUParticles2D:
	var emitter: CPUParticles2D = CPUParticles2D.new()
	emitter.name = emitter_name
	emitter.texture = texture
	emitter.material = emitter_material
	emitter.emitting = false
	emitter.one_shot = true
	emitter.explosiveness = 1.0
	emitter.local_coords = false
	emitter.damping_min = 40.0
	emitter.damping_max = 90.0
	emitter.angle_min = 0.0 if align else -180.0
	emitter.angle_max = 0.0 if align else 180.0
	# Sparks stretch along their velocity; ink blobs keep a random rotation.
	emitter.set_particle_flag(CPUParticles2D.PARTICLE_FLAG_ALIGN_Y_TO_VELOCITY, align)
	add_child(emitter)
	return emitter


## Creates a hidden shape sprite.
func _make_sprite(sprite_name: String, texture: Texture2D, sprite_material: Material) -> Sprite2D:
	var sprite: Sprite2D = Sprite2D.new()
	sprite.name = sprite_name
	sprite.texture = texture
	sprite.material = sprite_material
	sprite.visible = false
	add_child(sprite)
	return sprite


## Colour-over-life ramp: starts at `from_color`, turns to `to_color`, fades out at the end.
func _build_ramp(from_color: Color, to_color: Color) -> Gradient:
	var ramp: Gradient = Gradient.new()
	var faded: Color = to_color
	faded.a = 0.0
	ramp.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	ramp.colors = PackedColorArray([from_color, to_color, faded])
	return ramp
