# WeaponData — one reusable resource per weapon (COMBAT-CONTRACT.md §1).
# Holds every number combat needs (damage multiplier, reach, stamina
# costs, guard pressure, trail colour) so no weapon behaviour is ever
# hardcoded into the fighter controller or the combat manager.
# Prototype note: weapons are constructed in code through the static
# factories below. No `.tres` presets ship in this package because
# `resources/weapons/` is not an approved Package 3 path under the
# 2026-12-01 15:45 process rule; a preset added later by the integrator
# would only set these same fields, and no code change would be needed
# to load it. Package 4 reads `trail_color` from a `.tres` only when one
# exists (its loader guards with ResourceLoader.exists), so the absence
# of presets breaks nothing.
class_name WeaponData
extends Resource

# The three prototype weapon identifiers (GDD §3.1, lowercase snake_case).
const WEAPON_IDS: Array[StringName] = [&"vesper_blade", &"twin_fangs", &"iron_reaver"]

# Identifier used by animations, combat and effects (never a display string).
@export var weapon_id: StringName = &"vesper_blade"
# Name shown in UI (Package 6 reads this; combat never compares by it).
@export var display_name: String = "Vesper Blade"
# Multiplies the attacker's base damage (contract §0 damage formula).
@export var damage_multiplier: float = 1.0
# Relative swing speed: 1.0 is the Vesper baseline; higher is faster.
# Kept for the integrator/HUD; the clip durations already encode speed.
@export var attack_speed: float = 1.0
# Weapon reach in px, measured from the attacker's body centre. The
# hitbox and the distance fallback both use this (Vesper 105 is
# contract-published; Twin 80 and Reaver 130 are Package 3's values for
# the contract's "Short" and "Long" — the same numbers Package 5's mock
# used as estimates, now made authoritative here).
@export var reach: float = 105.0
# Stamina spent per swing (contract §0 costs: light 12, heavy 25).
@export var stamina_cost_light: float = 12.0
@export var stamina_cost_heavy: float = 25.0
# Multiplies the recovery time after an attack: below 1.0 recovers
# faster (Twin Fangs), above 1.0 slower (Iron Reaver). Applied by the
# combo/input-buffer timing, not by the clip itself.
@export var recovery_multiplier: float = 1.0
# Block stability removed from a defender per blocked hit (Vesper 15 is
# the contract example; Twin 10, Reaver 25 are Package 3's values —
# heavier weapons press the guard harder).
@export var guard_damage: float = 15.0
# Relative heft, for future knockback tuning; not used by the damage
# formula. Heavier weapons stagger defenders more (see GuardManager).
@export var weapon_mass: float = 1.0
# Energy colour of the weapon's trail and sparks (GDD §10 palette).
@export var trail_color: Color = Color("42E9FF")
# Path to the weapon's visual (e.g. the Vesper Blade PNG), or empty when
# the weapon has no art yet. The fighter controller spawns a Sprite2D
# from this on the weapon's socket (see FighterController's weapon
# visual); empty means "no visual", never a fallback texture, so a
# weapon without art stays invisible rather than showing the wrong blade.
@export var visual_texture_path: String = ""
# Effect family for Package 4 (all three are "slash" in the prototype;
# the hit category itself comes from the resolved hit, not this field).
@export var hit_effect_type: String = "slash"
# Attack animations this weapon owns (contract §11 names). Light attacks
# are the combo chain; heavy attacks are the finishers.
@export var light_attacks: Array[StringName] = [&"vesper_light_1", &"vesper_light_2"]
@export var heavy_attacks: Array[StringName] = [&"vesper_heavy"]


# Builds the Vesper Blade: balanced long sword, the contract baseline
# (multiplier 1.00, reach 105, medium speed).
static func vesper_blade() -> WeaponData:
	var weapon := WeaponData.new()
	weapon.weapon_id = &"vesper_blade"
	weapon.display_name = "Vesper Blade"
	weapon.damage_multiplier = 1.0
	weapon.attack_speed = 1.0
	weapon.reach = 105.0
	weapon.stamina_cost_light = 12.0
	weapon.stamina_cost_heavy = 25.0
	weapon.recovery_multiplier = 1.0
	weapon.guard_damage = 15.0
	weapon.weapon_mass = 1.0
	weapon.trail_color = Color("42E9FF")
	weapon.visual_texture_path = "res://assets/characters/kael/kael_blade_front.png"
	weapon.hit_effect_type = "slash"
	weapon.light_attacks = [&"vesper_light_1", &"vesper_light_2"]
	weapon.heavy_attacks = [&"vesper_heavy"]
	return weapon


# Builds the Twin Fangs: dual short blades, 0.65x damage per hit but the
# fastest swings and recovery, so the pair lands more hits per second.
static func twin_fangs() -> WeaponData:
	var weapon := WeaponData.new()
	weapon.weapon_id = &"twin_fangs"
	weapon.display_name = "Twin Fangs"
	weapon.damage_multiplier = 0.65
	weapon.attack_speed = 1.25
	weapon.reach = 80.0
	weapon.stamina_cost_light = 12.0
	weapon.stamina_cost_heavy = 25.0
	weapon.recovery_multiplier = 0.85
	weapon.guard_damage = 10.0
	weapon.weapon_mass = 0.7
	weapon.trail_color = Color("FFB547")
	weapon.hit_effect_type = "slash"
	weapon.light_attacks = [&"twin_light_1", &"twin_light_2"]
	weapon.heavy_attacks = [&"twin_heavy"]
	return weapon


# Builds the Iron Reaver: heavy axe, 1.55x damage and the longest reach,
# but the slowest swings and recovery and the hardest guard pressure.
static func iron_reaver() -> WeaponData:
	var weapon := WeaponData.new()
	weapon.weapon_id = &"iron_reaver"
	weapon.display_name = "Iron Reaver"
	weapon.damage_multiplier = 1.55
	weapon.attack_speed = 0.8
	weapon.reach = 130.0
	weapon.stamina_cost_light = 12.0
	weapon.stamina_cost_heavy = 25.0
	weapon.recovery_multiplier = 1.3
	weapon.guard_damage = 25.0
	weapon.weapon_mass = 1.8
	weapon.trail_color = Color("FF465C")
	weapon.hit_effect_type = "slash"
	weapon.light_attacks = [&"reaver_light"]
	weapon.heavy_attacks = [&"reaver_heavy"]
	return weapon


# Returns the weapon for an id, or null (with a warning) for an unknown
# id. Callers must handle null — there is no silent fallback to the
# Vesper Blade, because a wrong weapon would silently change damage.
static func get_weapon(weapon_id: StringName) -> WeaponData:
	match weapon_id:
		&"vesper_blade":
			return vesper_blade()
		&"twin_fangs":
			return twin_fangs()
		&"iron_reaver":
			return iron_reaver()
	push_warning("WeaponData: unknown weapon_id '%s'" % weapon_id)
	return null


# All three prototype weapons, in the order the GDD lists them.
static func all_weapons() -> Array[WeaponData]:
	return [vesper_blade(), twin_fangs(), iron_reaver()]


# True when this attack animation belongs to this weapon (light or heavy).
func has_attack(attack_id: StringName) -> bool:
	return light_attacks.has(attack_id) or heavy_attacks.has(attack_id)


# True when this attack animation is one of this weapon's heavy attacks.
func is_heavy_attack(attack_id: StringName) -> bool:
	return heavy_attacks.has(attack_id)


# Stamina cost of one swing of this attack (light 12, heavy 25).
func stamina_cost_for(attack_id: StringName) -> float:
	return stamina_cost_heavy if is_heavy_attack(attack_id) else stamina_cost_light
