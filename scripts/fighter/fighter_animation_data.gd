# Fighter animation data — the declarative source of truth for every clip.
# Contract reference: docs/FIGHTER_CONTRACT.md §11, §12, §14.
# The builder (fighter_animation_builder.gd) turns this data into
# AnimationPlayer clips at runtime, sampling the pose keys at 12 FPS.
# Rotation values are radians, applied on top of each bone's rest pose:
# positive rotates a limb backward and leans the spine/head forward
# (see the guide for the sign convention). Position values are small
# offsets from the bone's rest position, used only for the pelvis bob.
# No damage or effect logic lives here; clips only move bones and fire
# the method-call events the builder adds for attack clips.
class_name FighterAnimationData
extends RefCounted

# Animation name constants. Other packages must use these, never string
# literals (contract §14): Anim.IDLE, Anim.VESPER_LIGHT_1, ...
class Anim:
	const IDLE := &"idle"
	const WALK := &"walk"
	const RUN := &"run"
	const JUMP_START := &"jump_start"
	const JUMP_AIR := &"jump_air"
	const JUMP_LAND := &"jump_land"
	const CROUCH := &"crouch"
	const CROUCH_IDLE := &"crouch_idle"
	const BLOCK_START := &"block_start"
	const BLOCK_LOOP := &"block_loop"
	const PARRY := &"parry"
	const HIT_LIGHT := &"hit_light"
	const HIT_HEAVY := &"hit_heavy"
	const KNOCKBACK := &"knockback"
	const GROUNDED := &"grounded"
	const GET_UP := &"get_up"
	const DEATH := &"death"
	const VICTORY := &"victory"
	const VESPER_LIGHT_1 := &"vesper_light_1"
	const VESPER_LIGHT_2 := &"vesper_light_2"
	const VESPER_HEAVY := &"vesper_heavy"
	const TWIN_LIGHT_1 := &"twin_light_1"
	const TWIN_LIGHT_2 := &"twin_light_2"
	const TWIN_HEAVY := &"twin_heavy"
	const REAVER_LIGHT := &"reaver_light"
	const REAVER_HEAVY := &"reaver_heavy"


# Attack clips (the ones that carry method-call event tracks).
const ATTACKS: Array[StringName] = [
	Anim.VESPER_LIGHT_1, Anim.VESPER_LIGHT_2, Anim.VESPER_HEAVY,
	Anim.TWIN_LIGHT_1, Anim.TWIN_LIGHT_2, Anim.TWIN_HEAVY,
	Anim.REAVER_LIGHT, Anim.REAVER_HEAVY,
]

# Clips that loop (idle, walk, run, jump_air, crouch_idle, block_loop).
const LOOP_CLIPS: Array[StringName] = [
	Anim.IDLE, Anim.WALK, Anim.RUN, Anim.JUMP_AIR, Anim.CROUCH_IDLE, Anim.BLOCK_LOOP,
]

# Exact phase boundaries (seconds) for attacks whose timing the contract
# pins down. Other attacks use the proportional windows (first ~27%
# anticipation, next ~20% active, remainder recovery — contract §12).
const ATTACK_PHASES := {
	Anim.VESPER_LIGHT_1: {"ant_end": 0.20, "act_end": 0.35},
}

# Clip table: duration in seconds (contract §12) and pose keys.
# Each key: {"t": time, "rot": {bone: radians}, "pos": {bone: Vector2}}.
# "pos" is optional and only used for the pelvis bob. Bones not listed in
# a key keep their previous pose; the builder inserts the rest pose at t=0
# and holds the last pose to the clip end.
const CLIPS := {
	# Idle fighting stance (2026-12-02 rear-boot plant fix): Kael stands in
	# a wide guard — rear leg stepped well back so the rear boot clears the
	# front leg, front leg slightly forward, front arm extended with the
	# blade out, rear arm swung back. The stance is keyed at EVERY key so
	# the breathing sway (t=0.5/1.5) never collapses it back to the rest
	# pose: thigh_l +0.58, shin_l -0.35, foot_l -0.03 plant the rear boot
	# FLAT on the ground line (two-link IK from the hip at (0,-81):
	# ankle (-44,-8), sole +8, the same ground line as the front boot's
	# sole +9.6 — the previous +1.10/-0.35/-0.40 left the rear sole ~25
	# world px (~57 screen px) above the front sole because the leg at
	# that reach cannot touch the floor without dropping the pelvis).
	# The rear ankle stays at x -44, ~72 world px behind the front ankle,
	# so the stance keeps its step-out and the rear boot stays clear of
	# the front leg. The breathing keys only nudge the spine/head/arms by
	# the original +/-0.06, never the legs or pelvis, so the planted rear
	# sole cannot lift off the ground line mid-breath.
	Anim.IDLE: {"duration": 2.00, "keys": [
		{"t": 0.00, "rot": {"thigh_l": 0.58, "shin_l": -0.35, "foot_l": -0.03, "thigh_r": -0.25, "shin_r": 0.10, "foot_r": 0.15, "upper_arm_l": 0.85, "upper_arm_r": -1.50, "forearm_r": 0.25}},
		{"t": 0.50, "rot": {"spine_upper": 0.04, "upper_arm_r": -1.56, "upper_arm_l": 0.79, "head": 0.03, "thigh_l": 0.58, "shin_l": -0.35, "foot_l": -0.03, "thigh_r": -0.25, "shin_r": 0.10, "foot_r": 0.15, "forearm_r": 0.25}},
		{"t": 1.00, "rot": {"thigh_l": 0.58, "shin_l": -0.35, "foot_l": -0.03, "thigh_r": -0.25, "shin_r": 0.10, "foot_r": 0.15, "upper_arm_l": 0.85, "upper_arm_r": -1.50, "forearm_r": 0.25}},
		{"t": 1.50, "rot": {"spine_upper": 0.04, "upper_arm_r": -1.56, "upper_arm_l": 0.79, "head": -0.02, "thigh_l": 0.58, "shin_l": -0.35, "foot_l": -0.03, "thigh_r": -0.25, "shin_r": 0.10, "foot_r": 0.15, "forearm_r": 0.25}},
		{"t": 2.00, "rot": {"thigh_l": 0.58, "shin_l": -0.35, "foot_l": -0.03, "thigh_r": -0.25, "shin_r": 0.10, "foot_r": 0.15, "upper_arm_l": 0.85, "upper_arm_r": -1.50, "forearm_r": 0.25}},
	]},
	Anim.WALK: {"duration": 1.00, "keys": [
		{"t": 0.00, "rot": {"thigh_l": -0.45, "thigh_r": 0.45, "shin_l": 0.25, "shin_r": -0.15, "upper_arm_l": 0.30, "upper_arm_r": -0.30, "spine_upper": 0.03}, "pos": {"pelvis": Vector2(0, -2)}},
		{"t": 0.25, "rot": {"thigh_l": 0.0, "thigh_r": 0.0, "shin_l": 0.50, "shin_r": 0.0, "upper_arm_l": 0.0, "upper_arm_r": 0.0}, "pos": {"pelvis": Vector2(0, 0)}},
		{"t": 0.50, "rot": {"thigh_l": 0.45, "thigh_r": -0.45, "shin_l": -0.15, "shin_r": 0.25, "upper_arm_l": -0.30, "upper_arm_r": 0.30, "spine_upper": 0.03}, "pos": {"pelvis": Vector2(0, -2)}},
		{"t": 0.75, "rot": {"thigh_l": 0.0, "thigh_r": 0.0, "shin_l": 0.0, "shin_r": 0.50, "upper_arm_l": 0.0, "upper_arm_r": 0.0}, "pos": {"pelvis": Vector2(0, 0)}},
		{"t": 1.00, "rot": {"thigh_l": -0.45, "thigh_r": 0.45, "shin_l": 0.25, "shin_r": -0.15, "upper_arm_l": 0.30, "upper_arm_r": -0.30, "spine_upper": 0.03}, "pos": {"pelvis": Vector2(0, -2)}},
	]},
	Anim.RUN: {"duration": 1.00, "keys": [
		{"t": 0.00, "rot": {"thigh_l": -0.70, "thigh_r": 0.70, "shin_l": 0.30, "shin_r": -0.50, "upper_arm_l": 0.50, "upper_arm_r": -0.50, "spine_upper": 0.12}, "pos": {"pelvis": Vector2(0, -3)}},
		{"t": 0.25, "rot": {"thigh_l": 0.10, "thigh_r": -0.10, "shin_l": 0.80, "shin_r": 0.20, "upper_arm_l": 0.0, "upper_arm_r": 0.0, "spine_upper": 0.12}, "pos": {"pelvis": Vector2(0, 0)}},
		{"t": 0.50, "rot": {"thigh_l": 0.70, "thigh_r": -0.70, "shin_l": -0.50, "shin_r": 0.30, "upper_arm_l": -0.50, "upper_arm_r": 0.50, "spine_upper": 0.12}, "pos": {"pelvis": Vector2(0, -3)}},
		{"t": 0.75, "rot": {"thigh_l": -0.10, "thigh_r": 0.10, "shin_l": 0.20, "shin_r": 0.80, "upper_arm_l": 0.0, "upper_arm_r": 0.0, "spine_upper": 0.12}, "pos": {"pelvis": Vector2(0, 0)}},
		{"t": 1.00, "rot": {"thigh_l": -0.70, "thigh_r": 0.70, "shin_l": 0.30, "shin_r": -0.50, "upper_arm_l": 0.50, "upper_arm_r": -0.50, "spine_upper": 0.12}, "pos": {"pelvis": Vector2(0, -3)}},
	]},
	Anim.JUMP_START: {"duration": 0.33, "keys": [
		{"t": 0.00, "rot": {}},
		{"t": 0.15, "rot": {"thigh_l": 0.50, "thigh_r": 0.50, "shin_l": -0.80, "shin_r": -0.80, "spine_upper": 0.20, "upper_arm_r": -0.40, "upper_arm_l": -0.40}},
		{"t": 0.33, "rot": {"thigh_l": -0.20, "thigh_r": -0.20, "shin_l": -0.20, "shin_r": -0.20, "spine_upper": 0.05, "upper_arm_r": -0.50, "upper_arm_l": -0.50}},
	]},
	Anim.JUMP_AIR: {"duration": 0.33, "keys": [
		{"t": 0.00, "rot": {"thigh_l": 0.50, "thigh_r": -0.20, "shin_l": -1.00, "shin_r": -0.60, "upper_arm_r": -0.60, "upper_arm_l": -0.30, "spine_upper": 0.05}},
		{"t": 0.33, "rot": {"thigh_l": 0.50, "thigh_r": -0.20, "shin_l": -1.00, "shin_r": -0.60, "upper_arm_r": -0.60, "upper_arm_l": -0.30, "spine_upper": 0.05}},
	]},
	Anim.JUMP_LAND: {"duration": 0.33, "keys": [
		{"t": 0.00, "rot": {"thigh_l": 0.70, "thigh_r": 0.70, "shin_l": -1.10, "shin_r": -1.10, "spine_upper": 0.25, "upper_arm_r": -0.50, "upper_arm_l": -0.50}},
		{"t": 0.33, "rot": {}},
	]},
	Anim.CROUCH: {"duration": 0.50, "keys": [
		{"t": 0.00, "rot": {}},
		{"t": 0.25, "rot": {"thigh_l": 0.60, "thigh_r": 0.60, "shin_l": -0.90, "shin_r": -0.90, "spine_upper": 0.22, "head": 0.08, "upper_arm_r": -0.30, "upper_arm_l": -0.30}},
		{"t": 0.50, "rot": {"thigh_l": 0.60, "thigh_r": 0.60, "shin_l": -0.90, "shin_r": -0.90, "spine_upper": 0.22, "head": 0.08, "upper_arm_r": -0.30, "upper_arm_l": -0.30}},
	]},
	Anim.CROUCH_IDLE: {"duration": 1.00, "keys": [
		{"t": 0.00, "rot": {"thigh_l": 0.60, "thigh_r": 0.60, "shin_l": -0.90, "shin_r": -0.90, "spine_upper": 0.22, "head": 0.08}},
		{"t": 0.50, "rot": {"thigh_l": 0.60, "thigh_r": 0.60, "shin_l": -0.90, "shin_r": -0.90, "spine_upper": 0.25, "head": 0.08}},
		{"t": 1.00, "rot": {"thigh_l": 0.60, "thigh_r": 0.60, "shin_l": -0.90, "shin_r": -0.90, "spine_upper": 0.22, "head": 0.08}},
	]},
	Anim.BLOCK_START: {"duration": 0.33, "keys": [
		{"t": 0.00, "rot": {}},
		{"t": 0.33, "rot": {"upper_arm_r": -1.30, "forearm_r": -0.70, "upper_arm_l": -0.90, "forearm_l": -0.50, "spine_upper": 0.08, "thigh_l": 0.15, "thigh_r": 0.15, "shin_l": -0.25, "shin_r": -0.25}},
	]},
	Anim.BLOCK_LOOP: {"duration": 0.33, "keys": [
		{"t": 0.00, "rot": {"upper_arm_r": -1.30, "forearm_r": -0.70, "upper_arm_l": -0.90, "forearm_l": -0.50, "spine_upper": 0.08, "thigh_l": 0.15, "thigh_r": 0.15, "shin_l": -0.25, "shin_r": -0.25}},
		{"t": 0.165, "rot": {"upper_arm_r": -1.28, "forearm_r": -0.70, "upper_arm_l": -0.90, "forearm_l": -0.50, "spine_upper": 0.10, "thigh_l": 0.15, "thigh_r": 0.15, "shin_l": -0.25, "shin_r": -0.25}},
		{"t": 0.33, "rot": {"upper_arm_r": -1.30, "forearm_r": -0.70, "upper_arm_l": -0.90, "forearm_l": -0.50, "spine_upper": 0.08, "thigh_l": 0.15, "thigh_r": 0.15, "shin_l": -0.25, "shin_r": -0.25}},
	]},
	Anim.PARRY: {"duration": 0.67, "keys": [
		{"t": 0.00, "rot": {"upper_arm_r": -1.30, "forearm_r": -0.70, "upper_arm_l": -0.90, "forearm_l": -0.50}},
		{"t": 0.20, "rot": {"upper_arm_r": -1.90, "forearm_r": -0.30, "upper_arm_l": -0.60, "forearm_l": -0.40, "spine_upper": 0.10}},
		{"t": 0.45, "rot": {"upper_arm_r": -1.10, "forearm_r": -0.90, "upper_arm_l": -0.70, "forearm_l": -0.60, "spine_upper": 0.05}},
		{"t": 0.67, "rot": {}},
	]},
	Anim.HIT_LIGHT: {"duration": 0.67, "keys": [
		{"t": 0.00, "rot": {}},
		{"t": 0.15, "rot": {"spine_upper": -0.25, "head": -0.20, "upper_arm_r": 0.40, "upper_arm_l": 0.30, "thigh_l": -0.15}},
		{"t": 0.67, "rot": {}},
	]},
	Anim.HIT_HEAVY: {"duration": 1.00, "keys": [
		{"t": 0.00, "rot": {}},
		{"t": 0.20, "rot": {"spine_upper": -0.40, "head": -0.30, "upper_arm_r": 0.50, "upper_arm_l": 0.40, "thigh_l": -0.30, "thigh_r": 0.20, "shin_l": 0.20}},
		{"t": 0.60, "rot": {"spine_upper": -0.15, "head": -0.10, "upper_arm_r": 0.20, "upper_arm_l": 0.15}},
		{"t": 1.00, "rot": {}},
	]},
	Anim.KNOCKBACK: {"duration": 0.83, "keys": [
		{"t": 0.00, "rot": {}},
		{"t": 0.25, "rot": {"spine_upper": -0.50, "head": -0.35, "upper_arm_r": 0.70, "upper_arm_l": 0.60, "thigh_l": -0.40, "thigh_r": 0.30, "shin_l": -0.30, "shin_r": -0.20}},
		{"t": 0.83, "rot": {"spine_upper": -0.10, "head": -0.05, "upper_arm_r": 0.20, "upper_arm_l": 0.15}},
	]},
	Anim.GROUNDED: {"duration": 0.67, "keys": [
		{"t": 0.00, "rot": {"root": -1.20, "spine_upper": -0.20, "upper_arm_r": 0.50, "upper_arm_l": 0.50}},
		{"t": 0.67, "rot": {"root": -1.57, "spine_upper": -0.10, "upper_arm_r": 0.30, "upper_arm_l": 0.30, "thigh_l": 0.10, "thigh_r": 0.10}},
	]},
	Anim.GET_UP: {"duration": 1.00, "keys": [
		{"t": 0.00, "rot": {"root": -1.57, "thigh_l": 0.60, "thigh_r": 0.60, "shin_l": -0.90, "shin_r": -0.90, "spine_upper": 0.20}},
		{"t": 0.50, "rot": {"root": -0.70, "thigh_l": 0.60, "thigh_r": 0.60, "shin_l": -0.90, "shin_r": -0.90, "spine_upper": 0.20}},
		{"t": 1.00, "rot": {}},
	]},
	Anim.DEATH: {"duration": 1.50, "keys": [
		{"t": 0.00, "rot": {}},
		{"t": 0.40, "rot": {"spine_upper": -0.40, "head": -0.30, "upper_arm_r": 0.60, "upper_arm_l": 0.50, "root": -0.50}},
		{"t": 0.90, "rot": {"root": -1.57, "upper_arm_r": 0.20, "upper_arm_l": 0.20, "thigh_l": 0.10, "thigh_r": 0.10}},
		{"t": 1.50, "rot": {"root": -1.57, "upper_arm_r": 0.20, "upper_arm_l": 0.20, "thigh_l": 0.10, "thigh_r": 0.10}},
	]},
	Anim.VICTORY: {"duration": 2.00, "keys": [
		{"t": 0.00, "rot": {}},
		{"t": 0.50, "rot": {"upper_arm_r": -2.60, "upper_arm_l": -2.60, "forearm_r": -0.30, "forearm_l": -0.30, "spine_upper": -0.08, "head": -0.10}},
		{"t": 1.00, "rot": {"upper_arm_r": -2.20, "upper_arm_l": -2.20, "forearm_r": -0.30, "forearm_l": -0.30, "spine_upper": 0.05}},
		{"t": 1.50, "rot": {"upper_arm_r": -2.60, "upper_arm_l": -2.60, "forearm_r": -0.30, "forearm_l": -0.30, "spine_upper": -0.08, "head": -0.10}},
		{"t": 2.00, "rot": {}},
	]},
	Anim.VESPER_LIGHT_1: {"duration": 0.75, "keys": [
		{"t": 0.00, "rot": {}},
		{"t": 0.20, "rot": {"upper_arm_r": 0.70, "forearm_r": 0.40, "spine_upper": -0.12, "thigh_r": -0.15}},
		{"t": 0.35, "rot": {"upper_arm_r": -1.70, "forearm_r": -0.20, "spine_upper": 0.28, "head": 0.10, "thigh_l": -0.20, "thigh_r": 0.20}},
		{"t": 0.75, "rot": {}},
	]},
	Anim.VESPER_LIGHT_2: {"duration": 0.83, "keys": [
		{"t": 0.00, "rot": {}},
		{"t": 0.22, "rot": {"upper_arm_r": -0.40, "forearm_r": -0.20, "spine_upper": 0.15, "head": 0.05}},
		{"t": 0.40, "rot": {"upper_arm_r": -1.20, "forearm_r": -1.00, "spine_upper": -0.20, "head": -0.10, "thigh_l": 0.20, "thigh_r": -0.20}},
		{"t": 0.83, "rot": {}},
	]},
	Anim.VESPER_HEAVY: {"duration": 1.33, "keys": [
		{"t": 0.00, "rot": {}},
		{"t": 0.36, "rot": {"upper_arm_r": 1.10, "forearm_r": 0.50, "spine_upper": -0.28, "thigh_l": 0.40, "thigh_r": 0.40, "shin_l": -0.60, "shin_r": -0.60, "head": -0.10}},
		{"t": 0.62, "rot": {"upper_arm_r": -2.10, "forearm_r": -0.10, "spine_upper": 0.45, "thigh_l": -0.35, "thigh_r": 0.30, "head": 0.12}},
		{"t": 0.90, "rot": {"upper_arm_r": -0.80, "forearm_r": -0.30, "spine_upper": 0.15}},
		{"t": 1.33, "rot": {}},
	]},
	Anim.TWIN_LIGHT_1: {"duration": 0.58, "keys": [
		{"t": 0.00, "rot": {}},
		{"t": 0.16, "rot": {"upper_arm_r": 0.50, "forearm_r": 0.30, "spine_upper": -0.10, "upper_arm_l": 0.20}},
		{"t": 0.28, "rot": {"upper_arm_r": -1.50, "forearm_r": -0.30, "upper_arm_l": 0.30, "spine_upper": 0.20}},
		{"t": 0.58, "rot": {}},
	]},
	Anim.TWIN_LIGHT_2: {"duration": 0.58, "keys": [
		{"t": 0.00, "rot": {}},
		{"t": 0.16, "rot": {"upper_arm_l": 0.50, "forearm_l": 0.30, "spine_upper": 0.10, "upper_arm_r": 0.20}},
		{"t": 0.28, "rot": {"upper_arm_l": -1.50, "forearm_l": -0.30, "upper_arm_r": 0.30, "spine_upper": -0.20}},
		{"t": 0.58, "rot": {}},
	]},
	Anim.TWIN_HEAVY: {"duration": 1.00, "keys": [
		{"t": 0.00, "rot": {}},
		{"t": 0.27, "rot": {"upper_arm_r": -2.40, "upper_arm_l": -2.40, "forearm_r": -0.20, "forearm_l": -0.20, "spine_upper": -0.20, "head": -0.10}},
		{"t": 0.47, "rot": {"upper_arm_r": -0.80, "upper_arm_l": -0.80, "forearm_r": -0.50, "forearm_l": -0.50, "spine_upper": 0.35, "thigh_l": -0.20, "thigh_r": 0.20}},
		{"t": 1.00, "rot": {}},
	]},
	Anim.REAVER_LIGHT: {"duration": 0.92, "keys": [
		{"t": 0.00, "rot": {}},
		{"t": 0.25, "rot": {"upper_arm_r": 0.80, "upper_arm_l": 0.70, "forearm_r": 0.30, "forearm_l": 0.30, "spine_upper": -0.20, "thigh_l": 0.20, "thigh_r": 0.20, "shin_l": -0.30, "shin_r": -0.30}},
		{"t": 0.43, "rot": {"upper_arm_r": -1.60, "upper_arm_l": -1.40, "forearm_r": -0.30, "forearm_l": -0.30, "spine_upper": 0.30, "thigh_l": -0.25, "thigh_r": 0.25, "head": 0.10}},
		{"t": 0.92, "rot": {}},
	]},
	Anim.REAVER_HEAVY: {"duration": 1.50, "keys": [
		{"t": 0.00, "rot": {}},
		{"t": 0.40, "rot": {"upper_arm_r": -2.50, "upper_arm_l": -2.50, "forearm_r": -0.20, "forearm_l": -0.20, "spine_upper": -0.30, "head": -0.10, "thigh_l": 0.30, "thigh_r": 0.30, "shin_l": -0.40, "shin_r": -0.40}},
		{"t": 0.70, "rot": {"upper_arm_r": -0.50, "upper_arm_l": -0.50, "forearm_r": -0.40, "forearm_l": -0.40, "spine_upper": 0.55, "thigh_l": -0.40, "thigh_r": 0.35, "head": 0.15}},
		{"t": 1.00, "rot": {"upper_arm_r": -0.20, "upper_arm_l": -0.20, "spine_upper": 0.20}},
		{"t": 1.50, "rot": {}},
	]},
}


# True when this animation name is in the clip table.
static func has_animation(anim_name: StringName) -> bool:
	return CLIPS.has(anim_name)


# True when this animation is a weapon attack (and therefore carries the
# method-call event tracks).
static func is_attack(anim_name: StringName) -> bool:
	return ATTACKS.has(anim_name)


# True when this clip loops (idle, walk, run, jump_air, crouch_idle,
# block_loop). All other clips play once.
static func is_loop(anim_name: StringName) -> bool:
	return LOOP_CLIPS.has(anim_name)


# Clip length in seconds, or 0.0 for an unknown name.
static func get_duration(anim_name: StringName) -> float:
	if not CLIPS.has(anim_name):
		return 0.0
	return float(CLIPS[anim_name]["duration"])


# The pose-key list for a clip (empty when the name is unknown).
static func get_keys(anim_name: StringName) -> Array:
	if not CLIPS.has(anim_name):
		return []
	return CLIPS[anim_name]["keys"]


# Attack phase boundaries in seconds: {"ant_end", "act_end"}. Vesper Light 1
# uses the contract's exact 0.20/0.35; every other attack uses the
# proportional windows (first ~27% anticipation, next ~20% active).
static func get_phases(anim_name: StringName) -> Dictionary:
	var duration := get_duration(anim_name)
	if ATTACK_PHASES.has(anim_name):
		return ATTACK_PHASES[anim_name]
	return {"ant_end": duration * 0.27, "act_end": duration * 0.47}
