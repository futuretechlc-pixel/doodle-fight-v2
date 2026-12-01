extends Node2D
## Manual preview scene for Package 4: shows every hit category without the real fighters.
##
## Keys 1-6 (or a tap / click, which cycles) play light, heavy, critical, block,
## parry and kill on a stand-in target, while a stand-in weapon swings with a
## slash trail. Uses mock nodes only, so it runs before Packages 1-3 land.
## This is a development tool, not part of the shipped game flow.

const MANAGER_SCENE: PackedScene = preload("res://scenes/effects/combat_effects.tscn")
const FLASH_SHADER: Shader = preload("res://tests/effects/fixtures/flash_fixture.gdshader")
const CATEGORIES: Array[StringName] = [&"light", &"heavy", &"critical", &"block", &"parry", &"kill"]
const ACCENTS: Array[Color] = [Color("42e9ff"), Color("ffb547"), Color("ff465c")]
const TRAIL_SETS: Array[StringName] = [&"slash_cyan", &"slash_amber", &"slash_red"]
const WEAPONS: Array[StringName] = [&"vesper_blade", &"twin_fangs", &"iron_reaver"]
## Seconds one stand-in swing takes.
const SWING_SECONDS: float = 0.75

var _manager: Node2D
var _target: Polygon2D
var _attacker: Node2D
var _arm: Node2D
var _tip: Node2D
var _label: Label
var _next_category: int = 0
var _loadout: int = 0
var _swing_time: float = -1.0
var _pending_category: StringName = &""


## Builds the backdrop, a camera, two stand-in silhouettes and the effects manager.
func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("101727"))
	var camera: Camera2D = Camera2D.new()
	camera.position = Vector2(640, 360)
	add_child(camera)
	var floor_line: Polygon2D = Polygon2D.new()
	floor_line.polygon = PackedVector2Array([Vector2(0, 560), Vector2(1280, 560), Vector2(1280, 720), Vector2(0, 720)])
	floor_line.color = Color("25344d")
	add_child(floor_line)

	_attacker = Node2D.new()
	_attacker.name = "DemoAttacker"
	_attacker.position = Vector2(520, 560)
	add_child(_attacker)
	_attacker.add_child(_make_silhouette(null))
	_arm = Node2D.new()
	_arm.position = Vector2(10, -150)
	_attacker.add_child(_arm)
	var blade: Polygon2D = Polygon2D.new()
	blade.polygon = PackedVector2Array([Vector2(0, -3), Vector2(105, -1), Vector2(105, 1), Vector2(0, 3)])
	blade.color = Color("171c2b")
	_arm.add_child(blade)
	_tip = Node2D.new()
	_tip.position = Vector2(105, 0)
	_arm.add_child(_tip)

	var flash_material: ShaderMaterial = ShaderMaterial.new()
	flash_material.shader = FLASH_SHADER
	_target = _make_silhouette(flash_material)
	_target.name = "DemoTarget"
	_target.position = Vector2(700, 560)
	_target.scale.x = -1.0
	add_child(_target)

	var hud: CanvasLayer = CanvasLayer.new()
	hud.layer = 10
	add_child(hud)
	_label = Label.new()
	_label.position = Vector2(24, 20)
	hud.add_child(_label)

	_manager = get_node_or_null("/root/EffectsManager")
	if _manager == null:
		_manager = MANAGER_SCENE.instantiate()
		add_child(_manager)
	_manager.register_camera(camera)
	_equip(0)
	_update_label(&"")


## Keys 1-6 pick a category, W changes the weapon/colour, a tap or click cycles categories.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = (event as InputEventKey).keycode
		if key >= KEY_1 and key <= KEY_6:
			start_attack(CATEGORIES[key - KEY_1])
		elif key == KEY_W:
			_equip((_loadout + 1) % WEAPONS.size())
	elif (event is InputEventScreenTouch or event is InputEventMouseButton) and event.pressed:
		start_attack(CATEGORIES[_next_category])
		_next_category = (_next_category + 1) % CATEGORIES.size()


## Starts a stand-in swing that will land a hit of the given category.
func start_attack(category: StringName) -> void:
	if _swing_time >= 0.0:
		return
	_pending_category = category
	_swing_time = 0.0
	_manager.handle_animation_event(_attacker, &"attack_started")
	_update_label(category)


## Drives the stand-in swing and fires the same animation events the real fighter will.
func _process(delta: float) -> void:
	if _swing_time < 0.0:
		return
	var previous: float = _swing_time
	_swing_time += delta
	# Same phases as vesper_light_1: anticipation 0.00-0.20, active 0.20-0.35, recovery to 0.75.
	_arm.rotation = lerpf(-2.2, 0.5, smoothstep(0.2, 0.35, _swing_time))
	if previous < 0.2 and _swing_time >= 0.2:
		_manager.handle_animation_event(_attacker, &"trail_enable")
		_manager.handle_animation_event(_attacker, &"sound_whoosh")
	if previous < 0.3 and _swing_time >= 0.3:
		_manager.play_hit_effect(_pending_category, Vector2(640, 430), Vector2.RIGHT, _target, ACCENTS[_loadout])
	if previous < 0.35 and _swing_time >= 0.35:
		_manager.handle_animation_event(_attacker, &"trail_disable")
	if _swing_time >= SWING_SECONDS:
		_manager.handle_animation_event(_attacker, &"attack_finished")
		_swing_time = -1.0


## Registers the stand-in weapon's trail with the chosen weapon identity and colour set.
func _equip(loadout: int) -> void:
	_loadout = loadout
	_manager.unregister_fighter(_attacker)
	_manager.register_weapon_trail(_attacker, _tip, _arm, WEAPONS[loadout], TRAIL_SETS[loadout])
	_update_label(&"")


## Shows the controls and the last category played.
func _update_label(category: StringName) -> void:
	_label.text = "VEILBREAK effects preview\n1-6: light heavy critical block parry kill   W: weapon (%s)   tap: next\nLast: %s" % [
		WEAPONS[_loadout], category]


## Builds a simple dark stand-in figure roughly the contract height (210 px).
func _make_silhouette(silhouette_material: Material) -> Polygon2D:
	var body: Polygon2D = Polygon2D.new()
	body.polygon = PackedVector2Array([
		Vector2(-22, 0), Vector2(-16, -90), Vector2(-26, -160), Vector2(-10, -182),
		Vector2(-12, -200), Vector2(0, -210), Vector2(12, -200), Vector2(10, -182),
		Vector2(26, -160), Vector2(16, -90), Vector2(22, 0),
	])
	body.color = Color("090b13")
	body.material = silhouette_material
	return body
