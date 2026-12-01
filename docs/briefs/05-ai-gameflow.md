PART VI: PACKAGE 5
ENEMY AI AND GAME FLOW

<details>
<summary>Assistant assignment: AI and Game Flow</summary>

1. Goal

Implement the Veil Guard opponent and the core game progression flow.

You are responsible for:

Enemy finite-state machine.

Distance-based decisions.

Attack decisions.

Blocking.

Retreating.

Recovery.

Duel rounds.

Practice mode.

Victory and defeat flow.

Reward handling.

You must use Package 1's fighter scene and Package 3's combat interfaces.

2. Branch
ai/package-5-ai-gameflow
3. Owned Files and Folders

You exclusively own:

scripts/ai/
scripts/core/game_flow/
scenes/game_modes/
scenes/results/
resources/ai/
tests/ai/
tests/game_flow/
docs/AI_BEHAVIOR.md

You must not modify:

Fighter skeleton.

Combat calculations.

Weapon resources.

Effects.

UI.

Android settings.

4. Dependencies

Required:

Package 1 fighter contract.

Package 3 combat signals and attack interface.

Package 4 effects integration for final hit responses.

Package 6 UI integration contract for result screens.

Temporary UI signals may be used during development.

5. Enemy Definition

Name:

VEIL GUARD

Visual identity:

Broad shoulders.

Heavy silhouette.

Helmet.

Narrow red glowing opening.

Red energy accent.

Combat behavior:

Medium movement speed.

Light attack.

Heavy attack.

Block.

Occasional parry.

Retreat.

Hit reaction.

Knockback.

Defeat.

The enemy must use the same combat rules as the player.

No separate damage system.

6. Required AI States
IDLE
APPROACH
RETREAT
ATTACK_LIGHT
ATTACK_HEAVY
BLOCK
PARRY
HIT_REACT
KNOCKBACK
DEFEATED

Use a finite-state machine.

Do not implement a large behavior tree for this prototype.

7. Distance Rules
Distance	Preferred Behavior
Greater than 250 px	Approach
120–250 px	Observe and reposition
60–120 px	Attack or block
Less than 60 px	Retreat or counter

Use actual world distance.

Do not use screen-space distance.

8. AI Timing
Parameter	Value
Reaction Delay	0.25 s
Light Attack Cooldown	1.0 s
Heavy Attack Cooldown	2.5 s
Block Duration	0.6–1.2 s
Retreat Duration	0.4 s
Decision Interval	0.15 s

The AI must not make a decision every rendered frame.

Use a controlled decision interval.

9. Anti-Cheating Rules

The enemy must not:

React instantly to every input.

Block every incoming attack.

Know future player inputs.

Attack outside its actual range.

Ignore its attack recovery.

Cancel every attack automatically.

The AI uses normal combat state and hitbox rules.

10. Character Statistics

The enemy should have a configurable stat resource.

Use reasonable initial values:

Health: 1000
Stamina: 100
Movement Speed: 240
Jump Velocity: -420
Light Damage: 90
Heavy Damage: 170
Stamina Regeneration: 18/s

These are initial enemy tuning values.

Do not hardcode them across multiple scripts.

11. Game Modes

Two modes are required.

Practice

Requirements:

No timer.

Enemy can be passive or active.

Player can reset the encounter.

Health can regenerate.

Player can test all weapons.

No currency rewards.

Duel

Requirements:

One opponent.

Best of three rounds.

90-second round timer.

Health bars supplied to the UI layer.

Winner determined by remaining health if time expires.

Three rounds maximum.

Final victory/defeat screen.

12. Rewards

Currency:

Veil Shards

Result	Reward
Victory	100
Defeat	35
Practice	0
Perfect Victory Bonus	+30

Store reward calculation in one place.

Avoid duplicate currency awards during scene transitions.

13. Step-by-Step Tasks
Step 1: Inspect Fighter and Combat Contracts

Record:

Fighter identifiers.

Combat signals.

Attack command interface.

Damage event behavior.

Defeat event.

Step 2: Create AI Configuration Resource

Create a reusable resource defining:

Health.

Stamina.

Movement speed.

Reaction delay.

Attack cooldowns.

Preferred range.

Defensive probabilities.

Step 3: Implement State Machine

Create the ten required states.

Ensure every state has:

Entry behavior.

Update behavior.

Exit behavior.

Document state transitions.

Step 4: Implement Distance Evaluation

Use the distance thresholds.

Add hysteresis or controlled transition rules to avoid rapid state oscillation.

Step 5: Implement Decision Logic

At 0.15-second intervals:

Check distance.

Check stamina.

Check current state.

Check attack cooldowns.

Select a valid action.

Step 6: Implement Attacks

Use Package 3's attack interface.

Do not directly subtract player health.

Step 7: Implement Defense

Implement block and occasional parry.

Respect the 0.25-second reaction delay.

Step 8: Implement Recovery

The AI must respect attack recovery and hit reactions.

Step 9: Implement Practice Mode

Add reset and health regeneration behavior.

Step 10: Implement Duel Mode

Add:

Three-round structure.

90-second timer.

Round result.

Match result.

Health-based timeout decision.

Step 11: Implement Rewards

Calculate rewards once per match.

Persist rewards through the approved game/save interface.

Step 12: Integrate Result Flow

Notify Package 6 of:

Round completion.

Match completion.

Winner.

Reward amount.

Step 13: Test

Test AI and complete match flow.

14. Tests

Enemy approaches beyond 250 px.

Enemy observes between 120 and 250 px.

Enemy attacks within 60–120 px.

Enemy retreats when too close.

Reaction delay is at least 0.25 seconds.

Light cooldown is 1 second.

Heavy cooldown is 2.5 seconds.

AI does not attack during recovery.

AI uses normal hitboxes.

Practice mode has no timer.

Duel mode timer is 90 seconds.

Best-of-three logic works.

Timeout winner uses remaining health.

Rewards are awarded once.

Defeated enemy cannot attack.

15. Acceptance Criteria

Veil Guard behaves consistently.

All required states work.

AI respects combat rules.

Practice mode works.

Duel mode works.

Three-round maximum enforced.

Rewards are correct.

No infinite state loops.

No duplicate rewards.

16. Git Rules

Branch:

ai/package-5-ai-gameflow

Suggested commits:

feat(package-5): add veil guard state machine
feat(package-5): implement distance-based AI decisions
feat(package-5): add practice mode
feat(package-5): implement best-of-three duel flow
feat(package-5): add reward handling
test(package-5): validate AI and round transitions

</details>

