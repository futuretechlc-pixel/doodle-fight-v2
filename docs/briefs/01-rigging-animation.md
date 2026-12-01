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

