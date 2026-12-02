# Headless arena mount validation — run with the local Godot binary:
#   godot --headless --path . -s tests/arenas/validate_arena_mount.gd
# Proves BrokenSanctumArena.mount_fighter lands a fighter at the spawn
# point in WORLD space. get_spawn_position returns a global position, but
# the fighter is parented to FighterContainer at (640, 560), so assigning
# the global position as the fighter's local position double-counts the
# container offset: stage centre (640, 560) would land at (1280, 1120),
# off the floor. Mounts one real fighter per slot (0 = left spawn,
# 1 = right spawn, 2 = stage centre) and asserts each fighter's GLOBAL
# position equals the spawn position (within 0.01 px).
# The assertion runs in the same frame as the mount: the fighter's
# gravity runs on the physics tick, so reading later would measure the
# fall instead of the mount.
# Prints one [PASS]/[FAIL] line per check and exits 0 only when all pass.
extends SceneTree

const ARENA_SCENE := "res://scenes/arenas/broken_sanctum.tscn"
const FIGHTER_SCENES := [
	"res://scenes/fighters/kael.tscn",
	"res://scenes/fighters/ryka.tscn",
	"res://scenes/fighters/veil_guard.tscn",
]

var _arena: BrokenSanctumArena
var _fighters: Array[Node] = []
var _frame: int = 0
var _checks: int = 0
var _passed: int = 0


# Instances the arena and the three fighters (unmounted). The mounts and
# assertions run on frame 2, once the scene tree has settled.
func _initialize() -> void:
	var packed: PackedScene = load(ARENA_SCENE) as PackedScene
	_check(packed != null, "load " + ARENA_SCENE)
	if packed == null:
		_finish()
		return
	_arena = packed.instantiate() as BrokenSanctumArena
	root.add_child(_arena)
	_check(_arena != null, "arena is BrokenSanctumArena")
	for path in FIGHTER_SCENES:
		var fpacked: PackedScene = load(path) as PackedScene
		_check(fpacked != null, "load " + path)
		if fpacked == null:
			continue
		_fighters.append(fpacked.instantiate())


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame < 2:
		return false
	# The container offset is what the bug double-counts; pin it down so
	# a future move of the container cannot silently change the test.
	var container: Node2D = _arena.get_node("FighterContainer")
	_check(container != null and container.position == Vector2(640, 560), "FighterContainer at (640, 560)")
	for i in _fighters.size():
		var fighter: Node2D = _fighters[i]
		_arena.mount_fighter(fighter, i)
		var want: Vector2 = _arena.get_spawn_position(i)
		_check(fighter.get_parent() == container, "%s: parented to FighterContainer" % fighter.name)
		_check(fighter.global_position.distance_to(want) < 0.01, "%s: slot %d global position == spawn %s (got %s)" % [fighter.name, i, want, fighter.global_position])
		_check(fighter.global_position.distance_to(want + Vector2(640, 560)) > 1.0, "%s: slot %d global position is NOT the doubled offset" % [fighter.name, i])
	_finish()
	return true


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		_passed += 1
		print("[PASS] " + label)
	else:
		print("[FAIL] " + label)


func _finish() -> void:
	print("RESULT: %d/%d checks passed" % [_passed, _checks])
	quit(0 if _passed == _checks else 1)
