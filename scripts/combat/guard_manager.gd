# GuardManager — block stability and guard breaks.
# Blocking reduces incoming damage to 25%, but every blocked hit also
# removes guard damage from the defender's stability pool (contract §0:
# Kael 100, Ryka 85; Veil Guard 85 is Package 3's value — the contract
# leaves it "per GDD tuning" and no other package publishes one). When
# stability hits zero the guard breaks: the defender is knocked back and
# cannot block again until stability recovers past half. Stability
# regenerates while the fighter is not blocking, so a guard that is
# managed (block, release, block) holds, while a guard held forever
# against heavy pressure eventually breaks.
class_name GuardManager
extends RefCounted

# Block stability maxima per character (contract §0; Veil Guard is
# Package 3's value, see the header comment).
const MAX_STABILITY := {"kael": 100.0, "ryka": 85.0, "veil_guard": 85.0}
# Stability regenerated per second while not blocking.
const STABILITY_REGEN := 25.0
# Fraction of max stability that must be recovered before blocking works
# again after a guard break.
const BREAK_RECOVER_FRACTION := 0.5

# Fighter instance id -> current stability.
var _stability: Dictionary = {}
# Fighter instance id -> true while the guard is broken.
var _broken: Dictionary = {}


# Records a fighter's stability pool at full (called at registration).
func register_fighter(fighter) -> void:
	_stability[_fighter_key(fighter)] = max_stability_for(fighter)
	_broken[_fighter_key(fighter)] = false


# Maximum stability for a fighter, by character id.
func max_stability_for(fighter) -> float:
	return float(MAX_STABILITY.get(String(_stat(fighter, "character_id", "kael")), 85.0))


# Current stability (test probe and HUD read).
func get_stability(fighter) -> float:
	return float(_stability.get(_fighter_key(fighter), max_stability_for(fighter)))


# True while the fighter's guard is broken (blocking is refused).
func is_guard_broken(fighter) -> bool:
	return bool(_broken.get(_fighter_key(fighter), false))


# Regenerates stability for fighters that are not blocking, and clears a
# guard break once stability recovers past half. Called by the
# CombatManager every frame with each fighter's blocking state.
func tick(delta: float, fighters: Array, is_blocking: Callable) -> void:
	for fighter in fighters:
		var key = _fighter_key(fighter)
		if not _stability.has(key):
			continue
		if bool(is_blocking.call(fighter)):
			continue
		var value := float(_stability[key]) + STABILITY_REGEN * delta
		_stability[key] = minf(max_stability_for(fighter), value)
		if bool(_broken.get(key, false)) and float(_stability[key]) >= max_stability_for(fighter) * BREAK_RECOVER_FRACTION:
			_broken[key] = false


# Applies guard damage from one blocked hit. Returns true when this hit
# broke the guard (stability reached zero). A broken guard stays broken
# until stability recovers (see tick) — the defender cannot simply
# block the next hit.
func apply_guard_damage(fighter, guard_damage: float) -> bool:
	var key = _fighter_key(fighter)
	var value := float(_stability.get(key, max_stability_for(fighter))) - guard_damage
	_stability[key] = maxf(0.0, value)
	if float(_stability[key]) <= 0.0 and not bool(_broken.get(key, false)):
		_broken[key] = true
		return true
	return false


# Restores a fighter's stability to full and clears a guard break
# (round reset, fighter removed).
func reset(fighter) -> void:
	_stability[_fighter_key(fighter)] = max_stability_for(fighter)
	_broken[_fighter_key(fighter)] = false


# Reads a stat from a fighter handle, falling back to the default when
# the handle has no such property.
func _stat(fighter, stat_name: String, default_value):
	if fighter == null:
		return default_value
	var value = fighter.get(stat_name)
	if value != null:
		return value
	return default_value


# Dictionary key for a fighter handle (instance id for Nodes).
func _fighter_key(fighter):
	if fighter is Object:
		return fighter.get_instance_id()
	return fighter
