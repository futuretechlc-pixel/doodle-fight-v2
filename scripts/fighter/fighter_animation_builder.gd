# Fighter animation builder — turns the declarative clip data into real
# AnimationPlayer clips at runtime.
# Contract reference: docs/FIGHTER_CONTRACT.md §12, §13, §14.
# The data file is the editable source of truth; this builder is
# deterministic, so the same data always produces the same clips.
# Rotation keys are sampled from the pose keys (12 FPS authored sampling):
# the builder writes a key at every pose-key time, so the authored poses
# land exactly on 12 FPS boundaries. Position keys (pelvis bob) are
# written the same way. Attack clips also get a method-call track on the
# FighterController that fires the eight event methods at the phase
# boundaries (contract §13); no damage logic lives in any track.
class_name FighterAnimationBuilder
extends RefCounted

# Method-track calls, in order: attack_started at the clip start,
# hitbox/trail/sound at the active window, attack_recovery at its end,
# attack_finished at the clip end.
const EVENT_METHODS := [
	"attack_started", "hitbox_enable", "hitbox_disable", "trail_enable",
	"trail_disable", "sound_whoosh", "attack_recovery", "attack_finished",
]


# Builds every clip from FighterAnimationData into the player's default
# animation library (Godot 4.7 manages clips through AnimationLibrary;
# AnimationPlayer itself has no add_animation). Rebuilding is idempotent:
# existing clips with the same names are removed first, so calling this
# twice never duplicates a clip.
static func build(player: AnimationPlayer) -> void:
	var library := _get_library(player)
	var bone_paths := _bone_paths(player)
	var bone_rests := _bone_rests(player)
	for anim_name in FighterAnimationData.CLIPS.keys():
		if library.has_animation(anim_name):
			library.remove_animation(anim_name)
		var anim := _build_clip(anim_name, bone_paths, bone_rests)
		library.add_animation(anim_name, anim)


# Returns the player's default ("") animation library, creating it when
# the player has none yet. (get_animation_library errors when the library
# does not exist, so has_animation_library is checked first.)
static func _get_library(player: AnimationPlayer) -> AnimationLibrary:
	if player.has_animation_library(""):
		return player.get_animation_library("")
	var library := AnimationLibrary.new()
	player.add_animation_library("", library)
	return library


# Builds one Animation resource: rotation/position value tracks from the
# pose keys, plus the method-call event track for attack clips.
# bone_rests maps each bone name to its rest Transform2D, so the track keys
# can be baked as rest + delta (see _add_bone_track).
static func _build_clip(anim_name: StringName, bone_paths: Dictionary, bone_rests: Dictionary) -> Animation:
	var anim := Animation.new()
	var duration: float = FighterAnimationData.get_duration(anim_name)
	anim.length = duration
	# Loop clips repeat seamlessly; one-shot clips stop at their end.
	anim.loop_mode = Animation.LOOP_LINEAR if FighterAnimationData.is_loop(anim_name) else Animation.LOOP_NONE
	var keys: Array = FighterAnimationData.get_keys(anim_name)
	# Collect every bone the clip moves, so each gets exactly one track.
	var moved_bones: Array[String] = []
	for key in keys:
		var rot: Dictionary = key.get("rot", {})
		for bone_name in rot.keys():
			if not moved_bones.has(bone_name):
				moved_bones.append(bone_name)
		var pos: Dictionary = key.get("pos", {})
		for bone_name in pos.keys():
			if not moved_bones.has(bone_name):
				moved_bones.append(bone_name)
	for bone_name in moved_bones:
		if not bone_paths.has(bone_name):
			push_warning("FighterAnimationBuilder: bone '%s' in clip '%s' has no scene path" % [bone_name, anim_name])
			continue
		# A bone missing from the rest map has no scene rest, so its keys
		# fall back to the raw deltas (identity rest); that only happens
		# for a bone the scene forgot, never for the 20 contract bones.
		var rest: Transform2D = bone_rests.get(bone_name, Transform2D.IDENTITY)
		_add_bone_track(anim, bone_name, bone_paths[bone_name], keys, duration, rest)
	if FighterAnimationData.is_attack(anim_name):
		_add_event_track(anim, anim_name, duration)
	return anim


# Writes one rotation track (and a position track when the clip moves the
# bone) for a bone. Track keys are ABSOLUTE poses: the data stores rotation
# deltas and position offsets applied ON TOP of the rest, so each key is
# rest + delta. Writing the raw deltas would collapse every bone to the
# fighter origin (the scene stores only `rest`, no Node2D transform, and
# the player sets properties absolutely, not additively). The first key is
# the rest pose at t=0 when the clip's first pose key is later, and the
# last pose is held to the clip end, so no bone ever jumps at a boundary.
static func _add_bone_track(anim: Animation, bone_name: String, bone_path: String, keys: Array, duration: float, rest: Transform2D) -> void:
	# The rest's rotation and origin are the bone's pose at rest; deltas
	# and offsets are added on top of them, never written raw.
	var rest_rot: float = rest.get_rotation()
	var rest_pos: Vector2 = rest.origin
	var rot_track := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(rot_track, NodePath(bone_path + ":rotation"))
	anim.track_set_interpolation_type(rot_track, Animation.INTERPOLATION_LINEAR)
	var pos_track := -1
	var has_pos := false
	for key in keys:
		if (key.get("pos", {}) as Dictionary).has(bone_name):
			has_pos = true
			break
	if has_pos:
		pos_track = anim.add_track(Animation.TYPE_VALUE)
		anim.track_set_path(pos_track, NodePath(bone_path + ":position"))
		anim.track_set_interpolation_type(pos_track, Animation.INTERPOLATION_LINEAR)
	# Rest pose at t=0 when the first pose key starts later.
	var first_t: float = float(keys[0]["t"])
	if first_t > 0.0:
		anim.track_insert_key(rot_track, 0.0, rest_rot)
		if has_pos:
			anim.track_insert_key(pos_track, 0.0, rest_pos)
	var last_rot := rest_rot
	var last_pos := rest_pos
	for key in keys:
		var t: float = float(key["t"])
		var rot: Dictionary = key.get("rot", {})
		if rot.has(bone_name):
			last_rot = rest_rot + float(rot[bone_name])
		anim.track_insert_key(rot_track, t, last_rot)
		if has_pos:
			var pos: Dictionary = key.get("pos", {})
			if pos.has(bone_name):
				last_pos = rest_pos + (pos[bone_name] as Vector2)
			anim.track_insert_key(pos_track, t, last_pos)
	# Hold the last pose to the clip end so the clip never snaps back early.
	if float(keys[keys.size() - 1]["t"]) < duration:
		anim.track_insert_key(rot_track, duration, last_rot)
		if has_pos:
			anim.track_insert_key(pos_track, duration, last_pos)


# Adds the method-call track that fires the eight event methods on the
# FighterController at the attack's phase boundaries (contract §13).
# The track path is relative to the player's root node (its parent,
# FighterRoot), so it is "FighterController", not "../FighterController":
# the AnimationMixer resolves track paths from the root node, and a
# leading ".." would point outside the fighter.
# Note: a method track holds only one call per timestamp, so the three
# calls that share a phase boundary are staggered by 1 ms — far below a
# frame (16.7 ms), so they still fire together at the boundary.
static func _add_event_track(anim: Animation, anim_name: StringName, duration: float) -> void:
	var phases: Dictionary = FighterAnimationData.get_phases(anim_name)
	var ant_end: float = float(phases["ant_end"])
	var act_end: float = float(phases["act_end"])
	var track := anim.add_track(Animation.TYPE_METHOD)
	anim.track_set_path(track, NodePath("FighterController"))
	# attack_started at the clip start; hitbox/trail/whoosh open the active
	# window; hitbox/trail close it and recovery starts; finished at the end.
	_add_method_key(anim, track, 0.0, "_event_attack_started")
	_add_method_key(anim, track, ant_end, "_event_hitbox_enable")
	_add_method_key(anim, track, ant_end + 0.001, "_event_trail_enable")
	_add_method_key(anim, track, ant_end + 0.002, "_event_sound_whoosh")
	_add_method_key(anim, track, act_end, "_event_hitbox_disable")
	_add_method_key(anim, track, act_end + 0.001, "_event_trail_disable")
	_add_method_key(anim, track, act_end + 0.002, "_event_attack_recovery")
	_add_method_key(anim, track, duration, "_event_attack_finished")


# One method-track key: a Dictionary with the method name and no arguments.
static func _add_method_key(anim: Animation, track: int, time: float, method: String) -> void:
	anim.track_insert_key(track, time, {"method": StringName(method), "args": []})


# Maps every bone name to its NodePath relative to the AnimationPlayer's
# root node (its parent, FighterRoot): e.g.
# "SkeletonContainer/Skeleton2D/root/pelvis/spine_lower". The mixer
# resolves track paths from the root node, so there is no leading "..".
# The skeleton itself is still found with a ".." lookup from the player.
static func _bone_paths(player: AnimationPlayer) -> Dictionary:
	var paths := {}
	var skeleton: Skeleton2D = player.get_node_or_null("../SkeletonContainer/Skeleton2D")
	if skeleton == null:
		push_warning("FighterAnimationBuilder: Skeleton2D not found next to AnimationPlayer")
		return paths
	_walk_bones(skeleton, "SkeletonContainer/Skeleton2D", paths)
	return paths


# Recursive bone walk: records each Bone2D's path, then descends into it.
static func _walk_bones(node: Node, base_path: String, paths: Dictionary) -> void:
	for child in node.get_children():
		if child is Bone2D:
			var child_path := base_path + "/" + child.name
			paths[child.name] = child_path
			_walk_bones(child, child_path, paths)
		else:
			_walk_bones(child, base_path, paths)


# Maps every bone name to its rest Transform2D (the bone's pose relative to
# its parent, from the scene file). The animation data stores rotation
# deltas and position offsets applied ON TOP of the rest, so the builder
# needs the rest to bake absolute track keys.
static func _bone_rests(player: AnimationPlayer) -> Dictionary:
	var rests := {}
	var skeleton: Skeleton2D = player.get_node_or_null("../SkeletonContainer/Skeleton2D")
	if skeleton == null:
		push_warning("FighterAnimationBuilder: Skeleton2D not found next to AnimationPlayer")
		return rests
	_walk_bone_rests(skeleton, rests)
	return rests


# Recursive bone walk: records each Bone2D's rest transform by name.
static func _walk_bone_rests(node: Node, rests: Dictionary) -> void:
	for child in node.get_children():
		if child is Bone2D:
			rests[child.name] = (child as Bone2D).rest
		_walk_bone_rests(child, rests)
