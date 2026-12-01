# Headless combat validation — run with the local Godot binary:
#   godot --headless --path . -s tests/combat/validate_combat.gd
# Contract reference: COMBAT-CONTRACT.md §0/§3 and docs/COMBAT_SPEC.md.
# Two parts: pure unit tests (damage formula, weapons, attack timing,
# combo, stamina, guard, parry, interface) run synchronously in
# _initialize, and real-fighter integration tests (Kael vs Veil Guard,
# real scenes, real AnimationPlayer clips) run as a phase machine in
# _process. Prints one [PASS]/[FAIL] line per check and exits 0 only
# when all pass.
# Workdir note: this runner needs Package 1's files (scripts/fighter/,
# scenes/fighters/, assets/characters/) overlaid on the main scaffold —
# the Package 3 workdir carries that overlay for testing only. Nothing
# in the overlay is pushed by Package 3 (its push lists only the
# allowed paths: scripts/combat/, scripts/weapons/, tests/combat/,
# docs/COMBAT_SPEC.md).
extends SceneTree

# The two fighter scenes, attacker first.
const FIGHTER_SCENES := [
	"res://scenes/fighters/kael.tscn",
	"res://scenes/fighters/veil_guard.tscn",
]
# Base positions (feet on the floor, 90 px apart — inside Vesper reach).
const ATTACKER_POS := Vector2(400, 0)
const DEFENDER_POS := Vector2(490, 0)
# Close positions for the Twin Fangs reach test (70 px, inside reach 80).
const CLOSE_DEFENDER_POS := Vector2(470, 0)
# Per-phase timeout in seconds of accumulated time.
const PHASE_TIMEOUT := 3.0
# Settle timeout (waiting for both fighters to return to IDLE).
const SETTLE_TIMEOUT := 2.0

# Integration phases, in order (KILL is last among the fighter phases —
# DEATH is terminal, so no fighter phase runs after it).
const PH_LIGHT := 0
const PH_NODUP := 1
const PH_HEAVY := 2
const PH_BLOCK := 3
const PH_PARRY := 4
const PH_COMBO := 5
const PH_STAMINA := 6
const PH_WEAPONS := 7
const PH_REGEN := 8
const PH_KILL := 9
const PH_FINAL := 10
const PH_DONE := 11

var _manager: CombatManager = null
var _kael: Node = null
var _guard: Node = null
var _kael_ctrl = null
var _guard_ctrl = null
# Recorded manager signals: [name, args...]. Cleared per phase.
var _events: Array = []
# How many attack_connected events reached the internal event bus.
var _bus_connected: int = 0
# Test-controlled blocking flag for the GuardManager unit test.
var _test_blocking: bool = false

var _checks: int = 0
var _passed: int = 0
var _phase: int = PH_LIGHT
var _sub: int = 0
var _t: float = 0.0
var _parry_done: bool = false
# True until the deferred crit unit test has run (first frame).
var _crit_test_pending: bool = false


# Sets up the floor, the two fighters (physics off for the unit tests),
# the combat manager, and the signal recording; runs every unit test;
# then turns physics back on for the integration phases.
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
	# Physics off during the unit tests: no gravity, no stamina regen,
	# no state-machine updates to disturb the assertions.
	_kael_ctrl.set_physics_process(false)
	_guard_ctrl.set_physics_process(false)
	_manager = CombatManager.new()
	root.add_child(_manager)
	_manager.register_fighter(_kael_ctrl)
	_manager.register_fighter(_guard_ctrl)
	_manager.attack_started.connect(_on_manager_attack_started)
	_manager.attack_connected.connect(_on_manager_attack_connected)
	_manager.fighter_damaged.connect(_on_manager_fighter_damaged)
	_manager.fighter_blocked.connect(_on_manager_fighter_blocked)
	_manager.fighter_parried.connect(_on_manager_fighter_parried)
	_manager.fighter_defeated.connect(_on_manager_fighter_defeated)
	_manager.event_bus.attack_connected.connect(_on_bus_attack_connected)
	# The fighter's attack_finished emits only the attack id; the
	# fighter is bound so the handler can tell whose attack finished.
	_kael_ctrl.attack_finished.connect(_on_fighter_attack_finished.bind(_kael_ctrl))
	_guard_ctrl.attack_finished.connect(_on_fighter_attack_finished.bind(_guard_ctrl))
	_test_damage()
	_test_weapons()
	_test_attack_data()
	_test_combo()
	_test_stamina()
	_test_guard()
	_test_parry()
	# The crit test runs on the first frame, not here: resolve_hit plays
	# a hit reaction through the state machine, whose _controller is
	# wired in FighterController._ready — and _ready has not run yet
	# during SceneTree._initialize (calling it here errors with
	# "play_animation in base Nil"). The flag is consumed in _process.
	_crit_test_pending = true
	_test_interface()
	# Physics back on: the integration phases need the real loop
	# (state machine, gravity, AnimationPlayer, hitbox overlaps).
	_kael_ctrl.set_physics_process(true)
	_guard_ctrl.set_physics_process(true)
	_phase = PH_LIGHT
	_sub = 0
	_t = 0.0


# Drives the integration phase machine; quits with the result when done.
func _process(delta: float) -> bool:
	if _crit_test_pending:
		_crit_test_pending = false
		_test_critical()
	if _phase == PH_DONE:
		print("RESULT: %d/%d checks passed" % [_passed, _checks])
		quit(0 if _passed == _checks else 1)
		return true
	_advance_phase(delta)
	return false


# --- Unit tests ------------------------------------------------------------

# The damage formula (COMBAT-CONTRACT.md §0), including the contract
# example: Kael, Vesper Blade, heavy, critical = 270.
func _test_damage() -> void:
	_check(DamageCalculator.calculate_damage(100.0, 1.0, 1.8, 1.5, 1.0) == 270, "damage: contract example 100x1.0x1.8x1.5x1.0 = 270")
	_check(DamageCalculator.calculate_damage(100.0, 1.0, 1.0, 1.0, 1.0) == 100, "damage: light unmodified = 100")
	_check(DamageCalculator.calculate_damage(100.0, 0.65, 1.0, 1.0, 1.0) == 65, "damage: twin fangs 0.65x = 65")
	_check(DamageCalculator.calculate_damage(100.0, 1.55, 1.0, 1.0, 1.0) == 155, "damage: iron reaver 1.55x = 155")
	_check(DamageCalculator.calculate_damage(100.0, 1.0, 1.0, 1.0, 0.25) == 25, "damage: blocked = 25% = 25")
	_check(DamageCalculator.calculate_damage(99.0, 0.65, 1.0, 1.0, 1.0) == 64, "damage: 99x0.65 rounds to 64")
	_check(DamageCalculator.calculate_damage(0.0, 1.0, 1.8, 1.5, 1.0) == 0, "damage: zero base = 0")
	_check(DamageCalculator.calculate_damage(-50.0, 1.0, 1.0, 1.0, 1.0) == 0, "damage: negative base clamps to 0")
	_check(DamageCalculator.is_heavy_attack(&"vesper_heavy"), "damage: vesper_heavy is heavy")
	_check(not DamageCalculator.is_heavy_attack(&"vesper_light_1"), "damage: vesper_light_1 is not heavy")
	_check(DamageCalculator.is_light_attack(&"twin_light_2"), "damage: twin_light_2 is light")
	_check(DamageCalculator.hit_type_for(false, false, false, false) == &"light", "damage: hit type light")
	_check(DamageCalculator.hit_type_for(true, false, false, false) == &"heavy", "damage: hit type heavy")
	_check(DamageCalculator.hit_type_for(false, true, false, false) == &"critical", "damage: hit type critical")
	_check(DamageCalculator.hit_type_for(false, false, true, false) == &"block", "damage: hit type block")
	_check(DamageCalculator.hit_type_for(false, false, false, true) == &"parry", "damage: hit type parry")


# The three weapons and the weapon controller.
func _test_weapons() -> void:
	var vesper := WeaponData.vesper_blade()
	_check(vesper.damage_multiplier == 1.0 and vesper.reach == 105.0, "weapons: vesper 1.00x, reach 105")
	_check(vesper.stamina_cost_light == 12.0 and vesper.stamina_cost_heavy == 25.0, "weapons: vesper stamina 12/25")
	_check(vesper.light_attacks == [&"vesper_light_1", &"vesper_light_2"] and vesper.heavy_attacks == [&"vesper_heavy"], "weapons: vesper attack lists")
	var twin := WeaponData.twin_fangs()
	_check(twin.damage_multiplier == 0.65 and twin.reach == 80.0, "weapons: twin 0.65x, reach 80")
	_check(twin.attack_speed == 1.25 and twin.recovery_multiplier == 0.85, "weapons: twin fast, quick recovery")
	var reaver := WeaponData.iron_reaver()
	_check(reaver.damage_multiplier == 1.55 and reaver.reach == 130.0, "weapons: reaver 1.55x, reach 130")
	_check(reaver.attack_speed == 0.8 and reaver.recovery_multiplier == 1.3, "weapons: reaver slow, long recovery")
	_check(reaver.guard_damage == 25.0 and vesper.guard_damage == 15.0, "weapons: guard damage reaver 25, vesper 15")
	_check(WeaponData.get_weapon(&"nope") == null, "weapons: unknown id returns null, no fallback")
	_check(WeaponData.all_weapons().size() == 3, "weapons: three weapons total")
	_check(vesper.has_attack(&"vesper_light_2") and not vesper.has_attack(&"twin_light_1"), "weapons: has_attack per weapon")
	_check(vesper.stamina_cost_for(&"vesper_heavy") == 25.0, "weapons: stamina cost for heavy")
	var controller := WeaponController.new()
	_check(controller.equip(_kael_ctrl, &"twin_fangs"), "weapons: equip twin fangs")
	_check(controller.get_weapon_id(_kael_ctrl) == &"twin_fangs", "weapons: equipped id reads back")
	_check(controller.get_weapon(_kael_ctrl).damage_multiplier == 0.65, "weapons: equipped weapon data")
	_check(not controller.equip(_kael_ctrl, &"nope"), "weapons: equip unknown refused")
	_check(controller.get_weapon_id(_kael_ctrl) == &"twin_fangs", "weapons: refused equip keeps old weapon")
	var twin_sockets := controller.get_sockets_for_weapon(&"twin_fangs")
	_check(twin_sockets.has("right") and twin_sockets.has("left"), "weapons: twin uses both hand sockets")
	var reaver_sockets := controller.get_sockets_for_weapon(&"iron_reaver")
	_check(reaver_sockets.has("main") and reaver_sockets.has("grip"), "weapons: reaver uses main + secondary grip")
	_check(controller.active_sockets_for_attack(&"twin_light_2") == ["WeaponSocket_L"], "weapons: twin light 2 is the left blade")
	_check(controller.active_sockets_for_attack(&"twin_heavy").size() == 2, "weapons: twin heavy uses both blades")


# Attack durations, phases and chains (contract §12).
func _test_attack_data() -> void:
	var durations := {&"vesper_light_1": 0.75, &"vesper_light_2": 0.83, &"vesper_heavy": 1.33, &"twin_light_1": 0.58, &"twin_light_2": 0.58, &"twin_heavy": 1.00, &"reaver_light": 0.92, &"reaver_heavy": 1.50}
	for attack_id in durations:
		_check(is_equal_approx(AttackData.get_duration(attack_id), float(durations[attack_id])), "attack data: duration %s = %s" % [attack_id, durations[attack_id]])
	var pinned := AttackData.get_phases(&"vesper_light_1")
	_check(is_equal_approx(float(pinned["ant_end"]), 0.20) and is_equal_approx(float(pinned["act_end"]), 0.35), "attack data: vesper light 1 pinned 0.20/0.35")
	var twin_phases := AttackData.get_phases(&"twin_light_1")
	_check(abs(float(twin_phases["ant_end"]) - 0.58 * 0.27) < 0.002 and abs(float(twin_phases["act_end"]) - 0.58 * 0.47) < 0.002, "attack data: twin light 1 proportional 27%/47%")
	_check(AttackData.is_heavy(&"reaver_heavy") and not AttackData.is_heavy(&"reaver_light"), "attack data: heavy detection")
	_check(AttackData.weapon_for_attack(&"vesper_light_2") == &"vesper_blade", "attack data: vesper_light_2 belongs to vesper")
	_check(AttackData.weapon_for_attack(&"twin_heavy") == &"twin_fangs", "attack data: twin_heavy belongs to twin fangs")
	_check(AttackData.weapon_for_attack(&"reaver_light") == &"iron_reaver", "attack data: reaver_light belongs to reaver")
	_check(AttackData.weapon_for_attack(&"idle") == &"", "attack data: idle belongs to no weapon")
	_check(AttackData.chain_attack_at(&"vesper_blade", 2) == &"vesper_heavy", "attack data: chain step 2 is the finisher")
	_check(AttackData.chain_attack_at(&"vesper_blade", 9) == &"vesper_heavy", "attack data: chain clamps past the end")


# Combo chain, window and input buffer.
func _test_combo() -> void:
	var combo := ComboManager.new()
	_check(combo.next_light_attack(_kael_ctrl, &"vesper_blade") == &"vesper_light_1", "combo: step 0 light is light 1")
	combo.note_hit(_kael_ctrl, &"vesper_light_1", &"vesper_blade")
	_check(combo.get_step(_kael_ctrl) == 1, "combo: hit advances step to 1")
	_check(combo.next_light_attack(_kael_ctrl, &"vesper_blade") == &"vesper_light_2", "combo: step 1 light is light 2")
	combo.note_hit(_kael_ctrl, &"vesper_light_2", &"vesper_blade")
	_check(combo.get_step(_kael_ctrl) == 2, "combo: hit advances step to 2")
	_check(combo.next_light_attack(_kael_ctrl, &"vesper_blade") == &"vesper_heavy", "combo: step 2 light is the finisher")
	combo.note_attack_finished(_kael_ctrl)
	_check(combo.is_in_combo_window(_kael_ctrl), "combo: window opens when the attack finishes")
	combo.tick(0.36)
	_check(not combo.is_in_combo_window(_kael_ctrl) and combo.get_step(_kael_ctrl) == 0, "combo: window expires after 0.35 s, chain resets")
	_check(combo.buffer_attack(_kael_ctrl, &"vesper_light_1"), "combo: input buffers")
	_check(combo.peek_buffer(_kael_ctrl) == &"vesper_light_1", "combo: buffered input peeks")
	_check(combo.consume_buffer(_kael_ctrl) == &"vesper_light_1", "combo: buffered input consumes")
	_check(combo.peek_buffer(_kael_ctrl) == &"", "combo: buffer empty after consume")
	combo.buffer_attack(_kael_ctrl, &"vesper_light_1")
	combo.tick(0.16)
	_check(combo.peek_buffer(_kael_ctrl) == &"", "combo: buffer expires after 0.15 s")
	combo.note_hit(_kael_ctrl, &"vesper_heavy", &"vesper_blade")
	_check(combo.get_step(_kael_ctrl) == 0, "combo: out-of-chain hit restarts the chain")
	_check(combo.heavy_attack_for(&"twin_fangs") == &"twin_heavy", "combo: heavy attack per weapon")
	# A hit landing while the previous window is still open supersedes
	# it: the old window expiring must not wipe the chain while the new
	# hit is pending (the bug that broke the Light 1 -> Light 2 ->
	# Finisher chain in the integration test).
	var combo2 := ComboManager.new()
	combo2.note_hit(_kael_ctrl, &"vesper_light_1", &"vesper_blade")
	combo2.note_attack_finished(_kael_ctrl)
	combo2.tick(0.30)
	combo2.note_hit(_kael_ctrl, &"vesper_light_2", &"vesper_blade")
	_check(combo2.get_step(_kael_ctrl) == 2, "combo: second hit advances to step 2")
	combo2.tick(0.10)
	_check(combo2.get_step(_kael_ctrl) == 2, "combo: old window expiring mid-chain keeps the step")
	combo2.note_attack_finished(_kael_ctrl)
	combo2.tick(0.36)
	_check(combo2.get_step(_kael_ctrl) == 0, "combo: new window expiry resets the chain")


# Stamina costs, spending and the regeneration pause.
func _test_stamina() -> void:
	var stamina := StaminaManager.new()
	stamina.register_fighter(_kael_ctrl)
	_check(stamina.cost_for_attack(&"vesper_light_1") == 12.0, "stamina: light costs 12")
	_check(stamina.cost_for_attack(&"vesper_heavy") == 25.0, "stamina: heavy costs 25")
	_kael_ctrl.current_stamina = 100.0
	_check(stamina.can_afford(_kael_ctrl, 12.0), "stamina: 100 affords 12")
	_check(stamina.spend(_kael_ctrl, 12.0) and is_equal_approx(_kael_ctrl.current_stamina, 88.0), "stamina: spend 12 leaves 88")
	_check(not stamina.spend(_kael_ctrl, 200.0) and is_equal_approx(_kael_ctrl.current_stamina, 88.0), "stamina: unaffordable spend refused, nothing deducted")
	stamina.spend_clamped(_kael_ctrl, 200.0)
	_check(is_equal_approx(_kael_ctrl.current_stamina, 0.0), "stamina: clamped spend floors at 0")
	_kael_ctrl.current_stamina = 50.0
	stamina.restore_parry(_kael_ctrl)
	_check(is_equal_approx(_kael_ctrl.current_stamina, 65.0), "stamina: parry restores 15")
	_kael_ctrl.current_stamina = 95.0
	stamina.restore_parry(_kael_ctrl)
	_check(is_equal_approx(_kael_ctrl.current_stamina, 100.0), "stamina: parry restore clamps at max")
	_check(is_equal_approx(_kael_ctrl.stamina_regen, 18.0), "stamina: base regen is 18")
	stamina.pause_regen(_kael_ctrl)
	_check(is_equal_approx(_kael_ctrl.stamina_regen, 0.0) and stamina.is_regen_paused(_kael_ctrl), "stamina: pause sets regen 0")
	stamina.resume_regen(_kael_ctrl)
	_check(is_equal_approx(_kael_ctrl.stamina_regen, 18.0), "stamina: resume restores base regen")
	stamina.pause_regen_after_attack(_kael_ctrl)
	_check(stamina.has_pause_timer(_kael_ctrl), "stamina: post-attack pause has a timer")
	stamina.tick(0.6)
	_check(is_equal_approx(_kael_ctrl.stamina_regen, 18.0) and not stamina.has_pause_timer(_kael_ctrl), "stamina: pause timer restores regen after 0.5 s")


# Block stability and guard break.
func _test_guard() -> void:
	var guard := GuardManager.new()
	guard.register_fighter(_guard_ctrl)
	_check(is_equal_approx(guard.max_stability_for(_kael_ctrl), 100.0), "guard: kael stability 100")
	_check(is_equal_approx(guard.max_stability_for(_guard_ctrl), 85.0), "guard: veil guard stability 85")
	_check(is_equal_approx(guard.get_stability(_guard_ctrl), 85.0), "guard: stability starts full")
	_check(not guard.apply_guard_damage(_guard_ctrl, 15.0) and is_equal_approx(guard.get_stability(_guard_ctrl), 70.0), "guard: 15 damage leaves 70, no break")
	_check(guard.apply_guard_damage(_guard_ctrl, 70.0) and guard.is_guard_broken(_guard_ctrl), "guard: stability 0 breaks the guard")
	_test_blocking = false
	guard.tick(1.0, [_guard_ctrl], Callable(self, "_test_is_blocking"))
	_check(is_equal_approx(guard.get_stability(_guard_ctrl), 25.0), "guard: stability regens 25/s when not blocking")
	guard.tick(1.0, [_guard_ctrl], Callable(self, "_test_is_blocking"))
	_check(not guard.is_guard_broken(_guard_ctrl), "guard: break clears past half stability")
	guard.reset(_guard_ctrl)
	_check(is_equal_approx(guard.get_stability(_guard_ctrl), 85.0) and not guard.is_guard_broken(_guard_ctrl), "guard: reset restores full stability")


# Parry window and counter window.
func _test_parry() -> void:
	var parry := ParryManager.new()
	_check(not parry.is_parry_active(_guard_ctrl), "parry: no window at start")
	parry.open_window(_guard_ctrl)
	_check(parry.is_parry_active(_guard_ctrl), "parry: window opens")
	parry.tick(0.06)
	_check(parry.is_parry_active(_guard_ctrl), "parry: window still open at 0.06 s")
	parry.tick(0.07)
	_check(not parry.is_parry_active(_guard_ctrl), "parry: window closed after 0.12 s")
	parry.open_window(_guard_ctrl)
	parry.note_successful_parry(_guard_ctrl)
	_check(not parry.is_parry_active(_guard_ctrl) and parry.has_counter_window(_guard_ctrl), "parry: success closes the window, opens the counter")
	parry.tick(0.51)
	_check(not parry.has_counter_window(_guard_ctrl), "parry: counter window closes after 0.5 s")


# Critical rolls are deterministic in the test (critical_chance is 0
# by default, so no integration hit crits by accident). The forced crit
# is tested through a direct resolve_hit: a critical light is
# 100 x 1.0 x 1.5 = 150, and the flag is consumed by the hit.
func _test_critical() -> void:
	# Fighters start with current_health 0 until reset_stats() runs
	# (is_defeated reads health), so initialise them first — the
	# integration phases reset both fighters before acting anyway.
	_kael_ctrl.reset_stats()
	_guard_ctrl.reset_stats()
	_manager.force_critical_next = true
	_manager.resolve_hit(_kael_ctrl, _guard_ctrl, &"vesper_light_1")
	var hit_data = _last_hit_data()
	_check(hit_data != null and hit_data.is_critical, "crit: force_critical_next makes the hit critical")
	_check(hit_data != null and is_equal_approx(hit_data.final_damage, 150.0), "crit: critical light is 100 x 1.5 = 150")
	_check(not _manager.force_critical_next, "crit: the forced flag is consumed")
	# The direct hit leaves the defender at 850 health in HIT; the
	# integration phases reset both fighters before acting, so this
	# state never leaks into them.


# The manager is a drop-in for Package 5's MockCombatManager: the same
# signals, the same public surface, the same internal event bus.
func _test_interface() -> void:
	for signal_name in ["attack_started", "attack_connected", "fighter_damaged", "fighter_blocked", "fighter_parried", "fighter_defeated", "round_finished"]:
		_check(_manager.has_signal(signal_name), "interface: signal %s exists" % signal_name)
	for method_name in ["register_fighter", "get_opponent", "resolve_hit", "equip_weapon", "request_attack", "request_light", "request_heavy", "play_parry", "is_defeated", "reset_fighter_state"]:
		_check(_manager.has_method(method_name), "interface: method %s exists" % method_name)
	_check(_manager.event_bus is CombatEventBus, "interface: event bus is a CombatEventBus")
	_check(_manager.get_opponent(_kael_ctrl) == _guard_ctrl, "interface: get_opponent finds the other fighter")


# --- Integration phases ------------------------------------------------------

# One phase step per call. _sub is the sub-state inside the phase, _t is
# the accumulated time in the current sub-state (reset on each advance).
func _advance_phase(delta: float) -> void:
	_t += delta
	match _phase:
		PH_LIGHT:
			_phase_light()
		PH_NODUP:
			_phase_nodup()
		PH_HEAVY:
			_phase_heavy()
		PH_BLOCK:
			_phase_block()
		PH_PARRY:
			_phase_parry()
		PH_COMBO:
			_phase_combo()
		PH_STAMINA:
			_phase_stamina()
		PH_WEAPONS:
			_phase_weapons()
		PH_REGEN:
			_phase_regen()
		PH_KILL:
			_phase_kill()
		PH_FINAL:
			_check(_bus_connected > 0, "bus: attack_connected reached the event bus")
			_next_phase()


# Light attack connects: damage, hit type, reaction, stamina cost.
func _phase_light() -> void:
	match _sub:
		0:
			_reset_fighters(DEFENDER_POS.x - ATTACKER_POS.x)
			_sub = 1
			_t = 0.0
		1:
			if _fighters_idle() or _t > SETTLE_TIMEOUT:
				_sub = 2
				_t = 0.0
		2:
			var ok := _manager.request_attack(_kael_ctrl, &"vesper_light_1")
			_check(ok, "light: request_attack accepted")
			_check(is_equal_approx(_kael_ctrl.current_stamina, 88.0), "light: stamina 100 -> 88 on request")
			_sub = 3
			_t = 0.0
		3:
			if _count("attack_connected") >= 1:
				var hit_data = _last_hit_data()
				_check(hit_data != null and hit_data.hit_type == &"light", "light: hit type is light")
				_check(hit_data != null and is_equal_approx(hit_data.final_damage, 100.0), "light: final damage 100")
				_check(hit_data != null and hit_data.attack_id == &"vesper_light_1", "light: hit attack id is vesper_light_1")
				_check(is_equal_approx(_guard_ctrl.current_health, 900.0), "light: defender health 1000 -> 900")
				_check(_count("fighter_damaged") == 1 and is_equal_approx(float(_events_of("fighter_damaged")[0][2]), 100.0), "light: fighter_damaged fired with 100")
				_check(_state_of(_guard_ctrl) == FighterStateMachine.State.HIT, "light: defender plays hit_light")
				_next_phase()
			elif _t > PHASE_TIMEOUT:
				_check(false, "light: attack_connected timed out")
				_next_phase()


# One attack hits exactly once, and the hitbox is off after the attack.
func _phase_nodup() -> void:
	match _sub:
		0:
			_sub = 1
			_t = 0.0
		1:
			if _count("fighter_attack_finished") >= 1 or _t > PHASE_TIMEOUT:
				_check(_count("attack_connected") == 1, "duplicate: one attack hits exactly once")
				_check(_hitbox_disabled(_kael, false), "duplicate: light hitbox shape disabled after the attack")
				_check(not _manager._hitbox.is_active(_kael_ctrl), "duplicate: hitbox controller inactive after the attack")
				_next_phase()


# Heavy attack: damage, hit type, knockback reaction.
func _phase_heavy() -> void:
	match _sub:
		0:
			_reset_fighters(DEFENDER_POS.x - ATTACKER_POS.x)
			_sub = 1
			_t = 0.0
		1:
			if _fighters_idle() or _t > SETTLE_TIMEOUT:
				_sub = 2
				_t = 0.0
		2:
			var ok := _manager.request_heavy(_kael_ctrl)
			_check(ok, "heavy: request_heavy accepted")
			_check(is_equal_approx(_kael_ctrl.current_stamina, 75.0), "heavy: stamina 100 -> 75 on request")
			_sub = 3
			_t = 0.0
		3:
			if _count("attack_connected") >= 1:
				var hit_data = _last_hit_data()
				_check(hit_data != null and hit_data.hit_type == &"heavy", "heavy: hit type is heavy")
				_check(hit_data != null and is_equal_approx(hit_data.final_damage, 180.0), "heavy: final damage 180")
				_check(is_equal_approx(_guard_ctrl.current_health, 820.0), "heavy: defender health 1000 -> 820")
				_check(_state_of(_guard_ctrl) == FighterStateMachine.State.KNOCKBACK, "heavy: defender plays knockback")
				_next_phase()
			elif _t > PHASE_TIMEOUT:
				_check(false, "heavy: attack_connected timed out")
				_next_phase()


# Blocking: 25% chip damage, block event, guard stability loss.
func _phase_block() -> void:
	match _sub:
		0:
			_reset_fighters(DEFENDER_POS.x - ATTACKER_POS.x)
			_sub = 1
			_t = 0.0
		1:
			if _fighters_idle() or _t > SETTLE_TIMEOUT:
				_guard_ctrl.set_blocking(true)
				_sub = 2
				_t = 0.0
		2:
			if _t > 0.15:
				_check(_state_of(_guard_ctrl) == FighterStateMachine.State.BLOCK, "block: defender holds the block pose")
				_manager.request_attack(_kael_ctrl, &"vesper_light_1")
				_sub = 3
				_t = 0.0
		3:
			if _count("attack_connected") >= 1:
				var hit_data = _last_hit_data()
				_check(hit_data != null and hit_data.hit_type == &"block", "block: hit type is block")
				_check(hit_data != null and is_equal_approx(hit_data.final_damage, 25.0), "block: chip damage is 25")
				_check(is_equal_approx(_guard_ctrl.current_health, 975.0), "block: defender health 1000 -> 975")
				_check(_count("fighter_blocked") == 1, "block: fighter_blocked fired")
				_check(is_equal_approx(_manager._guard.get_stability(_guard_ctrl), 70.0), "block: stability 85 -> 70 after one blocked hit")
				_guard_ctrl.set_blocking(false)
				_next_phase()
			elif _t > PHASE_TIMEOUT:
				_check(false, "block: attack_connected timed out")
				_guard_ctrl.set_blocking(false)
				_next_phase()


# Parry: the hit lands inside the 0.12 s window and is negated.
func _phase_parry() -> void:
	match _sub:
		0:
			_reset_fighters(DEFENDER_POS.x - ATTACKER_POS.x)
			_sub = 1
			_t = 0.0
			_parry_done = false
		1:
			if _fighters_idle() or _t > SETTLE_TIMEOUT:
				_manager.request_attack(_kael_ctrl, &"vesper_light_1")
				_sub = 2
				_t = 0.0
		2:
			# The hit lands 0.20 s after the attack starts; the parry
			# opens at 0.12 s, so the 0.12 s window (0.12-0.24) covers it.
			if _t >= 0.12 and not _parry_done:
				_parry_done = true
				_check(_manager.play_parry(_guard_ctrl), "parry: play_parry accepted")
				_sub = 3
				_t = 0.0
			elif _t > PHASE_TIMEOUT:
				_check(false, "parry: parry window never opened")
				_next_phase()
		3:
			if _count("attack_connected") >= 1:
				var hit_data = _last_hit_data()
				_check(hit_data != null and hit_data.hit_type == &"parry", "parry: hit type is parry")
				_check(hit_data != null and is_equal_approx(hit_data.final_damage, 0.0), "parry: final damage is 0")
				_check(is_equal_approx(_guard_ctrl.current_health, 1000.0), "parry: defender health unchanged")
				_check(_count("fighter_parried") == 1, "parry: fighter_parried fired")
				_check(_state_of(_kael_ctrl) == FighterStateMachine.State.HIT, "parry: attacker is staggered")
				_next_phase()
			elif _t > PHASE_TIMEOUT:
				_check(false, "parry: attack_connected timed out")
				_next_phase()


# Combo chain: Light 1 -> Light 2 -> Heavy Finisher via request_light.
func _phase_combo() -> void:
	match _sub:
		0:
			_reset_fighters(DEFENDER_POS.x - ATTACKER_POS.x)
			_sub = 1
			_t = 0.0
		1:
			if _fighters_idle() or _t > SETTLE_TIMEOUT:
				# Clear first: the previous phase's attack can finish
				# during this settle, and its finish event would satisfy
				# the sub-4 wait before Light 1 has finished.
				_events.clear()
				_manager.request_light(_kael_ctrl)
				_sub = 2
				_t = 0.0
		2:
			if _attack_started_with(&"vesper_light_1"):
				_sub = 3
				_t = 0.0
			elif _t > PHASE_TIMEOUT:
				_check(false, "combo: light 1 never started")
				_next_phase()
		3:
			if _count("attack_connected") >= 1:
				_check(_manager._combo.get_step(_kael_ctrl) == 1, "combo: step 1 after light 1 connects")
				_sub = 4
				_t = 0.0
			elif _t > PHASE_TIMEOUT:
				_check(false, "combo: light 1 never connected")
				_next_phase()
		4:
			if _count("fighter_attack_finished") >= 1:
				_manager.request_light(_kael_ctrl)
				_sub = 5
				_t = 0.0
			elif _t > PHASE_TIMEOUT:
				_check(false, "combo: light 1 never finished")
				_next_phase()
		5:
			if _attack_started_with(&"vesper_light_2"):
				_sub = 6
				_t = 0.0
			elif _t > PHASE_TIMEOUT:
				_check(false, "combo: light 2 never started (chain broken)")
				_next_phase()
		6:
			if _count("attack_connected") >= 2:
				_check(_manager._combo.get_step(_kael_ctrl) == 2, "combo: step 2 after light 2 connects")
				_sub = 7
				_t = 0.0
			elif _t > PHASE_TIMEOUT:
				_check(false, "combo: light 2 never connected")
				_next_phase()
		7:
			if _count("fighter_attack_finished") >= 2:
				_manager.request_light(_kael_ctrl)
				_sub = 8
				_t = 0.0
			elif _t > PHASE_TIMEOUT:
				_check(false, "combo: light 2 never finished")
				_next_phase()
		8:
			if _attack_started_with(&"vesper_heavy"):
				_check(true, "combo: third light input plays the heavy finisher")
				_next_phase()
			elif _t > PHASE_TIMEOUT:
				_check(false, "combo: finisher never started (chain broken)")
				_next_phase()


# Stamina refusal: attacks the fighter cannot afford are refused.
# The accepted sanity attack is waited out before advancing, so its
# hit cannot land after the next phase's reset and pollute the combo
# step there.
func _phase_stamina() -> void:
	match _sub:
		0:
			_reset_fighters(DEFENDER_POS.x - ATTACKER_POS.x)
			_sub = 1
			_t = 0.0
		1:
			if _fighters_idle() or _t > SETTLE_TIMEOUT:
				_kael_ctrl.current_stamina = 5.0
				_check(not _manager.request_attack(_kael_ctrl, &"vesper_light_1"), "stamina: light refused at 5 stamina")
				_check(_count("attack_started") == 0, "stamina: refused attack starts nothing")
				_kael_ctrl.current_stamina = 20.0
				_check(not _manager.request_attack(_kael_ctrl, &"vesper_heavy"), "stamina: heavy refused at 20 stamina")
				_kael_ctrl.current_stamina = 100.0
				# Clear the recorded events first: the combo finisher's
				# finish event (recorded during this phase's settle)
				# would otherwise satisfy the sub-2 wait immediately,
				# before the sanity attack has even finished.
				_events.clear()
				_check(_manager.request_attack(_kael_ctrl, &"vesper_light_1"), "stamina: light accepted at full stamina")
				_sub = 2
				_t = 0.0
		2:
			if _count("fighter_attack_finished") >= 1 or _t > PHASE_TIMEOUT:
				_next_phase()


# Weapons: wrong-weapon refusal, reach enforcement, twin and reaver damage.
func _phase_weapons() -> void:
	match _sub:
		0:
			_reset_fighters(DEFENDER_POS.x - ATTACKER_POS.x)
			_sub = 1
			_t = 0.0
		1:
			if _fighters_idle() or _t > SETTLE_TIMEOUT:
				_check(not _manager.equip_weapon(_kael_ctrl, &"nope"), "weapons: equip unknown refused")
				_check(_manager.equip_weapon(_kael_ctrl, &"twin_fangs"), "weapons: equip twin fangs")
				_check(not _manager.request_attack(_kael_ctrl, &"vesper_light_1"), "weapons: vesper attack refused while holding twin fangs")
				_manager.request_light(_kael_ctrl)
				_sub = 2
				_t = 0.0
		2:
			# At 90 px the Twin Fangs (reach 80) must whiff: the attack
			# starts, but nothing connects within the clip.
			if _attack_started_with(&"twin_light_1"):
				_sub = 3
				_t = 0.0
			elif _t > PHASE_TIMEOUT:
				_check(false, "weapons: twin light 1 never started")
				_next_phase()
		3:
			if _t > 1.0:
				_check(_count("attack_connected") == 0, "weapons: twin whiffs beyond reach 80")
				_reset_fighters(CLOSE_DEFENDER_POS.x - ATTACKER_POS.x)
				_manager.equip_weapon(_kael_ctrl, &"twin_fangs")
				_sub = 4
				_t = 0.0
		4:
			if _fighters_idle() or _t > SETTLE_TIMEOUT:
				_manager.request_light(_kael_ctrl)
				_sub = 5
				_t = 0.0
		5:
			if _count("attack_connected") >= 1:
				var hit_data = _last_hit_data()
				_check(hit_data != null and is_equal_approx(hit_data.final_damage, 65.0), "weapons: twin light hits for 65 at close range")
				_check(hit_data != null and hit_data.weapon_id == &"twin_fangs", "weapons: hit weapon id is twin_fangs")
				_manager.equip_weapon(_kael_ctrl, &"iron_reaver")
				_sub = 6
				_t = 0.0
			elif _t > PHASE_TIMEOUT:
				_check(false, "weapons: twin light never connected at close range")
				_next_phase()
		6:
			if _fighters_idle() or _t > SETTLE_TIMEOUT:
				_manager.request_light(_kael_ctrl)
				_sub = 7
				_t = 0.0
		7:
			if _count("attack_connected") >= 2:
				var hit_data = _last_hit_data()
				_check(hit_data != null and is_equal_approx(hit_data.final_damage, 155.0), "weapons: reaver light hits for 155")
				_check(hit_data != null and hit_data.weapon_id == &"iron_reaver", "weapons: hit weapon id is iron_reaver")
				_next_phase()
			elif _t > PHASE_TIMEOUT:
				_check(false, "weapons: reaver light never connected")
				_next_phase()


# Regeneration pauses during an attack and resumes 0.5 s after it ends.
func _phase_regen() -> void:
	match _sub:
		0:
			_reset_fighters(DEFENDER_POS.x - ATTACKER_POS.x)
			_sub = 1
			_t = 0.0
		1:
			if _fighters_idle() or _t > SETTLE_TIMEOUT:
				# Clear first: the previous phase's attack can finish
				# during this settle, and its finish event would satisfy
				# the sub-3 wait before this attack has finished.
				_events.clear()
				_manager.request_attack(_kael_ctrl, &"vesper_light_1")
				_sub = 2
				_t = 0.0
		2:
			if _count("attack_started") >= 1:
				_check(is_equal_approx(_kael_ctrl.stamina_regen, 0.0), "regen: regeneration paused while attacking")
				_sub = 3
				_t = 0.0
			elif _t > PHASE_TIMEOUT:
				_check(false, "regen: attack never started")
				_next_phase()
		3:
			if _count("fighter_attack_finished") >= 1:
				_sub = 4
				_t = 0.0
			elif _t > PHASE_TIMEOUT:
				_check(false, "regen: attack never finished")
				_next_phase()
		4:
			if _t > 0.6:
				_check(is_equal_approx(_kael_ctrl.stamina_regen, 18.0), "regen: regeneration restored 0.5 s after the attack")
				_next_phase()


# Lethal hit: kill classification, defeat, death and victory clips.
# The victory plays only after the killing attack's clip ends (the
# state machine refuses a new one-shot mid-attack), so the phase waits
# for attack_finished plus a short settle before checking it.
func _phase_kill() -> void:
	match _sub:
		0:
			_reset_fighters(DEFENDER_POS.x - ATTACKER_POS.x)
			_guard_ctrl.current_health = 50.0
			_sub = 1
			_t = 0.0
		1:
			if _fighters_idle() or _t > SETTLE_TIMEOUT:
				# Clear first: the previous phase's attack can finish
				# during this settle, and its finish event would satisfy
				# the sub-3 wait before this attack has finished.
				_events.clear()
				_manager.request_attack(_kael_ctrl, &"vesper_light_1")
				_sub = 2
				_t = 0.0
		2:
			if _count("attack_connected") >= 1:
				var hit_data = _last_hit_data()
				_check(hit_data != null and hit_data.hit_type == &"kill", "kill: lethal hit is classified kill")
				_check(_count("fighter_defeated") == 1, "kill: fighter_defeated fired")
				_check(_state_of(_guard_ctrl) == FighterStateMachine.State.DEATH, "kill: defender plays death")
				_check(_manager.is_defeated(_guard_ctrl), "kill: manager reports the defender defeated")
				var damaged_before := _count("fighter_damaged")
				_manager.resolve_hit(_kael_ctrl, _guard_ctrl, &"vesper_light_1")
				_check(_count("fighter_damaged") == damaged_before, "kill: defeated fighters take no further hits")
				_sub = 3
				_t = 0.0
			elif _t > PHASE_TIMEOUT:
				_check(false, "kill: attack_connected timed out")
				_next_phase()
		3:
			if _count("fighter_attack_finished") >= 1:
				_sub = 4
				_t = 0.0
			elif _t > PHASE_TIMEOUT:
				_check(false, "kill: attack never finished")
				_next_phase()
		4:
			if _t > 0.1:
				_check(_state_of(_kael_ctrl) == FighterStateMachine.State.VICTORY, "kill: attacker plays victory after the attack ends")
				_next_phase()


# --- Helpers ------------------------------------------------------------------

# Advances to the next phase, resetting the sub-state and timer.
func _next_phase() -> void:
	_phase += 1
	_sub = 0
	_t = 0.0


# Restores both fighters to full health/stamina at the given separation,
# clears combat state and the recorded events. The fighters keep their
# state-machine state; the phase's settle step waits for IDLE.
func _reset_fighters(distance: float) -> void:
	_kael.global_position = ATTACKER_POS
	_guard.global_position = Vector2(ATTACKER_POS.x + distance, 0)
	_kael_ctrl.face_direction(1)
	_guard_ctrl.face_direction(-1)
	_kael_ctrl.reset_stats()
	_guard_ctrl.reset_stats()
	_manager.reset_fighter_state(_kael_ctrl)
	_manager.reset_fighter_state(_guard_ctrl)
	_kael_ctrl.set_blocking(false)
	_guard_ctrl.set_blocking(false)
	_manager.equip_weapon(_kael_ctrl, &"vesper_blade")
	_manager.equip_weapon(_guard_ctrl, &"vesper_blade")
	_events.clear()


# True when both fighters' state machines are back to IDLE.
func _fighters_idle() -> bool:
	return _state_of(_kael_ctrl) == FighterStateMachine.State.IDLE and _state_of(_guard_ctrl) == FighterStateMachine.State.IDLE


# The state machine state of a fighter's controller.
func _state_of(controller) -> int:
	var sm = controller.get_parent().get_node("FighterStateMachine")
	return int(sm.get("current_state"))


# True when the light/heavy hitbox shape of a fighter is disabled.
func _hitbox_disabled(fighter_root: Node, heavy: bool) -> bool:
	var shape := fighter_root.get_node("Combat/HeavyHitbox/CollisionShape2D" if heavy else "Combat/LightHitbox/CollisionShape2D") as CollisionShape2D
	return shape != null and shape.disabled


# How many recorded events have this name.
func _count(event_name: String) -> int:
	var total := 0
	for event in _events:
		if String(event[0]) == event_name:
			total += 1
	return total


# All recorded events with this name.
func _events_of(event_name: String) -> Array:
	var out: Array = []
	for event in _events:
		if String(event[0]) == event_name:
			out.append(event)
	return out


# The HitData of the last attack_connected, or null.
func _last_hit_data():
	for i in range(_events.size() - 1, -1, -1):
		if String(_events[i][0]) == "attack_connected":
			return _events[i][3]
	return null


# True when the manager's attack_started fired for this attack id.
func _attack_started_with(attack_id: StringName) -> bool:
	for event in _events:
		if String(event[0]) == "attack_started" and StringName(String(event[2])) == attack_id:
			return true
	return false


# GuardManager unit-test blocking flag (named method, not a lambda, so
# the test can flip it between ticks).
func _test_is_blocking(_fighter) -> bool:
	return _test_blocking


# --- Signal recording -----------------------------------------------------------

func _on_manager_attack_started(_attacker, attack_id: StringName) -> void:
	_events.append(["attack_started", _attacker, attack_id])


func _on_manager_attack_connected(_attacker, _defender, hit_data) -> void:
	_events.append(["attack_connected", _attacker, _defender, hit_data])


func _on_manager_fighter_damaged(fighter, damage: float) -> void:
	_events.append(["fighter_damaged", fighter, damage])


func _on_manager_fighter_blocked(fighter) -> void:
	_events.append(["fighter_blocked", fighter])


func _on_manager_fighter_parried(fighter) -> void:
	_events.append(["fighter_parried", fighter])


func _on_manager_fighter_defeated(fighter) -> void:
	_events.append(["fighter_defeated", fighter])


func _on_bus_attack_connected(_attacker, _defender, _hit_data) -> void:
	_bus_connected += 1


func _on_fighter_attack_finished(_attack_id: StringName, _fighter) -> void:
	_events.append(["fighter_attack_finished", _fighter, _attack_id])


# Records one check result. A failure prints immediately so the log
# shows which check broke, not just the final count.
func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		_passed += 1
		print("[PASS] " + label)
	else:
		print("[FAIL] " + label)
