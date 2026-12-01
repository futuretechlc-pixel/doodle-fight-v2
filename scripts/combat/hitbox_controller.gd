# HitboxController — the fighter's attack hitboxes (Area2D) and the
# distance fallback. The fighter scene already owns the nodes
# (Combat/LightHitbox and Combat/HeavyHitbox, FIGHTER_CONTRACT.md §7):
# this class only configures them per weapon, enables them during the
# active phase, and reports overlaps. It never resolves damage itself —
# every overlap funnels into the CombatManager's resolve callback, which
# owns duplicate prevention and the damage formula.
# One rule decides every hit: the defender must be in front of the
# attacker and the centre-to-centre distance must be within the weapon
# reach (the same rule Package 5's mock used). The Area2D overlap is
# only the TRIGGER that re-checks the rule — a defender walking into
# the arc mid-swing is caught by area_entered and by the per-frame
# poll, but the hit still only lands when the distance rule holds.
# That keeps the two detection paths identical: a hitbox sized to the
# reach would otherwise let a defender's 64 px-wide hurtbox be hit
# from reach + 32 px away. Test doubles without Combat nodes resolve
# by the distance check alone.
class_name HitboxController
extends RefCounted

# The hitbox shape spans from just behind the body centre to the weapon
# reach (light) or reach + 20 (heavy, the bigger swing). These offsets
# reproduce the base scene's defaults for the Vesper Blade exactly.
const SHAPE_BACK_OFFSET := 5.0
const HEAVY_EXTRA_REACH := 20.0
# A defender counts as "in front" when it is at least this far ahead of
# the attacker on the facing axis (point-blank tolerance).
const FRONT_TOLERANCE := 10.0

# Callback invoked for a possible hit: (attacker, defender, attack_id).
# The CombatManager owns the callback; it applies duplicate prevention
# and resolves the hit.
var _resolve: Callable
# Fighter instance id -> active hitbox record: {"attack_id", "defender",
# "hitbox" (Area2D or null), "shape" (CollisionShape2D or null),
# "weapon" (WeaponData)}.
var _active: Dictionary = {}
# Fighter instance id -> the bound area_entered callable (stored so the
# connection is made exactly once per fighter).
var _area_callbacks: Dictionary = {}


# Takes the resolve callback (CombatManager._try_hit). The controller
# never calls it for a defender that is already recorded for the attack
# — the manager's duplicate prevention handles that.
func _init(resolve_callback: Callable) -> void:
	_resolve = resolve_callback


# Enables the hitbox for one attack: configures the shape for the weapon
# reach and facing, turns monitoring on, and immediately tries the
# distance check (the physics server needs a frame before overlaps
# register, and a defender already standing in range must be hit now,
# not a frame late). Returns false when the fighter has no attack to
# enable for (defensive no-op, never an error).
func enable_hitbox(fighter, attack_id: StringName, defender, weapon: WeaponData) -> bool:
	if fighter == null or defender == null or weapon == null:
		return false
	var key = _fighter_key(fighter)
	var heavy := DamageCalculator.is_heavy_attack(attack_id)
	var nodes := _hitbox_nodes(fighter, heavy)
	_configure_shape(fighter, nodes, weapon, heavy)
	if nodes.has("area"):
		var area: Area2D = nodes["area"]
		if not _area_callbacks.has(key):
			var callback := _on_area_entered.bind(fighter)
			_area_callbacks[key] = callback
			area.area_entered.connect(callback)
		(nodes["shape"] as CollisionShape2D).set_deferred("disabled", false)
		area.set_deferred("monitoring", true)
	_active[key] = {"fighter": fighter, "attack_id": attack_id, "defender": defender, "hitbox": nodes.get("area"), "shape": nodes.get("shape"), "weapon": weapon}
	# Immediate attempt: a defender already inside the arc is hit on the
	# enable frame, not after the next physics step.
	_try_distance_hit(fighter, defender, attack_id, weapon)
	return true


# Disables the hitbox immediately (hitbox_disable event, attack end, or
# the safety net in the manager's _process). The shape and monitoring
# are both switched off so no overlap can fire after this.
func disable_hitbox(fighter) -> void:
	var key = _fighter_key(fighter)
	if not _active.has(key):
		return
	var record: Dictionary = _active[key]
	if record.get("shape") is CollisionShape2D:
		(record["shape"] as CollisionShape2D).set_deferred("disabled", true)
	if record.get("hitbox") is Area2D:
		(record["hitbox"] as Area2D).set_deferred("monitoring", false)
	_active.erase(key)


# True while this fighter has an active hitbox.
func is_active(fighter) -> bool:
	return _active.has(_fighter_key(fighter))


# Polls every active hitbox for overlaps (backstop for area_entered,
# which can miss a defender that was already overlapping when the
# hitbox was enabled) and re-applies the facing offset in case the
# fighter turned mid-swing. Called from the manager's _physics_process.
func tick() -> void:
	for key in _active.keys():
		var record: Dictionary = _active[key]
		var fighter = record.get("fighter")
		if fighter == null or (fighter is Object and not is_instance_valid(fighter)):
			continue
		var area: Area2D = record.get("hitbox")
		if area == null or not is_instance_valid(area):
			continue
		var defender = record.get("defender")
		var hurtbox := _hurtbox_of(defender)
		if hurtbox != null and area.get_overlapping_areas().has(hurtbox):
			# Overlap is the trigger; the distance rule still decides.
			_try_distance_hit(fighter, defender, StringName(String(record.get("attack_id", &""))), record.get("weapon"))
		# Re-apply the facing offset in case the fighter turned mid-swing.
		if record.get("shape") is CollisionShape2D and record.get("weapon") is WeaponData:
			_configure_shape(fighter, {"shape": record["shape"]}, record["weapon"],
				DamageCalculator.is_heavy_attack(StringName(String(record.get("attack_id", &"")))))


# An area entered the hitbox: when it is the opponent's hurtbox, run
# the distance rule (overlap is the trigger, not the decision — see the
# header comment). The resolve callback decides whether it lands
# (duplicate prevention lives there, not here).
func _on_area_entered(area: Area2D, fighter) -> void:
	var key = _fighter_key(fighter)
	if not _active.has(key):
		return
	var record: Dictionary = _active[key]
	var defender = record.get("defender")
	if defender == null:
		return
	if _hurtbox_of(defender) == area:
		_try_distance_hit(fighter, defender, StringName(String(record.get("attack_id", &""))), record.get("weapon"))


# Configures the hitbox shape for the weapon reach and the fighter's
# facing: the shape spans from just behind the body centre forward to
# the reach (light) or reach + 20 (heavy). When the fighter has no
# Combat nodes (test double), there is nothing to configure.
func _configure_shape(fighter, nodes: Dictionary, weapon: WeaponData, heavy: bool) -> void:
	if not nodes.has("shape"):
		return
	var shape: CollisionShape2D = nodes["shape"]
	var rect: RectangleShape2D = shape.shape as RectangleShape2D
	if rect == null:
		return
	var reach := weapon.reach + (HEAVY_EXTRA_REACH if heavy else 0.0)
	var width := reach + SHAPE_BACK_OFFSET
	var centre_x := (reach - SHAPE_BACK_OFFSET) * 0.5
	var facing := int(_stat(fighter, "facing_direction", 1))
	rect.size = Vector2(width, rect.size.y)
	shape.position = Vector2(facing * centre_x, shape.position.y)


# The hitbox Area2D + shape for a fighter, or {} when the fighter has no
# Combat nodes (test double). The Area2D layer/mask already encode
# player-vs-enemy in the scene (contract §7); nothing here changes them.
func _hitbox_nodes(fighter, heavy: bool) -> Dictionary:
	var body = _fighter_body(fighter)
	if body == null:
		return {}
	var area: Area2D = body.get_node_or_null("Combat/HeavyHitbox" if heavy else "Combat/LightHitbox") as Area2D
	if area == null:
		return {}
	var shape := area.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape == null:
		return {}
	return {"area": area, "shape": shape}


# The hurtbox Area2D of a fighter, or null when it has none.
func _hurtbox_of(fighter) -> Area2D:
	var body = _fighter_body(fighter)
	if body == null:
		return null
	return body.get_node_or_null("Combat/Hurtbox") as Area2D


# The physics body of a fighter handle: the FighterController's parent
# (FighterRoot) for real fighters; the handle itself for Node2D doubles.
func _fighter_body(fighter):
	if fighter == null:
		return null
	if fighter is Node2D:
		return fighter
	if fighter is Node:
		var parent = fighter.get_parent()
		if parent is Node2D:
			return parent
	return null


# World position of a fighter handle (body position for real fighters).
func _global_position(fighter) -> Vector2:
	var body = _fighter_body(fighter)
	if body is Node2D:
		return (body as Node2D).global_position
	return Vector2.ZERO


# Distance rule: when the defender is in front of the attacker and
# inside the weapon reach, report the possible hit. Used at enable time
# (before overlaps register), on every overlap trigger, and as the only
# check for fighters without Area2D hitboxes. The weapon argument may
# be null only when the record lost it — then the resolve callback is
# called directly (the manager still applies duplicate prevention).
func _try_distance_hit(fighter, defender, attack_id: StringName, weapon) -> void:
	if weapon == null:
		_resolve.call(fighter, defender, attack_id)
		return
	var reach := (weapon as WeaponData).reach
	var from := _global_position(fighter)
	var to := _global_position(defender)
	var facing := int(_stat(fighter, "facing_direction", 1))
	var delta_x := to.x - from.x
	if facing == 1 and delta_x < -FRONT_TOLERANCE:
		return
	if facing == -1 and delta_x > FRONT_TOLERANCE:
		return
	if from.distance_to(to) <= reach:
		_resolve.call(fighter, defender, attack_id)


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
