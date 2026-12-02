extends SceneTree
## Headless self-test for scripts/combat/style_rating.gd.
## Run: godot --headless --path <project> -s res://tests/test_style_rating.gd
## Exit code 0 = all checks passed, 1 = at least one failed.

const StyleRating := preload("res://scripts/combat/style_rating.gd")

var _passed := 0
var _failed := 0


func _init() -> void:
	_check_fresh_state()
	_check_variety_beats_repetition()
	_check_repeat_window()
	_check_blocked_hit_penalises()
	_check_idle_decay()
	_check_reset()
	_check_empty_attack_id()
	print("test_style_rating: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _check(condition: bool, test_name: String) -> void:
	if condition:
		_passed += 1
		print("  PASS: %s" % test_name)
	else:
		_failed += 1
		print("  FAIL: %s" % test_name)


func _check_fresh_state() -> void:
	var style := StyleRating.new()
	_check(style.get_points() == 0, "fresh rating starts at 0 points")
	_check(style.get_tier() == "STEADY", "fresh rating starts at STEADY")
	_check(style.get_label() == "STEADY", "fresh rating label is STEADY")


func _check_variety_beats_repetition() -> void:
	var style := StyleRating.new()
	style.record_hit("light_1", false)
	style.record_hit("light_2", false)
	style.record_hit("heavy_1", false)
	_check(style.get_points() == 30, "three different attacks give 30 points (3 x 10)")
	_check(style.get_tier() == "SHARP", "30 points reaches SHARP tier")
	_check(style.get_label() == "SHARP!", "SHARP tier label is 'SHARP!'")

	var repeater := StyleRating.new()
	repeater.record_hit("light_1", false)
	repeater.record_hit("light_1", false)
	repeater.record_hit("light_1", false)
	_check(repeater.get_points() == 18, "three repeats give 18 points (10 + 4 + 4)")
	_check(repeater.get_tier() == "STEADY", "18 points stays STEADY")


func _check_repeat_window() -> void:
	var style := StyleRating.new()
	style.record_hit("light_1", false) # +10
	style.record_hit("light_2", false) # +10
	style.record_hit("heavy_1", false) # +10
	style.record_hit("light_1", false) # recent window is now [light_2, heavy_1, light_1] -> repeat, +4
	_check(style.get_points() == 34, "attack reused inside the 3-hit window counts as repeat (+4)")
	style.record_hit("kick_1", false) # +10, window slides to [heavy_1, light_1, kick_1]
	style.record_hit("light_2", false) # light_2 left the window -> new attack, +10
	_check(style.get_points() == 54, "attack reused after leaving the window counts as new (+10)")


func _check_blocked_hit_penalises() -> void:
	var style := StyleRating.new()
	style.record_hit("light_1", false)
	style.record_hit("light_2", false)
	style.record_hit("heavy_1", false)
	_check(style.get_points() == 30, "setup: 30 points before blocked hit")
	style.record_hit("light_1", true)
	_check(style.get_points() == 24, "blocked hit subtracts 6 points")
	_check(style.get_tier() == "STEADY", "blocked hit drops the tier back to STEADY")
	var empty := StyleRating.new()
	empty.record_hit("light_1", true)
	_check(empty.get_points() == 0, "points never go below 0")


func _check_idle_decay() -> void:
	var style := StyleRating.new()
	style.record_hit("light_1", false)
	style.record_hit("light_2", false)
	style.record_hit("heavy_1", false)
	style.record_idle(2.0)
	_check(style.get_points() == 24, "2 s idle decays 6 points (3/s)")
	style.record_idle(0.0)
	_check(style.get_points() == 24, "zero delta does not decay")
	style.record_idle(-1.0)
	_check(style.get_points() == 24, "negative delta does not decay")
	style.record_idle(60.0)
	_check(style.get_points() == 0, "long idle decays to 0, never below")


func _check_reset() -> void:
	var style := StyleRating.new()
	style.record_hit("light_1", false)
	style.record_hit("light_2", false)
	style.reset()
	_check(style.get_points() == 0, "reset clears points")
	_check(style.get_tier() == "STEADY", "reset restores STEADY tier")
	style.record_hit("light_1", false)
	_check(style.get_points() == 10, "after reset, a fresh attack counts as new (+10)")


func _check_empty_attack_id() -> void:
	var style := StyleRating.new()
	style.record_hit("", false)
	_check(style.get_points() == 10, "empty attack id is treated as an attack, not a crash")
	style.record_hit("", false)
	_check(style.get_points() == 14, "second empty attack id counts as a repeat")
