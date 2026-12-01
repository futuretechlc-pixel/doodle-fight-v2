# VEILBREAK — AI Behaviour and Game Flow (Package 5)

Veil Guard AI, Duel mode (best of three), Practice mode, rewards, and
the wiring to Packages 3, 4 and 6. Brief: `docs/briefs/full-05.md`.
Contracts: `COMBAT-CONTRACT.md` (§0 damage formula, §3.1 signals, §3.2
HitData) and `docs/FIGHTER_CONTRACT.md` (§11 animation names, §13
events, §7 scene tree).

## 1. Files

| File | Purpose |
|---|---|
| `scripts/ai/enemy_ai_config.gd` | `EnemyAIConfig` resource: all AI tuning in one place |
| `scripts/ai/enemy_state_machine.gd` | `EnemyStateMachine`: the 10 required AI states + timing |
| `scripts/ai/enemy_controller.gd` | `EnemyController`: distance, decisions, attacks, defence |
| `scripts/core/game_flow/duel_manager.gd` | `DuelManager`: best of three, 90 s timer, rewards |
| `scripts/core/game_flow/practice_manager.gd` | `PracticeManager`: no timer, passive/active, reset, regen |
| `scripts/core/game_flow/match_result.gd` | `MatchResult`: match outcome data for the result screen |
| `scripts/core/game_flow/reward_calculator.gd` | `RewardCalculator`: Veil Shards, single-award guard |
| `scripts/core/game_flow/result_flow.gd` | `ResultFlow`: DuelManager → ResultScreen wiring node |
| `scenes/game_modes/duel_mode.tscn` | Duel scene (fighters + effects node by path) |
| `scenes/game_modes/practice_mode.tscn` | Practice scene (fighters + effects node by path) |
| `scenes/results/result_flow.tscn` | Result-flow wiring node scene |
| `tests/ai/`, `tests/game_flow/` | Headless runners + mocks (see §7) |

No other package's files are touched. `project.godot` is unchanged (no
autoloads added); the managers work as regular nodes wired by signals.

> **No `.tres` preset.** `full-05.md` §3 lists `resources/ai/` as
> owned, but the standing process rule (2026-12-01 15:45 EET) allows
> only `scripts/ai/`, `scripts/core/game_flow/`, `scenes/game_modes/`,
> `scenes/results/`, `tests/ai/`, `tests/game_flow/` and this file —
> `resources/ai/` is **not** an approved Package 5 path, so no
> `veil_guard_default.tres` was created. The default tuning lives
> instead in `EnemyAIConfig`'s `@export` defaults: `EnemyAIConfig.new()`
> yields exactly the documented defaults (health 1000, stamina 100,
> speed 240, jump -420, light damage 90, heavy damage 170, stamina
> regen 18/s, reaction delay 0.25, light cooldown 1.0, heavy cooldown
> 2.5, block 0.6–1.2, retreat 0.4, decision interval 0.15, …), and the
> managers build one when no config is supplied. A `.tres` preset can
> be added later once `resources/ai/` is approved — it would only set
> the same fields, and no code change would be needed to use it.

## 2. AI states

`EnemyStateMachine` holds the ten required states. Each has entry
behaviour, a timed exit where the brief fixes one, and a documented
exit rule:

| State | Entry | Exit |
|---|---|---|
| IDLE | Stop moving | Decision |
| APPROACH | — (controller drives movement) | Decision |
| RETREAT | — (controller drives movement) | After `retreat_duration` (0.4 s) |
| ATTACK_LIGHT | `try_attack(light anim)` | Fighter `attack_finished` (or safety timeout: clip + 0.25 s) |
| ATTACK_HEAVY | `try_attack(heavy anim)` | Fighter `attack_finished` (or safety timeout) |
| BLOCK | `set_blocking(true)` | After a random 0.6–1.2 s; always releases the block pose |
| PARRY | `play_animation("parry")` | After the 0.67 s parry clip |
| HIT_REACT | Stop moving | After 0.67 s (hit_light clip) |
| KNOCKBACK | Stop moving | After 0.83 s (knockback clip) |
| DEFEATED | Stop moving, release block | Never (terminal) — except `reset()`, called by `EnemyController.start()` at round start, which is the only way out of it |

Transition rules enforced by the machine (not by convention):

- DEFEATED is terminal: no transition out is accepted.
- HIT_REACT / KNOCKBACK cannot be cut short by a decision; only a new
  hit (which refreshes or upgrades the reaction) or defeat may change
  them. Their timeout ends them.
- Decisions are only possible from IDLE and APPROACH. While attacking,
  reacting, blocking, parrying or defeated, the controller makes no new
  decision — this is what stops attack spam, instant cancels and
  attacking during recovery.
- A refused `try_attack` (fighter busy) leaves the machine in its old
  state instead of entering an attack state with no attack playing.

## 3. Distance rules

World distance between the fighters (never screen-space distance).
Thresholds come from `EnemyAIConfig` (brief §7): approach > 250 px,
observe 120–250 px, attack 60–120 px, retreat < 60 px.

Hysteresis (±15 px, `config.hysteresis`): a band only changes once the
distance has crossed the neighbouring boundary by the margin. Without
it the enemy flickers between two states when the distance sits on a
threshold (for example 249 ↔ 251 px flipping APPROACH/IDLE every
decision tick). With it, leaving APPROACH downward needs < 235 px, and
leaving OBSERVE upward needs > 265 px.

Behaviour per band:

- **APPROACH**: walk toward the opponent at full speed.
- **OBSERVE**: advance cautiously at half speed toward the opponent,
  watching rather than sprinting. The drift never stops while the band
  is OBSERVE, so the enemy always closes into strike range eventually
  — holding still here would stall the fight forever against a passive
  opponent (found by the end-to-end duel test: the enemy sat at 176 px
  and both rounds timed out with zero hits).
- **ATTACK**: attack when a cooldown is ready and stamina allows (see
  §4), otherwise hold a defensive stance. Attacks only start inside
  `attack_range` (105 px, the Vesper Blade reach), so the AI never
  swings at air.
- **RETREAT**: back away for 0.4 s, facing the opponent the whole time
  (the controller re-faces the enemy after setting retreat movement, so
  the fighter backs away instead of turning around); sometimes
  counter-attacks with a light instead (`counter_chance` 0.35).

## 4. Timing and anti-cheating

| Parameter | Value | Source |
|---|---|---|
| Decision interval | 0.15 s | Brief §8 |
| Reaction delay | 0.25 s | Brief §8 |
| Light cooldown | 1.0 s | Brief §8 |
| Heavy cooldown | 2.5 s | Brief §8 |
| Parry cooldown | 1.5 s | Package 5 choice (not in the brief) |
| Block duration | 0.6–1.2 s (random) | Brief §8 |
| Retreat duration | 0.4 s | Brief §8 |

Anti-cheating rules (brief §9), and how each is enforced:

- **No instant reactions.** When the opponent's `attack_started`
  fires, the AI only records the time. A block or parry is only
  possible from a decision tick at least 0.25 s later.
- **No perfect blocking.** Block and parry are rolls
  (`block_chance` 0.55, `parry_chance` 0.18), never certainties, and a
  reaction is attempted at most once per incoming attack.
- **No future knowledge.** The AI reacts only to the `attack_started`
  signal, which fires when the attack actually starts.
- **No attacking out of range.** Attacks only start inside
  `attack_range`.
- **No ignoring recovery.** The AI stays in ATTACK_* until the
  fighter's `attack_finished` signal fires (recovery is inside the
  clip), and `try_attack` refuses while the fighter is busy — a second
  guard.
- **No auto-cancel.** Decisions are impossible from ATTACK_*,
  HIT_REACT, KNOCKBACK, BLOCK, PARRY and DEFEATED.
- **Stamina is respected.** Light needs 12 stamina, heavy 25, parry
  10 (contract §0 costs); the AI checks the fighter's
  `current_stamina` before acting. Spending is Package 3's job.

Parry timing note: a parry may be attempted against any attack, and
whether it lands is decided by the 0.12 s parry window at hit time —
never by a second roll. A light attack's hit lands 0.20 s after its
attack starts, before the 0.25 s reaction delay allows a parry, so
lights are effectively unparryable on reaction; a heavy's 0.36 s
anticipation leaves a real window. That is the contract's "harder to
parry through timing, never randomness" (§0).

## 5. The enemy's weapon

The brief never names the enemy's weapon. Package 5 uses
**`vesper_blade`** as the documented default (balanced; light attacks
`vesper_light_1` / `vesper_light_2`, heavy `vesper_heavy`) and keeps
`weapon_id` a field of `EnemyAIConfig`, so the weapon changes without
touching code. The attack-animation tables for all three weapons live
in the config (`WEAPON_ATTACKS`). The AI's `attack_range` default
(105 px) matches the Vesper Blade reach in COMBAT-CONTRACT.md §1; when
the weapon changes, the integrator updates it to that weapon's reach
from Package 3's `WeaponData`.

## 6. Game flow

### Duel (`DuelManager`)

- Best of three, 90-second round timer, three rounds maximum, first to
  two round wins takes the match. One round break (1.0 s) between
  rounds.
- Round end: a fighter is defeated (via the combat adapter's
  `fighter_defeated` signal), or the timer expires. Timeout winner: the
  fighter with more remaining health; an exact tie goes to the player
  (the brief names no tiebreak — this choice is documented here).
- Signals: `round_started(round_number)`, `round_finished(winner)`
  (contract §3.1, winner is the winning fighter handle), and
  `match_finished(result: MatchResult)`.
- The manager owns the enemy AI: it creates the `EnemyController`,
  applies the `EnemyAIConfig` to the enemy fighter at setup (so the
  resource — not the fighter scene's defaults — is the single source of
  enemy tuning; note the scene default for stamina regen is 15/s and
  the config says 18/s), and resets both fighters to their spawns at
  full health/stamina each round.
- The HUD is fed through `CombatHud.update_combat_state(...)` whenever
  a value changes (whole-second timer, whole-number stamina, so the
  HUD's tweens are not rebuilt every frame). Names are "Kael"/"Ryka"/
  "Veil Guard".

### Practice (`PracticeManager`)

- No timer (the HUD is fed -1, which renders as ∞, and
  `set_practice_mode(true)` is called once).
- Enemy passive/active toggle (`set_enemy_active(bool)`): passive
  stands still, active fights normally.
- `reset_encounter()` restores both fighters to their spawns at full
  health/stamina. It also runs automatically 1.5 s after a defeat so
  the player is never stuck looking at a dead fighter.
- Health regenerates at 50/s for both fighters once no damage has been
  taken for 1 s. Stamina already regenerates in the fighter itself.
- `set_test_weapon(weapon_id)` records the weapon under test and emits
  `test_weapon_changed`; equipping is Package 3's job.
- Rewards: always 0 (`get_reward()`).

### Rewards (`RewardCalculator`)

Victory 100, defeat 35, practice 0, perfect victory +30 (brief §12).
All calculation lives in `RewardCalculator.calculate_reward`; the
single-award guard lives in `claim_reward()`: the first call pays, any
later call for the same match warns and returns 0. The DuelManager
claims exactly once, at match end, and stores the result in the
`MatchResult` (base reward, perfect bonus, total).

**Perfect victory** means: the player won the match, lost no rounds,
and took no damage at all (tracked via the adapter's `fighter_damaged`
signal).

**Persistence:** there is no `SaveManager` yet, so the calculator only
reports what was earned and guards the single award. The integrator
wires the claimed amount to `SaveManager` when it exists. No save file
format is invented here.

### Result flow (`ResultFlow`)

The wiring node between the duel and Package 6's result screen. It
owns no match state and duplicates no UI:

1. Instance `scenes/results/result_flow.tscn` in the game root next to
   the DuelManager and the ResultScreen.
2. Set `duel_manager_path` to the DuelManager node and
   `result_screen_path` to the ResultScreen node.
3. On `match_finished`, it calls
   `ResultScreen.show_result(did_win, reward_amount, perfect_bonus)`
   with the authoritative values from the `MatchResult`.
4. The screen's `rematch_requested` / `menu_requested` intents are
   forwarded as this node's own signals for the integrator, who owns
   pausing, restarting and scene changes.

Wiring the start of a match: connect
`MainMenu.start_requested(mode_id, fighter_id, weapon_id)` to the
approved game-flow entry point — `DuelManager.start_match()` for
`mode_id == "duel"`, `PracticeManager` setup + `set_enemy_active(true)`
for `"practice"`. The mode scenes already contain their manager; the
integrator only has to call `start_match()` (duel) after setting the
combat adapter.

## 7. Integration

### Combat adapter (Package 3) — injected, not built

`DuelManager` and `PracticeManager` take the combat adapter as an
injected dependency: any Node exposing the contract §3.1 signals
(`attack_started`, `attack_connected`, `fighter_damaged`,
`fighter_blocked`, `fighter_parried`, `fighter_defeated`,
`round_finished`). The `EnemyController` additionally reads the
opponent fighter's `attack_started` / `attack_finished` signals
directly (they are fighter-local, from `FighterController`).

At integration, point `combat_adapter_path` at Package 3's combat
manager (or the `EventBus` autoload once it forwards those signals)
and call `set_combat_adapter(...)`. The real manager drops in without
any change to Package 5 code — no Package 5 production file imports
anything from `tests/`.

### Effects (Package 4)

Set `effects_manager_path` to the `EffectsManager` node (the mode
scenes already wire it to the `CombatEffects` instance). On every
`attack_connected`, the managers call `effects_manager.play_hit(hit_data)`
when the method exists. The `EffectsManager` may also connect to the
same adapter/bus itself via `connect_event_bus(event_bus)` — either
path works; the managers never change combat state.

### HUD (Package 6)

Set `hud_path` to the `CombatHud` node. The managers call
`update_combat_state(player_health, player_max_health, enemy_health,
enemy_max_health, stamina, timer_seconds, round_number, player_name,
enemy_name)` and `set_practice_mode(true)` in practice. The HUD owns
all presentation; the managers only feed values.

### Fighter handles

A "fighter handle" in Package 5 is the node exposing the
`FighterController` API: the `FighterController` child of a real
fighter (the mode scenes wire `PlayerFighter/FighterController` and
`EnemyFighter/FighterController`), or the mock itself in tests. All
position access goes through `EnemyController.fighter_global_position`
/ `set_fighter_position`, which resolve the physics body parent for
real fighters.

### Known integration gaps (not Package 5 bugs)

- **`FighterController` exposes no `play_parry()`.** The fighter state
  machine has `play_parry()`, but the controller does not forward it.
  Package 5 drives the parry clip via `play_animation("parry")`; the
  defensive window is enforced by the AI's own PARRY state and
  timeout, not by the clip, and the mock combat manager resolves the
  parry from the fighter's parry-window flag. The clip may be cut short
  on the real fighter by its own state machine returning to idle — the
  parry still resolves correctly, only the pose may not hold the full
  0.67 s. Recommend Package 3 / the integrator expose
  `FighterStateMachine.play_parry()` on the controller.
- **Hit reactions and death/victory clips are Package 3's.** The AI
  enters HIT_REACT / KNOCKBACK / DEFEATED states from the adapter
  signals and gates its own decisions on them, but it does not play
  `hit_light` / `knockback` / `death` / `victory` on the real fighter —
  Package 3 owns those visuals.
- **The combat adapter, EventBus, GameManager and SaveManager do not
  exist yet.** Until Package 3 lands, defeats are only detected when
  an adapter is connected; the duel still runs (timer + timeout work)
  without one.

## 8. Mocks and the Package 3 swap

Package 3 does not exist yet, so the duel is exercised end-to-end
against test doubles. Every mock file carries a header comment saying
so. Nothing in `tests/` is production code and nothing in `scripts/`
imports it.

| Mock | Stands in for | Where |
|---|---|---|
| `MockFighter` | `FighterController` (same method set + signals) | `tests/ai/mocks/` |
| `MockEventBus` | `EventBus` autoload (§3.1 signals only) | `tests/ai/mocks/` |
| `MockCombatManager` | Package 3's combat manager | `tests/game_flow/mocks/` |
| `MockHitData` | `HitData` (§3.2 fields) | `tests/game_flow/mocks/` |

The mock combat manager resolves hits using **only** the contract §0
damage formula (Base × Weapon × Attack × Critical × Defense, rounded;
blocked ×0.25), emits the §3.1 signals, and forwards them to its
internal `MockEventBus` (the path Package 4's `connect_event_bus`
uses). It has no combos, no stamina costs, no hit-stop and no real
hitbox shapes — a hitbox-enable within weapon reach is the stand-in
for Package 3's overlap check.

**The swap:** when Package 3 publishes the real combat manager,
delete the four mock files, point `combat_adapter_path` at the real
manager, and change nothing in Package 5. The managers and the AI
only ever talk to "a Node with the §3.1 signals" and "a fighter
handle with the FighterController API". The AI issues attacks only
through `try_attack` with a contract animation name — never by
subtracting health directly — so the swap cannot change AI behaviour.

## 9. Tests

Headless SceneTree runners (same pattern as Package 1's
`tests/animation/validate_fighter.gd`): fixed 1/60 s steps, `[PASS]` /
`[FAIL]` per check, a `RESULT:` line, exit code 0 only when all pass.

```
godot --headless --path . -s tests/ai/validate_ai.gd
godot --headless --path . -s tests/game_flow/validate_game_flow.gd
```

`validate_ai.gd` covers brief §14 tests 1–9 and 15 (approach >250,
observe 120–250, attack 60–120, retreat <60, reaction delay ≥0.25,
light cooldown 1.0, heavy cooldown 2.5, no attack during recovery,
normal hitboxes, defeated enemy cannot attack) plus parry timing
(heavy anticipation leaves a real parry window; lights do not),
state-machine transition rules (DEFEATED terminal, hit reactions
cannot be cut short, BLOCK releases the pose), and the round-reset
regression (an enemy defeated in round 1 fights again in round 2 —
`start()` resets the machine out of DEFEATED; without it the enemy
stood still and the round could only end by timeout, found by the
end-to-end duel test).

`validate_game_flow.gd` covers brief §14 tests 10–14 (practice has no
timer, duel timer is 90 s, best-of-three, timeout winner by remaining
health, rewards awarded once) plus practice regeneration/reset, the
perfect bonus (+30), and the result-flow wiring to
`ResultScreen.show_result`.

Both runners use the mocks in `tests/ai/mocks/` and
`tests/game_flow/mocks/`; they do not need Package 1, 3, 4 or 6 files.
