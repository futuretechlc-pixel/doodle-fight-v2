# DamageCalculator — the contract damage formula, as pure functions.
# Final = Base x Weapon Multiplier x Attack Multiplier x Critical
# Multiplier x Defense Multiplier, rounded to the nearest integer
# (COMBAT-CONTRACT.md §0). No scene, no state: unit tests exercise this
# class directly, and the CombatManager calls it for every resolved hit.
# Keeping the formula here (instead of inside the manager) means a
# balance change touches one file and its tests, never hit resolution.
class_name DamageCalculator

# Attack multiplier for heavy attacks (contract §0: 1.8).
const HEAVY_MULTIPLIER := 1.8
# Critical multiplier (contract §0: 1.5).
const CRITICAL_MULTIPLIER := 1.5
# Defense multiplier for a normal (unblocked) hit (contract §0: 1.0).
const NORMAL_DEFENSE_MULTIPLIER := 1.0
# Defense multiplier for a blocked hit (contract §0: blocked damage is
# 25% of normal damage).
const BLOCKED_DEFENSE_MULTIPLIER := 0.25


# Resolves one hit to final damage: multiplies, rounds to the nearest
# integer, and clamps at zero. Negative inputs can never produce negative
# damage (a broken weapon table must not heal the defender).
static func calculate_damage(base_damage: float, weapon_multiplier: float,
		attack_multiplier: float, critical_multiplier: float,
		defense_multiplier: float) -> int:
	var raw := base_damage * weapon_multiplier * attack_multiplier * critical_multiplier * defense_multiplier
	return maxi(0, int(roundf(raw)))


# Attack multiplier for an attack animation: 1.8 for heavy attacks, 1.0
# for light attacks. Heavy is decided by the animation name ending in
# "_heavy" (contract §11: every heavy attack is named that way).
static func attack_multiplier_for(attack_id: StringName) -> float:
	return HEAVY_MULTIPLIER if is_heavy_attack(attack_id) else 1.0


# True when the animation is a heavy attack (name ends in "_heavy").
static func is_heavy_attack(attack_id: StringName) -> bool:
	return String(attack_id).ends_with("_heavy")


# True when the animation is a light attack (any attack that is not heavy).
static func is_light_attack(attack_id: StringName) -> bool:
	return not is_heavy_attack(attack_id)


# The hit category for a resolved hit, before the lethal override:
# critical beats heavy beats light; blocked and parried hits keep their
# own category (they never interrupt the defender — see EnemyController).
static func hit_type_for(is_heavy: bool, is_critical: bool, blocked: bool, parried: bool) -> StringName:
	if parried:
		return &"parry"
	if blocked:
		return &"block"
	if is_critical:
		return &"critical"
	if is_heavy:
		return &"heavy"
	return &"light"
