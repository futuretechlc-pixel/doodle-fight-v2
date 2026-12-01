# Displays match outcome and rewards while leaving reward calculation and persistence to Package 5.
extends Control

signal rematch_requested
signal menu_requested


# Builds a neutral result panel until the game-flow owner supplies the authoritative match outcome.
func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_result("MATCH COMPLETE", "REWARD PENDING")


# Replaces the visible outcome and reward with the authoritative values from the game-flow layer.
func show_result(did_win: bool, reward_amount: int, perfect_bonus: int = 0) -> void:
	for child in get_children():
		child.queue_free()
	_build_result("VICTORY" if did_win else "DEFEAT", "%d VEIL SHARDS" % (maxi(reward_amount, 0) + maxi(perfect_bonus, 0)))


# Creates the outcome panel and exposes rematch/menu actions to the integration owner.
func _build_result(outcome: String, reward_text: String) -> void:
	var shade := ColorRect.new()
	shade.color = Color("#101727")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var panel := VBoxContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-220.0, -190.0)
	panel.size = Vector2(440.0, 380.0)
	panel.add_theme_constant_override("separation", 18)
	add_child(panel)
	var title := Label.new()
	title.text = outcome
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 42)
	title.add_theme_color_override("font_color", Color("#42E9FF") if outcome == "VICTORY" else Color("#FF465C"))
	panel.add_child(title)
	var rewards := Label.new()
	rewards.text = reward_text
	rewards.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rewards.add_theme_font_size_override("font_size", 18)
	rewards.add_theme_color_override("font_color", Color("#FFB547"))
	panel.add_child(rewards)
	_add_button(panel, "REMATCH", func() -> void: rematch_requested.emit())
	_add_button(panel, "RETURN TO MENU", func() -> void: menu_requested.emit())


# Adds a large result action suitable for both touch and keyboard navigation.
func _add_button(parent: VBoxContainer, caption: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(0.0, 58.0)
	button.add_theme_font_size_override("font_size", 18)
	button.pressed.connect(callback)
	parent.add_child(button)
