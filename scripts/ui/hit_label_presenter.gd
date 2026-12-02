# HitLabelPresenter — wires the HitLabel component into real combat.
#
# WHY a separate presenter instead of code inside CombatManager: combat
# resolution is pure game logic (Package 3) and must stay untouched by
# presentation; labels are presentational (like Package 4's effects),
# so they subscribe to the combat manager's public signals exactly the
# way the effects manager does. This keeps the wiring to one file plus
# one probe method on the manager, and a future merge of another
# branch that touches combat or effects never conflicts with it.
#
# The presenter owns no gameplay state: it only reads hit data, tracks
# per-round damage for the PERFECT!/GREAT! round-end labels, and spawns
# labels. A label frees itself when its animation finishes.
#
# Usage (the integrator, or a duel harness, adds the presenter next to
# the combat manager and calls setup once):
#   var presenter := HitLabelPresenter.new()
#   duel_root.add_child(presenter)
#   presenter.setup(combat_manager, duel_root, duel_manager)
# The label parent defaults to the presenter's own parent (the duel
# root), so labels live in world space above the fighters and track
# them under the arena camera. Round-end labels need the duel manager;
# without it only the per-hit labels fire (FIRST STRIKE still works:
# it resets on setup and on every round_started it sees).
class_name HitLabelPresenter
extends Node

# The label component itself (scripts/ui/hit_label.gd). It declares no
# class_name, so the presenter reaches its static spawn() through this
# preload instead of a global identifier.
const HitLabelScript: GDScript = preload("res://scripts/ui/hit_label.gd")

# Remaining-health fraction a round winner needs for GREAT! (a clean
# win with some damage taken). PERFECT! is stricter: zero damage taken
# in the round, any health. Both thresholds are our own tuning: the
# GDD names the words ("Perfect Victory") but no numbers.
const GREAT_HEALTH_FRACTION := 0.5
# Pixels above the defender's head joint the per-hit label is centred
# on. The label is 120 px tall, so this clears the head art, the
# impact particles below it, AND the Veil Guard's in-game "TEMP DUMMY"
# tag (a Label at -258..-222 above the fighter's feet): the head joint
# sits ~197 px above the feet, so 130 puts the label's bottom edge at
# -267, 9 px clear of the tag. Without the clearance the two texts
# printed on top of each other (seen in the first capture).
const LABEL_ABOVE_HEAD := 130.0
# World position of the FIRST STRIKE label: arena centre-top, away
# from the per-hit label above the defender's head, so the two never
# overlap when the first hit of the round is also a big moment.
const FIRST_STRIKE_AT := Vector2(640, 180)

# The combat manager whose hit events drive the labels.
var _combat = null
# Node the labels are spawned under (the duel root: world space).
var _label_parent: Node = null
# The duel manager, when one is wired (round signals only).
var _duel = null
# True once the first landed hit of the current round has been seen.
var _first_strike_done: bool = false
# Fighter instance id -> damage taken this round (for PERFECT!).
var _damage_this_round: Dictionary = {}


## Wires the presenter to a combat manager. [param label_parent] is the
## node labels are spawned under (default: this node's parent, i.e.
## the duel root when the presenter is added there). [param duel_manager]
## is optional: with it, round boundaries reset FIRST STRIKE and the
## round-end PERFECT!/GREAT! labels fire; without it only per-hit
## labels appear. Safe to call once; a second call re-wires cleanly.
func setup(combat_manager, label_parent: Node = null, duel_manager = null) -> void:
	_disconnect_all()
	_combat = combat_manager
	_duel = duel_manager
	if label_parent != null:
		_label_parent = label_parent
	elif get_parent() != null:
		_label_parent = get_parent()
	_first_strike_done = false
	_damage_this_round.clear()
	if _combat != null:
		if _combat.has_signal("attack_connected"):
			_combat.attack_connected.connect(_on_attack_connected)
		if _combat.has_signal("fighter_damaged"):
			_combat.fighter_damaged.connect(_on_fighter_damaged)
	if _duel != null:
		if _duel.has_signal("round_started"):
			_duel.round_started.connect(_on_round_started)
		if _duel.has_signal("round_finished"):
			_duel.round_finished.connect(_on_round_finished)


## Disconnects every signal setup() connected, so re-setup and
## queue_free never leave a dangling connection behind.
func _disconnect_all() -> void:
	if _combat != null:
		if _combat.has_signal("attack_connected") and _combat.attack_connected.is_connected(_on_attack_connected):
			_combat.attack_connected.disconnect(_on_attack_connected)
		if _combat.has_signal("fighter_damaged") and _combat.fighter_damaged.is_connected(_on_fighter_damaged):
			_combat.fighter_damaged.disconnect(_on_fighter_damaged)
	if _duel != null:
		if _duel.has_signal("round_started") and _duel.round_started.is_connected(_on_round_started):
			_duel.round_started.disconnect(_on_round_started)
		if _duel.has_signal("round_finished") and _duel.round_finished.is_connected(_on_round_finished):
			_duel.round_finished.disconnect(_on_round_finished)
	_combat = null
	_duel = null


## One resolved hit: decides which label (if any) the moment deserves
## and spawns it. A parried hit shows PARRY! and nothing else (the hit
## was negated, so there is no quality to celebrate). A blocked hit
## shows nothing (chip damage is not a big moment). Otherwise the
## first landed hit of the round earns FIRST STRIKE at the arena
## centre-top, plus at most one quality label above the defender's
## head, by priority: CRITICAL! > HEAD HIT! > COMBO xN. One quality
## label per hit keeps the screen readable when a hit is both a
## critical and a chain hit.
func _on_attack_connected(attacker, defender, hit_data) -> void:
	if hit_data == null:
		return
	var hit_type := StringName(String(hit_data.get("hit_type")))
	if hit_type == &"parry":
		_spawn("parry", _anchor_above_head(defender, hit_data))
		return
	if hit_type == &"block":
		return
	if not _first_strike_done:
		_first_strike_done = true
		_spawn("first_strike", FIRST_STRIKE_AT)
	var anchor := _anchor_above_head(defender, hit_data)
	if bool(hit_data.get("is_critical")):
		_spawn("critical", anchor)
	elif _is_head_hit(attacker, defender, hit_data):
		_spawn("head", anchor)
	else:
		var combo_count := _combo_count_for(attacker)
		if combo_count >= 2:
			_spawn("combo", anchor, "COMBO x%d" % combo_count)


## Damage taken by a fighter this round, tracked for the PERFECT!
## round-end label (a winner who took no damage at all). Only the
## total matters, so a plain per-fighter sum is enough.
func _on_fighter_damaged(fighter, damage: float) -> void:
	var key = _fighter_key(fighter)
	_damage_this_round[key] = float(_damage_this_round.get(key, 0.0)) + damage


## A new round starts: the first-hit flag and the damage record reset,
## so FIRST STRIKE and PERFECT! are per-round, not per-match.
func _on_round_started(_round_number: int) -> void:
	_first_strike_done = false
	_damage_this_round.clear()


## A round ends: the winner earns PERFECT! for a round with zero
## damage taken, else GREAT! when they still hold at least half their
## health (a clean win). A scrappy win earns no round-end label.
## The label goes above the winner's head, where the fight just ended.
func _on_round_finished(winner) -> void:
	if winner == null:
		return
	var taken := float(_damage_this_round.get(_fighter_key(winner), 0.0))
	var anchor := _anchor_above_head(winner, null)
	if taken <= 0.0:
		_spawn("perfect", anchor)
		return
	var max_health := float(_stat(winner, "max_health", 0.0))
	var health := float(_stat(winner, "current_health", 0.0))
	if max_health > 0.0 and health / max_health >= GREAT_HEALTH_FRACTION:
		_spawn("great", anchor)


## Hits landed in the attacker's current chain, counting the hit that
## just connected. The combat manager emits attack_connected BEFORE
## it records the hit in the combo chain, so the chain step read here
## is the step BEFORE this hit: step 0 means this is the chain's
## first hit (no COMBO label), step 1 means the second hit
## ("COMBO x2"), and so on. Falls back to 0 when the manager has no
## combo probe (test doubles), so no label fires rather than a wrong one.
func _combo_count_for(attacker) -> int:
	if _combat == null or not _combat.has_method("get_combo_step"):
		return 0
	return int(_combat.get_combo_step(attacker)) + 1


## True when this hit struck the defender's head. The check is
## geometric and uses the real nodes, not the attack name: the
## attacker's active hitbox rectangle (Light or Heavy, from the
## fighter scene, already configured for reach and facing) must
## overlap the defender's head rectangle (the head bone's sprite,
## i.e. the head as actually drawn). Only heavy attacks can reach it:
## a heavy swing is overhead — its hitbox spans -220..-60 above the
## feet, covering the head (measured 186-225 px above the feet in a
## real duel) — while a light slash is chest-height (top at -150,
## 36 px below the chin), so a light hit never counts as a head hit
## even when the defender leans into it. The overlap is pose-aware:
## a jumping defender's head leaves the zone, a grounded defender's
## head sits below it. A defender without a head bone (test double)
## never scores a head hit.
func _is_head_hit(attacker, defender, hit_data) -> bool:
	if defender == null or attacker == null:
		return false
	if not DamageCalculator.is_heavy_attack(StringName(String(hit_data.get("attack_id")))):
		return false
	var head_rect := _head_rect(defender)
	if head_rect.size == Vector2.ZERO:
		return false
	var hitbox_rect := _hitbox_rect(attacker, StringName(String(hit_data.get("attack_id"))))
	if hitbox_rect.size == Vector2.ZERO:
		return false
	return hitbox_rect.intersects(head_rect)


## The defender's head rectangle in world space: the head bone's
## Sprite2D bounds (texture size times sprite scale, centred on the
## sprite's global position). The sprite is the head as drawn, so
## this is the head hurtbox the art actually shows. Empty when the
## defender has no head bone or no head sprite.
func _head_rect(defender) -> Rect2:
	if not defender.has_method("get_bone"):
		return Rect2()
	var head = defender.get_bone("head")
	if head == null or not (head is Node2D):
		return Rect2()
	for child in (head as Node2D).get_children():
		if child is Sprite2D:
			var sprite := child as Sprite2D
			if sprite.texture == null or not sprite.visible:
				continue
			var size := Vector2(sprite.texture.get_width(), sprite.texture.get_height()) * sprite.scale
			return Rect2(sprite.global_position - size * 0.5, size)
	return Rect2()


## The attacker's active hitbox rectangle in world space: the Light
## or Heavy hitbox Area2D under the fighter body's Combat node, with
## the shape already configured for this weapon's reach and the
## fighter's facing (HitboxController._configure_shape does that at
## enable time). The shape position is relative to the body (the
## Area2D sits at the body origin), so body position plus shape
## position is the rect centre. Empty when the fighter has no Combat
## nodes (test double).
func _hitbox_rect(attacker, attack_id: StringName) -> Rect2:
	var body = _fighter_body(attacker)
	if body == null:
		return Rect2()
	var heavy := DamageCalculator.is_heavy_attack(attack_id)
	var area: Area2D = body.get_node_or_null("Combat/HeavyHitbox" if heavy else "Combat/LightHitbox") as Area2D
	if area == null:
		return Rect2()
	var shape_node := area.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node == null or not (shape_node.shape is RectangleShape2D):
		return Rect2()
	var rect_shape := shape_node.shape as RectangleShape2D
	var centre: Vector2 = body.global_position + shape_node.position
	return Rect2(centre - rect_shape.size * 0.5, rect_shape.size)


## The point a per-hit label is centred on: above the defender's head
## joint when the defender is a real fighter (the head bone moves
## with the pose, so the label tracks ducks and leans), else above
## the hit position the combat manager recorded. The label itself is
## 120 px tall and centred on the point, so the offset clears the head.
func _anchor_above_head(fighter, hit_data) -> Vector2:
	if fighter != null and fighter.has_method("get_bone"):
		var head = fighter.get_bone("head")
		if head is Node2D:
			return (head as Node2D).global_position + Vector2(0, -LABEL_ABOVE_HEAD)
	if hit_data != null:
		return Vector2(hit_data.get("hit_position")) + Vector2(0, -LABEL_ABOVE_HEAD)
	if fighter is Node2D:
		return (fighter as Node2D).global_position + Vector2(0, -LABEL_ABOVE_HEAD - 90.0)
	return Vector2(640, 250)


## Spawns one label, or nothing when the presenter is not in a live
## tree (a headless unit test, or setup before the node entered the
## tree): HitLabel builds a tween in _ready, which needs the tree, so
## spawning outside it would error instead of showing a label.
func _spawn(kind: String, at: Vector2, text_override: String = "") -> void:
	if not is_inside_tree() or _label_parent == null or not is_instance_valid(_label_parent):
		return
	if not _label_parent.is_inside_tree():
		return
	HitLabelScript.spawn(_label_parent, kind, at, text_override)


## The physics body of a fighter handle: the FighterController's
## parent (FighterRoot) for real fighters; the handle itself for
## Node2D doubles. Same lookup the HitboxController uses.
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


## Reads a stat from a fighter handle, falling back to the default
## when the handle has no such property.
func _stat(fighter, stat_name: String, default_value):
	if fighter == null:
		return default_value
	var value = fighter.get(stat_name)
	if value != null:
		return value
	return default_value


## Dictionary key for a fighter handle (instance id for Nodes).
func _fighter_key(fighter):
	if fighter is Object:
		return fighter.get_instance_id()
	return fighter
