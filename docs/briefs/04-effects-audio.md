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

