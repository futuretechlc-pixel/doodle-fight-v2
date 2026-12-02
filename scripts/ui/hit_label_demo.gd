extends Control
## Demo scene for HitLabel: shows one label of each kind, then saves a
## screenshot and quits. Run under Xvfb with the Compatibility renderer:
##   xvfb-run -a godot --path <project> --rendering-driver opengl3 \
##       --resolution 1280x720 res://scenes/ui/hit_label_demo.tscn
## The screenshot is written to the path in CAPTURE_PATH.

const CAPTURE_PATH := "/tmp/df2-hit-labels-proof/hit_labels.png"
const HitLabelScene := preload("res://scenes/ui/hit_label.tscn")

const DEMO_LABELS := [
	{"kind": "critical", "text": "", "y": 110.0},
	{"kind": "head", "text": "", "y": 240.0},
	{"kind": "first_strike", "text": "", "y": 370.0},
	{"kind": "perfect", "text": "", "y": 500.0},
	{"kind": "combo", "text": "COMBO x3", "y": 620.0},
]


func _ready() -> void:
	for spec in DEMO_LABELS:
		var label := HitLabelScene.instantiate() as Control
		label.kind = String(spec["kind"])
		label.display_text = String(spec["text"])
		# Long hold so every label is fully visible in the screenshot.
		label.hold_time = 10.0
		label.position = Vector2(320, float(spec["y"]))
		add_child(label)
	# Let the pop-in finish, then capture and quit.
	await get_tree().create_timer(1.0).timeout
	var image := get_viewport().get_texture().get_image()
	var err := image.save_png(CAPTURE_PATH)
	if err != OK:
		push_error("HitLabel demo: failed to save screenshot (%s)" % err)
	get_tree().quit()
