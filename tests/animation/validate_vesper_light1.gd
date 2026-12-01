# Headless vesper_light_1 validation — run with the local Godot binary:
#   godot --headless --path . -s tests/animation/validate_vesper_light1.gd
# Regression test for the builder empty-dict bug: the builder used to carry
# the last key forward on an empty {} rot dict, which froze vesper_light_1
# in its strike pose from t=0.35 to its final {} key at t=0.75, so t=0.55
# rendered pixel-identical to t=0.35. An empty rot dict must now return
# every bone to rest, so the clip recovers after the strike.
# Checks, per fighter (Kael, Ryka, Veil Guard): the rebuilt clip's rotation
# tracks hold the strike value at t=0.35 and 0.0 at t=0.75; playing the clip
# gives different bone rotations at t=0.35 and t=0.55 and rest at t=0.75.
# Also guards the fix's scope: vesper_heavy's partial t=0.90 key still
# carries the strike value forward for the bones it omits, and idle's
# mid-loop {} key at t=1.00 returns to rest.
# Prints one [PASS]/[FAIL] line per check and exits 0 only when all pass.
extends SceneTree

# The three fighter scenes, in the order they are checked.
const FIGHTER_SCENES := [
	"res://scenes/fighters/kael.tscn",
	"res://scenes/fighters/ryka.tscn",
	"res://scenes/fighters/veil_guard.tscn",
]

# Strike bones sampled while the clip plays, with their t=0.35 values.
const STRIKE_BONES := {
	"upper_arm_r": -1.70,
	"spine_upper": 0.28,
}

var _fighters: Array[Node] = []
var _frame: int = 0
var _checks: int = 0
var _passed: int = 0


# Instances the three fighters and freezes their physics (they must stand
# still while the checks run). _ready on each fighter already built its
# animation clips by the time the first frame ticks.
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


# Waits two frames (so _ready has built the clips), runs every check,
# then quits with the result.
func _process(_delta: float) -> bool:
	_frame += 1
	if _frame < 2:
		return false
	for fighter in _fighters:
		_check_fighter(fighter)
	print("RESULT: %d/%d checks passed" % [_passed, _checks])
	quit(0 if _passed == _checks else 1)
	return true


# Runs every vesper_light_1 check for one fighter instance.
func _check_fighter(fighter: Node) -> void:
	var label: String = fighter.name
	var player: AnimationPlayer = fighter.get_node("AnimationPlayer")
	var skeleton: Skeleton2D = fighter.get_node("SkeletonContainer/Skeleton2D")
	var light1: Animation = player.get_animation(FighterAnimationData.Anim.VESPER_LIGHT_1)
	_check(light1 != null, label + ": vesper_light_1 exists")
	if light1 == null:
		return
	# Track keys: the strike pose is written at t=0.35 and the final {}
	# key returns every strike bone to rest at t=0.75.
	for bone_name: String in STRIKE_BONES.keys():
		var strike: float = STRIKE_BONES[bone_name]
		_check(_track_key(light1, bone_name, 0.35, strike), label + ": vesper_light_1 %s key 0.35 = %.2f" % [bone_name, strike])
		_check(_track_key(light1, bone_name, 0.75, 0.0), label + ": vesper_light_1 %s key 0.75 = rest" % bone_name)
	# Playback: the live pose at t=0.55 must differ from the strike pose
	# at t=0.35 (the bug froze them identical) and be back at rest by
	# t=0.75. advance() steps from the current position, so the three
	# samples are taken at 0.35, then +0.20, then +0.20.
	player.play(FighterAnimationData.Anim.VESPER_LIGHT_1)
	player.advance(0.35)
	var rot35 := _bone_rot(skeleton, "upper_arm_r")
	var spine35 := _bone_rot(skeleton, "spine_upper")
	player.advance(0.20)
	var rot55 := _bone_rot(skeleton, "upper_arm_r")
	var spine55 := _bone_rot(skeleton, "spine_upper")
	_check(absf(rot35 - rot55) > 0.1, label + ": t=0.35 vs t=0.55 differ (upper_arm_r %.2f -> %.2f)" % [rot35, rot55])
	_check(absf(spine35 - spine55) > 0.05, label + ": t=0.35 vs t=0.55 differ (spine_upper %.2f -> %.2f)" % [spine35, spine55])
	player.advance(0.20)
	var rot75 := _bone_rot(skeleton, "upper_arm_r")
	var spine75 := _bone_rot(skeleton, "spine_upper")
	_check(absf(rot75) < 0.01, label + ": back to rest at t=0.75 (upper_arm_r %.2f)" % rot75)
	_check(absf(spine75) < 0.01, label + ": back to rest at t=0.75 (spine_upper %.2f)" % spine75)
	# Scope guard: vesper_heavy's partial t=0.90 key omits thigh_l, so
	# that bone must still carry its t=0.62 strike value (-0.35) forward
	# — only empty dicts reset, non-empty ones still carry omissions.
	var heavy: Animation = player.get_animation(FighterAnimationData.Anim.VESPER_HEAVY)
	_check(heavy != null, label + ": vesper_heavy exists")
	if heavy != null:
		_check(_track_key(heavy, "thigh_l", 0.90, -0.35), label + ": vesper_heavy thigh_l key 0.90 still carries strike -0.35")
		_check(_track_key(heavy, "upper_arm_r", 1.33, 0.0), label + ": vesper_heavy upper_arm_r key 1.33 = rest")
	# Idle's mid-loop {} key at t=1.00 returns to rest instead of
	# holding the t=0.50 pose flat through the middle of the loop.
	var idle: Animation = player.get_animation(FighterAnimationData.Anim.IDLE)
	_check(idle != null, label + ": idle exists")
	if idle != null:
		_check(_track_key(idle, "spine_upper", 1.00, 0.0), label + ": idle spine_upper key 1.00 = rest")


# True when the bone's rotation track in the clip holds `want` at `time`
# (within float tolerance). Returns false when the track or key is missing.
func _track_key(anim: Animation, bone_name: String, time: float, want: float) -> bool:
	for track in range(anim.get_track_count()):
		if anim.track_get_type(track) != Animation.TYPE_VALUE:
			continue
		var path := String(anim.track_get_path(track))
		if not path.ends_with("/" + bone_name + ":rotation"):
			continue
		for key in range(anim.track_get_key_count(track)):
			if absf(anim.track_get_key_time(track, key) - time) < 0.001:
				return absf(float(anim.track_get_key_value(track, key)) - want) < 0.01
	return false


# The live rotation of one bone, as the AnimationPlayer leaves it after
# advance(). Bone2D has no find_bone/get_bone_name in Godot 4.7, so the
# bone is found with find_child, the same lookup the fighter validator
# uses.
func _bone_rot(skeleton: Skeleton2D, bone_name: String) -> float:
	var bone: Bone2D = skeleton.find_child(bone_name, true, false)
	if bone == null:
		return 0.0
	return bone.rotation


# Records one check result and prints it. Counts toward the exit code.
func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		_passed += 1
		print("[PASS] " + label)
	else:
		print("[FAIL] " + label)
