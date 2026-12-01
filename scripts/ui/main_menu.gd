# Builds the original VEILBREAK front end and emits selections for the integration-owned game flow.
extends Control

signal start_requested(mode_id: StringName, fighter_id: StringName, weapon_id: StringName)
signal settings_requested
signal exit_requested

const UI_MAIN := Color("#E5EAF2")
const UI_MUTED := Color("#8491A8")
const PANEL := Color("#101727")
const CYAN := Color("#42E9FF")
const AMBER := Color("#FFB547")
const FIGHTER_PREVIEW_SCRIPT := preload("res://scripts/ui/fighter_preview.gd")

var _fighter_index: int = 0
var _weapon_index: int = 0
var _fighter_label: Label
var _weapon_label: Label
var _status_label: Label
var _fighter_preview: Control

const FIGHTERS := [
	{"id": &"kael", "name": "KAEL", "health": 1000, "stamina": 100, "speed": 260, "jump": -420, "accent": CYAN},
	{"id": &"ryka", "name": "RYKA", "health": 900, "stamina": 110, "speed": 290, "jump": -440, "accent": AMBER}
]
const WEAPONS := [
	{"id": &"vesper_blade", "name": "VESPER BLADE", "damage": "100%", "speed": "MEDIUM", "range": "MEDIUM", "description": "Balanced long sword for measured, reliable strikes."},
	{"id": &"twin_fangs", "name": "TWIN FANGS", "damage": "65% / HIT", "speed": "FAST", "range": "SHORT", "description": "Dual short blades built around relentless combinations."},
	{"id": &"iron_reaver", "name": "IRON REAVER", "damage": "155%", "speed": "SLOW", "range": "LONG", "description": "A heavy axe with punishing impact and guard pressure."}
]


# Creates the menu layout and restores the most recently selected fighter and weapon.
func _ready() -> void:
	_build_menu()


# Constructs the complete menu from reusable controls so the scene remains resolution independent.
func _build_menu() -> void:
	var background := ColorRect.new()
	background.color = PANEL
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_CENTER)
	root.position = Vector2(-250.0, -300.0)
	root.size = Vector2(500.0, 600.0)
	root.add_theme_constant_override("separation", 10)
	add_child(root)
	var title := Label.new()
	title.text = "VEILBREAK"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", UI_MAIN)
	root.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "FIGHT THE SHADOW. BREAK THE VEIL."
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 13)
	subtitle.add_theme_color_override("font_color", CYAN)
	root.add_child(subtitle)
	_fighter_preview = Control.new()
	_fighter_preview.set_script(FIGHTER_PREVIEW_SCRIPT)
	_fighter_preview.custom_minimum_size = Vector2(0.0, 145.0)
	root.add_child(_fighter_preview)
	_status_label = _make_label("CHOOSE YOUR FIGHTER AND WEAPON", 15, UI_MUTED)
	root.add_child(_status_label)
	_fighter_label = _make_label("", 18, CYAN)
	root.add_child(_fighter_label)
	_add_button(root, "CHANGE FIGHTER", _cycle_fighter)
	_weapon_label = _make_label("", 18, AMBER)
	root.add_child(_weapon_label)
	_add_button(root, "CHANGE WEAPON", _cycle_weapon)
	_add_button(root, "DUEL  /  BEST OF THREE", func() -> void: _start_mode(&"duel"))
	_add_button(root, "PRACTICE", func() -> void: _start_mode(&"practice"))
	_add_button(root, "SETTINGS", func() -> void: settings_requested.emit())
	_add_button(root, "EXIT", func() -> void: exit_requested.emit())
	_refresh_selection()


# Creates a consistent, readable label for menu headings and selection summaries.
func _make_label(text_value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text_value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


# Adds a full-width button with a high-contrast focus and pressed state.
func _add_button(parent: VBoxContainer, caption: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(0.0, 45.0)
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", UI_MAIN)
	button.add_theme_color_override("font_hover_color", CYAN)
	button.pressed.connect(callback)
	parent.add_child(button)


# Cycles between the two canonical fighter IDs without duplicating fighter definitions.
func _cycle_fighter() -> void:
	_fighter_index = (_fighter_index + 1) % FIGHTERS.size()
	_refresh_selection()


# Cycles between the three canonical weapon IDs and their shared combat-contract statistics.
func _cycle_weapon() -> void:
	_weapon_index = (_weapon_index + 1) % WEAPONS.size()
	_refresh_selection()


# Refreshes the selected fighter statistics and weapon details after each selection change.
func _refresh_selection() -> void:
	var fighter: Dictionary = FIGHTERS[_fighter_index]
	var weapon: Dictionary = WEAPONS[_weapon_index]
	_fighter_label.text = "%s   |   HP %d   STA %d   SPD %d" % [fighter["name"], fighter["health"], fighter["stamina"], fighter["speed"]]
	_fighter_label.add_theme_color_override("font_color", fighter["accent"])
	_fighter_preview.call("set_fighter_style", fighter["id"], fighter["accent"])
	_weapon_label.text = "%s   |   DMG %s   SPEED %s   RANGE %s\n%s" % [weapon["name"], weapon["damage"], weapon["speed"], weapon["range"], weapon["description"]]


# Emits the chosen mode and canonical IDs for the human-owned scene/game-flow integration.
func _start_mode(mode_id: StringName) -> void:
	start_requested.emit(mode_id, FIGHTERS[_fighter_index]["id"], WEAPONS[_weapon_index]["id"])
