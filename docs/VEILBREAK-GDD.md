VEILBREAK
Game Design Document (GDD)
Original 2D Mobile Weapon-Based Fighting Game
Document Information	Specification
Project Name	VEILBREAK
Genre	2D Weapon-Based Fighting
Platform	Android (First)
Engine	Godot 4.7.1
Programming Language	GDScript
Rendering	2D
Art Style	Cinematic Silhouette / Stylized Dark Fantasy
Camera	Side View
Orientation	Landscape
Game Mode	Single Player
Prototype Scope	1 Arena, 2 Playable Fighters, 1 Enemy Archetype, 3 Weapons
Team	1 Human Owner + 6 AI Development Assistants
Budget	Free Tools Only
Target FPS	60 FPS
Initial Resolution	1280 × 720
Target Devices	Mid-range Android devices
1. HIGH CONCEPT
1.1 Game Overview

VEILBREAK is a cinematic 2D fighting game built around precise weapon combat, readable silhouettes, impactful animations, and spectacular visual effects.

Players control warriors whose bodies appear as living shadows, outlined by subtle colored energy. They fight using distinct weapons, each with its own attack animations, range, timing, and combat characteristics.

The experience focuses on three things:

Every attack must feel powerful.

Every character must have recognizable movement and fighting behavior.

Every weapon must feel mechanically different.

The game should deliver the visual satisfaction of a high-quality fighting game without requiring an enormous animation or content production team.

The prototype is deliberately small, but its underlying systems must be expandable.

1.2 Design Pillars
Pillar	Description	Priority
Impactful Combat	Hit-stop, screen shake, particles, trails and responsive sound	Critical
Character Animation	Detailed skeletal animation and convincing weight transfer	Critical
Visual Identity	Recognizable silhouettes, cinematic backgrounds and lighting	Critical
Combat Depth	Weapon differences, timing, blocking and stamina	High
Accessibility	Simple touch controls with meaningful combinations	High
Expandability	Modular architecture supporting future fighters and arenas	Medium
1.3 Originality Requirements

VEILBREAK must establish its own identity.

It must not reuse:

Shadow Fight character designs.

Shadow Fight silhouettes or character animations.

Shadow Fight backgrounds.

Shadow Fight sound effects.

Shadow Fight weapons or named abilities.

Shadow Fight logos, UI, story, or lore.

The project may use the general design concept of silhouette-based weapon combat, but every production asset and game system must be independently created.

2. GAME WORLD AND VISUAL IDENTITY
2.1 Setting

The game takes place in a fictional world called NARAKH.

A mysterious phenomenon known as the Veil has transformed certain warriors into shadow-bound entities.

These warriors retain physical forms, but their bodies are composed of dense dark energy. Their weapons interact with the Veil, producing colored energy trails and unusual impact effects.

The first prototype takes place in a ruined ceremonial arena.

No large narrative campaign is required for the initial prototype.

2.2 Prototype Characters
Fighter 01: KAEL

Role: Balanced swordsman.

Personality: Calm, disciplined and precise.

Combat characteristics:

Medium attack speed.

Medium damage.

Balanced movement.

Excellent beginner character.

Reliable defensive options.

Visual identity:

Tall, athletic silhouette.

Slightly angular shoulders.

Long scarf extending behind the neck.

One visible shoulder guard.

Single-handed sword.

Primary energy color: Cyan.

Fighter 02: RYKA

Role: Fast, aggressive fighter.

Personality: Unpredictable and relentless.

Combat characteristics:

Fast attacks.

Lower individual attack damage.

Excellent combo potential.

Faster recovery.

Lower defensive stability.

Visual identity:

Shorter, agile silhouette.

More compact torso.

Asymmetric armor.

Two curved blades or a single short weapon depending on the equipped weapon.

Distinctive head and hair silhouette.

Primary energy color: Amber.

Enemy Archetype: VEIL GUARD

Role: Standard arena opponent.

Characteristics:

Medium movement speed.

Basic attack combinations.

Can block.

Can occasionally perform a heavy attack.

Reacts to player distance.

Uses the same basic skeletal animation framework as the playable fighters.

Visual identity:

Heavier silhouette.

Broad shoulders.

Helmet with a narrow glowing opening.

Dark red energy highlights.

The enemy should be implemented as a configurable character, not a completely separate animation system.

3. WEAPON SYSTEM

The prototype contains exactly three weapons.

Each weapon has independent attack definitions, hitbox dimensions, damage, recovery, effects and animation sets.

3.1 Weapons
Weapon	Type	Damage	Attack Speed	Range	Special Characteristic
Vesper Blade	Long sword	100%	Medium	Medium	Balanced
Twin Fangs	Dual short blades	65% per hit	Fast	Short	Combo potential
Iron Reaver	Heavy axe	155%	Slow	Long	Strong impact and guard pressure

Damage values represent weapon multipliers relative to the character's base attack.

Vesper Blade

The standard weapon.

One-handed grip.

Balanced attack speed.

Medium recovery.

Clear diagonal and horizontal attack animations.

Twin Fangs

A fast dual-weapon system.

Two weapon sockets.

Independent left and right weapon transforms.

Alternating attacks.

Faster combo sequences.

Lower individual hit damage.

Iron Reaver

A heavy two-handed weapon.

Both hands participate in the grip.

Longer wind-up.

High damage.

Greater hit-stop.

Stronger screen shake.

Higher stamina consumption.

3.2 Weapon Data Structure

Each weapon must be defined using a reusable resource.

Suggested resource:

WeaponData.gd

Properties:

Property	Type	Example
weapon_id	String	vesper_blade
display_name	String	Vesper Blade
damage_multiplier	float	1.0
attack_speed	float	1.0
reach	float	105
stamina_cost_light	float	12
stamina_cost_heavy	float	25
recovery_multiplier	float	1.0
guard_damage	float	15
weapon_mass	float	1.0
trail_color	Color	Cyan
hit_effect_type	String	slash

Animations must reference weapon identifiers rather than hardcoding weapon behavior into the fighter controller.

4. CHARACTER RIGGING AND SKELETON SETUP

Priority: Critical

This is the most important technical section of the project.

The character system must support reusable skeletons, different body proportions, weapon attachments, animation blending and combat hitboxes.

The recommended approach is a 2D cut-out skeletal rig using Godot 4's Skeleton2D and Bone2D, with AnimationPlayer controlling bone transforms.

Do not build every character as a single flat sprite.

A single sprite cannot provide the required flexibility for weapon handling, independent limbs, convincing reactions and reusable animation.

4.1 Recommended Rigging Architecture

Use:

Skeleton2D.

Bone2D.

Sprite2D.

AnimationPlayer.

AnimationTree (optional for later blending).

RemoteTransform2D only when genuinely needed.

Marker2D for weapon sockets.

Area2D for hitboxes.

CollisionShape2D for hurtboxes.

Recommended character hierarchy:

FighterRoot (CharacterBody2D)
│
├── FighterController
├── FighterStateMachine
│
├── SkeletonContainer (Node2D)
│   │
│   └── Skeleton2D
│       │
│       ├── root
│       │   │
│       │   ├── pelvis
│       │   │   ├── spine_lower
│       │   │   │   ├── spine_upper
│       │   │   │   │   ├── neck
│       │   │   │   │   │   └── head
│       │   │   │   │   ├── shoulder_l
│       │   │   │   │   │   └── upper_arm_l
│       │   │   │   │   │       └── forearm_l
│       │   │   │   │   │           └── hand_l
│       │   │   │   │   └── shoulder_r
│       │   │   │       └── upper_arm_r
│       │   │   │           └── forearm_r
│       │   │   │               └── hand_r
│       │   │   │
│       │   ├── thigh_l
│       │   │   └── shin_l
│       │   │       └── foot_l
│       │   │
│       │   └── thigh_r
│       │       └── shin_r
│       │           └── foot_r
│       │
│       └── Additional decorative bones (optional)
│
├── WeaponSockets
│   ├── WeaponSocket_R
│   └── WeaponSocket_L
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

Important: WeaponSocket_R and WeaponSocket_L should follow the appropriate hand bones through bone-attached Marker2D nodes or an equivalent bone-following attachment.

For a clean production implementation, attach the socket to the corresponding Bone2D using its child hierarchy or use a controlled bone attachment mechanism.

Do not place the socket at a fixed global position.

4.2 Exact Bone Names

All characters must use identical bone identifiers.

This is mandatory for reusable animation resources and common combat logic.

Bone	Function
root	Main character reference
pelvis	Hip movement
spine_lower	Lower torso
spine_upper	Chest and shoulders
neck	Head connection
head	Head rotation
shoulder_l	Left shoulder
upper_arm_l	Left upper arm
forearm_l	Left forearm
hand_l	Left hand
shoulder_r	Right shoulder
upper_arm_r	Right upper arm
forearm_r	Right forearm
hand_r	Right hand
thigh_l	Left upper leg
shin_l	Left lower leg
foot_l	Left foot
thigh_r	Right upper leg
shin_r	Right lower leg
foot_r	Right foot

The suffix _l means left side from the character's anatomical perspective. _r means right side.

All animation files must follow this naming convention.

4.3 Bone Pivots and Approximate Proportions

The character is designed around a 210-pixel internal height at the base 540p game resolution.

The following dimensions are starting reference values, not mandatory dimensions for every character.

Body Part	Approximate Length
Head	28 px
Neck	9 px
Spine Lower	35 px
Spine Upper	36 px
Upper Arm	31 px
Forearm	28 px
Hand	13 px
Thigh	43 px
Shin	38 px
Foot	22 px

Approximate pivot locations:

Pelvis: center of hip joint.

Spine lower: lower torso.

Spine upper: upper chest.

Neck: base of neck.

Head: center of neck/head connection.

Shoulder bones: shoulder joint.

Upper arms: shoulder rotation point.

Forearms: elbow.

Hands: wrist.

Thighs: hip joint.

Shins: knee.

Feet: ankle.

Every bone must rotate around its actual joint.

Avoid placing pivots at the center of each sprite unless that position is the actual joint.

4.4 Sprite Separation

The character artwork must be separated into individual body components.

Recommended components:

character_kael/
│
├── head.png
├── neck.png
├── torso_lower.png
├── torso_upper.png
├── shoulder_l.png
├── upper_arm_l.png
├── forearm_l.png
├── hand_l.png
├── shoulder_r.png
├── upper_arm_r.png
├── forearm_r.png
├── hand_r.png
├── thigh_l.png
├── shin_l.png
├── foot_l.png
├── thigh_r.png
├── shin_r.png
├── foot_r.png
├── scarf.png
├── armor_detail.png
└── character_palette.png

Each image must:

Use transparent backgrounds.

Have consistent pixel scale.

Preserve the same joint position across related parts.

Include enough overlap at joints to prevent gaps.

Use clean alpha edges.

Avoid baked-in shadows that interfere with lighting.

Recommended production source size:

Head: 128 × 128 px.

Torso: 256 × 256 px.

Arms and legs: 128 × 256 px.

Hands and feet: 128 × 128 px.

Decorative elements: 256 × 128 px.

These are maximum working canvas sizes, not requirements that every sprite fill the entire canvas.

The final imported artwork should be calibrated against the 540p character height.

4.5 Draw Order and Layers

The character must use a consistent rendering order.

Recommended rendering structure:

Layer	Z Index	Content
Rear weapon	-8	Weapon behind body
Rear foot	-7	Rear foot
Rear shin	-6	Rear lower leg
Rear thigh	-5	Rear upper leg
Rear arm	-4	Rear arm
Rear shoulder	-3	Rear shoulder
Torso	0	Main body
Neck	1	Neck
Head	2	Head
Front shoulder	3	Front shoulder
Front arm	4	Front arm
Front leg	5	Front leg
Front weapon	7	Weapon in foreground
Energy effects	10	Weapon glow and character aura

The exact order may change during an attack.

For example, an overhead sword strike may require the weapon to move behind the head during the wind-up and in front of the body during the strike.

Use separate visual branches and controlled z_index adjustments where necessary.

Do not rely on the order of nodes in the scene tree alone.

4.6 Mirroring and Facing Direction

The fighting system is side-view.

Characters must face their opponents.

Recommended implementation:

var facing_direction: int = 1

func set_facing(direction: int) -> void:
    facing_direction = direction
    $SkeletonContainer.scale.x = abs($SkeletonContainer.scale.x) * direction

However, collision shapes, weapon attachment positions and directional hitboxes must be tested carefully when mirroring.

For the prototype:

Mirror the visual rig.

Keep the main physics body independent.

Calculate hitbox direction using facing_direction.

Avoid applying negative scale to the entire FighterRoot.

This prevents common collision and transform problems.

4.7 Weapon Attachment

Weapon attachment must be bone-driven.

Each character has:

Right-hand weapon socket.

Left-hand weapon socket.

Optional secondary grip socket for two-handed weapons.

Vesper Blade

Attach the handle to WeaponSocket_R.

The weapon's local origin must be positioned at the handle grip.

Twin Fangs

Attach one blade to each socket.

The attack controller determines which blade is active during each attack.

Iron Reaver

Attach the primary weapon to the right-hand socket.

The left hand uses a secondary grip marker.

Both arms must participate in the two-handed animation.

Weapon sprites must be separate from body sprites.

Recommended weapon source resolution:

Weapon	Source Size
Vesper Blade	256 × 512 px
Twin Fangs	128 × 256 px each
Iron Reaver	384 × 384 px

Weapon sprites must be designed around a clearly marked grip origin.

4.8 IK Strategy

Use a hybrid approach.

Prototype recommendation: Manual bone animation first, limited IK second.

Manual animation is more predictable for weapon attacks and allows precise control over poses.

IK is useful for:

Keeping the hand aligned with a two-handed weapon.

Adjusting arm positions during certain transitions.

Maintaining feet near the ground during idle and walk animations.

Do not build a fully procedural IK combat system for the first prototype.

It introduces unnecessary debugging and animation complexity.

The initial implementation should use:

Bone2D hierarchy.

AnimationPlayer tracks.

Marker2D weapon attachment points.

Optional two-bone IK for the secondary hand.

Explicit attack animation timing.

If IK is added, ensure it does not override authored attack poses.

5. ANIMATION SYSTEM
5.1 Animation Philosophy

VEILBREAK uses authored animation clips rather than relying on physics to create every movement.

Every attack should contain three distinct phases:

Anticipation.

Active movement.

Recovery.

This makes attacks readable and gives the combat system predictable timing.

The prototype targets 12 authored pose frames per second, with interpolated bone transforms for smooth playback.

The AnimationPlayer may evaluate at the game's 60 FPS.

5.2 Standard Animation Specifications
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

Frames refer to authored pose samples, not necessarily separate raster images.

The cut-out rig interpolates between poses.

5.3 Attack Animation Specifications

Each weapon needs two main attacks.

Weapon	Animation	Frames	FPS	Duration
Vesper Blade	Light 1	9	12	0.75 s
Vesper Blade	Light 2	10	12	0.83 s
Vesper Blade	Heavy	16	12	1.33 s
Twin Fangs	Light 1	7	12	0.58 s
Twin Fangs	Light 2	7	12	0.58 s
Twin Fangs	Heavy	12	12	1.00 s
Iron Reaver	Light	11	12	0.92 s
Iron Reaver	Heavy	18	12	1.50 s

Each attack must contain defined timing markers.

Example:

Phase	Vesper Light 1
Anticipation	0.00–0.20 s
Active	0.20–0.35 s
Recovery	0.35–0.75 s

During the active phase, the hitbox becomes enabled.

The hitbox must be disabled immediately afterward.

5.4 Animation Naming Convention

Use this convention:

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

Animation names must remain consistent between all characters.

Where an animation is unavailable for a particular weapon, the weapon must not silently fall back to an unrelated attack.

5.5 Animation Events

Combat animation events should be defined using named markers.

Example:

attack_started
hitbox_enable
hitbox_disable
trail_enable
trail_disable
sound_whoosh
attack_recovery
attack_finished

The animation system should emit signals or invoke a centralized event handler.

Avoid placing all combat damage calculations inside AnimationPlayer tracks.

Animation controls presentation and timing. The combat controller owns combat rules.

5.6 Character Animation Quality Rules

Every animation must pass the following checks:

No visible gaps between limbs.

No weapon floating away from the hand.

No incorrect limb ordering.

No sudden one-frame bone rotation jumps.

No feet sliding during stationary animations.

No head detachment during hit reactions.

No weapon clipping through the body during major attacks.

No unnatural torso rotation beyond the designed range.

A character should not feel like a collection of rotating cardboard pieces.

Use overlapping sprites, secondary motion, controlled deformation and torso counter-rotation to create weight.

6. GRAPHICS AND ART DIRECTION

Priority: Critical

6.1 Visual Direction

VEILBREAK uses a high-contrast silhouette aesthetic.

Characters are almost entirely dark, but they are not flat black shapes.

Their forms contain:

Subtle internal gradients.

Colored edge lighting.

Small armor highlights.

Energy accents.

Controlled environmental reflections.

The player should immediately recognize the weapon, limbs and attack direction.

6.2 Color Palette

The main environment is cold and desaturated.

Characters use distinct accent colors.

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

Avoid excessive use of glow.

Energy colors should be reserved for combat readability.

6.3 Character Rendering

Character sprites use:

Dark base fill.

Slightly lighter internal shadows.

Thin rim lighting.

Small energy accents.

Soft highlights around weapon edges.

The silhouette should remain readable against both dark and bright parts of the arena.

Use a shader with controllable parameters:

silhouette_color
rim_color
rim_strength
rim_width
shadow_opacity
damage_flash
energy_intensity

The shader must support a temporary white flash on impact.

6.4 Rendering Resolution

Use a logical viewport of:

1280 × 720

Landscape orientation.

Recommended Godot settings:

Display > Window > Size > Viewport Width: 1280
Display > Window > Size > Viewport Height: 720
Display > Window > Stretch > Mode: canvas_items
Display > Window > Stretch > Aspect: expand

The exact project settings should be validated against multiple Android aspect ratios.

The game should maintain a consistent 16:9 gameplay composition while allowing additional horizontal or vertical visibility where appropriate.

Art source assets may be created at 1.5x to 2x their intended on-screen dimensions.

Use consistent import filtering.

For high-quality painted silhouettes, use linear filtering where appropriate.

For deliberately pixel-art elements, use nearest filtering.

Do not mix inconsistent filtering methods across the same character.

6.5 Arena Design

The prototype has one arena:

THE BROKEN SANCTUM

A ruined ceremonial structure suspended above a dark abyss.

Visual elements:

Broken stone pillars.

Distant towers.

Floating fragments.

Faint energy streams.

Distant lightning.

Wind-driven dust.

Glowing cracks in the floor.

Parallax Layers
Layer	Content	Scroll Speed
0	Distant sky	0.05
1	Mountains and distant structures	0.15
2	Large ruined architecture	0.30
3	Midground pillars	0.55
4	Foreground decorative elements	0.85
5	Combat floor	1.00

The arena must not visually interfere with fighters.

Characters should always have sufficient contrast.

6.6 Lighting

Lighting should feel cinematic but remain inexpensive.

Use:

CanvasModulate for global scene tint.

PointLight2D for selected energy sources.

LightOccluder2D only for a few important objects.

Shader-based rim lighting for characters.

Animated gradients for distant environmental energy.

Avoid dozens of dynamic lights.

The arena should look atmospheric even with dynamic lighting disabled on lower-end devices.

6.7 UI Style

The UI uses a minimalist dark-metal aesthetic.

Elements:

Thin geometric borders.

Angular health bars.

Small glowing indicators.

Large readable touch buttons.

Limited decorative animations.

Combat UI:

┌───────────────────────────────────────────────┐
│ KAEL                 TIMER             GUARD  │
│ ██████████████      01:32           █████████ │
│                                               │
│                                               │
│                                               │
│                                               │
│                                               │
│                                               │
│                                               │
│  JOYSTICK                    BLOCK  ATTACK    │
│                              HEAVY   JUMP     │
└───────────────────────────────────────────────┘

Health bars should animate when damage is received.

The delayed damage bar should trail the actual health bar by approximately 0.25 seconds.

6.8 Performance Budget

Target mid-range Android hardware.

Metric	Target
Frame Rate	60 FPS
Frame Time	Under 16.67 ms
Active Fighters	2
Maximum Active Particles	120
Active Dynamic Lights	4
Texture Memory	Under 120 MB
Total Prototype APK	Preferably under 150 MB
Typical Combat RAM	Under 350 MB
Input Latency	Under 50 ms
Loading Arena	Under 3 seconds on target device

These are engineering targets, not guarantees across all Android devices.

Performance must be measured on actual hardware.

Optimization Rules

Use texture atlases where appropriate.

Avoid unnecessary per-frame allocations.

Pool frequently spawned particles.

Reuse impact effects.

Avoid excessive shader complexity.

Limit physics collision checks.

Use simple hitbox shapes.

Avoid expensive dynamic lighting.

Disable unnecessary processing outside combat.

Profile Android builds, not just desktop builds.

7. PER-HIT EFFECT SYSTEM

Priority: Critical

The impact system is one of the defining features of VEILBREAK.

Every successful attack must communicate:

Where the hit occurred.

How powerful the hit was.

Whether the target blocked it.

Whether the hit was critical.

Whether the target was defeated.

The system must be data-driven.

7.1 Hit Categories
Hit Type	Description
Light	Fast standard hit
Heavy	Powerful slower hit
Critical	Enhanced damage event
Block	Successful defensive contact
Parry	Perfectly timed defensive action
Kill	Final successful hit defeating the opponent
7.2 Hit Effect Specification

All hit-stop values below are expressed in 60 FPS simulation frames.

Screen shake values represent approximate maximum camera offset in pixels at the 1280 × 720 logical resolution.

Effect	Light	Heavy	Critical	Block	Parry	Kill
Hit-stop frames	3	7	10	2	6	12
Shake intensity	2 px	6 px	9 px	1 px	4 px	12 px
Shake duration	0.08 s	0.16 s	0.22 s	0.06 s	0.13 s	0.28 s
Camera zoom	1.00	1.015	1.025	1.00	1.02	1.04
Slow motion	None	0.90x	0.65x	None	0.75x	0.40x
Impact flash	0.04 s	0.07 s	0.10 s	0.03 s	0.08 s	0.12 s
Slash trail	Small	Large	Large + accent	None	Defensive arc	Large
Sparks	4–8	10–16	16–24	4–6	12–18	20–30

These values are initial tuning targets.

The game must remain responsive and never allow long hit-stop to make ordinary attacks feel sluggish.

7.3 Visual Effects
Light Hit

Effects:

Short slash trail.

Small cyan or amber sparks.

Brief white impact flash.

Small shadow particles.

Light camera shake.

Heavy Hit

Effects:

Thick slash trail.

Larger impact burst.

Stronger sparks.

Short energy distortion.

Dark ink-like particles.

More pronounced screen shake.

Critical Hit

Effects:

Bright central flash.

Expanding circular energy ring.

Larger slash trail.

Temporary color inversion on the target.

Short slow-motion effect.

Strong camera shake.

Block

Effects:

Small metallic sparks.

Circular defensive ripple.

Brief weapon contact flash.

Minimal camera movement.

Parry

Effects:

Distinct bright ring.

Sharp radial sparks.

Short freeze-frame.

Unique audio cue.

Brief opening in the enemy's defense.

Kill

Effects:

Strong impact flash.

Large ink/shadow burst.

Expanding energy ring.

Longer hit-stop.

Short cinematic slow motion.

Victory transition.

7.4 Blood-Free Impact Alternatives

VEILBREAK uses supernatural shadow-based impact effects.

No blood or gore is required.

Use:

Ink splashes.

Black energy fragments.

Expanding shadow rings.

Colored sparks.

Smoke bursts.

Shattered energy particles.

Distorted silhouette fragments.

The visual language should remain consistent with the world.

7.5 Effect Asset Requirements

Recommended particles:

fx/
│
├── impact_light
├── impact_heavy
├── impact_critical
├── impact_block
├── impact_parry
├── impact_kill
│
├── slash_cyan
├── slash_amber
├── slash_red
│
├── shadow_splash
├── energy_ring
├── weapon_sparks
├── dust_ground
└── defeat_burst

All effects should be modular.

Do not create a separate hardcoded particle system for every attack animation.

7.6 Godot Implementation

Recommended structure:

CombatEffects (Node2D)
│
├── SlashTrail
├── ImpactParticles
├── ShadowParticles
├── EnergyRing
├── ScreenFlash
├── DamageFlash
└── CameraEffects
A. Hit-stop

Use a centralized hit-stop manager.

Recommended behavior:

Briefly pause gameplay simulation.

Keep UI and essential visual feedback responsive.

Restore the previous simulation speed.

Handle overlapping hit-stop requests safely.

Avoid allowing several simultaneous effects to restore time scale incorrectly.

A reference implementation:

extends Node

var hit_stop_id: int = 0

func request_hit_stop(duration_frames: int) -> void:
    hit_stop_id += 1
    var current_id := hit_stop_id

    Engine.time_scale = 0.08

    var duration := float(duration_frames) / 60.0
    await get_tree().create_timer(
        duration,
        true,
        false,
        true
    ).timeout

    if current_id == hit_stop_id:
        Engine.time_scale = 1.0

This is a starting implementation.

Production code must also handle scene changes, application pauses and overlapping hit-stop requests.

Use real-time timers for hit-stop restoration.

B. Screen Shake

Use Camera2D and a dedicated camera effect controller.

Concept:

func shake_camera(intensity: float, duration: float) -> void:
    # Store the original camera offset.
    # Apply a damped random offset.
    # Return smoothly to the original offset.
    pass

Use a damped decay curve.

Do not use constant random movement throughout the entire shake.

C. Slash Trails

Use:

Line2D for basic prototype trails.

Custom Polygon2D for wider trails.

Shader-based fading for production-quality trails.

Trail properties:

Start position.

End position.

Width.

Color.

Duration.

Fade curve.

Weapon-specific variation.

Weapon trails must follow the weapon tip, not the fighter root.

D. Sparks and Particles

Use GPUParticles2D for larger effects and CPUParticles2D when the required behavior is simple and predictable.

Particle settings should include:

Parameter	Light Impact	Heavy Impact
Amount	8	20
Lifetime	0.25 s	0.45 s
Initial Velocity	90	180
Scale	0.5	1.0
Gravity	80	120
Spread	100°	150°

Values are starting points and should be tuned visually.

E. Impact Flash Shader

The character shader should expose:

damage_flash
flash_color
flash_strength
rim_strength
rim_color

On successful hit:

Set flash strength to 1.

Tween to 0 over the specified duration.

Trigger the appropriate impact particles.

Restore the original shader state.

F. Slow Motion

Use a centralized time-scale controller.

Slow motion must:

Preserve animation synchronization.

Avoid permanently changing physics behavior.

Restore time scale reliably.

Not stack uncontrolled multipliers.

For the prototype, only the hit-stop and kill effects need slow motion.

G. Audio Cues

Required sound identifiers:

Event	Sound Name
Light Attack	sfx_weapon_light
Heavy Attack	sfx_weapon_heavy
Light Impact	sfx_impact_light
Heavy Impact	sfx_impact_heavy
Critical	sfx_impact_critical
Block	sfx_weapon_block
Parry	sfx_parry
Kill	sfx_defeat
Sword Swing	sfx_swing_sword
Axe Swing	sfx_swing_heavy
Twin Blade Swing	sfx_swing_dual

Audio should use randomized pitch variation within a small controlled range.

Do not play every sound at exactly the same pitch.

8. CORE GAMEPLAY LOOP
8.1 Main Loop
Launch Game
    ↓
Main Menu
    ↓
Select Fighter
    ↓
Select Weapon
    ↓
Enter Arena
    ↓
Fight Veil Guard
    ↓
Win / Lose
    ↓
Receive Rewards
    ↓
Upgrade / Replay

The prototype should be playable without an account or internet connection.

8.2 Prototype Game Modes

Only two modes are required.

Practice

No timer.

Enemy can be configured to attack or defend.

Player can test weapons.

Health can regenerate.

Reset button available.

Duel

One opponent.

Best of three rounds.

90-second round timer.

Health bars.

Winner determined by health remaining when time expires.

Three rounds maximum.

Do not build online multiplayer in the first prototype.

Online networking would substantially increase development and testing requirements.

9. MOBILE CONTROLS
9.1 Layout

Landscape orientation.

Left side:

Virtual joystick.

Right side:

Light attack.

Heavy attack.

Block.

Jump.

Suggested layout:

┌────────────────────────────────────────────┐
│                                            │
│                                            │
│                                            │
│                                            │
│                                            │
│                                            │
│  ◉                         [BLOCK]         │
│                            [HEAVY]         │
│                       [LIGHT]     [JUMP]   │
└────────────────────────────────────────────┘
9.2 Controls
Input	Action
Joystick Left	Move backward
Joystick Right	Move forward
Joystick Up	Optional jump direction
Joystick Down	Crouch
Light	Fast attack
Heavy	Powerful attack
Block	Defensive stance
Jump	Jump

The game should not require button combinations for basic attacks.

9.3 Touch Control Requirements

Minimum recommended touch target: 64 × 64 dp.

Buttons must support simultaneous touch.

Joystick must support dead-zone adjustment.

Buttons should have clear pressed states.

Touch input must be processed without unnecessary frame delays.

UI must adapt to common screen aspect ratios.

The game must support Android system navigation safely.

Input actions should be defined in the Input Map.

move_left
move_right
jump
crouch
attack_light
attack_heavy
block

Use a dedicated input controller to translate touchscreen and keyboard input into the same gameplay commands.

This makes desktop testing much easier.

10. COMBAT SYSTEM
10.1 Combat Principles

Combat must be based on timing, positioning and commitment.

Attacks cannot be canceled arbitrarily.

Every attack has:

Startup.

Active frames.

Recovery.

Stamina cost.

Damage.

Hitbox.

Possible combo continuation.

10.2 Character Statistics

Initial character values:

Statistic	Kael	Ryka
Maximum Health	1,000	900
Maximum Stamina	100	110
Movement Speed	260	290
Jump Velocity	-420	-440
Light Attack Base Damage	100	90
Heavy Attack Base Damage	180	155
Stamina Regeneration	18/s	20/s
Block Stability	100	85

These are tuning baselines.

10.3 Damage Formula

Use a simple readable formula:

Final Damage =
Base Damage
× Weapon Multiplier
× Attack Multiplier
× Critical Multiplier
× Defense Multiplier

Example:

Kael uses Vesper Blade.

Base damage = 100.

Weapon multiplier = 1.0.

Heavy attack multiplier = 1.8.

Critical multiplier = 1.5.

Defense multiplier = 1.0.

Final damage:

100 × 1.0 × 1.8 × 1.5 × 1.0 = 270

Damage should be rounded to the nearest integer.

The critical multiplier is applied only when the combat system confirms a critical event.

For the first prototype, critical hits should be uncommon and deterministic enough to test reliably.

10.4 Hitboxes and Hurtboxes

Each fighter needs:

Main body physics collision.

Head hurtbox.

Torso hurtbox.

Lower body hurtbox.

Attack hitboxes.

Use Area2D for attack hitboxes and hurtboxes.

Recommended starting collision categories:

Layer 1: Player Body
Layer 2: Enemy Body
Layer 3: Player Hurtbox
Layer 4: Enemy Hurtbox
Layer 5: Player Hitbox
Layer 6: Enemy Hitbox

Use clear collision masks.

Attack hitboxes should only be active during the attack's active frames.

Example:

func enable_attack_hitbox() -> void:
    $Combat/LightHitbox.monitoring = true

func disable_attack_hitbox() -> void:
    $Combat/LightHitbox.monitoring = false

Important combat requirements:

One attack must not hit the same target multiple times unless explicitly configured.

Hitboxes must follow the weapon or the attack's defined attack region.

Hitboxes must be disabled immediately after the active phase.

Damage must be validated by the combat manager.

Friendly fire must be disabled.

A target must have a brief damage-lockout window to prevent duplicate overlapping hits.

10.5 Stamina

Stamina creates meaningful attack decisions.

Action	Stamina Cost
Light Attack	12
Heavy Attack	25
Block Contact	8
Parry Attempt	10
Jump	0
Movement	0

Regeneration:

18–20 stamina per second.

Regeneration pauses briefly after an attack.

Blocking continuously does not regenerate stamina.

If stamina reaches zero:

Heavy attacks become unavailable.

Block stability decreases.

Light attacks remain available only if at least 12 stamina is available.

The player should never be trapped permanently without a viable action.

10.6 Combo System

The prototype supports three-hit combinations.

Example:

Light 1
   ↓
Light 2
   ↓
Heavy Finisher

Combo window:

0.35 seconds after a successful attack.

Input buffering: up to 0.15 seconds before the next attack becomes available.

Combos are weapon-dependent.

Twin Fangs receives the strongest combo potential.

Iron Reaver has slower attacks but greater damage.

11. BLOCKING AND PARRYING
11.1 Block

Blocking reduces incoming damage.

Base reduction:

Blocked Damage = Incoming Damage × 0.25

The remaining 75% is absorbed by block defense in the initial implementation, subject to guard-break rules.

Blocked hits still generate:

Small sparks.

Weapon contact sound.

Minor hit-stop.

Reduced camera shake.

11.2 Parry

A parry requires a correctly timed defensive input.

Parry window:

0.12 seconds.

On success:

Negate the incoming damage.

Trigger parry effect.

Briefly stagger the attacker.

Restore 15 stamina to the defender.

Open a 0.5-second counterattack opportunity.

On failure:

Normal block or full damage applies depending on the attack and defensive state.

A heavy attack should be harder to parry than a light attack through timing and animation readability, not random outcomes.

12. AI OPPONENT
12.1 Enemy Architecture

The Veil Guard uses a finite-state machine.

States:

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
12.2 AI Behavior

The enemy evaluates the player's distance.

Distance	Preferred Behavior
Greater than 250 px	Approach
120–250 px	Observe and reposition
60–120 px	Attack or block
Less than 60 px	Retreat or counter

The enemy should not attack continuously.

Use reaction delays and cooldowns.

Recommended starting values:

Parameter	Value
Reaction Delay	0.25 s
Light Attack Cooldown	1.0 s
Heavy Attack Cooldown	2.5 s
Block Duration	0.6–1.2 s
Retreat Duration	0.4 s
Decision Interval	0.15 s

The AI should have a difficulty configuration.

For the prototype, only Normal difficulty is required.

12.3 Anti-Cheating Behavior

The enemy should not:

React instantly to every player input.

Block every attack.

Know the player's future actions.

Attack outside its actual range.

Ignore recovery animations.

The AI must use the same hitbox and hurtbox rules as the player.

13. CAMERA SYSTEM

Use Camera2D.

The camera should:

Keep both fighters visible.

Follow the center point between them.

Zoom out slightly when distance increases.

Zoom in slightly during major impacts.

Shake during appropriate hit events.

Avoid excessive movement.

Initial values:

Property	Value
Default Zoom	1.0
Maximum Zoom In	1.04
Maximum Zoom Out	0.92
Follow Smoothing	6
Camera Shake Maximum	12 px

Camera effects should be coordinated through one manager.

Hit-stop, zoom, shake and slow motion must not independently fight over the camera.

14. PROGRESSION AND ECONOMY

The prototype requires only a simple offline progression system.

14.1 Currency

One currency:

Veil Shards

Earned through completed duels.

Suggested rewards:

Result	Reward
Victory	100
Defeat	35
Practice Completion	0
Perfect Victory	+30
14.2 Upgrades

The prototype supports three upgrade categories:

Maximum Health.

Stamina Regeneration.

Weapon Damage.

Each upgrade has three levels.

Example:

Level	Health Bonus	Cost
0	0	0
1	+5%	100
2	+10%	250
3	+15%	450

Upgrades must remain modest.

They should not make combat meaningless.

14.3 Saving

Use ConfigFile or a small JSON save structure.

Save:

Selected fighter.

Selected weapon.

Currency.

Upgrade levels.

Unlocked content.

Audio settings.

Control settings.

Use user:// for persistent data.

Saving must handle missing or corrupted files gracefully.

No cloud accounts are required.

15. SOUND DESIGN

Sound is essential to making the combat feel physical.

Required audio categories:

Weapon swings.

Weapon impacts.

Blocking.

Parrying.

Character movement.

Jumping.

Landing.

UI interactions.

Victory and defeat.

Environmental ambience.

Use original sounds or appropriately licensed free assets.

Suggested free resources:

Freesound, after checking individual licenses.

Kenney audio assets.

Sonniss free game audio collections, subject to their applicable license terms.

Keep all audio licenses documented.

Sound effects should be short, clear and responsive.

Heavy attacks should have a low-frequency impact layer.

Light attacks should have a sharper transient.

16. GODOT PROJECT ARCHITECTURE
16.1 Folder Structure

The project must be modular.

VEILBREAK/
│
├── project.godot
│
├── scenes/
│   │
│   ├── main/
│   │   ├── main_menu.tscn
│   │   └── game_root.tscn
│   │
│   ├── fighters/
│   │   ├── fighter_base.tscn
│   │   ├── kael.tscn
│   │   ├── ryka.tscn
│   │   └── veil_guard.tscn
│   │
│   ├── weapons/
│   │   ├── vesper_blade.tscn
│   │   ├── twin_fangs.tscn
│   │   └── iron_reaver.tscn
│   │
│   ├── arenas/
│   │   └── broken_sanctum.tscn
│   │
│   ├── ui/
│   │   ├── combat_hud.tscn
│   │   ├── pause_menu.tscn
│   │   └── result_screen.tscn
│   │
│   └── effects/
│       ├── impact_light.tscn
│       ├── impact_heavy.tscn
│       ├── impact_parry.tscn
│       └── impact_kill.tscn
│
├── scripts/
│   │
│   ├── core/
│   │   ├── game_manager.gd
│   │   ├── event_bus.gd
│   │   └── save_manager.gd
│   │
│   ├── fighter/
│   │   ├── fighter_controller.gd
│   │   ├── fighter_state_machine.gd
│   │   ├── fighter_stats.gd
│   │   ├── fighter_animation.gd
│   │   └── fighter_facing.gd
│   │
│   ├── combat/
│   │   ├── combat_manager.gd
│   │   ├── hitbox.gd
│   │   ├── hurtbox.gd
│   │   ├── damage_calculator.gd
│   │   ├── combo_manager.gd
│   │   ├── stamina_manager.gd
│   │   ├── hit_stop_manager.gd
│   │   └── parry_manager.gd
│   │
│   ├── weapons/
│   │   ├── weapon_base.gd
│   │   ├── weapon_data.gd
│   │   └── weapon_controller.gd
│   │
│   ├── ai/
│   │   ├── enemy_controller.gd
│   │   └── enemy_state_machine.gd
│   │
│   ├── effects/
│   │   ├── effects_manager.gd
│   │   ├── camera_effects.gd
│   │   ├── slash_trail.gd
│   │   └── impact_effect.gd
│   │
│   └── input/
│       ├── input_manager.gd
│       └── mobile_controls.gd
│
├── assets/
│   │
│   ├── characters/
│   ├── weapons/
│   ├── backgrounds/
│   ├── effects/
│   ├── ui/
│   ├── audio/
│   └── fonts/
│
├── resources/
│   ├── weapons/
│   ├── fighters/
│   └── effects/
│
├── shaders/
│   ├── silhouette.gdshader
│   ├── rim_light.gdshader
│   ├── damage_flash.gdshader
│   └── energy_distortion.gdshader
│
├── tests/
│   ├── combat/
│   ├── animation/
│   ├── ai/
│   └── performance/
│
└── docs/
    ├── GDD.md
    ├── TECHNICAL_SPEC.md
    ├── ANIMATION_GUIDE.md
    └── ASSET_NAMING.md
16.2 Autoloads

Recommended autoloads:

Autoload	Responsibility
GameManager	Match state and scene transitions
EventBus	Global signals
SaveManager	Local save data
AudioManager	Audio playback and volume
EffectsManager	Global combat effects
InputManager	Unified input handling

Avoid turning every manager into a global singleton.

Keep fighter-specific logic inside the fighter scene.

16.3 Communication Contracts

All modules must use documented signals.

Suggested combat signals:

signal attack_started(attacker, attack_id)
signal attack_connected(attacker, defender, hit_data)
signal fighter_damaged(fighter, damage)
signal fighter_blocked(fighter)
signal fighter_parried(fighter)
signal fighter_defeated(fighter)
signal round_finished(winner)

Signals must use consistent argument types.

Use typed GDScript wherever practical.

17. SIX PARALLEL DEVELOPMENT WORK PACKAGES

The project is designed for six independent AI coding assistants.

Each assistant receives a specific package with clear boundaries.

The human owner acts as technical director and integration reviewer.

Package 1: Character Rigging and Animation

Owner: AI Assistant 1

Scope:

Build the reusable Skeleton2D hierarchy.

Implement exact bone names.

Create Kael's rig.

Create Ryka's rig.

Create Veil Guard's rig.

Build weapon sockets.

Implement AnimationPlayer tracks.

Create idle, walk, jump, crouch, attacks, block, parry, hit reactions, knockback, death and victory animations.

Deliverables:

Reusable fighter base scene.

Three character scenes.

Rig documentation.

Animation naming documentation.

Animation validation scene.

Acceptance:

All fighters use compatible skeleton naming.

Weapon attachments remain stable.

All required animations play correctly.

No visible limb separation.

Package 2: Graphics and Arena

Owner: AI Assistant 2

Scope:

Create the visual direction.

Build Broken Sanctum.

Create background layers.

Implement parallax.

Create silhouette shaders.

Implement rim lighting.

Create the arena floor.

Prepare character and weapon visual assets.

Deliverables:

Arena scene.

Background assets.

Shaders.

Lighting setup.

Visual asset guidelines.

Acceptance:

Clear fighter visibility.

Distinct character silhouettes.

Consistent visual palette.

Smooth parallax.

Acceptable Android performance.

Package 3: Combat and Weapon Systems

Owner: AI Assistant 3

Scope:

Fighter combat states.

Hitboxes and hurtboxes.

Damage calculations.

Stamina.

Blocking.

Parrying.

Combo handling.

Three weapon definitions.

Weapon-specific attack timing.

Deliverables:

Combat manager.

Damage calculator.

Weapon resources.

Hitbox system.

Combo manager.

Combat test scene.

Acceptance:

Attacks connect correctly.

Damage values are correct.

Blocking and parrying work.

Hitboxes do not produce duplicate hits.

Each weapon feels mechanically distinct.

Package 4: Visual Effects and Audio

Owner: AI Assistant 4

Scope:

Hit-stop.

Camera shake.

Slash trails.

Impact particles.

Energy rings.

Shadow splashes.

Character damage flash.

Audio integration.

Slow motion.

Deliverables:

Effects manager.

Six impact categories.

Weapon trails.

Shader effects.

Audio event library.

Acceptance:

All hit categories trigger correct effects.

Effects can be reused.

No permanent camera offsets.

No broken time-scale restoration.

No excessive particle usage.

Package 5: AI and Game Flow

Owner: AI Assistant 5

Scope:

Enemy AI.

State machine.

Distance evaluation.

Attack selection.

Defense decisions.

Round timer.

Match flow.

Victory and defeat logic.

Basic reward handling.

Deliverables:

Veil Guard AI.

Duel manager.

Practice mode.

Round system.

Result screen integration.

Acceptance:

Enemy behaves predictably.

Enemy can attack, block and recover.

Round completion works.

No infinite states.

Practice mode remains accessible.

Package 6: Android UI, Input and Integration

Owner: AI Assistant 6

Scope:

Mobile virtual joystick.

Touch buttons.

Combat HUD.

Main menu.

Pause menu.

Results screen.

Settings.

Android project configuration.

Integration and testing automation.

Deliverables:

Mobile input system.

UI scenes.

Main menu.

Android export configuration.

Integration test checklist.

Acceptance:

Touch controls work simultaneously.

UI adapts to Android screen sizes.

Game runs in landscape.

No missing assets.

Android build launches successfully.

18. PARALLEL DEVELOPMENT RULES

Parallel development only works when module ownership is strict.

The six assistants must not independently modify the same files.

18.1 Ownership Boundaries
Package	Allowed Main Folders
1	scenes/fighters, assets/characters, scripts/fighter
2	scenes/arenas, assets/backgrounds, shaders
3	scripts/combat, scripts/weapons, resources/weapons
4	scenes/effects, scripts/effects, assets/effects
5	scripts/ai, scripts/core/game_flow
6	scenes/ui, scripts/input, Android configuration

Shared files must be owned by the human integrator.

Examples:

project.godot

event_bus.gd

game_manager.gd

fighter_base.tscn

An assistant must not change a shared file without approval.

18.2 Shared Technical Contracts

All six assistants must agree on:

Fighter scene structure.

Fighter identifiers.

Bone names.

Weapon identifiers.

Combat signal names.

Damage event structure.

Input action names.

Scene loading interfaces.

Effects manager interface.

Coordinate and scaling conventions.

Standard Hit Data

Use a consistent data structure:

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

This structure must be agreed upon before combat and effects development begins.

18.3 Integration Rules

Every assistant must deliver:

Complete source files.

Scene files.

Resource files.

Required assets.

Dependency list.

Setup instructions.

Test results.

Known issues.

Do not accept incomplete scripts with large sections of placeholder code.

The human owner integrates each package in a separate branch or isolated worktree.

Run the Godot project validation after every integration.

19. DEVELOPMENT MILESTONES

The prototype should be developed in six major milestones.

Milestone 1: Technical Foundation

Duration: 3–5 working days.

Tasks:

Create Godot project.

Configure viewport.

Create folder structure.

Establish signals.

Define fighter scene contract.

Create initial test arena.

Exit criteria:

Project launches.

Fighter scene loads.

Camera works.

No script errors.

Milestone 2: Character Rigging

Duration: 5–8 working days.

Tasks:

Build Kael skeleton.

Build Ryka skeleton.

Build enemy skeleton.

Implement weapon sockets.

Create core movement animations.

Exit criteria:

All characters move.

Weapons attach correctly.

Idle and walk animations are convincing.

Milestone 3: Combat Foundation

Duration: 5–8 working days.

Tasks:

Movement.

Attack states.

Hitboxes.

Hurtboxes.

Damage.

Blocking.

Stamina.

AI attacks.

Exit criteria:

A complete duel is playable with basic placeholder effects.

Milestone 4: Graphics and Effects

Duration: 5–8 working days.

Tasks:

Final character rendering.

Arena art.

Parallax.

Rim lighting.

Slash trails.

Impact effects.

Camera shake.

Hit-stop.

Exit criteria:

Combat visually communicates different hit types.

The arena looks polished.

Animations and effects are synchronized.

Milestone 5: Mobile UI and Progression

Duration: 4–6 working days.

Tasks:

Touch controls.

HUD.

Menu.

Practice mode.

Duel mode.

Local save.

Rewards.

Exit criteria:

Entire prototype is playable without a keyboard.

Progress persists between sessions.

Milestone 6: Android Optimization and Final QA

Duration: 4–6 working days.

Tasks:

Android export.

Device testing.

Performance optimization.

Touch testing.

Bug fixing.

Final APK build.

Exit criteria:

Stable Android build.

No critical gameplay bugs.

Target performance achieved.

Overall Estimated Timeline

Approximately 4–6 weeks for a coordinated team, assuming assets are generated or created efficiently and the human owner can integrate and review the work consistently.

This is a planning estimate, not a guaranteed delivery schedule.

20. FREE DEVELOPMENT TOOLS

The entire prototype must be achievable with free tools.

Purpose	Tool
Game Engine	Godot 4.7.1
Code Editor	VS Code / Godot Editor
2D Illustration	Krita
Pixel Art	LibreSprite
Vector Graphics	Inkscape
Animation	Godot AnimationPlayer
Sprite Editing	GIMP
Audio Editing	Audacity
3D Reference	Blender
Version Control	Git
Repository Hosting	GitHub Free
Project Documentation	Markdown
Testing	Godot Debugger
Android Build	Android SDK + OpenJDK

AI assistants can generate scripts, scene structures and supporting documentation.

Human review is still required for:

Visual consistency.

Combat feel.

Animation quality.

Device performance.

Licensing.

Final gameplay decisions.

21. ACCEPTANCE CRITERIA FOR THE FIRST FINAL PROTOTYPE

The prototype is complete only when all three priority areas meet measurable quality requirements.

21.1 Visual Acceptance

Kael has a complete, recognizable silhouette.

Ryka has a distinct silhouette.

Veil Guard has a distinct enemy silhouette.

Characters use consistent rim lighting.

Arena contains at least five parallax layers.

Weapons are visually distinct.

No visible gaps between rigged limbs.

UI is readable on common Android screens.

The game maintains visual clarity during combat effects.

21.2 Movement Acceptance

Idle animation loops smoothly.

Walking has no visible foot sliding beyond acceptable animation tolerance.

Jumping has recognizable takeoff, airborne and landing phases.

Crouching works.

Characters face the opponent.

Movement cannot bypass attack recovery.

Knockback moves the target convincingly.

Death and victory animations play once and transition correctly.

Weapons remain attached during all required animations.

21.3 Combat Acceptance

All three weapons work.

Each weapon has distinct light and heavy attacks.

Damage calculations are correct.

Hitboxes activate only during attack windows.

Blocking works.

Parrying works.

Stamina works.

Three-hit combinations work.

AI can complete a full duel.

No repeated damage from a single attack unless intentionally configured.

21.4 Effects Acceptance

Light, heavy, critical, block, parry and kill effects are implemented.

Effects trigger at the correct hit position.

Camera shake returns to the original position.

Hit-stop restores the correct time scale.

Slow motion does not become permanent.

Weapon trails follow the weapon.

No blood effects are required.

Effects remain readable without obscuring fighters.

21.5 Android Acceptance

Game installs successfully.

Game launches without crashing.

Landscape orientation works.

Touch controls are responsive.

Two simultaneous touch inputs work.

No missing resources.

No critical script errors.

Stable 60 FPS target on the selected reference device.

No sustained overheating or memory growth during a 15-minute combat session.

22. TESTING PLAN
22.1 Character Tests

Test:

Idle loop.

Walking in both directions.

Jumping.

Landing.

Crouching.

All weapon attacks.

Blocking.

Parrying.

Hit reaction.

Knockback.

Death.

Victory.

22.2 Combat Tests

Test:

Light attack against idle enemy.

Heavy attack against blocking enemy.

Light attack against blocking enemy.

Successful parry.

Failed parry.

Critical hit.

Kill event.

Low stamina.

Simultaneous attack attempts.

Two overlapping hitboxes.

Attack while recovering.

Weapon switching.

22.3 Performance Tests

Run:

10-minute combat session.

15-minute continuous session.

Maximum particle effect test.

Rapid attack and hit-stop test.

Repeated scene loading.

Android background and resume.

Low-memory simulation where possible.

22.4 Device Matrix

At minimum, test on:

Device Category	Target
Low-end Android	30 FPS fallback
Mid-range Android	Stable 60 FPS
High-end Android	Stable 60 FPS
Tablet	Correct UI scaling
23. PROTOTYPE CONTENT CHECKLIST
Content	Required Quantity
Playable Fighters	2
Enemy Archetypes	1
Arena	1
Weapons	3
Weapon Light Attacks	6
Weapon Heavy Attacks	3
Basic Movement Animations	5
Defensive Animations	2
Hit Reactions	3
Finishing Animations	2
Hit Effect Categories	6
Game Modes	2
Main Menus	1
Combat HUD	1
Result Screen	1
Currency	1
Upgrade Categories	3

The prototype should prioritize complete and polished interactions over large amounts of unfinished content.

24. FUTURE EXPANSION (NOT REQUIRED FOR FIRST PROTOTYPE)

After the first prototype is stable, the following features can be considered:

Combat Expansion

Additional combo chains.

Weapon-specific special abilities.

Air attacks.

Weapon disarms.

Advanced counterattacks.

Content Expansion

Additional fighters.

Additional enemy types.

Additional arenas.

More weapons.

Character customization.

Game Modes

Survival.

Tournament.

Story campaign.

Challenge mode.

Technical Expansion

Controller support.

Cloud saving.

Online PvP.

Replay system.

Advanced animation blending.

None of these features should delay the first final prototype.

25. FINAL PRODUCTION PRIORITIES

The project must follow this priority order:

Priority	System	Reason
P0	Skeleton and Rigging	Foundation of every character
P0	Movement and Animation	Defines gameplay quality
P0	Combat and Hit Detection	Defines mechanical correctness
P0	Per-Hit Effects	Defines impact and visual identity
P1	Arena Graphics	Creates the atmosphere
P1	Mobile Controls	Required for Android
P1	Enemy AI	Required for playable duels
P2	UI and Progression	Completes the prototype
P2	Android Optimization	Required for final delivery
P3	Additional Content	Future development
25.1 Definition of Done

VEILBREAK's first final prototype is considered complete when:

The player can choose Kael or Ryka.

The player can equip any of the three weapons.

The player can enter the Broken Sanctum.

The player can fight the Veil Guard.

Every weapon has functional light and heavy attacks.

Every attack has properly timed hitboxes.

Blocking and parrying work.

The AI opponent behaves reasonably.

Every major hit type has its own visual and audio response.

Characters have polished skeletal animations.

The game has functional touch controls.

Practice and Duel modes work.

Progress is saved locally.

The game exports and runs on Android.

The project passes its critical gameplay and performance tests.

26. CREATIVE DIRECTION: THE FINAL EXPERIENCE

VEILBREAK should not feel like a technical demo with two characters exchanging damage.

It should feel like a small but carefully crafted fighting game.

A sword should have weight.

An axe should feel dangerous.

A successful parry should feel exceptional.

A character taking a heavy hit should visibly lose balance.

The camera should respond to combat without becoming distracting.

The background should create atmosphere without competing with the fighters.

Most importantly, the player should understand every action through animation, sound and visual feedback.

The defining principle of VEILBREAK is simple: every weapon strike must feel deliberate, every movement must have weight, and every successful hit must leave an impression.

The first prototype should prove these three things before the team expands the game.

END OF GAME DESIGN DOCUMENT

Project: VEILBREAK
Engine: Godot 4.7.1
Platform: Android
Development Structure: Six parallel AI work packages + one human technical director
Initial Deliverable: A polished, fully playable 2D weapon-fighting prototype.

Recommended implementation order

Although six assistants can work in parallel, I recommend making one decision mandatory before they start: Package 1 must publish the final fighter scene and skeleton contract first. Packages 3 and 4 can build against that contract, but should not independently invent bone names, weapon sockets, or animation events.

That single coordination point will prevent a large amount of integration rework.

The next useful step would be turning this GDD into six separate, detailed AI-agent task briefs, each containing its exact files, dependencies, deliverables, and tests.

