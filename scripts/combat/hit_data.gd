# HitData — one resolved hit (COMBAT-CONTRACT.md §3.2, exact fields).
# Pure data, no behaviour: the CombatManager builds one per resolved hit
# and hands it to `attack_connected` listeners. Package 4's
# EffectsManager.play_hit reads exactly these fields by name, and
# Package 5's EnemyController reads `hit_type` — so the field set must
# stay identical to Package 5's MockHitData, which this class replaces.
# `final_damage` is extra (not in §3.2): the resolved number, so
# listeners never recompute the formula.
class_name HitData
extends RefCounted

# The fighter that attacked and the fighter that was hit (Node2D bodies;
# null only when the attacker/defender is not a Node2D, e.g. a test double
# that is a plain Node — the manager still resolves, it just cannot
# position the effect).
var attacker: Node2D
var defender: Node2D
# Attack animation that landed (contract §11 name, e.g. vesper_light_1).
var attack_id: StringName
# Weapon the attacker held (vesper_blade, twin_fangs, iron_reaver).
var weapon_id: StringName
# Base damage before multipliers (the attacker's light/heavy stat).
var base_damage: float = 0.0
# Combined multiplier actually applied (weapon x attack x critical x
# defense). Stored so the HUD/tests can show the breakdown factor.
var damage_multiplier: float = 1.0
# Hit category for effects and reactions: light, heavy, critical, block,
# parry, kill. "kill" is set when the hit defeats the defender, so
# Package 4 plays its kill feedback; `is_critical` stays independent.
var hit_type: StringName = &"light"
# True when the critical roll landed (critical multiplier 1.5 applied).
var is_critical: bool = false
# World position of the impact (defender's chest) and the direction the
# hit travelled (attacker -> defender, unit vector).
var hit_position: Vector2 = Vector2.ZERO
var hit_direction: Vector2 = Vector2.RIGHT
# Final damage after the contract formula, rounded to the nearest integer.
var final_damage: float = 0.0
