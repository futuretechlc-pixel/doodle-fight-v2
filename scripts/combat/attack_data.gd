# AttackData — per-attack timing and combo chains, as static lookups.
# Durations and phase boundaries come from Package 1's
# FighterAnimationData (the clip table is the single source of truth:
# contract §12 durations, Vesper Light 1 pinned at 0.20/0.35, every
# other attack at the proportional 27%/47% windows). This class only
# adds the combat reading of that data — which attacks are heavy, which
# weapon owns each attack, and the three-hit chain order — plus a small
# fallback table so the numbers stay available if the animation data
# is ever missing (a loud warning is emitted in that case, never a
# silent wrong duration).
class_name AttackData

# Fallback durations (contract §12) used only when FighterAnimationData
# has no entry — kept in sync with the contract table by the tests.
const FALLBACK_DURATIONS := {
	&"vesper_light_1": 0.75, &"vesper_light_2": 0.83, &"vesper_heavy": 1.33,
	&"twin_light_1": 0.58, &"twin_light_2": 0.58, &"twin_heavy": 1.00,
	&"reaver_light": 0.92, &"reaver_heavy": 1.50,
}
# Fallback phase boundaries for Vesper Light 1 (contract-pinned 0.20/0.35).
const FALLBACK_PHASES := {
	&"vesper_light_1": {"ant_end": 0.20, "act_end": 0.35},
}
# Proportional windows for every other attack (contract §12): the first
# ~27% is anticipation, the next ~20% is the active hitbox window.
const ANTICIPATION_FRACTION := 0.27
const ACTIVE_END_FRACTION := 0.47

# Three-hit combo chain per weapon (contract §0: Light 1 -> Light 2 ->
# Heavy Finisher). The Reaver has a single light attack, so its chain
# repeats the light before the heavy finisher.
const COMBO_CHAINS := {
	&"vesper_blade": [&"vesper_light_1", &"vesper_light_2", &"vesper_heavy"],
	&"twin_fangs": [&"twin_light_1", &"twin_light_2", &"twin_heavy"],
	&"iron_reaver": [&"reaver_light", &"reaver_light", &"reaver_heavy"],
}
# Maximum combo length (contract §0: three hits).
const COMBO_MAX_LENGTH := 3


# Clip length in seconds for an attack animation, or 0.0 for unknown
# names. Prefers FighterAnimationData; falls back to the contract table.
static func get_duration(attack_id: StringName) -> float:
	var duration := FighterAnimationData.get_duration(attack_id)
	if duration > 0.0:
		return duration
	push_warning("AttackData: no clip duration for '%s', using fallback table" % attack_id)
	return float(FALLBACK_DURATIONS.get(attack_id, 0.0))


# Phase boundaries in seconds: {"ant_end", "act_end"}. The hitbox is
# enabled at ant_end and disabled at act_end — never for the whole clip.
static func get_phases(attack_id: StringName) -> Dictionary:
	var duration := get_duration(attack_id)
	if duration <= 0.0:
		return {"ant_end": 0.0, "act_end": 0.0}
	if FALLBACK_PHASES.has(attack_id):
		return FALLBACK_PHASES[attack_id]
	# FighterAnimationData already applies the same pinned-or-proportional
	# rule; asking it keeps one implementation of the rule.
	return FighterAnimationData.get_phases(attack_id)


# True when the attack animation is a heavy attack (name ends "_heavy").
static func is_heavy(attack_id: StringName) -> bool:
	return DamageCalculator.is_heavy_attack(attack_id)


# The weapon that owns an attack animation, or "" when no weapon does.
# Used to reject attacks for a weapon the fighter does not hold (a Twin
# Fangs fighter must never silently play a Vesper attack).
static func weapon_for_attack(attack_id: StringName) -> StringName:
	for weapon_id in WeaponData.WEAPON_IDS:
		var weapon := WeaponData.get_weapon(weapon_id)
		if weapon != null and weapon.has_attack(attack_id):
			return weapon_id
	return &""


# The combo chain for a weapon: [light 1, light 2, heavy finisher].
static func combo_chain_for(weapon_id: StringName) -> Array:
	return COMBO_CHAINS.get(weapon_id, COMBO_CHAINS[&"vesper_blade"])


# The attack at a combo step (0, 1 or 2) for a weapon. Steps past the
# end clamp to the finisher — the chain never runs past three hits.
static func chain_attack_at(weapon_id: StringName, step: int) -> StringName:
	var chain: Array = combo_chain_for(weapon_id)
	return chain[mini(step, chain.size() - 1)]
