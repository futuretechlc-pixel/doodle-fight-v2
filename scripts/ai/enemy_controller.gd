# Veil Guard AI controller — distance evaluation, decisions, attacks,
# defence and recovery for the enemy fighter.
# Brief reference: docs/briefs/full-05.md §7 (distance), §8 (timing),
# §9 (anti-cheating), §5 (same combat rules as the player).
# The controller drives the enemy ONLY through the published
# FighterController API (set_move_direction, face_direction, set_blocking,
# try_attack, play_animation) — exactly as a player input would — and it
# never subtracts health directly. Damage is resolved by the combat
# adapter (Package 3's manager at integration; the mock in tests).
# Fighter and adapter references are duck-typed (untyped vars): Package
# 3's manager does not exist yet, so the controller accepts any Node
# exposing the contract §3.1 signals and the FighterController method
# set. The test mocks expose that exact set.
# Stepping: advance(delta) is the single step entry. It is called every
# frame by the owning game-flow manager (DuelManager/PracticeManager);
# this node has no _process of its own, so tests can drive it with fixed
# timesteps and get deterministic results.
class_name EnemyController
extends Node

# Attack clip lengths in seconds (contract §12). Used only as a safety
# timeout for the attack states: the fighter's attack_finished signal
# normally ends an attack, and this timeout only catches an attack whose
# signal never arrives, so the AI can never get stuck attacking.
const ATTACK_DURATIONS := {
	&"vesper_light_1": 0.75, &"vesper_light_2": 0.83, &"vesper_heavy": 1.33,
	&"twin_light_1": 0.58, &"twin_light_2": 0.58, &"twin_heavy": 1.00,
	&"reaver_light": 0.92, &"reaver_heavy": 1.50,
}
# Stamina costs (contract §0): light 12, heavy 25, parry attempt 10.
const STAMINA_COST_LIGHT := 12.0
const STAMINA_COST_HEAVY := 25.0
const STAMINA_COST_PARRY := 10.0
# Attack ids ending in this suffix are heavy attacks (contract §11).
const HEAVY_SUFFIX := "_heavy"

# Distance bands (brief §7). Index order is far -> near so the
# hysteresis check can compare "moving outward" vs "moving closer".
enum Band { APPROACH, OBSERVE, ATTACK, RETREAT }

# The tuning resource (EnemyAIConfig). Set by setup().
var config: EnemyAIConfig = null

# Current AI state, exposed for the game-flow layer and tests.
var _state_machine: EnemyStateMachine = null
# False in Practice passive mode: the enemy stands still and never
# decides (brief §11). True in Duel and in Practice active mode.
var _active: bool = true
# False before start() or after stop(): no decisions, no movement.
var _running: bool = false
# True once the opponent has been defeated: the enemy stops fighting.
var _opponent_defeated: bool = false

var _fighter = null
var _opponent = null
var _combat_adapter = null
# Seconds since this controller started; every reaction and cooldown is
# measured against it so tests can step time deterministically.
var _elapsed: float = 0.0
# Time since the last decision tick (brief §8: decide every 0.15 s,
# never every frame).
var _decision_timer: float = 0.0
var _light_cooldown_remaining: float = 0.0
var _heavy_cooldown_remaining: float = 0.0
var _parry_cooldown_remaining: float = 0.0
# The opponent attack currently being reacted to, if any:
# {"at": float, "attack_id": StringName, "heavy": bool, "responded": bool}.
# A reaction is only legal once _elapsed - at >= reaction_delay.
var _incoming_attack: Dictionary = {}
# Band the distance evaluation currently reports (hysteresis state).
var _current_band: int = Band.APPROACH
# Movement speed factor (1.0 normal, 0.5 for slow observe drift).
var _move_speed_factor: float = 1.0
# Index into the config's light-attack list, so lights alternate.
var _light_index: int = 0


# Wires the controller to its fighters, tuning and combat adapter, and
# creates its state machine. The adapter is the Node exposing the
# contract §3.1 signals (Package 3's combat manager at integration, the
# mock in tests); it may be null, in which case hit reactions and defeat
# are driven only by the fighters' own signals.
func setup(enemy_fighter, opponent_fighter, ai_config: EnemyAIConfig, combat_adapter = null) -> void:
	_fighter = enemy_fighter
	_opponent = opponent_fighter
	config = ai_config
	if config == null:
		push_error("EnemyController: setup called with a null EnemyAIConfig")
		return
	if not config.validate():
		push_warning("EnemyController: EnemyAIConfig failed validation; using it anyway")
	_state_machine = EnemyStateMachine.new()
	_state_machine.name = "EnemyStateMachine"
	add_child(_state_machine)
	_state_machine.setup(_fighter)
	# The fighter's own signals: its attack ending, and the opponent's
	# attacks starting/ending (the trigger for block/parry reactions).
	_fighter.attack_finished.connect(_on_fighter_attack_finished)
	_opponent.attack_started.connect(_on_opponent_attack_started)
	_opponent.attack_finished.connect(_on_opponent_attack_finished)
	set_combat_adapter(combat_adapter)


# (Re)connects the combat adapter (contract §3.1 signals). The manager
# calls this when the adapter appears after setup — for example when
# the integrator sets it after the scene's _ready. Passing null only
# disconnects; it never errors.
func set_combat_adapter(combat_adapter) -> void:
	_disconnect_adapter()
	_combat_adapter = combat_adapter
	if _combat_adapter == null:
		return
	_combat_adapter.attack_connected.connect(_on_attack_connected)
	_combat_adapter.fighter_damaged.connect(_on_fighter_damaged)
	_combat_adapter.fighter_defeated.connect(_on_fighter_defeated)


# Starts decision-making (called by the game-flow manager at round start).
# Resets the whole AI for the new round: the state machine returns to
# IDLE even from DEFEATED (a fresh round starts both fighters alive),
# cooldowns clear, and any pending reaction is dropped. Without the
# reset, an enemy defeated in round 1 would stand still for the rest
# of the match — the terminal DEFEATED guard would never let it fight
# again.
func start() -> void:
	_running = true
	_opponent_defeated = false
	_decision_timer = 0.0
	_light_cooldown_remaining = 0.0
	_heavy_cooldown_remaining = 0.0
	_parry_cooldown_remaining = 0.0
	_incoming_attack = {}
	_current_band = Band.APPROACH
	_move_speed_factor = 1.0
	if _state_machine != null:
		_state_machine.reset()


# Stops decision-making and leaves the enemy idle (round/match end).
func stop() -> void:
	_running = false
	if _state_machine != null and not _state_machine.is_defeated():
		_state_machine.change_state(EnemyStateMachine.State.IDLE)
	if _fighter != null:
		_fighter.call("set_move_direction", 0.0)
		_fighter.call("set_blocking", false)


# Switches Practice passive/active mode (brief §11). A passive enemy
# stands still; an active one fights normally.
func set_active(active: bool) -> void:
	_active = active
	if not active:
		if _state_machine != null and not _state_machine.is_defeated():
			_state_machine.change_state(EnemyStateMachine.State.IDLE)
		if _fighter != null:
			_fighter.call("set_move_direction", 0.0)
			_fighter.call("set_blocking", false)


# Whether the enemy is currently allowed to fight.
func is_active() -> bool:
	return _active


# Current AI state value (EnemyStateMachine.State), for tests and debug.
func get_state() -> int:
	if _state_machine == null:
		return EnemyStateMachine.State.IDLE
	return _state_machine.current_state


# Current AI state name, for debug output and test labels.
func get_state_name() -> String:
	return EnemyStateMachine.state_name(get_state())


# The state machine itself, for tests that need its timers.
func get_state_machine() -> EnemyStateMachine:
	return _state_machine


# Single step entry. Cooldowns tick, the state machine advances, the
# enemy faces its opponent, movement follows the current state, and a
# decision is made every config.decision_interval seconds — never every
# frame (brief §8).
func advance(delta: float) -> void:
	if _state_machine == null:
		return
	_elapsed += delta
	_light_cooldown_remaining = maxf(0.0, _light_cooldown_remaining - delta)
	_heavy_cooldown_remaining = maxf(0.0, _heavy_cooldown_remaining - delta)
	_parry_cooldown_remaining = maxf(0.0, _parry_cooldown_remaining - delta)
	_state_machine.update(delta)
	if _state_machine.is_defeated():
		return
	_face_opponent()
	if not _running or not _active or _opponent_defeated:
		return
	_update_movement()
	_decision_timer += delta
	if _decision_timer >= config.decision_interval:
		_decision_timer -= config.decision_interval
		_make_decision()


# World position of a fighter handle. A handle is the node exposing the
# FighterController API: a Node2D itself (test mock), or the
# FighterController child of a CharacterBody2D (real fighter), in which
# case the position comes from the physics body parent. Shared by the
# game-flow managers and the mock combat manager.
static func fighter_global_position(fighter) -> Vector2:
	if fighter == null:
		return Vector2.ZERO
	if fighter is Node2D:
		return fighter.global_position
	var parent = fighter.get_parent()
	if parent is Node2D:
		return parent.global_position
	return Vector2.ZERO


# Places a fighter handle's body at a world position (the inverse of
# fighter_global_position, used for round spawns).
static func set_fighter_position(fighter, world_position: Vector2) -> void:
	if fighter == null:
		return
	if fighter is Node2D:
		fighter.global_position = world_position
		return
	var parent = fighter.get_parent()
	if parent is Node2D:
		parent.global_position = world_position


# Turns the enemy toward the opponent. Facing is updated every step, not
# just on decisions, so the enemy never attacks backwards.
func _face_opponent() -> void:
	var to_opponent := fighter_global_position(_opponent).x - fighter_global_position(_fighter).x
	if to_opponent > 0.0:
		_fighter.call("face_direction", 1)
	elif to_opponent < 0.0:
		_fighter.call("face_direction", -1)


# Movement follows the current state: approach walks at the opponent,
# retreat backs away from it, every other state stands still. Retreat
# never turns the enemy around — _face_opponent runs after this and
# turns it back toward the opponent, so it backs away facing the fight.
func _update_movement() -> void:
	var state := _state_machine.current_state
	var direction := 0.0
	if state == EnemyStateMachine.State.APPROACH:
		direction = _direction_toward_opponent() * _move_speed_factor
	elif state == EnemyStateMachine.State.RETREAT:
		direction = -_direction_toward_opponent()
	_fighter.call("set_move_direction", direction)


# Sign of the horizontal direction from the enemy to the opponent.
func _direction_toward_opponent() -> float:
	var delta_x := fighter_global_position(_opponent).x - fighter_global_position(_fighter).x
	if delta_x > 0.0:
		return 1.0
	if delta_x < 0.0:
		return -1.0
	return 0.0


# World distance between the fighters (brief §7: actual world distance,
# never screen-space distance).
func _distance_to_opponent() -> float:
	return fighter_global_position(_fighter).distance_to(fighter_global_position(_opponent))


# One decision tick (every config.decision_interval seconds). Does
# nothing when the state machine forbids decisions (attacking, reacting,
# defending, defeated). A reaction to an incoming attack takes priority
# over distance behaviour; otherwise the distance band decides.
func _make_decision() -> void:
	if not _state_machine.can_decide():
		return
	if _try_react_to_incoming():
		return
	var distance := _distance_to_opponent()
	var band := _evaluate_band(distance)
	match band:
		Band.APPROACH:
			_move_speed_factor = 1.0
			_state_machine.change_state(EnemyStateMachine.State.APPROACH)
		Band.OBSERVE:
			# Advance cautiously: half speed toward the opponent,
			# watching rather than sprinting. The drift never stops
			# while the band is OBSERVE, so the enemy always closes
			# into strike range eventually — holding still here would
			# stall the fight forever against a passive opponent.
			_move_speed_factor = 0.5
			_state_machine.change_state(EnemyStateMachine.State.APPROACH)
		Band.ATTACK:
			_decide_attack_or_defense(distance)
		Band.RETREAT:
			_decide_retreat()


# Distance band with hysteresis (brief §7 + §4 of the task): a band only
# changes once the distance has crossed the neighbouring boundary by the
# hysteresis margin, so the enemy never flickers between two states
# when the distance sits on a threshold.
func _evaluate_band(distance: float) -> int:
	var raw := _raw_band(distance)
	if raw == _current_band:
		return _current_band
	var boundaries := [config.approach_threshold, config.observe_threshold, config.attack_threshold]
	if raw < _current_band:
		# Moving outward: the boundary beside the current band must be
		# passed by the hysteresis margin before the band changes.
		var boundary: float = boundaries[_current_band - 1]
		if distance > boundary + config.hysteresis:
			_current_band = raw
	else:
		# Moving closer: same rule in the other direction.
		var boundary2: float = boundaries[_current_band]
		if distance < boundary2 - config.hysteresis:
			_current_band = raw
	return _current_band


# Band from the raw thresholds, no hysteresis: >250 approach, 120–250
# observe, 60–120 attack, <60 retreat (brief §7).
func _raw_band(distance: float) -> int:
	if distance > config.approach_threshold:
		return Band.APPROACH
	if distance > config.observe_threshold:
		return Band.OBSERVE
	if distance >= config.attack_threshold:
		return Band.ATTACK
	return Band.RETREAT


# In attack range: attack when a cooldown is ready and stamina allows,
# otherwise hold a defensive stance. Attacks only start inside
# config.attack_range, so the AI never swings at air (brief §9).
func _decide_attack_or_defense(distance: float) -> void:
	if distance > config.attack_range:
		_move_speed_factor = 1.0
		_state_machine.change_state(EnemyStateMachine.State.APPROACH)
		return
	var stamina: float = _fighter.get("current_stamina")
	var heavy_ready := _heavy_cooldown_remaining <= 0.0 and stamina >= STAMINA_COST_HEAVY
	var light_ready := _light_cooldown_remaining <= 0.0 and stamina >= STAMINA_COST_LIGHT
	if heavy_ready and randf() < config.heavy_chance:
		_start_attack(config.get_heavy_attack(), EnemyStateMachine.State.ATTACK_HEAVY, true)
	elif light_ready:
		_start_attack(_pick_light_attack(), EnemyStateMachine.State.ATTACK_LIGHT, false)
	elif randf() < config.block_stance_chance:
		_start_block()


# Too close: usually back away for config.retreat_duration seconds;
# sometimes counter with a light attack instead, so the retreat is not
# perfectly predictable.
func _decide_retreat() -> void:
	var stamina: float = _fighter.get("current_stamina")
	if (_light_cooldown_remaining <= 0.0 and stamina >= STAMINA_COST_LIGHT
			and randf() < config.counter_chance):
		_start_attack(_pick_light_attack(), EnemyStateMachine.State.ATTACK_LIGHT, false)
		return
	_state_machine.change_state(EnemyStateMachine.State.RETREAT, config.retreat_duration)


# Starts an attack through the fighter's own API and starts its
# cooldown. The state machine refuses the transition when the fighter
# is busy, which is the second guard (after can_decide) against
# attacking during recovery (brief §9).
func _start_attack(attack_anim: StringName, attack_state: int, heavy: bool) -> void:
	var duration: float = ATTACK_DURATIONS.get(attack_anim, 1.0)
	var started := _state_machine.change_state(attack_state, duration + 0.25, attack_anim)
	if not started:
		return
	if heavy:
		_heavy_cooldown_remaining = config.heavy_cooldown
	else:
		_light_cooldown_remaining = config.light_cooldown


# Enters BLOCK for a random duration inside the configured range.
func _start_block() -> void:
	var duration := randf_range(config.block_duration_min, config.block_duration_max)
	_state_machine.change_state(EnemyStateMachine.State.BLOCK, duration)


# Next light attack in the weapon's combo order (light 1, light 2, ...).
func _pick_light_attack() -> StringName:
	var lights := config.get_light_attacks()
	var attack: StringName = lights[_light_index % lights.size()]
	_light_index += 1
	return attack


# Reacts to the opponent's attack, if one is pending and the reaction
# delay has elapsed (brief §8/§9: no instant reactions, no perfect
# blocking). A parry may be attempted against any attack when the parry
# cooldown is ready — heavies are harder to parry through timing, not
# through a special rule (contract §0): a light's hit lands 0.20 s after
# its attack starts, before the 0.25 s reaction delay allows a parry,
# while a heavy's 0.36 s anticipation leaves a real window. Whether the
# parry lands is decided by the 0.12 s window at hit time, never by a
# second roll. Otherwise the AI may block, at the configured chance.
# Returns true when a defence was started (the decision tick is spent).
func _try_react_to_incoming() -> bool:
	if _incoming_attack.is_empty():
		return false
	var since: float = _elapsed - float(_incoming_attack["at"])
	if since < config.reaction_delay:
		return false
	if bool(_incoming_attack["responded"]):
		return false
	_incoming_attack["responded"] = true
	var stamina: float = _fighter.get("current_stamina")
	if (_parry_cooldown_remaining <= 0.0
			and stamina >= STAMINA_COST_PARRY and randf() < config.parry_chance):
		_parry_cooldown_remaining = config.parry_cooldown
		return _state_machine.change_state(EnemyStateMachine.State.PARRY)
	if randf() < config.block_chance:
		_start_block()
		return true
	return false


# True for the heavy attack animations of every weapon (contract §11).
func _is_heavy_attack(attack_anim: StringName) -> bool:
	return String(attack_anim).ends_with(HEAVY_SUFFIX)


# The fighter finished its attack clip: leave the attack state so the
# next decision can run. Recovery is inside the clip, so by the time
# this fires the AI is free to act again.
func _on_fighter_attack_finished(_attack_id: StringName) -> void:
	_state_machine.on_attack_finished()


# The opponent started an attack: record it for a delayed reaction.
# Note the fighter-local signal carries only the attack id (the
# contract §3.1 two-argument form lives on the EventBus, not the
# fighter). The AI knows nothing about the attack before this signal
# fires, and _try_react_to_incoming enforces the reaction delay from
# this moment.
func _on_opponent_attack_started(attack_id: StringName) -> void:
	_incoming_attack = {
		"at": _elapsed,
		"attack_id": attack_id,
		"heavy": _is_heavy_attack(attack_id),
		"responded": false,
	}


# The opponent's attack ended: drop the pending reaction, if any.
func _on_opponent_attack_finished(_attack_id: StringName) -> void:
	_incoming_attack = {}


# A resolved hit: when the enemy is the defender, a light/critical hit
# plays the light reaction and a heavy hit knocks it back. Blocked and
# parried hits never reach this signal as a connection, so no reaction
# is needed for them. The state machine lets a new hit refresh a
# reaction that is already playing.
func _on_attack_connected(_attacker, defender, hit_data) -> void:
	if defender != _fighter or _state_machine.is_defeated():
		return
	var hit_type: StringName = hit_data.get("hit_type")
	# Blocked and parried hits never interrupt the enemy: a block is
	# already being held (BLOCK state) and a parry is its own answer
	# (PARRY state). Only hits that actually land cause a reaction.
	if hit_type == &"block" or hit_type == &"parry":
		return
	if hit_type == &"heavy" or hit_type == &"critical":
		_state_machine.change_state(EnemyStateMachine.State.KNOCKBACK, -1.0, &"", true)
	else:
		_state_machine.change_state(EnemyStateMachine.State.HIT_REACT, -1.0, &"", true)


# Fallback damage reaction for adapters that emit fighter_damaged
# without attack_connected. Only fires when the enemy is not already
# reacting, so it can never downgrade a knockback into a light react.
func _on_fighter_damaged(fighter, _damage: float) -> void:
	if fighter != _fighter or _state_machine.is_defeated():
		return
	var state := _state_machine.current_state
	if state != EnemyStateMachine.State.HIT_REACT and state != EnemyStateMachine.State.KNOCKBACK:
		_state_machine.change_state(EnemyStateMachine.State.HIT_REACT, -1.0, &"", true)


# Defeat, for either fighter. The enemy's own defeat is terminal; the
# opponent's defeat stops the enemy from fighting a dead fighter.
func _on_fighter_defeated(fighter) -> void:
	if fighter == _fighter:
		_state_machine.on_defeated()
	elif fighter == _opponent:
		_opponent_defeated = true
		if _state_machine != null and not _state_machine.is_defeated():
			_state_machine.change_state(EnemyStateMachine.State.IDLE)
		_fighter.call("set_move_direction", 0.0)


# Disconnects the current combat adapter, if any. Guarded per signal so
# swapping adapters (or disconnecting a partial one) never errors.
func _disconnect_adapter() -> void:
	if _combat_adapter == null:
		return
	if _combat_adapter.has_signal("attack_connected") and _combat_adapter.attack_connected.is_connected(_on_attack_connected):
		_combat_adapter.attack_connected.disconnect(_on_attack_connected)
	if _combat_adapter.has_signal("fighter_damaged") and _combat_adapter.fighter_damaged.is_connected(_on_fighter_damaged):
		_combat_adapter.fighter_damaged.disconnect(_on_fighter_damaged)
	if _combat_adapter.has_signal("fighter_defeated") and _combat_adapter.fighter_defeated.is_connected(_on_fighter_defeated):
		_combat_adapter.fighter_defeated.disconnect(_on_fighter_defeated)
