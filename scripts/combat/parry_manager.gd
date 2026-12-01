# ParryManager — the 0.12 s parry window and the counterattack opening.
# A parry attempt opens a 0.12 s window (contract §0). A hit that lands
# inside the window is negated entirely: no damage, the attacker is
# staggered, the defender restores 15 stamina and gains a 0.5 s
# counterattack opportunity. The window is timing, never a roll — a
# heavy attack's longer anticipation is what makes it parryable, a
# light attack's short anticipation is what makes it hard (see
# AI_BEHAVIOR.md §4). The window is tracked here for real fighters;
# test doubles that expose their own `parry_window_remaining` (Package
# 5's MockFighter) are read directly instead, so one window is never
# counted twice.
class_name ParryManager
extends RefCounted

# Parry window length in seconds (contract §0: 0.12 s).
const PARRY_WINDOW := 0.12
# Counterattack opportunity after a successful parry (contract §0: 0.5 s).
const COUNTER_WINDOW := 0.5

# Fighter instance id -> seconds left in the parry window (real fighters
# only; doubles with their own field are read, not tracked).
var _windows: Dictionary = {}
# Fighter instance id -> seconds left in the counterattack window.
var _counters: Dictionary = {}


# Counts both windows down. Called by the CombatManager every frame.
func tick(delta: float) -> void:
	for key in _windows.keys():
		_windows[key] = maxf(0.0, float(_windows[key]) - delta)
		if float(_windows[key]) <= 0.0:
			_windows.erase(key)
	for key in _counters.keys():
		_counters[key] = maxf(0.0, float(_counters[key]) - delta)
		if float(_counters[key]) <= 0.0:
			_counters.erase(key)


# Opens the parry window for a fighter (called when the parry clip
# starts, whether through play_parry() or by detecting the clip).
func open_window(fighter) -> void:
	# Doubles that track their own window already opened it when the
	# clip started; tracking a second window here would double-count.
	if fighter != null and fighter.get("parry_window_remaining") != null:
		return
	_windows[_fighter_key(fighter)] = PARRY_WINDOW


# True while the defender is inside the parry window right now. Reads
# the fighter's own field when it has one (MockFighter), else the
# window tracked here (real fighters).
func is_parry_active(fighter) -> bool:
	if fighter != null and fighter.get("parry_window_remaining") != null:
		return float(fighter.get("parry_window_remaining")) > 0.0
	return float(_windows.get(_fighter_key(fighter), 0.0)) > 0.0


# Records a successful parry: closes the window and opens the 0.5 s
# counterattack opportunity for the defender.
func note_successful_parry(fighter) -> void:
	_windows.erase(_fighter_key(fighter))
	_counters[_fighter_key(fighter)] = COUNTER_WINDOW


# Seconds left in the counterattack window (0 when there is none).
# Exposed for the HUD/AI; the window itself is informational — the
# attacker's stagger already enforces the opening.
func get_counter_remaining(fighter) -> float:
	return float(_counters.get(_fighter_key(fighter), 0.0))


# True while the defender has a counterattack opportunity open.
func has_counter_window(fighter) -> bool:
	return get_counter_remaining(fighter) > 0.0


# Clears both windows for a fighter (round reset, fighter removed).
func reset(fighter) -> void:
	_windows.erase(_fighter_key(fighter))
	_counters.erase(_fighter_key(fighter))


# Dictionary key for a fighter handle (instance id for Nodes).
func _fighter_key(fighter):
	if fighter is Object:
		return fighter.get_instance_id()
	return fighter
