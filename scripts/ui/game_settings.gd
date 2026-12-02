# GameSettings — the one place that reads and writes the local settings file
# (user://veilbreak_settings.cfg, shared with SettingsMenu's audio and
# vibration keys). Hit-feel lives in a plain section of the same file, not a
# second store, so a player who already has settings keeps them.
# WHY a static helper instead of an autoload: the project has no autoloads,
# and both the EffectsManager (which needs the toggles at runtime) and the
# SettingsMenu (which edits them) can call this without a scene-tree lookup.
class_name GameSettings
extends RefCounted

## Path of the local settings file (same file SettingsMenu has always used).
const SETTINGS_PATH := "user://veilbreak_settings.cfg"
## ConfigFile section holding the hit-feel toggles.
const HIT_FEEL_SECTION := "hit_feel"
## Key for the shake-strength multiplier (0.0 = no shake, 1.0 = full).
const KEY_SHAKE_STRENGTH := "shake_strength"
## Key for the reduced-flashing toggle.
const KEY_REDUCED_FLASHING := "reduced_flashing"
## Shake strength when the file or the key is missing (full shake).
const DEFAULT_SHAKE_STRENGTH := 1.0
## Reduced flashing when the file or the key is missing (flashes on).
const DEFAULT_REDUCED_FLASHING := false


## Shake-strength multiplier, 0.0 (no shake) to 1.0 (full), from the settings
## file. Clamped, so a hand-edited value outside the range cannot invert or
## amplify the shake.
static func get_shake_strength() -> float:
	return clampf(float(_load_value(KEY_SHAKE_STRENGTH, DEFAULT_SHAKE_STRENGTH)), 0.0, 1.0)


## True when the player asked for reduced flashing (no full-screen flash,
## dimmer target flash). Defaults to false so existing players see no change.
static func is_reduced_flashing() -> bool:
	return bool(_load_value(KEY_REDUCED_FLASHING, DEFAULT_REDUCED_FLASHING))


## Writes both hit-feel toggles, keeping every other section in the file
## (audio, controls): the existing file is loaded first, never replaced
## with a fresh one, so saving hit-feel cannot wipe the volume settings.
static func set_hit_feel(shake_strength: float, reduced_flashing: bool) -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value(HIT_FEEL_SECTION, KEY_SHAKE_STRENGTH, clampf(shake_strength, 0.0, 1.0))
	config.set_value(HIT_FEEL_SECTION, KEY_REDUCED_FLASHING, reduced_flashing)
	config.save(SETTINGS_PATH)


## One key from the hit-feel section, or the default when the file or the key
## is missing (fresh install, or a settings file written before this section
## existed). A corrupt file behaves the same as a missing one.
static func _load_value(key: String, default_value: Variant) -> Variant:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return default_value
	return config.get_value(HIT_FEEL_SECTION, key, default_value)
