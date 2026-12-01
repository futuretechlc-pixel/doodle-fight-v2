# VEILBREAK — Combat Specification (Package 3)

Combat engine and weapon systems: damage, stamina, blocking, parrying,
combos, hitboxes, and the three weapons. This is the Package 3
deliverable doc — the numbers and rules the CombatManager implements,
so the integrator, Package 5 (AI/game flow) and Package 6 (input) can
rely on them without reading the code.

Contracts: `COMBAT-CONTRACT.md` (§0 formula/costs, §1 weapons, §3.1
signals, §3.2 HitData) and `docs/FIGHTER_CONTRACT.md` (§7 scene tree,
§11 animation names, §12 clip table, §13 events). Where this doc and
the contracts disagree, the contracts win.

## 1. Files

| File | Purpose |
|---|---|
| `scripts/weapons/weapon_data.gd` | `WeaponData` resource: the three weapons' numbers |
| `scripts/weapons/weapon_controller.gd` | `WeaponController`: who holds which weapon, socket mapping |
| `scripts/combat/hit_data.gd` | `HitData`: one resolved hit (§3.2 fields + final_damage) |
| `scripts/combat/combat_event_bus.gd` | `CombatEventBus`: the seven §3.1 signals, for effects |
| `scripts/combat/damage_calculator.gd` | `DamageCalculator`: the formula, pure functions |
| `scripts/combat/attack_data.gd` | `AttackData`: durations, phases, combo chains |
| `scripts/combat/combo_manager.gd` | `ComboManager`: chains + input buffer |
| `scripts/combat/stamina_manager.gd` | `StaminaManager`: costs + regen pause |
| `scripts/combat/guard_manager.gd` | `GuardManager`: block stability + guard break |
| `scripts/combat/parry_manager.gd` | `ParryManager`: the 0.12 s window + counter window |
| `scripts/combat/hitbox_controller.gd` | `HitboxController`: hitbox Area2Ds + distance fallback |
| `scripts/combat/combat_manager.gd` | `CombatManager`: the orchestrator (drop-in for P5's mock) |
| `tests/combat/validate_combat.gd` | Headless runner (unit + real-fighter integration) |
| `docs/COMBAT_SPEC.md` | This file |

No other package's files are touched. `project.godot` is unchanged (no
autoloads added); the CombatManager is a plain Node the integrator
instances in the game root and points `combat_adapter_path` at.

> **No `.tres` presets.** `resources/weapons/` is not an approved
> Package 3 path under the standing process rule (2026-12-01 15:45
> EET), so no `vesper_blade.tres` / `twin_fangs.tres` /
> `iron_reaver.tres` ship here. Weapons are constructed in code
> (`WeaponData.vesper_blade()` etc.) with exactly the values below. A
> preset added later by the integrator would only set the same fields.
> Package 4 reads `trail_color` from a `.tres` only when one exists
> (guarded by `ResourceLoader.exists`), so the absence breaks nothing.

## 2. Weapons

| Weapon | Multiplier | Reach | Speed | Recovery | Guard dmg | Mass | Trail |
|---|---|---|---|---|---|---|---|
| Vesper Blade | 1.00 | 105 px | 1.00 | 1.0 | 15 | 1.0 | Cyan `#42E9FF` |
| Twin Fangs | 0.65 / hit | 80 px | 1.25 | 0.85 | 10 | 0.7 | Amber `#FFB547` |
| Iron Reaver | 1.55 | 130 px | 0.80 | 1.3 | 25 | 1.8 | Red `#FF465C` |

Reach: Vesper 105 px is contract-published. Twin 80 px ("Short") and
Reaver 130 px ("Long") are Package 3's values — the same numbers
Package 5's mock used as estimates, now made authoritative here.
Guard damage: Vesper 15 is the contract example; Twin 10 and Reaver
25 are Package 3's values (heavier weapons press the guard harder).
Stamina costs are the same for all three weapons: light 12, heavy 25.

Attacks per weapon (contract §11 names):

- Vesper Blade: `vesper_light_1`, `vesper_light_2`, `vesper_heavy`.
- Twin Fangs: `twin_light_1` (right blade), `twin_light_2` (left
  blade), `twin_heavy` (both blades).
- Iron Reaver: `reaver_light`, `reaver_heavy` (two-handed).

Sockets (FIGHTER_CONTRACT.md §5): Vesper uses `WeaponSocket_R`;
Twin Fangs uses `WeaponSocket_R` + `WeaponSocket_L`, one blade each;
Iron Reaver uses `WeaponSocket_R` plus `WeaponSocket_SecondaryGrip`
for the supporting hand. `WeaponController.get_sockets_for_weapon`
and `active_sockets_for_attack` report these; the integrator attaches
the visuals when weapon art lands — equipping is logical only in this
package (see §9).

## 3. Damage formula

Final = Base × Weapon Multiplier × Attack Multiplier × Critical
Multiplier × Defense Multiplier, rounded to the nearest integer,
never below zero (contract §0).

- Base: always the attacker's LIGHT stat — Kael 100, Ryka 90, Veil
  Guard 90 (the Veil Guard numbers are Package 5's EnemyAIConfig
  defaults, kept here so the enemy matches the AI). The stats' heavy
  numbers (Kael 180, Ryka 155, Veil Guard 170) are the derived
  products (light × 1.8), never a second input — a heavy hit is
  base(light) × weapon × 1.8, not base(heavy) × 1.8.
- Attack multiplier: 1.8 for heavy attacks, 1.0 for light.
- Critical multiplier: 1.5 when the critical roll lands.
- Defense multiplier: 1.0 normally, 0.25 when blocked.

Example (contract §0): Kael, Vesper Blade, heavy, critical:
100 × 1.0 × 1.8 × 1.5 × 1.0 = 270.

Critical hits: `critical_chance` per-hit roll (default 0, so tests are
deterministic); `force_critical_next = true` forces the next resolved
hit critical. Both are test controls, same as Package 5's mock.

Hit categories (`HitData.hit_type`): `light`, `heavy`, `critical`,
`block`, `parry`, `kill`. `kill` is set when the hit defeats the
defender (so Package 4 plays its kill feedback); `is_critical` stays
independent. Blocked and parried hits never interrupt the defender —
Package 5's EnemyController returns early for them.

## 4. Attack timing

Clip durations (contract §12) and phase boundaries. The hitbox is
enabled at `ant_end` and disabled at `act_end` — never for the whole
clip. Vesper Light 1 is contract-pinned at 0.20/0.35; every other
attack uses the proportional windows (first ~27% anticipation, next
~20% active), which is exactly what Package 1's animation builder
already keys the event tracks to — so the documented boundaries and
the animation's event timing are the same numbers.

| Attack | Duration | Anticipation end | Active end |
|---|---|---|---|
| `vesper_light_1` | 0.75 s | 0.20 s | 0.35 s |
| `vesper_light_2` | 0.83 s | 0.22 s | 0.39 s |
| `vesper_heavy` | 1.33 s | 0.36 s | 0.63 s |
| `twin_light_1` | 0.58 s | 0.16 s | 0.27 s |
| `twin_light_2` | 0.58 s | 0.16 s | 0.27 s |
| `twin_heavy` | 1.00 s | 0.27 s | 0.47 s |
| `reaver_light` | 0.92 s | 0.25 s | 0.43 s |
| `reaver_heavy` | 1.50 s | 0.41 s | 0.71 s |

(The proportional values are duration × 0.27 / × 0.47, rounded to two
decimals; `AttackData.get_phases()` computes them from the clip table
at runtime, so the table above can never drift from the animation.)

## 5. Stamina

Costs (contract §0): light 12, heavy 25, block contact 8, parry
attempt 10, jump 0. Regeneration: Kael 18/s, Ryka 20/s (fighter
exports; the Veil Guard scene default is 15/s, the AI config says
18/s — the manager reads the fighter's own value, so either tuning
works).

Rules enforced by `StaminaManager` + `CombatManager`:

- An attack is refused when the fighter cannot afford it. Heavy is
  unavailable at low stamina; light only when ≥ 12 remains.
- Attacks that start through `try_attack` directly (the AI path) pay
  on `attack_started`, clamped at zero — a started attack is never
  refused for stamina after the fact.
- Block contact (8) and parry (10) are always deducted, clamped at
  zero: defence must stay possible at low stamina.
- Regeneration pauses during an attack and for 0.5 s after it ends,
  and while blocking. Implementation note: the FighterController
  regenerates every physics frame and Package 3 may not modify its
  file, so the pause is done through the controller's public
  `stamina_regen` export (set to 0, restored to the character's base
  value afterwards). No P1 code changes.

## 6. Blocking and guard break

A blocking defender takes 25% chip damage (contract §0) and the hit
is classified `block`. Blocking costs 8 stamina per contact. Every
blocked hit also removes the weapon's guard damage from the
defender's block stability pool:

| Fighter | Max stability |
|---|---|
| Kael | 100 |
| Ryka | 85 |
| Veil Guard | 85 (Package 3's value — the contract leaves it "per GDD tuning") |

Stability regenerates at 25/s while not blocking. When it hits zero
the guard breaks: the defender is knocked back, the block pose is
forced off, and blocking is refused until stability recovers past
half. A guard held forever against heavy pressure eventually breaks;
a guard managed in bursts holds.

Known limitation: while the guard is broken, a fighter that keeps
holding block still shows the block pose for a frame until the
manager forces it off (the pose is the fighter's loop state; the
combat resolution already treats the hit at full damage).

## 7. Parrying

Parry window: 0.12 s from the moment the parry clip starts
(contract §0). A hit landing inside the window is negated entirely:
no damage, the attacker is staggered (light hit reaction, 0.67 s),
the defender restores 15 stamina and gains a 0.5 s counterattack
opportunity. A hit outside the window resolves normally (block or
full damage). The window is timing, never a roll — a heavy attack's
longer anticipation is what makes it parryable, a light attack's
short anticipation is what makes it hard (AI_BEHAVIOR.md §4).

How the window opens for real fighters: `CombatManager.play_parry()`
is the sanctioned entry point (plays the clip through the state
machine, spends 10 stamina, opens the window). The AI drives the
parry clip directly with `play_animation("parry")`, so the manager
also detects the clip starting — primarily through the
AnimationPlayer's `animation_started` signal (synchronous, never
missed), with a per-frame poll as a backstop. Test doubles that
expose their own `parry_window_remaining` (Package 5's MockFighter)
are read directly instead of double-tracked.

## 8. Combos and input buffer

Chain per weapon: Light 1 → Light 2 → Heavy Finisher, three hits
maximum (contract §0). The chain advances only on a CONNECTED hit;
whiffed swings never advance it. The 0.35 s combo window opens when
the connected attack FINISHES — the clip outlasts a window measured
from the hit, so a window measured from the hit would already be
closed when the fighter is free to swing again. A newer connected hit
supersedes the previous attack's window (it is erased when the hit
lands), so the old window cannot expire mid-chain and wipe the step
while the new hit is still pending — the chain's continuation is
governed by the latest attack's finish.

Entry points (Package 6 input / AI):

- `request_attack(fighter, attack_id)` — explicit attack. Refuses
  unknown animations, attacks the held weapon does not own (no silent
  fallback to another weapon's attack), unaffordable attacks, and
  defeated fighters. A busy fighter gets the input buffered instead
  of refused.
- `request_light(fighter)` — combo-aware light: follows the chain
  (Light 1 → Light 2 → finisher at step 2).
- `request_heavy(fighter)` — the weapon's heavy attack.
- `play_parry(fighter)` — see §7.

Input buffer: 0.15 s. An input pressed while the fighter is busy is
stored and executed on the first frame the fighter is free. The
buffer holds one input (the latest press wins); an expired buffer is
dropped, never fired late. There are no recovery cancels in the
prototype — a buffered input waits for `attack_finished`, never cuts
recovery short (P5 anti-cheating rule "no auto-cancel").

## 9. Hitboxes and hurtboxes

The fighter scene owns the nodes (FIGHTER_CONTRACT.md §7):
`Combat/Hurtbox` (layer 3 player / 4 enemy, mask 0),
`Combat/LightHitbox` and `Combat/HeavyHitbox` (layer 5 player / 6
enemy, mask 4/3, shapes disabled by default). The HitboxController
only configures and toggles them:

- On `hitbox_enable`: the shape is sized for the weapon reach and
  the fighter's facing — light spans from 5 px behind the body centre
  to the reach, heavy to reach + 20 px (this reproduces the base
  scene's defaults for the Vesper Blade exactly) — monitoring is
  turned on, and an immediate distance check resolves a defender
  already standing in range.
- One rule decides every hit: the defender must be in front of the
  attacker and the centre-to-centre distance must be within the weapon
  reach (the same rule Package 5's mock used). The Area2D overlap is
  only the trigger that re-checks the rule — a defender walking into
  the arc mid-swing is caught by `area_entered` and by the
  per-physics-frame poll, but the hit still only lands when the
  distance rule holds. That keeps both detection paths identical: a
  hitbox sized to the reach would otherwise let a defender's 64 px-wide
  hurtbox be hit from reach + 32 px away.
- On `hitbox_disable` (or attack end, or interruption): the shape and
  monitoring are switched off at once. A safety net in the manager
  disables any hitbox left active after its attack was interrupted.
- Duplicate prevention: one attack cannot hit the same defender
  twice, even when several detection paths fire — the manager keeps a
  per-attack hit set, cleared on `attack_started`.
- Fighters without Combat nodes (test doubles) resolve by the forward
  distance check only.

Hit reactions (Package 3 owns the clips): a light hit plays
`hit_light` (0.67 s stagger), a heavy or critical hit plays
`knockback`; a lethal hit plays `death` on the loser and `victory`
on the winner. The victory cannot start while the winner is still
in a one-shot (the killing attack itself), so the manager records it
as pending and plays it from `_process` on the first frame the
attack clip has ended. A blocked hit plays no reaction (the block pose
holds); a guard break plays `knockback`. A parried hit staggers the
attacker with `hit_light`.

## 10. Signals and the event bus

Combat signals (contract §3.1, exact names and arguments), emitted
on the CombatManager and forwarded to its internal `CombatEventBus`:

| Signal | Arguments | When |
|---|---|---|
| `attack_started` | (attacker, attack_id) | An attack begins |
| `attack_connected` | (attacker, defender, hit_data) | An attack connects |
| `fighter_damaged` | (fighter, damage) | A fighter takes damage |
| `fighter_blocked` | (fighter) | A fighter blocks a hit |
| `fighter_parried` | (fighter) | A fighter parries |
| `fighter_defeated` | (fighter) | A fighter is defeated |
| `round_finished` | (winner) | A round ends — emitted by game flow, never by combat |

`HitData` carries the §3.2 fields plus `final_damage` (the resolved
number, so listeners never recompute the formula).

## 11. Integration

### Package 5 (AI + game flow) — the mock swap

The CombatManager is a drop-in replacement for
`MockCombatManager`: the same seven signals, the same
`register_fighter` / `get_opponent` / `resolve_hit` surface, the same
`force_critical_next` / `critical_chance` test controls, and the same
internal event bus. To swap: delete the four mock files
(`MockFighter`, `MockEventBus`, `MockCombatManager`, `MockHitData`),
point `combat_adapter_path` at the CombatManager, and change nothing
in Package 5. Differences from the mock, all intentional:

- Real hitboxes (Area2D + distance fallback) instead of a reach check
  at `hitbox_enable` only.
- Stamina costs, combos, guard stability, parry windows, hit
  reactions, death/victory — the mock had none of these.
- Lethal hits are classified `kill` (the mock kept light/heavy/
  critical); blocked chip damage can defeat (same as the mock).
- The AI's attack path is unchanged: it calls `try_attack` directly,
  checks `current_stamina` before acting, and the manager spends on
  `attack_started`. Its parry path is unchanged too: it plays the
  parry clip, and the manager detects the clip start.

### Package 4 (effects + audio)

The manager never calls Package 4 directly. Effects arrive through
the two paths Package 5 already wires: the game-flow managers call
`effects_manager.play_hit(hit_data)` on every `attack_connected`,
and the EffectsManager connects to the bus through
`connect_event_bus(event_bus)`. `HitData` exposes exactly the fields
`play_hit` reads (`hit_type`, `is_critical`, `attacker`, `defender`,
`hit_position`, `hit_direction`, `weapon_id`). Weapon trail
registration (`register_weapon_trail`) needs a weapon tip node, which
does not exist until weapon art lands — the integrator calls it when
equipping the visual; combat does not depend on it.

### Package 6 (input)

Call `request_attack` / `request_light` / `request_heavy` /
`play_parry` on the CombatManager — never `try_attack` directly for
player input, or stamina and combo rules are bypassed. Blocking is
the fighter's `set_blocking(true/false)`; the manager reads the
blocking state from the state machine.

### Round reset

The integrator calls `reset_fighter_state(fighter)` on round reset
alongside the fighter's own `reset_stats()`: it clears combo, guard,
parry, hit-set, defeat and regen-pause state.

## 12. Known issues and gaps

- No `.tres` weapon presets (see §1) and no weapon visuals: equipping
  is logical only; `register_weapon_trail` waits on art.
- No `EventBus` autoload yet (shared file, integrator-owned). The
  manager's internal `CombatEventBus` is the forwarding target until
  it lands.
- The victory clip can be cut short by the round break (1.0 s) — the
  DuelManager resets fighters immediately after the round ends.
- Blocked chip damage can defeat (matches the mock; the contract does
  not forbid it).
- `reset_fighter_state` clears combat state, but a fighter whose clip
  is still in its anticipation phase re-arms its hitbox at `ant_end`
  (the clip's own method event) and can land a hit after the reset.
  Callers must reset between attacks, as game flow does at round end
  after the killing blow has already connected.
- A guard-broken fighter may show the block pose for a frame before
  the manager forces it off (see §6).
- The parry window opens ~1 frame after the clip starts on the
  polling backstop path; the `animation_started` primary path opens it
  synchronously.
- Headless validation only; no Android device test yet.

## 13. Tests

Run from the Package 3 workdir (which overlays Package 1's files for
the real-fighter tests — see the test file header):

```
godot --headless --path . -s tests/combat/validate_combat.gd
```

Covers: the damage formula (including the contract example 270),
weapon multipliers and costs, attack durations and phases, combo
chain/window/buffer, stamina costs and regen pause, guard stability
and break, parry window and counter window, duplicate-hit prevention,
hitbox disable after the active phase, all three weapons, attack
refusal (unaffordable, wrong weapon, defeated), the event-bus
forwarding, and the mock-swap interface surface. Prints one
`[PASS]`/`[FAIL]` line per check and exits 0 only when all pass.
