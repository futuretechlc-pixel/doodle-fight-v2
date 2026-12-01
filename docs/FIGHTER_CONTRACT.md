# FIGHTER_CONTRACT.md — VEILBREAK fighter scene contract

**Status:** v1.0 — published by Package 1 (character rigging and animation),
2026-12-01. **Authoritative.** Packages 3 (combat/weapons) and 4
(effects/audio) must build against this document and must not invent bone
names, weapon sockets, animation names, or animation events. Any change to
this contract needs the human owner's approval.

**Sources:** GDD `docs/VEILBREAK-GDD.md` (§4, §5, §7, §10, §16, §18) and
`COMBAT-CONTRACT.md` (§2–§3). Where this contract and the shared brief 00
disagree, this contract states the decision explicitly (see §1).

**Engine:** Godot 4.7.2 (target 4.7.x). **Viewport:** 1280×720 landscape.
**Tick rate:** 60 FPS. All frame counts below are 60 FPS simulation frames
unless an animation table says 12 FPS authored sampling.

---

## 1. Decisions

### 1.1 Thigh hierarchy — thighs attach to `root` (GDD §4.1), NOT to `pelvis`

**Decision:** `thigh_l` and `thigh_r` are children of `root`, exactly as the
GDD §4.1 tree and `COMBAT-CONTRACT.md` §2 define them.

**Deviation note:** shared brief 00 §5.2 shows the thighs under `pelvis`.
That placement is **not** used. Reasons:

- The GDD is the authoritative spec; the brief's hierarchy drawing
  contradicts it, and the scaffold contract already follows the GDD.
- With thighs under `root`, the hip pivot stays fixed to the world-space
  hip centre, so crouch, knockback, and grounded poses rotate the legs
  without dragging them through the pelvis rotation. With thighs under
  `pelvis`, every pelvis sway would double-rotate the legs.
- The human owner (Ahmed) may overrule this and move the thighs under
  `pelvis`; if he does, every animation that keys `thigh_l`/`thigh_r`
  must be re-authored, and Packages 3 and 4 must be told, because the
  bone paths change.

### 1.2 Sockets follow bones through a script, not through bone parenting

The shared contract §5.7 shows a `WeaponSockets` container under
`FighterRoot`. The sockets live there (see §4), and each socket's transform
is synchronised to its hand bone every frame by `weapon_socket.gd`.
This keeps the published tree shape while guaranteeing the socket always
rides its hand, including during two-handed attacks when the left hand
moves to the secondary grip.

### 1.3 No committed PNG sprite files in this package (prototype decision)

Body-part artwork is generated at runtime by
`scripts/fighter/silhouette_factory.gd` (see §9). No `.png` files are
committed under `assets/characters/` for the prototype. The part list,
canvas sizes, pivots, and draw order in this contract are exactly what
hand-drawn art must match later, so Package 2 can replace the generated
textures with real art without changing any node path, bone, or animation.
`assets/characters/README.md` records this decision and the part list.

---

## 2. Bone names (exact — 20 bones, no renaming without owner approval)

```
root, pelvis, spine_lower, spine_upper, neck, head,
shoulder_l, upper_arm_l, forearm_l, hand_l,
shoulder_r, upper_arm_r, forearm_r, hand_r,
thigh_l, shin_l, foot_l,
thigh_r, shin_r, foot_r
```

`_l` is anatomical left, `_r` is anatomical right. No duplicate bone names.
Every fighter (Kael, Ryka, Veil Guard) uses these exact identifiers.

## 3. Bone hierarchy (exact tree — no extra bones in the core chain)

```
root
├── pelvis
│   └── spine_lower
│       └── spine_upper
│           ├── neck
│           │   └── head
│           ├── shoulder_l
│           │   └── upper_arm_l
│           │       └── forearm_l
│           │           └── hand_l
│           └── shoulder_r
│               └── upper_arm_r
│                   └── forearm_r
│                       └── hand_r
├── thigh_l
│   └── shin_l
│       └── foot_l
└── thigh_r
    └── shin_r
        └── foot_r
```

## 4. Proportions and pivots (GDD §4.3)

Base height **210 px** at the 540p gameplay scale. Every bone rotates
around its real joint (pelvis = hip centre; shoulders = shoulder joints;
elbows, wrists, knees, ankles). Never place a pivot at a sprite's centre
unless that is the real joint.

| Part | Length |
|---|---|
| Head | 28 px |
| Neck | 9 px |
| Lower spine | 35 px |
| Upper spine | 36 px |
| Upper arm | 31 px |
| Forearm | 28 px |
| Hand | 13 px |
| Thigh | 43 px |
| Shin | 38 px |
| Foot | 22 px |

Sprite separation (GDD §4.4): one image per body component, transparent
background, consistent pixel scale, same joint position across related
parts, enough overlap at joints to prevent visible gaps, clean alpha
edges, no baked-in shadows. Max working canvas: head 128×128, torso
256×256, arms/legs 128×256, hands/feet 128×128, decorative 256×128.

## 5. Weapon sockets

Every fighter exposes exactly these three socket identifiers:

| Socket | Follows | Purpose |
|---|---|---|
| `WeaponSocket_R` | `hand_r` | Main right-hand weapon |
| `WeaponSocket_L` | `hand_l` | Secondary / left-hand weapon |
| `WeaponSocket_SecondaryGrip` | `hand_l` (offset toward the weapon grip) | Supporting hand for two-handed weapons |

Rules:

- Sockets are bone-driven only. Never attach a weapon to a fixed global
  coordinate.
- `WeaponSocket_SecondaryGrip` exists so the left hand can hold the
  two-handed grip; during two-handed attacks the left hand is animated
  onto the grip, and the socket rides with it.
- Sockets are `Marker2D` nodes under `WeaponSockets` (see §7). Each has
  script `scripts/fighter/weapon_socket.gd`, which copies its target
  bone's global transform every frame and applies its configured offset.
- Access sockets only through `FighterController.get_socket(name)` or the
  published node paths in §7 — never by searching the tree.

## 6. Draw order (z_index — controlled, never scene-tree order alone)

| Element | z_index |
|---|---|
| Rear weapon | -8 |
| Rear foot | -7 |
| Rear shin | -6 |
| Rear thigh | -5 |
| Rear arm | -4 |
| Rear shoulder | -3 |
| Torso | 0 |
| Neck | 1 |
| Head | 2 |
| Front shoulder | 3 |
| Front arm | 4 |
| Front leg | 5 |
| Front weapon | 7 |
| Energy effects | 10 |

"Front" is the side facing the opponent (the fighter's right side when
facing right). The weapon's z_index changes during attacks (behind the
head in wind-up, in front during the strike) via
`WeaponSocket.set_front(is_front)` — see §10.

## 7. Exact fighter scene tree

Base scene: `scenes/fighters/fighter_base.tscn`. Character scenes
(`kael.tscn`, `ryka.tscn`, `veil_guard.tscn`) inherit it and only set
`character_id` plus character-specific overrides. **Ownership note:**
`fighter_base.tscn` is a shared file owned by the human integrator
(GDD §18.1); Package 1 authors its initial version here, and no other
package may modify it without the integrator's approval.

```
FighterRoot (CharacterBody2D)                     # scenes/fighters/fighter_base.tscn
├── FighterController (Node)                      # scripts/fighter/fighter_controller.gd
├── FighterStateMachine (Node)                    # scripts/fighter/fighter_state_machine.gd
├── SkeletonContainer (Node2D)                    # visual rig; mirrored, never the physics body
│   └── Skeleton2D
│       └── root (Bone2D)                         # + full hierarchy from §3
│           ├── pelvis (Bone2D) ...               # each Bone2D has one Sprite2D child (the body part)
│           ├── thigh_l (Bone2D) ...
│           └── thigh_r (Bone2D) ...
├── WeaponSockets (Node2D)
│   ├── WeaponSocket_R (Marker2D)                 # scripts/fighter/weapon_socket.gd, follows hand_r
│   ├── WeaponSocket_L (Marker2D)                 # scripts/fighter/weapon_socket.gd, follows hand_l
│   └── WeaponSocket_SecondaryGrip (Marker2D)     # scripts/fighter/weapon_socket.gd, follows hand_l
├── AnimationPlayer                               # clips built by fighter_animation_builder.gd
├── Combat (Node2D)                               # placeholders; Package 3 owns the logic
│   ├── Hurtbox (Area2D)                          # collision layer 3 (player) / 4 (enemy)
│   ├── LightHitbox (Area2D)                      # collision layer 5 (player) / 6 (enemy), disabled by default
│   └── HeavyHitbox (Area2D)                      # collision layer 5 (player) / 6 (enemy), disabled by default
├── GroundCheck (RayCast2D)
└── Audio (AudioStreamPlayer2D)                   # placeholder; Package 4 owns the sounds
```

Published node paths (from `FighterRoot`):

| What | Path |
|---|---|
| Controller | `FighterController` |
| State machine | `FighterStateMachine` |
| Skeleton | `SkeletonContainer/Skeleton2D` |
| Bone (example) | `SkeletonContainer/Skeleton2D/root/pelvis/spine_lower/spine_upper/neck/head` |
| Right socket | `WeaponSockets/WeaponSocket_R` |
| Left socket | `WeaponSockets/WeaponSocket_L` |
| Secondary grip | `WeaponSockets/WeaponSocket_SecondaryGrip` |
| Animation player | `AnimationPlayer` |
| Hurtbox | `Combat/Hurtbox` |
| Light hitbox | `Combat/LightHitbox` |
| Heavy hitbox | `Combat/HeavyHitbox` |
| Ground check | `GroundCheck` |
| Audio | `Audio` |

Collision layers (GDD §10.4): 1 player body, 2 enemy body, 3 player
hurtbox, 4 enemy hurtbox, 5 player hitbox, 6 enemy hitbox. Hitboxes are
`Area2D`, disabled by default, and are only enabled by the
`hitbox_enable` / `hitbox_disable` animation events. One attack must not
hit the same target twice (Package 3 enforces this with a damage lockout;
this package only provides the nodes).

## 8. Facing direction and mirroring

- `facing_direction` is `1` (facing right) or `-1` (facing left),
  stored on `FighterController`.
- Mirroring is done by scaling `SkeletonContainer.scale.x` to
  `facing_direction`. **Never apply negative scale to `FighterRoot`**
  (the physics body), and never mirror the `Combat` hitboxes by scale —
  their direction is computed from `facing_direction`.
- Weapon sockets and hitbox offsets are computed from
  `facing_direction`, so a weapon attached to `WeaponSocket_R` stays in
  the front hand after a turn.
- `FighterController.face_direction(dir)` is the only way to turn a
  fighter; it updates `SkeletonContainer.scale.x` and emits
  `facing_changed(direction)`.

## 9. Character profiles

| Fighter | `character_id` | Height | Build | Accent | Extras |
|---|---|---|---|---|---|
| Kael | `kael` | 210 px | Tall athletic | Cyan `#42E9FF` | Scarf; one-handed stance |
| Ryka | `ryka` | ~195–210 px | Compact agile | Amber `#FFB547` | Asymmetric armor |
| Veil Guard | `veil_guard` | 210 px (broader) | Heavy, broad shoulders | Red `#FF465C` | Helmet with narrow glowing opening |

Silhouette colours: main silhouette `#090B13`, secondary shadow `#171C2B`.
All three fighters use the same bone identifiers, the same animation
names, and the same event names. All three are compatible with all three
weapons.

## 10. Weapon attachment behaviour

- **Vesper Blade:** handle at `WeaponSocket_R`, origin at the grip.
  One-handed. Weapon source size 256×512; grip origin clearly marked.
- **Twin Fangs:** right blade at `WeaponSocket_R`, left blade at
  `WeaponSocket_L`, independent transforms. The attack controller (P3)
  picks the active blade. Each blade 128×256.
- **Iron Reaver:** primary at `WeaponSocket_R`; the left hand holds
  `WeaponSocket_SecondaryGrip`, and both arms participate in the
  two-handed animation. Weapon source size 384×384.
- Weapon sprites are attached with `WeaponSocket.attach_weapon(node)`;
  detached with `detach_weapon()`. A socket holds at most one weapon.
- During an attack the weapon's z_index switches front/back through
  `WeaponSocket.set_front(is_front)` (rear weapon -8, front weapon 7).
- Weapons are never parented to a bone directly and never positioned by
  fixed global coordinates.

## 11. Animation names (exact — use these identifiers everywhere)

General:

```
idle, walk, run, jump_start, jump_air, jump_land, crouch, crouch_idle,
block_start, block_loop, parry,
hit_light, hit_heavy, knockback, grounded, get_up, death, victory
```

Weapon attacks:

```
vesper_light_1, vesper_light_2, vesper_heavy,
twin_light_1, twin_light_2, twin_heavy,
reaver_light, reaver_heavy
```

## 12. Animation clip table (12 FPS authored pose sampling)

All animations are authored at 12 FPS pose sampling; Godot evaluates
them at the normal 60 FPS game rate. Every clip has anticipation, active
movement, and recovery phases.

| Animation | Frames | Duration |
|---|---|---|
| `idle` | 24 | 2.00 s |
| `walk` | 12 | 1.00 s |
| `run` | 12 | 1.00 s |
| `jump_start` / `jump_air` / `jump_land` | 12 total reference frames | 1.00 s |
| `crouch` | 6 | 0.50 s |
| `crouch_idle` | 12 | 1.00 s |
| `block_start` / `block_loop` | 8 reference frames | 0.67 s |
| `parry` | 8 | 0.67 s |
| `hit_light` | 8 | 0.67 s |
| `hit_heavy` | 12 | 1.00 s |
| `knockback` | 10 | 0.83 s |
| `grounded` | 8 | 0.67 s |
| `get_up` | 12 | 1.00 s |
| `death` | 18 | 1.50 s |
| `victory` | 24 | 2.00 s |
| `vesper_light_1` | 9 | 0.75 s |
| `vesper_light_2` | 10 | 0.83 s |
| `vesper_heavy` | 16 | 1.33 s |
| `twin_light_1` | 7 | 0.58 s |
| `twin_light_2` | 7 | 0.58 s |
| `twin_heavy` | 12 | 1.00 s |
| `reaver_light` | 11 | 0.92 s |
| `reaver_heavy` | 18 | 1.50 s |

Attack phase timing (authoritative for Vesper Light 1; the other attacks
use the same proportional windows until Package 3 defines final markers):

| Attack | Anticipation | Active | Recovery |
|---|---|---|---|
| `vesper_light_1` | 0.00–0.20 s | 0.20–0.35 s | 0.35–0.75 s |
| other attacks | first ~27% | next ~20% | remainder |

The exact clip frame allocations for the jump and block sequences are
documented in `docs/ANIMATION_GUIDE.md`.

## 13. Animation events (exact names — method-call tracks)

```
attack_started, hitbox_enable, hitbox_disable, trail_enable, trail_disable,
sound_whoosh, attack_recovery, attack_finished
```

How they are emitted:

- Every attack clip carries method-call tracks on the `AnimationPlayer`.
  At the phase boundaries the track calls a method on
  `FighterController` (for example `_event_hitbox_enable()`), which emits
  the matching fighter-local signal (`hitbox_enable`, and so on).
- **No damage calculation lives inside animation tracks.** Damage is
  Package 3's job.
- Consumers: Package 3 consumes `attack_started`, `hitbox_enable`,
  `hitbox_disable`, `attack_recovery`, `attack_finished`; Package 4
  consumes `trail_enable`, `trail_disable`, `sound_whoosh`.
- `FighterController` exposes the signals with the exact names above so
  Packages 3 and 4 can connect to a fighter instance without touching
  its `AnimationPlayer`.

## 14. AnimationPlayer access conventions

- One `AnimationPlayer` per fighter, at `FighterRoot/AnimationPlayer`.
- Animation clips are built at runtime by
  `scripts/fighter/fighter_animation_builder.gd` from the declarative
  clip data in `scripts/fighter/fighter_animation_data.gd` (12 FPS
  sampling, bone rotation/position keyframes, event tracks). The data
  file is the editable source of truth for every clip; the builder is
  deterministic, so the same data always produces the same clips.
- Play an animation only through `FighterController.play_animation(name)`:
  it validates the name against the clip table, plays it on the
  `AnimationPlayer`, and returns `false` for unknown names instead of
  failing silently. There is no silent fallback to an unrelated attack.
- Animation names are `StringName` constants in
  `fighter_animation_data.gd` (`Anim.IDLE`, `Anim.VESPER_LIGHT_1`, …).
  Other packages must use those constants, never string literals.
- No `AnimationTree` is used in the prototype (the node is optional per
  the shared contract and is omitted); the state machine drives the
  `AnimationPlayer` directly.

## 15. What Packages 3 and 4 consume (integration notes)

- **Package 3** reads: bone paths (§7), socket paths and
  `get_socket()` (§5, §7), animation names and durations (§11–§12),
  event signals (§13), `facing_direction` (§8), hitbox/hurtbox nodes and
  collision layers (§7). It must not rename bones or sockets, and it must
  not create a second fighter scene.
- **Package 4** reads: event signals (§13), draw order (§6), weapon
  attachment (§10), character palettes (§9). It must not rename events.
- **Package 5** reads: `fighter_state_machine.gd` states and
  `FighterController` movement API; the AI drives the same public methods
  a player input would.
- **Package 6** reads: `FighterController` movement/attack API and the
  animation names, to wire touch controls to the same methods.
- IK: manual bone animation first, limited IK second (two-handed grip
  alignment, ground contact). Never a fully procedural IK combat system
  for the prototype; IK must never override authored attack poses.

## 16. Tests (location: `tests/animation/`)

Automated headless checks in `tests/animation/validate_fighter.gd`
(run with the local Godot binary; see `docs/ANIMATION_GUIDE.md`):

- Every required bone exists; no duplicate bone names.
- All three weapon sockets exist and follow their intended bones.
- Every required animation exists; durations match §12.
- No missing sprite resources (every `Sprite2D` has a texture).
- Facing direction works in both directions.
- Weapon attachment works during `idle` and during `reaver_heavy`.
- Every fighter scene loads without errors.

Visual test scene: `tests/animation/animation_test.tscn` — select a
fighter, select an animation, play/pause, display bone names, display
socket positions, show weapon attachment.

---

*End of contract v1.0. Changes need the human owner's approval.*
