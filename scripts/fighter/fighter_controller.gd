# Fighter controller — movement, facing, animation playback and the event
# signals Packages 3 and 4 consume.
# Contract reference: docs/FIGHTER_CONTRACT.md §7, §8, §13, §14.
# This node owns NO combat logic (no damage, no hit detection): Package 3
# connects to the signals below and drives attacks through try_attack().
# Movement here is the public API Package 5 (AI) and Package 6 (touch
# controls) drive, exactly as a player input would.
class_name FighterController
extends Node

# Fighter-local event signals, exact names from contract §13. Package 3
# consumes attack_started, hitbox_enable, hitbox_disable, attack_recovery
# and attack_finished; Package 4 consumes trail_enable, trail_disable and
# sound_whoosh. They are emitted by the _event_* methods, which the
# AnimationPlayer method tracks call at the clip phase boundaries.
signal attack_started(attack_id: StringName)
signal hitbox_enable
signal hitbox_disable
signal trail_enable
signal trail_disable
signal sound_whoosh
signal attack_recovery
signal attack_finished(attack_id: StringName)
# Emitted whenever the fighter turns; argument is the new direction.
signal facing_changed(direction: int)

# Which fighter this instance is ("kael", "ryka", "veil_guard"). The
# character scenes override this plus the stats below.
@export var character_id: String = "kael"
# Accent colour for the generated silhouette details (GDD §10 palette).
@export var accent_color: Color = Color("42E9FF")
# Horizontal speed in px/s (GDD §9: Kael 260, Ryka 290, Veil Guard 240).
@export var move_speed: float = 260.0
# Jump impulse in px/s, negative is up (GDD §9: Kael -420, Ryka -440).
@export var jump_velocity: float = -420.0
# Health and stamina ceilings (GDD §9). Costs and damage are Package 3's job.
@export var max_health: float = 1000.0
@export var max_stamina: float = 100.0
@export var stamina_regen: float = 18.0
# 1 = facing right, -1 = facing left. Mirroring scales only the
# SkeletonContainer; the physics body is never negatively scaled (§8).
@export var facing_direction: int = 1
# When false the fighter stands still (the animation test scene uses this
# so clips can be inspected without the body walking away).
@export var controls_enabled: bool = true

# Gravity applied in _physics_process (px/s^2). The GDD gives jump velocity
# but no gravity; 1200 keeps jumps snappy at 60 FPS.
const GRAVITY := 1200.0
# Part sprites are drawn slightly longer than their bone segment so joints
# overlap and no limb gaps show (acceptance: "no visible limb gaps").
const JOINT_OVERLAP := 1.18

# Bone -> silhouette part (SilhouetteFactory). Root has no sprite.
const BONE_PART := {
	"pelvis": &"hips", "spine_lower": &"torso_lower", "spine_upper": &"torso_upper",
	"neck": &"neck", "head": &"head",
	"shoulder_l": &"shoulder", "shoulder_r": &"shoulder",
	"upper_arm_l": &"upper_arm", "upper_arm_r": &"upper_arm",
	"forearm_l": &"forearm", "forearm_r": &"forearm",
	"hand_l": &"hand", "hand_r": &"hand",
	"thigh_l": &"thigh", "thigh_r": &"thigh",
	"shin_l": &"shin", "shin_r": &"shin",
	"foot_l": &"foot", "foot_r": &"foot",
}
# Bone -> Vector2(visual width, segment length) in px, from contract §4.
const PART_SIZE := {
	"pelvis": Vector2(46, 35), "spine_lower": Vector2(44, 35), "spine_upper": Vector2(48, 36),
	"neck": Vector2(14, 9), "head": Vector2(28, 28),
	"shoulder_l": Vector2(20, 16), "shoulder_r": Vector2(20, 16),
	"upper_arm_l": Vector2(16, 31), "upper_arm_r": Vector2(16, 31),
	"forearm_l": Vector2(14, 28), "forearm_r": Vector2(14, 28),
	"hand_l": Vector2(12, 13), "hand_r": Vector2(12, 13),
	"thigh_l": Vector2(26, 43), "thigh_r": Vector2(26, 43),
	"shin_l": Vector2(22, 38), "shin_r": Vector2(22, 38),
	"foot_l": Vector2(26, 22), "foot_r": Vector2(26, 22),
}
# Bone -> Sprite2D z_index, contract §6. Front is the fighter's right side
# when facing right, so the _r limbs sit above the torso and the _l below.
const BONE_Z := {
	"foot_l": -7, "shin_l": -6, "thigh_l": -5,
	"upper_arm_l": -4, "forearm_l": -4, "hand_l": -4, "shoulder_l": -3,
	"pelvis": 0, "spine_lower": 0, "spine_upper": 0,
	"neck": 1, "head": 2, "shoulder_r": 3,
	"upper_arm_r": 4, "forearm_r": 4, "hand_r": 4,
	"thigh_r": 5, "shin_r": 5, "foot_r": 5,
}

# Kael's hand-drawn part PNGs (Step 2 rig, docs/KAEL_RIG_SPEC.md §3). The
# files live under assets/characters/kael/ and are uploaded via the GitHub
# web UI — the connector cannot push binaries, so they may be absent on a
# fresh checkout, and the factory is the fallback (see _kael_texture).
const KAEL_TEXTURE_DIR := "res://assets/characters/kael/"
# SilhouetteFactory part -> Kael PNG file. The Vesper Blade is not here:
# weapons have no texture slot yet (scripts/weapons/weapon_data.gd is pure
# data), so the blade PNG waits for a weapon visual in Package 3's area.
const KAEL_PART_FILE := {
	"hips": "kael_hips.png", "torso_lower": "kael_torso_lower.png",
	"torso_upper": "kael_torso_upper.png", "neck": "kael_neck.png",
	"head": "kael_head.png", "shoulder": "kael_shoulder.png",
	"upper_arm": "kael_upper_arm.png", "forearm": "kael_forearm.png",
	"hand": "kael_hand.png", "thigh": "kael_thigh.png",
	"shin": "kael_shin.png", "foot": "kael_foot.png",
}

# Runtime state. current_health/current_stamina are the values Package 3
# reads and spends; this package only regenerates stamina and resets them.
var current_health: float
var current_stamina: float
# Attack clip currently playing, or empty. Read by the _event_* methods so
# the signals carry the right attack id.
var current_attack: StringName = &""

var _body: CharacterBody2D
var _skeleton: Skeleton2D
var _skeleton_container: Node2D
var _player: AnimationPlayer
var _state_machine: FighterStateMachine
var _move_direction: float = 0.0
var _jump_requested: bool = false
var _crouching: bool = false
var _blocking: bool = false


# Wires the fighter up: part textures, animation clips, state machine.
# Runs after the scene tree is ready, so every node below already exists.
func _ready() -> void:
	_body = get_parent() as CharacterBody2D
	_skeleton_container = get_parent().get_node("SkeletonContainer") as Node2D
	_skeleton = get_parent().get_node("SkeletonContainer/Skeleton2D") as Skeleton2D
	_player = get_parent().get_node("AnimationPlayer") as AnimationPlayer
	_state_machine = get_parent().get_node("FighterStateMachine") as FighterStateMachine
	_assign_part_textures()
	_apply_rest_pose()
	FighterAnimationBuilder.build(_player)
	_state_machine.setup(self, _player)
	_player.animation_finished.connect(_on_animation_finished)
	reset_stats()
	face_direction(facing_direction)


# Poses every Bone2D at its rest transform. The scene file stores only the
# `rest` on each bone (no Node2D transform), so without this every bone
# sits at the fighter origin and all part sprites pile up there; the rest
# positions are what spread the skeleton into the fighter's shape.
# Runs before the animation clips are built, so bones the clips never
# move stay at rest and the clips' rest+delta keys land on a posed skeleton.
func _apply_rest_pose() -> void:
	if _skeleton == null:
		return
	_apply_rest_pose_recursive(_skeleton)


# Recursive bone walk: copies each Bone2D's rest into its live transform
# (the Node2D transform is the pose the sprites render from), then
# descends so the whole chain is posed, not just the top bones.
func _apply_rest_pose_recursive(node: Node) -> void:
	for child in node.get_children():
		if child is Bone2D:
			# The rest is the bone's pose relative to its parent bone, and
			# the live transform is the same space, so a plain copy poses it.
			(child as Bone2D).transform = (child as Bone2D).rest
		_apply_rest_pose_recursive(child)


# Gravity, horizontal movement, jumping and stamina regen. Animation choice
# is delegated to the state machine, which reads the context built here.
func _physics_process(delta: float) -> void:
	if _body == null:
		return
	if not _body.is_on_floor():
		_body.velocity.y += GRAVITY * delta
	if controls_enabled:
		_body.velocity.x = _move_direction * move_speed
		if _jump_requested and _body.is_on_floor():
			_body.velocity.y = jump_velocity
	else:
		_body.velocity.x = 0.0
	_jump_requested = false
	_body.move_and_slide()
	# Stamina only regenerates here; spending is Package 3's job.
	current_stamina = minf(max_stamina, current_stamina + stamina_regen * delta)
	var ctx := {
		"on_floor": _body.is_on_floor(),
		"speed": absf(_body.velocity.x),
		"crouching": _crouching,
		"blocking": _blocking,
		"move_dir": _move_direction,
	}
	_state_machine.update(delta, ctx)


# Restores full health and stamina (round start, test setup).
func reset_stats() -> void:
	current_health = max_health
	current_stamina = max_stamina


# Sets the desired walk direction (-1 left, 0 still, 1 right). The body
# turns to face the movement direction while walking.
func set_move_direction(direction: float) -> void:
	_move_direction = clampf(direction, -1.0, 1.0)
	if _move_direction != 0.0:
		face_direction(1 if _move_direction > 0.0 else -1)


# Asks for a jump on the next physics frame (only works while on the floor).
func request_jump() -> void:
	_jump_requested = true


# Holds or releases the crouch pose. Crouching blocks walking.
func set_crouching(value: bool) -> void:
	_crouching = value
	if value:
		_move_direction = 0.0


# Holds or releases the block pose. Blocking also stops walking.
func set_blocking(value: bool) -> void:
	_blocking = value
	if value:
		_move_direction = 0.0


# Turns the fighter. Only the SkeletonContainer is scaled (contract §8):
# scaling the physics body would flip its collision shape as well.
func face_direction(direction: int) -> void:
	if direction == 0 or direction == facing_direction:
		return
	facing_direction = 1 if direction > 0 else -1
	if _skeleton_container != null:
		_skeleton_container.scale.x = float(facing_direction)
	facing_changed.emit(facing_direction)


# Plays an animation by name, but only when the name is in the clip table.
# Returns false for unknown names instead of failing silently or falling
# back to an unrelated clip (contract §14).
func play_animation(anim_name: StringName) -> bool:
	if not FighterAnimationData.has_animation(anim_name):
		push_warning("FighterController: unknown animation '%s' for %s" % [anim_name, character_id])
		return false
	if FighterAnimationData.is_attack(anim_name):
		current_attack = anim_name
	_player.play(anim_name)
	return true


# Starts an attack clip through the state machine. Returns false when the
# name is not an attack or the fighter cannot attack right now.
func try_attack(anim_name: StringName) -> bool:
	if not FighterAnimationData.is_attack(anim_name):
		return false
	return _state_machine.start_attack(anim_name)


# Returns the socket with this name, or null when it does not exist.
# Packages 3 and 4 must use this, never a tree search (contract §5).
func get_socket(socket_name: String) -> WeaponSocket:
	return get_parent().get_node_or_null("WeaponSockets/" + socket_name) as WeaponSocket


# Returns the bone with this name, or null when it does not exist.
func get_bone(bone_name: String) -> Bone2D:
	if _skeleton == null:
		return null
	return _skeleton.find_child(bone_name, true, false) as Bone2D


# The AnimationPlayer this fighter uses (Packages 3/4 read clip lengths here).
func get_animation_player() -> AnimationPlayer:
	return _player


# Loads Kael's PNG for a part, or null when the file is not present. Null
# is not an error: it means "use the factory texture", which keeps the game
# running on branches where the PNGs have not been uploaded yet.
static func _kael_texture(part: StringName) -> Texture2D:
	if not KAEL_PART_FILE.has(part):
		return null
	var path: String = KAEL_TEXTURE_DIR + String(KAEL_PART_FILE[part])
	if not ResourceLoader.exists(path):
		return null
	return ResourceLoader.load(path) as Texture2D


# Gives every bone's Sprite2D its texture, scale and draw order.
# Kael uses the hand-drawn PNGs (Step 2 rig) when they are present; every
# other fighter — and Kael before the PNGs land on the branch — uses the
# generated factory texture. The sprite is centred on the bone segment and
# stretched slightly past both joints so limbs never show gaps.
func _assign_part_textures() -> void:
	var bones: Array[Bone2D] = []
	_collect_bones(_skeleton, bones)
	for bone in bones:
		var bone_name := bone.name
		if not BONE_PART.has(bone_name):
			continue
		var sprite := _find_sprite(bone)
		if sprite == null:
			continue
		var part: StringName = BONE_PART[bone_name]
		var size: Vector2 = PART_SIZE[bone_name]
		# Kael's PNG wins when the file exists; otherwise the factory
		# texture is the fallback, so the game still runs while the PNGs
		# are being uploaded (they arrive via web UI, not the connector).
		var tex: Texture2D = null
		if character_id == "kael":
			tex = _kael_texture(part)
		if tex == null:
			sprite.texture = SilhouetteFactory.texture_for(part, character_id, accent_color)
			sprite.scale = Vector2(size.y / SilhouetteFactory.CANVAS_SIZE * JOINT_OVERLAP, size.x / SilhouetteFactory.CANVAS_SIZE)
			sprite.rotation = 0.0
		else:
			# The PNG's own size is the scale divisor (the PNGs are 128 or
			# 256 px canvases, not the factory's fixed 128), so the part
			# lands on the bone at the same size as the factory texture.
			sprite.texture = tex
			var tw := float(tex.get_width())
			var th := float(tex.get_height())
			if bone_name == "head":
				# The head PNG is a side profile: its face is texture +X and
				# its height is texture +Y, but the head bone points up, so
				# rotate the sprite 90 deg clockwise to lay the profile
				# upright with the face forward. The length scale therefore
				# applies to texture Y (the head's height), not texture X.
				sprite.rotation = PI * 0.5
				sprite.scale = Vector2(size.x / tw, size.y / th * JOINT_OVERLAP)
			else:
				sprite.rotation = 0.0
				sprite.scale = Vector2(size.y / tw * JOINT_OVERLAP, size.x / th)
		sprite.position = Vector2(size.y * 0.5, 0.0)
		sprite.z_index = int(BONE_Z[bone_name])


# Collects every Bone2D under a node, in tree order.
func _collect_bones(node: Node, out: Array[Bone2D]) -> void:
	for child in node.get_children():
		if child is Bone2D:
			out.append(child)
		_collect_bones(child, out)


# The Sprite2D child of a bone (each bone has exactly one, contract §7).
func _find_sprite(bone: Bone2D) -> Sprite2D:
	for child in bone.get_children():
		if child is Sprite2D:
			return child
	return null


# Forwards the AnimationPlayer's finished signal to the state machine,
# which exits one-shot states (attacks, hits, knockback) on it.
func _on_animation_finished(anim_name: StringName) -> void:
	_state_machine.on_animation_finished(anim_name)


# --- Animation event methods (called by method tracks, contract §13). ---
# Each one emits the fighter-local signal of the same name. No damage or
# effect logic lives here; Packages 3 and 4 connect to these signals.

func _event_attack_started() -> void:
	attack_started.emit(current_attack)


func _event_hitbox_enable() -> void:
	hitbox_enable.emit()


func _event_hitbox_disable() -> void:
	hitbox_disable.emit()


func _event_trail_enable() -> void:
	trail_enable.emit()


func _event_trail_disable() -> void:
	trail_disable.emit()


func _event_sound_whoosh() -> void:
	sound_whoosh.emit()


func _event_attack_recovery() -> void:
	attack_recovery.emit()


func _event_attack_finished() -> void:
	attack_finished.emit(current_attack)
	current_attack = &""
