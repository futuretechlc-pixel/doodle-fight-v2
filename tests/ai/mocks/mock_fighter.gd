# TEST DOUBLE — MockFighter.
# Stands in for Package 1's FighterController (same public method set,
# same signals) so the AI and game-flow tests can run without the rig.
# It is NOT production code: it simulates the fighter's behaviour with
# fixed attack timelines from the contract clip table (§12) instead of
# AnimationPlayer clips, and it must never ship in a game scene. When
# Package 3's real combat manager exists, this file and the other mocks
# are replaced by the real fighters + real manager; no Package 5
# production file imports anything from tests/.
# The handle convention: a MockFighter IS the fighter handle (the node
# exposing the FighterController API). It is a Node2D so its
# global_position is the body position the AI measures distance from.
class_name MockFighter
extends Node2D

# Fighter-local event signals, exact names from contract §13.
signal attack_started(attack_id: StringName)
signal hitbox_enable
signal hitbox_disable
signal trail_enable
signal trail_disable
signal sound_whoosh
signal attack_recovery
signal attack_finished(attack_id: StringName)
signal facing_changed(direction: int)

# Clip lengths in seconds (contract §12), used to simulate the attack
# timeline: hitbox on at the anticipation end, off at the active end,
# finished at the clip end.
const ATTACK_DURATIONS := {
	&"vesper_light_1": 0.75, &"vesper_light_2": 0.83, &"vesper_heavy": 1.33,
	&"twin_light_1": 0.58, &"twin_light_2": 0.58, &"twin_heavy": 1.00,
	&"reaver_light": 0.92, &"reaver_heavy": 1.50,
}
# Attack phase boundaries in seconds. Vesper Light 1 uses the contract's
# exact 0.20/0.35; every other attack uses the proportional windows
# (first ~27% anticipation, next ~20% active — contract §12).
const ATTACK_PHASES := {
	&"vesper_light_1": {"ant_end": 0.20, "act_end": 0.35},
}
# Every animation name the mock accepts (contract §11).
const KNOWN_ANIMATIONS: Array[StringName] = [
	&"idle", &"walk", &"run", &"jump_start", &"jump_air", &"jump_land",
	&"crouch", &"crouch_idle", &"block_start", &"block_loop", &"parry",
	&"vesper_light_1", &"vesper_light_2", &"vesper_heavy",
	&"twin_light_1", &"twin_light_2", &"twin_heavy",
	&"reaver_light", &"reaver_heavy",
	&"hit_light", &"hit_heavy", &"knockback", &"grounded", &"get_up",
	&"death", &"victory",
]
# Parry window length in seconds (contract §0: 0.12 s).
const PARRY_WINDOW := 0.12
# Hit reaction length (hit_light clip, contract §12).
const HIT_REACT_DURATION := 0.67

# Fighter stats (mirrors the FighterController exports).
var character_id: String = "kael"
var accent_color: Color = Color("42E9FF")
var move_speed: float = 260.0
var jump_velocity: float = -420.0
var max_health: float = 1000.0
var max_stamina: float = 100.0
var stamina_regen: float = 18.0
var facing_direction: int = 1
var controls_enabled: bool = true
var current_health: float = 1000.0
var current_stamina: float = 100.0
var current_attack: StringName = &""
# Weapon and damage stats the mock combat manager reads (Package 3's
# WeaponData owns these in production; the mock keeps them here).
var weapon_id: String = "vesper_blade"
var light_damage: float = 100.0
var heavy_damage: float = 180.0
# Test probes: blocking state, hitbox state, parry window, and how many
# attacks started (lets tests count attacks without signal bookkeeping).
var blocking: bool = false
var hitbox_enabled: bool = false
var parry_window_remaining: float = 0.0
var attack_count: int = 0

var _move_direction: float = 0.0
var _crouching: bool = false
var _attacking: bool = false
var _attack_timer: float = 0.0
var _attack_duration: float = 0.0
var _attack_ant_end: float = 0.0
var _attack_act_end: float = 0.0
var _hitbox_on_fired: bool = false
var _hitbox_off_fired: bool = false
var _stagger_timer: float = 0.0
var _defeated: bool = false
var _current_clip: StringName = &"idle"


# Steps the mock: walks, regenerates stamina, runs the attack timeline
# (hitbox on/off, finish), and counts the parry window and stagger down.
# Tests call this with fixed timesteps; production fighters use their
# own _physics_process instead.
func advance(delta: float) -> void:
	if _defeated:
		return
	global_position.x += _move_direction * move_speed * delta
	current_stamina = minf(max_stamina, current_stamina + stamina_regen * delta)
	if parry_window_remaining > 0.0:
		parry_window_remaining = maxf(0.0, parry_window_remaining - delta)
	if _stagger_timer > 0.0:
		_stagger_timer = maxf(0.0, _stagger_timer - delta)
	if not _attacking:
		return
	_attack_timer += delta
	if not _hitbox_on_fired and _attack_timer >= _attack_ant_end:
		_hitbox_on_fired = true
		hitbox_enabled = true
		hitbox_enable.emit()
	if not _hitbox_off_fired and _attack_timer >= _attack_act_end:
		_hitbox_off_fired = true
		hitbox_enabled = false
		hitbox_disable.emit()
		attack_recovery.emit()
	if _attack_timer >= _attack_duration:
		_attacking = false
		var finished_attack := current_attack
		current_attack = &""
		_current_clip = &"idle"
		attack_finished.emit(finished_attack)


# Restores full health and stamina (round start, test setup).
func reset_stats() -> void:
	current_health = max_health
	current_stamina = max_stamina
	_defeated = false
	_attacking = false
	_stagger_timer = 0.0
	hitbox_enabled = false
	parry_window_remaining = 0.0
	current_attack = &""


# Sets the desired walk direction (-1 left, 0 still, 1 right). Mirrors
# the real controller: walking turns the fighter to face the movement.
func set_move_direction(direction: float) -> void:
	_move_direction = clampf(direction, -1.0, 1.0)
	if _move_direction != 0.0:
		face_direction(1 if _move_direction > 0.0 else -1)


# Jump is a no-op in the mock (no physics body); kept so the method set
# matches the real controller.
func request_jump() -> void:
	pass


# Holds or releases the crouch pose. Crouching blocks walking.
func set_crouching(value: bool) -> void:
	_crouching = value
	if value:
		_move_direction = 0.0


# Holds or releases the block pose. Blocking also stops walking.
func set_blocking(value: bool) -> void:
	blocking = value
	if value:
		_move_direction = 0.0


# Turns the fighter (mock has no SkeletonContainer; the direction value
# is what matters, and facing_changed is emitted like the real one).
func face_direction(direction: int) -> void:
	if direction == 0 or direction == facing_direction:
		return
	facing_direction = 1 if direction > 0 else -1
	facing_changed.emit(facing_direction)


# Plays a non-attack animation by name. Parry opens the 0.12 s parry
# window; anything else just records the clip. Returns false for
# unknown names, like the real controller.
func play_animation(anim_name: StringName) -> bool:
	if not KNOWN_ANIMATIONS.has(anim_name):
		return false
	_current_clip = anim_name
	if anim_name == &"parry":
		parry_window_remaining = PARRY_WINDOW
	return true


# Starts an attack clip. Returns false when the name is not an attack
# or the fighter is busy (attacking, staggered, parrying, defeated) —
# the same rule as the real fighter state machine.
func try_attack(anim_name: StringName) -> bool:
	if not ATTACK_DURATIONS.has(anim_name):
		return false
	if _defeated or _attacking or _stagger_timer > 0.0 or parry_window_remaining > 0.0:
		return false
	_attacking = true
	_attack_timer = 0.0
	_attack_duration = float(ATTACK_DURATIONS[anim_name])
	var phases: Dictionary = ATTACK_PHASES.get(anim_name, {
		"ant_end": _attack_duration * 0.27,
		"act_end": _attack_duration * 0.47,
	})
	_attack_ant_end = float(phases["ant_end"])
	_attack_act_end = float(phases["act_end"])
	_hitbox_on_fired = false
	_hitbox_off_fired = false
	current_attack = anim_name
	_current_clip = anim_name
	attack_count += 1
	attack_started.emit(anim_name)
	trail_enable.emit()
	sound_whoosh.emit()
	return true


# Returns the socket with this name. The mock has no skeleton, so this
# always returns null; kept so the method set matches the real API.
func get_socket(_socket_name: String):
	return null


# Returns the bone with this name. The mock has no skeleton, so this
# always returns null; kept so the method set matches the real API.
func get_bone(_bone_name: String):
	return null


# Plays a hit reaction. Light hits stagger briefly; heavy hits stagger
# longer (the knockback clip length). During the stagger, try_attack
# refuses — the same rule as the real fighter state machine.
func play_hit(light: bool) -> void:
	if _defeated:
		return
	_stagger_timer = HIT_REACT_DURATION if light else 1.0
	_current_clip = &"hit_light" if light else &"knockback"


# Plays the death clip. Terminal: the mock stops moving and attacking.
func play_death() -> void:
	_defeated = true
	_attacking = false
	hitbox_enabled = false
	_current_clip = &"death"


# True once the fighter has been defeated.
func is_defeated() -> bool:
	return _defeated


# True while the fighter cannot start an attack (attacking, staggered,
# parrying, or defeated). Test probe for the "no attack during
# recovery" rule.
func is_busy() -> bool:
	return _attacking or _stagger_timer > 0.0 or parry_window_remaining > 0.0 or _defeated


# Current animation clip (test probe).
func get_current_clip() -> StringName:
	return _current_clip
