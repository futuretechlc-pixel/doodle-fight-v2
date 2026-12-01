# Animation test scene — visual inspection tool for Package 1.
# Contract reference: docs/FIGHTER_CONTRACT.md §16.
# Pick a fighter, pick an animation, play/pause; the panel lists the 20
# bone names, the three socket positions (live), and a test weapon can be
# attached to WeaponSocket_R. Physics is off here so the fighter stands
# still while clips play; the state machine is bypassed and the
# AnimationPlayer is driven directly.
extends Node2D

# Where the fighter stands in the 1280x720 viewport.
const FIGHTER_POS := Vector2(640, 500)

var _fighter: Node = null
var _controller: FighterController = null
var _player: AnimationPlayer = null
var _fighter_select: OptionButton
var _anim_select: OptionButton
var _info_label: Label
var _weapon_button: Button
var _test_weapon: Node2D = null


# Builds the background, the first fighter and the control panel.
func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("101727")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_spawn_fighter("res://scenes/fighters/kael.tscn")
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(16, 16)
	panel.custom_minimum_size = Vector2(360, 0)
	layer.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var title := Label.new()
	title.text = "VEILBREAK — animation test"
	box.add_child(title)
	_fighter_select = OptionButton.new()
	_fighter_select.add_item("Kael", 0)
	_fighter_select.add_item("Ryka", 1)
	_fighter_select.add_item("Veil Guard", 2)
	_fighter_select.item_selected.connect(_on_fighter_selected)
	box.add_child(_fighter_select)
	_anim_select = OptionButton.new()
	for anim_name in FighterAnimationData.CLIPS.keys():
		_anim_select.add_item(anim_name)
	_anim_select.item_selected.connect(_on_anim_selected)
	box.add_child(_anim_select)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var play_button := Button.new()
	play_button.text = "Play"
	play_button.pressed.connect(_on_play_pressed)
	row.add_child(play_button)
	var pause_button := Button.new()
	pause_button.text = "Pause"
	pause_button.pressed.connect(_on_pause_pressed)
	row.add_child(pause_button)
	_weapon_button = Button.new()
	_weapon_button.text = "Attach test weapon"
	_weapon_button.pressed.connect(_on_weapon_pressed)
	row.add_child(_weapon_button)
	_info_label = Label.new()
	_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_info_label)


# Refreshes the info panel every frame: current clip, bone names and the
# live socket positions, so the rig can be inspected while it plays.
func _process(_delta: float) -> void:
	if _controller == null or _player == null or _info_label == null:
		return
	var lines: Array[String] = []
	lines.append("Fighter: " + _controller.character_id)
	lines.append("Animation: " + String(_player.current_animation) + " (%.2fs)" % _player.current_animation_position)
	lines.append("Bones (20): root, pelvis, spine_lower, spine_upper, neck, head, shoulder_l/r, upper_arm_l/r, forearm_l/r, hand_l/r, thigh_l/r, shin_l/r, foot_l/r")
	for socket_name in ["WeaponSocket_R", "WeaponSocket_L", "WeaponSocket_SecondaryGrip"]:
		var socket: WeaponSocket = _controller.get_socket(socket_name)
		if socket != null:
			lines.append(socket_name + ": " + str(socket.global_position))
	lines.append("Weapon: " + ("attached" if _test_weapon != null else "none"))
	_info_label.text = "\n".join(lines)


# Frees the current fighter and spawns the selected one at FIGHTER_POS.
# Physics stays off: this scene inspects clips, it does not play the game.
func _spawn_fighter(scene_path: String) -> void:
	if _fighter != null:
		_fighter.queue_free()
		_fighter = null
		_test_weapon = null
	var packed: PackedScene = load(scene_path) as PackedScene
	_fighter = packed.instantiate()
	_fighter.position = FIGHTER_POS
	add_child(_fighter)
	_controller = _fighter.get_node("FighterController")
	_player = _fighter.get_node("AnimationPlayer")
	_controller.controls_enabled = false
	_controller.set_physics_process(false)


# Fighter dropdown: Kael / Ryka / Veil Guard.
func _on_fighter_selected(index: int) -> void:
	match index:
		0:
			_spawn_fighter("res://scenes/fighters/kael.tscn")
		1:
			_spawn_fighter("res://scenes/fighters/ryka.tscn")
		2:
			_spawn_fighter("res://scenes/fighters/veil_guard.tscn")


# Animation dropdown: plays the selected clip from the start.
func _on_anim_selected(index: int) -> void:
	var anim_name: StringName = _anim_select.get_item_text(index)
	_controller.play_animation(anim_name)


# Play button: restarts the selected clip from the start.
func _on_play_pressed() -> void:
	var anim_name: StringName = _anim_select.get_item_text(_anim_select.selected)
	_controller.play_animation(anim_name)


# Pause button: freezes the player where it is.
func _on_pause_pressed() -> void:
	_player.pause()


# Attaches a simple accent-coloured blade to WeaponSocket_R (or detaches
# it when one is already attached), to show the socket following the hand.
func _on_weapon_pressed() -> void:
	var socket: WeaponSocket = _controller.get_socket("WeaponSocket_R")
	if _test_weapon != null:
		socket.detach_weapon()
		_test_weapon = null
		_weapon_button.text = "Attach test weapon"
		return
	var blade := Polygon2D.new()
	blade.polygon = PackedVector2Array([Vector2(0, -6), Vector2(90, 0), Vector2(0, 6)])
	blade.color = _controller.accent_color
	_test_weapon = blade
	if socket.attach_weapon(blade):
		_weapon_button.text = "Detach test weapon"
	else:
		_test_weapon = null
