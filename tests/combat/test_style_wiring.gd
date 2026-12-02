# Wiring test: StyleRating inside the REAL combat flow.
# Run: godot --headless --path . -s tests/combat/test_style_wiring.gd
# Exit code 0 = all checks passed, 1 = at least one failed.
#
# What it proves, end to end with real production code (no doubles for
# the combat path):
#   - CombatManager.resolve_hit scores the attacker: varied clean hits
#     climb (3 x +10 -> SHARP!), a blocked hit costs 6, a parried hit
#     costs 6, and the per-fighter trackers stay separate.
#   - Idle decay runs through the manager's _process at the designed
#     3/s (one whole second flushed at a time — see
#     CombatManager._tick_style_idle for why).
#   - reset_style_rating and reset_fighter_state both restore STEADY.
#   - DuelManager feeds the label to the real CombatHud: after three
#     varied hits the HUD shows SHARP! next to the health bar, and a
#     round reset (start_match) puts it back to STEADY.
# The module's own unit checks live in tests/test_style_rating.gd.
extends SceneTree

# The two fighter scenes, attacker first (same as validate_combat).
const FIGHTER_SCENES := [
	"res://scenes/fighters/kael.tscn",
	"res://scenes/fighters/veil_guard.tscn",
]
const HUD_SCENE: PackedScene = preload("res://scenes/ui/combat_hud.tscn")
# Feet on the floor, 90 px apart — inside Vesper reach.
const ATTACKER_POS := Vector2(400, 0)
const DEFENDER_POS := Vector2(490, 0)
# Wall-clock caps for waits (the state machine runs on real time).
const WAIT_TIMEOUT_MSEC := 5000

var _manager: CombatManager = null
var _kael = null
var _guard = null
var _kael_ctrl = null
var _guard_ctrl = null
var _blocked_events := 0
var _parried_events := 0
var _checks := 0
var _passed := 0
var _failures: Array[String] = []


# Builds the floor, the two real fighters and the real combat manager,
# then runs the checks once the tree has settled.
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
	_kael = (load(FIGHTER_SCENES[0]) as PackedScene).instantiate()
	_guard = (load(FIGHTER_SCENES[1]) as PackedScene).instantiate()
	root.add_child(_kael)
	root.add_child(_guard)
	_kael_ctrl = _kael.get_node("FighterController")
	_guard_ctrl = _guard.get_node("FighterController")
	_manager = CombatManager.new()
	root.add_child(_manager)
	_manager.register_fighter(_kael_ctrl)
	_manager.register_fighter(_guard_ctrl)
	_manager.equip_weapon(_kael_ctrl, &"vesper_blade")
	_manager.equip_weapon(_guard_ctrl, &"vesper_blade")
	_manager.fighter_blocked.connect(_on_fighter_blocked)
	_manager.fighter_parried.connect(_on_fighter_parried)
	call_deferred("_run")


func _on_fighter_blocked(_fighter) -> void:
	_blocked_events += 1


func _on_fighter_parried(_fighter) -> void:
	_parried_events += 1


# One check: counts it, prints the result, records failures.
func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		_passed += 1
		print("[PASS] ", label)
	else:
		_failures.append(label)
		print("[FAIL] ", label)


# Runs every check in order, then exits with the verdict.
func _run() -> void:
	await process_frame
	await process_frame
	_reset_fighters()
	_check_fresh_state()
	await _check_varied_hits_climb()
	await _check_blocked_hit_costs()
	await _check_parried_hit_costs()
	await _check_idle_decay()
	await _check_hud_feed()
	_report()


# Prints the summary and exits 0 only when every check passed.
func _report() -> void:
	print("test_style_wiring: %d/%d passed" % [_passed, _checks])
	if not _failures.is_empty():
		for failure in _failures:
			print("  FAILED: ", failure)
	quit(0 if _failures.is_empty() else 1)


# Both fighters to their spots at full health, style reset too
# (reset_fighter_state resets the rating — see CombatManager).
func _reset_fighters() -> void:
	_kael.global_position = ATTACKER_POS
	_guard.global_position = DEFENDER_POS
	_kael_ctrl.face_direction(1)
	_guard_ctrl.face_direction(-1)
	_kael_ctrl.reset_stats()
	_guard_ctrl.reset_stats()
	_manager.reset_fighter_state(_kael_ctrl)
	_manager.reset_fighter_state(_guard_ctrl)
	_kael_ctrl.set_blocking(false)
	_guard_ctrl.set_blocking(false)


# True when both fighters' state machines are back to IDLE.
func _fighters_idle() -> bool:
	return _state_of(_kael_ctrl) == FighterStateMachine.State.IDLE and _state_of(_guard_ctrl) == FighterStateMachine.State.IDLE


# The state machine state for a fighter controller.
func _state_of(controller) -> int:
	var sm = controller.get_parent().get_node("FighterStateMachine")
	return int(sm.get("current_state"))


# Awaits frames until both fighters are idle (or the wall-clock cap
# hits). Returns true when they went idle.
func _wait_idle() -> bool:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < WAIT_TIMEOUT_MSEC:
		if _fighters_idle():
			return true
		await process_frame
	return _fighters_idle()


# Awaits frames until the defender holds the block pose (or the cap).
func _wait_block_pose() -> bool:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < WAIT_TIMEOUT_MSEC:
		if _state_of(_guard_ctrl) == FighterStateMachine.State.BLOCK:
			return true
		await process_frame
	return _state_of(_guard_ctrl) == FighterStateMachine.State.BLOCK


# Fresh state: both fighters start at 0 points, STEADY.
func _check_fresh_state() -> void:
	_check(_manager.get_style_points(_kael_ctrl) == 0, "fresh: attacker starts at 0 style points")
	_check(_manager.get_style_label(_kael_ctrl) == "STEADY", "fresh: attacker label is STEADY")
	_check(_manager.get_style_points(_guard_ctrl) == 0, "fresh: defender starts at 0 style points")
	_check(_manager.get_style_label(null) == "STEADY", "fresh: unknown fighter reads as STEADY")


# Three varied clean hits through the real resolve_hit: +10 each,
# 30 points, SHARP! — and the defender's own tracker stays at 0.
func _check_varied_hits_climb() -> void:
	_manager.resolve_hit(_kael_ctrl, _guard_ctrl, &"vesper_light_1")
	await process_frame
	await process_frame
	_check(_manager.get_style_points(_kael_ctrl) == 10, "varied hits: first hit scores +10")
	_manager.resolve_hit(_kael_ctrl, _guard_ctrl, &"vesper_light_2")
	await process_frame
	await process_frame
	_check(_manager.get_style_points(_kael_ctrl) == 20, "varied hits: second hit scores +10")
	_manager.resolve_hit(_kael_ctrl, _guard_ctrl, &"vesper_heavy")
	await process_frame
	await process_frame
	_check(_manager.get_style_points(_kael_ctrl) == 30, "varied hits: third hit scores +10 (30 total)")
	_check(_manager.get_style_label(_kael_ctrl) == "SHARP!", "varied hits: 30 points shows SHARP!")
	_check(_manager.get_style_points(_guard_ctrl) == 0, "varied hits: defender tracker stays at 0")


# A blocked hit costs 6 points and fires fighter_blocked. The check is
# relative (before - 6): the idle clock may have decayed a few points
# while the fighters settled back to idle.
func _check_blocked_hit_costs() -> void:
	await _wait_idle()
	_guard_ctrl.set_blocking(true)
	var posed := await _wait_block_pose()
	_check(posed, "blocked hit: defender holds the block pose")
	var before := _manager.get_style_points(_kael_ctrl)
	var blocked_before := _blocked_events
	_manager.resolve_hit(_kael_ctrl, _guard_ctrl, &"vesper_light_1")
	await process_frame
	_check(_manager.get_style_points(_kael_ctrl) == before - 6, "blocked hit: costs 6 points (%d -> %d)" % [before, _manager.get_style_points(_kael_ctrl)])
	_check(_blocked_events == blocked_before + 1, "blocked hit: fighter_blocked fired")
	_check(_manager.get_style_label(_kael_ctrl) == "STEADY", "blocked hit: label drops back to STEADY")
	_guard_ctrl.set_blocking(false)


# A parried hit costs 6 points and fires fighter_parried. The parry
# window is 0.12 s, so the hit is resolved in the same frame the parry
# starts — no await between play_parry and resolve_hit.
func _check_parried_hit_costs() -> void:
	await _wait_idle()
	var ok := _manager.play_parry(_guard_ctrl)
	_check(ok, "parried hit: defender can parry once idle")
	var before := _manager.get_style_points(_kael_ctrl)
	var parried_before := _parried_events
	_manager.resolve_hit(_kael_ctrl, _guard_ctrl, &"vesper_light_1")
	await process_frame
	_check(_manager.get_style_points(_kael_ctrl) == before - 6, "parried hit: costs 6 points (%d -> %d)" % [before, _manager.get_style_points(_kael_ctrl)])
	_check(_parried_events == parried_before + 1, "parried hit: fighter_parried fired")


# Idle decay through the manager's _process: one whole second flushes
# exactly 3 points (the designed 3/s rate). Waits in real time until
# the points drop, then checks the drop is exactly one flush.
func _check_idle_decay() -> void:
	var before := _manager.get_style_points(_kael_ctrl)
	_check(before > 0, "idle decay: points above 0 before the idle wait (%d)" % before)
	var start := Time.get_ticks_msec()
	var dropped := false
	while Time.get_ticks_msec() - start < WAIT_TIMEOUT_MSEC:
		if _manager.get_style_points(_kael_ctrl) < before:
			dropped = true
			break
		await process_frame
	_check(dropped, "idle decay: points drop after ~1 s with no hits")
	if dropped:
		_check(_manager.get_style_points(_kael_ctrl) == before - 3, "idle decay: one whole second decays exactly 3 points (%d -> %d)" % [before, _manager.get_style_points(_kael_ctrl)])


# Full chain with real production objects: DuelManager + real CombatHud.
# A round reset puts the rating back to STEADY, three varied hits push
# it to SHARP!, and the HUD shows SHARP! next to the health bar.
func _check_hud_feed() -> void:
	var duel := DuelManager.new()
	root.add_child(duel)
	var hud = HUD_SCENE.instantiate()
	hud.name = "CombatHud"
	root.add_child(hud)
	await process_frame
	duel.setup(_kael_ctrl, _guard_ctrl, _manager)
	# Same hookup the game-flow validator uses: the HUD is wired
	# directly because the duel was built in code, not from a scene.
	duel._hud = hud
	duel.start_match()
	_check(_manager.get_style_points(_kael_ctrl) == 0, "hud feed: round start resets the rating to 0")
	_manager.resolve_hit(_kael_ctrl, _guard_ctrl, &"vesper_light_1")
	await process_frame
	await process_frame
	_manager.resolve_hit(_kael_ctrl, _guard_ctrl, &"vesper_light_2")
	await process_frame
	await process_frame
	_manager.resolve_hit(_kael_ctrl, _guard_ctrl, &"vesper_heavy")
	await process_frame
	await process_frame
	duel.advance(0.016)
	_check(hud.get_style_label() == "SHARP!", "hud feed: HUD shows SHARP! after three varied hits (got '%s')" % hud.get_style_label())
	# A direct reset flows to the HUD on the next feed, and a full
	# combat reset restores 0 points as well.
	_manager.reset_style_rating(_kael_ctrl)
	duel.advance(0.016)
	_check(hud.get_style_label() == "STEADY", "hud feed: HUD back to STEADY after reset (got '%s')" % hud.get_style_label())
	_manager.resolve_hit(_kael_ctrl, _guard_ctrl, &"vesper_light_1")
	_manager.reset_fighter_state(_kael_ctrl)
	_check(_manager.get_style_points(_kael_ctrl) == 0, "hud feed: reset_fighter_state also resets the rating")
	duel.queue_free()
	hud.queue_free()
