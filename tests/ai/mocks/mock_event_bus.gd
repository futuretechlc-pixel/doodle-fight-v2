# TEST DOUBLE — MockEventBus.
# Stands in for the EventBus autoload (COMBAT-CONTRACT.md §3.1, §4),
# which does not exist yet: it carries the exact seven combat signals
# with the exact argument lists, and nothing else. Package 4's
# EffectsManager connects to a bus like this through
# connect_event_bus(event_bus); the mock combat manager forwards its
# signals here so that path can be exercised in tests. When the real
# EventBus lands, this file is deleted and nothing in Package 5 changes
# — production code only ever talks to "a Node with these signals".
class_name MockEventBus
extends Node

# Contract §3.1 signals, exact names and arguments.
signal attack_started(attacker, attack_id)
signal attack_connected(attacker, defender, hit_data)
signal fighter_damaged(fighter, damage)
signal fighter_blocked(fighter)
signal fighter_parried(fighter)
signal fighter_defeated(fighter)
signal round_finished(winner)
