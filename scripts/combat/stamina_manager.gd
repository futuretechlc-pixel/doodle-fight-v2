# StaminaManager — stamina costs and the regeneration pause.
# Costs (contract §0): light 12, heavy 25, block contact 8, parry
# attempt 10, jump 0. Spending never drives stamina below zero, and a
# defensive option must always remain: at zero stamina the heavy attack
# is refused, but light (when affordable) and parry still work.
# Regeneration pause: the FighterController regenerates stamina every
# physics frame and Package 3 may not modify its file, so the pause is
# implemented through the controller's public `stamina_regen` export —
# the manager sets it to 0 while the fighter attacks or blocks, and
# restores the character's base value afterwards. No P1 code changes.
class_name StaminaManager
extends RefCounted

# Stamina costs (contract §0).
const COST_LIGHT := 12.0
const COST_HEAVY := 25.0
const COST_BLOCK_CONTACT := 8.0
const COST_PARRY := 10.0
# Stamina restored to the defender on a successful parry (contract §0).
const PARRY_RESTORE := 15.0
# How long regeneration stays paused after an attack finishes (contract
# §0 says "briefly"; 0.5 s is Package 3's value, documented here).
const REGEN_PAUSE_AFTER_ATTACK := 0.5

# Fighter instance id -> base stamina_regen (the character's value, read
# at registration; restored after every pause).
var _base_regen: Dictionary = {}
# Fighter instance id -> seconds left on the regen pause timer.
var _pause_timers: Dictionary = {}
# Fighter instance id -> fighter handle, so an expired timer knows whose
# regeneration to restore (tick only sees the key, not the fighter).
var _paused_fighters: Dictionary = {}


# Records a fighter's base regeneration rate (called at registration).
# The value comes from the fighter itself, so character tuning stays in
# the fighter scene / config, never in this manager.
func register_fighter(fighter) -> void:
	_base_regen[_fighter_key(fighter)] = float(_stat(fighter, "stamina_regen", 18.0))


# Counts pause timers down; when one expires, restores that fighter's
# regeneration to its base rate. Called by the CombatManager every frame.
func tick(delta: float) -> void:
	for key in _pause_timers.keys():
		_pause_timers[key] = float(_pause_timers[key]) - delta
		if float(_pause_timers[key]) <= 0.0:
			_pause_timers.erase(key)
			var fighter = _paused_fighters.get(key)
			_paused_fighters.erase(key)
			if fighter != null and is_instance_valid(fighter):
				_set_stat(fighter, "stamina_regen", float(_base_regen.get(key, 18.0)))


# Stamina cost of one swing of this attack (light 12, heavy 25).
func cost_for_attack(attack_id: StringName) -> float:
	return COST_HEAVY if DamageCalculator.is_heavy_attack(attack_id) else COST_LIGHT


# True when the fighter can afford this cost right now.
func can_afford(fighter, cost: float) -> bool:
	return float(_stat(fighter, "current_stamina", 0.0)) >= cost


# Deducts a cost, clamped at zero. Returns false when the fighter could
# not afford it (nothing is deducted) — callers check this before
# starting an attack.
func spend(fighter, cost: float) -> bool:
	if not can_afford(fighter, cost):
		return false
	_set_stat(fighter, "current_stamina", float(_stat(fighter, "current_stamina", 0.0)) - cost)
	return true


# Deducts a cost even when the fighter cannot fully afford it, clamped
# at zero (block contact and parry: defence must stay possible at low
# stamina, so the cost is taken as far as it goes instead of refusing).
func spend_clamped(fighter, cost: float) -> void:
	_set_stat(fighter, "current_stamina", maxf(0.0, float(_stat(fighter, "current_stamina", 0.0)) - cost))


# Block contact cost: 8 stamina, clamped (see spend_clamped).
func spend_block_contact(fighter) -> void:
	spend_clamped(fighter, COST_BLOCK_CONTACT)


# Parry attempt cost: 10 stamina, clamped (see spend_clamped).
func spend_parry(fighter) -> void:
	spend_clamped(fighter, COST_PARRY)


# Restores 15 stamina on a successful parry, clamped at the maximum.
func restore_parry(fighter) -> void:
	var max_stamina := float(_stat(fighter, "max_stamina", 100.0))
	_set_stat(fighter, "current_stamina", minf(max_stamina, float(_stat(fighter, "current_stamina", 0.0)) + PARRY_RESTORE))


# Pauses regeneration now (attack start, block hold): sets the public
# regen export to 0. The base value is restored by resume_regen().
func pause_regen(fighter) -> void:
	_set_stat(fighter, "stamina_regen", 0.0)
	_pause_timers.erase(_fighter_key(fighter))
	_paused_fighters.erase(_fighter_key(fighter))


# Starts the post-attack regen pause: regeneration stays at 0 for
# REGEN_PAUSE_AFTER_ATTACK after the attack finishes, then resumes.
# Call on attack_finished; tick() counts the timer down.
func pause_regen_after_attack(fighter) -> void:
	_set_stat(fighter, "stamina_regen", 0.0)
	_pause_timers[_fighter_key(fighter)] = REGEN_PAUSE_AFTER_ATTACK
	_paused_fighters[_fighter_key(fighter)] = fighter


# Restores regeneration to the fighter's base rate immediately.
func resume_regen(fighter) -> void:
	_set_stat(fighter, "stamina_regen", float(_base_regen.get(_fighter_key(fighter), 18.0)))
	_pause_timers.erase(_fighter_key(fighter))
	_paused_fighters.erase(_fighter_key(fighter))


# True while regeneration is paused for this fighter.
func is_regen_paused(fighter) -> bool:
	return float(_stat(fighter, "stamina_regen", 0.0)) <= 0.0


# True while a post-attack regen pause timer is still running for this
# fighter (the safety net in the manager must not restore regeneration
# while the timer owns it).
func has_pause_timer(fighter) -> bool:
	return _pause_timers.has(_fighter_key(fighter))


# Reads a stat from a fighter handle, falling back to the default when
# the handle has no such property (test doubles may omit some fields).
func _stat(fighter, stat_name: String, default_value):
	if fighter == null:
		return default_value
	var value = fighter.get(stat_name)
	if value != null:
		return value
	return default_value


# Writes a stat on a fighter handle (no-op when the handle has no such
# property — real FighterControllers have all of these).
func _set_stat(fighter, stat_name: String, value) -> void:
	if fighter != null and fighter.get(stat_name) != null:
		fighter.set(stat_name, value)


# Dictionary key for a fighter handle (instance id for Nodes).
func _fighter_key(fighter):
	if fighter is Object:
		return fighter.get_instance_id()
	return fighter
