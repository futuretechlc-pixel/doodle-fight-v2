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
# Knockback friction in px/s^2: how fast a hit's shove bleeds off (the
# game-feel lab's number — 320 force against 900 friction settles in about
# a third of a second, so the slide is a visible shove, never a drift).
# The slide always ends at exactly zero: _physics_process walks the
# velocity toward zero by this fixed step each frame.
const KNOCKBACK_FRICTION := 900.0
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

# Kael's artist part PNGs (Step 2 rig, docs/KAEL_RIG_SPEC.md §3). The files
# live under assets/characters/kael/ and are uploaded via the GitHub web UI
# — the connector cannot push binaries, so they may be absent on a fresh
# checkout, and the factory is the fallback (see _kael_texture_file).
const KAEL_TEXTURE_DIR := "res://assets/characters/kael/"
# Bone -> artist PNG file. The artist's parts (2026-12-01, 16 transparent
# PNGs, one scale for all): limbs (upper_arm, forearm, thigh, shin) are
# long-axis X with the joint at the LEFT-MIDDLE edge; boot/fist/head/torso/
# pelvis are upright as drawn. _front goes to the _r (front) bones, _back
# (darkened 28%) to the _l (rear) bones. The torso is ONE image
# (kael_torso_front.png) split at the waist into an upper and a lower half
# (see assets/characters/kael/SPRITES.md). The Vesper Blade is not here:
# it is a weapon, not a body part — its visual lives in
# WeaponData.visual_texture_path and is spawned onto WeaponSocket_R by
# _attach_equipped_weapon_visual.
# "primary" is the texture dimension that maps to the bone length: "w" for
# long-axis-X limbs, "h" for upright parts rotated 90 deg onto the bone.
# "rot" is the sprite rotation: upright parts are rotated onto the bone
# (their height becomes the bone length); limbs need none.
const KAEL_BONE := {
	"pelvis": {"file": "kael_pelvis_front.png", "primary": "h", "rot": PI * 0.5},
	"spine_lower": {"file": "kael_torso_lower.png", "primary": "h", "rot": PI * 0.5},
	"spine_upper": {"file": "kael_torso_upper.png", "primary": "h", "rot": PI * 0.5},
	"head": {"file": "kael_head_front.png", "primary": "h", "rot": PI * 0.5},
	"upper_arm_r": {"file": "kael_upper_arm_front.png", "primary": "w", "rot": 0.0},
	"upper_arm_l": {"file": "kael_upper_arm_back.png", "primary": "w", "rot": 0.0},
	"forearm_r": {"file": "kael_forearm_front.png", "primary": "w", "rot": 0.0},
	"forearm_l": {"file": "kael_forearm_back.png", "primary": "w", "rot": 0.0},
	"hand_r": {"file": "kael_fist_front.png", "primary": "w", "rot": 0.0},
	"hand_l": {"file": "kael_fist_back.png", "primary": "w", "rot": 0.0},
	"thigh_r": {"file": "kael_thigh_front.png", "primary": "w", "rot": 0.0},
	"thigh_l": {"file": "kael_thigh_back.png", "primary": "w", "rot": 0.0},
	"shin_r": {"file": "kael_shin_front.png", "primary": "w", "rot": 0.0},
	"shin_l": {"file": "kael_shin_back.png", "primary": "w", "rot": 0.0},
	"foot_r": {"file": "kael_boot_front.png", "primary": "w", "rot": 0.0},
	"foot_l": {"file": "kael_boot_back.png", "primary": "w", "rot": 0.0},
}
# Bones with no artist art (hidden for Kael when the artist PNGs are
# present). The head carries the scarf and the upper arm carries the
# shoulder cap, so there is no separate neck or shoulder art. The factory
# covers these bones when the PNGs are absent (fresh checkout).
const KAEL_HIDDEN_BONES := ["neck", "shoulder_l", "shoulder_r"]

# Kael chin collar — code-drawn overlap piece (2026-12-02 chin-notch fix).
# The notch: with the head rest at -2 px (scenes/fighters/kael.tscn) the
# chin bottom sits at y~356-359 for x 657-660 while the torso/shoulder top
# is at y~380-386, leaving a 15-25 px background wedge under the chin —
# and no head art at all right of x=660 (the torso art's top-right is
# transparent there). Closing it by translation alone would sink the head
# joint into the chest, so a small collar bridges chin and torso instead.
# Neck-bone-local points (x = up toward the head, y = forward toward the
# chin when facing right; neck joint at the idle-frame global (641, 372)):
# the top edge sits ~4 px above (behind) the chin so the jaw hides it, the
# bottom edge sits 4+ px inside the torso/shoulder mass so no seam shows,
# and the front edge slopes down to the shoulder like a trapezius.
const KAEL_COLLAR_COLOR := Color("090B13")
const KAEL_COLLAR_RIM_COLOR := Color("42E9FF")
const KAEL_COLLAR_POINTS := [
	Vector2(20, 9), Vector2(20, 16), Vector2(14, 24), Vector2(-18, 24),
	Vector2(-20, 10), Vector2(-10, 6), Vector2(8, 6),
]
# The rim follows the collar's top edge only: that is the one edge that
# shows against the background. The front and bottom edges are silhouette
# edges (they sit inside the shoulder/torso mass), so they get no rim.
const KAEL_COLLAR_RIM_POINTS := [
	Vector2(20, 9), Vector2(20, 16), Vector2(14, 24),
]
# Width of the cyan rim line, in game px (the art's rim-light is ~1-2 px).
const KAEL_COLLAR_RIM_WIDTH := 1.5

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
# Positional knockback velocity from the last hit (px/s). The knockback
# animation clip alone never moved the body, so a heavy hit read as a pose
# instead of a shove; the EffectsManager sets this through
# apply_knockback() and _physics_process bleeds it off. It is separate from
# the walk velocity so a shove and a held walk input add instead of
# overwriting each other.
var _knockback_velocity: Vector2 = Vector2.ZERO
# The damage-flash shader (res://shaders/damage_flash.gdshader): a
# pass-through at rest (damage_flash 0, rim_strength 0) that only mixes the
# sprite toward white while a hit flash is active. One material per fighter,
# so flashing one fighter never flashes the other (a shared material would).
const DAMAGE_FLASH_SHADER: Shader = preload("res://shaders/damage_flash.gdshader")
var _damage_flash_material: ShaderMaterial = null


# Wires the fighter up: part textures, animation clips, state machine.
# Runs after the scene tree is ready, so every node below already exists.
func _ready() -> void:
	_body = get_parent() as CharacterBody2D
	_skeleton_container = get_parent().get_node("SkeletonContainer") as Node2D
	_skeleton = get_parent().get_node("SkeletonContainer/Skeleton2D") as Skeleton2D
	_player = get_parent().get_node("AnimationPlayer") as AnimationPlayer
	_state_machine = get_parent().get_node("FighterStateMachine") as FighterStateMachine
	var kael_art := _assign_part_textures()
	_assign_damage_flash_material()
	_add_kael_collar(kael_art)
	_attach_equipped_weapon_visual()
	_add_temporary_dummy_label()
	# The weapon socket's draw order follows the attack (contract §6):
	# rear during the wind-up so the raised blade never crosses the
	# face, front from the strike on so the blade reads over the arena
	# background — at the scene default rear z -8 the blade hides behind
	# the arena's opaque parallax. The _event_* methods stay pure (they
	# only emit); these self-connections are the fighter's own
	# presentation logic, wired here.
	attack_started.connect(_on_attack_started_socket_rear)
	trail_enable.connect(_on_trail_enable_socket_front)
	attack_finished.connect(_on_attack_finished_socket_front)
	_apply_rest_pose()
	FighterAnimationBuilder.build(_player)
	_state_machine.setup(self, _player)
	_player.animation_finished.connect(_on_animation_finished)
	reset_stats()
	face_direction(facing_direction)


# Vesper Blade visual (WeaponData.visual_texture_path): the blade PNG is
# 419x59, grip at texture x~30, drawn pointing right. At scale 0.5 the
# blade renders ~210 px long; the grip sits (419/2 - 30) * 0.5 = ~90 px
# left of the texture centre, so shifting the sprite right by that puts
# the grip in the fist (the socket origin). The sprite is a child of the
# socket, so it follows hand_r through every pose, and the socket's
# set_front (z -8 rear / 7 front) moves it with the strike.
const VESPER_BLADE_SCALE := 0.5
const VESPER_BLADE_GRIP_OFFSET := Vector2(90, 1)


# Attaches the equipped weapon's visual to the right-hand socket, so any
# normal scene run shows the blade with no capture-harness step. This
# attaches the DEFAULT weapon (the Vesper Blade: WeaponController's
# default when nothing is equipped), read from the weapon data's visual
# slot — a weapon with no art (empty path) shows no visual. WHY here
# and not in WeaponController: that class is a RefCounted with no
# scene-tree access, while this controller owns the fighter's visuals
# and sockets. WHY add_child, not socket.attach_weapon: the socket's
# attach/detach API is the combat/harness path for temporary weapons
# (the fighter validator attaches its test blade through it); the
# permanent equipped visual is a scene child of the socket, so the
# one-weapon rule and the validator are untouched. A follow-up wires
# CombatManager.equip() to re-attach the visual when the weapon changes;
# today only the Vesper Blade has art, so there is nothing to swap to.
# The file is guarded with ResourceLoader.exists (the Kael PNG pattern):
# on a fresh checkout without the uploaded PNGs the fighter simply has
# no blade visual, never a load error. KAEL ONLY (Round 4 fix): the
# Vesper Blade is Kael's weapon and its PNG is Kael's art. The logical
# default weapon is the Vesper Blade for every fighter (WeaponController
# hands it out when nothing was equipped), but rendering it on everyone
# put Kael's blade in the Veil Guard's hand — a grey factory placeholder
# carrying a hero weapon. So the visual attaches only when this fighter
# IS Kael; Veil Guard and Ryka get no blade visual at all. When
# per-fighter weapon art lands, key this off the equipped weapon
# (CombatManager.get_weapon) instead of the character id.
func _attach_equipped_weapon_visual() -> void:
	if character_id != "kael":
		return
	var weapon := WeaponData.get_weapon(&"vesper_blade")
	if weapon == null or weapon.visual_texture_path.is_empty():
		return
	if not ResourceLoader.exists(weapon.visual_texture_path):
		return
	var tex := ResourceLoader.load(weapon.visual_texture_path) as Texture2D
	if tex == null:
		return
	var socket := get_socket("WeaponSocket_R")
	if socket == null:
		return
	var blade := Sprite2D.new()
	blade.name = "VesperBladeVisual"
	blade.texture = tex
	blade.scale = Vector2(VESPER_BLADE_SCALE, VESPER_BLADE_SCALE)
	blade.position = VESPER_BLADE_GRIP_OFFSET
	socket.add_child(blade)
	# Guard default: front, so the blade reads at the fighter's side in
	# idle and walk (at the scene default rear z -8 it hides behind the
	# arena's opaque parallax background). Attacks switch it rear for
	# the wind-up and front for the strike (see the signal connections
	# in _ready).
	socket.set_front(true)


# Veil Guard is a TEMPORARY DUMMY (Round 4 fix, option b — its own proper
# look is not feasible: no artist art exists for Veil Guard). It renders
# as the grey factory silhouette, and it must read as a stand-in, not a
# finished character — so it carries an in-game "TEMP DUMMY" tag above
# its head. The label is a direct child of the fighter root, never of
# the SkeletonContainer, so facing flips never mirror it. Remove this
# when real Veil Guard art lands (and give it its own weapon visual
# then, not Kael's blade — see _attach_equipped_weapon_visual).
const DUMMY_LABEL_TEXT := "TEMP DUMMY"
const DUMMY_LABEL_COLOR := Color(1.0, 0.85, 0.2)
const DUMMY_LABEL_FONT_SIZE := 28
const DUMMY_LABEL_POSITION := Vector2(-85, -258)
const DUMMY_LABEL_SIZE := Vector2(170, 36)


func _add_temporary_dummy_label() -> void:
	if character_id != "veil_guard":
		return
	var label := Label.new()
	label.name = "DummyLabel"
	label.text = DUMMY_LABEL_TEXT
	label.position = DUMMY_LABEL_POSITION
	label.size = DUMMY_LABEL_SIZE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", DUMMY_LABEL_FONT_SIZE)
	label.add_theme_color_override("font_color", DUMMY_LABEL_COLOR)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Deferred: _ready runs while the fighter root is still setting up
	# its children, so a direct add_child to the parent fails ("parent
	# node is busy"). The deferred add lands on the idle flush of this
	# same frame, before the first rendered frame, so the tag is there
	# from frame 0. (Adding to the weapon socket instead would work
	# directly — the socket is not busy — but the tag belongs to the
	# fighter, not to a hand, and must never flip with the skeleton.)
	get_parent().add_child.call_deferred(label)


# Wind-up: the blade is raised back, so it goes behind the fighter (and
# the arena background) instead of crossing the face. Fires on the
# attack_started signal, which the clip's method track raises at t=0.
func _on_attack_started_socket_rear(_attack_id: StringName) -> void:
	_set_weapon_socket_front(false)


# Strike: the blade is the focus, so it comes in front of the fighter
# and the arena background. Fires on trail_enable (active window open).
func _on_trail_enable_socket_front() -> void:
	_set_weapon_socket_front(true)


# Attack over: back to the guard default (front), so the blade stays
# visible at the fighter's side in idle and walk. Fires on
# attack_finished, which the clip raises at its end.
func _on_attack_finished_socket_front(_attack_id: StringName) -> void:
	_set_weapon_socket_front(true)


# Switches the right-hand socket (the only one with a weapon visual
# today) between front (z 7) and rear (z -8). No-op when no visual is
# attached: the socket's draw order only matters once it holds a blade.
# When twin/reaver visuals land, extend this to their sockets (via
# WeaponController.active_sockets_for_attack).
func _set_weapon_socket_front(is_front: bool) -> void:
	var socket := get_socket("WeaponSocket_R")
	if socket == null or socket.get_child_count() == 0:
		return
	socket.set_front(is_front)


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
		_body.velocity.x = _move_direction * move_speed + _knockback_velocity.x
		if _jump_requested and _body.is_on_floor():
			_body.velocity.y = jump_velocity
	else:
		# The animation test scene disables controls so the fighter stands
		# still — but a shove is not a control input, so the knockback
		# velocity still applies here (tests drive it the same way).
		_body.velocity.x = _knockback_velocity.x
	# The shove bleeds off at a fixed rate, so the slide always ends at
	# exactly zero instead of creeping. Delta is the scaled physics delta,
	# so the slide pauses during a hit-stop freeze and resumes after it —
	# the frozen body stays frozen, like the rest of the simulation.
	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, KNOCKBACK_FRICTION * delta)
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


# Shoves the body along `direction` at `force` px/s. The EffectsManager
# calls this from its feedback() bundle; a new shove replaces the old one
# instead of adding to it, so two hits in one frame cannot stack into a
# launch. The slide itself lives in _physics_process (friction decay plus
# move_and_slide), so the body still collides with the floor while it slides.
func apply_knockback(direction: Vector2, force: float) -> void:
	if _body == null or direction == Vector2.ZERO or force <= 0.0:
		return
	_knockback_velocity = direction.normalized() * force


# The knockback velocity still to bleed off (validators and the hit-feel
# capture read this to prove the slide settles at exactly zero).
func get_knockback_velocity() -> Vector2:
	return _knockback_velocity


# True once the slide has fully bled off (the body is back under the
# walk input's control alone).
func is_knockback_settled() -> bool:
	return _knockback_velocity == Vector2.ZERO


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


# Loads a Kael PNG by file name, or null when the file is not present.
# Null is not an error: it means "use the factory texture", which keeps
# the game running on branches where the PNGs have not been uploaded yet.
static func _kael_texture_file(file_name: String) -> Texture2D:
	var path: String = KAEL_TEXTURE_DIR + file_name
	if not ResourceLoader.exists(path):
		return null
	return ResourceLoader.load(path) as Texture2D


# Gives every bone's Sprite2D its texture, scale and draw order.
# Kael uses the artist's PNGs (Step 2 rig) when they are present; every
# other fighter — and Kael before the PNGs land on the branch — uses the
# generated factory texture. The sprite is centred on the bone segment and
# stretched slightly past both joints so limbs never show gaps.
# Returns whether Kael's artist set is present (the head file is the
# canary): the chin collar (see _add_kael_collar) needs the same answer,
# so it is computed once here instead of re-checked there.
func _assign_part_textures() -> bool:
	var bones: Array[Bone2D] = []
	_collect_bones(_skeleton, bones)
	# The head file is the canary: if it is present, the whole artist set
	# is present and Kael uses it (neck and shoulders hidden, since the
	# head carries the scarf and the upper arm carries the shoulder cap).
	# If it is absent, Kael falls back to the factory for every bone,
	# neck and shoulders included, so the game still runs while the PNGs
	# are being uploaded (they arrive via web UI, not the connector).
	var kael_art := false
	if character_id == "kael":
		kael_art = _kael_texture_file(String(KAEL_BONE["head"]["file"])) != null
	for bone in bones:
		var bone_name := bone.name
		if not BONE_PART.has(bone_name):
			continue
		var sprite := _find_sprite(bone)
		if sprite == null:
			continue
		# No separate neck or shoulder art: hide those sprites for Kael
		# (the head's scarf and the upper arm's shoulder cap cover them).
		# Give them the factory texture anyway (and hide them) so the
		# "sprite has texture" validator check still passes; an invisible
		# sprite never renders, so the factory texture is never seen.
		if kael_art and bone_name in KAEL_HIDDEN_BONES:
			var part_hidden: StringName = BONE_PART[bone_name]
			sprite.texture = SilhouetteFactory.texture_for(part_hidden, character_id, accent_color)
			sprite.visible = false
			continue
		var part: StringName = BONE_PART[bone_name]
		var size: Vector2 = PART_SIZE[bone_name]
		# Kael's PNG wins when the file exists; otherwise the factory
		# texture is the fallback, so the game still runs while the PNGs
		# are being uploaded (they arrive via web UI, not the connector).
		var tex: Texture2D = null
		if kael_art and KAEL_BONE.has(bone_name):
			tex = _kael_texture_file(String(KAEL_BONE[bone_name]["file"]))
		if tex == null:
			sprite.texture = SilhouetteFactory.texture_for(part, character_id, accent_color)
			sprite.scale = Vector2(size.y / SilhouetteFactory.CANVAS_SIZE * JOINT_OVERLAP, size.x / SilhouetteFactory.CANVAS_SIZE)
			sprite.rotation = 0.0
		else:
			# The artist's parts are drawn at one consistent scale, so a
			# UNIFORM scale preserves the anatomy (no squash or stretch):
			# the primary dimension (texture width for long-axis-X limbs,
			# texture height for upright parts rotated onto the bone) maps
			# to the bone length, stretched slightly past both joints.
			sprite.texture = tex
			var cfg: Dictionary = KAEL_BONE[bone_name]
			var primary: String = String(cfg["primary"])
			var div: float = float(tex.get_width()) if primary == "w" else float(tex.get_height())
			var s: float = size.y / div * JOINT_OVERLAP
			sprite.scale = Vector2(s, s)
			sprite.rotation = float(cfg["rot"])
		sprite.position = Vector2(size.y * 0.5, 0.0)
		sprite.z_index = int(BONE_Z[bone_name])
	return kael_art


## Gives every bone sprite the damage-flash shader so a hit can flash the
## fighter white. Without a ShaderMaterial carrying the flash_strength
## uniform, DamageFlash finds nothing to flash and the target flash silently
## never plays in a real duel (the validators use a fixture shader, so they
## never caught it). The shader is a pass-through at rest, so the approved
## look is unchanged; the material is per-fighter so one fighter's flash
## never lights the other.
func _assign_damage_flash_material() -> void:
	_damage_flash_material = ShaderMaterial.new()
	_damage_flash_material.shader = DAMAGE_FLASH_SHADER
	var bones: Array[Bone2D] = []
	_collect_bones(_skeleton, bones)
	for bone in bones:
		var sprite := _find_sprite(bone)
		if sprite == null:
			continue
		if sprite.material == null:
			sprite.material = _damage_flash_material


# Adds Kael's chin collar: a code-drawn Polygon2D (dark navy, the art's
# silhouette colour) plus a thin cyan rim line along its top edge,
# parented to the neck bone so it rides the neck while the head bobs and
# turns on top of it. WHY a separate piece instead of moving the head:
# the head rest is already -2 px and closing the notch by translation
# alone would sink the head joint into the chest. WHY code, not a PNG:
# the piece is a simple flat shape, so no binary upload is needed.
# WHY z 1: above the torso (0) so it covers the torso top, below the
# head (2) so the jaw hides the collar's top edge. Only for Kael with
# the artist PNGs: the notch is an art gap, and the factory fallback
# (round head blob, capsule torso) has no such gap, so it stays untouched.
func _add_kael_collar(kael_art: bool) -> void:
	if not kael_art or character_id != "kael":
		return
	var neck := get_bone("neck")
	if neck == null:
		return
	var collar := Polygon2D.new()
	collar.name = "KaelCollar"
	collar.polygon = PackedVector2Array(KAEL_COLLAR_POINTS)
	collar.color = KAEL_COLLAR_COLOR
	collar.z_index = 1
	neck.add_child(collar)
	var rim := Line2D.new()
	rim.name = "KaelCollarRim"
	rim.points = PackedVector2Array(KAEL_COLLAR_RIM_POINTS)
	rim.default_color = KAEL_COLLAR_RIM_COLOR
	rim.width = KAEL_COLLAR_RIM_WIDTH
	rim.z_index = 1
	neck.add_child(rim)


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
