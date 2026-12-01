# Result flow — the wiring node between the duel and Package 6's result
# screen. It owns no match state and duplicates no UI: when the
# DuelManager finishes a match it forwards the authoritative result to
# ResultScreen.show_result(did_win, reward_amount, perfect_bonus), and
# it forwards the screen's rematch/menu intents outward for the
# integrator (who owns pausing, restarting and scene changes).
# The integrator instances this node next to the DuelManager and the
# ResultScreen and sets the two exported paths; until then it warns and
# does nothing, so a missing link can never crash a match.
class_name ResultFlow
extends Node

# Forwarded UI intents, for the integrator to connect (scene changes
# and rematch restarts are the integrator's job, not this node's).
signal rematch_requested
signal menu_requested

# Node paths, set by the integrator in the game root scene. The duel
# manager path points at the DuelManager node; the result screen path
# points at Package 6's ResultScreen (res://scenes/ui/result_screen.tscn).
@export var duel_manager_path: NodePath = NodePath("")
@export var result_screen_path: NodePath = NodePath("")

var _manager = null
var _result_screen = null


# Resolves both paths and connects the signals. A missing node only
# warns: the match itself never depends on the result screen existing.
func _ready() -> void:
	_manager = _resolve(duel_manager_path)
	_result_screen = _resolve(result_screen_path)
	if _manager != null and _manager.has_signal("match_finished"):
		_manager.match_finished.connect(_on_match_finished)
	elif _manager == null and not duel_manager_path.is_empty():
		push_warning("ResultFlow: duel manager not found at %s" % duel_manager_path)
	if _result_screen != null:
		if _result_screen.has_signal("rematch_requested"):
			_result_screen.rematch_requested.connect(func() -> void: rematch_requested.emit())
		if _result_screen.has_signal("menu_requested"):
			_result_screen.menu_requested.connect(func() -> void: menu_requested.emit())
	elif not result_screen_path.is_empty():
		push_warning("ResultFlow: result screen not found at %s" % result_screen_path)


# Match end: forwards the authoritative result to the result screen.
# The screen shows "VICTORY"/"DEFEAT" and the total Veil Shards
# (base reward + perfect bonus) from the MatchResult.
func _on_match_finished(result: MatchResult) -> void:
	if _result_screen == null:
		return
	if not _result_screen.has_method("show_result"):
		push_warning("ResultFlow: result screen has no show_result method")
		return
	_result_screen.show_result(result.did_player_win, result.total_reward, result.perfect_bonus)


# Resolves an exported NodePath against this node, or null.
func _resolve(path: NodePath):
	if path == null or path.is_empty():
		return null
	return get_node_or_null(path)
