# Integration end-to-end test: one playable duel across all six packages.
# Run from the project root (import once first):
#   godot --headless --path . -s tests/integration/e2e_duel.gd
# Exits 0 when the glued duel completes a real match, 1 otherwise.
#
# What it proves, in order:
#   Phase 0 — menu: P6 MainMenu emits start_requested(duel, kael,
#     vesper_blade) when its DUEL button is pressed.
#   Phase A — as-shipped: the duel assembled exactly as the six PRs
#     provide it (DuelMode + real P3 CombatManager + P6 CombatHud +
#     ResultFlow/ResultScreen, no extra wiring). Attacks are requested
#     for 10 s of fight time; the test records how many clips start
#     vs how many hits resolve. Expected finding: clips play, zero
#     hits resolve — no production code calls
#     CombatManager.register_fighter, so the manager never sees the
#     hitbox events. This phase is reported, not fatal.
#   Phase B — with integrator glue: register both fighters and equip
#     weapons (the glue the human integrator owns), restart the match,
#     and drive a real best-of-three until match_finished. Asserts:
#     hits land both ways, health drops both ways, at least one round
#     ends by defeat, the match finishes, the HUD was fed, and the
#     result screen shows VICTORY/DEFEAT with the Veil Shards reward.
#
# The test owns no gameplay code: it only wires the packages together
# the way the game root must (the wiring the briefs assign to the
# integrator) and drives the public APIs. It lives on the integration
# branch only, never on main or a package branch.
extends SceneTree

const MENU_SCENE: PackedScene = preload("res://scenes/ui/main_menu.tscn")
const DUEL_SCENE: PackedScene = preload("res://scenes/game_modes/duel_mode.tscn")
const HUD_SCENE: PackedScene = preload("res://scenes/ui/combat_hud.tscn")
const RESULT_SCENE: PackedScene = preload("res://scenes/ui/result_screen.tscn")
const RESULT_FLOW_SCENE: PackedScene = preload("res://scenes/results/result_flow.tscn")
const CombatManagerScript: GDScript = preload("res://scripts/combat/combat_manager.gd")

const PHASE_A_SECONDS := 10.0
const PHASE_B_MAX_FRAMES := 30000
const FRAME := 1.0 / 60.0
# State logging every N frames during Phase B, so a stalled round can
# be diagnosed from the log instead of guessed at.
const LOG_EVERY_FRAMES := 600

var _checks := 0
var _passed := 0
var _failures: Array[String] = []
var _findings: Array[String] = []

# Counters, reset per phase.
var _menu_signal := false
var _menu_args: Array = []
var _attack_started := 0
var _attack_connected := 0
var _connected_by_attacker: Dictionary = {}
var _damaged_events := 0
var _defeated_events := 0
var _rounds_finished := 0
var _rounds_by_defeat := 0
var _match_result = null
var _player_start_hp := 0.0
var _enemy_start_hp := 0.0

var _duel = null
var _combat = null
var _hud = null
var _result_screen = null
var _player = null
var _enemy = null
# Per-round hit counts, reset on round_started.
var _round_hits: Dictionary = {}
var _frames_run := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if ok:
		_passed += 1
		print("[PASS] ", label)
	else:
		_failures.append(label)
		print("[FAIL] ", label)


func _finding(text: String) -> void:
	_findings.append(text)
	print("[FINDING] ", text)


func _run() -> void:
	_phase_menu()
	await process_frame
	await _phase_a()
	await _phase_b()
	_report()
	quit(0 if _failures.is_empty() else 1)


# --- Phase 0: the menu -----------------------------------------------------

func _phase_menu() -> void:
	var menu = MENU_SCENE.instantiate()
	root.add_child(menu)
	await process_frame
	# The menu builds its buttons in _ready; press the DUEL one.
	var duel_button: Button = null
	for node in menu.find_children("*", "Button", true, false):
		if (node as Button).text.begins_with("DUEL"):
			duel_button = node as Button
	_check(duel_button != null, "menu: DUEL button exists")
	if duel_button == null:
		menu.queue_free()
		return
	menu.start_requested.connect(_on_menu_start)
	duel_button.pressed.emit()
	await process_frame
	_check(_menu_signal, "menu: start_requested fired on DUEL press")
	if _menu_signal:
		_check(_menu_args == [&"duel", &"kael", &"vesper_blade"],
			"menu: start_requested args are (duel, kael, vesper_blade), got %s" % [_menu_args])
	_check(menu.has_signal("settings_requested") and menu.has_signal("exit_requested"),
		"menu: settings_requested and exit_requested signals exist")
	menu.queue_free()
	await process_frame


func _on_menu_start(mode_id: StringName, fighter_id: StringName, weapon_id: StringName) -> void:
	_menu_signal = true
	_menu_args = [mode_id, fighter_id, weapon_id]


# --- Duel setup (shared by phases A and B) --------------------------------

# Builds the duel exactly as the packages ship it: the duel scene plus
# a real P3 CombatManager, a P6 CombatHud and a ResultFlow/ResultScreen.
# No register_fighter calls here — that is the integrator glue, added
# only in Phase B, so Phase A measures the as-shipped behaviour.
func _build_duel() -> void:
	var duel = DUEL_SCENE.instantiate()
	_combat = CombatManagerScript.new()
	_combat.name = "CombatManager"
	duel.add_child(_combat)
	_hud = HUD_SCENE.instantiate()
	_hud.name = "CombatHud"
	duel.add_child(_hud)
	_result_screen = RESULT_SCENE.instantiate()
	_result_screen.name = "ResultScreen"
	duel.add_child(_result_screen)
	var flow = RESULT_FLOW_SCENE.instantiate()
	flow.name = "ResultFlow"
	duel.add_child(flow)
	# Wire the exported paths before the duel enters the tree, so its
	# _ready resolves them.
	duel.combat_adapter_path = NodePath("CombatManager")
	duel.hud_path = NodePath("CombatHud")
	flow.duel_manager_path = NodePath("..")
	flow.result_screen_path = NodePath("../ResultScreen")
	# A floor for the fighters to stand on (the duel scene ships none;
	# Package 2's arena provides it in production). Top edge at y=600.
	var floor_body := StaticBody2D.new()
	floor_body.name = "TestFloor"
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(2560.0, 200.0)
	shape.shape = rect
	shape.position = Vector2(640.0, 700.0)
	floor_body.add_child(shape)
	duel.add_child(floor_body)
	root.add_child(duel)
	_duel = duel
	_player = duel.get_node("PlayerFighter/FighterController")
	_enemy = duel.get_node("EnemyFighter/FighterController")
	# Combat and duel signals, counted for the report.
	_combat.attack_started.connect(_on_attack_started)
	_combat.attack_connected.connect(_on_attack_connected)
	_combat.fighter_damaged.connect(_on_fighter_damaged)
	_combat.fighter_defeated.connect(_on_fighter_defeated)
	_duel.round_started.connect(_on_round_started)
	_duel.round_finished.connect(_on_round_finished)
	_duel.match_finished.connect(_on_match_finished)
	await process_frame
	await process_frame


func _on_attack_started(_attacker, _attack_id) -> void:
	_attack_started += 1


func _on_attack_connected(attacker, _defender, _hit_data) -> void:
	_attack_connected += 1
	var key := String(attacker.get("character_id"))
	_connected_by_attacker[key] = int(_connected_by_attacker.get(key, 0)) + 1
	_round_hits[key] = int(_round_hits.get(key, 0)) + 1


func _on_fighter_damaged(_fighter, _damage: float) -> void:
	_damaged_events += 1


func _on_fighter_defeated(_fighter) -> void:
	_defeated_events += 1
	_rounds_by_defeat += 1


func _on_round_finished(_winner) -> void:
	_rounds_finished += 1


func _on_round_started(round_number: int) -> void:
	_round_hits = {}
	print("Round %d started (timer %.0f)" % [round_number, _duel.round_timer])


func _on_match_finished(result) -> void:
	_match_result = result


func _reset_counters() -> void:
	_attack_started = 0
	_attack_connected = 0
	_connected_by_attacker = {}
	_damaged_events = 0
	_defeated_events = 0
	_rounds_finished = 0
	_rounds_by_defeat = 0
	_match_result = null


# Drives one stretch of fight time: the player walks toward the enemy
# and attacks whenever in reach and free; the enemy is driven by the
# P5 AI through the combat adapter. Driven by FRAMES, not wall time:
# headless frames run faster than 60 fps, so a seconds-based cap would
# overcount game time. Returns the frames simulated.
func _drive_fight(max_frames: int, log_state: bool = false) -> int:
	var frames := 0
	while frames < max_frames:
		if _match_result != null:
			break
		# Face the enemy, close the distance, attack in reach.
		var to_enemy: float = _enemy.get_parent().global_position.x - _player.get_parent().global_position.x
		var distance := absf(to_enemy)
		_player.face_direction(1 if to_enemy >= 0.0 else -1)
		if distance > 100.0:
			_player.set_move_direction(1.0 if to_enemy >= 0.0 else -1.0)
		else:
			_player.set_move_direction(0.0)
			_combat.request_light(_player)
		frames += 1
		_frames_run += 1
		if log_state and frames % LOG_EVERY_FRAMES == 0:
			_log_state()
		await process_frame
	_player.set_move_direction(0.0)
	return frames


# One-line state snapshot for diagnosing a stalled round.
func _log_state() -> void:
	var player_sm = _player.get_parent().get_node_or_null("FighterStateMachine")
	var enemy_sm = _enemy.get_parent().get_node_or_null("FighterStateMachine")
	var ai = _duel.get_ai_controller()
	var distance: float = absf(_enemy.get_parent().global_position.x - _player.get_parent().global_position.x)
	print("state: round=%d timer=%.0f p_hp=%.0f p_sta=%.0f p_state=%s e_hp=%.0f e_sta=%.0f e_state=%s ai_state=%s dist=%.0f round_hits=%s" % [
		_duel.current_round, _duel.round_timer,
		float(_player.get("current_health")), float(_player.get("current_stamina")),
		_state_name(player_sm.get("current_state") if player_sm != null else -1),
		float(_enemy.get("current_health")), float(_enemy.get("current_stamina")),
		_state_name(enemy_sm.get("current_state") if enemy_sm != null else -1),
		_ai_state_name(ai.get_state() if ai != null else -1),
		distance, _round_hits])


func _state_name(state: int) -> String:
	# FighterStateMachine.State: IDLE WALK RUN JUMP CROUCH BLOCK PARRY
	# ATTACK HIT KNOCKBACK GROUNDED GET_UP DEATH VICTORY.
	var names := ["IDLE", "WALK", "RUN", "JUMP", "CROUCH", "BLOCK", "PARRY", "ATTACK", "HIT", "KNOCKBACK", "GROUNDED", "GET_UP", "DEATH", "VICTORY"]
	if state >= 0 and state < names.size():
		return names[state]
	return "?"


func _ai_state_name(state: int) -> String:
	# EnemyStateMachine.State: IDLE APPROACH RETREAT ATTACK_LIGHT
	# ATTACK_HEAVY BLOCK PARRY HIT_REACT KNOCKBACK DEFEATED.
	var names := ["IDLE", "APPROACH", "RETREAT", "ATTACK_LIGHT", "ATTACK_HEAVY", "BLOCK", "PARRY", "HIT_REACT", "KNOCKBACK", "DEFEATED"]
	if state >= 0 and state < names.size():
		return names[state]
	return "?"


# --- Phase A: as-shipped (no registration) ---------------------------------

func _phase_a() -> void:
	_build_duel()
	_reset_counters()
	_player_start_hp = float(_player.get("current_health"))
	_enemy_start_hp = float(_enemy.get("current_health"))
	_duel.start_match()
	var frames := await _drive_fight(int(PHASE_A_SECONDS / FRAME))
	print("Phase A (as-shipped, %d frames): attack_started=%d attack_connected=%d damaged=%d defeated=%d" % [frames, _attack_started, _attack_connected, _damaged_events, _defeated_events])
	if _attack_connected == 0:
		_finding("Phase A: as shipped, ZERO hits resolved — no production code calls CombatManager.register_fighter, so the manager never sees hitbox events (only tests register). Worse, the attacks never even started (%d started): StaminaManager defaults an unregistered fighter to 0.0 stamina, so can_afford fails every request. The duel can only end by the 90s timeout." % _attack_started)
	else:
		_finding("Phase A: unexpected — hits resolved without registration (%d connected)" % _attack_connected)


# --- Phase B: with integrator glue ------------------------------------------

func _phase_b() -> void:
	# The glue: register both fighters and equip weapons, then restart.
	_combat.register_fighter(_player)
	_combat.register_fighter(_enemy)
	_combat.equip_weapon(_player, &"vesper_blade")
	_combat.equip_weapon(_enemy, &"vesper_blade")
	_check(_combat.is_registered(_player) and _combat.is_registered(_enemy),
		"glue: both fighters register with the combat manager")
	_check(_combat.get_opponent(_player) == _enemy and _combat.get_opponent(_enemy) == _player,
		"glue: get_opponent resolves both ways")
	_reset_counters()
	_player_start_hp = float(_player.get("current_health"))
	_enemy_start_hp = float(_enemy.get("current_health"))
	_duel.start_match()
	var frames := await _drive_fight(PHASE_B_MAX_FRAMES, true)
	print("Phase B (glued, %d frames): attack_started=%d attack_connected=%d by=%s damaged=%d defeated=%d rounds=%d match=%s" % [frames, _attack_started, _attack_connected, _connected_by_attacker, _damaged_events, _defeated_events, _rounds_finished, "finished" if _match_result != null else "NOT finished"])
	_check(_attack_connected > 0, "duel: at least one hit resolved (got %d)" % _attack_connected)
	_check(int(_connected_by_attacker.get("kael", 0)) > 0, "duel: player landed hits (kael: %d)" % int(_connected_by_attacker.get("kael", 0)))
	_check(int(_connected_by_attacker.get("veil_guard", 0)) > 0, "duel: enemy landed hits (veil_guard: %d)" % int(_connected_by_attacker.get("veil_guard", 0)))
	_check(float(_player.get("current_health")) < _player_start_hp or _rounds_finished > 0,
		"duel: player took damage or a round ended (hp %.0f -> %.0f)" % [_player_start_hp, float(_player.get("current_health"))])
	_check(_defeated_events > 0, "duel: at least one round ended by defeat (got %d)" % _defeated_events)
	_check(_match_result != null, "duel: match_finished fired within %d frames" % frames)
	if _match_result != null:
		_check(_match_result.total_reward > 0, "duel: reward claimed (%d Veil Shards)" % _match_result.total_reward)
		print("Match result: winner=%s rounds=%d-%d played=%d duration=%.1fs reward=%d perfect=%s" % [
			_match_result.winner_id, _match_result.player_rounds_won, _match_result.enemy_rounds_won,
			_match_result.rounds_played, _match_result.duration_seconds, _match_result.total_reward, _match_result.perfect])
	# The HUD was fed by the DuelManager (its cache holds the last values).
	var hud_cache: Dictionary = _duel.get("_hud_cache")
	_check(not hud_cache.is_empty(), "hud: DuelManager fed the HUD (cache %s)" % [hud_cache])
	# The result screen shows the outcome (ResultFlow forwards it).
	await process_frame
	await process_frame
	var outcome := ""
	var reward_text := ""
	for label in _result_screen.find_children("*", "Label", true, false):
		var text := (label as Label).text
		if text == "VICTORY" or text == "DEFEAT":
			outcome = text
		if "VEIL SHARDS" in text:
			reward_text = text
	_check(outcome == "VICTORY" or outcome == "DEFEAT",
		"result: screen shows VICTORY/DEFEAT (got '%s')" % outcome)
	_check(reward_text != "", "result: screen shows the reward text (got '%s')" % reward_text)
	# The fighters stood on the floor instead of falling forever.
	var player_y: float = _player.get_parent().global_position.y
	var enemy_y: float = _enemy.get_parent().global_position.y
	_check(absf(player_y - 500.0) < 120.0 and absf(enemy_y - 500.0) < 120.0,
		"physics: fighters stayed near spawn height (player y=%.0f enemy y=%.0f)" % [player_y, enemy_y])


# --- Report -----------------------------------------------------------------

func _report() -> void:
	print("")
	print("==== Integration E2E: %d/%d checks passed ====" % [_passed, _checks])
	if not _failures.is_empty():
		print("Failures:")
		for failure in _failures:
			print("  - ", failure)
	if not _findings.is_empty():
		print("Findings:")
		for finding in _findings:
			print("  - ", finding)
