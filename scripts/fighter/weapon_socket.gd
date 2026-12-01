# Weapon socket — a Marker2D that rides its hand bone.
# Contract reference: docs/FIGHTER_CONTRACT.md §5 and §10.
# The socket lives under FighterRoot/WeaponSockets (never parented to a bone),
# and every frame it copies its target bone's global transform, so a weapon
# attached here always follows the hand, including during two-handed attacks
# when the left hand moves onto the secondary grip.
class_name WeaponSocket
extends Marker2D

# Bone this socket follows ("hand_r", "hand_l"). Resolved in _ready by
# searching the fighter's Skeleton2D, so the socket never depends on a
# hard-coded node path.
@export var bone_name: String = "hand_r"
# Constant offset from the bone origin, in the bone's local space (e.g. a
# grip offset so the weapon handle sits in the palm, not at the wrist).
@export var follow_offset: Vector2 = Vector2.ZERO

# The bone node this socket tracks. Null until _ready resolves it.
var _bone: Bone2D = null
# The weapon currently attached to this socket, if any.
var _weapon: Node2D = null


# Finds the target bone under the fighter's Skeleton2D. The socket is a
# sibling of the skeleton container, so it walks up to FighterRoot first.
func _ready() -> void:
	var fighter_root := get_parent().get_parent()
	if fighter_root == null:
		return
	var skeleton: Skeleton2D = fighter_root.get_node_or_null("SkeletonContainer/Skeleton2D")
	if skeleton == null:
		return
	_bone = skeleton.find_child(bone_name, true, false) as Bone2D


# Copies the bone's global transform every frame. The offset rotates with
# the bone, so a grip offset stays glued to the palm through any pose.
func _process(_delta: float) -> void:
	if _bone == null:
		return
	var bone_t := _bone.global_transform
	global_transform = Transform2D(bone_t.get_rotation(), bone_t.origin + bone_t.x * follow_offset.x + bone_t.y * follow_offset.y)


# Attaches a weapon node to this socket. Returns false when a weapon is
# already attached (a socket holds at most one weapon, contract §10).
func attach_weapon(node: Node2D) -> bool:
	if _weapon != null:
		return false
	_weapon = node
	add_child(node)
	node.position = Vector2.ZERO
	node.rotation = 0.0
	return true


# Detaches the current weapon, if any, and returns it (null when empty).
func detach_weapon() -> Node2D:
	var old := _weapon
	_weapon = null
	if old != null and old.get_parent() == self:
		remove_child(old)
	return old


# The weapon currently attached here, or null.
func get_weapon() -> Node2D:
	return _weapon


# Switches the weapon's draw order for an attack: front (in front of the
# fighter, z 7) during the strike, rear (behind, z -8) during the wind-up.
# Contract §6: never rely on scene-tree order alone.
func set_front(is_front: bool) -> void:
	z_index = 7 if is_front else -8
