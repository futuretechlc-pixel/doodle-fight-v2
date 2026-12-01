# Draws a small original silhouette cue for the selected fighter without depending on Package 1 artwork.
extends Control

var accent_color: Color = Color("#42E9FF")
var compact_fighter: bool = false


# Updates the accent and proportions to distinguish Kael from Ryka in the selection screen.
func set_fighter_style(fighter_id: StringName, fighter_accent: Color) -> void:
	accent_color = fighter_accent
	compact_fighter = fighter_id == &"ryka"
	queue_redraw()


# Paints a restrained shadow-warrior preview using vector primitives at the current control size.
func _draw() -> void:
	var scale_factor := minf(size.x / 300.0, size.y / 150.0)
	var center_x := size.x * 0.5
	var head_radius := 15.0 * scale_factor
	var shoulder_y := 48.0 * scale_factor
	var hip_y := 98.0 * scale_factor
	var shoulder_width := 25.0 if compact_fighter else 31.0
	var body_color := Color("#090B13")
	var head_center := Vector2(center_x, 22.0 * scale_factor)
	draw_circle(head_center, head_radius, body_color)
	draw_arc(head_center, head_radius + 2.0, 0.0, TAU, 32, accent_color, 2.0)
	var torso := PackedVector2Array([
		Vector2(center_x - shoulder_width * scale_factor, shoulder_y),
		Vector2(center_x + shoulder_width * scale_factor, shoulder_y),
		Vector2(center_x + 17.0 * scale_factor, hip_y),
		Vector2(center_x - 17.0 * scale_factor, hip_y)
	])
	draw_colored_polygon(torso, body_color)
	draw_line(Vector2(center_x - shoulder_width * scale_factor, shoulder_y), Vector2(center_x - 48.0 * scale_factor, 91.0 * scale_factor), body_color, 11.0 * scale_factor)
	draw_line(Vector2(center_x + shoulder_width * scale_factor, shoulder_y), Vector2(center_x + 49.0 * scale_factor, 84.0 * scale_factor), body_color, 11.0 * scale_factor)
	draw_line(Vector2(center_x - 10.0 * scale_factor, hip_y), Vector2(center_x - 19.0 * scale_factor, 139.0 * scale_factor), body_color, 13.0 * scale_factor)
	draw_line(Vector2(center_x + 10.0 * scale_factor, hip_y), Vector2(center_x + 20.0 * scale_factor, 139.0 * scale_factor), body_color, 13.0 * scale_factor)
	draw_line(Vector2(center_x - 8.0 * scale_factor, 51.0 * scale_factor), Vector2(center_x + 28.0 * scale_factor, 56.0 * scale_factor), accent_color, 3.0 * scale_factor)
	if not compact_fighter:
		draw_line(Vector2(center_x - 7.0 * scale_factor, 34.0 * scale_factor), Vector2(center_x - 39.0 * scale_factor, 70.0 * scale_factor), accent_color, 3.0 * scale_factor)
	else:
		draw_circle(Vector2(center_x + 31.0 * scale_factor, 54.0 * scale_factor), 5.0 * scale_factor, accent_color)
