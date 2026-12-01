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


