extends RefCounted
## Test stand-in for Package 3's HitData (COMBAT-CONTRACT.md §3.2).
##
## Same field names and types as the contract structure. It deliberately has no
## class_name so it can never clash with the real `HitData` once Package 3 lands.

var attacker: Node2D
var defender: Node2D

var attack_id: StringName
var weapon_id: StringName

var base_damage: float
var damage_multiplier: float

var hit_type: StringName
var is_critical: bool

var hit_position: Vector2
var hit_direction: Vector2
