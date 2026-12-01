extends Node
## Test stand-in for the shared EventBus autoload (COMBAT-CONTRACT.md §3.1).
## Only declares the signal Package 4 consumes, with the contract's arguments.

@warning_ignore("unused_signal")
signal attack_connected(attacker: Node, defender: Node, hit_data: Object)
