# Silhouette factory — generates the prototype fighter part textures at runtime.
# Contract reference: docs/FIGHTER_CONTRACT.md §1.3 and §4.
# No PNG files are committed for the prototype; Package 2 replaces these
# generated textures with hand-drawn art without changing any node path,
# bone, or animation. Every texture is drawn on a square canvas with the
# part's long axis along X, so FighterController can scale it onto the
# bone segment it covers.
class_name SilhouetteFactory
extends RefCounted

# Main silhouette colour (GDD §10 palette) and the inner shadow colour.
const SILHOUETTE_COLOR := Color("090B13")
const SHADOW_COLOR := Color("171C2B")
# Fixed internal canvas: every part texture is this size; the caller scales it.
const CANVAS_SIZE := 128

# Part identifiers. FighterController maps each bone to one of these.
const PART_HIPS := &"hips"
const PART_TORSO_LOWER := &"torso_lower"
const PART_TORSO_UPPER := &"torso_upper"
const PART_NECK := &"neck"
const PART_HEAD := &"head"
const PART_SHOULDER := &"shoulder"
const PART_UPPER_ARM := &"upper_arm"
const PART_FOREARM := &"forearm"
const PART_HAND := &"hand"
const PART_THIGH := &"thigh"
const PART_SHIN := &"shin"
const PART_FOOT := &"foot"

# All part types the factory can draw, in a stable order.
const ALL_PARTS: Array[StringName] = [
	PART_HIPS, PART_TORSO_LOWER, PART_TORSO_UPPER, PART_NECK, PART_HEAD,
	PART_SHOULDER, PART_UPPER_ARM, PART_FOREARM, PART_HAND,
	PART_THIGH, PART_SHIN, PART_FOOT,
]

# Cache so three fighters share one generated texture per part/character.
static var _texture_cache: Dictionary = {}


# Returns the generated texture for a part. Results are cached per
# (part, character, accent), so repeated fighters cost nothing extra.
static func texture_for(part: StringName, character_id: String, accent: Color) -> ImageTexture:
	var key := "%s|%s|%s" % [part, character_id, accent.to_html()]
	if _texture_cache.has(key):
		return _texture_cache[key]
	var img := Image.create(CANVAS_SIZE, CANVAS_SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	_draw_part(img, part, character_id, accent)
	var tex := ImageTexture.create_from_image(img)
	_texture_cache[key] = tex
	return tex


# Draws one part into the image. The shape is a horizontal capsule whose
# length spans the canvas (the caller scales it to the bone segment); the
# head is a round blob with a glowing accent slit, the torso parts are
# wider capsules. Small per-character details (scarf, armor edge, helmet
# slit) are accent-coloured so the three fighters read differently.
static func _draw_part(img: Image, part: StringName, character_id: String, accent: Color) -> void:
	var c := CANVAS_SIZE * 0.5
	match part:
		PART_HEAD:
			# Round head blob with a narrow glowing eye slit (the Veil Guard
			# helmet opening is the same slit, drawn wider and brighter).
			_draw_disc(img, c, c, 44.0, SILHOUETTE_COLOR)
			_draw_disc(img, c, c, 34.0, SHADOW_COLOR)
			var slit_h := 10.0 if character_id == "veil_guard" else 6.0
			img.fill_rect(Rect2i(int(c - 22), int(c - slit_h * 0.5), 44, int(slit_h)), accent)
		PART_NECK:
			_draw_capsule(img, 20.0, c, 108.0, c, 14.0, SILHOUETTE_COLOR)
			if character_id == "kael":
				# Kael's scarf: an accent band across the neck.
				img.fill_rect(Rect2i(28, int(c - 4), 72, 8), accent)
		PART_TORSO_LOWER:
			_draw_capsule(img, 14.0, c, 114.0, c, 40.0, SILHOUETTE_COLOR)
			_draw_capsule(img, 26.0, c, 102.0, c, 30.0, SHADOW_COLOR)
		PART_TORSO_UPPER:
			_draw_capsule(img, 12.0, c, 116.0, c, 44.0, SILHOUETTE_COLOR)
			_draw_capsule(img, 24.0, c, 104.0, c, 33.0, SHADOW_COLOR)
		PART_HIPS:
			_draw_capsule(img, 18.0, c, 110.0, c, 34.0, SILHOUETTE_COLOR)
		PART_SHOULDER:
			_draw_disc(img, c, c, 30.0, SILHOUETTE_COLOR)
			if character_id == "ryka":
				# Ryka's asymmetric armor: an accent edge on the shoulder pad.
				_draw_disc(img, c - 14.0, c, 12.0, accent)
		PART_HAND:
			_draw_capsule(img, 34.0, c, 94.0, c, 16.0, SILHOUETTE_COLOR)
		PART_FOOT:
			# Foot points forward: a capsule with a toe wedge at the front.
			_draw_capsule(img, 22.0, c, 100.0, c, 15.0, SILHOUETTE_COLOR)
			_draw_disc(img, 100.0, c + 4.0, 12.0, SILHOUETTE_COLOR)
		_:
			# Limb segments (upper arm, forearm, thigh, shin): plain capsule.
			_draw_capsule(img, 10.0, c, 118.0, c, 17.0, SILHOUETTE_COLOR)
			_draw_capsule(img, 22.0, c, 106.0, c, 11.0, SHADOW_COLOR)


# Fills a horizontal capsule (stadium shape) between two centres.
# Only the bounding rectangle is scanned, so generation stays fast.
static func _draw_capsule(img: Image, x1: float, y: float, x2: float, _y2: float, radius: float, color: Color) -> void:
	var r := int(ceil(radius))
	var min_x := int(max(0.0, x1 - radius))
	var max_x := int(min(float(CANVAS_SIZE - 1), x2 + radius))
	var min_y := int(max(0.0, y - radius))
	var max_y := int(min(float(CANVAS_SIZE - 1), y + radius))
	for px in range(min_x, max_x + 1):
		for py in range(min_y, max_y + 1):
			if _dist_to_segment(float(px), float(py), x1, y, x2, y) <= radius:
				img.set_pixel(px, py, color)


# Fills a disc centred at (cx, cy).
static func _draw_disc(img: Image, cx: float, cy: float, radius: float, color: Color) -> void:
	var r := int(ceil(radius))
	var min_x := int(max(0.0, cx - radius))
	var max_x := int(min(float(CANVAS_SIZE - 1), cx + radius))
	var min_y := int(max(0.0, cy - radius))
	var max_y := int(min(float(CANVAS_SIZE - 1), cy + radius))
	for px in range(min_x, max_x + 1):
		for py in range(min_y, max_y + 1):
			var dx := float(px) - cx
			var dy := float(py) - cy
			if dx * dx + dy * dy <= radius * radius:
				img.set_pixel(px, py, color)


# Distance from a point to the segment (x1,y1)-(x2,y2); used by _draw_capsule.
static func _dist_to_segment(px: float, py: float, x1: float, y1: float, x2: float, y2: float) -> float:
	var dx := x2 - x1
	var dy := y2 - y1
	var len_sq := dx * dx + dy * dy
	var t := 0.0
	if len_sq > 0.0:
		t = clampf(((px - x1) * dx + (py - y1) * dy) / len_sq, 0.0, 1.0)
	var cx := x1 + t * dx
	var cy := y1 + t * dy
	var ex := px - cx
	var ey := py - cy
	return sqrt(ex * ex + ey * ey)
