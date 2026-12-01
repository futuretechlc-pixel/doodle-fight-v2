extends Node
## Headless test runner for Package 4 (visual effects and audio).
##
## Run from the project root (import once first so textures and sounds exist):
##   godot --headless --path . --import
##   godot --headless --path . res://tests/effects/effects_test_runner.tscn
## Exits with code 0 when every check passes, 1 otherwise.
##
## Expected values below are typed in from the contract table by hand, not read
## from HitEffectLibrary, so a wrong value in either place is caught.

const MANAGER_SCENE: PackedScene = preload("res://scenes/effects/combat_effects.tscn")
const MockHitData: GDScript = preload("res://tests/effects/mocks/mock_hit_data.gd")
const MockEventBus: GDScript = preload("res://tests/effects/mocks/mock_event_bus.gd")
const FLASH_SHADER: Shader = preload("res://tests/effects/fixtures/flash_fixture.gdshader")

## category -> [hit-stop frames, shake px, shake s, zoom, slow motion, flash s, spark min, spark max]
const EXPECTED: Dictionary = {
	&"light": [3, 2.0, 0.08, 1.00, 1.0, 0.04, 4, 8],
	&"heavy": [7, 6.0, 0.16, 1.015, 0.90, 0.07, 10, 16],
	&"critical": [10, 9.0, 0.22, 1.025, 0.65, 0.10, 16, 24],
	&"block": [2, 1.0, 0.06, 1.00, 1.0, 0.03, 4, 6],
	&"parry": [6, 4.0, 0.13, 1.02, 0.75, 0.08, 12, 18],
	&"kill": [12, 12.0, 0.28, 1.04, 0.40, 0.12, 20, 30],
}

var _manager: Node2D
var _camera: Camera2D
var _checks: int = 0
var _failures: PackedStringArray = []
var _current_test: String = ""


## Sets up a camera and the effects manager, runs every test in order, then quits.
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_camera = Camera2D.new()
	add_child(_camera)
	_camera.make_current()
	_manager = MANAGER_SCENE.instantiate()
	get_tree().root.add_child.call_deferred(_manager)
	await get_tree().process_frame
	await get_tree().process_frame
	_manager.register_camera(_camera)

	for category: StringName in EXPECTED:
		await _run("%s effect values correct" % category, _test_category_values.bind(category))
	await _run("hit-stop restores time scale", _test_hit_stop_restores)
	await _run("overlapping hit-stop does not corrupt time scale", _test_overlapping_hit_stop)
	await _run("slow motion values and restoration", _test_slow_motion)
	await _run("application pause restores time scale", _test_application_pause)
	await _run("only one controller may write time scale", _test_single_time_scale_writer)
	await _run("camera shake restores original offset", _test_camera_shake_restores)
	await _run("camera zoom restores default", _test_camera_zoom_restores)
	await _run("weapon trail follows weapon tip", _test_trail_follows_tip)
	await _run("audio identifiers resolve", _test_audio_identifiers)
	await _run("damage flash drives shader parameters", _test_damage_flash)
	await _run("particle count remains within budget", _test_particle_budget)
	await _run("combat events drive effects", _test_event_bus_integration)
	await _run("effects are blood-free", _test_blood_free)
	await _run("scene changes do not leave effects active", _test_scene_change_resets)
	await _run("removing the manager restores engine state", _test_manager_removal)

	print("\n==== Package 4 effects tests: %d checks, %d failed ====" % [_checks, _failures.size()])
	for failure: String in _failures:
		print("  FAILED: %s" % failure)
	Engine.time_scale = 1.0
	# Give freed nodes and stopped audio voices a moment to be released before quitting.
	await _wait_frames(5)
	get_tree().quit(1 if _failures.size() > 0 else 0)


## Runs one test from a clean state and reports whether all its checks passed.
func _run(test_name: String, test: Callable) -> void:
	_current_test = test_name
	var failures_before: int = _failures.size()
	if is_instance_valid(_manager):
		_manager.reset_all()
	Engine.time_scale = 1.0
	_camera.offset = Vector2.ZERO
	_camera.zoom = Vector2.ONE
	await test.call()
	print("[%s] %s" % ["PASS" if _failures.size() == failures_before else "FAIL", test_name])


## Records one assertion.
func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append("%s: %s" % [_current_test, message])


## Asserts two floats are equal within a tolerance.
func _check_near(actual: float, expected: float, tolerance: float, label: String) -> void:
	_check(absf(actual - expected) <= tolerance, "%s expected %s, got %s" % [label, expected, actual])


## Waits real seconds, even while the simulation is frozen or slowed.
func _wait_real(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


## Waits a number of rendered frames.
func _wait_frames(count: int) -> void:
	for index: int in count:
		await get_tree().process_frame


## Creates a sprite carrying the damage-flash fixture shader.
func _make_flash_target() -> Sprite2D:
	var target: Sprite2D = Sprite2D.new()
	target.texture = preload("res://assets/effects/weapon_sparks/glow_dot.png")
	var flash_material: ShaderMaterial = ShaderMaterial.new()
	flash_material.shader = FLASH_SHADER
	target.material = flash_material
	add_child(target)
	return target


## Checks one category's configuration and its live behaviour against the contract table.
func _test_category_values(category: StringName) -> void:
	var expected: Array = EXPECTED[category]
	var config: HitEffectConfig = _manager.get_hit_config(category)
	_check(config != null, "config resource loads")
	if config == null:
		return
	_check(config.hit_stop_frames == expected[0], "hit_stop_frames is %d" % config.hit_stop_frames)
	_check_near(config.shake_intensity, expected[1], 0.0001, "shake_intensity")
	_check_near(config.shake_duration, expected[2], 0.0001, "shake_duration")
	_check_near(config.camera_zoom, expected[3], 0.0001, "camera_zoom")
	_check_near(config.slow_motion_scale, expected[4], 0.0001, "slow_motion_scale")
	_check_near(config.flash_duration, expected[5], 0.0001, "flash_duration")
	_check(config.spark_min == expected[6] and config.spark_max == expected[7], "spark range")
	_check(HitEffectLibrary.find_contract_violations(config).is_empty(), "library validation passes")

	# Live behaviour: the moment the hit plays, the simulation freezes for the right time.
	var played: bool = _manager.play_hit_effect(category, Vector2(640, 360), Vector2.RIGHT)
	_check(played, "effect plays")
	_check_near(Engine.time_scale, 0.0, 0.0001, "time scale during hit-stop")
	_check_near(_manager.hit_stop.get_hit_stop_remaining(), float(expected[0]) / 60.0, 0.0001, "hit-stop seconds")
	_check(_manager.get_active_impact_count() == 1, "one impact effect active")
	var impact: ImpactEffect = _manager.get_node("ImpactEffects").get_children().filter(
		func(node: ImpactEffect) -> bool: return node.is_playing())[0]
	var sparks: CPUParticles2D = impact.get_node("ImpactParticles")
	_check(sparks.amount >= expected[6] and sparks.amount <= expected[7],
		"spark amount %d within %d-%d" % [sparks.amount, expected[6], expected[7]])

	# Shake never exceeds the category intensity and zoom peaks at the category value.
	var max_offset: float = 0.0
	var peak_zoom: float = 1.0
	var start: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < int(float(expected[0]) / 60.0 * 1000.0) + 40:
		await get_tree().process_frame
		max_offset = maxf(max_offset, _camera.offset.length())
		peak_zoom = maxf(peak_zoom, _camera.zoom.x)
	_check(max_offset <= expected[1] + 0.001, "shake offset %s within %s px" % [max_offset, expected[1]])
	_check(max_offset > 0.0, "camera actually shook")
	_check(peak_zoom <= expected[3] + 0.0001, "zoom %s never exceeds %s" % [peak_zoom, expected[3]])
	if expected[3] > 1.0:
		_check_near(peak_zoom, expected[3], 0.004, "peak zoom")

	# After the freeze: slow motion at the category speed, or straight back to normal.
	if expected[4] < 1.0:
		_check_near(Engine.time_scale, expected[4], 0.0001, "slow motion speed")
	else:
		_check_near(Engine.time_scale, 1.0, 0.0001, "no slow motion")
	await _wait_real(config.slow_motion_duration + 0.45)
	_check_near(Engine.time_scale, 1.0, 0.0001, "time scale restored")
	_check(_camera.offset == Vector2.ZERO, "camera offset restored")
	_check(_camera.zoom == Vector2.ONE, "camera zoom restored")


## A single hit-stop freezes the game and then gives back the exact previous speed.
func _test_hit_stop_restores() -> void:
	Engine.time_scale = 0.8
	_manager.hit_stop.request_hit_stop(6)
	_check_near(Engine.time_scale, 0.0, 0.0001, "frozen")
	_check(_manager.hit_stop.is_hit_stopped(), "reports hit-stop")
	await _wait_real(0.05)
	_check_near(Engine.time_scale, 0.0, 0.0001, "still frozen at 3 frames")
	await _wait_real(0.12)
	_check_near(Engine.time_scale, 0.8, 0.0001, "previous speed (0.8) restored")
	_check(not _manager.hit_stop.is_active(), "controller idle")


## Overlapping requests merge to the longest one; nothing stacks and nothing sticks.
func _test_overlapping_hit_stop() -> void:
	var controller: TimeScaleController = _manager.hit_stop
	controller.request_hit_stop(3)
	controller.request_hit_stop(12)
	controller.request_hit_stop(2)
	_check_near(controller.get_hit_stop_remaining(), 12.0 / 60.0, 0.0001, "longest request wins")
	_check_near(controller.get_base_time_scale(), 1.0, 0.0001, "base speed not overwritten by 0")
	# A request arriving mid-freeze must not record the frozen speed as the one to restore.
	await _wait_real(0.1)
	controller.request_hit_stop(7)
	controller.request_slow_motion(0.65, 0.1)
	controller.request_slow_motion(0.9, 0.05)
	_check_near(Engine.time_scale, 0.0, 0.0001, "still frozen")
	await _wait_real(0.16)
	_check_near(Engine.time_scale, 0.65, 0.0001, "slower of the overlapping slow motions wins")
	await _wait_real(0.2)
	_check_near(Engine.time_scale, 1.0, 0.0001, "restored to exactly 1.0")
	# Many rapid requests in a row (twin fangs flurry).
	for index: int in 30:
		controller.request_hit_stop(3)
		await get_tree().process_frame
	await _wait_real(0.12)
	_check_near(Engine.time_scale, 1.0, 0.0001, "restored after rapid requests")


## Slow motion uses the contract speeds, scales the existing speed and always ends.
func _test_slow_motion() -> void:
	var controller: TimeScaleController = _manager.hit_stop
	for pair: Array in [[&"heavy", 0.90], [&"critical", 0.65], [&"parry", 0.75], [&"kill", 0.40]]:
		var config: HitEffectConfig = _manager.get_hit_config(pair[0])
		_check(config.has_slow_motion(), "%s has slow motion" % pair[0])
		_check_near(config.slow_motion_scale, pair[1], 0.0001, "%s speed" % pair[0])
	_check(not _manager.get_hit_config(&"light").has_slow_motion(), "light has no slow motion")
	_check(not _manager.get_hit_config(&"block").has_slow_motion(), "block has no slow motion")
	controller.request_slow_motion(0.4, 0.1)
	_check_near(Engine.time_scale, 0.4, 0.0001, "slow motion applied")
	await _wait_real(0.18)
	_check_near(Engine.time_scale, 1.0, 0.0001, "slow motion ended")
	controller.request_slow_motion(1.5, 1.0)
	controller.request_slow_motion(0.0, 1.0)
	_check_near(Engine.time_scale, 1.0, 0.0001, "invalid requests ignored")


## Sending the app to the background must not leave the game frozen on return.
func _test_application_pause() -> void:
	_manager.play_hit_effect(&"kill", Vector2(640, 360))
	_check_near(Engine.time_scale, 0.0, 0.0001, "frozen before pause")
	_manager.hit_stop.notification(NOTIFICATION_APPLICATION_PAUSED)
	_check_near(Engine.time_scale, 1.0, 0.0001, "restored on application pause")
	_manager.hit_stop.notification(NOTIFICATION_APPLICATION_RESUMED)
	_check_near(Engine.time_scale, 1.0, 0.0001, "still normal on resume")
	# The tree being paused (pause menu) must not stall the real-time timers either.
	_manager.hit_stop.request_hit_stop(6)
	get_tree().paused = true
	await _wait_real(0.18)
	get_tree().paused = false
	_check_near(Engine.time_scale, 1.0, 0.0001, "hit-stop ended while tree was paused")


## A second controller must refuse to touch the engine speed.
func _test_single_time_scale_writer() -> void:
	print("  (the next 'second controller' error is expected)")
	var duplicate: TimeScaleController = TimeScaleController.new()
	add_child(duplicate)
	duplicate.request_hit_stop(12)
	_check_near(Engine.time_scale, 1.0, 0.0001, "duplicate controller cannot freeze the game")
	duplicate.free()
	_manager.hit_stop.request_hit_stop(2)
	_check_near(Engine.time_scale, 0.0, 0.0001, "original controller still works")
	await _wait_real(0.08)


## Shake is damped, capped at 12 px, and gives back a non-zero original offset exactly.
func _test_camera_shake_restores() -> void:
	var effects: CameraEffects = _manager.camera_effects
	var original: Vector2 = Vector2(5.0, -3.0)
	_camera.offset = original
	effects.shake(50.0, 0.2)
	var max_distance: float = 0.0
	var early_peak: float = 0.0
	var late_peak: float = 0.0
	var start: int = Time.get_ticks_msec()
	while effects.is_shaking():
		await get_tree().process_frame
		var distance: float = (_camera.offset - original).length()
		max_distance = maxf(max_distance, distance)
		if Time.get_ticks_msec() - start < 70:
			early_peak = maxf(early_peak, distance)
		elif Time.get_ticks_msec() - start > 130:
			late_peak = maxf(late_peak, distance)
	_check(max_distance <= 12.001, "shake capped at 12 px (max %s)" % max_distance)
	_check(early_peak > late_peak, "shake decays (early %s, late %s)" % [early_peak, late_peak])
	_check(_camera.offset == original, "original offset restored exactly, got %s" % _camera.offset)
	# Repeated shakes must not accumulate drift.
	for index: int in 20:
		effects.shake(6.0, 0.03)
		await _wait_frames(2)
	await _wait_real(0.1)
	_check(_camera.offset == original, "no accumulated offset after 20 shakes, got %s" % _camera.offset)
	# A weaker shake does not cancel a stronger one.
	effects.shake(12.0, 0.3)
	effects.shake(1.0, 0.05)
	await _wait_real(0.1)
	_check(effects.is_shaking(), "stronger shake keeps priority")
	effects.reset()
	_check(_camera.offset == original, "reset restores offset")


## Zoom respects 0.92-1.04, returns to the default and survives a moving camera owner.
func _test_camera_zoom_restores() -> void:
	var effects: CameraEffects = _manager.camera_effects
	effects.zoom_punch(1.5, 0.05)
	var peak: float = 1.0
	for index: int in 12:
		await get_tree().process_frame
		peak = maxf(peak, _camera.zoom.x)
	_check(peak <= 1.04 + 0.0001, "zoom in capped at 1.04 (peak %s)" % peak)
	await _wait_real(0.4)
	_check(_camera.zoom == Vector2.ONE, "zoom back at default 1.0, got %s" % _camera.zoom)
	effects.zoom_punch(0.5, 0.05)
	var low: float = 1.0
	for index: int in 12:
		await get_tree().process_frame
		low = minf(low, _camera.zoom.x)
	_check(low >= 0.92 - 0.0001, "zoom out capped at 0.92 (low %s)" % low)
	await _wait_real(0.4)
	_check(_camera.zoom == Vector2.ONE, "zoom restored after zoom out")
	# Another system (camera follow) changing zoom mid-effect is preserved, not overwritten.
	effects.zoom_punch(1.04, 0.05)
	await _wait_frames(3)
	_camera.zoom *= 0.95
	await _wait_real(0.45)
	_check(_camera.zoom.is_equal_approx(Vector2(0.95, 0.95)), "external zoom kept, got %s" % _camera.zoom)


## The trail head stays on the weapon tip while it swings, then fades away.
func _test_trail_follows_tip() -> void:
	var fighter: Node2D = Node2D.new()
	fighter.name = "MockFighter"
	fighter.position = Vector2(300, 400)
	add_child(fighter)
	var hand: Node2D = Node2D.new()
	fighter.add_child(hand)
	var tip: Node2D = Node2D.new()
	tip.position = Vector2(0, -105)
	hand.add_child(tip)
	var trail: SlashTrail = _manager.register_weapon_trail(fighter, tip, hand, &"vesper_blade", &"slash_cyan")
	_check(trail != null, "trail registered")
	_check(trail.weapon_id == &"vesper_blade", "weapon identity stored")
	_check(trail.color.is_equal_approx(Color("42e9ff")), "cyan trail colour")
	_check(not trail.is_emitting(), "idle before trail_enable")
	_check(_manager.handle_animation_event(fighter, &"trail_enable"), "trail_enable handled")
	_check(trail.is_emitting(), "emitting after trail_enable")
	var max_gap: float = 0.0
	for step: int in 12:
		hand.rotation += 0.2
		fighter.position.x += 6.0
		await get_tree().process_frame
		await get_tree().process_frame
		max_gap = maxf(max_gap, trail.get_head_position().distance_to(tip.global_position))
	_check(max_gap < 0.01, "trail head stays on the weapon tip (max gap %s px)" % max_gap)
	_check(trail.get_point_count() >= 3, "trail has geometry (%d points)" % trail.get_point_count())
	_check(trail.get_head_position().distance_to(fighter.global_position) > 50.0, "trail is at the tip, not the fighter root")
	_check(_manager.handle_animation_event(fighter, &"trail_disable"), "trail_disable handled")
	_check(not trail.is_emitting(), "stopped after trail_disable")
	await _wait_real(trail.duration + 0.15)
	_check(not trail.is_trail_visible(), "trail fully faded")
	# Wide Polygon2D sheet for the heavy weapon, and amber/red colour sets.
	var wide: SlashTrail = _manager.register_weapon_trail(fighter, tip, hand, &"iron_reaver", &"slash_red")
	_check(wide.wide, "iron reaver uses the wide sheet")
	wide.begin(tip, hand)
	for step: int in 4:
		hand.rotation += 0.3
		await get_tree().process_frame
	_check((wide.get_node("Sheet") as Polygon2D).polygon.size() >= 4, "wide sheet has polygon geometry")
	_check(_manager.trail_set_for_color(Color("ffb547")) == &"slash_amber", "amber colour maps to slash_amber")
	_check(_manager.trail_set_for_color(Color("ff465c")) == &"slash_red", "red colour maps to slash_red")
	_check(_manager.handle_animation_event(fighter, &"sound_whoosh"), "sound_whoosh handled")
	# Weapon swap: unregister and register again must work repeatedly without errors.
	_manager.unregister_fighter(fighter)
	await _wait_frames(2)
	_check(not is_instance_valid(wide), "old trails are freed on weapon swap")
	trail = _manager.register_weapon_trail(fighter, tip, hand, &"twin_fangs", &"slash_amber")
	_check(trail != null and trail.color.is_equal_approx(Color("ffb547")), "re-registered with the new weapon")
	_check(_manager.get_accent_color(fighter, &"twin_fangs").is_equal_approx(Color("ffb547")), "accent colour follows the equipped trail")
	fighter.queue_free()
	await _wait_frames(2)
	_check(not is_instance_valid(trail), "trails are freed with their fighter")


## All eleven identifiers load, play, vary in pitch and do not repeat a variant.
func _test_audio_identifiers() -> void:
	var audio: CombatAudio = _manager.combat_audio
	var required: Array[StringName] = [
		&"sfx_weapon_light", &"sfx_weapon_heavy", &"sfx_impact_light", &"sfx_impact_heavy",
		&"sfx_impact_critical", &"sfx_weapon_block", &"sfx_parry", &"sfx_defeat",
		&"sfx_swing_sword", &"sfx_swing_heavy", &"sfx_swing_dual",
	]
	for sound_id: StringName in required:
		_check(audio.has_sound(sound_id), "%s resolves" % sound_id)
		_check(audio.get_variant_count(sound_id) >= 2, "%s has at least two variants" % sound_id)
		var player: AudioStreamPlayer = audio.play(sound_id)
		_check(player != null and player.stream != null, "%s plays" % sound_id)
	var pitches: Dictionary = {}
	var previous_variant: int = -1
	var repeated: bool = false
	for index: int in 12:
		var player: AudioStreamPlayer = audio.play(&"sfx_impact_light")
		_check(absf(player.pitch_scale - 1.0) <= 0.06 + 0.0001, "pitch within +/-6%%, got %s" % player.pitch_scale)
		pitches[snappedf(player.pitch_scale, 0.0001)] = true
		var variant: int = audio.get_last_variant(&"sfx_impact_light")
		repeated = repeated or variant == previous_variant
		previous_variant = variant
	_check(pitches.size() > 6, "pitch varies between plays (%d distinct)" % pitches.size())
	_check(not repeated, "the same variant never plays twice in a row")
	for weapon: Array in [[&"vesper_blade", "sfx_swing_sword"], [&"twin_fangs", "sfx_swing_dual"], [&"iron_reaver", "sfx_swing_heavy"]]:
		var player: AudioStreamPlayer = audio.play_swing(weapon[0])
		_check(player != null and player.stream.resource_path.contains(weapon[1]), "%s swings with %s" % weapon)
	for category: StringName in EXPECTED:
		for sound_id: StringName in _manager.get_hit_config(category).sound_ids:
			_check(audio.has_sound(sound_id), "%s hit sound %s resolves" % [category, sound_id])
		_check(not _manager.get_hit_config(category).sound_ids.is_empty(), "%s has a sound" % category)
	audio.stop_all()


## Flash strength goes 1 -> 0 over the flash duration and the shader is left switched off.
func _test_damage_flash() -> void:
	var target: Sprite2D = _make_flash_target()
	var flash_material: ShaderMaterial = target.material
	var flash: DamageFlash = _manager.damage_flash
	_check(flash.flash(target, Color("f4f7ff"), 0.12) == 1, "one material driven")
	_check(flash_material.get_shader_parameter(&"damage_flash") == true, "damage_flash switched on")
	_check_near(flash_material.get_shader_parameter(&"flash_strength"), 1.0, 0.0001, "starts at strength 1")
	_check((flash_material.get_shader_parameter(&"flash_color") as Color).is_equal_approx(Color("f4f7ff")), "flash colour set")
	flash.advance(0.06)
	_check_near(flash_material.get_shader_parameter(&"flash_strength"), 0.5, 0.01, "half strength at half time")
	flash.advance(0.07)
	_check_near(flash_material.get_shader_parameter(&"flash_strength"), 0.0, 0.0001, "ends at strength 0")
	_check(flash_material.get_shader_parameter(&"damage_flash") == false, "damage_flash switched off")
	_check(not flash.is_flashing(), "no flash left active")
	# Through the manager: the defender flashes while the game is frozen (real-time fade).
	_manager.play_hit_effect(&"critical", Vector2(640, 360), Vector2.RIGHT, target)
	_check(flash_material.get_shader_parameter(&"flash_invert") == true, "critical inverts the target")
	_check(_manager.screen_flash.is_flashing(), "screen flash started")
	await _wait_real(0.14)
	_check_near(flash_material.get_shader_parameter(&"flash_strength"), 0.0, 0.0001, "flash finished during hit-stop")
	_check(not _manager.screen_flash.is_flashing(), "screen flash finished")
	# A target without the shader is skipped with a warning, not an error.
	print("  (the next 'no material' warning is expected)")
	var plain: Sprite2D = Sprite2D.new()
	add_child(plain)
	_check(flash.flash(plain, Color.WHITE, 0.1) == 0, "target without shader is skipped")
	plain.queue_free()
	target.queue_free()


## Even a flood of the heaviest effect never exceeds 120 live particles or grows the pool.
func _test_particle_budget() -> void:
	var peak: int = 0
	var node_count_before: int = _manager.get_node("ImpactEffects").get_child_count()
	for index: int in 40:
		_manager.play_hit_effect(&"kill", Vector2(200 + index * 20, 360), Vector2.LEFT)
		peak = maxi(peak, _manager.get_active_particle_count())
		_check(_manager.get_active_particle_count() <= 120, "budget held at spawn %d (%d)" % [index, _manager.get_active_particle_count()])
		# Cross-check the manager's bookkeeping against the emitters themselves.
		var emitting: int = 0
		for impact: Node in _manager.get_node("ImpactEffects").get_children():
			for emitter: Node in impact.get_children():
				if emitter is CPUParticles2D and (emitter as CPUParticles2D).emitting:
					emitting += (emitter as CPUParticles2D).amount
		_check(emitting <= 120, "emitter amounts within budget (%d)" % emitting)
		if index % 4 == 0:
			_manager.hit_stop.reset()
			await get_tree().process_frame
	_check(peak > 60, "the flood actually stressed the budget (peak %d)" % peak)
	_check(_manager.get_node("ImpactEffects").get_child_count() == node_count_before, "impact nodes are pooled, none allocated")
	for category: StringName in EXPECTED:
		var config: HitEffectConfig = _manager.get_hit_config(category)
		_check(config.spark_max + config.shadow_amount + config.smoke_amount <= 120, "%s alone fits the budget" % category)
	_manager.reset_all()
	_check(_manager.get_active_particle_count() == 0, "reset clears all particles")


## Package 3's attack_connected signal with a HitData-shaped object plays the right category.
func _test_event_bus_integration() -> void:
	var bus: Node = MockEventBus.new()
	add_child(bus)
	_manager.connect_event_bus(bus)
	var played: Array = []
	var record: Callable = func(category: StringName, at: Vector2) -> void: played.append([category, at])
	_manager.hit_effect_played.connect(record)
	var attacker: Node2D = Node2D.new()
	var defender: Sprite2D = _make_flash_target()
	add_child(attacker)
	for hit_type: StringName in EXPECTED:
		var hit: RefCounted = MockHitData.new()
		hit.attacker = attacker
		hit.defender = defender
		hit.weapon_id = &"vesper_blade"
		hit.hit_type = hit_type
		hit.hit_position = Vector2(500, 300)
		hit.hit_direction = Vector2.RIGHT
		bus.attack_connected.emit(attacker, defender, hit)
		_check(played.size() > 0 and played[-1][0] == hit_type, "%s hit plays the %s effect" % [hit_type, hit_type])
		_check(played.size() > 0 and played[-1][1] == Vector2(500, 300), "effect plays at hit_position")
		_check_near(_manager.hit_stop.get_hit_stop_remaining(), float(EXPECTED[hit_type][0]) / 60.0, 0.0001, "%s hit-stop" % hit_type)
		_manager.reset_all()
	var critical: RefCounted = MockHitData.new()
	critical.hit_type = &"heavy"
	critical.is_critical = true
	critical.hit_position = Vector2(100, 100)
	bus.attack_connected.emit(attacker, defender, critical)
	_check(played[-1][0] == &"critical", "heavy hit flagged is_critical uses the critical effect")
	_manager.reset_all()
	print("  (the next 'unknown hit category' error is expected)")
	var unknown: RefCounted = MockHitData.new()
	unknown.hit_type = &"mystery"
	var count_before: int = played.size()
	_check(not _manager.play_hit(unknown), "unknown hit type is rejected")
	_check(played.size() == count_before and Engine.time_scale == 1.0, "unknown hit type plays nothing")
	_manager.hit_effect_played.disconnect(record)
	bus.queue_free()
	attacker.queue_free()
	defender.queue_free()


## No effect asset or node is named after blood or gore, and ink uses the silhouette palette.
func _test_blood_free() -> void:
	var banned: PackedStringArray = ["blood", "gore", "gib", "wound"]
	var paths: PackedStringArray = _list_files("res://assets/effects") + _list_files("res://scenes/effects")
	_check(paths.size() > 10, "effect assets found (%d)" % paths.size())
	for path: String in paths:
		for word: String in banned:
			_check(not path.to_lower().contains(word), "%s is not a %s asset" % [path, word])
	_check(ImpactEffect.SILHOUETTE.is_equal_approx(Color("090b13")), "ink uses the silhouette colour")
	_check(ImpactEffect.SECONDARY_SHADOW.is_equal_approx(Color("171c2b")), "ink uses the secondary shadow colour")
	for folder: String in ["impact_light", "impact_heavy", "impact_critical", "impact_block", "impact_parry",
			"impact_kill", "slash_cyan", "slash_amber", "slash_red", "shadow_splash", "energy_ring",
			"weapon_sparks", "dust_ground", "defeat_burst"]:
		_check(DirAccess.dir_exists_absolute("res://assets/effects/" + folder), "assets/effects/%s exists" % folder)


## Lists every file under a folder (recursively).
func _list_files(folder: String) -> PackedStringArray:
	var found: PackedStringArray = []
	for file_name: String in DirAccess.get_files_at(folder):
		found.append(folder.path_join(file_name))
	for sub_folder: String in DirAccess.get_directories_at(folder):
		found.append_array(_list_files(folder.path_join(sub_folder)))
	return found


## Swapping the current scene mid-kill leaves no frozen time, camera offset, particles or trails.
func _test_scene_change_resets() -> void:
	var tree: SceneTree = get_tree()
	var runner_scene: Node = tree.current_scene
	var first_scene: Node2D = Node2D.new()
	first_scene.name = "FirstArena"
	tree.root.add_child(first_scene)
	tree.current_scene = first_scene
	var tip: Node2D = Node2D.new()
	first_scene.add_child(tip)
	await _wait_frames(2)
	var original_offset: Vector2 = Vector2(4.0, 2.0)
	_camera.offset = original_offset
	var trail: SlashTrail = _manager.register_weapon_trail(first_scene, tip, null, &"twin_fangs", &"slash_amber")
	_manager.handle_animation_event(first_scene, &"trail_enable")
	for step: int in 3:
		tip.position.x += 20.0
		await get_tree().process_frame
	_manager.play_hit_effect(&"kill", Vector2(640, 360))
	_manager.play_ground_dust(Vector2(640, 500))
	await _wait_frames(2)
	_check_near(Engine.time_scale, 0.0, 0.0001, "kill froze the game")
	_check(_manager.get_active_impact_count() == 2, "effects active before the change")

	# Equivalent of change_scene_to_*: the old scene is freed and a new one becomes current.
	var second_scene: Node2D = Node2D.new()
	second_scene.name = "MainMenu"
	tree.root.add_child(second_scene)
	first_scene.queue_free()
	tree.current_scene = second_scene
	await _wait_frames(3)
	_check_near(Engine.time_scale, 1.0, 0.0001, "time scale restored after scene change")
	_check(_camera.offset == original_offset, "camera offset restored after scene change, got %s" % _camera.offset)
	_check(_camera.zoom == Vector2.ONE, "camera zoom restored after scene change")
	_check(_manager.get_active_impact_count() == 0, "no impact effects left active")
	_check(_manager.get_active_particle_count() == 0, "no particles left active")
	_check(not _manager.screen_flash.is_flashing(), "no screen flash left active")
	_check(not _manager.camera_effects.is_active(), "no camera effect left active")
	_check(not is_instance_valid(trail), "trail of the old scene's fighter was freed")
	await _wait_real(0.3)
	_check_near(Engine.time_scale, 1.0, 0.0001, "time scale stays normal afterwards")
	tree.current_scene = runner_scene
	second_scene.queue_free()
	await _wait_frames(2)


## Freeing the manager mid-effect still gives back the engine speed and the camera.
func _test_manager_removal() -> void:
	_camera.offset = Vector2(1.0, 1.0)
	_manager.play_hit_effect(&"kill", Vector2(640, 360))
	await _wait_frames(2)
	_check_near(Engine.time_scale, 0.0, 0.0001, "frozen before removal")
	_manager.queue_free()
	await _wait_frames(2)
	_check_near(Engine.time_scale, 1.0, 0.0001, "time scale restored when the manager is removed")
	_check(_camera.offset == Vector2(1.0, 1.0), "camera offset restored when the manager is removed")
	_check(_camera.zoom == Vector2.ONE, "camera zoom restored when the manager is removed")
