# Presents live match telemetry while keeping gameplay state owned by the combat and game-flow packages.
extends Control

signal pause_requested

var _player_health: ProgressBar
var _player_trail: ProgressBar
var _enemy_health: ProgressBar
var _enemy_trail: ProgressBar
var _stamina: ProgressBar
var _timer_label: Label
var _round_label: Label
var _player_label: Label
var _enemy_label: Label
# Live style label for the player ("STEADY" .. "LEGENDARY!"), shown in
# the player name row directly above the health bar.
var _style_label: Label


# Creates the health, stamina, timer and round widgets, then adds the shared touch-control overlay.
func _ready() -> void:
	_build_hud()
	var controls_scene: PackedScene = load("res://scenes/ui/mobile_controls.tscn")
	var controls := controls_scene.instantiate()
	controls.name = "MobileControls"
	add_child(controls)
	controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	controls.mouse_filter = Control.MOUSE_FILTER_IGNORE


# Creates the top-edge HUD while leaving the central combat area unobstructed.
func _build_hud() -> void:
	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 28.0
	top.offset_top = 18.0
	top.offset_right = -28.0
	top.offset_bottom = 104.0
	top.add_theme_constant_override("separation", 24)
	add_child(top)
	var player_column := _make_column()
	top.add_child(player_column)
	# Name row: the fighter name on the left, the live style label on
	# the right, directly above the health bar — the label changes as
	# the fighter's style rating climbs (STEADY -> SHARP! -> ...).
	var player_name_row := HBoxContainer.new()
	player_name_row.add_theme_constant_override("separation", 8)
	player_column.add_child(player_name_row)
	_player_label = _make_label("KAEL", 18, Color("#42E9FF"))
	_player_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	player_name_row.add_child(_player_label)
	_style_label = _make_label("STEADY", 16, Color("#FFD166"))
	_style_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	player_name_row.add_child(_style_label)
	_player_health = _make_bar(Color("#42E9FF"))
	_player_trail = _make_bar(Color("#8491A8"))
	player_column.add_child(_player_trail)
	player_column.add_child(_player_health)
	_stamina = _make_bar(Color("#FFB547"))
	player_column.add_child(_stamina)
	var center_column := _make_column()
	center_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(center_column)
	_timer_label = _make_label("90", 30, Color("#E5EAF2"))
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_column.add_child(_timer_label)
	_round_label = _make_label("ROUND 1", 14, Color("#8491A8"))
	_round_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_column.add_child(_round_label)
	var pause_button := Button.new()
	pause_button.text = "Ⅱ"
	pause_button.custom_minimum_size = Vector2(58.0, 48.0)
	pause_button.pressed.connect(func() -> void: pause_requested.emit())
	center_column.add_child(pause_button)
	var enemy_column := _make_column()
	top.add_child(enemy_column)
	_enemy_label = _make_label("VEIL GUARD", 18, Color("#FF465C"))
	_enemy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	enemy_column.add_child(_enemy_label)
	_enemy_trail = _make_bar(Color("#8491A8"))
	_enemy_health = _make_bar(Color("#FF465C"))
	enemy_column.add_child(_enemy_trail)
	enemy_column.add_child(_enemy_health)


# Creates a column with stable expansion behavior for the three HUD regions.
func _make_column() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 4)
	return column


# Creates a compact label with the project-wide UI typography and palette.
func _make_label(caption: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


# Creates a progress bar without percentage text so values remain readable during combat.
func _make_bar(fill_color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0.0, 13.0)
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 100.0
	bar.show_percentage = false
	bar.add_theme_stylebox_override("fill", _bar_style(fill_color))
	bar.add_theme_stylebox_override("background", _bar_style(Color("#171C2B")))
	return bar


# Builds a simple flat stylebox for the angular, dark-metal HUD bars.
func _bar_style(fill_color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill_color
	style.corner_radius_top_left = 2
	style.corner_radius_top_right = 2
	style.corner_radius_bottom_left = 2
	style.corner_radius_bottom_right = 2
	return style


# Updates both fighters, stamina, timer and round using values supplied by the integration layer.
func update_combat_state(player_health: float, player_max_health: float, enemy_health: float, enemy_max_health: float, stamina: float, timer_seconds: float, round_number: int, player_name: String, enemy_name: String) -> void:
	_set_health(_player_health, _player_trail, player_health, player_max_health)
	_set_health(_enemy_health, _enemy_trail, enemy_health, enemy_max_health)
	_stamina.value = clampf(stamina, 0.0, 100.0)
	_timer_label.text = "∞" if timer_seconds < 0.0 else "%02d:%02d" % [int(timer_seconds) / 60, int(timer_seconds) % 60]
	_round_label.text = "ROUND %d" % maxi(round_number, 1)
	_player_label.text = player_name.to_upper()
	_enemy_label.text = enemy_name.to_upper()


# Animates the live bar immediately and delays the trailing damage bar by the required 0.25 seconds.
func _set_health(live_bar: ProgressBar, trailing_bar: ProgressBar, current: float, maximum: float) -> void:
	var safe_maximum := maxf(maximum, 1.0)
	var normalized_health := clampf(current / safe_maximum * 100.0, 0.0, 100.0)
	live_bar.max_value = 100.0
	trailing_bar.max_value = 100.0
	var live_tween := create_tween()
	live_tween.tween_property(live_bar, "value", normalized_health, 0.10)
	var trail_tween := create_tween()
	trail_tween.tween_interval(0.25)
	trail_tween.tween_property(trailing_bar, "value", normalized_health, 0.24)


# Sets the live style label shown next to the player's health bar
# ("STEADY" .. "LEGENDARY!"). Called by the game-flow owner when the
# rating changes; an empty label leaves the current text alone, so an
# adapter without style tracking never blanks the HUD.
func set_style_label(label: String) -> void:
	if label == "" or _style_label == null:
		return
	if _style_label.text != label:
		_style_label.text = label


# The style label currently shown (for tests and the game-flow owner).
func get_style_label() -> String:
	if _style_label == null:
		return "STEADY"
	return _style_label.text


# Allows the game-flow owner to show the practice timer as unlimited without special HUD state.
func set_practice_mode(is_practice: bool) -> void:
	if is_practice:
		_timer_label.text = "∞"
