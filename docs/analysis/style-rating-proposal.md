# Style rating — improvement proposal (from the SF2 feel analysis)

## What this PR adds

A dependency-free style-rating tracker (`StyleRating`, `RefCounted`, no
nodes) that rewards varied attacks and punishes repetition and passivity:

- `scripts/combat/style_rating.gd` — the tracker. `record_hit(attack_id,
  blocked)`, `record_idle(delta)`, `get_points()`, `get_tier()`,
  `get_label()`, `reset()`.
- `tests/test_style_rating.gd` — headless self-test (run with
  `godot --headless --path <project> -s res://tests/test_style_rating.gd`,
  exit code 0 = all pass).
- This proposal doc.

Tiers (our own names): STEADY → SHARP! → FIERCE! → RELENTLESS! →
LEGENDARY!, at 0 / 30 / 70 / 120 / 200 points. A new attack (not used in
the last 3 hits) earns 10 points, a repeat earns 4, a blocked hit loses
6, and idling decays 3 points per second.

## Grounding

From `docs/analysis/shadowfight2-feel.md` §1.5 and §8 principle 4:
Shadow Fight 2's style rating climbs through escalating labels as the
fighter deals damage with varied moves, and falls when hits are blocked,
the fighter goes passive, or the same moves are repeated; live labels
escalate during a round and the highest combo earns bonus coins at the
end of a fight.

## Deliberate choices (ours, not SF2's)

- Tier names, thresholds and point values are our own tuning. No public
  source gives SF2's numbers — the combo window and trigger values are
  ungrounded (analysis §6 items 8, 11), so nothing here claims to be
  SF2's system.
- The tracker is pure logic with no UI and no combat dependency, so it
  can be unit-tested off main and wired into the real fight later.
- It does not grant coins or rewards — only a tier and a label. Any
  reward link is a separate design decision.

## Proof

Headless self-test run (Godot 4.7.1): see the PR report for the full
output. 23 checks cover fresh state, variety vs repetition, the 3-hit
recent window sliding, blocked-hit penalty, idle decay (including zero
and negative deltas), reset, and empty attack ids.

## Follow-ups (need another base)

- Wiring the tracker into the real combat flow (calling `record_hit` on
  each landed/blocked hit and `record_idle` each frame, showing
  `get_label()` next to the health bar) needs the combat code on
  `integration/combined-test` — this PR only provides the module and its
  tests.
- Linking the highest tier reached to end-of-fight bonuses (the GDD
  already has a "Perfect Victory +30" score bonus) is a separate design
  decision for the game-flow slice.
