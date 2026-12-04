# Duel manager — best-of-three duel flow with a 90-second round timer.
# Brief reference: docs/briefs/full-05.md §11 (duel) and §12 (rewards).
# One opponent, three rounds maximum, first to two round wins takes the
# match, and a round that times out goes to the fighter with more
# remaining health (an exact tie goes to the player — documented here
# because the brief does not name a tiebreak).
# The manager owns the enemy AI (it creates the EnemyController) and
# takes the combat adapter as an injected dependency: any Node exposing
# the contract §3.1 signals (Package 3's combat manager at integration,
# the mock in tests). The real Package 3 manager drops in without any
# change to this file. The effects manager (Package 4) and the HUD
# (Package 6) are optional duck-typed hooks: when present they are fed,
# when absent the duel runs without them.
# Fighter handles are the nodes exposing the FighterController API — the
# FighterController child of a real fighter, the mock itself in tests.
# Stepping: advance(delta) is the single step entry, called every frame
# from _process; tests drive advance() directly with fixed timesteps.
class_name DuelManager
extends Node

# Contract §3.1: emitted when a round ends; winner is the winning
# fighter handle. The EventBus autoload does not exist yet, so this
# manager is the emitter until the integrator moves the signal there.
signal round_finished(winner)
# Emitted when a round starts (round_number is 1-based).
signal round_started(round_number: int)
# Emitted once, at match end, with the full MatchResult.
signal match_finished(result: MatchResult)

enum Phase { IDLE, FIGHTING, ROUND_END, MATCH_END }

# Duel rules (brief §11). Kept as constants, not exports, because the
# brief fixes them.
const ROUND_TIME := 90.0
const MAX_ROUNDS := 3
const WINS_TO_WIN := 2
# Pause between rounds, so a round win reads before the next round.
const ROUND_BREAK := 1.0

# Node paths, wired in the mode scene. combat_adapter_path is empty
# until the integrator points it at Package 3's combat manager; hud_path
# is empty until it points at Package 6's CombatHud.
@export var player_fighter_path: NodePath = NodePath("")
@export var enemy_fighter_path: NodePath = NodePath("")
@export var combat_adapter_path: NodePath = NodePath("")
@export var effects_manager_path: NodePath = NodePath("")
@export var hud_path: NodePath = NodePath("")
# Round spawns. The y must sit on the arena floor (Package 2's arena):
# BrokenSanctumArena.GROUND_Y is 560 and the floor collision top is
# 560 too, and a fighter's origin is its feet (the body capsule bottom
# is at local y 0), so y 560 puts both fighters' feet on the floor from
# the first frame. Was 500 — 60 px above the floor — so both fighters
# fell for ~0.3 s at the start of every round (frame-0 hover).
# x puts the fighters 500 px apart so the AI has to approach (brief §7).
@export var player_spawn: Vector2 = Vector2(390, 560)
@export var enemy_spawn: Vector2 = Vector2(890, 560)
# Enemy tuning (an EnemyAIConfig). Null falls back to a default config
# built in setup(): EnemyAIConfig.new() carries the documented default
# tuning in its @export defaults, so no .tres preset is needed. (No
# .tres preset exists, per the 2026-12-01 15:45 EET standing rule:
# resources/ai/ is not an approved Package 5 path.)
@export var ai_config: EnemyAIConfig = null
# Weapon each fighter holds (StringNames from the contract §1 weapon
# table). The game root sets these from the menu's start_requested args;
# the Vesper Blade is the default for both (the menu's default pick and
# the AI's default in AI_BEHAVIOR.md), so a duel built without a menu
# still fights with the standard weapon.
@export var player_weapon_id: StringName = &"vesper_blade"
@export var enemy_weapon_id: StringName = &"vesper_blade"

# Match state, exposed for tests and the UI layer.
var phase: int = Phase.IDLE
var current_round: int = 0
var player_round_wins: int = 0
var enemy_round_wins: int = 0
var round_timer: float = 0.0

var _player = null
var _enemy = null
var _combat_adapter = null
var _effects_manager = null
var _hud = null
var _ai: EnemyController = null
var _rewards := RewardCalculator.new()
var _player_damage_taken: float = 0.0
var _match_elapsed: float = 0.0
var _round_end_timer: float = 0.0
# "next_round" or "finish_match": what happens when the round break ends.
var _after_break: String = ""
# Last values fed to the HUD, so the HUD is only updated when something
# actually changed (its update builds tweens on every call).
var _hud_cache: Dictionary = {}


# Auto-wires from the exported paths when the scene loads. Manual setup
# (tests, or an integrator that builds the duel in code) calls setup()
# directly instead; _ready skips it when the paths are empty.
func _ready() -> void:
	var player = _resolve(player_fighter_path)
	var enemy = _resolve(enemy_fighter_path)
	if player != null and enemy != null:
		setup(player, enemy, _resolve(combat_adapter_path), ai_config)
		_effects_manager = _resolve(effects_manager_path)
		_hud = _resolve(hud_path)


# Per-frame step in production; forwards to advance().
func _process(delta: float) -> void:
	advance(delta)


# Single step entry. Counts the round timer down, drives the enemy AI,
# feeds the HUD, and advances the round break. Tests call this directly
# with fixed timesteps instead of adding the manager to the tree.
func advance(delta: float) -> void:
	match phase:
		Phase.FIGHTING:
			_match_elapsed += delta
			round_timer -= delta
			if _ai != null:
				_ai.advance(delta)
			_feed_hud()
			if round_timer <= 0.0:
				_end_round(_timeout_winner())
		Phase.ROUND_END:
			_round_end_timer -= delta
			if _round_end_timer <= 0.0:
				if _after_break == "finish_match":
					_finish_match()
				else:
					_start_round()


# Wires the duel to its fighters and adapter. Applies the AI config to
# the enemy fighter (so the resource is the single source of enemy
# tuning), creates the enemy AI, and connects the adapter signals.
# The adapter may be null: the duel still runs (timer and timeout
# work), but defeats are only detected once one is connected.
func setup(player_fighter, enemy_fighter, combat_adapter = null, config: EnemyAIConfig = null) -> void:
	_player = player_fighter
	_enemy = enemy_fighter
	if config == null:
		config = EnemyAIConfig.new()
	ai_config = config
	_apply_config_to_fighter(_enemy, config)
	# A null argument must not drop an adapter the integrator already
	# set (for example before _ready ran): keep the stored one.
	if combat_adapter != null:
		_combat_adapter = combat_adapter
	if _ai == null:
		_ai = EnemyController.new()
		_ai.name = "EnemyController"
		add_child(_ai)
		_ai.setup(_enemy, _player, config, _combat_adapter)
	set_combat_adapter(_combat_adapter)


# (Re)connects the combat adapter. Called by setup() and by the
# integrator when the adapter appears after the duel was built. Passing
# null is a no-op (it never disconnects a working adapter), and the
# adapter is forwarded to the enemy AI so its hit reactions and defeat
# handling follow the same adapter. Connecting an adapter also registers
# both fighters with it and equips their weapons (see
# _register_fighters_with_combat): without that step no production code
# ever called register_fighter and the duel could not fight.
func set_combat_adapter(combat_adapter) -> void:
	if combat_adapter == null:
		return
	_disconnect_adapter()
	_combat_adapter = combat_adapter
	_combat_adapter.fighter_defeated.connect(_on_fighter_defeated)
	_combat_adapter.fighter_damaged.connect(_on_fighter_damaged)
	_combat_adapter.attack_connected.connect(_on_attack_connected)
	if _ai != null:
		_ai.set_combat_adapter(combat_adapter)
	_register_fighters_with_combat()


# Registers both fighters with the combat adapter and equips their
# weapons. This is the glue the shipped duel was missing: no production
# code called register_fighter, so the stamina manager defaulted an
# unregistered fighter to 0.0 stamina and no attack ever started (the
# integrator measured 0 attacks in 600 frames). Duck-typed (has_method)
# so the mock adapter in Package 5's tests — which has register_fighter
# but no equip_weapon — keeps working, and re-registration is safe:
# both the real manager and the mock ignore duplicate register_fighter
# calls, and equipping the same weapon twice is a plain reassignment.
func _register_fighters_with_combat() -> void:
	if _combat_adapter == null or _player == null or _enemy == null:
		return
	if _combat_adapter.has_method("register_fighter"):
		_combat_adapter.register_fighter(_player)
		_combat_adapter.register_fighter(_enemy)
	if _combat_adapter.has_method("equip_weapon"):
		_combat_adapter.equip_weapon(_player, player_weapon_id)
		_combat_adapter.equip_weapon(_enemy, enemy_weapon_id)


# The enemy AI controller, for tests and for the integrator.
func get_ai_controller() -> EnemyController:
	return _ai


# The reward calculator, so tests can prove the single-award guard.
func get_reward_calculator() -> RewardCalculator:
	return _rewards


# Starts a new match: wins, round counter, damage record and reward
# guard are reset, then round 1 begins.
func start_match() -> void:
	if _player == null or _enemy == null:
		push_error("DuelManager: start_match called before setup")
		return
	player_round_wins = 0
	enemy_round_wins = 0
	current_round = 0
	_player_damage_taken = 0.0
	_match_elapsed = 0.0
	_rewards.reset_claim()
	_start_round()


# Starts the next round: fighters return to their spawns at full health
# and stamina, facing each other, the timer resets to 90 seconds, and
# the AI starts deciding again.
func _start_round() -> void:
	current_round += 1
	_reset_fighters()
	round_timer = ROUND_TIME
	phase = Phase.FIGHTING
	if _ai != null:
		_ai.start()
	_feed_hud(true)
	round_started.emit(current_round)


# Ends a round with the given winner, records the round win, and either
# schedules the match end (someone reached two wins, or round 3 ended)
# or the next round after the break. Emits round_finished(winner) per
# contract §3.1.
func _end_round(winner) -> void:
	if phase != Phase.FIGHTING:
		return
	phase = Phase.ROUND_END
	_round_end_timer = ROUND_BREAK
	if _ai != null:
		_ai.stop()
	if winner == _player:
		player_round_wins += 1
	else:
		enemy_round_wins += 1
	_feed_hud(true)
	round_finished.emit(winner)
	if player_round_wins >= WINS_TO_WIN or enemy_round_wins >= WINS_TO_WIN or current_round >= MAX_ROUNDS:
		_after_break = "finish_match"
	else:
		_after_break = "next_round"


# Ends the match: works out the winner, the perfect bonus (won without
# losing a round and without taking damage), and the reward — claimed
# exactly once through the RewardCalculator guard — then emits the
# result for the result screen.
func _finish_match() -> void:
	phase = Phase.MATCH_END
	var did_player_win := player_round_wins > enemy_round_wins
	var perfect := did_player_win and enemy_round_wins == 0 and _player_damage_taken <= 0.0
	var reward := _rewards.claim_reward(did_player_win, perfect)
	var result := MatchResult.new()
	result.winner_id = "player" if did_player_win else "enemy"
	result.did_player_win = did_player_win
	result.perfect = perfect
	result.player_rounds_won = player_round_wins
	result.enemy_rounds_won = enemy_round_wins
	result.rounds_played = current_round
	result.base_reward = RewardCalculator.VICTORY_REWARD if did_player_win else RewardCalculator.DEFEAT_REWARD
	result.perfect_bonus = RewardCalculator.PERFECT_BONUS if perfect else 0
	result.total_reward = reward
	result.duration_seconds = _match_elapsed
	match_finished.emit(result)


# Timeout winner (brief §11): the fighter with more remaining health.
# An exact tie goes to the player — the brief names no tiebreak, so
# this choice is documented here rather than left to chance.
func _timeout_winner():
	var player_health: float = _player.get("current_health")
	var enemy_health: float = _enemy.get("current_health")
	if player_health >= enemy_health:
		return _player
	return _enemy


# Returns both fighters to their spawns, restores full health and
# stamina, and faces them toward each other.
func _reset_fighters() -> void:
	EnemyController.set_fighter_position(_player, player_spawn)
	EnemyController.set_fighter_position(_enemy, enemy_spawn)
	_player.call("reset_stats")
	_enemy.call("reset_stats")
	_player.call("face_direction", 1)
	_enemy.call("face_direction", -1)


# Applies the AI config to the enemy fighter's stats so the resource —
# not the fighter scene's defaults — is the single source of tuning.
# The scene default for stamina regen is 15/s; the config says 18/s,
# and this is where the config wins.
func _apply_config_to_fighter(fighter, config: EnemyAIConfig) -> void:
	if fighter == null:
		return
	fighter.set("max_health", config.max_health)
	fighter.set("max_stamina", config.max_stamina)
	fighter.set("move_speed", config.move_speed)
	fighter.set("jump_velocity", config.jump_velocity)
	fighter.set("stamina_regen", config.stamina_regen)
	fighter.call("reset_stats")


# A fighter was defeated: the other fighter wins the round. Ignored
# outside FIGHTING (a defeat that arrives during the round break is
# stale — the round already ended).
func _on_fighter_defeated(fighter) -> void:
	if phase != Phase.FIGHTING:
		return
	_end_round(_enemy if fighter == _player else _player)


# Damage taken by the player, tracked for the perfect-victory bonus.
func _on_fighter_damaged(fighter, damage: float) -> void:
	if fighter == _player:
		_player_damage_taken += damage


# A resolved hit: forwards it to the effects manager (Package 4) when
# one is wired, so every hit gets its hit-stop, shake, particles and
# sound. Effects never change combat state; this is presentation only.
func _on_attack_connected(_attacker, _defender, hit_data) -> void:
	if _effects_manager != null and _effects_manager.has_method("play_hit"):
		_effects_manager.play_hit(hit_data)


# Feeds Package 6's CombatHud (update_combat_state) when values changed
# or when forced (round start/end). The HUD renders a negative timer as
# the unlimited symbol; the duel always passes real seconds.
func _feed_hud(force: bool = false) -> void:
	if _hud == null or not _hud.has_method("update_combat_state"):
		return
	# The timer is cached as whole seconds: it changes every frame as a
	# float, which would defeat the change check and feed the HUD (and
	# its tweens) every frame. The HUD only displays whole seconds.
	var values := {
		"player_health": float(_player.get("current_health")),
		"player_max_health": float(_player.get("max_health")),
		"enemy_health": float(_enemy.get("current_health")),
		"enemy_max_health": float(_enemy.get("max_health")),
		"stamina": int(float(_player.get("current_stamina"))),
		"timer": int(ceil(maxf(round_timer, 0.0))),
		"round": current_round,
	}
	if not force and values == _hud_cache:
		return
	_hud_cache = values
	_hud.update_combat_state(
		values["player_health"], values["player_max_health"],
		values["enemy_health"], values["enemy_max_health"],
		values["stamina"], values["timer"], values["round"],
		_display_name(_player), _display_name(_enemy)
	)


# Display name for a fighter handle ("Kael", "Ryka", "Veil Guard").
# Unknown ids fall back to the raw character id.
func _display_name(fighter) -> String:
	var character_id: String = String(fighter.get("character_id"))
	match character_id:
		"kael":
			return "Kael"
		"ryka":
			return "Ryka"
		"veil_guard":
			return "Veil Guard"
	return character_id


# Resolves an exported NodePath against this node, or null when the
# path is empty or the node does not exist yet.
func _resolve(path: NodePath):
	if path == null or path.is_empty():
		return null
	return get_node_or_null(path)


# Disconnects the current combat adapter, if any. Guarded per signal so
# swapping adapters (or disconnecting a partial one) never errors.
func _disconnect_adapter() -> void:
	if _combat_adapter == null:
		return
	if _combat_adapter.has_signal("fighter_defeated") and _combat_adapter.fighter_defeated.is_connected(_on_fighter_defeated):
		_combat_adapter.fighter_defeated.disconnect(_on_fighter_defeated)
	if _combat_adapter.has_signal("fighter_damaged") and _combat_adapter.fighter_damaged.is_connected(_on_fighter_damaged):
		_combat_adapter.fighter_damaged.disconnect(_on_fighter_damaged)
	if _combat_adapter.has_signal("attack_connected") and _combat_adapter.attack_connected.is_connected(_on_attack_connected):
		_combat_adapter.attack_connected.disconnect(_on_attack_connected)
