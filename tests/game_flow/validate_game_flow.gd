# Headless game-flow validation — run with the local Godot binary:
#   godot --headless --path . -s tests/game_flow/validate_game_flow.gd
# Covers brief §14 tests 10-14 (practice has no timer, duel timer is
# 90 s, best-of-three, timeout winner by health, rewards awarded once)
# plus practice regeneration/reset, the perfect bonus, and the result
# flow wiring to Package 6's ResultScreen. Everything is driven with
# fixed 1/60 s steps against the mock fighters and mock combat manager,
# so the run is deterministic. Prints one [PASS]/[FAIL] line per check
# and exits 0 only when all pass.
extends SceneTree

# Fixed step for every simulated second (60 FPS physics tick).
const STEP := 1.0 / 60.0

# Minimal HUD stand-in: records the last update_combat_state call and
# whether set_practice_mode was called. Mirrors the Package 6 method
# signatures (see /tmp/p5refs/p6_combat_hud.gd) without any UI.
class MockHud:
	extends Node
	var last_update: Dictionary = {}
	var update_count: int = 0
	var practice_mode: bool = false

	func update_combat_state(player_health: float, player_max_health: float, enemy_health: float, enemy_max_health: float, stamina: float, timer_seconds: float, round_number: int, player_name: String, enemy_name: String) -> void:
		last_update = {
			"player_health": player_health, "player_max_health": player_max_health,
			"enemy_health": enemy_health, "enemy_max_health": enemy_max_health,
			"stamina": stamina, "timer": timer_seconds, "round": round_number,
			"player_name": player_name, "enemy_name": enemy_name,
		}
		update_count += 1

	func set_practice_mode(is_practice: bool) -> void:
		practice_mode = is_practice

# Minimal result-screen stand-in: records the last show_result call.
# Mirrors Package 6's ResultScreen.show_result signature.
class MockResultScreen:
	extends Node
	signal rematch_requested
	signal menu_requested
	var last_result: Dictionary = {}
	var show_count: int = 0

	func show_result(did_win: bool, reward_amount: int, perfect_bonus: int = 0) -> void:
		last_result = {"did_win": did_win, "reward": reward_amount, "perfect_bonus": perfect_bonus}
		show_count += 1

var _checks: int = 0
var _passed: int = 0


# Runs every test, then prints the result line and exits.
func _initialize() -> void:
	seed(7)
	_test_spawns_on_arena_floor()
	_test_practice_no_timer()
	_test_practice_regen_and_reset()
	_test_duel_timer_90()
	_test_best_of_three()
	_test_timeout_winner_by_health()
	_test_rewards_awarded_once()
	_test_perfect_bonus()
	_test_result_flow_wiring()
	print("RESULT: %d/%d checks passed" % [_passed, _checks])
	quit(0 if _passed == _checks else 1)


# Builds a player/enemy pair at the given distance with a mock combat
# manager. The AI is deterministic (no blocks, parries, heavies or
# counters) unless overrides say otherwise.
func _make_pair(distance: float, overrides: Dictionary = {}) -> Dictionary:
	var config := EnemyAIConfig.new()
	for key in ["block_chance", "parry_chance", "heavy_chance", "counter_chance", "block_stance_chance"]:
		if overrides.has(key):
			config.set(key, overrides[key])
	var player := MockFighter.new()
	player.name = "Player"
	player.character_id = "kael"
	player.global_position = Vector2(400, 0)
	var enemy := MockFighter.new()
	enemy.name = "Enemy"
	enemy.character_id = "veil_guard"
	enemy.move_speed = 240.0
	enemy.light_damage = 90.0
	enemy.heavy_damage = 170.0
	enemy.global_position = Vector2(400 + distance, 0)
	enemy.face_direction(-1)
	var combat := MockCombatManager.new()
	combat.register_fighter(player)
	combat.register_fighter(enemy)
	return {"player": player, "enemy": enemy, "combat": combat, "config": config}


# Steps a duel or practice manager plus both fighters forward.
func _step_manager(manager: Node, pair: Dictionary, seconds: float) -> void:
	var steps := int(round(seconds / STEP))
	for i in steps:
		manager.advance(STEP)
		(pair["player"] as MockFighter).advance(STEP)
		(pair["enemy"] as MockFighter).advance(STEP)


# Kills a fighter through the mock combat manager (health set low first
# so any hit is lethal, even a blocked one). Defence flags are cleared
# first so a parry or block cannot swallow the scripted killing blow.
func _kill(combat: MockCombatManager, attacker: MockFighter, victim: MockFighter) -> void:
	victim.current_health = 10.0
	victim.blocking = false
	victim.parry_window_remaining = 0.0
	combat.resolve_hit(attacker, victim, &"vesper_heavy")


# Round 4 spawn fix: both managers' default spawns must sit ON the
# arena floor (BrokenSanctumArena.GROUND_Y is 560; a fighter's origin
# is its feet), so neither fighter hovers and falls at round start.
# Was 500 — 60 px above the floor, ~0.3 s of falling every round.
func _test_spawns_on_arena_floor() -> void:
	var duel := DuelManager.new()
	var practice := PracticeManager.new()
	_check(duel.player_spawn.y == 560.0, "spawn floor: duel player spawn y is the floor (560), got %.0f" % duel.player_spawn.y)
	_check(duel.enemy_spawn.y == 560.0, "spawn floor: duel enemy spawn y is the floor (560), got %.0f" % duel.enemy_spawn.y)
	_check(practice.player_spawn.y == 560.0, "spawn floor: practice player spawn y is the floor (560), got %.0f" % practice.player_spawn.y)
	_check(practice.enemy_spawn.y == 560.0, "spawn floor: practice enemy spawn y is the floor (560), got %.0f" % practice.enemy_spawn.y)


# Brief §14 test 10: practice mode has no timer — after two minutes of
# simulated practice, no round or match ever started or ended, and the
# HUD was fed an unlimited timer.
func _test_practice_no_timer() -> void:
	var pair := _make_pair(300.0)
	var manager := PracticeManager.new()
	var hud := MockHud.new()
	manager.setup(pair["player"], pair["enemy"], pair["combat"], pair["config"])
	manager._hud = hud
	_step_manager(manager, pair, 120.0)
	_check(manager.get_reward() == 0, "practice no timer: practice pays 0 Veil Shards")
	_check(hud.last_update.get("timer", 0.0) == -1.0, "practice no timer: HUD fed an unlimited timer (-1)")
	_check(hud.practice_mode, "practice no timer: HUD told this is practice mode")


# Practice regeneration and reset: damage pauses regen for 1 s, then
# health climbs back; reset restores full health and spawn positions.
func _test_practice_regen_and_reset() -> void:
	var pair := _make_pair(300.0)
	var manager := PracticeManager.new()
	manager.setup(pair["player"], pair["enemy"], pair["combat"], pair["config"])
	# Passive enemy: no combat may interrupt the regeneration window.
	manager.set_enemy_active(false)
	var player: MockFighter = pair["player"]
	var enemy: MockFighter = pair["enemy"]
	player.current_health = 500.0
	enemy.current_health = 400.0
	_step_manager(manager, pair, 5.0)
	_check(player.current_health > 500.0, "practice regen: player health regenerates (%.0f)" % player.current_health)
	_check(enemy.current_health > 400.0, "practice regen: enemy health regenerates (%.0f)" % enemy.current_health)
	# A one-element array, not an int: lambdas capture locals by value,
	# so a counter incremented inside one would never be seen outside.
	var resets := [0]
	manager.encounter_reset.connect(func() -> void: resets[0] += 1)
	player.global_position = Vector2(100, 0)
	manager.reset_encounter()
	_check(resets[0] == 1, "practice reset: encounter_reset emitted")
	_check(player.current_health == player.max_health, "practice reset: player health restored")
	_check(enemy.current_health == enemy.max_health, "practice reset: enemy health restored")
	_check(player.global_position == manager.player_spawn, "practice reset: player back at spawn")
	_check(enemy.global_position == manager.enemy_spawn, "practice reset: enemy back at spawn")


# Brief §14 test 11: the duel timer is 90 seconds.
func _test_duel_timer_90() -> void:
	var pair := _make_pair(500.0)
	var manager := DuelManager.new()
	var hud := MockHud.new()
	manager.setup(pair["player"], pair["enemy"], pair["combat"], pair["config"])
	manager._hud = hud
	manager.start_match()
	_check(manager.round_timer == 90.0, "duel timer: round starts at 90s")
	_step_manager(manager, pair, 10.0)
	_check(absf(manager.round_timer - 80.0) < 0.1, "duel timer: 80s remain after 10s (got %.2f)" % manager.round_timer)
	_check(hud.last_update.get("round", 0) == 1, "duel timer: HUD shows round 1")


# Brief §14 test 12: best-of-three — the player wins rounds 1 and 2,
# the match ends 2-0 after exactly 2 rounds, and the reward is claimed.
func _test_best_of_three() -> void:
	var pair := _make_pair(90.0)
	var manager := DuelManager.new()
	manager.setup(pair["player"], pair["enemy"], pair["combat"], pair["config"])
	var player: MockFighter = pair["player"]
	var enemy: MockFighter = pair["enemy"]
	var combat: MockCombatManager = pair["combat"]
	var rounds: Array = []
	var results: Array = []
	manager.round_finished.connect(func(winner) -> void: rounds.append(winner))
	manager.match_finished.connect(func(result: MatchResult) -> void: results.append(result))
	manager.start_match()
	_check(manager.current_round == 1, "best-of-three: match starts in round 1")
	_kill(combat, player, enemy)
	_step_manager(manager, pair, 0.1)
	_check(rounds.size() == 1 and rounds[0] == player, "best-of-three: round 1 goes to the player")
	_check(manager.player_round_wins == 1, "best-of-three: player has 1 round win")
	_step_manager(manager, pair, 1.2)
	_check(manager.current_round == 2, "best-of-three: round 2 starts after the break")
	_kill(combat, player, enemy)
	_step_manager(manager, pair, 2.0)
	_check(results.size() == 1, "best-of-three: match finishes after round 2")
	_check(results[0].did_player_win, "best-of-three: player wins the match 2-0")
	_check(results[0].rounds_played == 2, "best-of-three: match lasted 2 rounds, not 3")
	_check(manager.phase == DuelManager.Phase.MATCH_END, "best-of-three: manager is in MATCH_END")
	_check(manager.current_round <= DuelManager.MAX_ROUNDS, "best-of-three: three-round maximum respected")


# Brief §14 test 13: a round that times out goes to the fighter with
# more remaining health; an exact tie goes to the player.
func _test_timeout_winner_by_health() -> void:
	var pair := _make_pair(500.0)
	var manager := DuelManager.new()
	manager.setup(pair["player"], pair["enemy"], pair["combat"], pair["config"])
	var player: MockFighter = pair["player"]
	var enemy: MockFighter = pair["enemy"]
	var winners: Array = []
	manager.round_finished.connect(func(winner) -> void: winners.append(winner))
	manager.get_ai_controller().set_active(false)
	manager.start_match()
	player.current_health = 800.0
	enemy.current_health = 500.0
	_step_manager(manager, pair, 91.0)
	_check(winners.size() >= 1 and winners[0] == player, "timeout winner: higher remaining health wins the round")
	# Round 2: an exact tie goes to the player (documented tiebreak).
	player.current_health = 600.0
	enemy.current_health = 600.0
	_step_manager(manager, pair, 92.0)
	_check(winners.size() >= 2 and winners[1] == player, "timeout winner: exact tie goes to the player")


# Brief §14 test 14: rewards are awarded once — a second claim returns
# 0, and the duel's calculator refuses a duplicate after the match.
func _test_rewards_awarded_once() -> void:
	var calculator := RewardCalculator.new()
	_check(RewardCalculator.calculate_reward(true, false) == 100, "rewards: victory pays 100")
	_check(RewardCalculator.calculate_reward(false, false) == 35, "rewards: defeat pays 35")
	_check(RewardCalculator.calculate_reward(true, true) == 130, "rewards: perfect victory pays 130")
	_check(calculator.claim_reward(true, false) == 100, "rewards: first claim pays 100")
	_check(calculator.claim_reward(true, false) == 0, "rewards: second claim pays 0 (single-award guard)")
	_check(calculator.is_claimed(), "rewards: calculator records the claim")
	# The same guard holds through a full duel.
	var pair := _make_pair(90.0)
	var manager := DuelManager.new()
	manager.setup(pair["player"], pair["enemy"], pair["combat"], pair["config"])
	var results: Array = []
	manager.match_finished.connect(func(result: MatchResult) -> void: results.append(result))
	manager.start_match()
	_kill(pair["combat"], pair["player"], pair["enemy"])
	_step_manager(manager, pair, 0.1)
	_step_manager(manager, pair, 1.2)
	_kill(pair["combat"], pair["player"], pair["enemy"])
	_step_manager(manager, pair, 2.0)
	_check(results.size() == 1, "rewards: match finished exactly once")
	_check(manager.get_reward_calculator().claim_reward(true, false) == 0, "rewards: duel calculator refuses a duplicate claim after the match")


# Perfect bonus: winning the match without losing a round and without
# taking any damage pays 100 + 30.
func _test_perfect_bonus() -> void:
	var pair := _make_pair(90.0)
	var manager := DuelManager.new()
	manager.setup(pair["player"], pair["enemy"], pair["combat"], pair["config"])
	manager.get_ai_controller().set_active(false)
	var results: Array = []
	manager.match_finished.connect(func(result: MatchResult) -> void: results.append(result))
	manager.start_match()
	_kill(pair["combat"], pair["player"], pair["enemy"])
	_step_manager(manager, pair, 0.1)
	_step_manager(manager, pair, 1.2)
	_kill(pair["combat"], pair["player"], pair["enemy"])
	_step_manager(manager, pair, 2.0)
	_check(results.size() == 1, "perfect bonus: match finished")
	_check(results[0].perfect, "perfect bonus: no damage taken and no round lost is perfect")
	_check(results[0].total_reward == 130, "perfect bonus: perfect victory pays 130 (got %d)" % results[0].total_reward)
	_check(results[0].perfect_bonus == 30, "perfect bonus: perfect bonus is 30")


# Result flow wiring: the match result reaches the result screen with
# the authoritative values, exactly as ResultScreen.show_result wants.
func _test_result_flow_wiring() -> void:
	var pair := _make_pair(90.0)
	var manager := DuelManager.new()
	manager.setup(pair["player"], pair["enemy"], pair["combat"], pair["config"])
	manager.get_ai_controller().set_active(false)
	var screen := MockResultScreen.new()
	var flow := ResultFlow.new()
	# Wire by hand (the scene version wires by NodePath in _ready).
	flow._manager = manager
	flow._result_screen = screen
	manager.match_finished.connect(flow._on_match_finished)
	manager.start_match()
	_kill(pair["combat"], pair["player"], pair["enemy"])
	_step_manager(manager, pair, 0.1)
	_step_manager(manager, pair, 1.2)
	_kill(pair["combat"], pair["player"], pair["enemy"])
	_step_manager(manager, pair, 2.0)
	_check(screen.show_count == 1, "result flow: show_result called exactly once")
	_check(bool(screen.last_result.get("did_win", false)), "result flow: victory shown")
	_check(int(screen.last_result.get("reward", 0)) == 130, "result flow: reward 130 shown (got %d)" % int(screen.last_result.get("reward", 0)))
	_check(int(screen.last_result.get("perfect_bonus", 0)) == 30, "result flow: perfect bonus 30 shown")


# Records one check result and prints it. Counts toward the exit code.
func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		_passed += 1
		print("[PASS] " + label)
	else:
		print("[FAIL] " + label)
