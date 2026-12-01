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


PART IV: PACKAGE 3
COMBAT ENGINE AND WEAPON SYSTEMS

<details>
<summary>Assistant assignment: Combat and Weapons</summary>

1. Goal

Implement VEILBREAK's complete combat foundation.

You are responsible for:

Combat state handling.

Hitboxes.

Hurtboxes.

Damage calculation.

Stamina.

Blocking.

Parrying.

Combos.

Weapon data.

Weapon attack timing.

Your implementation must use the authoritative fighter contract published by Package 1.

Do not invent or duplicate the fighter skeleton.

2. Branch
ai/package-3-combat-weapons
3. Owned Files and Folders

You exclusively own:

scripts/combat/
scripts/weapons/
resources/weapons/
tests/combat/
docs/COMBAT_SPEC.md

You must not edit:

Fighter scenes.

AnimationPlayer implementation.

Character sprite artwork.

Effects implementation.

UI.

Enemy AI.

4. Dependencies

Required before final integration:

Package 1's docs/FIGHTER_CONTRACT.md.

Package 1's published fighter scene.

Shared animation event names.

Shared hit data structure.

Godot 4.7.2 (target 4.7.x).

You may begin with a temporary mock fighter scene, but final paths must match Package 1's contract.

5. Required Weapon Definitions
Vesper Blade
Property	Value
Damage Multiplier	1.00
Reach	105 px
Light Stamina	12
Heavy Stamina	25
Guard Damage	15
Attack Speed	1.00

Attacks:

vesper_light_1.

vesper_light_2.

vesper_heavy.

Twin Fangs
Property	Value
Damage Multiplier	0.65 per hit
Reach	Short
Light Stamina	12
Heavy Stamina	25
Attack Speed	Fast
Weapon Count	2

Attacks:

twin_light_1.

twin_light_2.

twin_heavy.

Each blade must use its own hand socket.

Iron Reaver
Property	Value
Damage Multiplier	1.55
Reach	Long
Light Stamina	12
Heavy Stamina	25
Attack Speed	Slow

Attacks:

reaver_light.

reaver_heavy.

The secondary grip must follow the supporting hand.

6. Character Statistics
Kael
Health: 1000
Stamina: 100
Movement Speed: 260
Jump Velocity: -420
Light Damage: 100
Heavy Damage: 180
Stamina Regeneration: 18/s
Block Stability: 100
Ryka
Health: 900
Stamina: 110
Movement Speed: 290
Jump Velocity: -440
Light Damage: 90
Heavy Damage: 155
Stamina Regeneration: 20/s
Block Stability: 85
7. Damage Formula

Implement:

Final Damage =
Base Damage
× Weapon Multiplier
× Attack Multiplier
× Critical Multiplier
× Defense Multiplier

Values:

Heavy Attack Multiplier = 1.8
Critical Multiplier = 1.5
Normal Defense Multiplier = 1.0
Blocked Damage Multiplier = 0.25

Example:

100 × 1.0 × 1.8 × 1.5 × 1.0 = 270

Use rounding to the nearest integer.

Prevent negative damage.

Validate attacker and defender references.

8. Stamina
Action	Cost
Light Attack	12
Heavy Attack	25
Block Contact	8
Parry Attempt	10
Jump	0

Regeneration:

Kael: 18/s.

Ryka: 20/s.

Regeneration pauses briefly after attacking.

The player must retain a reasonable defensive or recovery option at low stamina.

9. Hitbox and Hurtbox System

Use Area2D.

Required collision categories:

Layer 1: Player Body
Layer 2: Enemy Body
Layer 3: Player Hurtbox
Layer 4: Enemy Hurtbox
Layer 5: Player Hitbox
Layer 6: Enemy Hitbox

Use clearly documented collision masks.

Rules:

Hitboxes only activate during active attack frames.

One attack cannot hit the same target repeatedly unless configured.

Hitboxes must be disabled immediately after the active phase.

Friendly fire is disabled.

Damage is calculated centrally.

A target must not receive duplicate damage from overlapping areas during one attack.

Weapon-based attacks should use the appropriate attack geometry.

10. Attack Timing

Authored animation sampling rate: 12 FPS.

Use the following animation durations:

Attack	Frames	Duration
Vesper Light 1	9	0.75 s
Vesper Light 2	10	0.83 s
Vesper Heavy	16	1.33 s
Twin Light 1	7	0.58 s
Twin Light 2	7	0.58 s
Twin Heavy	12	1.00 s
Reaver Light	11	0.92 s
Reaver Heavy	18	1.50 s

Vesper Light 1:

Anticipation: 0.20 s
Active: 0.15 s
Recovery: 0.40 s

For every other attack, create a documented startup/active/recovery schedule that:

Fits the animation duration.

Provides readable anticipation.

Allows sufficient recovery.

Uses an active hitbox only during the defined active phase.

Do not arbitrarily enable a hitbox for an entire animation.

11. Blocking

Blocked damage:

Incoming Damage × 0.25

Blocking costs 8 stamina on contact.

Blocking should:

Prevent normal full damage.

Trigger a block event.

Reduce incoming damage.

Apply guard pressure.

Allow guard-break logic if the configured stability is depleted.

12. Parrying

Parry window:

0.12 seconds

Successful parry:

Negates incoming damage.

Restores 15 stamina.

Staggers the attacker.

Opens a 0.5-second counterattack opportunity.

Emits a parry event.

Failed parry:

Follows normal defensive resolution.

Does not grant free counterattack time.

13. Combo System

Maximum combo length:

3 hits

Combo window:

0.35 seconds

Input buffer:

0.15 seconds

Twin Fangs should support the fastest combinations.

Iron Reaver should have longer recovery.

14. Standard Hit Data

Use a reusable structure compatible with the shared contract:

class_name HitData
extends RefCounted

var attacker: Node2D
var defender: Node2D

var attack_id: StringName
var weapon_id: StringName

var base_damage: float
var damage_multiplier: float

var hit_type: StringName
var is_critical: bool

var hit_position: Vector2
var hit_direction: Vector2

Package 4 will consume the resolved hit event.

Do not implement particle effects or camera shake here.

15. Required Signals

Use:

signal attack_started(attacker, attack_id)
signal attack_connected(attacker, defender, hit_data)
signal fighter_damaged(fighter, damage)
signal fighter_blocked(fighter)
signal fighter_parried(fighter)
signal fighter_defeated(fighter)

Keep signal payloads consistent.

16. Step-by-Step Tasks
Step 1: Read Fighter Contract

Inspect Package 1's final contract.

Record:

Exact scene paths.

AnimationPlayer path.

Hitbox paths.

Socket paths.

Animation event delivery method.

Do not guess node paths.

Step 2: Create WeaponData

Create a reusable Resource class.

Properties must include:

weapon_id.

display_name.

damage_multiplier.

attack_speed.

reach.

stamina_cost_light.

stamina_cost_heavy.

recovery_multiplier.

guard_damage.

weapon_mass.

trail_color.

hit_effect_type.

Step 3: Create Weapon Resources

Create:

resources/weapons/vesper_blade.tres
resources/weapons/twin_fangs.tres
resources/weapons/iron_reaver.tres
Step 4: Implement Fighter Combat States

Support:

Idle.

Movement.

Attack.

Block.

Parry.

Hit reaction.

Knockback.

Defeated.

Step 5: Implement Hitboxes

Use the fighter contract's exact node paths.

Implement duplicate-hit prevention.

Step 6: Implement Damage Calculation

Add unit tests for the damage formula.

Step 7: Implement Stamina

Support regeneration, attack costs and defensive costs.

Step 8: Implement Combos

Implement the three-hit combo window and input buffer.

Step 9: Implement Block and Parry

Verify the 0.12-second parry window.

Step 10: Integrate Animation Events

Consume:

attack_started
hitbox_enable
hitbox_disable
attack_recovery
attack_finished

Do not modify Package 1's event dispatcher.

Step 11: Emit Effects Events

On hit, emit the resolved HitData event.

Package 4 owns the visual response.

Step 12: Test and Commit

Run all combat tests.

17. Tests

Required:

Correct damage formula.

Correct weapon multipliers.

Correct heavy multiplier.

Correct critical multiplier.

Blocked damage equals 25% of normal damage.

Light attack consumes 12 stamina.

Heavy attack consumes 25 stamina.

Parry costs 10 stamina.

Successful parry restores 15 stamina.

Combo window lasts 0.35 seconds.

Input buffer lasts 0.15 seconds.

Duplicate hit prevention works.

Hitbox disables after active phase.

All three weapons work.

Attack cannot bypass recovery.

18. Acceptance Criteria

Three complete weapon definitions.

Functional light and heavy attacks.

Correct damage calculation.

Functional hitboxes and hurtboxes.

Functional stamina.

Working block and parry.

Three-hit combo support.

No duplicate damage.

Package 1 contract followed exactly.

Package 4 receives consistent hit events.

19. Git Rules

Branch:

ai/package-3-combat-weapons

Suggested commits:

feat(package-3): add weapon data resources
feat(package-3): implement attack and hitbox system
feat(package-3): implement stamina and damage calculation
feat(package-3): add block parry and combo mechanics
test(package-3): validate combat calculations

</details>


