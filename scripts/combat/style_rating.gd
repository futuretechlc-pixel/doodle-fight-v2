extends RefCounted
## Style rating: rewards varied attacks, punishes repetition and passivity.
##
## A small, dependency-free rating tracker for the fight UI. It climbs when
## the fighter lands unblocked hits with *different* attacks, climbs slower
## when the same attack is repeated, falls when hits are blocked, and decays
## while the fighter goes passive. The current tier can be shown as a live
## label next to the health bar (see docs/analysis/style-rating-proposal.md).
##
## Design source: the Shadow Fight 2 feel analysis
## (docs/analysis/shadowfight2-feel.md §1.5, §8 principle 4) — SF2's style
## rating climbs through escalating labels as the fighter deals damage with
## varied moves and falls when hits are blocked, the fighter goes passive,
## or the same moves are repeated. Our tier names, thresholds and point
## values are OUR OWN tuning: no public source gives SF2's numbers
## (analysis §6 items 8, 11). Nothing here copies SF2 content.
##
## Pure logic, no nodes: usable from combat code, AI, or tests.
##   var style := load("res://scripts/combat/style_rating.gd").new()
##   style.record_hit("light_1", false)
##   style.record_idle(delta)
##   style.get_tier() # "STEADY" | "SHARP" | "FIERCE" | "RELENTLESS" | "LEGENDARY"

## Points for an unblocked hit with an attack not used in the last 3 hits.
const POINTS_NEW_ATTACK := 10
## Points for an unblocked hit repeating an attack used in the last 3 hits.
const POINTS_REPEAT_ATTACK := 4
## Points lost when a hit is blocked (can push the rating down a tier).
const POINTS_BLOCKED := -6
## Points lost per second of not landing a hit.
const DECAY_PER_SECOND := 3.0
## How many recent attack ids count as "recent" for the variety check.
const RECENT_WINDOW := 3

## Tier table: {name, threshold, label}. Tiers are ordered ascending.
const TIERS := [
	{"name": "STEADY", "threshold": 0, "label": "STEADY"},
	{"name": "SHARP", "threshold": 30, "label": "SHARP!"},
	{"name": "FIERCE", "threshold": 70, "label": "FIERCE!"},
	{"name": "RELENTLESS", "threshold": 120, "label": "RELENTLESS!"},
	{"name": "LEGENDARY", "threshold": 200, "label": "LEGENDARY!"},
]

var _points: int = 0
var _recent: Array[String] = []


## Records a landed hit. [param attack_id] identifies the attack
## (e.g. "light_1"); [param blocked] is true when the hit was blocked.
func record_hit(attack_id: String, blocked: bool) -> void:
	if blocked:
		_points = maxi(0, _points + POINTS_BLOCKED)
		return
	if attack_id == "":
		attack_id = "unknown"
	if _recent.has(attack_id):
		_points += POINTS_REPEAT_ATTACK
	else:
		_points += POINTS_NEW_ATTACK
	_recent.append(attack_id)
	while _recent.size() > RECENT_WINDOW:
		_recent.pop_front()


## Decays the rating while the fighter lands nothing. Call every frame
## (or tick) with the elapsed time; a no-op for non-positive deltas.
func record_idle(delta: float) -> void:
	if delta <= 0.0:
		return
	_points = maxi(0, _points - int(ceil(delta * DECAY_PER_SECOND)))


## Current point total (never negative).
func get_points() -> int:
	return _points


## Current tier name ("STEADY" .. "LEGENDARY").
func get_tier() -> String:
	var tier := String(TIERS[0]["name"])
	for entry in TIERS:
		if _points >= int(entry["threshold"]):
			tier = String(entry["name"])
	return tier


## Display label for the current tier ("STEADY" .. "LEGENDARY!").
func get_label() -> String:
	var label := String(TIERS[0]["label"])
	for entry in TIERS:
		if _points >= int(entry["threshold"]):
			label = String(entry["label"])
	return label


## Resets points and recent-attack memory (e.g. at round start).
func reset() -> void:
	_points = 0
	_recent.clear()
