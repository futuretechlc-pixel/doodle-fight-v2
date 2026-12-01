# CombatEventBus — the forwarding bus for combat signals.
# Carries exactly the seven contract §3.1 signals, nothing else. The
# CombatManager creates one in _init and forwards every signal it emits
# here as well, so Package 4's EffectsManager can connect through
# `connect_event_bus(event_bus)` exactly as it did against Package 5's
# MockEventBus — the managers connect to the CombatManager itself, the
# effects connect here, and neither side needs the other to exist.
# This is NOT the EventBus autoload (COMBAT-CONTRACT.md §4): that shared
# file belongs to the human integrator, and when it lands the CombatManager
# can forward to it instead without changing any signal name or argument.
class_name CombatEventBus
extends Node

# Contract §3.1 signals, exact names and arguments.
signal attack_started(attacker, attack_id)
signal attack_connected(attacker, defender, hit_data)
signal fighter_damaged(fighter, damage)
signal fighter_blocked(fighter)
signal fighter_parried(fighter)
signal fighter_defeated(fighter)
signal round_finished(winner)
