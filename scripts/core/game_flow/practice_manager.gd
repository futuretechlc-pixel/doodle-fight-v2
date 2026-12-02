# Practice manager — the training mode (brief §11): no timer, the
# enemy can be passive or active, the player can reset the encounter,
# health regenerates, every weapon can be tested, and no Veil Shards
# are ever awarded.
# Like DuelManager, this owns the enemy AI and takes the combat adapter
# as an injected dependency (any Node exposing the contract §3.1
# signals). The effects manager and HUD are optional duck-typed hooks.
# Stepping: advance(delta) is the single step entry, called every frame
# from _process; tests drive advance() directly with fixed timesteps.
class_name PracticeManager
extends Node

# Emitted when the encounter is reset (manually or after a defeat).
signal encounter_reset
# Emitted when the enemy is switched between passive and active.
signal enemy_mode_changed(active: bool)
# Emitted when the weapon under test changes (the integrator wires this
# to Package 3's weapon equip; this manager only records the choice).
signal test_weapon_changed(weapon_id: String)

# Health regenerated per second once the regen delay has passed with no
# damage taken. The brief only says health "can regenerate"; 50/s
# restores a fighter in about 20 seconds without hiding damage.
const HEALTH_REGEN_PER_SECOND := 50.0
# Damage pauses regeneration for this long.
const REGEN_DELAY := 1.0
# After a defeat the encounter resets itself after this delay, so the
# player is never stuck looking at a dead fighter in practice.
const DEFEAT_RESET_DELAY := 1.5

# Node paths, wired in the mode scene (same convention as DuelManager).
@export var player_fighter_path: NodePath = NodePath("")
@export var enemy_fighter_path: NodePath = NodePath("")
@export var combat_adapter_path: NodePath = NodePath("")
@export var effects_manager_path: NodePath = NodePath("")
@export var hud_path: NodePath = NodePath("")
# Round spawns. The y is the arena floor (BrokenSanctumArena.GROUND_Y
# is 560; a fighter's origin is its feet, so y 560 puts both fighters'
# feet on the floor from the first frame — was 500, 60 px above the
# floor, so both fighters fell for ~0.3 s at the start of every round).
@export var player_spawn: Vector2 = Vector2(390, 560)
@export var enemy_spawn: Vector2 = Vector2(890, 560)
# Enemy tuning (an EnemyAIConfig). Null falls back to a default config
# built in setup(): EnemyAIConfig.new() carries the documented default
# tuning in its @export defaults, so no .tres preset is needed. (No
# .tres preset exists, per the 2026-12-01 15:45 EET standing rule:
# resources/ai/ is not an approved Package 5 path.)
@export var ai_config: EnemyAIConfig = null

# Practice state, exposed for tests and the UI layer.
var enemy_active: bool = true
var current_test_weapon: String = "vesper_blade"

var _player = null
var _enemy = null
var _combat_adapter = null
var _effects_manager = null
var _hud = null
var _ai: EnemyController = null
var _time_since_damage: float = 999.0
var _defeat_reset_timer: float = -1.0
var _hud_cache: Dictionary = {}
var _practice_mode_set: bool = false


# Auto-wires from the exported paths when the scene loads (see
# DuelManager._ready for the same pattern).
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


# Single step entry. Regenerates health, drives the enemy AI, resets
# the encounter after a defeat, and feeds the HUD with an unlimited
# timer. Tests call this directly with fixed timesteps.
func advance(delta: float) -> void:
	_time_since_damage += delta
	if _defeat_reset_timer > 0.0:
		_defeat_reset_timer -= delta
		if _defeat_reset_timer <= 0.0:
			reset_encounter()
	if _ai != null:
		_ai.advance(delta)
	_regenerate_health(delta)
	_feed_hud()


# Wires practice to its fighters and adapter (same contract as
# DuelManager.setup). The enemy starts active.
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
	_ai.set_active(enemy_active)
	_ai.start()


# (Re)connects the combat adapter. Called by setup() and by the
# integrator when the adapter appears after practice was built. Passing
# null is a no-op (it never disconnects a working adapter), and the
# adapter is forwarded to the enemy AI so its hit reactions and defeat
# handling follow the same adapter.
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


# The enemy AI controller, for tests and for the integrator.
func get_ai_controller() -> EnemyController:
	return _ai


# Practice never pays: the brief §12 reward table lists practice as 0.
func get_reward() -> int:
	return RewardCalculator.PRACTICE_REWARD


# Switches the enemy between passive (stands still, never decides) and
# active (fights normally). Both modes keep health regeneration on.
func set_enemy_active(active: bool) -> void:
	enemy_active = active
	if _ai != null:
		_ai.set_active(active)
	enemy_mode_changed.emit(active)


# Restores both fighters to their spawns at full health and stamina,
# facing each other. The player triggers this (brief §11: "player can
# reset the encounter"); it also runs automatically after a defeat.
func reset_encounter() -> void:
	_defeat_reset_timer = -1.0
	_time_since_damage = 999.0
	EnemyController.set_fighter_position(_player, player_spawn)
	EnemyController.set_fighter_position(_enemy, enemy_spawn)
	_player.call("reset_stats")
	_enemy.call("reset_stats")
	_player.call("face_direction", 1)
	_enemy.call("face_direction", -1)
	if _ai != null:
		_ai.start()
	encounter_reset.emit()


# Selects the weapon under test. This manager only records the choice
# and notifies the integrator; equipping is Package 3's job, and the
# AI reads its own weapon from its config, not from this field.
func set_test_weapon(weapon_id: String) -> void:
	if weapon_id != "vesper_blade" and weapon_id != "twin_fangs" and weapon_id != "iron_reaver":
		push_warning("PracticeManager: unknown weapon_id '%s'" % weapon_id)
		return
	current_test_weapon = weapon_id
	test_weapon_changed.emit(weapon_id)


# Regenerates both fighters' health once no damage has been taken for
# REGEN_DELAY seconds. Stamina already regenerates in the fighter
# itself, so this only touches health.
func _regenerate_health(delta: float) -> void:
	if _time_since_damage < REGEN_DELAY:
		return
	_heal(_player, HEALTH_REGEN_PER_SECOND * delta)
	_heal(_enemy, HEALTH_REGEN_PER_SECOND * delta)


# Heals one fighter by an amount, clamped at its maximum health.
func _heal(fighter, amount: float) -> void:
	if fighter == null:
		return
	var health: float = fighter.get("current_health")
	var maximum: float = fighter.get("max_health")
	fighter.set("current_health", minf(maximum, health + amount))


# Applies the AI config to the enemy fighter (same as DuelManager).
func _apply_config_to_fighter(fighter, config: EnemyAIConfig) -> void:
	if fighter == null:
		return
	fighter.set("max_health", config.max_health)
	fighter.set("max_stamina", config.max_stamina)
	fighter.set("move_speed", config.move_speed)
	fighter.set("jump_velocity", config.jump_velocity)
	fighter.set("stamina_regen", config.stamina_regen)
	fighter.call("reset_stats")


# Any damage restarts the regeneration delay.
func _on_fighter_damaged(_fighter, _damage: float) -> void:
	_time_since_damage = 0.0


# A defeat in practice schedules an automatic encounter reset; the
# player can also reset manually before the delay runs out.
func _on_fighter_defeated(_fighter) -> void:
	if _defeat_reset_timer < 0.0:
		_defeat_reset_timer = DEFEAT_RESET_DELAY


# A resolved hit: forwards it to the effects manager when one is wired
# (presentation only, same as DuelManager). The defender handle is passed
# along for the same reason as in DuelManager: HitData.defender is null for
# the real fighter handle (the FighterController is a plain Node).
func _on_attack_connected(_attacker, _defender, hit_data) -> void:
	if _effects_manager != null and _effects_manager.has_method("play_hit"):
		_effects_manager.play_hit(hit_data, _defender)


# Feeds Package 6's CombatHud with an unlimited timer (-1 renders as
# the infinity symbol) and round 1, and tells it once that this is
# practice mode. Values are cached like in DuelManager so the HUD is
# only updated when something actually changed.
func _feed_hud() -> void:
	if _hud == null or not _hud.has_method("update_combat_state"):
		return
	if not _practice_mode_set and _hud.has_method("set_practice_mode"):
		_hud.set_practice_mode(true)
		_practice_mode_set = true
	var values := {
		"player_health": float(_player.get("current_health")),
		"player_max_health": float(_player.get("max_health")),
		"enemy_health": float(_enemy.get("current_health")),
		"enemy_max_health": float(_enemy.get("max_health")),
		"stamina": int(float(_player.get("current_stamina"))),
		"round": 1,
	}
	if values == _hud_cache:
		return
	_hud_cache = values
	_hud.update_combat_state(
		values["player_health"], values["player_max_health"],
		values["enemy_health"], values["enemy_max_health"],
		values["stamina"], -1.0, values["round"],
		_display_name(_player), _display_name(_enemy)
	)


# Display name for a fighter handle (same table as DuelManager).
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


# Resolves an exported NodePath against this node, or null.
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
