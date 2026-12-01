# Veil Shards reward calculator — the ONE place rewards are computed.
# Brief reference: docs/briefs/full-05.md §12.
# Victory 100, defeat 35, practice 0, perfect victory bonus +30.
# The single-award guard is the whole point of this class: claim_reward()
# pays out at most once per match, so a scene transition, a double
# match_finished signal, or a retried call can never award the same
# match twice. The integrator wires the claimed amount to SaveManager
# (which does not exist yet); this class never touches a save file and
# invents no save format — it only reports what was earned, once.
class_name RewardCalculator
extends RefCounted

# Reward table (brief §12). Kept as constants so no other script can
# drift from them.
const VICTORY_REWARD := 100
const DEFEAT_REWARD := 35
const PRACTICE_REWARD := 0
const PERFECT_BONUS := 30

# True once this match's reward has been claimed. Reset per match.
var _claimed: bool = false
# Amount paid by the last successful claim (0 when nothing was claimed).
var last_award: int = 0


# Pure calculation, no guard: what a match result is worth. Practice
# matches do not use this class at all (they pay 0 by definition), but
# the table is kept here so there is exactly one copy of the numbers.
static func calculate_reward(did_win: bool, perfect: bool) -> int:
	var amount := VICTORY_REWARD if did_win else DEFEAT_REWARD
	if did_win and perfect:
		amount += PERFECT_BONUS
	return amount


# Awards the match reward once. The first call returns the earned
# amount; every later call (same match, same calculator) warns and
# returns 0, so duplicate awards are impossible by construction.
func claim_reward(did_win: bool, perfect: bool) -> int:
	if _claimed:
		push_warning("RewardCalculator: reward already claimed for this match; refusing duplicate award")
		return 0
	_claimed = true
	last_award = calculate_reward(did_win, perfect)
	return last_award


# Readies the calculator for a new match. Called by DuelManager at
# match start; never called mid-match.
func reset_claim() -> void:
	_claimed = false
	last_award = 0


# True once this match's reward has been claimed.
func is_claimed() -> bool:
	return _claimed
