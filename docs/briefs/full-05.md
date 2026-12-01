> **Standing rule from Ahmed (overrides the briefs' line about not opening PRs):** one pull request per package branch, opened against `main`. Nothing merges without Ahmed's explicit OK. Branch names and file-ownership rules are exactly as the briefs state.

One important coordination rule: Package 1 publishes the authoritative fighter contract first. Packages 3 and 4 must build against that published contract rather than inventing their own interfaces.

Writing
VEILBREAK
Six AI Development Task Briefs
Parallel Production Handoff Document

Project: VEILBREAK
Engine: Godot 4.7.2 (target 4.7.x)
Language: GDScript
Platform: Android First
Rendering: 2D
Target Resolution: 1280 × 720 logical viewport
Target Frame Rate: 60 FPS
Development Team: 6 AI Coding Assistants + 1 Human Technical Director
Repository: https://github.com/futuretechlc-pixel/doodle-fight-v2 (public; the old game stays private in futuretechlc-pixel/doodle-fight, archived at tag v0.1.1)
Document Type: Technical Implementation Assignment
Status: Initial Prototype Production

PART I: SHARED CONTRACT AND GLOBAL RULES

This section is mandatory for all six assistants.

Every assistant must read and follow it before changing files.

1. Project Objective

Build the first complete VEILBREAK prototype, an original 2D mobile weapon-based fighting game featuring:

Two playable fighters: Kael and Ryka.

One enemy archetype: Veil Guard.

Three weapons: Vesper Blade, Twin Fangs, Iron Reaver.

One arena: Broken Sanctum.

Two modes: Practice and Duel.

Skeletal 2D animation.

Weapon-based combat.

Hitboxes and hurtboxes.

Blocking and parrying.

Stamina and three-hit combos.

Six categories of hit effects.

Touchscreen controls.

Android export.

The game uses an original silhouette-based visual identity. Do not reuse Shadow Fight assets, animations, character designs, names, lore, or sound effects.

2. Technical Standards
Setting	Required Value
Engine	Godot 4.7.2 (target 4.7.x)
Language	GDScript
Viewport Width	1280
Viewport Height	720
Orientation	Landscape
Target FPS	60
Rendering	2D
Physics	Godot 2D Physics
Main Platform	Android
External Paid Tools	Not permitted
Networking	Not required
Multiplayer	Not required

All scripts must be compatible with Godot 4.7.2 (target 4.7.x).

Do not use Godot 3 syntax.

Do not introduce paid plugins or proprietary dependencies.

3. Mandatory Documentation Rule

Every function, class and non-obvious code block must have a short explanatory comment describing what it does.

This applies to:

GDScript classes.

Public functions.

Private functions.

State transitions.

Complex calculations.

Signal handlers.

Animation callbacks.

Timers.

Collision logic.

Shader logic.

Important scene configuration.

Non-obvious resource definitions.

Examples:

class_name FighterController
extends CharacterBody2D

# Controls fighter movement and forwards player commands to the state machine.
func handle_movement(input_direction: float) -> void:
    pass

# Prevents an attack from damaging the same target more than once.
func register_hit(target: Node2D) -> bool:
    pass

Do not add meaningless comments such as:

# Set variable
health = 100

Comments must explain purpose, behavior, assumptions or non-obvious implementation decisions.

Use typed GDScript whenever practical.

Avoid excessively long functions.

Use clear variable names.

Do not leave unfinished placeholder implementations in submitted production files.

4. Common Naming Conventions
Files

Use lowercase snake_case:

fighter_controller.gd
weapon_data.gd
impact_effect.gd
Classes

Use PascalCase:

FighterController
WeaponData
ImpactEffect
Variables

Use snake_case:

var facing_direction: int
var current_stamina: float
Signals

Use snake_case:

signal attack_started(attacker, attack_id)
signal fighter_defeated(fighter)
Resource Identifiers

Use lowercase snake_case:

kael
ryka
veil_guard

vesper_blade
twin_fangs
iron_reaver
5. Shared Fighter Skeleton Contract

Package 1 owns the initial publication of this contract.

All other packages must treat it as authoritative.

5.1 Exact Bone Names

Every fighter must use these exact bone names:

root
pelvis
spine_lower
spine_upper
neck
head

shoulder_l
upper_arm_l
forearm_l
hand_l

shoulder_r
upper_arm_r
forearm_r
hand_r

thigh_l
shin_l
foot_l

thigh_r
shin_r
foot_r

The suffix _l means anatomical left.

The suffix _r means anatomical right.

No assistant may rename these bones without approval from the human owner.

5.2 Required Hierarchy
Skeleton2D
└── root
    └── pelvis
        ├── spine_lower
        │   └── spine_upper
        │       ├── neck
        │       │   └── head
        │       ├── shoulder_l
        │       │   └── upper_arm_l
        │       │       └── forearm_l
        │       │           └── hand_l
        │       └── shoulder_r
        │           └── upper_arm_r
        │               └── forearm_r
        │                   └── hand_r
        ├── thigh_l
        │   └── shin_l
        │       └── foot_l
        └── thigh_r
            └── shin_r
                └── foot_r

The exact Godot scene implementation must be published by Package 1.

5.3 Weapon Sockets

Every fighter must expose these socket identifiers:

WeaponSocket_R
WeaponSocket_L
WeaponSocket_SecondaryGrip

Their purposes:

Socket	Purpose
WeaponSocket_R	Main right-hand weapon
WeaponSocket_L	Secondary or left-hand weapon
WeaponSocket_SecondaryGrip	Supporting hand for two-handed weapons

Sockets must follow their associated hand bones.

The secondary grip must support two-handed weapon positioning.

Do not attach weapons to fixed global coordinates.

5.4 Weapon Attachment Rules

Vesper Blade

Main attachment: WeaponSocket_R.

One-handed.

Handle origin aligned to the right hand.

Twin Fangs

Right blade: WeaponSocket_R.

Left blade: WeaponSocket_L.

Independent transforms.

Iron Reaver

Main weapon attachment: WeaponSocket_R.

Supporting hand: WeaponSocket_SecondaryGrip.

Both arms participate in the animation.

5.5 Required Animation Names

All fighters must use these identifiers wherever the corresponding animation exists:

idle
walk
run
jump_start
jump_air
jump_land
crouch
crouch_idle

block_start
block_loop
parry

vesper_light_1
vesper_light_2
vesper_heavy

twin_light_1
twin_light_2
twin_heavy

reaver_light
reaver_heavy

hit_light
hit_heavy
knockback
grounded
get_up
death
victory
5.6 Required Animation Events

All animation and combat integrations must use these exact event names:

attack_started
hitbox_enable
hitbox_disable
trail_enable
trail_disable
sound_whoosh
attack_recovery
attack_finished

Package 1 must publish the event dispatch mechanism.

Package 3 consumes combat timing events.

Package 4 consumes trail and sound events.

5.7 Standard Fighter Scene Tree

The initial required structure:

FighterRoot (CharacterBody2D)
│
├── FighterController
├── FighterStateMachine
│
├── SkeletonContainer (Node2D)
│   └── Skeleton2D
│       └── root
│
├── WeaponSockets
│   ├── WeaponSocket_R
│   ├── WeaponSocket_L
│   └── WeaponSocket_SecondaryGrip
│
├── AnimationPlayer
├── AnimationTree (optional)
│
├── Combat
│   ├── Hurtbox
│   ├── LightHitbox
│   └── HeavyHitbox
│
├── GroundCheck
└── Audio

Package 1 must refine and publish the complete scene structure, including the precise node paths for sockets, animation, collision and skeleton access.

The other packages must not independently create a conflicting fighter scene.

6. Standard Character Dimensions

Reference character height:

210 pixels at the 540p gameplay scale.

Reference body proportions:

Body Part	Length
Head	28 px
Neck	9 px
Lower Spine	35 px
Upper Spine	36 px
Upper Arm	31 px
Forearm	28 px
Hand	13 px
Thigh	43 px
Shin	38 px
Foot	22 px

These are reference dimensions. Preserve visual proportions and consistent joint placement.

7. Animation Frame Specifications

Authored pose sampling rate: 12 FPS.

Godot evaluates animation at the normal game frame rate.

General Animations
Animation	Frames	FPS	Duration
Idle	24	12	2.00 s
Walk	12	12	1.00 s
Run	12	12	1.00 s
Jump	12	12	1.00 s
Crouch	6	12	0.50 s
Crouch Idle	12	12	1.00 s
Block	8	12	0.67 s
Parry	8	12	0.67 s
Hit React	8	12	0.67 s
Heavy Hit React	12	12	1.00 s
Knockback	10	12	0.83 s
Grounded	8	12	0.67 s
Get Up	12	12	1.00 s
Death	18	12	1.50 s
Victory	24	12	2.00 s
Weapon Attacks
Weapon	Animation	Frames	FPS	Duration
Vesper Blade	Light 1	9	12	0.75 s
Vesper Blade	Light 2	10	12	0.83 s
Vesper Blade	Heavy	16	12	1.33 s
Twin Fangs	Light 1	7	12	0.58 s
Twin Fangs	Light 2	7	12	0.58 s
Twin Fangs	Heavy	12	12	1.00 s
Iron Reaver	Light	11	12	0.92 s
Iron Reaver	Heavy	18	12	1.50 s
Vesper Light 1 Timing
Phase	Time
Anticipation	0.00–0.20 s
Active	0.20–0.35 s
Recovery	0.35–0.75 s

Other attack timings must be authored explicitly and documented by Package 3.

8. Standard Hit Effect Contract

Package 4 owns effect implementation.

Package 3 owns hit classification and combat event generation.

Hit Type	Hit-stop	Shake	Shake Duration	Camera Zoom	Slow Motion	Flash
Light	3 frames	2 px	0.08 s	1.00	None	0.04 s
Heavy	7 frames	6 px	0.16 s	1.015	0.90x	0.07 s
Critical	10 frames	9 px	0.22 s	1.025	0.65x	0.10 s
Block	2 frames	1 px	0.06 s	1.00	None	0.03 s
Parry	6 frames	4 px	0.13 s	1.02	0.75x	0.08 s
Kill	12 frames	12 px	0.28 s	1.04	0.40x	0.12 s

Hit-stop values are 60 FPS simulation frames.

Shake intensity is expressed in logical viewport pixels.

Required Effect Categories

Light: small slash, 4–8 sparks.

Heavy: large slash, 10–16 sparks.

Critical: large slash, 16–24 sparks.

Block: defensive ripple, 4–6 sparks.

Parry: bright defensive ring, 12–18 sparks.

Kill: large shadow burst, 20–30 sparks.

No blood or gore.

Use ink splashes, shadow particles, energy rings and sparks.

9. Shared Combat Statistics
Kael
Statistic	Value
Health	1,000
Stamina	100
Movement Speed	260
Jump Velocity	-420
Light Base Damage	100
Heavy Base Damage	180
Stamina Regeneration	18/s
Block Stability	100
Ryka
Statistic	Value
Health	900
Stamina	110
Movement Speed	290
Jump Velocity	-440
Light Base Damage	90
Heavy Base Damage	155
Stamina Regeneration	20/s
Block Stability	85
Weapon Multipliers
Weapon	Damage Multiplier
Vesper Blade	1.00
Twin Fangs	0.65 per hit
Iron Reaver	1.55
Stamina Costs
Action	Cost
Light Attack	12
Heavy Attack	25
Block Contact	8
Parry Attempt	10
Jump	0
Damage Formula
Final Damage =
Base Damage
× Weapon Multiplier
× Attack Multiplier
× Critical Multiplier
× Defense Multiplier

Heavy attack multiplier: 1.8.

Critical multiplier: 1.5.

Normal defense multiplier: 1.0.

Blocked incoming damage is reduced to 25% of normal damage.

Combo Rules

Maximum three-hit combination.

Combo continuation window: 0.35 seconds.

Input buffer: 0.15 seconds.

Combo definitions are weapon-dependent.

10. Shared Visual Direction

Palette:

Element	Hex
Main Silhouette	#090B13
Secondary Shadow	#171C2B
Background Dark	#101727
Background Blue	#25344D
Cyan Energy	#42E9FF
Amber Energy	#FFB547
Enemy Red	#FF465C
Impact White	#F4F7FF
UI Main	#E5EAF2
UI Secondary	#8491A8

Character identities:

Kael

Tall athletic silhouette.

Scarf.

Asymmetric shoulder armor.

Cyan energy accents.

Balanced swordsman.

Ryka

Compact agile silhouette.

Asymmetric armor.

Amber energy accents.

Fast aggressive fighter.

Veil Guard

Broad shoulders.

Helmet with narrow glowing opening.

Red energy accents.

Heavier silhouette.

11. Global Git Rules

Each package has its own branch.

Branch names:

ai/package-1-character-rigging
ai/package-2-graphics-arena
ai/package-3-combat-weapons
ai/package-4-effects-audio
ai/package-5-ai-gameflow
ai/package-6-ui-android

Rules:

Start from the integration base branch: `main` of https://github.com/futuretechlc-pixel/doodle-fight-v2. Package 1 lands first; packages 3 and 4 build on the contract it publishes. Nothing merges to main without the human owner's explicit OK.

Never commit directly to main.

Never force-push.

Never merge another package's branch.

Never change another package's owned files.

Do not modify shared files without approval.

Use descriptive commit messages.

Every commit must contain a coherent, testable change.

Run applicable tests before committing.

Report the exact branch and commit hashes.

Do not open or merge pull requests unless the human owner explicitly requests it.

Do not delete or rewrite another assistant's work.

Recommended commit format:

feat(package-1): add reusable fighter skeleton
feat(package-2): build broken sanctum arena
feat(package-3): implement weapon hit detection
feat(package-4): add impact effects
feat(package-5): implement veil guard AI
feat(package-6): add mobile touch controls

For fixes:

fix(package-3): prevent duplicate attack damage

For tests:

test(package-1): validate fighter bone hierarchy
12. Shared Completion Report

Every assistant must finish with:

PACKAGE:
BRANCH:
BASE BRANCH:
COMMITS:

FILES CREATED:
FILES MODIFIED:

IMPLEMENTED FEATURES:

TESTS EXECUTED:
TEST RESULTS:

KNOWN ISSUES:

DEPENDENCIES:
INTEGRATION NOTES:

GODOT VERSION:
ANDROID TESTED: YES / NO

Do not claim a test passed unless it was actually executed.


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


