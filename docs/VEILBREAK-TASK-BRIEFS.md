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


PART II: PACKAGE 1
CHARACTER RIGGING AND ANIMATION

<details>
<summary>Assistant assignment: Character Rigging and Animation</summary>

1. Goal

Build the reusable character foundation for VEILBREAK.

You are responsible for creating the authoritative skeletal rig, fighter scene hierarchy, weapon attachment sockets and AnimationPlayer structure.

You must publish the final fighter-scene contract before any other package implements dependent systems.

This is the first package to deliver.

Packages 3 and 4 cannot finalize their integrations until your contract is published.

2. Branch
ai/package-1-character-rigging
3. Owned Files and Folders

You exclusively own:

scenes/fighters/
scripts/fighter/
assets/characters/
docs/ANIMATION_GUIDE.md
docs/FIGHTER_CONTRACT.md
tests/animation/

You may create additional files inside these folders.

You must not modify files outside your ownership.

4. Dependencies

You depend on:

Godot 4.7.2 (target 4.7.x).

The shared project configuration.

The shared naming and bone contract.

The human owner's approval of any common interface changes.

Packages 3 and 4 depend on your published fighter contract.

5. Mandatory Skeleton Specification

Create these exact bones:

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

No spelling changes.

No alternate naming.

All fighters must use the same identifiers.

Required Sockets
WeaponSocket_R
WeaponSocket_L
WeaponSocket_SecondaryGrip

All sockets must follow their intended bones.

The secondary grip must work with a two-handed weapon.

Required Fighter Scene

Create a reusable base fighter scene with:

CharacterBody2D root.

Skeleton2D.

Bone2D hierarchy.

Weapon socket system.

AnimationPlayer.

Combat placeholder nodes.

Hurtbox placeholder.

Light and heavy hitbox placeholders.

GroundCheck.

Audio node.

Combat logic should not be implemented by this package.

6. Required Characters
Kael

Height reference: 210 px at 540p gameplay scale.

Tall athletic build.

Cyan accent color.

Scarf.

One-handed fighting stance.

Compatible with all three weapons.

Ryka

Height reference: approximately 195–210 px.

Compact athletic build.

Amber accent color.

Asymmetric armor.

Compatible with all three weapons.

Veil Guard

Heavier silhouette.

Broad shoulders.

Red accent color.

Compatible with the common animation interface.

7. Sprite Art Specifications

Use separated body components.

Recommended character folder:

assets/characters/kael/
assets/characters/ryka/
assets/characters/veil_guard/

Each character should have:

head.png
neck.png
torso_lower.png
torso_upper.png
shoulder_l.png
upper_arm_l.png
forearm_l.png
hand_l.png
shoulder_r.png
upper_arm_r.png
forearm_r.png
hand_r.png
thigh_l.png
shin_l.png
foot_l.png
thigh_r.png
shin_r.png
foot_r.png

Decorative elements may be separate.

Recommended maximum working canvas sizes:

Part	Size
Head	128 × 128
Torso	256 × 256
Arms and Legs	128 × 256
Hands and Feet	128 × 128
Decorative Elements	256 × 128

Use transparent backgrounds.

Preserve consistent joint placement and sufficient overlap.

Do not bake lighting effects into the base silhouette artwork.

8. Draw Order

Implement controlled rendering order.

Element	Z Index
Rear Weapon	-8
Rear Foot	-7
Rear Shin	-6
Rear Thigh	-5
Rear Arm	-4
Rear Shoulder	-3
Torso	0
Neck	1
Head	2
Front Shoulder	3
Front Arm	4
Front Leg	5
Front Weapon	7
Energy Effects	10

Implement a way to change weapon rendering order during specific attacks.

Do not rely solely on scene-tree order.

9. Required Animations

All animations use 12 FPS authored pose sampling.

General
Animation	Frames	Duration
idle	24	2.00 s
walk	12	1.00 s
run	12	1.00 s
jump_start/jump_air/jump_land	12 total reference frames	1.00 s
crouch	6	0.50 s
crouch_idle	12	1.00 s
block_start/block_loop	8 reference frames	0.67 s
parry	8	0.67 s
hit_light	8	0.67 s
hit_heavy	12	1.00 s
knockback	10	0.83 s
grounded	8	0.67 s
get_up	12	1.00 s
death	18	1.50 s
victory	24	2.00 s

The jump sequence may use separate clips. Document exact clip frame allocations.

Weapon Attacks
Weapon	Animation	Frames	Duration
Vesper	Light 1	9	0.75 s
Vesper	Light 2	10	0.83 s
Vesper	Heavy	16	1.33 s
Twin	Light 1	7	0.58 s
Twin	Light 2	7	0.58 s
Twin	Heavy	12	1.00 s
Reaver	Light	11	0.92 s
Reaver	Heavy	18	1.50 s

All animations must have:

Anticipation.

Active movement.

Recovery.

For Vesper Light 1:

Anticipation: 0.00–0.20 s
Active:       0.20–0.35 s
Recovery:     0.35–0.75 s

Package 3 will define final attack timing markers for the remaining attacks.

10. Animation Event Contract

Publish the exact event names:

attack_started
hitbox_enable
hitbox_disable
trail_enable
trail_disable
sound_whoosh
attack_recovery
attack_finished

Document how these events are emitted.

Package 3 consumes hitbox events.

Package 4 consumes trail and sound events.

Do not put damage calculations inside animation tracks.

11. Step-by-Step Tasks
Step 1: Inspect the Project

Confirm the Godot version.

Inspect existing project structure.

Check for existing fighter assets.

Do not delete existing user work.

Identify shared configuration files.

Step 2: Publish Fighter Contract

Create:

docs/FIGHTER_CONTRACT.md

This must contain:

Exact scene tree.

Bone names.

Bone hierarchy.

Socket names.

Socket attachment paths.

Animation names.

Event names.

Node paths.

Facing direction behavior.

Weapon attachment behavior.

AnimationPlayer access conventions.

Commit this contract first.

Step 3: Build Base Skeleton

Create Skeleton2D.

Create all Bone2D nodes.

Set joint pivots.

Add Sprite2D nodes.

Configure draw order.

Validate skeleton hierarchy.

Step 4: Create Weapon Sockets

Attach right socket to right hand.

Attach left socket to left hand.

Attach secondary grip to supporting hand.

Verify transforms during rotation.

Step 5: Build Character Scenes

Create:

kael.tscn.

ryka.tscn.

veil_guard.tscn.

Use the common base scene where possible.

Step 6: Build Animations

Create all required clips.

Prioritize:

Idle.

Walk.

Jump.

Light attacks.

Heavy attacks.

Block.

Parry.

Hit reactions.

Knockback.

Death.

Victory.

Step 7: Build Animation Test Scene

Create a test scene that can:

Select a fighter.

Select an animation.

Play animation.

Pause animation.

Display bone names.

Display socket positions.

Show weapon attachment.

Step 8: Test Mirroring

Verify:

Facing left.

Facing right.

Weapon transforms.

Bone orientation.

Collision placeholders.

Do not mirror the FighterRoot physics body using negative scale.

Keep physics independent of visual mirroring.

Step 9: Publish Final Contract

Update the contract with actual implementation details.

Notify Packages 3 and 4 that the interface is ready.

Step 10: Commit and Report

Run animation tests and commit the finished package.

12. Tests

Required automated or repeatable tests:

Every required bone exists.

No duplicate bone names.

All three weapon sockets exist.

Weapon sockets follow their intended bones.

Every required animation exists.

Animation duration matches the specification.

No missing sprite resources.

Facing direction works in both directions.

Weapon attachment works during idle.

Weapon attachment works during heavy attack.

Scene loads without errors.

13. Acceptance Criteria

The package is accepted when:

Three fighter scenes exist.

All fighters use the same bone identifiers.

All required sockets work.

All required animations exist.

The AnimationPlayer event system is documented.

Weapon attachments remain stable.

There are no visible limb gaps.

No scene or script errors occur.

docs/FIGHTER_CONTRACT.md is complete.

14. Final Commit Rules

Branch:

ai/package-1-character-rigging

Initial commit:

feat(package-1): publish fighter skeleton contract

Additional commits:

feat(package-1): implement reusable skeletal rig
feat(package-1): add character weapon sockets
feat(package-1): implement fighter animation library
test(package-1): validate fighter hierarchy and animations

</details>


PART III: PACKAGE 2
GRAPHICS, ART DIRECTION AND ARENA

<details>
<summary>Assistant assignment: Graphics and Arena</summary>

1. Goal

Create VEILBREAK's visual identity and the complete Broken Sanctum arena.

Your responsibility is the visual environment, backgrounds, parallax, arena architecture, shaders and supporting graphical assets.

The game must use high-quality silhouette graphics with atmospheric lighting.

2. Branch
ai/package-2-graphics-arena
3. Owned Files and Folders

You exclusively own:

scenes/arenas/
assets/backgrounds/
assets/arena/
shaders/
docs/ART_GUIDE.md
tests/performance/graphics/

Do not modify fighter skeleton files.

Do not modify combat logic.

4. Dependencies

You depend on:

Godot 4.7.2 (target 4.7.x).

Common viewport configuration.

Shared palette.

Fighter reference dimensions.

Character silhouettes from Package 1 when available.

You may use temporary silhouettes while Package 1 is in progress.

Do not edit Package 1's assets or scenes.

5. Visual Direction

The arena is:

BROKEN SANCTUM

A ruined ceremonial structure suspended above a dark abyss.

Required features:

Broken stone pillars.

Distant towers.

Floating fragments.

Faint energy streams.

Distant lightning.

Wind-driven dust.

Glowing floor cracks.

Visual priority:

Fighters remain readable.

Weapons remain readable.

Background supports atmosphere.

Lighting does not obscure combat.

6. Palette
Element	Color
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

Use the palette consistently.

Do not introduce unrelated bright colors without approval.

7. Resolution

Logical viewport:

1280 × 720

Use:

canvas_items
expand

as the intended stretch configuration.

Test composition on:

16:9.

19.5:9.

20:9.

Keep the fighting area visually centered.

Do not assume every Android device has the same aspect ratio.

8. Parallax Requirements

Create at least five background layers, preferably six.

Layer	Content	Scroll Speed
0	Distant Sky	0.05
1	Mountains and Distant Structures	0.15
2	Large Ruined Architecture	0.30
3	Midground Pillars	0.55
4	Foreground Decorations	0.85
5	Combat Floor	1.00

Use Parallax2D or an equivalent Godot 4 implementation.

The arena must look good when:

Camera is centered.

Camera moves left.

Camera moves right.

Camera zooms in.

Camera zooms out.

9. Lighting

Use:

CanvasModulate.

PointLight2D.

LightOccluder2D selectively.

Character rim-light shaders.

Animated background gradients.

Maximum active dynamic lights target: 4.

Do not create an expensive lighting system requiring dozens of dynamic lights.

10. Required Shaders

Create:

shaders/silhouette.gdshader
shaders/rim_light.gdshader
shaders/damage_flash.gdshader
shaders/energy_distortion.gdshader

Required shader parameters:

silhouette_color
rim_color
rim_strength
rim_width
shadow_opacity
damage_flash
flash_color
flash_strength
energy_intensity

The damage flash shader must support a short white impact flash.

The rim-light shader must preserve transparent sprite edges.

11. Step-by-Step Tasks
Step 1: Establish Art Guide

Create:

docs/ART_GUIDE.md

Document:

Palette.

Character contrast requirements.

Texture filtering.

Sprite resolution guidelines.

Shader conventions.

Background composition.

Android performance restrictions.

Step 2: Create Background Assets

Build:

Sky.

Distant mountains.

Distant towers.

Ruined architecture.

Midground pillars.

Foreground fragments.

Use original artwork.

Step 3: Build Arena Floor

Create:

Combat platform.

Cracks.

Edge details.

Background abyss.

Decorative energy features.

The floor must provide a clear ground plane for fighter movement.

Step 4: Implement Parallax

Configure six layers.

Verify scroll factors.

Ensure foreground objects do not obscure combat.

Step 5: Implement Shaders

Create and test the four shaders.

Document shader uniforms.

Step 6: Lighting and Atmosphere

Add controlled lights.

Add subtle atmospheric particles if necessary.

Avoid excessive effects.

Step 7: Android Optimization

Measure:

Draw calls.

Texture memory.

Shader performance.

Light count.

Frame time.

Step 8: Deliver Arena Scene

Create:

scenes/arenas/broken_sanctum.tscn

The scene must be reusable and expose a clear entry point for the game root.

12. Performance Targets
Metric	Target
FPS	60
Active Dynamic Lights	4 maximum
Texture Memory	Within overall 120 MB budget
Arena Draw Calls	Minimize and document
Background Layers	5 minimum, 6 preferred
Loading Time	Under 3 seconds on target device

Overall prototype budgets:

Texture memory: under 120 MB.

Total APK: preferably under 150 MB.

Typical combat RAM: under 350 MB.

13. Tests

Arena loads without errors.

All textures exist.

No missing shader references.

Parallax works.

Camera zoom does not expose empty regions.

Fighters remain readable against all backgrounds.

Rim lighting is visible but not excessive.

No severe performance drop from lighting.

Arena works at different aspect ratios.

14. Acceptance Criteria

One complete Broken Sanctum scene.

Six parallax layers.

Four working shaders.

Consistent palette.

Clear fighter visibility.

No excessive visual clutter.

Stable Android performance.

15. Git Rules

Branch:

ai/package-2-graphics-arena

Suggested commits:

feat(package-2): add broken sanctum background
feat(package-2): implement parallax environment
feat(package-2): add silhouette and rim lighting shaders
feat(package-2): optimize arena rendering
test(package-2): validate arena performance

</details>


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


PART V: PACKAGE 4
VISUAL EFFECTS AND AUDIO

<details>
<summary>Assistant assignment: Visual Effects and Audio</summary>

1. Goal

Build VEILBREAK's complete hit feedback system.

Every successful attack must produce a readable visual and audio response.

You are responsible for:

Hit-stop.

Camera shake.

Camera zoom.

Slow motion.

Slash trails.

Impact particles.

Shadow splashes.

Energy rings.

Damage flashes.

Combat sound integration.

You must consume Package 1's animation event contract and Package 3's resolved hit data.

Do not invent your own combat events or fighter sockets.

2. Branch
ai/package-4-effects-audio
3. Owned Files and Folders

You exclusively own:

scenes/effects/
scripts/effects/
assets/effects/
assets/audio/
docs/EFFECTS_GUIDE.md
tests/effects/

You must not modify:

Fighter scenes.

Weapon resources.

Combat damage logic.

Arena scene.

UI.

Shared project settings.

4. Dependencies

Required:

Package 1's published fighter contract.

Package 1's animation event names.

Package 2's shader conventions where applicable.

Package 3's HitData structure.

Package 3's hit classification events.

Temporary mock events may be used during development.

Final integration must use the actual published interfaces.

5. Hit Categories

Implement six distinct hit categories:

light
heavy
critical
block
parry
kill

Each category must use its own effect configuration.

6. Exact Hit Feedback Values
Property	Light	Heavy	Critical	Block	Parry	Kill
Hit-stop Frames	3	7	10	2	6	12
Shake Intensity	2 px	6 px	9 px	1 px	4 px	12 px
Shake Duration	0.08 s	0.16 s	0.22 s	0.06 s	0.13 s	0.28 s
Camera Zoom	1.00	1.015	1.025	1.00	1.02	1.04
Slow Motion	None	0.90x	0.65x	None	0.75x	0.40x
Impact Flash	0.04 s	0.07 s	0.10 s	0.03 s	0.08 s	0.12 s
Sparks	4–8	10–16	16–24	4–6	12–18	20–30

All hit-stop values are measured in 60 FPS simulation frames.

7. Visual Effects
Light

Small slash trail.

4–8 sparks.

Brief white flash.

Small shadow particles.

Minimal camera shake.

Heavy

Thick slash trail.

10–16 sparks.

Large impact burst.

Shadow fragments.

Short slow motion.

Critical

Large slash.

16–24 sparks.

Bright central flash.

Expanding energy ring.

Target color inversion or flash.

Stronger slow motion.

Block

Small defensive ripple.

4–6 metallic sparks.

Short weapon contact flash.

Minimal shake.

Parry

Bright circular energy ring.

12–18 radial sparks.

Unique audio.

Brief freeze-frame.

Strong defensive feedback.

Kill

Large shadow burst.

20–30 sparks.

Expanding energy ring.

Strong impact flash.

Cinematic slow motion.

Victory transition support.

8. Blood-Free Visual Language

All combat effects must be blood-free.

Use:

Black ink splashes.

Shadow fragments.

Energy rings.

Colored sparks.

Smoke.

Shattered energy particles.

Distorted silhouette fragments.

Do not create blood or gore assets.

9. Required Effect Assets
assets/effects/
├── impact_light/
├── impact_heavy/
├── impact_critical/
├── impact_block/
├── impact_parry/
├── impact_kill/
├── slash_cyan/
├── slash_amber/
├── slash_red/
├── shadow_splash/
├── energy_ring/
├── weapon_sparks/
├── dust_ground/
└── defeat_burst/

Use reusable scenes and resources.

Do not duplicate the same particle configuration for every individual attack.

10. Required Audio Identifiers
sfx_weapon_light
sfx_weapon_heavy
sfx_impact_light
sfx_impact_heavy
sfx_impact_critical
sfx_weapon_block
sfx_parry
sfx_defeat
sfx_swing_sword
sfx_swing_heavy
sfx_swing_dual

Use original or properly licensed free sound assets.

Document every external asset's license.

11. Hit-stop Implementation

Create a centralized manager.

Required behavior:

Requests use 60 FPS frame values.

Gameplay simulation pauses briefly.

Effects restore the previous simulation speed.

Overlapping requests are handled safely.

Scene changes do not leave time scale altered.

Application pause does not corrupt time scale.

Use a real-time timer or equivalent mechanism for restoring time scale.

Do not let several independent effects managers write conflicting values to Engine.time_scale.

The implementation must account for overlapping hit-stop requests.

12. Camera Effects

Use Camera2D.

Default zoom:

1.0

Maximum zoom out:

0.92

Maximum zoom in:

1.04

Maximum shake:

12 px

Camera shake must use a damped decay curve.

Store the original offset and restore it after every effect.

Camera effects must not accumulate offsets permanently.

Use one coordinated camera effect controller.

13. Slash Trails

Use:

Line2D for basic implementation.

Polygon2D for wide trails.

Shader-based fading where appropriate.

Trails must follow the weapon tip.

Required configurable values:

Start position.

End position.

Width.

Color.

Duration.

Fade curve.

Weapon identity.

Consume:

trail_enable
trail_disable

from the animation event contract.

14. Particle Configuration

Starting values:

Parameter	Light	Heavy
Amount	8	20
Lifetime	0.25 s	0.45 s
Initial Velocity	90	180
Scale	0.5	1.0
Gravity	80	120
Spread	100°	150°

These values are tuning baselines.

Critical, block, parry and kill should have dedicated effect configurations.

Pool frequently used effects where possible.

15. Step-by-Step Tasks
Step 1: Read Shared Contracts

Read:

Fighter contract.

Animation event names.

HitData structure.

Combat event definitions.

Record exact node and signal paths.

Step 2: Create Effects Guide

Create:

docs/EFFECTS_GUIDE.md

Document:

Effect identifiers.

Timing.

Particle settings.

Camera behavior.

Audio mapping.

Shader dependencies.

Performance limits.

Step 3: Build Effects Manager

Create a central effects entry point.

It should receive a hit event and select the correct effect configuration.

Step 4: Implement Hit-stop

Implement all six hit-stop values.

Test overlapping requests.

Step 5: Implement Camera Effects

Add:

Shake.

Zoom.

Smooth restoration.

Effect priority handling.

Step 6: Build Slash Trails

Connect weapon position sampling to Line2D or custom trail geometry.

Step 7: Build Impact Effects

Create the six categories.

Step 8: Implement Damage Flash

Expose shader parameters:

damage_flash
flash_color
flash_strength

Tween flash strength from 1 to 0 over the category's flash duration.

Step 9: Implement Slow Motion

Use a centralized time-scale controller.

Required values:

Heavy: 0.90x
Critical: 0.65x
Parry: 0.75x
Kill: 0.40x

No slow motion for light or block.

Step 10: Integrate Audio

Implement all required sound identifiers.

Add small randomized pitch variation.

Avoid repetitive identical playback.

Step 11: Integrate Combat Events

Connect Package 3's resolved hit events.

Map hit types to effect configurations.

Step 12: Optimize and Test

Measure particle count and frame rate.

16. Performance Requirements

Maximum active particles target:

120

Avoid unnecessary dynamic lights.

Pool repeated effects.

Do not allocate large numbers of nodes every frame.

Effects must not cause severe frame-time spikes.

17. Tests

Light effect values correct.

Heavy effect values correct.

Critical effect values correct.

Block effect values correct.

Parry effect values correct.

Kill effect values correct.

Hit-stop restores time scale.

Overlapping hit-stop does not corrupt time scale.

Camera shake restores original offset.

Camera zoom restores default.

Weapon trail follows weapon tip.

Audio identifiers resolve.

Particle count remains within budget.

Scene changes do not leave effects active.

18. Acceptance Criteria

Six distinct impact categories.

Correct timing and shake values.

Correct camera zoom.

Correct slow-motion settings.

Working trails.

Working impact particles.

Working blood-free impact visuals.

Audio integration complete.

Effects respond to Package 3 events.

No permanent time-scale or camera changes.

19. Git Rules

Branch:

ai/package-4-effects-audio

Suggested commits:

feat(package-4): add centralized effects manager
feat(package-4): implement hit stop and camera shake
feat(package-4): add weapon slash trails
feat(package-4): implement six impact categories
feat(package-4): integrate combat audio
test(package-4): validate effects timing and restoration

</details>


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


PART VII: PACKAGE 6
MOBILE INPUT, UI AND ANDROID INTEGRATION

<details>
<summary>Assistant assignment: UI and Android</summary>

1. Goal

Create the complete mobile user interface and Android input layer.

You are responsible for:

Virtual joystick.

Touch buttons.

Combat HUD.

Main menu.

Pause menu.

Result screen.

Settings.

Android project configuration.

Input integration.

The final game must be fully playable without a keyboard.

2. Branch
ai/package-6-ui-android
3. Owned Files and Folders

You exclusively own:

scenes/ui/
scripts/input/
scripts/ui/
assets/ui/
docs/UI_GUIDE.md
docs/ANDROID_BUILD.md
tests/input/
tests/ui/

Android configuration files may only be modified when specifically authorized by the human owner.

Do not independently modify project.godot without approval.

Do not modify:

Fighter skeleton.

Combat scripts.

Effects scripts.

Arena scene.

AI scripts.

4. Dependencies

Required:

Shared input action names.

Fighter movement interface.

Combat attack interface.

Game mode flow contract.

Package 5 result and reward signals.

5. Resolution and Orientation

Logical resolution:

1280 × 720

Orientation:

Landscape

Intended stretch configuration:

Mode: canvas_items
Aspect: expand

Validate:

16:9.

19.5:9.

20:9.

6. Input Actions

Use these exact identifiers:

move_left
move_right
jump
crouch
attack_light
attack_heavy
block

Keyboard and touchscreen must map to the same actions.

Do not create a separate combat command system for touchscreen input.

7. Touch Layout

Left side:

Virtual joystick.

Right side:

Light.

Heavy.

Block.

Jump.

Recommended minimum touch target:

64 × 64 dp

The buttons must support simultaneous touch.

Example layout:

┌────────────────────────────────────────────┐
│                                            │
│                                            │
│                                            │
│                                            │
│                                            │
│                                            │
│  JOYSTICK                  [BLOCK]         │
│                            [HEAVY]         │
│                       [LIGHT]     [JUMP]   │
└────────────────────────────────────────────┘

The visual layout may be refined for usability.

8. Required UI Screens
Main Menu

Must contain:

VEILBREAK logo/title.

Play.

Practice.

Fighter selection.

Weapon selection.

Settings.

Exit where supported.

Fighter Selection

Two selectable fighters:

Kael.

Ryka.

Display:

Fighter name.

Basic statistics.

Character preview.

Weapon Selection

Three selectable weapons:

Vesper Blade.

Twin Fangs.

Iron Reaver.

Display:

Name.

Damage.

Speed.

Range.

Description.

Combat HUD

Must display:

Player health.

Enemy health.

Round timer.

Character names.

Current round.

Stamina.

Touch controls.

Pause Menu

Must contain:

Resume.

Restart.

Settings.

Return to menu.

Result Screen

Must display:

Victory or defeat.

Rewards.

Rematch.

Return to menu.

Settings

Must support:

Master volume.

Music volume.

SFX volume.

Control layout adjustment if feasible.

Vibration toggle.

Save settings locally.

9. Visual UI Direction

Palette:

Element	Color
Main UI	#E5EAF2
Secondary UI	#8491A8
Cyan Accent	#42E9FF
Amber Accent	#FFB547
Enemy Red	#FF465C
Dark Background	#101727

Style:

Dark metal.

Angular panels.

Thin borders.

Limited glow.

Large readable touch buttons.

Avoid excessive UI animation during combat.

10. Health Bar Behavior

Health bars must:

Animate damage.

Display current health.

Use a delayed trailing damage bar.

Remain readable during effects.

Delayed bar timing:

0.25 seconds
11. Step-by-Step Tasks
Step 1: Establish UI Guide

Create:

docs/UI_GUIDE.md

Document:

Screen layouts.

Colors.

Anchors.

Scaling.

Input behavior.

Touch targets.

Step 2: Implement Unified Input Mapping

Connect touchscreen controls to the same actions used by keyboard input.

Step 3: Build Virtual Joystick

Requirements:

Configurable dead zone.

Smooth directional output.

Correct touch release.

Multi-touch support.

No stuck input after interruption.

Step 4: Build Attack Buttons

Implement:

Light.

Heavy.

Block.

Jump.

Ensure simultaneous touches work.

Step 5: Build Combat HUD

Connect health, stamina, timer and round signals.

Step 6: Build Menus

Implement all required screens.

Step 7: Integrate Fighter and Weapon Selection

Use existing fighter and weapon identifiers.

Do not create duplicate character definitions.

Step 8: Integrate Game Flow

Consume Package 5's mode and result signals.

Step 9: Implement Settings

Store settings locally.

Step 10: Android Configuration

Document the required:

Android SDK.

OpenJDK.

Export template.

Package identifier.

Landscape orientation.

Permissions.

Do not add unnecessary permissions.

Step 11: Build and Test

Perform an Android export when the required environment is available.

If export cannot be performed, document the exact missing prerequisite.

12. Performance and Usability Targets
Metric	Target
FPS	60
Input Latency	Under 50 ms
Minimum Button Target	64 × 64 dp
Orientation	Landscape
Main Resolution	1280 × 720
Touch Inputs	Simultaneous
Loading Screen	Optional
13. Tests

Joystick moves left.

Joystick moves right.

Joystick dead zone works.

Touch release resets movement.

Light attack works.

Heavy attack works.

Block works.

Jump works.

Two simultaneous touches work.

No stuck buttons after focus loss.

UI works at 16:9.

UI works at 19.5:9.

UI works at 20:9.

Health bars update.

Stamina updates.

Timer updates.

Result screen receives correct reward.

Settings persist after restart.

14. Acceptance Criteria

Fully functional virtual joystick.

Four combat buttons.

Multi-touch support.

Complete combat HUD.

Main menu.

Fighter selection.

Weapon selection.

Pause menu.

Result screen.

Settings.

Correct landscape behavior.

Android export documentation.

No critical UI or input bugs.

15. Git Rules

Branch:

ai/package-6-ui-android

Suggested commits:

feat(package-6): add mobile virtual joystick
feat(package-6): implement combat touch controls
feat(package-6): build combat HUD
feat(package-6): add menu and selection screens
feat(package-6): configure android export documentation
test(package-6): validate touch input and UI scaling

</details>


PART VIII: INTEGRATION AND DELIVERY MANAGEMENT
1. Required Development Sequence

Although development is parallel, certain dependencies must be respected.

Order	Package	Required Action
1	Package 1	Publish fighter contract
2	Package 2	Establish visual foundation
3	Package 3	Build against fighter contract
4	Package 4	Build against fighter and combat contracts
5	Package 5	Integrate AI with combat
6	Package 6	Integrate UI with gameplay and game flow

Packages 2 and 6 can begin independently using mock scenes and data.

Packages 3 and 4 must not finalize their integrations until Package 1 has published the actual contract.

Package 4 must also use Package 3's finalized hit-event structure.

2. Integration Gates
Gate A: Fighter Contract Published

Required:

Fighter scene.

Bone names.

Socket names.

Animation names.

Event names.

Exact node paths.

Human owner approves this contract.

Gate B: Combat Functional

Required:

Movement integration.

Attack execution.

Hitboxes.

Damage.

Stamina.

Block.

Parry.

Gate C: Visual Combat Functional

Required:

Hit-stop.

Shake.

Trails.

Particles.

Damage flash.

Sound.

Gate D: Complete Duel

Required:

AI opponent.

Practice mode.

Duel mode.

Round timer.

Results.

Gate E: Android Playable

Required:

Touch controls.

UI.

Android build.

Device testing.

3. Shared File Change Approval

The following files are controlled by the human owner:

project.godot
scripts/core/game_manager.gd
scripts/core/event_bus.gd
scenes/main/game_root.tscn
scenes/fighters/fighter_base.tscn

Package 1 may create the initial fighter base scene, but subsequent changes to its shared structure must be coordinated.

No other package may edit these files without explicit approval.

If an interface change is necessary:

Explain the problem.

Identify affected packages.

Propose the smallest change.

Wait for owner approval.

Document the change.

Update tests.

4. Integration Test Checklist

Before the final merge, verify:

Test	Required
All fighter scenes load	Yes
All bones exist	Yes
All weapon sockets exist	Yes
All weapon scenes load	Yes
All animations load	Yes
All attacks work	Yes
Hitboxes work	Yes
Damage calculation correct	Yes
Stamina works	Yes
Block works	Yes
Parry works	Yes
Hit-stop works	Yes
Camera shake restores	Yes
Slow motion restores	Yes
All impact effects work	Yes
Veil Guard AI works	Yes
Practice mode works	Yes
Duel mode works	Yes
Touch controls work	Yes
Save system works	Yes
Android export works	Yes
5. Final Prototype Performance Budget
Metric	Target
FPS	60
Frame Time	Under 16.67 ms
Active Fighters	2
Active Particles	Maximum target 120
Dynamic Lights	Maximum target 4
Texture Memory	Under 120 MB
APK Size	Preferably under 150 MB
Combat RAM	Under 350 MB
Input Latency	Under 50 ms
Arena Loading	Under 3 seconds

Test actual Android hardware.

Do not report performance based exclusively on desktop testing.

6. Final Repository Structure

The final project should resemble:

VEILBREAK/
│
├── project.godot
│
├── scenes/
│   ├── main/
│   ├── fighters/
│   ├── weapons/
│   ├── arenas/
│   ├── effects/
│   ├── ui/
│   ├── game_modes/
│   └── results/
│
├── scripts/
│   ├── core/
│   ├── fighter/
│   ├── combat/
│   ├── weapons/
│   ├── ai/
│   ├── effects/
│   ├── input/
│   └── ui/
│
├── assets/
│   ├── characters/
│   ├── weapons/
│   ├── backgrounds/
│   ├── arena/
│   ├── effects/
│   ├── audio/
│   ├── ui/
│   └── fonts/
│
├── resources/
│   ├── fighters/
│   ├── weapons/
│   ├── effects/
│   └── ai/
│
├── shaders/
│
├── tests/
│   ├── animation/
│   ├── combat/
│   ├── effects/
│   ├── ai/
│   ├── input/
│   ├── ui/
│   └── performance/
│
└── docs/
    ├── GDD.md
    ├── FIGHTER_CONTRACT.md
    ├── ANIMATION_GUIDE.md
    ├── ART_GUIDE.md
    ├── COMBAT_SPEC.md
    ├── EFFECTS_GUIDE.md
    ├── AI_BEHAVIOR.md
    ├── UI_GUIDE.md
    └── ANDROID_BUILD.md
7. Final Definition of Done

The first VEILBREAK prototype is complete when:

Kael and Ryka are playable.

Veil Guard is a functional enemy.

All three weapons are implemented.

Each weapon has light and heavy attacks.

All fighters use the shared skeletal contract.

Weapon sockets function correctly.

Idle, movement, attack, defense, hit and death animations work.

All six hit categories have unique effects.

Camera effects restore correctly.

Stamina and combo systems work.

AI respects attack timing and recovery.

Practice mode works.

Duel mode supports three rounds.

Mobile controls work.

UI scales across common Android aspect ratios.

Local progress saves.

Android build installs and launches.

No critical gameplay errors remain.

Performance targets are verified on a reference Android device.

FINAL INSTRUCTIONS TO ALL SIX AI ASSISTANTS

This is a production implementation task, not a design brainstorming exercise.

Do not expand the prototype scope.

Do not add online multiplayer.

Do not introduce additional fighters, weapons, arenas or enemy types.

Do not replace the specified architecture with an unrelated framework.

Do not modify another package's files.

Do not claim incomplete work is complete.

Every function, class and non-obvious block must have a short explanatory comment.

Build modular, testable, maintainable Godot 4.7.2 code.

The human owner is responsible for final integration, artistic approval and release decisions.

The objective is not to build the biggest fighting game possible. The objective is to deliver one small fighting game that looks, moves and feels exceptionally good.

END OF SIX-PACKAGE DEVELOPMENT HANDOFF DOCUMENT

My recommended execution strategy

There is one important improvement I'd make to the actual delegation process: don't launch all six assistants with unrestricted write access simultaneously.

Use this sequence:

Start Package 1 and require its first commit to contain FIGHTER_CONTRACT.md.

Have the human owner approve the contract.

Start Packages 2 and 6 immediately.

Release Packages 3 and 4 against the approved contract.

Release Package 5 against the approved combat interface.

Integrate each branch separately, running Godot validation after each integration.

One additional safeguard: require each assistant to return its exact changed-file list before committing. That makes accidental cross-package modifications much easier to catch.

This should give you a much cleaner six-agent development pipeline without six assistants accidentally building six different versions of the same fighter.


