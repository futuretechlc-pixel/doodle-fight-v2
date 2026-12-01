# Veil Guard AI state machine — the ten required enemy states.
# Brief reference: docs/briefs/full-05.md §6 (states), §8 (timing).
# This node owns only state and timing: which state the enemy is in, how
# long it has been there, and the fighter calls that entering or leaving
# a state requires (blocking on/off, starting an attack). All decisions
# about WHICH state to enter live in EnemyController; this machine only
# enforces that transitions are legal, so the AI can never attack while
# hit, block while defeated, or leave a hit reaction early.
# The fighter reference is duck-typed to the published FighterController
# API (set_move_direction, set_blocking, try_attack, play_animation):
# the real controller and the test mock both expose that exact method set.
class_name EnemyStateMachine
extends Node

# Emitted on every state change, for debugging and for the game-flow
# layer (arguments are the State enum values before and after).
signal state_changed(from_state: int, to_state: int)

# The ten required states (brief §6). No behaviour tree, just this enum.
enum State { IDLE, APPROACH, RETREAT, ATTACK_LIGHT, ATTACK_HEAVY, BLOCK, PARRY, HIT_REACT, KNOCKBACK, DEFEATED }

# Hit-reaction lengths, from the animation clip table (contract §12):
# hit_light is 0.67 s, knockback is 0.83 s, parry is 0.67 s.
const HIT_REACT_DURATION := 0.67
const KNOCKBACK_DURATION := 0.83
const PARRY_DURATION := 0.67

# State names in enum order, for state_name() and debug output.
const STATE_NAMES: Array[String] = [
	"IDLE", "APPROACH", "RETREAT", "ATTACK_LIGHT", "ATTACK_HEAVY",
	"BLOCK", "PARRY", "HIT_REACT", "KNOCKBACK", "DEFEATED",
]

# The state the enemy is in right now.
var current_state: int = State.IDLE
# Seconds spent in the current state. The controller reads this to know
# when a timed state (block, retreat) has run its course.
var state_time: float = 0.0

# Fighter handle (FighterController node, or the test mock). Set by setup().
var _fighter = null
# Auto-exit timer: when > 0 the machine returns to IDLE once state_time
# passes it. -1 means the state is open-ended and only the controller
# (or an event such as attack_finished) ends it.
var _state_timeout: float = -1.0


# Wires the machine to its fighter. Called once by EnemyController.setup().
func setup(fighter) -> void:
	_fighter = fighter
	_change_to(State.IDLE, -1.0)


# Advances the state clock and auto-exits timed states. Called every
# frame by the controller; this node has no _process of its own so tests
# can drive it deterministically.
func update(delta: float) -> void:
	state_time += delta
	if _state_timeout > 0.0 and state_time >= _state_timeout and current_state != State.DEFEATED:
		_change_to(State.IDLE, -1.0)


# Requests a state change. Returns false when the transition is illegal:
# DEFEATED is terminal, and HIT_REACT/KNOCKBACK cannot be cut short by
# a decision (only a new hit or defeat may refresh them, via force).
# attack_anim is used only for ATTACK_LIGHT/ATTACK_HEAVY: it is the
# contract animation name handed to the fighter's try_attack().
# force bypasses the leave guard; only the controller's hit handlers use
# it, so a new hit can refresh or upgrade a reaction already playing.
func change_state(new_state: int, timeout: float = -1.0, attack_anim: StringName = &"", force: bool = false) -> bool:
	if current_state == State.DEFEATED:
		return false
	if current_state == new_state:
		return true
	if not force and not _can_leave(current_state, new_state):
		return false
	return _change_to(new_state, timeout, attack_anim)


# True when the controller may make a new decision: only from the idle
# and approach states. Attacks, reactions, defence and defeat all hold
# the AI until they resolve, which is what stops attack spam and
# instant cancels (brief §9).
func can_decide() -> bool:
	return current_state == State.IDLE or current_state == State.APPROACH


# True while the enemy is in any state that forbids starting an attack.
func is_busy() -> bool:
	return not can_decide()


# True once the enemy has been defeated (terminal state).
func is_defeated() -> bool:
	return current_state == State.DEFEATED


# Ends an attack state when the fighter's attack_finished signal fires.
# A no-op outside ATTACK_* so stray signals cannot disturb other states.
func on_attack_finished() -> void:
	if current_state == State.ATTACK_LIGHT or current_state == State.ATTACK_HEAVY:
		_change_to(State.IDLE, -1.0)


# Resets the machine to IDLE for a new round. This is the ONLY way out
# of DEFEATED: a new round starts both fighters fresh, so the terminal
# guard is bypassed deliberately here and nowhere else. The old
# state's exit behaviour still runs (a block is released, movement
# stops), so no pose or flag leaks into the new round.
func reset() -> void:
	var old_state := current_state
	_exit_state(old_state)
	current_state = State.IDLE
	state_time = 0.0
	_state_timeout = -1.0
	state_changed.emit(old_state, State.IDLE)


# Enters the terminal DEFEATED state from anywhere (a hit that kills the
# enemy interrupts whatever it was doing, including an attack).
func on_defeated() -> void:
	if current_state != State.DEFEATED:
		_change_to(State.DEFEATED, -1.0)


# Human-readable name for a state value (debug output and test labels).
static func state_name(state: int) -> String:
	if state < 0 or state >= STATE_NAMES.size():
		return "UNKNOWN"
	return STATE_NAMES[state]


# Whether the current state may be left for the requested one. Hit
# reactions must play out (their timeout ends them); everything else
# may be interrupted by a hit reaction, a knockback, or defeat, because
# being hit always wins over what the AI was doing.
func _can_leave(from_state: int, to_state: int) -> bool:
	if from_state == State.HIT_REACT or from_state == State.KNOCKBACK:
		return to_state == State.HIT_REACT or to_state == State.KNOCKBACK or to_state == State.DEFEATED
	return true


# Performs the transition: runs the old state's exit behaviour, the new
# state's entry behaviour, and emits state_changed. Returns false only
# when an attack entry fails (the fighter refused try_attack because it
# is busy), in which case the machine stays in the old state.
func _change_to(new_state: int, timeout: float, attack_anim: StringName = &"") -> bool:
	var old_state := current_state
	# Entry behaviour that can fail must run first: an attack that the
	# fighter refuses must not leave the machine in the attack state.
	if new_state == State.ATTACK_LIGHT or new_state == State.ATTACK_HEAVY:
		if _fighter == null or not bool(_fighter.call("try_attack", attack_anim)):
			return false
	_exit_state(old_state)
	current_state = new_state
	state_time = 0.0
	_state_timeout = timeout
	_enter_state(new_state)
	state_changed.emit(old_state, new_state)
	return true


# Entry behaviour per state. Timed reactions set their own timeout here
# so the machine exits them even if no other event arrives.
func _enter_state(state: int) -> void:
	if _fighter == null:
		return
	match state:
		State.BLOCK:
			_fighter.call("set_blocking", true)
		State.PARRY:
			# FighterController exposes no play_parry(), so the parry
			# clip is driven directly. The defensive window itself is
			# enforced by this machine's PARRY state and timeout, not by
			# the clip; see docs/AI_BEHAVIOR.md (known integration gap).
			_fighter.call("play_animation", &"parry")
			_state_timeout = PARRY_DURATION
		State.HIT_REACT:
			_fighter.call("set_move_direction", 0.0)
			_state_timeout = HIT_REACT_DURATION
		State.KNOCKBACK:
			_fighter.call("set_move_direction", 0.0)
			_state_timeout = KNOCKBACK_DURATION
		State.DEFEATED:
			_fighter.call("set_move_direction", 0.0)
			_fighter.call("set_blocking", false)


# Exit behaviour per state. Blocking is always released on exit so the
# enemy can never get stuck blocking; attacks stop all movement.
func _exit_state(state: int) -> void:
	if _fighter == null:
		return
	match state:
		State.BLOCK:
			_fighter.call("set_blocking", false)
		State.ATTACK_LIGHT, State.ATTACK_HEAVY:
			_fighter.call("set_move_direction", 0.0)
