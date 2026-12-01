class_name SlashTrailConfig
extends Resource
## Look of one slash trail colour set (slash_cyan, slash_amber, slash_red).

## Identifier of this colour set.
@export var trail_id: StringName = &""
## Energy colour of the trail body.
@export var color: Color = Color.WHITE
## Colour of the bright leading edge next to the weapon.
@export var core_color: Color = Color.WHITE
## Seconds a trail point stays visible.
@export var duration: float = 0.18
## Opacity over a point's life (x: 0 = just spawned, 1 = expired).
@export var fade_curve: Curve
