# Hit labels — improvement proposal (from the SF2 feel analysis)

## What this PR adds

A self-contained big-moment combat label (`HitLabel`): a short on-screen
text label — "CRITICAL!", "HEAD HIT!", "FIRST STRIKE", "PERFECT!",
"GREAT!", "PARRY!", "COMBO x3" — that pops in over the fight, holds
briefly, drifts up and fades out, then frees itself.

- `scripts/ui/hit_label.gd` — the label (Control + child Label, tweened
  pop/hold/rise/fade, `HitLabel.spawn(parent, kind, at, text)` API).
- `scenes/ui/hit_label.tscn` — the label scene.
- `scenes/ui/hit_label_demo.tscn` + `scripts/ui/hit_label_demo.gd` — a
  demo scene that shows one label of each kind and saves a screenshot.
- This proposal doc.

## Grounding

From `docs/analysis/shadowfight2-feel.md` §1.3–§1.5 and §8 principle 3:
Shadow Fight 2 names its big moments on screen — a red "CRITICAL!" pop-up,
a "HEAD HIT!" notification, round-end labels ("PERFECT", "GREAT", "FIRST
STRIKE"), and live style labels that escalate during a round. The label is
the reward, not just the damage.

Our GDD §7.1 already requires every hit to communicate where it landed,
how powerful it was, and whether it was critical, blocked, or a kill —
but it specifies only visual effects (flash, ring, shake, sparks). No text
label existed. This adds the text channel without changing the contract:
no changes to `COMBAT-CONTRACT.md` or the GDD, no changes to any existing
file.

## Deliberate choices (ours, not SF2's)

- The words are generic fighting-game terms already used by our own GDD
  ("Critical", "Perfect Victory"). No Shadow Fight 2 names are used.
- All timings (0.12 s pop, 0.6 s hold, 0.45 s fade, 24 px rise) and colours
  (gold critical, amber head hit, cyan first strike/perfect — our fighters'
  palette) are our own tuning. No public source gives SF2's values for any
  of these (analysis §6 items 4–5, 12).
- The label never blocks input and never touches gameplay state; it is
  purely presentational and frees itself.

## Proof

Demo render (Xvfb + Compatibility renderer, Godot 4.7.1, 1280×720):
`screenshots` in the PR report. The demo scene shows all five kinds at
once; each label is fully visible after its pop-in.

## Follow-ups (need another base)

- Wiring `HitLabel.spawn(...)` into the real combat flow needs the
  combat code on `integration/combined-test` (fighters, hit events,
  head-hurtbox detection) — this PR only provides the component.
- A floating damage-number variant is deliberately NOT included: the
  analysis found no evidence SF2 shows floating damage numbers mid-fight
  (analysis §1.7, §6 item 3). If we want them, that is a separate design
  decision, not an SF2-derived one.
