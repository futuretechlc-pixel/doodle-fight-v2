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

