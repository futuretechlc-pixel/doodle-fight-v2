# Kael rig spec — VEILBREAK (one fighter)

Base: `integration/combined-test` @ `fe6be023` (PR #11 merged — the P4 effect textures are now on the branch).
Engine: Godot 4.7.x, 1280×720, 60 FPS. Source of truth: `docs/FIGHTER_CONTRACT.md` v1.0 (Package 1).
This spec changes no bone names, no node paths, no animation names, no logic.

## Look

Dark silhouette, not a drawing: near-black fill `#090B13` with an inner shadow
`#171C2B` for depth; a thin (2–3 px) cyan `#42E9FF` rim-light edge on the
light-facing side of every part, painted into the sprite. (The `rim_light`
shader, fixed in PR #9, is available for a dynamic edge, but the look must
not depend on it.) Kael: tall athletic, 210 px, cyan scarf, one-handed
Vesper Blade stance. Original work — no Shadow Fight assets, names, or lore.

## 1. Skeleton (Skeleton2D, 20 Bone2D — exact names, no renaming)

```
root
├── pelvis → spine_lower → spine_upper → neck → head
│   └── spine_upper → shoulder_l → upper_arm_l → forearm_l → hand_l
│   └── spine_upper → shoulder_r → upper_arm_r → forearm_r → hand_r
├── thigh_l → shin_l → foot_l
└── thigh_r → shin_r → foot_r
```

Thighs under `root`, not `pelvis` (GDD §4.1) — the hip pivot stays fixed at
the world hip centre, so crouch and knockback rotate the legs without
dragging them through the pelvis.

## 2. Lengths + pivots (px; hip centre at y −81 from the feet; height 210 px)

pelvis (hip centre) → spine_lower 35 → spine_upper 36 → neck 9 → head 28;
shoulder → upper_arm 31 → forearm 28 → hand 13; thigh 43 → shin 38 → foot 22.
Every bone rotates around its real joint (hip, shoulder, elbow, wrist, knee,
ankle). Never pivot at a sprite's centre unless that is the joint.

## 3. Body parts → bones (15 sprites + weapon)

`fighter_base.tscn` already has one Sprite2D per Bone2D (20 nodes); Step 2
only swaps textures. Mapping for Kael:

- head → `head`
- torso → `pelvis` (hips) + `spine_lower` (lower torso) + `spine_upper`
  (upper torso) — three sprites, one visual mass; the `neck` sprite carries
  Kael's cyan scarf band
- upper arm ×2 → `upper_arm_l` / `upper_arm_r` (`shoulder_l`/`shoulder_r`
  carry small shoulder-cap sprites)
- forearm ×2 → `forearm_l` / `forearm_r`
- hand ×2 → `hand_l` / `hand_r`
- upper leg ×2 → `thigh_l` / `thigh_r`
- lower leg ×2 → `shin_l` / `shin_r`
- foot ×2 → `foot_l` / `foot_r`
- weapon → `WeaponSocket_R` (follows `hand_r`), Vesper Blade 256×512,
  grip origin at the socket; `WeaponSocket_L` / `SecondaryGrip` unused for
  Kael's one-handed stance

## 4. Z-order (z_index)

Rear weapon −8, rear foot −7, rear shin −6, rear thigh −5, rear arm −4,
rear shoulder −3, torso 0, neck 1, head 2, front shoulder 3, front arm 4,
front leg 5, front weapon 7, energy effects 10. Front = the side facing
the opponent. The weapon flips front/back during attacks via
`WeaponSocket.set_front()`.

## 5. Sprite rules (Step 2 must meet these)

- Transparent PNG, one per part; same pixel scale across parts; same joint
  position across related parts; overlap at joints so no gaps; clean alpha
  edges; no baked-in shadows.
- Each part drawn with its long axis along X (the factory's convention —
  the existing scaling expects it); bone origin = the joint.
- Canvas caps: head 128×128, torso 256×256, arms/legs 128×256,
  hands/feet 128×128, scarf 256×128. Small files: each under 100 KB,
  total under 1 MB.
- Replaces the `silhouette_factory.gd` runtime-generated textures for
  Kael only (the "drawings"); the factory stays for Ryka / Veil Guard
  until they get art. No node path, bone, or animation changes.

## 6. Wiring (no logic rewrite)

Scene `scenes/fighters/kael.tscn` (inherits `fighter_base.tscn`). Swap each
Sprite2D's texture to the new PNG. Sockets, AnimationPlayer,
`fighter_animation_builder` / `fighter_animation_data`,
`FighterController`, and `FighterStateMachine` untouched. Animation names
and events unchanged (contract §11–§13).
