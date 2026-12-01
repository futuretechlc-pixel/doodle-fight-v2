# Verifies that the mobile control scene registers the shared input action names.
extends SceneTree

const CONTROL_SCENE := preload("res://scenes/ui/mobile_controls.tscn")
const EXPECTED_ACTIONS: Array[StringName] = [
	&"move_left", &"move_right", &"jump", &"crouch",
	&"attack_light", &"attack_heavy", &"block"
]


# Instantiates the controls and checks the shared actions before exiting with a useful status code.
func _initialize() -> void:
	call_deferred("_run_test")


# Runs the action-map smoke test after the control node has entered the scene tree.
func _run_test() -> void:
	var controls := CONTROL_SCENE.instantiate()
	root.add_child(controls)
	await process_frame
	var failures: Array[StringName] = []
	for action in EXPECTED_ACTIONS:
		if not InputMap.has_action(action):
			failures.append(action)
	controls.queue_free()
	if failures.is_empty():
		print("PASS: all seven shared input actions are registered")
		quit(0)
	else:
		push_error("Missing input actions: %s" % [failures])
		quit(1)
