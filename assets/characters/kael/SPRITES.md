# Kael sprites (Step 2) — `assets/characters/kael/`

16 transparent PNGs from a separate artist (2026-12-01), plus 2 torso-split
files derived from the artist's single torso image. Verified: transparent
corners, each under 100 KB, total 358,226 bytes. Style: dark silhouette
`#090B13` with inner shadow `#171C2B`, thin cyan `#42E9FF` rim-light on the
light-facing side, real anatomy (not capsules). Replaces the
`silhouette_factory.gd` runtime textures for Kael only.

The artist's parts are drawn at one consistent scale ("0.5x of source art,
one scale for all parts"), so the controller scales each part UNIFORMLY by
its bone length — no squash or stretch — and the parts stay mutually
proportional. Read `scripts/fighter/fighter_controller.gd`
(`KAEL_BONE`) for the exact placement/scale logic before wiring.

## Files

| File | Canvas | Bone / use |
|---|---|---|
| `kael_head_front.png` | 158×144 | `head` — side profile facing right, spiky hair, jaw, glowing eye, scarf flowing from the neck |
| `kael_torso_front.png` | 149×212 | SOURCE for the torso split below (not loaded by the game directly) |
| `kael_torso_upper.png` | 149×107 | `spine_upper` — top half of the torso (chest, shoulders, scarf) |
| `kael_torso_lower.png` | 149×105 | `spine_lower` — bottom half of the torso (abs, waistband) |
| `kael_pelvis_front.png` | 145×132 | `pelvis` — belt and cloth |
| `kael_upper_arm_front.png` | 140×80 | `upper_arm_r` — includes the shoulder cap |
| `kael_upper_arm_back.png` | 140×80 | `upper_arm_l` — same art, brightened to full front brightness (see note below) |
| `kael_forearm_front.png` | 116×59 | `forearm_r` |
| `kael_forearm_back.png` | 116×59 | `forearm_l` — same art, brightened to full front brightness (see note below) |
| `kael_fist_front.png` | 58×51 | `hand_r` — clenched fist |
| `kael_fist_back.png` | 58×51 | `hand_l` — same art, brightened to full front brightness (see note below) |
| `kael_thigh_front.png` | 197×100 | `thigh_r` |
| `kael_thigh_back.png` | 197×100 | `thigh_l` — same art, brightened to full front brightness (see note below) |
| `kael_shin_front.png` | 167×77 | `shin_r` |
| `kael_shin_back.png` | 167×77 | `shin_l` — same art, brightened to full front brightness (see note below) |
| `kael_boot_front.png` | 116×104 | `foot_r` — boot, toe pointing right |
| `kael_boot_back.png` | 116×104 | `foot_l` — same art, brightened to full front brightness (see note below) |
| `kael_blade_front.png` | 419×59 | `WeaponSocket_R` — Vesper Blade, grip at left end (x~30), tip right |

## Torso split

The torso is ONE image (`kael_torso_front.png`, 149×212) for TWO bones
(`spine_lower` 35 px + `spine_upper` 36 px = 71 px). It is split at the
waist at the 36:35 ratio — row 107 of 212 — into `kael_torso_upper.png`
(149×107) and `kael_torso_lower.png` (149×105). Both halves are scaled by
the same uniform factor, so the torso width stays continuous across the
waist, and each half is stretched 18% past its joint (the controller's
`JOINT_OVERLAP`), so the two halves overlap at the waist and no seam
shows. The split is clean (no source overlap); do not re-split by hand.

## Joint convention (how each sprite is drawn)

- Limbs (`upper_arm`, `forearm`, `thigh`, `shin`): long axis along X,
  joint/pivot at the LEFT-MIDDLE edge of the canvas. The controller centres
  the sprite at half the bone length, so the part spans just past both
  joints and overlaps its neighbours — no gaps.
- Upright parts (`head`, `torso`, `pelvis`, `fist`, `boot`): drawn upright
  as drawn (head faces right, boot toe points right). The controller
  rotates the head/torso/pelvis sprites 90 deg onto the bone (their height
  becomes the bone length); the fist and boot need no rotation (the hand
  bone points down and the foot bone points right).
- Blade: grip at the left end (about x=30), tip to the right. It is
  attached to `WeaponSocket_R` (which follows `hand_r`) with the grip at
  the fist; see the capture script for the render-only attachment. The
  weapon system itself is Package 3's area and is not wired yet.
- There is NO separate neck/scarf or shoulder art: the head carries the
  scarf and the upper arm carries the shoulder cap, so the `neck`,
  `shoulder_l` and `shoulder_r` bone sprites are hidden for Kael (the
  factory covers them when the PNGs are absent).
- `_front` variants go to the `_r` (front) bones, `_back` variants to
  the `_l` (rear) bones. There are no mirrored left/right parts; the rear
  limbs reuse the front art.
- Rear-limb brightness: the artist shipped the `_back` variants darkened
  28% for depth, but in the game's dark arena (the Broken Sanctum
  CanvasModulate) that made the rear arm and rear leg unreadable against
  the background — the pose was correct, the contrast was not. The six
  `_back` PNGs were therefore brightened to full front brightness (a
  brightness correction, not a redraw). The rear/front depth cue is now
  conveyed by z-order and position only, not by brightness.

## Delivery note

The GitHub connector CANNOT push binary files (push-files 403s on
binaries; create_or_update_file double-encodes them). These PNGs must
reach the branch via the GitHub web UI (upload to
`assets/characters/kael/`) or a git push from an authenticated machine.
See `kael_sprites.zip` for the 18 files (16 artist PNGs + 2 torso-split
files). `.import` files are generated by Godot on first open after the
upload; do not hand-write them.
