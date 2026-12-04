# Fighter state machine — picks the animation clip for the fighter's
# current situation and drives the AnimationPlayer directly.
# Contract reference: docs/FIGHTER_CONTRACT.md §14.
# No AnimationTree is used in the prototype: this node is the only driver.
# Loop states (idle, walk, run, jump, crouch, block) follow the physics
# context every frame; one-shot states (attacks, hits, parry, death,
# victory) play once and return to idle when the clip finishes.
class_name FighterStateMachine
extends Node

# States. GET_UP only follows GROUNDED; DEATH is terminal.
enum State { IDLE, WALK, RUN, JUMP, CROUCH, BLOCK, PARRY, ATTACK, HIT, KNOCKBACK, GROUNDED, GET_UP, DEATH, VICTORY }

# The state the fighter is in right now.
var current_state: int = State.IDLE
# Attack clip currently playing, or empty when not attacking.
var current_attack: StringName = &""

var _controller: FighterController
var _player: AnimationPlayer
# Clip the one-shot state returns to when it finishes (usually IDLE).
var _one_shot_next: int = State.IDLE
# True while the fighter is in a one-shot state.
var _in_one_shot: bool = false


# Wires the machine to its controller and animation player. Called once
# from FighterController._ready, before any update runs.
func setup(controller: FighterController, player: AnimationPlayer) -> void:
	_controller = controller
	_player = player
	_change_state(State.IDLE, FighterAnimationData.Anim.IDLE)


# Resets the fighter to the idle state, leaving DEATH and any
# one-shot (attack, hit, knockback) behind. Used by
# FighterController.reset_stats on round reset: without it a fighter
# defeated in round 1 stays in DEATH for the whole of round 2, because
# DEATH is a terminal state (update() returns early and never leaves
# it), even though health and stamina were restored.
func reset() -> void:
	_in_one_shot = false
	_one_shot_next = State.IDLE
	current_attack = &""
	_change_state(State.IDLE, FighterAnimationData.Anim.IDLE)


# Picks the loop state from the physics context. One-shot states keep
# control until their clip finishes; DEATH never leaves.
func update(_delta: float, ctx: Dictionary) -> void:
	if current_state == State.DEATH or _in_one_shot:
		return
	if not bool(ctx["on_floor"]):
		_change_state(State.JUMP, FighterAnimationData.Anim.JUMP_AIR)
		return
	if bool(ctx["blocking"]):
		_change_state(State.BLOCK, FighterAnimationData.Anim.BLOCK_LOOP)
		return
	if bool(ctx["crouching"]):
		_change_state(State.CROUCH, FighterAnimationData.Anim.CROUCH_IDLE)
		return
	var speed := float(ctx["speed"])
	if speed > 200.0:
		_change_state(State.RUN, FighterAnimationData.Anim.RUN)
	elif speed > 1.0:
		_change_state(State.WALK, FighterAnimationData.Anim.WALK)
	else:
		_change_state(State.IDLE, FighterAnimationData.Anim.IDLE)


# Starts an attack clip. Returns false when the fighter is busy (already
# attacking, hit, knocked back, or defeated) — attacks never interrupt
# those states, and there is no silent fallback to another attack.
func start_attack(anim_name: StringName) -> bool:
	if current_state == State.DEATH or _in_one_shot:
		return false
	current_attack = anim_name
	_play_one_shot(anim_name, State.IDLE)
	current_state = State.ATTACK
	return true


# Plays a hit reaction. Light hits use hit_light, heavy hits knock the
# fighter back (knockback clip) instead.
func play_hit(light: bool) -> void:
	if current_state == State.DEATH:
		return
	if light:
		_play_one_shot(FighterAnimationData.Anim.HIT_LIGHT, State.IDLE)
		current_state = State.HIT
	else:
		_play_one_shot(FighterAnimationData.Anim.KNOCKBACK, State.IDLE)
		current_state = State.KNOCKBACK


# Plays the parry clip once, then returns to idle. The 0.12 s parry window
# itself is Package 3's timing; this only owns the animation.
func play_parry() -> void:
	if current_state == State.DEATH or _in_one_shot:
		return
	_play_one_shot(FighterAnimationData.Anim.PARRY, State.IDLE)
	current_state = State.PARRY


# Drops the fighter to the ground; on the grounded clip's end it gets up
# (GET_UP) and then returns to idle. Used by Package 3 for knockdowns.
func play_grounded() -> void:
	if current_state == State.DEATH:
		return
	_play_one_shot(FighterAnimationData.Anim.GROUNDED, State.GET_UP)
	current_state = State.GROUNDED


# Plays the death clip. Terminal: update() never leaves this state.
func play_death() -> void:
	_play_one_shot(FighterAnimationData.Anim.DEATH, State.DEATH)
	current_state = State.DEATH


# Plays the victory clip once, then returns to idle.
func play_victory() -> void:
	if current_state == State.DEATH or _in_one_shot:
		return
	_play_one_shot(FighterAnimationData.Anim.VICTORY, State.IDLE)
	current_state = State.VICTORY


# Exits one-shot states when their clip ends. GROUNDED chains into GET_UP;
# everything else returns to the state recorded when the shot started.
# Called from FighterController._on_animation_finished.
func on_animation_finished(_anim_name: StringName) -> void:
	if not _in_one_shot:
		return
	_in_one_shot = false
	if current_state == State.GROUNDED:
		_play_one_shot(FighterAnimationData.Anim.GET_UP, State.IDLE)
		current_state = State.GET_UP
		return
	if current_state == State.ATTACK:
		current_attack = &""
	current_state = _one_shot_next
	if current_state != State.DEATH:
		# Re-evaluate the loop state on the next update() call; until then
		# the finished clip's last pose simply holds for one frame.
		pass


# Switches to a looping clip. Replaying the clip that is already playing
# is a no-op, so walk/run do not restart every physics frame.
func _change_state(new_state: int, clip: StringName) -> void:
	if current_state == new_state and _player.is_playing() and _player.current_animation == clip:
		return
	current_state = new_state
	_controller.play_animation(clip)


# Starts a clip that plays once and then hands control back. The state
# machine ignores update() until the clip's finished signal arrives.
func _play_one_shot(clip: StringName, next_state: int) -> void:
	_one_shot_next = next_state
	_in_one_shot = true
	_controller.play_animation(clip)
