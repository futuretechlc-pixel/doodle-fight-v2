# Headless AI validation — run with the local Godot binary:
#   godot --headless --path . -s tests/ai/validate_ai.gd
# Covers brief §14 tests 1-9 and 15 (approach, observe, attack, retreat,
# reaction delay, light cooldown, heavy cooldown, no attack during
# recovery, normal hitboxes, defeated enemy cannot attack) plus parry
# timing and state-machine transition rules. Everything is driven with
# fixed 1/60 s steps against the mock fighter and mock combat manager,
# so the run is deterministic. Prints one [PASS]/[FAIL] line per check
# and exits 0 only when all pass.
extends SceneTree

# Fixed step for every simulated second (60 FPS physics tick).
const STEP := 1.0 / 60.0

var _checks: int = 0
var _passed: int = 0
# Simulated time across the whole run, for attack-start timestamps.
var _sim_time: float = 0.0


# Runs every test, then prints the result line and exits.
func _initialize() -> void:
	seed(42)
	_test_approach_beyond_250()
	_test_observe_120_250()
	_test_attack_60_120()
	_test_retreat_under_60()
	_test_reaction_delay()
	_test_parry_timing()
	_test_light_cooldown()
	_test_heavy_cooldown()
	_test_no_attack_during_recovery()
	_test_normal_hitboxes()
	_test_defeated_cannot_attack()
	_test_start_resets_after_defeat()
	_test_state_machine_transitions()
	print("RESULT: %d/%d checks passed" % [_passed, _checks])
	quit(0 if _passed == _checks else 1)


# Builds a player/enemy pair at the given distance with a combat
# manager and a running AI controller. `overrides` sets EnemyAIConfig
# fields (and the mock fighters' stats) for deterministic tests:
# block_chance, parry_chance, heavy_chance, counter_chance,
# block_stance_chance, light_cooldown, heavy_cooldown, decision_interval,
# enemy_stamina, enemy_stamina_regen, player_max_health, use_bus
# (bare MockEventBus adapter instead of the hit-resolving manager).
func _make_pair(distance: float, overrides: Dictionary = {}) -> Dictionary:
	var config := EnemyAIConfig.new()
	for key in ["block_chance", "parry_chance", "heavy_chance", "counter_chance",
			"block_stance_chance", "light_cooldown", "heavy_cooldown", "decision_interval"]:
		if overrides.has(key):
			config.set(key, overrides[key])
	var player := MockFighter.new()
	player.name = "Player"
	player.character_id = "kael"
	player.global_position = Vector2(400, 0)
	if overrides.has("player_max_health"):
		player.max_health = float(overrides["player_max_health"])
		player.reset_stats()
	var enemy := MockFighter.new()
	enemy.name = "Enemy"
	enemy.character_id = "veil_guard"
	enemy.move_speed = 240.0
	enemy.light_damage = 90.0
	enemy.heavy_damage = 170.0
	enemy.global_position = Vector2(400 + distance, 0)
	enemy.face_direction(-1)
	if overrides.has("enemy_stamina"):
		enemy.current_stamina = float(overrides["enemy_stamina"])
	if overrides.has("enemy_stamina_regen"):
		enemy.stamina_regen = float(overrides["enemy_stamina_regen"])
	var adapter: Node
	if bool(overrides.get("use_bus", false)):
		adapter = MockEventBus.new()
	else:
		var combat := MockCombatManager.new()
		combat.register_fighter(player)
		combat.register_fighter(enemy)
		adapter = combat
	var controller := EnemyController.new()
	controller.setup(enemy, player, config, adapter)
	controller.start()
	return {"player": player, "enemy": enemy, "combat": adapter, "controller": controller, "config": config}


# Steps a pair forward: the controller decides, then both fighters run
# their timelines. Simulated time is tracked for attack timestamps.
func _step_pair(pair: Dictionary, seconds: float) -> void:
	var steps := int(round(seconds / STEP))
	for i in steps:
		_sim_time += STEP
		(pair["controller"] as EnemyController).advance(STEP)
		(pair["player"] as MockFighter).advance(STEP)
		(pair["enemy"] as MockFighter).advance(STEP)


# Steps only the fighters (no decisions), for hitbox timeline sampling.
func _step_fighters(pair: Dictionary, seconds: float) -> void:
	var steps := int(round(seconds / STEP))
	for i in steps:
		_sim_time += STEP
		(pair["player"] as MockFighter).advance(STEP)
		(pair["enemy"] as MockFighter).advance(STEP)


# Brief §14 test 1: beyond 250 px the enemy approaches.
func _test_approach_beyond_250() -> void:
	var pair := _make_pair(400.0, {"block_chance": 0.0, "parry_chance": 0.0, "heavy_chance": 0.0, "counter_chance": 0.0})
	var enemy: MockFighter = pair["enemy"]
	var start_x := enemy.global_position.x
	var saw_approach := false
	for i in 60:
		_step_pair(pair, STEP)
		if (pair["controller"] as EnemyController).get_state() == EnemyStateMachine.State.APPROACH:
			saw_approach = true
	_check(saw_approach, "approach >250: AI enters APPROACH")
	_check(enemy.global_position.x < start_x, "approach >250: enemy moves toward the player")


# Brief §14 test 2: between 120 and 250 px the enemy observes — a
# cautious half-speed advance, watching rather than sprinting, and no
# attacks until it closes into range.
func _test_observe_120_250() -> void:
	var pair := _make_pair(180.0, {"block_chance": 0.0, "parry_chance": 0.0, "heavy_chance": 0.0, "counter_chance": 0.0})
	var enemy: MockFighter = pair["enemy"]
	var start_x := enemy.global_position.x
	_step_pair(pair, 0.5)
	_check((pair["controller"] as EnemyController).get_state() == EnemyStateMachine.State.APPROACH, "observe 120-250: AI advances cautiously (APPROACH)")
	var moved := start_x - enemy.global_position.x
	_check(moved > 20.0 and moved < 100.0, "observe 120-250: AI drifts at half speed (moved %.0f px in 0.5s)" % moved)
	_check(enemy.attack_count == 0, "observe 120-250: AI does not attack")


# Brief §14 test 3: within 60-120 px the enemy attacks.
func _test_attack_60_120() -> void:
	var pair := _make_pair(90.0, {"block_chance": 0.0, "parry_chance": 0.0, "heavy_chance": 0.0, "counter_chance": 0.0, "block_stance_chance": 0.0})
	var enemy: MockFighter = pair["enemy"]
	var saw_attack := false
	for i in 180:
		_step_pair(pair, STEP)
		if (pair["controller"] as EnemyController).get_state() == EnemyStateMachine.State.ATTACK_LIGHT:
			saw_attack = true
			break
	_check(saw_attack, "attack 60-120: AI enters ATTACK_LIGHT")
	_check(enemy.attack_count >= 1, "attack 60-120: enemy attack started")


# Brief §14 test 4: under 60 px the enemy retreats (counter disabled).
func _test_retreat_under_60() -> void:
	var pair := _make_pair(40.0, {"block_chance": 0.0, "parry_chance": 0.0, "heavy_chance": 0.0, "counter_chance": 0.0})
	var enemy: MockFighter = pair["enemy"]
	var start_x := enemy.global_position.x
	var saw_retreat := false
	for i in 60:
		_step_pair(pair, STEP)
		if (pair["controller"] as EnemyController).get_state() == EnemyStateMachine.State.RETREAT:
			saw_retreat = true
	_check(saw_retreat, "retreat <60: AI enters RETREAT")
	_check(enemy.global_position.x > start_x, "retreat <60: enemy moves away from the player")


# Brief §14 test 5: the reaction delay is at least 0.25 s. The adapter
# is a bare event bus (no hit resolution) so the incoming attack cannot
# knock the enemy into HIT_REACT before the reaction is measured.
func _test_reaction_delay() -> void:
	var pair := _make_pair(90.0, {"use_bus": true, "block_chance": 1.0, "parry_chance": 0.0, "heavy_chance": 0.0, "counter_chance": 0.0,
		"block_stance_chance": 0.0, "enemy_stamina": 0.0, "enemy_stamina_regen": 0.0})
	var player: MockFighter = pair["player"]
	var controller: EnemyController = pair["controller"]
	var attack_at := _sim_time
	player.try_attack(&"vesper_light_1")
	var blocked_before_delay := false
	var block_time := -1.0
	for i in 30:
		_step_pair(pair, STEP)
		if controller.get_state() == EnemyStateMachine.State.BLOCK:
			if _sim_time < attack_at + 0.25:
				blocked_before_delay = true
			if block_time < 0.0:
				block_time = _sim_time
	_check(not blocked_before_delay, "reaction delay: no block before 0.25s after the attack starts")
	_check(block_time >= attack_at + 0.25, "reaction delay: AI blocks at %.2fs after the attack starts (>= 0.25s)" % (block_time - attack_at if block_time >= 0.0 else -1.0))


# Parry timing (contract §0): a heavy attack's 0.36 s anticipation
# leaves a real parry window after the 0.25 s reaction delay, while the
# 0.12 s window itself decides whether the parry lands.
func _test_parry_timing() -> void:
	var pair := _make_pair(90.0, {"block_chance": 0.0, "parry_chance": 1.0, "heavy_chance": 0.0,
		"counter_chance": 0.0, "block_stance_chance": 0.0, "enemy_stamina": 10.0, "enemy_stamina_regen": 0.0})
	var player: MockFighter = pair["player"]
	var enemy: MockFighter = pair["enemy"]
	var combat: MockCombatManager = pair["combat"]
	var controller: EnemyController = pair["controller"]
	# A one-element array, not a bool: lambdas capture locals by value,
	# so a bool flag set inside one would never be seen outside it.
	var parried_flag := [false]
	combat.fighter_parried.connect(func(_fighter) -> void: parried_flag[0] = true)
	var enemy_health := enemy.current_health
	player.try_attack(&"vesper_heavy")
	_step_pair(pair, 0.6)
	_check(controller.get_state() == EnemyStateMachine.State.PARRY or parried_flag[0], "parry: AI parries a heavy attack after the reaction delay")
	_check(parried_flag[0], "parry: heavy hit is parried (fighter_parried emitted)")
	_check(enemy.current_health == enemy_health, "parry: parried hit deals no damage")


# Brief §14 test 6: light cooldown is 1 second — consecutive light
# attacks start at least 1.0 s apart.
func _test_light_cooldown() -> void:
	var pair := _make_pair(90.0, {"block_chance": 0.0, "parry_chance": 0.0, "heavy_chance": 0.0,
		"counter_chance": 0.0, "block_stance_chance": 0.0, "player_max_health": 100000.0})
	var enemy: MockFighter = pair["enemy"]
	var starts: Array[float] = []
	enemy.attack_started.connect(func(_id: StringName) -> void: starts.append(_sim_time))
	_step_pair(pair, 4.0)
	_check(starts.size() >= 2, "light cooldown: at least two light attacks in 4s (got %d)" % starts.size())
	var gaps_ok := true
	for i in range(1, starts.size()):
		if starts[i] - starts[i - 1] < 0.99:
			gaps_ok = false
	_check(gaps_ok, "light cooldown: light attacks start >= 1.0s apart")


# Brief §14 test 7: heavy cooldown is 2.5 seconds — consecutive heavy
# attacks start at least 2.5 s apart (lights may interleave).
func _test_heavy_cooldown() -> void:
	var pair := _make_pair(90.0, {"block_chance": 0.0, "parry_chance": 0.0, "heavy_chance": 1.0,
		"counter_chance": 0.0, "block_stance_chance": 0.0, "player_max_health": 100000.0})
	var enemy: MockFighter = pair["enemy"]
	var heavy_starts: Array[float] = []
	enemy.attack_started.connect(func(attack_id: StringName) -> void:
		if String(attack_id).ends_with("_heavy"):
			heavy_starts.append(_sim_time))
	_step_pair(pair, 8.0)
	_check(heavy_starts.size() >= 2, "heavy cooldown: at least two heavy attacks in 8s (got %d)" % heavy_starts.size())
	var gaps_ok := true
	for i in range(1, heavy_starts.size()):
		if heavy_starts[i] - heavy_starts[i - 1] < 2.49:
			gaps_ok = false
	_check(gaps_ok, "heavy cooldown: heavy attacks start >= 2.5s apart")


# Brief §14 test 8: the AI does not attack during recovery — no second
# attack starts while the first clip is still playing, and the fighter
# itself refuses a second try_attack mid-attack.
func _test_no_attack_during_recovery() -> void:
	var pair := _make_pair(90.0, {"block_chance": 0.0, "parry_chance": 0.0, "heavy_chance": 0.0,
		"counter_chance": 0.0, "block_stance_chance": 0.0})
	var enemy: MockFighter = pair["enemy"]
	var controller: EnemyController = pair["controller"]
	for i in 180:
		_step_pair(pair, STEP)
		if enemy.attack_count >= 1:
			break
	_check(enemy.attack_count == 1, "no attack during recovery: first attack started")
	_check(enemy.try_attack(&"vesper_light_1") == false, "no attack during recovery: fighter refuses a second try_attack mid-attack")
	var attacked_during := false
	for i in 40:
		_step_pair(pair, STEP)
		if enemy.attack_count > 1:
			attacked_during = true
	_check(not attacked_during, "no attack during recovery: AI starts no second attack while the clip plays")
	_check(controller.get_state() == EnemyStateMachine.State.ATTACK_LIGHT, "no attack during recovery: AI stays in ATTACK_LIGHT until the clip ends")


# Brief §14 test 9: the AI uses normal hitboxes — the enemy's hitbox is
# enabled only during the attack's active phase (0.20-0.35 s for
# vesper_light_1), never during anticipation, recovery, or idle.
func _test_normal_hitboxes() -> void:
	var pair := _make_pair(90.0, {"block_chance": 0.0, "parry_chance": 0.0, "heavy_chance": 0.0,
		"counter_chance": 0.0, "block_stance_chance": 0.0})
	var enemy: MockFighter = pair["enemy"]
	for i in 180:
		_step_pair(pair, STEP)
		if enemy.attack_count >= 1:
			break
	_check(enemy.attack_count == 1, "normal hitboxes: attack started for sampling")
	# The attack just started; freeze decisions and sample the fighter's
	# own timeline: anticipation (0.10 s) off, active (0.25 s) on,
	# recovery (0.50 s) off, finished (0.80 s) off.
	(pair["controller"] as EnemyController).stop()
	_check(not enemy.hitbox_enabled, "normal hitboxes: hitbox off during anticipation")
	_step_fighters(pair, 0.25)
	_check(enemy.hitbox_enabled, "normal hitboxes: hitbox on during the active phase")
	_step_fighters(pair, 0.25)
	_check(not enemy.hitbox_enabled, "normal hitboxes: hitbox off during recovery")
	_step_fighters(pair, 0.30)
	_check(not enemy.hitbox_enabled, "normal hitboxes: hitbox off after the attack")


# Brief §14 test 15: a defeated enemy cannot attack.
func _test_defeated_cannot_attack() -> void:
	var pair := _make_pair(90.0, {"block_chance": 0.0, "parry_chance": 0.0, "heavy_chance": 0.0, "counter_chance": 0.0})
	var player: MockFighter = pair["player"]
	var enemy: MockFighter = pair["enemy"]
	var combat: MockCombatManager = pair["combat"]
	var controller: EnemyController = pair["controller"]
	enemy.current_health = 10.0
	combat.resolve_hit(player, enemy, &"vesper_heavy")
	_check(controller.get_state() == EnemyStateMachine.State.DEFEATED, "defeated cannot attack: AI enters DEFEATED")
	_check(enemy.is_defeated(), "defeated cannot attack: fighter is defeated")
	var attacks_at_death := enemy.attack_count
	_step_pair(pair, 2.0)
	_check(enemy.attack_count == attacks_at_death, "defeated cannot attack: no attacks after defeat")
	_check(enemy.try_attack(&"vesper_light_1") == false, "defeated cannot attack: fighter refuses try_attack when defeated")


# Regression (found by the end-to-end duel test): an enemy defeated in
# round 1 must fight again in round 2. start() resets the state machine
# out of terminal DEFEATED; without the reset the enemy stood still for
# the rest of the match and the round could only end by timeout.
func _test_start_resets_after_defeat() -> void:
	var pair := _make_pair(90.0, {"block_chance": 0.0, "parry_chance": 0.0, "heavy_chance": 0.0,
		"counter_chance": 0.0, "block_stance_chance": 0.0})
	var player: MockFighter = pair["player"]
	var enemy: MockFighter = pair["enemy"]
	var combat: MockCombatManager = pair["combat"]
	var controller: EnemyController = pair["controller"]
	enemy.current_health = 10.0
	combat.resolve_hit(player, enemy, &"vesper_heavy")
	_check(controller.get_state() == EnemyStateMachine.State.DEFEATED, "round reset: AI is DEFEATED after the killing blow")
	enemy.reset_stats()
	controller.start()
	_check(controller.get_state() == EnemyStateMachine.State.IDLE, "round reset: start() returns the AI to IDLE")
	var attacks_before := enemy.attack_count
	for i in 180:
		_step_pair(pair, STEP)
		if enemy.attack_count > attacks_before:
			break
	_check(enemy.attack_count > attacks_before, "round reset: AI attacks again in the new round")


# State-machine transition rules: attacks refuse when the fighter is
# busy, DEFEATED is terminal, hit reactions cannot be cut short by a
# decision, and BLOCK releases the block pose on exit.
func _test_state_machine_transitions() -> void:
	var fighter := MockFighter.new()
	var machine := EnemyStateMachine.new()
	machine.setup(fighter)
	_check(machine.current_state == EnemyStateMachine.State.IDLE, "state machine: starts in IDLE")
	_check(machine.change_state(EnemyStateMachine.State.BLOCK, 1.0), "state machine: IDLE -> BLOCK")
	_check(fighter.blocking, "state machine: BLOCK entry holds the block pose")
	_check(machine.change_state(EnemyStateMachine.State.IDLE), "state machine: BLOCK -> IDLE")
	_check(not fighter.blocking, "state machine: BLOCK exit releases the block pose")
	_check(machine.change_state(EnemyStateMachine.State.HIT_REACT), "state machine: IDLE -> HIT_REACT")
	_check(not machine.change_state(EnemyStateMachine.State.IDLE), "state machine: HIT_REACT cannot be cut short by a decision")
	machine.update(0.70)
	_check(machine.current_state == EnemyStateMachine.State.IDLE, "state machine: HIT_REACT exits after its duration")
	machine.on_defeated()
	_check(machine.is_defeated(), "state machine: on_defeated enters DEFEATED")
	_check(not machine.change_state(EnemyStateMachine.State.IDLE), "state machine: DEFEATED is terminal")
	_check(not machine.can_decide(), "state machine: DEFEATED cannot decide")


# Records one check result and prints it. Counts toward the exit code.
func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		_passed += 1
		print("[PASS] " + label)
	else:
		print("[FAIL] " + label)
