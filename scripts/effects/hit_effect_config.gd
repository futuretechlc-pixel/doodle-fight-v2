class_name HitEffectConfig
extends Resource
## Tuning data for one hit category (light, heavy, critical, block, parry, kill).
##
## One resource per category lives in assets/effects/impact_<category>/.
## The first block mirrors the frozen contract table (COMBAT-CONTRACT.md §3.3)
## and is validated by HitEffectLibrary; the rest is free visual tuning.

@export_group("Contract values")
## Hit category identifier this configuration belongs to.
@export var category: StringName = &""
## Hit-stop length in 60 FPS simulation frames.
@export var hit_stop_frames: int = 0
## Maximum camera offset of the shake, in logical viewport pixels.
@export var shake_intensity: float = 0.0
## Real-time length of the camera shake in seconds.
@export var shake_duration: float = 0.0
## Camera zoom factor at the peak of the hit (1.0 = no zoom).
@export var camera_zoom: float = 1.0
## Simulation speed during slow motion (1.0 = no slow motion).
@export var slow_motion_scale: float = 1.0
## Length of the impact flash in seconds (flash strength goes 1 -> 0).
@export var flash_duration: float = 0.0
## Fewest sparks emitted by one hit of this category.
@export var spark_min: int = 0
## Most sparks emitted by one hit of this category.
@export var spark_max: int = 0

@export_group("Timing")
## Real-time length of the slow motion that follows the hit-stop.
@export var slow_motion_duration: float = 0.0
## Peak opacity of the full-screen flash (0 disables it for this category).
@export var screen_flash_alpha: float = 0.0

@export_group("Sparks")
## Seconds a spark lives.
@export var spark_lifetime: float = 0.25
## Initial spark speed in pixels per second.
@export var spark_velocity: float = 90.0
## Spark sprite scale.
@export var spark_scale: float = 0.5
## Downward acceleration applied to sparks.
@export var spark_gravity: float = 80.0
## Half-angle of the spark cone in degrees (180 = fully radial).
@export var spark_spread: float = 100.0
## When false the sparks stay metallic white instead of the attacker's energy colour.
@export var sparks_use_accent_color: bool = true

@export_group("Shadow and shapes")
## Number of ink / shadow fragments thrown by the hit.
@export var shadow_amount: int = 0
## Scale of the shadow fragments.
@export var shadow_scale: float = 0.5
## Number of smoke / dust puffs.
@export var smoke_amount: int = 0
## Scale of the smoke puffs.
@export var smoke_scale: float = 0.8
## Final radius of the expanding energy ring in pixels (0 = no ring).
@export var ring_radius: float = 0.0
## Seconds the energy ring takes to expand and fade.
@export var ring_duration: float = 0.25
## Size of the slash mark drawn at the contact point (0 = none).
@export var slash_scale: float = 0.0
## Size of the central ink burst (0 = none).
@export var burst_scale: float = 0.0
## Size of the white contact flash at the hit point (0 = none).
@export var contact_flash_scale: float = 0.0
## Critical hits invert the target's colours instead of a plain flash.
@export var invert_target_flash: bool = false

@export_group("Audio")
## Sound identifiers played together when this hit lands.
@export var sound_ids: Array[StringName] = []


## Real-time length of the hit-stop in seconds.
func get_hit_stop_seconds() -> float:
	return float(hit_stop_frames) / 60.0


## True when this category slows the simulation after its hit-stop.
func has_slow_motion() -> bool:
	return slow_motion_scale < 1.0 and slow_motion_duration > 0.0
