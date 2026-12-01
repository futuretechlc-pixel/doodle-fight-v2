# Provides simultaneous touch controls that feed the shared Godot Input Map actions.
class_name MobileControls
extends Control

signal action_changed(action: StringName, pressed: bool)

@export_range(0.0, 0.8, 0.01) var dead_zone: float = 0.18
@export_range(32.0, 180.0, 1.0) var joystick_radius: float = 86.0
@export_range(1.0, 30.0, 0.5) var smoothing_speed: float = 18.0

var _touch_roles: Dictionary = {}
var _joystick_touch: int = -1
var _joystick_origin: Vector2 = Vector2.ZERO
var _joystick_target: Vector2 = Vector2.ZERO
var _joystick_value: Vector2 = Vector2.ZERO
var _held_action_counts: Dictionary = {}
var _mouse_role: StringName = &""

const GAME_ACTIONS: Array[StringName] = [
	&"move_left", &"move_right", &"jump", &"crouch",
	&"attack_light", &"attack_heavy", &"block"
]


# Registers the shared actions when the human-owned project settings have not yet defined them.
func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ensure_input_actions()
	queue_redraw()


# Smooths joystick output and keeps keyboard and touch movement on the same actions.
func _process(delta: float) -> void:
	_joystick_value = _joystick_value.move_toward(_joystick_target, smoothing_speed * delta)
	_sync_action(&"move_left", _joystick_value.x < -dead_zone)
	_sync_action(&"move_right", _joystick_value.x > dead_zone)
	_sync_action(&"crouch", _joystick_value.y > dead_zone)
	queue_redraw()


# Tracks each finger independently so a joystick and attack button can be held together.
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_handle_screen_touch(event)
	elif event is InputEventScreenDrag:
		_handle_screen_drag(event)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_mouse_button(event)
	elif event is InputEventMouseMotion and _mouse_role == &"joystick" and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		_update_joystick(event.position)


# Releases all synthetic actions if Android interrupts the app or opens system navigation.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_release_all_inputs()


# Creates only missing actions and supplies useful desktop fallbacks without editing project.godot.
func _ensure_input_actions() -> void:
	for action in GAME_ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	_add_key_if_missing(&"move_left", KEY_A)
	_add_key_if_missing(&"move_left", KEY_LEFT)
	_add_key_if_missing(&"move_right", KEY_D)
	_add_key_if_missing(&"move_right", KEY_RIGHT)
	_add_key_if_missing(&"jump", KEY_SPACE)
	_add_key_if_missing(&"jump", KEY_W)
	_add_key_if_missing(&"crouch", KEY_S)
	_add_key_if_missing(&"crouch", KEY_DOWN)
	_add_key_if_missing(&"attack_light", KEY_J)
	_add_key_if_missing(&"attack_heavy", KEY_K)
	_add_key_if_missing(&"block", KEY_L)


# Adds a physical key binding only when the action does not already contain that key.
func _add_key_if_missing(action: StringName, keycode: Key) -> void:
	for existing_event in InputMap.action_get_events(action):
		if existing_event is InputEventKey and existing_event.physical_keycode == keycode:
			return
	var key_event := InputEventKey.new()
	key_event.physical_keycode = keycode
	InputMap.action_add_event(action, key_event)


# Assigns a new finger to the joystick or to the button under its initial press position.
func _handle_screen_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		if _is_joystick_region(event.position) and _joystick_touch == -1:
			_joystick_touch = event.index
			_touch_roles[event.index] = &"joystick"
			_joystick_origin = event.position
			_update_joystick(event.position)
		else:
			var action := _button_action_at(event.position)
			if action != &"":
				_touch_roles[event.index] = action
				_set_action(action, true)
	else:
		_release_touch(event.index)


# Updates the joystick only for the finger that originally claimed it.
func _handle_screen_drag(event: InputEventScreenDrag) -> void:
	if _touch_roles.get(event.index, &"") == &"joystick":
		_update_joystick(event.position)


# Supports editor and desktop testing with a mouse while Android uses real touch IDs.
func _handle_mouse_button(event: InputEventMouseButton) -> void:
	if event.pressed:
		if _is_joystick_region(event.position) and _joystick_touch == -1:
			_mouse_role = &"joystick"
			_joystick_origin = event.position
			_update_joystick(event.position)
		else:
			var action := _button_action_at(event.position)
			if action != &"":
				_mouse_role = action
				_set_action(action, true)
	else:
		if _mouse_role == &"joystick":
			_joystick_target = Vector2.ZERO
		elif _mouse_role != &"":
			_set_action(_mouse_role, false)
		_mouse_role = &""


# Converts the current finger position into a clamped, dead-zone-aware joystick vector.
func _update_joystick(position: Vector2) -> void:
	var offset := position - _joystick_origin
	_joystick_target = (offset / maxf(joystick_radius, 1.0)).limit_length(1.0)
	if _joystick_target.length() < dead_zone:
		_joystick_target = Vector2.ZERO


# Releases exactly the action owned by a finger and clears joystick state when necessary.
func _release_touch(touch_index: int) -> void:
	if not _touch_roles.has(touch_index):
		return
	var role: StringName = _touch_roles[touch_index]
	_touch_roles.erase(touch_index)
	if role == &"joystick":
		_joystick_touch = -1
		_joystick_target = Vector2.ZERO
	else:
		_set_action(role, false)


# Maintains a reference count so two fingers cannot release the same held action prematurely.
func _set_action(action: StringName, pressed: bool) -> void:
	if pressed:
		var count: int = int(_held_action_counts.get(action, 0))
		_held_action_counts[action] = count + 1
		if count == 0:
			Input.action_press(action)
			action_changed.emit(action, true)
	else:
		var count: int = int(_held_action_counts.get(action, 0))
		if count <= 1:
			_held_action_counts.erase(action)
			Input.action_release(action)
			action_changed.emit(action, false)
		else:
			_held_action_counts[action] = count - 1


# Mirrors joystick state into the shared Input Map without repeatedly emitting unchanged values.
func _sync_action(action: StringName, pressed: bool) -> void:
	var is_pressed := Input.is_action_pressed(action)
	if pressed and not is_pressed:
		Input.action_press(action)
	elif not pressed and is_pressed and not _held_action_counts.has(action):
		Input.action_release(action)


# Clears every finger, mouse and synthetic action to prevent stuck movement after interruption.
func _release_all_inputs() -> void:
	for action in GAME_ACTIONS:
		Input.action_release(action)
	_held_action_counts.clear()
	_touch_roles.clear()
	_joystick_touch = -1
	_joystick_target = Vector2.ZERO
	_joystick_value = Vector2.ZERO
	_mouse_role = &""


# Keeps the joystick in the lower-left quadrant with enough room for the combat arena.
func _is_joystick_region(position: Vector2) -> bool:
	var viewport_size := get_viewport_rect().size
	return position.x < viewport_size.x * 0.43 and position.y > viewport_size.y * 0.43


# Resolves a touch point to one of the four large right-side combat buttons.
func _button_action_at(position: Vector2) -> StringName:
	var viewport_size := get_viewport_rect().size
	var button_centers := _button_centers(viewport_size)
	for action in button_centers:
		if position.distance_to(button_centers[action]) <= 54.0:
			return action
	return &""


# Calculates responsive button centers from the expanded logical viewport.
func _button_centers(viewport_size: Vector2) -> Dictionary:
	return {
		&"block": Vector2(viewport_size.x * 0.86, viewport_size.y * 0.59),
		&"attack_heavy": Vector2(viewport_size.x * 0.82, viewport_size.y * 0.77),
		&"attack_light": Vector2(viewport_size.x * 0.70, viewport_size.y * 0.87),
		&"jump": Vector2(viewport_size.x * 0.93, viewport_size.y * 0.86)
	}


# Draws the restrained dark-metal control surface without requiring external textures.
func _draw() -> void:
	var viewport_size := get_viewport_rect().size
	var joystick_center := Vector2(viewport_size.x * 0.19, viewport_size.y * 0.79)
	draw_circle(joystick_center, joystick_radius, Color("#171C2B", 0.72))
	draw_arc(joystick_center, joystick_radius, 0.0, TAU, 48, Color("#8491A8", 0.8), 2.0)
	draw_circle(joystick_center + _joystick_value * joystick_radius * 0.72, 31.0, Color("#42E9FF", 0.72))
	var labels := {&"block": "BLOCK", &"attack_heavy": "HEAVY", &"attack_light": "LIGHT", &"jump": "JUMP"}
	for action in _button_centers(viewport_size):
		var center: Vector2 = _button_centers(viewport_size)[action]
		var accent := Color("#42E9FF") if action == &"attack_light" else Color("#FFB547")
		var active := Input.is_action_pressed(action)
		draw_circle(center, 49.0, Color("#101727", 0.88))
		draw_arc(center, 49.0, 0.0, TAU, 48, accent if active else Color("#8491A8"), 3.0)
		draw_string(ThemeDB.fallback_font, center + Vector2(-30.0, 7.0), labels[action], HORIZONTAL_ALIGNMENT_CENTER, 60.0, 15, Color("#E5EAF2"))
