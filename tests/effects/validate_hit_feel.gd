# Headless hit-feel validation — run with the local Godot binary:
#   godot --headless --path . --import
#   godot --headless --path . -s tests/effects/validate_hit_feel.gd
# Covers the hit-feel polish pass (game-feel skill tiers on top of the
# Package 4 contract bundles): every hit and death routes through one
# feedback(tier, pos) call; normal hit = medium, boss hit and kill = large;
# knockback slides and settles at exactly zero; squash springs back to
# exactly its rest scale; time scale returns to 1.0 after hit-stop and the
# shake settles to 0; the death signal plays no second bundle after the
# killing hit; shake strength and reduced flashing are honoured.
# Prints one [PASS]/[FAIL] line per check and exits 0 only when all pass.
extends SceneTree

# The manager scene and the real fighter scene (knockback and squash run
# against a real Kael, not a double).
const MANAGER_SCENE: PackedScene = preload("res://scenes/effects/combat_effects.tscn")
const KAEL_SCENE: PackedScene = preload("res://scenes/fighters/kael.tscn")
const FLASH_SHADER: Shader = preload("res://tests/effects/fixtures/flash_fixture.gdshader")

# Real-time waits: the hit-stop, shake and squash all run on the real clock,
# so the phase machine waits in real milliseconds, never in scaled frames.
const SETTLE_WAIT_MSEC: int = 700
const SQUASH_WAIT_MSEC: int = 500
# Frames to let the tree settle after adding nodes (their _ready runs on
# add_child, but the AnimationPlayer and state machine need one frame).
const SETTLE_FRAMES: int = 2

# Phases, in order (the death phase needs a fighter that has already taken
# a kill, so it runs after the knockback/squash phases).
const PH_SETUP := 0
const PH_TIERS := 1
const PH_TIMESCALE := 2
const PH_KNOCKBACK := 3
const PH_SQUASH := 4
const PH_DEATH := 5
const PH_SETTINGS := 6
const PH_DONE := 7

var _manager = null
var _camera: Camera2D = null
var _bus: CombatEventBus = null
var _kael: Node = null
var _kael_ctrl = null
var _flash_target: Sprite2D = null
var _flash_material: ShaderMaterial = null
# [category, position] per hit_effect_played emission, cleared per phase.
var _played: Array = []
var _checks: int = 0
var _passed: int = 0
var _phase: int = PH_SETUP
var _sub: int = 0
var _frames_left: int = 0
var _wait_until_msec: int = 0
# Real-time log for the time-scale proof (printed at the end of the phase).
var _time_scale_log: PackedStringArray = []
var _log_every_msec: int = 0
var _start_x: float = 0.0
var _base_scale: Vector2 = Vector2.ONE


# Adds the floor, the manager, a camera and one real Kael (controls off so
# it stands still); the first _process frames let their _ready finish
# before any phase asserts anything.
func _initialize() -> void:
	var floor_body := StaticBody2D.new()
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	var floor_shape := CollisionShape2D.new()
	var floor_rect := RectangleShape2D.new()
	floor_rect.size = Vector2(2000, 20)
	floor_shape.shape = floor_rect
	floor_shape.position = Vector2(640, 10)
	floor_body.add_child(floor_shape)
	root.add_child(floor_body)
	_camera = Camera2D.new()
	root.add_child(_camera)
	_manager = MANAGER_SCENE.instantiate()
	root.add_child(_manager)
	_manager.hit_effect_played.connect(_on_hit_effect_played)
	_bus = CombatEventBus.new()
	root.add_child(_bus)
	_manager.connect_event_bus(_bus)
	_kael = KAEL_SCENE.instantiate()
	_kael_ctrl = _kael.get_node("FighterController")
	_kael_ctrl.controls_enabled = false
	_kael.position = Vector2(400, 0)
	root.add_child(_kael)
	_flash_target = Sprite2D.new()
	_flash_target.texture = preload("res://assets/effects/weapon_sparks/glow_dot.png")
	_flash_material = ShaderMaterial.new()
	_flash_material.shader = FLASH_SHADER
	_flash_target.material = _flash_material
	root.add_child(_flash_target)
	_phase = PH_SETUP
	_sub = 0
	_frames_left = SETTLE_FRAMES


# Drives the phase machine; quits with the result when done.
func _process(_delta: float) -> bool:
	if _phase == PH_DONE:
		print("RESULT: %d/%d checks passed" % [_passed, _checks])
		quit(0 if _passed == _checks else 1)
		return true
	_advance_phase()
	return false


# One phase step per frame; waits are real-time (ticks), never scaled frames.
func _advance_phase() -> void:
	match _phase:
		PH_SETUP:
			# Two frames for _ready and the first physics step, then the
			# fighter is standing on the floor and the manager is live.
			# The camera and its registration wait for this phase: during
			# _initialize the nodes are not inside the tree yet, so
			# make_current errors and the manager's @onready children are
			# still null.
			_frames_left -= 1
			if _frames_left <= 0:
				_camera.make_current()
				_manager.register_camera(_camera)
				_check(_manager.hit_stop != null and _manager.camera_effects != null, "setup: manager children present")
				_check(_kael_ctrl.current_health == _kael_ctrl.max_health, "setup: fighter at full health")
				_phase = PH_TIERS
				_sub = 0
		PH_TIERS:
			_test_tiers()
			_phase = PH_TIMESCALE
			_sub = 0
			_wait_until_msec = 0
		PH_TIMESCALE:
			_test_timescale()
		PH_KNOCKBACK:
			_test_knockback()
		PH_SQUASH:
			_test_squash()
		PH_DEATH:
			_test_death()
		PH_SETTINGS:
			_test_settings()


# Records one played bundle for the phase's assertions.
func _on_hit_effect_played(category: StringName, at_position: Vector2) -> void:
	_played.append([category, at_position])


# One check: counts it, prints the result, and records a pass.
func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		_passed += 1
		print("[PASS] %s" % message)
	else:
		print("[FAIL] %s" % message)


# True when the value is within tolerance of the expected one.
func _check_near(actual: float, expected: float, tolerance: float, message: String) -> void:
	_check(absf(actual - expected) <= tolerance, "%s (got %s, want %s +/- %s)" % [message, actual, expected, tolerance])


# True once a real-time wait started with _wait_msec has elapsed.
func _wait_msec(msec: int) -> void:
	_wait_until_msec = Time.get_ticks_msec() + msec


# True when the wait started with _wait_msec has elapsed.
func _wait_done() -> bool:
	return Time.get_ticks_msec() >= _wait_until_msec


# --- Tier routing ------------------------------------------------------------

# feedback() maps tiers to bundles (medium -> light, large -> critical,
# fatal large -> kill), unknown categories are rejected, and an unknown tier
# falls back to the medium bundle instead of failing silently.
func _test_tiers() -> void:
	_manager.set_hit_feel_settings(1.0, false)
	_played.clear()
	_check(_manager.feedback(_manager.TIER_MEDIUM, Vector2(500, 300)), "tiers: medium feedback plays")
	_check(_played.size() == 1 and _played[0][0] == &"light", "tiers: medium plays the light bundle")
	_check_near(_manager.hit_stop.get_hit_stop_remaining(), 3.0 / 60.0, 0.0001, "tiers: medium hit-stop is 3 frames (0.05 s)")
	_manager.reset_all()
	_played.clear()
	_check(_manager.feedback(_manager.TIER_LARGE, Vector2(500, 300)), "tiers: large feedback plays")
	_check(_played.size() == 1 and _played[0][0] == &"critical", "tiers: large plays the critical bundle")
	_check_near(_manager.hit_stop.get_hit_stop_remaining(), 10.0 / 60.0, 0.0001, "tiers: large hit-stop is 10 frames")
	_manager.reset_all()
	_played.clear()
	_check(_manager.feedback(_manager.TIER_LARGE, Vector2(500, 300), Vector2.RIGHT, null, Color.WHITE, &"", true), "tiers: fatal large feedback plays")
	_check(_played.size() == 1 and _played[0][0] == &"kill", "tiers: fatal large plays the kill bundle")
	_manager.reset_all()
	_played.clear()
	_check(_manager.feedback(_manager.TIER_SMALL, Vector2(500, 300)), "tiers: small feedback plays")
	_check(_played.size() == 1 and _played[0][0] == &"block", "tiers: small plays the lightest bundle")
	_manager.reset_all()
	_played.clear()
	print("  (the next 'unknown hit category' error is expected)")
	_check(not _manager.feedback(_manager.TIER_MEDIUM, Vector2.ZERO, Vector2.RIGHT, null, Color.WHITE, &"mystery"), "tiers: unknown category is rejected")
	_check(_played.is_empty() and Engine.time_scale == 1.0, "tiers: unknown category plays nothing")
	_check(_manager.tier_for_category(&"light") == _manager.TIER_MEDIUM, "tiers: light maps to medium")
	_check(_manager.tier_for_category(&"critical") == _manager.TIER_LARGE, "tiers: critical maps to large")
	_check(_manager.tier_for_category(&"kill") == _manager.TIER_LARGE, "tiers: kill maps to large")
	_check(_manager.tier_for_category(&"heavy") == _manager.TIER_MEDIUM, "tiers: heavy maps to medium")
	_manager.reset_all()


# --- Time scale and shake settle ----------------------------------------------

# Two hits 30 ms apart (the skill's headless check): time scale is back to
# 1.0 after the longer stop, and the shake amplitude reaches exactly 0.
# The phase logs Engine.time_scale and the shake amplitude every 100 ms of
# real time, so the proof is measured, not asserted.
func _test_timescale() -> void:
	match _sub:
		0:
			_manager.set_hit_feel_settings(1.0, false)
			_played.clear()
			_manager.feedback(_manager.TIER_MEDIUM, Vector2(500, 300))
			_wait_msec(30)
			_sub = 1
		1:
			if not _wait_done():
				return
			_manager.feedback(_manager.TIER_LARGE, Vector2(500, 300))
			_time_scale_log.clear()
			_log_every_msec = Time.get_ticks_msec()
			_wait_msec(SETTLE_WAIT_MSEC)
			_sub = 2
		2:
			var now: int = Time.get_ticks_msec()
			if now >= _log_every_msec:
				_time_scale_log.append("t=%dms scale=%s shake=%s" % [now, Engine.time_scale, _manager.camera_effects.get_shake_amplitude()])
				_log_every_msec = now + 100
			if not _wait_done():
				return
			for line: String in _time_scale_log:
				print("  [LOG] %s" % line)
			_check(Engine.time_scale == 1.0, "timescale: back to 1.0 after overlapping stops")
			_check(not _manager.hit_stop.is_active(), "timescale: hit-stop controller idle after stops")
			_check(not _manager.camera_effects.is_shaking(), "timescale: shake finished")
			_check_near(_manager.camera_effects.get_shake_amplitude(), 0.0, 0.0001, "timescale: shake amplitude is exactly 0")
			_check(_camera.offset.is_equal_approx(Vector2.ZERO), "timescale: camera offset restored to zero")
			_check(_camera.zoom.is_equal_approx(Vector2.ONE), "timescale: camera zoom restored to 1.0")
			_manager.reset_all()
			_phase = PH_KNOCKBACK
			_sub = 0


# --- Knockback -----------------------------------------------------------------

# A medium hit shoves the real fighter at 200 px/s and the slide bleeds off
# to exactly zero; a large hit shoves harder (380 px/s) and travels further.
# The slide runs on the real physics loop (a hand-stepped _physics_process
# call does not move the body: move_and_slide uses the physics server's
# delta, not the passed one), so each phase waits real time instead.
func _test_knockback() -> void:
	match _sub:
		0:
			_manager.set_hit_feel_settings(1.0, false)
			_start_x = _kael.position.x
			_check(_kael_ctrl.is_knockback_settled(), "knockback: settled before the hit")
			_manager.feedback(_manager.TIER_MEDIUM, Vector2(500, 300), Vector2.RIGHT, _kael_ctrl)
			_check_near(_kael_ctrl.get_knockback_velocity().x, 200.0, 0.01, "knockback: medium shove is 200 px/s")
			_wait_msec(600)
			_sub = 1
		1:
			if not _wait_done():
				return
			_check(_kael_ctrl.is_knockback_settled(), "knockback: medium slide settles at exactly zero")
			_check(_kael_ctrl.get_knockback_velocity() == Vector2.ZERO, "knockback: velocity is exactly zero")
			var travelled: float = _kael.position.x - _start_x
			_check(travelled > 10.0 and travelled < 60.0, "knockback: medium slide travels %s px (a nudge, not a launch)" % travelled)
			_start_x = _kael.position.x
			_manager.feedback(_manager.TIER_LARGE, Vector2(500, 300), Vector2.RIGHT, _kael_ctrl)
			_check_near(_kael_ctrl.get_knockback_velocity().x, 380.0, 0.01, "knockback: large shove is 380 px/s")
			# The large hit also freezes (12 frames) and slows time (0.4x
			# for 0.6 s), so the 0.42 s slide needs ~1.3 s of real time.
			_wait_msec(1500)
			_sub = 2
		2:
			if not _wait_done():
				return
			_check(_kael_ctrl.is_knockback_settled(), "knockback: large slide settles at exactly zero")
			var travelled_large: float = _kael.position.x - _start_x
			_check(travelled_large > 40.0 and travelled_large < 140.0, "knockback: large slide travels %s px" % travelled_large)
			_manager.reset_all()
			_phase = PH_SQUASH
			_sub = 0


# --- Squash and stretch ---------------------------------------------------------

# A large hit stretches the SkeletonContainer and the spring-back tween
# returns it to exactly its rest scale; a retrigger mid-squash still ends
# at rest (the old tween is killed, never fought).
func _test_squash() -> void:
	var visual: Node2D = _kael.get_node("SkeletonContainer") as Node2D
	match _sub:
		0:
			_manager.set_hit_feel_settings(1.0, false)
			_base_scale = visual.scale
			_manager.feedback(_manager.TIER_LARGE, Vector2(500, 300), Vector2.RIGHT, _kael_ctrl)
			_check(not visual.scale.is_equal_approx(_base_scale), "squash: large hit stretches the visual")
			_check(visual.scale.x > _base_scale.x and visual.scale.y < _base_scale.y, "squash: stretch on x, squash on y")
			_wait_msec(SQUASH_WAIT_MSEC)
			_sub = 1
		1:
			if not _wait_done():
				return
			_check(visual.scale.is_equal_approx(_base_scale), "squash: scale returns to exactly its rest value")
			_manager.feedback(_manager.TIER_LARGE, Vector2(500, 300), Vector2.RIGHT, _kael_ctrl)
			_manager.feedback(_manager.TIER_LARGE, Vector2(500, 300), Vector2.RIGHT, _kael_ctrl)
			_wait_msec(SQUASH_WAIT_MSEC)
			_sub = 2
		2:
			if not _wait_done():
				return
			_check(visual.scale.is_equal_approx(_base_scale), "squash: retrigger still ends at rest scale")
			_manager.reset_all()
			_phase = PH_DEATH
			_sub = 0


# --- Death wiring -----------------------------------------------------------------

# The death signal never replays the kill bundle: after a killing hit the
# fighter_defeated handler runs only the physical extras (knockback
# refreshed, dust puffed). A defeat with no killing hit first still plays
# the full kill bundle, so a death that arrives on its own is not silent.
func _test_death() -> void:
	match _sub:
		0:
			_manager.set_hit_feel_settings(1.0, false)
			_played.clear()
			var hit := HitData.new()
			hit.hit_type = &"kill"
			hit.hit_position = Vector2(500, 300)
			hit.hit_direction = Vector2.RIGHT
			hit.weapon_id = &"vesper_blade"
			_bus.attack_connected.emit(_kael_ctrl, _kael_ctrl, hit)
			_check(_played.size() == 1 and _played[0][0] == &"kill", "death: killing hit plays the kill bundle")
			_check_near(_kael_ctrl.get_knockback_velocity().x, 380.0, 0.01, "death: killing hit shoves the fighter")
			_bus.fighter_defeated.emit(_kael_ctrl)
			_check(_played.size() == 1, "death: fighter_defeated plays no second bundle")
			_check_near(_kael_ctrl.get_knockback_velocity().x, 380.0, 0.01, "death: defeat refreshes the shove instead")
			_check(_manager.get_active_impact_count() >= 1, "death: defeat puffs ground dust")
			_manager.reset_all()
			_played.clear()
			# The kill dedupe window is 0.25 s of real time: wait it out, so
			# the lone defeat below is a fresh death, not the same kill.
			_wait_msec(300)
			_sub = 1
		1:
			if not _wait_done():
				return
			_bus.fighter_defeated.emit(_kael_ctrl)
			_check(_played.size() == 1 and _played[0][0] == &"kill", "death: defeat alone plays the kill bundle")
			_manager.reset_all()
			_phase = PH_SETTINGS
			_sub = 0


# --- Settings toggles ----------------------------------------------------------------

# Shake strength 0 kills the shake and the zoom punch; 0.5 halves the shake
# amplitude; reduced flashing drops the full-screen flash and dims the
# target flash to 0.35; GameSettings round-trips through the file.
func _test_settings() -> void:
	match _sub:
		0:
			_manager.set_hit_feel_settings(0.0, false)
			_manager.feedback(_manager.TIER_LARGE, Vector2(500, 300))
			_check(not _manager.camera_effects.is_shaking(), "settings: shake strength 0 means no shake")
			_check(_camera.zoom.is_equal_approx(Vector2.ONE), "settings: shake strength 0 means no zoom punch")
			_manager.reset_all()
			_manager.set_hit_feel_settings(0.5, false)
			_manager.feedback(_manager.TIER_LARGE, Vector2(500, 300))
			var amplitude: float = _manager.camera_effects.get_shake_amplitude()
			_check(amplitude > 3.0 and amplitude < 4.6, "settings: shake strength 0.5 halves the 9 px shake (got %s)" % amplitude)
			_manager.reset_all()
			_sub = 1
		1:
			_manager.set_hit_feel_settings(1.0, true)
			_check(_manager.is_reduced_flashing(), "settings: reduced flashing flag reads back")
			_manager.feedback(_manager.TIER_LARGE, Vector2(500, 300), Vector2.RIGHT, _flash_target)
			_check(not _manager.screen_flash.is_flashing(), "settings: reduced flashing drops the full-screen flash")
			_check_near(float(_flash_material.get_shader_parameter(&"flash_strength")), 0.35, 0.01, "settings: reduced flashing dims the target flash to 0.35")
			_manager.reset_all()
			_manager.set_hit_feel_settings(1.0, false)
			_manager.feedback(_manager.TIER_LARGE, Vector2(500, 300), Vector2.RIGHT, _flash_target)
			_check(_manager.screen_flash.is_flashing(), "settings: flashing back on shows the full-screen flash")
			_check_near(float(_flash_material.get_shader_parameter(&"flash_strength")), 1.0, 0.01, "settings: flashing back on restores full target strength")
			_manager.reset_all()
			_sub = 2
		2:
			GameSettings.set_hit_feel(0.5, true)
			_check_near(GameSettings.get_shake_strength(), 0.5, 0.0001, "settings: shake strength round-trips through the file")
			_check(GameSettings.is_reduced_flashing(), "settings: reduced flashing round-trips through the file")
			GameSettings.set_hit_feel(1.0, false)
			_manager.reload_hit_feel_settings()
			_check_near(_manager.get_shake_strength(), 1.0, 0.0001, "settings: manager reloads the saved toggles")
			_check(not _manager.is_reduced_flashing(), "settings: manager reloads reduced flashing off")
			_phase = PH_DONE
