# Persists local audio and vibration preferences without requiring a global settings singleton.
extends Control

signal back_requested

const SETTINGS_PATH := "user://veilbreak_settings.cfg"
var _master_slider: HSlider
var _music_slider: HSlider
var _sfx_slider: HSlider
var _vibration_toggle: CheckButton
# Hit-feel toggles (GameSettings): shake strength 0-100% and reduced
# flashing. They live in the same settings file, in their own section.
var _shake_slider: HSlider
var _reduced_flashing_toggle: CheckButton


# Builds the settings controls, loads saved values and applies them to available audio buses.
func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_settings()
	_load_settings()


# Creates accessible sliders and a vibration toggle inside a centered settings panel.
func _build_settings() -> void:
	var shade := ColorRect.new()
	shade.color = Color("#101727")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var panel := VBoxContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-250.0, -255.0)
	panel.size = Vector2(500.0, 510.0)
	panel.add_theme_constant_override("separation", 15)
	add_child(panel)
	var title := Label.new()
	title.text = "SETTINGS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color("#E5EAF2"))
	panel.add_child(title)
	_master_slider = _add_slider(panel, "MASTER VOLUME")
	_music_slider = _add_slider(panel, "MUSIC VOLUME")
	_sfx_slider = _add_slider(panel, "SFX VOLUME")
	_vibration_toggle = CheckButton.new()
	_vibration_toggle.text = "VIBRATION"
	_vibration_toggle.add_theme_font_size_override("font_size", 18)
	panel.add_child(_vibration_toggle)
	_shake_slider = _add_slider(panel, "SHAKE STRENGTH")
	_reduced_flashing_toggle = CheckButton.new()
	_reduced_flashing_toggle.text = "REDUCED FLASHING"
	_reduced_flashing_toggle.add_theme_font_size_override("font_size", 18)
	panel.add_child(_reduced_flashing_toggle)
	var save_button := Button.new()
	save_button.text = "SAVE"
	save_button.custom_minimum_size = Vector2(0.0, 56.0)
	save_button.pressed.connect(_save_settings)
	panel.add_child(save_button)
	var back_button := Button.new()
	back_button.text = "BACK"
	back_button.custom_minimum_size = Vector2(0.0, 56.0)
	back_button.pressed.connect(func() -> void:
		_save_settings()
		back_requested.emit()
	)
	panel.add_child(back_button)


# Adds one labeled volume slider using a normalized 0–100 value.
func _add_slider(parent: VBoxContainer, caption: String) -> HSlider:
	var label := Label.new()
	label.text = caption
	label.add_theme_color_override("font_color", Color("#8491A8"))
	parent.add_child(label)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 1.0
	slider.value = 80.0
	slider.custom_minimum_size = Vector2(0.0, 32.0)
	slider.value_changed.connect(_apply_audio_settings)
	parent.add_child(slider)
	return slider


# Reads the local ConfigFile and applies saved audio levels without assuming optional buses exist.
func _load_settings() -> void:
	var config := ConfigFile.new()
	var error := config.load(SETTINGS_PATH)
	if error == OK:
		_master_slider.value = float(config.get_value("audio", "master", 80.0))
		_music_slider.value = float(config.get_value("audio", "music", 80.0))
		_sfx_slider.value = float(config.get_value("audio", "sfx", 80.0))
		_vibration_toggle.button_pressed = bool(config.get_value("controls", "vibration", true))
	# Hit-feel comes from GameSettings (same file, its own section) so the
	# menu and the effects manager can never disagree about the keys.
	_shake_slider.value = GameSettings.get_shake_strength() * 100.0
	_reduced_flashing_toggle.button_pressed = GameSettings.is_reduced_flashing()
	_apply_audio_settings()


# Converts the sliders to decibels and updates only audio buses that are present in the project.
func _apply_audio_settings(_changed_value: float = 0.0) -> void:
	_set_bus_volume("Master", _master_slider.value)
	_set_bus_volume("Music", _music_slider.value)
	_set_bus_volume("SFX", _sfx_slider.value)


# Safely applies a normalized volume to a named audio bus when that bus has been configured.
func _set_bus_volume(bus_name: String, normalized_value: float) -> void:
	var bus_index := AudioServer.get_bus_index(bus_name)
	if bus_index < 0:
		return
	AudioServer.set_bus_mute(bus_index, normalized_value <= 0.0)
	AudioServer.set_bus_volume_db(bus_index, linear_to_db(maxf(normalized_value / 100.0, 0.0001)))


# Saves all preferences locally so they survive app restarts. The existing
# file is loaded first, never replaced with a fresh one, so saving here
# cannot wipe a section another writer owns (the hit-feel keys).
func _save_settings() -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value("audio", "master", _master_slider.value)
	config.set_value("audio", "music", _music_slider.value)
	config.set_value("audio", "sfx", _sfx_slider.value)
	config.set_value("controls", "vibration", _vibration_toggle.button_pressed)
	config.set_value(GameSettings.HIT_FEEL_SECTION, GameSettings.KEY_SHAKE_STRENGTH, clampf(_shake_slider.value / 100.0, 0.0, 1.0))
	config.set_value(GameSettings.HIT_FEEL_SECTION, GameSettings.KEY_REDUCED_FLASHING, _reduced_flashing_toggle.button_pressed)
	config.save(SETTINGS_PATH)


# Exposes the saved vibration preference to a future platform adapter without invoking platform APIs here.
func is_vibration_enabled() -> bool:
	return _vibration_toggle.button_pressed
