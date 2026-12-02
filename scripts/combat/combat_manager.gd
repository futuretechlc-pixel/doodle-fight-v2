# CombatManager — the combat orchestrator (COMBAT-CONTRACT.md §3.1, §0).
# The single node Package 5's managers and Package 4's effects connect
# to. It registers fighters, resolves hits from animation events and
# hitbox overlaps, spends stamina, advances combos, enforces block and
# parry, and plays hit reactions, death and victory. It is a drop-in
# replacement for Package 5's MockCombatManager: the same seven signals,
# the same register_fighter / get_opponent / resolve_hit surface, the
# same force_critical_next / critical_chance test controls, and the same
# internal event bus the effects manager connects to. When this manager
# lands, the mock files are deleted and the managers point
# `combat_adapter_path` here — no Package 5 code changes.
# The manager never changes another package's files: it drives real
# fighters through their public API (try_attack, play_animation,
# set_blocking, the FighterStateMachine's public methods) and reads
# their public state. It owns no visuals beyond triggering the fighter's
# own reaction clips; Package 4 owns all hit feedback.
class_name CombatManager
extends Node

# Contract §3.1 signals, exact names and arguments (same as the mock).
signal attack_started(attacker, attack_id)
signal attack_connected(attacker, defender, hit_data)
signal fighter_damaged(fighter, damage)
signal fighter_blocked(fighter)
signal fighter_parried(fighter)
signal fighter_defeated(fighter)
signal round_finished(winner)

# Base damage per character (contract §0: Kael 100/180, Ryka 90/155;
# The contract's BaseDamage is always the LIGHT base damage (the stats'
# heavy numbers are the derived products: light x 1.8, so a heavy hit is
# base(light) x weapon x 1.8 — the heavy values below are kept as the
# documented products, never multiplied again). Kael 100/180 and Ryka
# 90/155 are the contract §0 stats; Veil Guard 90/170 is Package 5's
# EnemyAIConfig default, kept here so the enemy's numbers match the AI's
# tuning exactly).
const BASE_DAMAGE := {
	"kael": {"light": 100.0, "heavy": 180.0},
	"ryka": {"light": 90.0, "heavy": 155.0},
	"veil_guard": {"light": 90.0, "heavy": 170.0},
}
# Fallback base damage when a character id is unknown (the mock's
# default, so a misconfigured fighter still fights instead of erroring).
const FALLBACK_LIGHT_DAMAGE := 90.0

# The forwarding bus (Package 4's connect_event_bus path). Created in
# _init so it exists even when the manager is never added to the tree.
var event_bus: CombatEventBus = null
# Test control for critical hits: when true, the next resolved hit is
# critical; critical_chance is the per-hit roll (default 0, so tests
# are deterministic unless they opt in). Same as the mock.
var force_critical_next: bool = false
var critical_chance: float = 0.0

var _fighters: Array = []
var _weapons := WeaponController.new()
var _combo := ComboManager.new()
var _stamina := StaminaManager.new()
var _guard := GuardManager.new()
var _parry := ParryManager.new()
var _hitbox: HitboxController = null
# Fighter instance id -> attack id the manager already paid stamina for
# (request_attack spends up front; the attack_started handler must not
# spend a second time for the same swing).
var _prepaid: Dictionary = {}
# Fighter instance id -> true when play_parry() already paid the parry
# cost (the clip-start detector must not pay it again).
var _parry_paid: Dictionary = {}
# Fighter instance id -> last AnimationPlayer clip seen (parry detection
# backstop; the primary path is the animation_started signal).
var _last_clip: Dictionary = {}
# Style rating (SF2 feel analysis §1.5, §8 principle 4): one tracker per
# fighter, rewarding varied landed hits and punishing blocked hits and
# passivity. The tracker itself is dependency-free (StyleRating,
# RefCounted, no nodes); the manager only owns one per fighter and feeds
# it from the real hit flow. The script has no class_name, so it is
# loaded with preload instead of referenced by name.
const StyleRatingScript := preload("res://scripts/combat/style_rating.gd")
# Fighter instance id -> StyleRating tracker for that fighter.
var _style_ratings: Dictionary = {}
# Fighter instance id -> idle seconds accumulated since that fighter's
# last resolved hit (see _tick_style_idle for why whole seconds are
# flushed instead of every frame's delta).
var _style_idle: Dictionary = {}
# Fighter instance id -> true once the fighter is defeated.
var _defeated: Dictionary = {}
# Fighters owed a victory clip: the state machine refuses play_victory
# while the winner is still in a one-shot (usually the killing attack
# itself), so the victory is retried from _process until it lands.
var _pending_victory: Dictionary = {}
# Attacker instance id -> defender instance ids already hit by the
# current attack (one attack cannot hit the same target twice).
var _hits_this_attack: Dictionary = {}
# Fighter instance id -> {signal name: bound Callable} for clean
# disconnect on unregister.
var _connections: Dictionary = {}


# Creates the forwarding bus and the hitbox controller up front.
func _init() -> void:
	event_bus = CombatEventBus.new()
	add_child(event_bus)
	_hitbox = HitboxController.new(Callable(self, "_try_hit"))


# Ticks the timing managers, detects parry clips, and runs the safety
# nets (stuck hitboxes, stuck regen pauses, broken guards still posing
# a block). Called every idle frame while the manager is in the tree.
func _process(delta: float) -> void:
	_prune_freed_fighters()
	_combo.tick(delta)
	_stamina.tick(delta)
	_parry.tick(delta)
	_guard.tick(delta, _fighters, Callable(self, "_is_blocking"))
	for fighter in _fighters:
		_detect_parry_clip(fighter)
		_apply_safety_nets(fighter)
	# Buffered inputs execute on the first frame the fighter is free.
	# This runs here (not in the attack_finished handler) because the
	# state machine exits ATTACK only after the animation_finished
	# signal, which fires after the attack_finished method track — an
	# input executed in the handler would still see a busy fighter.
	for fighter in _fighters:
		var buffered := _combo.peek_buffer(fighter)
		if buffered != &"" and not _is_fighter_busy(fighter):
			_combo.consume_buffer(fighter)
			request_attack(fighter, buffered)
	# Victories owed to winners whose killing attack was still playing
	# when the kill landed (the state machine refuses a new one-shot
	# until the clip ends — same timing reason as the buffered inputs).
	for fighter in _pending_victory.keys():
		if not is_instance_valid(fighter) or is_defeated(fighter):
			_pending_victory.erase(fighter)
			continue
		_play_victory(fighter)
	# Style decay: a live fighter's rating falls while they land
	# nothing (see _tick_style_idle for the whole-second flushing).
	_tick_style_idle(delta)


# Polls active hitboxes for overlaps (the backstop for area_entered).
func _physics_process(_delta: float) -> void:
	if _hitbox != null:
		_hitbox.tick()


# --- Fighter registration ------------------------------------------------

# Registers a fighter handle for hit resolution and connects to its
# attack signals. The handle is the node exposing the FighterController
# API (the real controller, or a test double with the same signals).
func register_fighter(fighter) -> void:
	if fighter == null or _fighters.has(fighter):
		return
	_fighters.append(fighter)
	_stamina.register_fighter(fighter)
	_guard.register_fighter(fighter)
	var key = _fighter_key(fighter)
	var bound := {
		"attack_started": _on_fighter_attack_started.bind(fighter),
		"hitbox_enable": _on_fighter_hitbox_enable.bind(fighter),
		"hitbox_disable": _on_fighter_hitbox_disable.bind(fighter),
		"attack_finished": _on_fighter_attack_finished.bind(fighter),
		"attack_recovery": _on_fighter_attack_recovery.bind(fighter),
	}
	_connections[key] = bound
	if fighter.has_signal("attack_started"):
		fighter.attack_started.connect(bound["attack_started"])
	if fighter.has_signal("hitbox_enable"):
		fighter.hitbox_enable.connect(bound["hitbox_enable"])
	if fighter.has_signal("hitbox_disable"):
		fighter.hitbox_disable.connect(bound["hitbox_disable"])
	if fighter.has_signal("attack_finished"):
		fighter.attack_finished.connect(bound["attack_finished"])
	if fighter.has_signal("attack_recovery"):
		fighter.attack_recovery.connect(bound["attack_recovery"])
	# Parry detection, primary path: the AnimationPlayer's
	# animation_started fires synchronously when a clip starts, so a
	# parry is never missed even though the real fighter's state machine
	# may cut the pose short a frame later (see AI_BEHAVIOR.md §7).
	if fighter.has_method("get_animation_player"):
		var player = fighter.get_animation_player()
		if player is AnimationPlayer:
			var clip_callback := _on_fighter_animation_started.bind(fighter)
			bound["animation_started"] = clip_callback
			player.animation_started.connect(clip_callback)


# Unregisters a fighter: disconnects every signal and drops its combat
# state. Safe to call for a fighter that was never registered.
func unregister_fighter(fighter) -> void:
	if fighter == null:
		return
	var key = _fighter_key(fighter)
	_fighters.erase(fighter)
	_hitbox.disable_hitbox(fighter)
	reset_fighter_state(fighter)
	if _connections.has(key):
		var bound: Dictionary = _connections[key]
		for signal_name in bound:
			var callback: Callable = bound[signal_name]
			if signal_name == "animation_started":
				if fighter.has_method("get_animation_player"):
					var player = fighter.get_animation_player()
					if player is AnimationPlayer and player.animation_started.is_connected(callback):
						player.animation_started.disconnect(callback)
			elif fighter.has_signal(signal_name) and fighter.is_connected(signal_name, callback):
				fighter.disconnect(signal_name, callback)
		_connections.erase(key)


# The other registered fighter, or null when there is only one.
func get_opponent(fighter):
	for other in _fighters:
		if other != fighter and is_instance_valid(other):
			return other
	return null


# True when this fighter is registered.
func is_registered(fighter) -> bool:
	return _fighters.has(fighter)


# --- Weapons ---------------------------------------------------------------

# Equips a weapon on a fighter (logical assignment; attaching the visual
# is the integrator's job — see WeaponController). Returns false for an
# unknown weapon id, keeping the old weapon.
func equip_weapon(fighter, weapon_id: StringName) -> bool:
	return _weapons.equip(fighter, weapon_id)


# The weapon id a fighter holds (Vesper Blade when nothing was equipped).
func get_weapon_id(fighter) -> StringName:
	return _weapons.get_weapon_id(fighter)


# The full WeaponData for a fighter's weapon (never null).
func get_weapon(fighter) -> WeaponData:
	return _weapons.get_weapon(fighter)


# --- Attacks ---------------------------------------------------------------

# The player/input entry point for attacks. Validates the attack (known
# animation, owned by the held weapon, fighter alive and able to afford
# it), spends stamina, then starts the clip through the fighter. Returns
# false when the attack did not start now: a busy fighter gets the input
# buffered (0.15 s) and the buffered attack fires when the fighter frees
# up; an unaffordable or invalid attack is refused outright.
func request_attack(fighter, attack_id: StringName) -> bool:
	if fighter == null or is_defeated(fighter):
		return false
	if AttackData.get_duration(attack_id) <= 0.0:
		push_warning("CombatManager: unknown attack '%s'" % attack_id)
		return false
	var weapon_id := get_weapon_id(fighter)
	if AttackData.weapon_for_attack(attack_id) != weapon_id:
		push_warning("CombatManager: '%s' does not belong to %s" % [attack_id, weapon_id])
		return false
	var weapon := get_weapon(fighter)
	var cost := weapon.stamina_cost_for(attack_id)
	if not _stamina.can_afford(fighter, cost):
		return false
	if _is_fighter_busy(fighter):
		_combo.buffer_attack(fighter, attack_id)
		return false
	if not _stamina.spend(fighter, cost):
		return false
	_prepaid[_fighter_key(fighter)] = attack_id
	if not _start_fighter_attack(fighter, attack_id):
		# The fighter refused (race with the busy check): refund.
		_set_stat(fighter, "current_stamina", float(_stat(fighter, "current_stamina", 0.0)) + cost)
		_prepaid.erase(_fighter_key(fighter))
		return false
	return true


# Combo-aware light attack: follows the chain (Light 1 -> Light 2 ->
# Heavy Finisher). At step 2 the "light" input plays the finisher —
# that is the chain's third hit, not a bug.
func request_light(fighter) -> bool:
	return request_attack(fighter, _combo.next_light_attack(fighter, get_weapon_id(fighter)))


# The weapon's heavy attack (the finisher, outside the light chain).
func request_heavy(fighter) -> bool:
	return request_attack(fighter, _combo.heavy_attack_for(get_weapon_id(fighter)))


# Starts a parry: plays the parry clip through the state machine (or
# the controller's play_animation for doubles), spends the 10 stamina,
# and opens the 0.12 s window. Returns false when the fighter cannot
# parry right now (defeated, or busy attacking / reacting).
func play_parry(fighter) -> bool:
	if fighter == null or is_defeated(fighter) or _is_fighter_busy(fighter):
		return false
	_stamina.spend_parry(fighter)
	_parry_paid[_fighter_key(fighter)] = true
	_parry.open_window(fighter)
	var state_machine = _state_machine_for(fighter)
	if state_machine != null and state_machine.has_method("play_parry"):
		state_machine.play_parry()
	elif fighter.has_method("play_animation"):
		fighter.play_animation(&"parry")
	return true


# True when the fighter cannot start an attack right now (attacking,
# reacting, knocked back, grounded, parrying, or defeated). Prefers the
# state machine's state for real fighters; doubles expose is_busy().
func is_fighter_busy(fighter) -> bool:
	return _is_fighter_busy(fighter)


# --- Hit resolution ----------------------------------------------------------

# Resolves one hit from attacker to defender for the given attack
# animation, using only the contract formula. Called automatically when
# a registered fighter's hitbox enables and the opponent is in reach,
# and directly by tests that want to force a hit. Emits attack_connected
# plus fighter_damaged / fighter_blocked / fighter_parried /
# fighter_defeated as appropriate. Parry is checked first (negates the
# hit entirely), then block (25% chip damage), then the normal hit.
func resolve_hit(attacker, defender, attack_id: StringName) -> void:
	if attacker == null or defender == null:
		return
	if is_defeated(defender) or is_defeated(attacker):
		return
	var heavy := DamageCalculator.is_heavy_attack(attack_id)
	var weapon := get_weapon(attacker)
	# The formula's BaseDamage is the fighter's LIGHT base (contract §0
	# example: Kael heavy critical = 100 x 1.0 x 1.8 x 1.5 = 270) — the
	# heavy multiplier supplies the rest, never the heavy base itself.
	var base_damage := _base_damage_for(attacker)
	var critical := force_critical_next or randf() < critical_chance
	force_critical_next = false
	var hit_data := HitData.new()
	hit_data.attacker = attacker if attacker is Node2D else null
	hit_data.defender = defender if defender is Node2D else null
	hit_data.attack_id = attack_id
	hit_data.weapon_id = get_weapon_id(attacker)
	hit_data.base_damage = base_damage
	hit_data.is_critical = critical
	hit_data.hit_position = _fighter_position(defender) + Vector2(0, -110)
	hit_data.hit_direction = _hit_direction(attacker, defender)
	# Parry first: a defender inside its 0.12 s window negates the hit
	# entirely (contract §0: damage negated, attacker staggered).
	if _parry.is_parry_active(defender):
		hit_data.hit_type = &"parry"
		hit_data.damage_multiplier = 0.0
		hit_data.final_damage = 0.0
		_emit_attack_connected(attacker, defender, hit_data)
		_emit_fighter_parried(defender)
		# Style rating: a parried hit never lands, so it scores like a
		# blocked hit — the attack was stopped, not rewarded.
		_record_style_hit(attacker, attack_id, true)
		_parry.note_successful_parry(defender)
		_stamina.restore_parry(defender)
		_play_hit_reaction(attacker, true)
		return
	# Block second: the defender takes 25% chip damage (contract §0).
	var blocked := _is_blocking(defender)
	var defense_multiplier := DamageCalculator.BLOCKED_DEFENSE_MULTIPLIER if blocked else DamageCalculator.NORMAL_DEFENSE_MULTIPLIER
	var attack_multiplier := DamageCalculator.attack_multiplier_for(attack_id)
	var critical_multiplier := DamageCalculator.CRITICAL_MULTIPLIER if critical else 1.0
	hit_data.damage_multiplier = weapon.damage_multiplier * attack_multiplier * critical_multiplier * defense_multiplier
	hit_data.final_damage = float(DamageCalculator.calculate_damage(base_damage, weapon.damage_multiplier, attack_multiplier, critical_multiplier, defense_multiplier))
	var health := float(_stat(defender, "current_health", 0.0))
	var lethal := health - float(hit_data.final_damage) <= 0.0
	if blocked:
		hit_data.hit_type = &"kill" if lethal else &"block"
	else:
		hit_data.hit_type = &"kill" if lethal else DamageCalculator.hit_type_for(heavy, critical, false, false)
	_emit_attack_connected(attacker, defender, hit_data)
	if blocked:
		_emit_fighter_blocked(defender)
		_stamina.spend_block_contact(defender)
		# Guard pressure: a broken guard staggers the defender and
		# drops the block pose (the guard cannot simply be re-held).
		if _guard.apply_guard_damage(defender, weapon.guard_damage):
			_play_hit_reaction(defender, false)
			if defender.has_method("set_blocking"):
				defender.set_blocking(false)
	# Style rating: every resolved hit scores the attacker — a blocked
	# hit costs points, a clean hit rewards attack variety (StyleRating).
	# Recorded here, before the lethal early-return below, so the
	# killing blow counts toward the rating too. (A parried hit is
	# recorded the same way in the parry branch above.)
	_record_style_hit(attacker, attack_id, blocked)
	_set_stat(defender, "current_health", maxf(0.0, health - float(hit_data.final_damage)))
	_emit_fighter_damaged(defender, float(hit_data.final_damage))
	if lethal:
		_defeated[_fighter_key(defender)] = true
		_emit_fighter_defeated(defender)
		_play_death(defender)
		if not is_defeated(attacker):
			_play_victory(attacker)
		return
	if not blocked:
		_combo.note_hit(attacker, attack_id, hit_data.weapon_id)
		_play_hit_reaction(defender, not heavy and not critical)


# True once the fighter has been defeated (health at zero, the death
# clip playing, or a double reporting itself defeated).
func is_defeated(fighter) -> bool:
	if fighter == null:
		return true
	if bool(_defeated.get(_fighter_key(fighter), false)):
		return true
	if fighter.has_method("is_defeated") and bool(fighter.call("is_defeated")):
		return true
	return float(_stat(fighter, "current_health", 0.0)) <= 0.0


# Clears all per-fighter combat state (combo, guard, parry, hit set,
# defeat flag, regen pause). The integrator calls this on round reset
# alongside the fighter's own reset_stats().
func reset_fighter_state(fighter) -> void:
	if fighter == null:
		return
	_combo.reset(fighter)
	_guard.reset(fighter)
	_parry.reset(fighter)
	_stamina.resume_regen(fighter)
	_prepaid.erase(_fighter_key(fighter))
	_parry_paid.erase(_fighter_key(fighter))
	_pending_victory.erase(fighter)
	_last_clip.erase(_fighter_key(fighter))
	_defeated.erase(_fighter_key(fighter))
	_hits_this_attack.erase(_fighter_key(fighter))
	# A full combat reset also resets the style rating (same fresh
	# state a new round starts from — see reset_style_rating).
	reset_style_rating(fighter)
	if _hitbox != null:
		_hitbox.disable_hitbox(fighter)


# --- Style rating ------------------------------------------------------------

# The style tracker for a fighter, created on first use (a fighter
# that never attacks still has a tracker — at 0 points, STEADY — so
# the HUD can always read a label for either side).
func get_style_rating(fighter):
	if fighter == null:
		return null
	var key = _fighter_key(fighter)
	if not _style_ratings.has(key):
		_style_ratings[key] = StyleRatingScript.new()
	return _style_ratings[key]


# The display label for a fighter's current style tier ("STEADY" ..
# "LEGENDARY!"). Unknown fighters read as STEADY, the fresh rating.
func get_style_label(fighter) -> String:
	var rating = get_style_rating(fighter)
	if rating == null:
		return "STEADY"
	return String(rating.get_label())


# Current style points for a fighter (0 for unknown fighters).
func get_style_points(fighter) -> int:
	var rating = get_style_rating(fighter)
	if rating == null:
		return 0
	return int(rating.get_points())


# Resets a fighter's style rating and idle clock (e.g. at round start:
# SF2-style labels escalate during a round, so each round starts
# fresh at STEADY).
func reset_style_rating(fighter) -> void:
	if fighter == null:
		return
	var rating = get_style_rating(fighter)
	if rating != null:
		rating.reset()
	_style_idle[_fighter_key(fighter)] = 0.0


# Scores one resolved hit for the attacker and restarts their idle
# clock: a hit ends the idle stretch, so the partial second accumulated
# since the previous hit never decays (the fighter was not passive).
func _record_style_hit(attacker, attack_id: StringName, blocked: bool) -> void:
	get_style_rating(attacker).record_hit(String(attack_id), blocked)
	_style_idle[_fighter_key(attacker)] = 0.0


# Decays every live fighter's style rating while they land nothing.
# The decay only runs while the fight is live (both fighters registered
# and neither defeated): no decay during the round break or after a
# defeat, when neither fighter can score anyway.
# Whole seconds only: StyleRating.record_idle ceils its per-call decay
# (ceil(delta * 3)), so calling it every frame at 60 fps would decay
# 1 point per frame — 60/s, twenty times the designed 3/s. Idle time is
# accumulated per fighter and flushed one whole second at a time, which
# keeps the tracker's own 3/s rate and leaves the module untouched.
func _tick_style_idle(delta: float) -> void:
	if delta <= 0.0:
		return
	for fighter in _fighters:
		var opponent = get_opponent(fighter)
		if opponent == null or is_defeated(fighter) or is_defeated(opponent):
			continue
		var key = _fighter_key(fighter)
		var idle: float = float(_style_idle.get(key, 0.0)) + delta
		while idle >= 1.0:
			get_style_rating(fighter).record_idle(1.0)
			idle -= 1.0
		_style_idle[key] = idle


# --- Fighter signal handlers ---------------------------------------------------

# A registered fighter's attack started: clear the per-attack hit set,
# pay stamina when the attack did not come through request_attack (the
# AI calls try_attack directly), pause regeneration, and forward the
# combat-level attack_started signal.
func _on_fighter_attack_started(attack_id: StringName, fighter) -> void:
	_hits_this_attack[_fighter_key(fighter)] = []
	var key = _fighter_key(fighter)
	if _prepaid.get(key, &"") == attack_id:
		_prepaid.erase(key)
	else:
		# Direct try_attack path (AI): spend now, clamped — the attack
		# already started, so it is never refused for stamina here.
		_stamina.spend_clamped(fighter, get_weapon(fighter).stamina_cost_for(attack_id))
	_stamina.pause_regen(fighter)
	_emit_attack_started(fighter, attack_id)


# A registered fighter's hitbox enabled: arm the hitbox for the current
# attack so overlaps (and the distance check) resolve hits.
func _on_fighter_hitbox_enable(fighter) -> void:
	var attack_id := _current_attack(fighter)
	if attack_id == &"":
		return
	var defender = get_opponent(fighter)
	if defender == null:
		return
	_hitbox.enable_hitbox(fighter, attack_id, defender, get_weapon(fighter))


# A registered fighter's hitbox disabled: disarm the hitbox at once.
func _on_fighter_hitbox_disable(fighter) -> void:
	_hitbox.disable_hitbox(fighter)


# A registered fighter's attack finished: the hitbox is off for sure,
# regeneration pauses briefly, and the combo window opens when this
# attack connected (a buffered input fires from _process, on the first
# frame the fighter is actually free — see the comment there).
func _on_fighter_attack_finished(_attack_id: StringName, fighter) -> void:
	_hitbox.disable_hitbox(fighter)
	_stamina.pause_regen_after_attack(fighter)
	_combo.note_attack_finished(fighter)


# The attack_recovery event (active phase ended, recovery begins).
# Informational only: the prototype has no recovery cancels, so a
# buffered input waits for attack_finished (see the P5 anti-cheating
# rule "no auto-cancel"). Kept as a handler so the signal stays wired
# if recovery behaviour is added later.
func _on_fighter_attack_recovery(_fighter) -> void:
	pass


# The AnimationPlayer started a clip: when it is the parry clip, open
# the window (primary detection path — see register_fighter).
func _on_fighter_animation_started(anim_name: StringName, fighter) -> void:
	if anim_name != &"parry":
		return
	var key = _fighter_key(fighter)
	if bool(_parry_paid.get(key, false)):
		_parry_paid.erase(key)
		_parry.open_window(fighter)
	else:
		_stamina.spend_parry(fighter)
		_parry.open_window(fighter)


# --- Hitbox callback ------------------------------------------------------------

# One possible hit from the HitboxController (area overlap, polling, or
# the distance check). Duplicate prevention: the same defender cannot be
# hit twice by the same attack, even if several detection paths fire.
func _try_hit(attacker, defender, attack_id: StringName) -> void:
	if attacker == null or defender == null:
		return
	if not _fighters.has(attacker) or not _fighters.has(defender):
		return
	var key = _fighter_key(attacker)
	var already: Array = _hits_this_attack.get(key, [])
	if already.has(_fighter_key(defender)):
		return
	already.append(_fighter_key(defender))
	_hits_this_attack[key] = already
	resolve_hit(attacker, defender, attack_id)


# --- Reactions --------------------------------------------------------------------

# Plays the defender's hit reaction: a light hit staggers briefly
# (hit_light), a heavy or critical hit knocks back (knockback clip).
# Doubles expose play_hit directly; real fighters go through their
# state machine (the controller has no play_hit of its own).
func _play_hit_reaction(fighter, light: bool) -> void:
	if fighter == null or is_defeated(fighter):
		return
	if fighter.has_method("play_hit"):
		fighter.play_hit(light)
		return
	var state_machine = _state_machine_for(fighter)
	if state_machine != null and state_machine.has_method("play_hit"):
		state_machine.play_hit(light)


# Plays the death clip (terminal in the fighter's state machine).
func _play_death(fighter) -> void:
	if fighter == null:
		return
	if fighter.has_method("play_death"):
		fighter.play_death()
		return
	var state_machine = _state_machine_for(fighter)
	if state_machine != null and state_machine.has_method("play_death"):
		state_machine.play_death()


# Plays the victory clip on the match winner. The state machine
# refuses a new one-shot while the fighter is still in one (the winner
# is usually mid-attack when the kill lands), so a refused victory is
# recorded as pending and retried from _process until the attack clip
# ends and the state machine accepts it.
func _play_victory(fighter) -> void:
	if fighter == null or is_defeated(fighter):
		return
	var state_machine = _state_machine_for(fighter)
	if state_machine != null and state_machine.has_method("play_victory"):
		state_machine.play_victory()
		if int(state_machine.get("current_state")) == FighterStateMachine.State.VICTORY:
			_pending_victory.erase(fighter)
		else:
			_pending_victory[fighter] = true
	elif fighter.has_method("play_animation"):
		fighter.play_animation(&"victory")


# --- Per-frame safety nets ----------------------------------------------------------

# Parry detection backstop (see register_fighter): when the fighter's
# AnimationPlayer is on the parry clip and was not a moment ago, the
# parry started — open the window and pay the cost (unless play_parry
# already paid it).
func _detect_parry_clip(fighter) -> void:
	if not fighter.has_method("get_animation_player"):
		return
	var player = fighter.get_animation_player()
	if not (player is AnimationPlayer):
		return
	var key = _fighter_key(fighter)
	var current: StringName = player.current_animation
	if current == &"parry" and String(_last_clip.get(key, &"")) != "parry":
		if bool(_parry_paid.get(key, false)):
			_parry_paid.erase(key)
			_parry.open_window(fighter)
		else:
			_stamina.spend_parry(fighter)
			_parry.open_window(fighter)
		_last_clip[key] = current
	elif current != &"parry":
		_last_clip[key] = current


# Safety nets, run every frame per fighter:
# - a hitbox left active after its attack was interrupted is disabled;
# - regeneration stuck at zero outside any attack/block/pause is restored;
# - a broken guard still holding the block pose is forced off.
func _apply_safety_nets(fighter) -> void:
	if _hitbox != null and _hitbox.is_active(fighter) and not _is_attacking(fighter):
		_hitbox.disable_hitbox(fighter)
	if _stamina.is_regen_paused(fighter) and not _is_attacking(fighter) and not _is_blocking(fighter) and not _stamina.has_pause_timer(fighter):
		_stamina.resume_regen(fighter)
	if _guard.is_guard_broken(fighter) and _is_blocking(fighter) and fighter.has_method("set_blocking"):
		fighter.set_blocking(false)


# Removes freed fighters from the registry so later loops never touch
# a dead handle.
func _prune_freed_fighters() -> void:
	for fighter in _fighters.duplicate():
		if not is_instance_valid(fighter):
			_fighters.erase(fighter)


# --- Helpers -------------------------------------------------------------------------

# Base damage for a fighter's attack: the character's light/heavy stat.
# The contract's BaseDamage for a fighter: always the LIGHT base (the
# heavy multiplier supplies the rest — see resolve_hit). The heavy
# values in BASE_DAMAGE are the derived products, not inputs.
func _base_damage_for(fighter) -> float:
	var stats: Dictionary = BASE_DAMAGE.get(String(_stat(fighter, "character_id", "kael")), {})
	return float(stats.get("light", FALLBACK_LIGHT_DAMAGE))


# True while the fighter is mid-attack. Prefers the state machine's
# state for real fighters (it is the only source that knows an attack
# was interrupted); doubles report through current_attack.
func _is_attacking(fighter) -> bool:
	var state_machine = _state_machine_for(fighter)
	if state_machine != null:
		return int(state_machine.get("current_state")) == FighterStateMachine.State.ATTACK
	return String(_stat(fighter, "current_attack", &"")) != ""


# True while the fighter cannot start an attack (see is_fighter_busy).
func _is_fighter_busy(fighter) -> bool:
	if fighter == null or is_defeated(fighter):
		return true
	if fighter.has_method("is_busy"):
		return bool(fighter.call("is_busy"))
	var state_machine = _state_machine_for(fighter)
	if state_machine != null:
		var state := int(state_machine.get("current_state"))
		return state == FighterStateMachine.State.ATTACK or state == FighterStateMachine.State.HIT or state == FighterStateMachine.State.KNOCKBACK or state == FighterStateMachine.State.GROUNDED or state == FighterStateMachine.State.GET_UP or state == FighterStateMachine.State.DEATH or state == FighterStateMachine.State.PARRY
	return String(_stat(fighter, "current_attack", &"")) != ""


# True while the fighter is holding block. A broken guard never counts
# as blocking, even when the pose is still held. Doubles expose their
# own `blocking` flag; real fighters go through the state machine.
func _is_blocking(fighter) -> bool:
	if fighter == null:
		return false
	if _guard.is_guard_broken(fighter):
		return false
	if fighter.get("blocking") != null:
		return bool(fighter.get("blocking"))
	var state_machine = _state_machine_for(fighter)
	if state_machine != null:
		return int(state_machine.get("current_state")) == FighterStateMachine.State.BLOCK
	return false


# The attack clip the fighter is currently playing, or "".
func _current_attack(fighter) -> StringName:
	return StringName(String(_stat(fighter, "current_attack", &"")))


# The fighter's state machine node (a sibling of the controller under
# FighterRoot), or null for doubles that have none.
func _state_machine_for(fighter):
	if fighter == null or not (fighter is Node):
		return null
	var parent = fighter.get_parent()
	if parent == null:
		return null
	return parent.get_node_or_null("FighterStateMachine")


# Starts an attack clip on the fighter. Doubles and real fighters both
# expose try_attack with the same contract (false when busy).
func _start_fighter_attack(fighter, attack_id: StringName) -> bool:
	if fighter.has_method("try_attack"):
		return bool(fighter.call("try_attack", attack_id))
	return false


# World position of a fighter handle (body position for real fighters).
func _fighter_position(fighter) -> Vector2:
	if fighter is Node2D:
		return (fighter as Node2D).global_position
	if fighter is Node:
		var parent = fighter.get_parent()
		if parent is Node2D:
			return (parent as Node2D).global_position
	return Vector2.ZERO


# Unit direction from attacker to defender on the facing axis (the
# prototype is a side view; hits travel horizontally).
func _hit_direction(attacker, defender) -> Vector2:
	var delta_x := _fighter_position(defender).x - _fighter_position(attacker).x
	if delta_x > 0.0:
		return Vector2.RIGHT
	if delta_x < 0.0:
		return Vector2.LEFT
	return Vector2.RIGHT if int(_stat(attacker, "facing_direction", 1)) == 1 else Vector2.LEFT


# Reads a stat from a fighter handle, falling back to the default when
# the handle has no such property.
func _stat(fighter, stat_name: String, default_value):
	if fighter == null:
		return default_value
	var value = fighter.get(stat_name)
	if value != null:
		return value
	return default_value


# Writes a stat on a fighter handle (no-op when the handle has no such
# property).
func _set_stat(fighter, stat_name: String, value) -> void:
	if fighter != null and fighter.get(stat_name) != null:
		fighter.set(stat_name, value)


# Dictionary key for a fighter handle (instance id for Nodes).
func _fighter_key(fighter):
	if fighter is Object:
		return fighter.get_instance_id()
	return fighter


# --- Signal forwarding: every emit goes to this node and the bus. ---

func _emit_attack_started(attacker, attack_id: StringName) -> void:
	attack_started.emit(attacker, attack_id)
	event_bus.attack_started.emit(attacker, attack_id)


func _emit_attack_connected(attacker, defender, hit_data) -> void:
	attack_connected.emit(attacker, defender, hit_data)
	event_bus.attack_connected.emit(attacker, defender, hit_data)


func _emit_fighter_damaged(fighter, damage: float) -> void:
	fighter_damaged.emit(fighter, damage)
	event_bus.fighter_damaged.emit(fighter, damage)


func _emit_fighter_blocked(fighter) -> void:
	fighter_blocked.emit(fighter)
	event_bus.fighter_blocked.emit(fighter)


func _emit_fighter_parried(fighter) -> void:
	fighter_parried.emit(fighter)
	event_bus.fighter_parried.emit(fighter)


func _emit_fighter_defeated(fighter) -> void:
	fighter_defeated.emit(fighter)
	event_bus.fighter_defeated.emit(fighter)
