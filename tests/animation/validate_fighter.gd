# Headless fighter validation — run with the local Godot binary:
#   godot --headless --path . -s tests/animation/validate_fighter.gd
# Contract reference: docs/FIGHTER_CONTRACT.md §16.
# Checks, per fighter (Kael, Ryka, Veil Guard): the scene loads; every
# required bone exists with no duplicates; thighs are children of root
# (contract §1.1); rest positions match the contract proportions; all
# three sockets exist and follow their bones; every required animation
# exists with the right duration; every sprite has a texture; facing
# works in both directions; weapon attachment holds during idle and
# reaver_heavy; vesper_light_1 carries all eight event methods.
# Prints one [PASS]/[FAIL] line per check and exits 0 only when all pass.
# Physics is disabled on the controllers during the run so the fighters
# stand still while the checks run.
extends SceneTree

# The three fighter scenes, in the order they are checked.
const FIGHTER_SCENES := [
	"res://scenes/fighters/kael.tscn",
	"res://scenes/fighters/ryka.tscn",
	"res://scenes/fighters/veil_guard.tscn",
]

# The 20 exact bone names (contract §2). No renaming, no duplicates.
const REQUIRED_BONES: Array[String] = [
	"root", "pelvis", "spine_lower", "spine_upper", "neck", "head",
	"shoulder_l", "upper_arm_l", "forearm_l", "hand_l",
	"shoulder_r", "upper_arm_r", "forearm_r", "hand_r",
	"thigh_l", "shin_l", "foot_l", "thigh_r", "shin_r", "foot_r",
]

# The eight event method names every attack clip must fire (contract §13).
const EVENT_METHODS: Array[String] = [
	"_event_attack_started", "_event_hitbox_enable", "_event_hitbox_disable",
	"_event_trail_enable", "_event_trail_disable", "_event_sound_whoosh",
	"_event_attack_recovery", "_event_attack_finished",
]

# Rest-pose origins, relative to each bone's parent (contract §4):
# pelvis at hip height (legs 43 + 38), spine 35 + 36, neck 9, head 28,
# shoulders at the top of the spine, arms hanging down, feet on y=0.
# Checked against each Bone2D's `rest` transform.
const REST_ORIGINS := {
	"pelvis": Vector2(0, -81),
	"spine_lower": Vector2(35, 0),
	"spine_upper": Vector2(36, 0),
	"neck": Vector2(36, 0),
	"head": Vector2(9, 0),
	"shoulder_l": Vector2(24, -16),
	"shoulder_r": Vector2(24, 16),
	"upper_arm_l": Vector2(0, 0),
	"upper_arm_r": Vector2(0, 0),
	"forearm_l": Vector2(31, 0),
	"forearm_r": Vector2(31, 0),
	"hand_l": Vector2(28, 0),
	"hand_r": Vector2(28, 0),
	"thigh_l": Vector2(-12, -81),
	"thigh_r": Vector2(12, -81),
	"shin_l": Vector2(43, 0),
	"shin_r": Vector2(43, 0),
	"foot_l": Vector2(38, 0),
	"foot_r": Vector2(38, 0),
}

# Kael-only rest overrides (2026-12-02 rear-boot fix): Kael's head joint
# sits 2 px BELOW the neck joint (Vector2(-2, 0)) instead of the base
# 9 px above it, so the head art meets the torso (scenes/fighters/
# kael.tscn overrides the base rest). The head art spans only 2.5 px
# below its joint while the torso art tops out 3.25 px above the neck
# joint, so at 9 px the head floated with a visible gap; at -2 px the
# chin and scarf tail meet the torso and Kael reads as one character.
# Ryka and Veil Guard keep the base rest, so this applies to Kael only.
const KAEL_REST_OVERRIDES := {
	"head": Vector2(-2, 0),
}

var _fighters: Array[Node] = []
# Swing tests started on one frame and checked on the next: the socket
# copies its bone in _process, so its position only reflects a new pose
# after a frame has ticked.
var _swing_tests: Array[Dictionary] = []
# Socket-follow tests recorded on frame 2 and checked on frame 4, with the
# swing tests: the socket only reflects the bone's rest pose once the bone
# globals have flushed (an extra frame now that the bones are actually
# posed at rest instead of sitting at the fighter origin).
var _socket_tests: Array[Dictionary] = []
var _frame: int = 0
var _checks: int = 0
var _passed: int = 0


# Instances the three fighters and freezes their physics (they must stand
# still while the checks run). _ready on each fighter already built its
# textures and animation clips by the time the first frame ticks.
func _initialize() -> void:
	for path in FIGHTER_SCENES:
		var packed: PackedScene = load(path) as PackedScene
		_check(packed != null, "load " + path)
		if packed == null:
			continue
		var fighter: Node = packed.instantiate()
		root.add_child(fighter)
		var controller: FighterController = fighter.get_node("FighterController")
		controller.set_physics_process(false)
		_fighters.append(fighter)


# Waits two frames (so socket _process has synced to the hand bones),
# runs every check, then waits until frame 3 to check the sockets and
# start the swing tests, and until frame 5 to check the swings.
# The socket-follow check runs on frame 3, not frame 2: the bone globals
# flush at the end of the frame the animation advanced in and the socket
# copies them in the next frame's _process, so on frame 2 the socket still
# holds the pre-rest pose (the bones were at the fighter origin until the
# rest pose was applied). It runs before the swing tests start, because
# once the heavy attack plays the hand moves too fast for a 2 px check.
# The swing check runs two frames after the attack starts, as before.
func _process(_delta: float) -> bool:
	_frame += 1
	if _frame < 2:
		return false
	if _frame == 2:
		for fighter in _fighters:
			_check_fighter(fighter)
		return false
	if _frame == 3:
		for test in _socket_tests:
			var socket: WeaponSocket = test["socket"]
			var bone: Bone2D = test["bone"]
			_check(socket.global_position.distance_to(bone.global_position) < 2.0, String(test["label"]) + ": socket follows bone " + String(test["socket_name"]))
		for fighter in _fighters:
			_start_swing_test(fighter)
		return false
	if _frame < 5:
		return false
	for test in _swing_tests:
		var socket: WeaponSocket = test["socket"]
		_check(socket.global_position.distance_to(test["idle_pos"] as Vector2) > 1.0, String(test["label"]) + ": socket moves with the swing")
	print("RESULT: %d/%d checks passed" % [_passed, _checks])
	quit(0 if _passed == _checks else 1)
	return true


# Runs every contract check for one fighter instance.
func _check_fighter(fighter: Node) -> void:
	var label: String = fighter.name
	var controller: FighterController = fighter.get_node("FighterController")
	var skeleton: Skeleton2D = fighter.get_node("SkeletonContainer/Skeleton2D")
	var player: AnimationPlayer = fighter.get_node("AnimationPlayer")
	# Bones: all 20 exist, each exactly once.
	var bone_nodes: Array[Bone2D] = []
	_collect_bones(skeleton, bone_nodes)
	for bone_name in REQUIRED_BONES:
		var count := 0
		for bone in bone_nodes:
			if bone.name == bone_name:
				count += 1
		_check(count == 1, label + ": bone exists and is unique " + bone_name)
	# Thighs are children of root, not pelvis (contract §1.1).
	var thigh_l: Bone2D = skeleton.find_child("thigh_l", true, false)
	var thigh_r: Bone2D = skeleton.find_child("thigh_r", true, false)
	_check(thigh_l != null and thigh_l.get_parent().name == "root", label + ": thigh_l under root")
	_check(thigh_r != null and thigh_r.get_parent().name == "root", label + ": thigh_r under root")
	# Rest origins match the contract proportions (relative to each parent).
	for bone_name: String in REST_ORIGINS.keys():
		var bone: Bone2D = skeleton.find_child(bone_name, true, false)
		var want_pos: Vector2 = REST_ORIGINS[bone_name]
		# Kael-only rest override (see KAEL_REST_OVERRIDES): Kael's head
		# joint sits lower so the head art meets the torso.
		if label == "Kael" and KAEL_REST_OVERRIDES.has(bone_name):
			want_pos = KAEL_REST_OVERRIDES[bone_name]
		_check(bone != null and bone.rest.origin.distance_to(want_pos) < 1.0, label + ": rest origin " + bone_name)
	# Sockets exist and follow their hand bones. Existence is checked now;
	# the follow distance is recorded and checked on frame 3 (see
	# _process): the socket only reflects the bone's rest pose once the
	# bone globals have flushed, an extra frame now that the bones are
	# posed at rest instead of sitting at the fighter origin.
	for socket_name in ["WeaponSocket_R", "WeaponSocket_L", "WeaponSocket_SecondaryGrip"]:
		var socket: WeaponSocket = controller.get_socket(socket_name)
		_check(socket != null, label + ": socket exists " + socket_name)
		if socket == null:
			continue
		var bone_name := "hand_l" if socket_name != "WeaponSocket_R" else "hand_r"
		var bone: Bone2D = skeleton.find_child(bone_name, true, false)
		_socket_tests.append({"label": label, "socket": socket, "bone": bone, "socket_name": socket_name})
	# Animations: every clip exists with the contract duration.
	for anim_name: StringName in FighterAnimationData.CLIPS.keys():
		_check(player.has_animation(anim_name), label + ": animation exists " + anim_name)
		if player.has_animation(anim_name):
			var got: float = player.get_animation(anim_name).length
			var want: float = FighterAnimationData.get_duration(anim_name)
			_check(absf(got - want) < 0.01, label + ": duration " + anim_name)
	# Every sprite has a texture (assigned at runtime by the controller).
	for bone in bone_nodes:
		for child in bone.get_children():
			if child is Sprite2D:
				_check((child as Sprite2D).texture != null, label + ": sprite has texture " + bone.name)
	# Facing works both ways; the physics body is never negatively scaled.
	controller.face_direction(-1)
	var container: Node2D = fighter.get_node("SkeletonContainer")
	_check(container.scale.x == -1.0, label + ": faces left (container -1)")
	_check(fighter.scale.x == 1.0, label + ": body never mirrored")
	controller.face_direction(1)
	_check(container.scale.x == 1.0, label + ": faces right (container 1)")
	# Round 4 blade/dummy rule: the Vesper Blade visual is Kael's only.
	# Kael carries it (when the PNG is in this checkout); Veil Guard and
	# Ryka carry no Kael blade. Veil Guard is a temporary dummy, so it
	# also carries a "TEMP DUMMY" tag above its head (see
	# FighterController._add_temporary_dummy_label). Checked here, before
	# the swing test attaches its own test blade to WeaponSocket_R.
	var socket_r: WeaponSocket = controller.get_socket("WeaponSocket_R")
	var blade_visual: Node = socket_r.get_node_or_null("VesperBladeVisual") if socket_r != null else null
	if controller.character_id == "kael" and ResourceLoader.exists("res://assets/characters/kael/kael_blade_front.png"):
		_check(blade_visual != null, label + ": Kael carries the Vesper Blade visual")
	else:
		_check(blade_visual == null, label + ": no Kael blade visual on " + controller.character_id)
	var dummy_label: Label = fighter.get_node_or_null("DummyLabel") as Label
	if controller.character_id == "veil_guard":
		_check(dummy_label != null and dummy_label.text == "TEMP DUMMY", label + ": Veil Guard marked TEMP DUMMY")
	else:
		_check(dummy_label == null, label + ": no dummy tag on " + controller.character_id)
	# The swing test starts on frame 3 (see _process), after the socket
	# check, so the heavy attack does not move the hand before the socket
	# has been checked against its bone.


# Starts the swing test for one fighter: attaches a test blade, records
# the socket's idle position, then jumps into the heavy attack. The swing
# check itself runs on frame 5 (see _process): the socket copies its bone
# in _process, so it needs a frame to follow the pose.
func _start_swing_test(fighter: Node) -> void:
	var label: String = fighter.name
	var controller: FighterController = fighter.get_node("FighterController")
	var player: AnimationPlayer = fighter.get_node("AnimationPlayer")
	var socket_r: WeaponSocket = controller.get_socket("WeaponSocket_R")
	var blade := Node2D.new()
	blade.name = "test_blade"
	_check(socket_r.attach_weapon(blade), label + ": weapon attaches")
	var second := Node2D.new()
	_check(not socket_r.attach_weapon(second), label + ": second weapon refused")
	player.play(FighterAnimationData.Anim.IDLE)
	player.advance(0.3)
	_check(blade.get_parent() == socket_r, label + ": weapon held during idle")
	var idle_pos: Vector2 = socket_r.global_position
	player.play(FighterAnimationData.Anim.REAVER_HEAVY)
	player.advance(0.5)
	_check(blade.get_parent() == socket_r, label + ": weapon held during reaver_heavy")
	_swing_tests.append({"label": label, "socket": socket_r, "idle_pos": idle_pos})
	socket_r.detach_weapon()
	# Attack events: vesper_light_1 carries all eight event methods.
	var attack_anim: Animation = player.get_animation(FighterAnimationData.Anim.VESPER_LIGHT_1)
	var methods: Array[String] = []
	for track in range(attack_anim.get_track_count()):
		if attack_anim.track_get_type(track) == Animation.TYPE_METHOD:
			for key in range(attack_anim.track_get_key_count(track)):
				var value: Dictionary = attack_anim.track_get_key_value(track, key)
				methods.append(String(value["method"]))
	for method in EVENT_METHODS:
		_check(methods.has(method), label + ": event method " + method)


# Collects every Bone2D under a node, in tree order.
func _collect_bones(node: Node, out: Array[Bone2D]) -> void:
	for child in node.get_children():
		if child is Bone2D:
			out.append(child)
		_collect_bones(child, out)


# Records one check result and prints it. Counts toward the exit code.
func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		_passed += 1
		print("[PASS] " + label)
	else:
		print("[FAIL] " + label)
