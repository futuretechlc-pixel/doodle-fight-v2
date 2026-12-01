# TEST DOUBLE — MockCombatManager.
# Stands in for Package 3's combat manager: it resolves hits using ONLY
# the contract damage formula (COMBAT-CONTRACT.md §0: Final = Base x
# Weapon Multiplier x Attack Multiplier x Critical Multiplier x Defense
# Multiplier, rounded to the nearest integer; blocked damage x0.25) and
# emits the contract §3.1 signals. It owns no AI and no game flow.
# How it works: register each fighter; when a fighter's hitbox_enable
# fires, the manager checks whether the other fighter is in weapon
# reach and resolves the hit. resolve_hit() is also public so tests can
# force a hit without running an attack timeline.
# Every signal is emitted twice: once on this node (where the DuelManager,
# PracticeManager and EnemyController connect) and once on the internal
# MockEventBus (where Package 4's EffectsManager.connect_event_bus
# would connect). When Package 3 publishes the real combat manager,
# this file is deleted and the managers connect to the real one instead
# — no Package 5 production file imports anything from tests/.
# This mock is NOT a combat implementation: it has no combos, no stamina
# costs, no hit-stop and no real hitbox shapes, and its parry/block
# checks read the mock fighter's flags directly.
class_name MockCombatManager
extends Node

# Contract §3.1 signals, exact names and arguments.
signal attack_started(attacker, attack_id)
signal attack_connected(attacker, defender, hit_data)
signal fighter_damaged(fighter, damage)
signal fighter_blocked(fighter)
signal fighter_parried(fighter)
signal fighter_defeated(fighter)
signal round_finished(winner)

# Damage formula constants (COMBAT-CONTRACT.md §0 and §1).
const WEAPON_MULTIPLIERS := {"vesper_blade": 1.0, "twin_fangs": 0.65, "iron_reaver": 1.55}
const HEAVY_MULTIPLIER := 1.8
const CRITICAL_MULTIPLIER := 1.5
const BLOCKED_MULTIPLIER := 0.25
# Weapon reaches in px (contract §1). Only the Vesper Blade reach is
# published there (105); the other two are the mock's own estimates,
# clearly marked as such, and only affect whether a mock hit lands.
const WEAPON_REACH := {"vesper_blade": 105.0, "twin_fangs": 80.0, "iron_reaver": 130.0}

# The event bus this manager forwards its signals to (Package 4's
# connect_event_bus path). Created in _init so it exists even when the
# manager is never added to the scene tree.
var event_bus: MockEventBus = null
# Test control for critical hits: when true, the next resolved hit is
# critical; critical_chance is the per-hit roll (default 0, so tests
# are deterministic unless they opt in).
var force_critical_next: bool = false
var critical_chance: float = 0.0

var _fighters: Array = []


# Creates the forwarding event bus up front.
func _init() -> void:
	event_bus = MockEventBus.new()
	add_child(event_bus)


# Registers a fighter handle for hit resolution and connects to its
# attack signals. The handle is the node exposing the FighterController
# API (the real controller, or the mock itself).
func register_fighter(fighter) -> void:
	if _fighters.has(fighter):
		return
	_fighters.append(fighter)
	fighter.hitbox_enable.connect(_on_hitbox_enable.bind(fighter))
	fighter.attack_started.connect(_on_fighter_attack_started.bind(fighter))


# The other registered fighter, or null when there is only one.
func get_opponent(fighter):
	for other in _fighters:
		if other != fighter:
			return other
	return null


# Resolves one hit from attacker to defender for the given attack
# animation, using only the contract formula. Called automatically when
# a registered fighter's hitbox enables, and directly by tests that
# want to force a hit. Emits attack_connected plus fighter_damaged /
# fighter_blocked / fighter_parried / fighter_defeated as appropriate.
func resolve_hit(attacker, defender, attack_id: StringName) -> void:
	if attacker == null or defender == null:
		return
	if defender.has_method("is_defeated") and bool(defender.call("is_defeated")):
		return
	var heavy := String(attack_id).ends_with("_heavy")
	var weapon_id: String = String(_stat(attacker, "weapon_id", "vesper_blade"))
	var base_damage: float = float(_stat(attacker, "heavy_damage" if heavy else "light_damage", 170.0 if heavy else 90.0))
	var weapon_multiplier: float = float(WEAPON_MULTIPLIERS.get(weapon_id, 1.0))
	var attack_multiplier: float = HEAVY_MULTIPLIER if heavy else 1.0
	var critical := force_critical_next or randf() < critical_chance
	force_critical_next = false
	var critical_multiplier := CRITICAL_MULTIPLIER if critical else 1.0
	var hit_type: StringName = &"critical" if critical else (&"heavy" if heavy else &"light")
	var hit_data := MockHitData.new()
	hit_data.attacker = attacker if attacker is Node2D else null
	hit_data.defender = defender if defender is Node2D else null
	hit_data.attack_id = attack_id
	hit_data.weapon_id = StringName(weapon_id)
	hit_data.base_damage = base_damage
	hit_data.is_critical = critical
	hit_data.hit_position = EnemyController.fighter_global_position(defender) + Vector2(0, -110)
	hit_data.hit_direction = Vector2(1, 0) if EnemyController.fighter_global_position(defender).x >= EnemyController.fighter_global_position(attacker).x else Vector2(-1, 0)
	# Parry first: a defender inside its 0.12 s parry window negates the
	# hit entirely (contract §0: damage negated, attacker staggered).
	# _stat() is used (not a direct .get) because real FighterControllers
	# have no parry_window_remaining property — float(null) errors.
	if float(_stat(defender, "parry_window_remaining", 0.0)) > 0.0:
		hit_data.hit_type = &"parry"
		hit_data.damage_multiplier = 0.0
		hit_data.final_damage = 0.0
		_emit_attack_connected(attacker, defender, hit_data)
		_emit_fighter_parried(defender)
		return
	# Block second: the defender takes 25% chip damage (contract §0).
	var blocked := bool(_stat(defender, "blocking", false))
	var defense_multiplier := BLOCKED_MULTIPLIER if blocked else 1.0
	hit_data.damage_multiplier = weapon_multiplier * attack_multiplier * critical_multiplier * defense_multiplier
	hit_data.final_damage = roundf(base_damage * hit_data.damage_multiplier)
	if blocked:
		hit_data.hit_type = &"block"
	_emit_attack_connected(attacker, defender, hit_data)
	if blocked:
		_emit_fighter_blocked(defender)
	var final_damage: float = hit_data.final_damage
	var health: float = float(_stat(defender, "current_health", 0.0))
	defender.set("current_health", maxf(0.0, health - final_damage))
	_emit_fighter_damaged(defender, final_damage)
	if health - final_damage <= 0.0:
		_emit_fighter_defeated(defender)
		if defender.has_method("play_death"):
			defender.call("play_death")


# A registered fighter's hitbox enabled: if the opponent is within
# weapon reach, the hit lands; otherwise it whiffs silently. This is
# the mock's stand-in for Package 3's hitbox/hurtbox overlap check.
func _on_hitbox_enable(attacker) -> void:
	var defender = get_opponent(attacker)
	if defender == null:
		return
	var attack_id: StringName = _stat(attacker, "current_attack", &"")
	if attack_id == &"":
		return
	var weapon_id: String = String(_stat(attacker, "weapon_id", "vesper_blade"))
	var reach: float = float(WEAPON_REACH.get(weapon_id, 105.0))
	var distance := EnemyController.fighter_global_position(attacker).distance_to(EnemyController.fighter_global_position(defender))
	if distance > reach:
		return
	resolve_hit(attacker, defender, attack_id)


# Re-emits a fighter's attack_started on this node and the event bus.
func _on_fighter_attack_started(attack_id: StringName, fighter) -> void:
	_emit_attack_started(fighter, attack_id)


# Reads a stat from a fighter handle, falling back to the default when
# the handle has no such property (real FighterControllers have no
# damage or weapon fields — those belong to Package 3).
func _stat(fighter, stat_name: String, default_value):
	var value = fighter.get(stat_name)
	if value != null:
		return value
	return default_value


# --- Signal forwarding: every emit goes to this node and the bus. ---

func _emit_attack_started(attacker, attack_id: StringName) -> void:
	attack_started.emit(attacker, attack_id)
	event_bus.attack_started.emit(attacker, attack_id)


func _emit_attack_connected(attacker, defender, hit_data) -> void:
	attack_connected.emit(attacker, defender, hit_data)
	event_bus.attack_connected.emit(attacker, defender, hit_data)


func _emit_fighter_damaged(fighter, damage: float) -> void:
	fighter_damaged.emit(fighter, damage)
	event_bus.fighter_damaged.emit(fighter, damage)


func _emit_fighter_blocked(fighter) -> void:
	fighter_blocked.emit(fighter)
	event_bus.fighter_blocked.emit(fighter)


func _emit_fighter_parried(fighter) -> void:
	fighter_parried.emit(fighter)
	event_bus.fighter_parried.emit(fighter)


func _emit_fighter_defeated(fighter) -> void:
	fighter_defeated.emit(fighter)
	event_bus.fighter_defeated.emit(fighter)
