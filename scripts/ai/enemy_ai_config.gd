# Veil Guard AI configuration — the single source of tuning for the enemy.
# Brief reference: docs/briefs/full-05.md §10 and §8 (timing), §7 (distance).
# Every number the AI uses lives here; no other Package 5 script hardcodes
# tuning. The DuelManager/PracticeManager apply the combat stats (health,
# stamina, speed, regen) to the enemy fighter at match setup, so the
# fighter scene's own defaults are overridden by this resource.
# The weapon default is vesper_blade: the brief never names the enemy's
# weapon, and the balanced blade fits a standard arena opponent. The
# weapon_id field makes this configurable without touching code.
class_name EnemyAIConfig
extends Resource

# Fighter identity this config tunes ("veil_guard" per contract §0).
@export var character_id: String = "veil_guard"
# Combat stats (brief §10). Applied to the enemy fighter at match setup.
@export var max_health: float = 1000.0
@export var max_stamina: float = 100.0
@export var move_speed: float = 240.0
@export var jump_velocity: float = -420.0
@export var light_damage: float = 90.0
@export var heavy_damage: float = 170.0
@export var stamina_regen: float = 18.0
# Timing (brief §8). Reaction delay is the anti-cheat floor: the AI may
# not respond to an opponent attack sooner than this after it starts.
@export var reaction_delay: float = 0.25
@export var decision_interval: float = 0.15
@export var light_cooldown: float = 1.0
@export var heavy_cooldown: float = 2.5
@export var parry_cooldown: float = 1.5
@export var block_duration_min: float = 0.6
@export var block_duration_max: float = 1.2
@export var retreat_duration: float = 0.4
# Distance thresholds in world pixels (brief §7). Hysteresis keeps the AI
# from oscillating between bands when the distance sits on a boundary.
@export var approach_threshold: float = 250.0
@export var observe_threshold: float = 120.0
@export var attack_threshold: float = 60.0
@export var hysteresis: float = 15.0
# Strike range: the AI only starts an attack inside this distance. The
# default matches the Vesper Blade reach in COMBAT-CONTRACT.md §1 (105);
# when the weapon changes, the integrator updates this to that weapon's
# reach (Package 3's WeaponData) so the AI never swings at air.
@export var attack_range: float = 105.0
# Decision probabilities. All are rolls, never certainties, so the enemy
# never blocks or parries every attack (brief §9 anti-cheating rules).
@export var block_chance: float = 0.55
@export var parry_chance: float = 0.18
# Chance to hold a defensive stance instead of attacking when no attack
# is ready, and chance to counter-attack instead of retreating up close.
@export var block_stance_chance: float = 0.25
@export var counter_chance: float = 0.35
# Chance to throw a heavy instead of a light when both are ready.
@export var heavy_chance: float = 0.25
# Weapon the enemy fights with (contract §0 ids). See the header note:
# vesper_blade is the documented default because the brief names none.
@export var weapon_id: String = "vesper_blade"

# Attack animation names per weapon (contract §11). Twin Fangs and the
# Vesper Blade have two light attacks; the Iron Reaver has one.
const WEAPON_ATTACKS := {
	"vesper_blade": {"light": [&"vesper_light_1", &"vesper_light_2"], "heavy": &"vesper_heavy"},
	"twin_fangs": {"light": [&"twin_light_1", &"twin_light_2"], "heavy": &"twin_heavy"},
	"iron_reaver": {"light": [&"reaver_light"], "heavy": &"reaver_heavy"},
}


# Light attack animations for the configured weapon, in combo order.
# The table is untyped, so the names are copied into a typed array
# before returning (an untyped Array cannot be returned as
# Array[StringName]).
func get_light_attacks() -> Array[StringName]:
	var attacks: Array[StringName] = []
	var table: Dictionary = WEAPON_ATTACKS.get(weapon_id, WEAPON_ATTACKS["vesper_blade"])
	if not WEAPON_ATTACKS.has(weapon_id):
		push_warning("EnemyAIConfig: unknown weapon_id '%s', falling back to vesper_blade attacks" % weapon_id)
	for attack in table["light"]:
		attacks.append(attack)
	return attacks


# Heavy attack animation for the configured weapon.
func get_heavy_attack() -> StringName:
	if WEAPON_ATTACKS.has(weapon_id):
		return WEAPON_ATTACKS[weapon_id]["heavy"]
	push_warning("EnemyAIConfig: unknown weapon_id '%s', falling back to vesper_heavy" % weapon_id)
	return WEAPON_ATTACKS["vesper_blade"]["heavy"]


# Sanity-checks the tuning. Returns false (and warns) when a value would
# make the AI unfair or broken, so a bad resource fails loudly at setup
# instead of producing a cheating or frozen enemy.
func validate() -> bool:
	var ok := true
	if reaction_delay < 0.0:
		push_warning("EnemyAIConfig: reaction_delay must not be negative")
		ok = false
	if decision_interval <= 0.0:
		push_warning("EnemyAIConfig: decision_interval must be positive")
		ok = false
	if light_cooldown < 0.0 or heavy_cooldown < 0.0:
		push_warning("EnemyAIConfig: attack cooldowns must not be negative")
		ok = false
	if block_duration_min < 0.0 or block_duration_max < block_duration_min:
		push_warning("EnemyAIConfig: block duration range is invalid")
		ok = false
	if not (approach_threshold > observe_threshold and observe_threshold > attack_threshold and attack_threshold > 0.0):
		push_warning("EnemyAIConfig: distance thresholds must be ordered approach > observe > attack > 0")
		ok = false
	if block_chance < 0.0 or block_chance > 1.0 or parry_chance < 0.0 or parry_chance > 1.0:
		push_warning("EnemyAIConfig: block/parry chances must be 0..1")
		ok = false
	if heavy_chance < 0.0 or heavy_chance > 1.0 or counter_chance < 0.0 or counter_chance > 1.0:
		push_warning("EnemyAIConfig: heavy/counter chances must be 0..1")
		ok = false
	if max_health <= 0.0 or max_stamina <= 0.0 or move_speed <= 0.0:
		push_warning("EnemyAIConfig: health, stamina and speed must be positive")
		ok = false
	return ok
