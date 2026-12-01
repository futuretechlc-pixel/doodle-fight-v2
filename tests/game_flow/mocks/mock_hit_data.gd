# TEST DOUBLE — MockHitData.
# Stands in for Package 3's HitData (COMBAT-CONTRACT.md §3.2): the exact
# field set, no behaviour. The mock combat manager builds one per
# resolved hit and hands it to attack_connected listeners (including
# Package 4's EffectsManager.play_hit, which reads it by field name).
# When Package 3 publishes the real HitData class, this file is deleted
# and the mock combat manager builds the real class instead; no Package
# 5 production file references MockHitData.
class_name MockHitData
extends RefCounted

# Contract §3.2 fields, exact names.
var attacker: Node2D
var defender: Node2D
var attack_id: StringName
var weapon_id: StringName
var base_damage: float = 0.0
var damage_multiplier: float = 1.0
var hit_type: StringName = &"light"
var is_critical: bool = false
var hit_position: Vector2 = Vector2.ZERO
var hit_direction: Vector2 = Vector2.RIGHT
# Final damage after the contract formula (Base x Weapon x Attack x
# Critical x Defense). Not part of §3.2; carried here so tests can read
# the resolved number without recomputing it.
var final_damage: float = 0.0
