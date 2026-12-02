extends Control
## Big-moment combat label ("CRITICAL!", "HEAD HIT!", "FIRST STRIKE", ...).
##
## A short on-screen text label that pops in over the fight, holds briefly,
## drifts upward and fades out. It is the text channel of the impact system:
## the GDD (§7.1) requires every hit to communicate where it landed, how
## powerful it was, whether it was critical, blocked, or a kill — the visual
## effects for that are specified, but no text label existed. This adds one,
## as proposed in the Shadow Fight 2 feel analysis
## (docs/analysis/shadowfight2-feel.md §1.3–§1.5, §8 principle 3).
##
## The words themselves are generic fighting-game terms already used by our
## own GDD ("Critical", "Perfect Victory"); nothing here copies Shadow Fight
## 2 content. All timings and colours are our own tuning.
##
## Usage (from combat code, once it exists):
##   HitLabel.spawn(get_parent(), "critical", Vector2(640, 300))
##   HitLabel.spawn(get_parent(), "combo", Vector2(640, 360), "COMBO x3")
## The label frees itself when its animation finishes. It never blocks
## input (mouse_filter is ignored) and never affects gameplay state.

## Kind definitions: default text, colour and font size per label kind.
const KINDS := {
	"critical": {"text": "CRITICAL!", "color": Color("#FFD34D"), "font_size": 72},
	"head": {"text": "HEAD HIT!", "color": Color("#FFB547"), "font_size": 56},
	"first_strike": {"text": "FIRST STRIKE", "color": Color("#42E9FF"), "font_size": 56},
	"perfect": {"text": "PERFECT!", "color": Color("#42E9FF"), "font_size": 72},
	"great": {"text": "GREAT!", "color": Color("#7CFFB2"), "font_size": 56},
	"parry": {"text": "PARRY!", "color": Color("#FFFFFF"), "font_size": 56},
	"combo": {"text": "COMBO", "color": Color("#FFFFFF"), "font_size": 48},
}

## Seconds the label stays fully visible between the pop-in and the fade.
const HOLD_TIME := 0.6
## Seconds the fade-out takes.
const FADE_TIME := 0.45
## Pixels the label drifts upward over its lifetime.
const RISE_PIXELS := 24.0

## Which kind this label shows. Must be a key of KINDS; unknown kinds fall
## back to "combo" with a warning (see _ready).
@export var kind: String = "critical"
## Overrides the kind's default text (e.g. "COMBO x3"). Empty = default.
@export var display_text: String = ""
## How long this label holds before fading. Overrides HOLD_TIME when > 0.
@export var hold_time: float = 0.0

var _label: Label


## Spawns a label as a child of [param parent], centred on [param at].
## Returns the label (already in the tree). The label frees itself.
static func spawn(parent: Node, p_kind: String, at: Vector2, text_override: String = "") -> Control:
	var scene := load("res://scenes/ui/hit_label.tscn") as PackedScene
	var label := scene.instantiate() as Control
	label.kind = p_kind
	label.display_text = text_override
	# Centre the 640x120 label on the given point.
	label.position = at - Vector2(320, 60)
	parent.add_child(label)
	return label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(640, 120)
	pivot_offset = size * 0.5

	var def: Dictionary = KINDS.get(kind, KINDS["combo"])
	if not KINDS.has(kind):
		push_warning("HitLabel: unknown kind '%s', falling back to 'combo'." % kind)
	var text := display_text if display_text != "" else String(def["text"])

	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.text = text
	_label.add_theme_font_size_override("font_size", int(def["font_size"]))
	_label.add_theme_color_override("font_color", def["color"] as Color)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 12)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)

	_play_animation()


## Pop in, hold, drift up and fade out, then free the label.
func _play_animation() -> void:
	var hold := hold_time if hold_time > 0.0 else HOLD_TIME
	scale = Vector2(0.6, 0.6)
	modulate.a = 0.0
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "scale", Vector2(1.12, 1.12), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 1.0, 0.08)
	tween.chain().tween_property(self, "scale", Vector2.ONE, 0.08)
	tween.chain().tween_interval(hold)
	tween.chain().tween_property(self, "position:y", position.y - RISE_PIXELS, FADE_TIME)
	tween.parallel().tween_property(self, "modulate:a", 0.0, FADE_TIME)
	tween.chain().tween_callback(queue_free)
