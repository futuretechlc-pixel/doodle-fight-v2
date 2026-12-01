# Provides a modal pause surface and emits intent without owning match restart or scene transitions.
extends Control

signal resume_requested
signal restart_requested
signal settings_requested
signal menu_requested


# Builds the pause panel and ensures the underlying combat HUD cannot receive menu clicks.
func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.07, 0.86)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var panel := VBoxContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-190.0, -205.0)
	panel.size = Vector2(380.0, 410.0)
	panel.add_theme_constant_override("separation", 14)
	add_child(panel)
	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color("#E5EAF2"))
	panel.add_child(title)
	_add_button(panel, "RESUME", func() -> void: resume_requested.emit())
	_add_button(panel, "RESTART", func() -> void: restart_requested.emit())
	_add_button(panel, "SETTINGS", func() -> void: settings_requested.emit())
	_add_button(panel, "RETURN TO MENU", func() -> void: menu_requested.emit())


# Adds a large touch-friendly pause action with a clear focus color.
func _add_button(parent: VBoxContainer, caption: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(0.0, 58.0)
	button.add_theme_font_size_override("font_size", 18)
	button.add_theme_color_override("font_hover_color", Color("#42E9FF"))
	button.pressed.connect(callback)
	parent.add_child(button)
