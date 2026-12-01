# WeaponController — logical weapon assignment for fighters.
# Owns which weapon each fighter holds and which socket(s) that weapon
# uses; it creates no visuals. Weapon sprites do not exist yet in the
# prototype (Package 2 owns weapon art, scenes/weapons/ is not built),
# so equipping is a logical assignment only: the CombatManager reads the
# weapon here for damage, reach and stamina, and the integrator attaches
# the visual to the sockets this controller reports when art lands.
# The Twin Fangs case is why this is a separate class: one weapon id maps
# to two sockets, and the active blade depends on the attack.
class_name WeaponController
extends RefCounted

# Socket identifiers (FIGHTER_CONTRACT.md §5) used by the mapping below.
const SOCKET_RIGHT := "WeaponSocket_R"
const SOCKET_LEFT := "WeaponSocket_L"
const SOCKET_GRIP := "WeaponSocket_SecondaryGrip"

# Fighter instance id -> weapon id. Keyed by instance id (not the node)
# so unregistered fighters do not stay alive through this table.
var _weapons: Dictionary = {}


# Assigns a weapon to a fighter. Returns false (and keeps the old weapon)
# for an unknown weapon id — equipping must never silently fall back.
func equip(fighter, weapon_id: StringName) -> bool:
	if WeaponData.get_weapon(weapon_id) == null:
		return false
	_weapons[_fighter_key(fighter)] = weapon_id
	return true


# Removes a fighter's weapon assignment (round reset, fighter removed).
# The fighter falls back to the Vesper Blade default on the next read.
func unequip(fighter) -> void:
	_weapons.erase(_fighter_key(fighter))


# The weapon id a fighter holds, defaulting to the Vesper Blade when
# nothing was equipped (every fighter can always fight).
func get_weapon_id(fighter) -> StringName:
	return _weapons.get(_fighter_key(fighter), &"vesper_blade")


# The full WeaponData for a fighter's weapon (never null: the default is
# the Vesper Blade).
func get_weapon(fighter) -> WeaponData:
	return WeaponData.get_weapon(get_weapon_id(fighter))


# True when the fighter currently holds this weapon.
func has_weapon(fighter, weapon_id: StringName) -> bool:
	return get_weapon_id(fighter) == weapon_id


# Sockets a weapon uses, as {role: socket name}. Vesper is one-handed
# (right socket only); Twin Fangs uses both hand sockets, one blade each;
# Iron Reaver is two-handed (right socket plus the secondary grip the
# left hand holds). Package 4 uses this to register one trail per blade.
func get_sockets_for_weapon(weapon_id: StringName) -> Dictionary:
	match weapon_id:
		&"twin_fangs":
			return {"right": SOCKET_RIGHT, "left": SOCKET_LEFT}
		&"iron_reaver":
			return {"main": SOCKET_RIGHT, "grip": SOCKET_GRIP}
		_:
			return {"main": SOCKET_RIGHT}


# Sockets that drive one attack animation. Twin Light 1 strikes with the
# right blade, Twin Light 2 with the left blade, Twin Heavy with both;
# every other attack uses its weapon's main socket.
func active_sockets_for_attack(attack_id: StringName) -> Array[String]:
	match attack_id:
		&"twin_light_1":
			return [SOCKET_RIGHT]
		&"twin_light_2":
			return [SOCKET_LEFT]
		&"twin_heavy":
			return [SOCKET_RIGHT, SOCKET_LEFT]
		&"reaver_light", &"reaver_heavy":
			return [SOCKET_RIGHT, SOCKET_GRIP]
		_:
			return [SOCKET_RIGHT]


# Dictionary key for a fighter handle: the instance id when it is a Node,
# the object itself otherwise (test doubles that are not Nodes).
func _fighter_key(fighter):
	if fighter is Object:
		return fighter.get_instance_id()
	return fighter
