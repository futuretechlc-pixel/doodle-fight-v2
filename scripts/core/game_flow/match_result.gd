# Match result — the data handed to the result screen at the end of a
# duel. Built once by DuelManager at match end; the fields are plain
# data so the UI layer (Package 6) can read them without any game logic.
# Brief reference: docs/briefs/full-05.md §11 (duel) and §12 (rewards).
class_name MatchResult
extends RefCounted

# Who won: "player" or "enemy". The winner node itself is passed through
# the round_finished/match flow, but the stored result keeps the id so
# the UI never has to compare node references.
var winner_id: String = ""
# True when the player won the match.
var did_player_win: bool = false
# True for a perfect victory: the player won the match without losing a
# round and without taking any damage (tracked by DuelManager via the
# combat adapter's fighter_damaged signal).
var perfect: bool = false
# Rounds each side won, and how many rounds were played (max 3).
var player_rounds_won: int = 0
var enemy_rounds_won: int = 0
var rounds_played: int = 0
# Reward split: base (victory 100 / defeat 35) plus the perfect bonus
# (+30), totalling total_reward. Practice matches never build one of
# these — practice pays 0 (brief §12).
var base_reward: int = 0
var perfect_bonus: int = 0
var total_reward: int = 0
# Match length in seconds, from the first round to the match end.
var duration_seconds: float = 0.0


# One-line summary for logs and the completion report.
func summary() -> String:
	var outcome := "VICTORY" if did_player_win else "DEFEAT"
	if perfect:
		outcome += " (PERFECT)"
	return "%s %d-%d in %d rounds, %d Veil Shards (%.1fs)" % [
		outcome, player_rounds_won, enemy_rounds_won, rounds_played,
		total_reward, duration_seconds,
	]
