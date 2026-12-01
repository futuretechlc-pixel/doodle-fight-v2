# ComboManager — three-hit chains and the input buffer.
# A combo advances only on a CONNECTED hit (contract §0: the 0.35 s
# window runs "after a successful attack"). Whiffed swings never advance
# the chain, so mashing light at air keeps replaying Light 1. The chain
# is per weapon (AttackData.COMBO_CHAINS): Light 1 -> Light 2 -> Heavy
# Finisher, three hits maximum. The window opens when the connected
# attack FINISHES (not when the hit lands): the clip is longer than the
# window, so a window measured from the hit would already be closed by
# the time the fighter is free to swing again. Inputs pressed while the
# fighter is busy are buffered for 0.15 s and executed the moment the
# fighter frees up — that is what makes the chain feel responsive
# instead of dropping inputs pressed during recovery.
class_name ComboManager
extends RefCounted

# Combo continuation window after a successful hit (contract §0: 0.35 s).
const COMBO_WINDOW := 0.35
# Input buffer length (contract §0: 0.15 s).
const INPUT_BUFFER := 0.15

# Fighter instance id -> combo step (0 = no combo, 1 = after Light 1,
# 2 = after Light 2; the next light input at step 2 is the finisher).
var _steps: Dictionary = {}
# Fighter instance id -> seconds left in the combo window.
var _windows: Dictionary = {}
# Fighter instance id -> buffered attack id ("" when nothing buffered).
var _buffered: Dictionary = {}
# Fighter instance id -> seconds left on the buffered input.
var _buffer_timers: Dictionary = {}
# Fighter instance id -> true when a connected hit is waiting for its
# attack to finish before the combo window opens (see note_hit).
var _pending_window: Dictionary = {}


# Counts every timer down. Called by the CombatManager every frame.
# An expired combo window resets the chain; an expired buffer drops the
# stored input (a stale press must never fire a second later).
func tick(delta: float) -> void:
	for key in _windows.keys():
		_windows[key] = float(_windows[key]) - delta
		if float(_windows[key]) <= 0.0:
			_windows.erase(key)
			_steps[key] = 0
	for key in _buffer_timers.keys():
		_buffer_timers[key] = float(_buffer_timers[key]) - delta
		if float(_buffer_timers[key]) <= 0.0:
			_buffer_timers.erase(key)
			_buffered[key] = &""


# Records a connected hit: advances the chain when the hit attack is the
# expected next step, and marks the combo window as pending — it opens
# when the attack finishes (note_attack_finished), because the clip
# outlasts the window and a window measured from the hit would already
# be closed when the fighter is free again. The hit also supersedes the
# previous attack's window: that window is erased here, so it cannot
# expire mid-chain and wipe the step while this hit is still pending
# (the chain's continuation is governed by THIS attack's finish, not
# the previous one's). A hit with an unexpected attack (e.g. a heavy
# played out of chain) restarts the chain at step 0 instead of
# advancing it.
func note_hit(fighter, attack_id: StringName, weapon_id: StringName) -> void:
	var key = _fighter_key(fighter)
	var chain: Array = AttackData.combo_chain_for(weapon_id)
	var step := int(_steps.get(key, 0))
	var expected: StringName = chain[mini(step, chain.size() - 1)]
	if attack_id == expected and step < AttackData.COMBO_MAX_LENGTH:
		_steps[key] = step + 1
	else:
		_steps[key] = 0
	_windows.erase(key)
	_pending_window[key] = true


# Opens the combo window when a connected attack finishes. Called from
# the manager's attack_finished handler, before buffered inputs execute,
# so a buffered chain input sees the open window.
func note_attack_finished(fighter) -> void:
	var key = _fighter_key(fighter)
	if bool(_pending_window.get(key, false)):
		_pending_window.erase(key)
		_windows[key] = COMBO_WINDOW


# The light attack for the fighter's current chain step: Light 1 at step
# 0, Light 2 at step 1, and the heavy finisher at step 2 (the chain's
# third hit is always the finisher). Used by request_light().
func next_light_attack(fighter, weapon_id: StringName) -> StringName:
	var key = _fighter_key(fighter)
	var step := int(_steps.get(key, 0))
	if step >= AttackData.COMBO_MAX_LENGTH - 1:
		return AttackData.chain_attack_at(weapon_id, AttackData.COMBO_MAX_LENGTH - 1)
	return AttackData.chain_attack_at(weapon_id, step)


# The heavy attack for the fighter's weapon (the finisher, used by
# request_heavy()). Heavy is never chained through the light steps.
func heavy_attack_for(weapon_id: StringName) -> StringName:
	var weapon := WeaponData.get_weapon(weapon_id)
	if weapon == null or weapon.heavy_attacks.is_empty():
		return &""
	return weapon.heavy_attacks[0]


# Stores an input pressed while the fighter is busy. Returns false when
# an input is already buffered (only the latest press is kept — the
# buffer holds one input, not a queue).
func buffer_attack(fighter, attack_id: StringName) -> bool:
	var key = _fighter_key(fighter)
	if String(_buffered.get(key, &"")) != "":
		return false
	_buffered[key] = attack_id
	_buffer_timers[key] = INPUT_BUFFER
	return true


# The buffered input without consuming it ("" when nothing is buffered
# or it expired). The manager peeks each frame and executes the input
# when the fighter is free.
func peek_buffer(fighter) -> StringName:
	return StringName(String(_buffered.get(_fighter_key(fighter), &"")))


# Takes the buffered input when it is still inside its 0.15 s window,
# or "" when nothing is buffered or it expired. Consuming clears it.
func consume_buffer(fighter) -> StringName:
	var key = _fighter_key(fighter)
	var attack_id := StringName(String(_buffered.get(key, &"")))
	if attack_id == &"":
		return &""
	_buffered[key] = &""
	_buffer_timers.erase(key)
	return attack_id


# True while the fighter is inside the combo window (a chained attack
# still counts as a combo step).
func is_in_combo_window(fighter) -> bool:
	return float(_windows.get(_fighter_key(fighter), 0.0)) > 0.0


# Current combo step (0-2). Test probe and HUD read.
func get_step(fighter) -> int:
	return int(_steps.get(_fighter_key(fighter), 0))


# Clears all combo state for a fighter (round reset, fighter removed).
func reset(fighter) -> void:
	var key = _fighter_key(fighter)
	_steps.erase(key)
	_windows.erase(key)
	_buffered.erase(key)
	_buffer_timers.erase(key)
	_pending_window.erase(key)


# Dictionary key for a fighter handle (instance id for Nodes).
func _fighter_key(fighter):
	if fighter is Object:
		return fighter.get_instance_id()
	return fighter
