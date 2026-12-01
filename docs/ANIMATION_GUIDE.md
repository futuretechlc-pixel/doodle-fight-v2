# ANIMATION_GUIDE.md — VEILBREAK fighter animation (Package 1)

**Contract:** `docs/FIGHTER_CONTRACT.md` (authoritative). This guide
documents how the animation system is implemented and used. Engine:
Godot 4.7.2 (target 4.7.x). All animations are authored at 12 FPS pose
sampling; Godot evaluates them at the normal 60 FPS game rate.

## Where the clips live

- **Data (editable source of truth):**
  `scripts/fighter/fighter_animation_data.gd` — `Anim` name constants,
  the `CLIPS` table (durations + pose keys) and the attack phase windows.
- **Builder:** `scripts/fighter/fighter_animation_builder.gd` — turns the
  data into `AnimationPlayer` clips at runtime, deterministically. The
  same data always produces the same clips.
- **Player:** one `AnimationPlayer` per fighter, at
  `FighterRoot/AnimationPlayer`. Clips are built in
  `FighterController._ready()`.

## Clip table (durations from contract §12)

| Animation | Frames | Duration | Loops |
|---|---|---|---|
| `idle` | 24 | 2.00 s | yes |
| `walk` | 12 | 1.00 s | yes |
| `run` | 12 | 1.00 s | yes |
| `jump_start` | 4 | 0.33 s | no |
| `jump_air` | 4 | 0.33 s | yes |
| `jump_land` | 4 | 0.33 s | no |
| `crouch` | 6 | 0.50 s | no |
| `crouch_idle` | 12 | 1.00 s | yes |
| `block_start` | 4 | 0.33 s | no |
| `block_loop` | 4 | 0.33 s | yes |
| `parry` | 8 | 0.67 s | no |
| `hit_light` | 8 | 0.67 s | no |
| `hit_heavy` | 12 | 1.00 s | no |
| `knockback` | 10 | 0.83 s | no |
| `grounded` | 8 | 0.67 s | no |
| `get_up` | 12 | 1.00 s | no |
| `death` | 18 | 1.50 s | no |
| `victory` | 24 | 2.00 s | no |
| `vesper_light_1` | 9 | 0.75 s | no |
| `vesper_light_2` | 10 | 0.83 s | no |
| `vesper_heavy` | 16 | 1.33 s | no |
| `twin_light_1` | 7 | 0.58 s | no |
| `twin_light_2` | 7 | 0.58 s | no |
| `twin_heavy` | 12 | 1.00 s | no |
| `reaver_light` | 11 | 0.92 s | no |
| `reaver_heavy` | 18 | 1.50 s | no |

### Exact frame allocations (contract §12)

- **Jump (12 reference frames total):** `jump_start` 4 frames (crouch
  and push off), `jump_air` 4 frames (tucked, loops while airborne),
  `jump_land` 4 frames (deep crouch, recover to guard).
- **Block (8 reference frames total):** `block_start` 4 frames (arms
  rise into guard), `block_loop` 4 frames (held guard, loops).

### Attack phase timing

`vesper_light_1` is pinned: anticipation 0.00–0.20 s, active 0.20–0.35 s,
recovery 0.35–0.75 s. Every other attack uses the same proportional
windows: first ~27% anticipation, next ~20% active, remainder recovery.
Package 3 defines the final markers.

## Rotation sign convention

Pose keys are **rotation deltas in radians, applied on top of each
bone's rest pose**. Positive rotation:

- swings a limb **backward** (arms and legs hang down at rest, so a
  positive delta moves the tip toward the fighter's back);
- leans the **spine and head forward**.

Negative rotation swings a limb forward / raises it. An arm raised
overhead is about **−2.6 rad** from its hanging rest pose.

## How poses are authored

Each clip in `CLIPS` is a list of keys: `{"t": time, "rot": {bone:
radians}, "pos": {bone: Vector2}}`. Bones not listed in a key keep
their previous pose. The builder inserts the rest pose at t=0 when the
first key is later, and holds the last pose to the clip end. `"pos"` is
optional and only used for the small pelvis bob in walk/run.

To add or change an animation: add its name to `Anim`, add its entry to
`CLIPS` (duration + keys), and the builder picks it up. Never edit a
built clip by hand — the builder rebuilds from the data every time.

## Animation events (contract §13)

Every attack clip carries a method-call track on `FighterController`
that fires these methods at the phase boundaries:

```
attack_started, hitbox_enable, hitbox_disable, trail_enable,
trail_disable, sound_whoosh, attack_recovery, attack_finished
```

Each method emits the fighter-local signal of the same name.
Package 3 consumes the hitbox/attack signals; Package 4 consumes the
trail/sound signals. **No damage calculation lives in any track.**

## Playing animations

Play only through `FighterController.play_animation(name)`: it validates
the name against the clip table and returns `false` for unknown names
instead of failing silently. There is no silent fallback to an unrelated
attack. Attacks go through `try_attack(name)`, which asks the state
machine (attacks never interrupt an attack, a hit, a knockback, or
death). Other packages must use the `Anim.*` constants, never string
literals.

## Facing and mirroring (contract §8)

`facing_direction` is 1 (right) or −1 (left). Mirroring scales only
`SkeletonContainer.scale.x`. **Never apply negative scale to
`FighterRoot`** (the physics body) and never mirror the `Combat`
hitboxes by scale — their direction is computed from
`facing_direction`. Turn a fighter only with
`FighterController.face_direction(dir)`.

## Sockets (contract §5, §10)

`get_socket("WeaponSocket_R" | "WeaponSocket_L" |
"WeaponSocket_SecondaryGrip")` returns the socket; attach with
`attach_weapon(node)`, detach with `detach_weapon()`, switch the
weapon's draw order with `set_front(true/false)` (front z 7, rear
z −8). Sockets follow their hand bone every frame; never attach a
weapon to a fixed coordinate or parent it to a bone directly.

## Standing height note

The vertical chain from the spec'd part lengths (thigh 43 + shin 38 +
lower spine 35 + upper spine 36 + neck 9 + head 28) sums to **189 px**,
so the rest-pose standing height is 189 px. The 210 px figure in the
GDD is the nominal gameplay-scale height including stance and the
forward foot. Proportions follow the contract table exactly.

## Body collision shape (implementation detail)

The contract tree does not list a body shape, but a `CharacterBody2D`
needs one to stand on the arena floor, so the base scene adds
`BodyShape` (capsule, 170 × 56 px) on body layer 1 (player) / 2
(enemy). The hurtbox (layers 3/4) and hitboxes (layers 5/6) are
separate `Area2D` nodes; hitboxes are disabled by default and only
open on the `hitbox_enable` event.

## Running the tests

Headless validation (from the project root, Godot 4.7.x binary):

```
godot --headless --path . -s tests/animation/validate_fighter.gd
```

It instantiates all three fighters and checks: every required bone
exists with no duplicates, thighs are children of `root` (contract
§1.1), all three sockets exist and follow their bones, every required
animation exists with the right duration, every sprite has a texture,
facing works in both directions, weapon attachment holds during `idle`
and `reaver_heavy`, and `vesper_light_1` carries all eight event
methods. Exit code 0 means all checks passed.

Visual test scene: open `tests/animation/animation_test.tscn` and run
it. Pick a fighter, pick an animation, play/pause; the panel lists the
20 bone names, the three socket positions (live), and a test weapon can
be attached to `WeaponSocket_R`. Physics is off in this scene so the
fighter stands still while clips play.
