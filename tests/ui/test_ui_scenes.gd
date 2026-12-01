# Smoke-tests every package-owned UI scene for load and instantiation errors.
extends SceneTree

const UI_SCENES: Array[String] = [
	"res://scenes/ui/main_menu.tscn",
	"res://scenes/ui/combat_hud.tscn",
	"res://scenes/ui/pause_menu.tscn",
	"res://scenes/ui/result_screen.tscn",
	"res://scenes/ui/settings_menu.tscn",
	"res://scenes/ui/mobile_controls.tscn"
]


# Runs each scene smoke test in sequence and exits non-zero if any resource fails to load.
func _initialize() -> void:
	call_deferred("_run_test")


# Loads and instantiates all UI scenes so script parse and resource path errors surface early.
func _run_test() -> void:
	var failures: Array[String] = []
	for scene_path in UI_SCENES:
		var packed_scene := load(scene_path) as PackedScene
		if packed_scene == null:
			failures.append("%s failed to load" % scene_path)
			continue
		var instance := packed_scene.instantiate()
		root.add_child(instance)
		await process_frame
		instance.queue_free()
	if failures.is_empty():
		print("PASS: all six UI scenes loaded and instantiated")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)
