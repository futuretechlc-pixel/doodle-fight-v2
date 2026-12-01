# Kael sprites (Step 2) — `assets/characters/kael/`

13 transparent PNGs, generated 2026-12-01, verified: transparent corners,
each under 100 KB, total ~213 KB. Style: dark silhouette `#090B13` with inner
shadow `#171C2B`, thin cyan `#42E9FF` rim-light on the light-facing side.
Replaces the `silhouette_factory.gd` runtime textures for Kael only.

Each PNG is tightly cropped to its opaque content (no transparent margins).
That matters: the controller scales by the canvas size (`tw`/`th`), so a
canvas with margins would render the part thinner than the contract width.
A tight canvas makes every part render at its contract width (thigh 26 px,
shin 22 px, torso 48 px, and so on — verified by measurement).

## Files

| File | Canvas (tight) | Bone / use |
|---|---|---|
| `kael_head.png` | 100×128 | `head` — side profile facing right |
| `kael_neck.png` | 128×26 | `neck` — neck + cyan scarf band |
| `kael_torso_upper.png` | 256×168 | `spine_upper` — broad chest capsule |
| `kael_torso_lower.png` | 252×256 | `spine_lower` — broad abdomen capsule |
| `kael_hips.png` | 256×173 | `pelvis` — hip block |
| `kael_shoulder.png` | 128×71 | `shoulder_l` / `shoulder_r` — cap |
| `kael_upper_arm.png` | 256×91 | `upper_arm_l` / `upper_arm_r` |
| `kael_forearm.png` | 256×67 | `forearm_l` / `forearm_r` |
| `kael_hand.png` | 127×67 | `hand_l` / `hand_r` — closed fist |
| `kael_thigh.png` | 256×86 | `thigh_l` / `thigh_r` |
| `kael_shin.png` | 256×68 | `shin_l` / `shin_r` |
| `kael_foot.png` | 126×41 | `foot_l` / `foot_r` — profile, toes right |
| `kael_vesper_blade.png` | 104×511 | `WeaponSocket_R` — Vesper Blade |

## Joint convention (how each sprite is drawn)

- Body parts: long axis along X, joint/pivot at the LEFT edge of the opaque
  content, vertically centred. (Head: joint at the BOTTOM centre. Weapon:
  grip at the BOTTOM centre, blade up.)
- Torso pieces are WIDE capsules (nearly as wide as long) — they must be
  scaled to the bone length, not stretched. The factory scales textures
  onto bones; read `scripts/fighter/fighter_controller.gd` and
  `scripts/fighter/silhouette_factory.gd` for the exact placement/scale
  logic before wiring.
- Left/right limbs share one texture each (same as the factory).

## Delivery note

The GitHub connector CANNOT push binary files (push-files 403s on
binaries; create_or_update_file double-encodes them). These PNGs must
reach the branch via the GitHub web UI (upload to
`assets/characters/kael/`) or a git push from an authenticated machine.
See `kael_sprites.zip` for the 13 files.
