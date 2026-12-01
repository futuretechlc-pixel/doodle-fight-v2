class_name HitEffectLibrary
extends RefCounted
## Loads and validates the six hit effect configurations.
##
## The contract values are duplicated here on purpose: they are frozen by
## COMBAT-CONTRACT.md §3.3, so a tuning edit that drifts from them must fail
## loudly instead of silently changing game feel.

## The six hit categories, in the order the contract lists them.
const CATEGORIES: Array[StringName] = [&"light", &"heavy", &"critical", &"block", &"parry", &"kill"]

## Frozen contract values: [hit-stop frames, shake px, shake s, zoom, slow motion, flash s, spark min, spark max].
const CONTRACT: Dictionary = {
	&"light": [3, 2.0, 0.08, 1.0, 1.0, 0.04, 4, 8],
	&"heavy": [7, 6.0, 0.16, 1.015, 0.90, 0.07, 10, 16],
	&"critical": [10, 9.0, 0.22, 1.025, 0.65, 0.10, 16, 24],
	&"block": [2, 1.0, 0.06, 1.0, 1.0, 0.03, 4, 6],
	&"parry": [6, 4.0, 0.13, 1.02, 0.75, 0.08, 12, 18],
	&"kill": [12, 12.0, 0.28, 1.04, 0.40, 0.12, 20, 30],
}

## Folder pattern of the per-category configuration resources.
const CONFIG_PATH: String = "res://assets/effects/impact_%s/impact_%s.tres"

var _configs: Dictionary = {}


## Loads every category; returns false (after loud errors) if any is missing or off-contract.
func load_all() -> bool:
	var all_valid: bool = true
	_configs.clear()
	for category: StringName in CATEGORIES:
		var path: String = CONFIG_PATH % [category, category]
		var config: HitEffectConfig = load(path) as HitEffectConfig
		if config == null:
			push_error("HitEffectLibrary: missing hit effect config %s" % path)
			all_valid = false
			continue
		for problem: String in find_contract_violations(config):
			push_error("HitEffectLibrary: %s" % problem)
			all_valid = false
		_configs[category] = config
	return all_valid


## Returns the configuration for a category, or null (with an error) for an unknown one.
func get_config(category: StringName) -> HitEffectConfig:
	if not _configs.has(category):
		push_error("HitEffectLibrary: unknown hit category '%s'" % category)
		return null
	return _configs[category]


## True when the category is one of the six contract categories.
func has_category(category: StringName) -> bool:
	return _configs.has(category)


## Compares a config with the frozen contract and returns one message per mismatch.
static func find_contract_violations(config: HitEffectConfig) -> PackedStringArray:
	var problems: PackedStringArray = []
	if not CONTRACT.has(config.category):
		problems.append("config has unknown category '%s'" % config.category)
		return problems
	var expected: Array = CONTRACT[config.category]
	var actual: Array = [
		config.hit_stop_frames, config.shake_intensity, config.shake_duration, config.camera_zoom,
		config.slow_motion_scale, config.flash_duration, config.spark_min, config.spark_max,
	]
	var labels: PackedStringArray = [
		"hit_stop_frames", "shake_intensity", "shake_duration", "camera_zoom",
		"slow_motion_scale", "flash_duration", "spark_min", "spark_max",
	]
	for index: int in expected.size():
		if not is_equal_approx(float(expected[index]), float(actual[index])):
			problems.append("%s.%s is %s but the contract requires %s" % [
				config.category, labels[index], actual[index], expected[index]])
	return problems
