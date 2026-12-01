# assets/characters — prototype art decision (Package 1)

## No committed PNGs in the prototype

Body-part artwork is generated at runtime by
`scripts/fighter/silhouette_factory.gd` (see `docs/FIGHTER_CONTRACT.md`
§1.3). No `.png` files are committed under `assets/characters/` for the
prototype. The part list, canvas sizes, pivots and draw order in the
contract are exactly what hand-drawn art must match later.

## Part list (one image per body component)

```
head, neck, torso_lower, torso_upper, shoulder,
upper_arm, forearm, hand, thigh, shin, foot, hips
```

Each part is drawn with a transparent background, a consistent pixel
scale, the joint at the same position across related parts, and enough
overlap at the joints to prevent visible gaps. No baked-in shadows.

## Canvas sizes (contract §4)

| Part | Canvas |
|---|---|
| Head | 128 × 128 |
| Torso (lower / upper / hips) | 256 × 256 |
| Arms and legs | 128 × 256 |
| Hands and feet | 128 × 128 |
| Decorative elements | 256 × 128 |

## Replacing the generated art (Package 2)

To use real hand-drawn art, keep the part names and canvas sizes above,
put the files at `assets/characters/<character_id>/<part>.png`
(`kael`, `ryka`, `veil_guard`), and change
`SilhouetteFactory.texture_for()` to load the file instead of generating
the texture. No node path, bone, socket or animation changes are needed:
the controller scales each sprite onto its bone segment the same way.
