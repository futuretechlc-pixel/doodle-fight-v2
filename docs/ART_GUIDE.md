# VEILBREAK Art Guide — Package 2 (Graphics, Art Direction & Arena)

## 1. Purpose and Scope
This document defines the visual standards, asset pipelines, shader rules, arena composition, and mobile performance budgets for **VEILBREAK** in **Godot 4.7.2** (2D, `1280x720` logical viewport, landscape, 60 FPS target, Android-first, `mobile` / `gl_compatibility`).

Package 2 owns:
- `scenes/arenas/`
- `assets/backgrounds/`
- `assets/arena/`
- `shaders/`
- `docs/ART_GUIDE.md`
- `tests/performance/graphics/`

Package 2 does not modify Package 1 fighter skeleton files or Package 3 combat logic. Temporary silhouettes may be used in arena and test scenes until Package 1 fighter scenes are integrated.

---

## 2. Shared Color Palette
All artwork, shaders, lights, and UI accents must adhere strictly to the shared palette. Do not introduce unrelated bright colors without approval from the human technical director.

| Role | Hex | Usage Notes |
| --- | --- | --- |
| Main Silhouette | `#090B13` | Primary fighter bodies, foreground/midground dark silhouettes, combat floor core |
| Secondary Shadow | `#171C2B` | Secondary depth forms, beveled stone faces, shadow volumes |
| Background Dark | `#101727` | Deep sky/abyss base, distant recessed ruin planes |
| Background Blue | `#25344D` | Atmospheric depth gradients, distant ridges, architectural haze |
| Cyan Energy | `#42E9FF` | Kael energy accents, sanctum energy streams, selected runes/fissures |
| Amber Energy | `#FFB547` | Ryka energy accents, warm sanctum accents/highlights |
| Enemy Red | `#FF465C` | Veil Guard energy accents, hostile sanctum danger/pulse cues |
| Impact White | `#F4F7FF` | Hit flash peak, lightning flashes, bright rim/spark cores |
| UI Main | `#E5EAF2` | Primary HUD/readout labels and high-contrast text |
| UI Secondary | `#8491A8` | Secondary captions, subtle borders, inactive labels |

---

## 3. Character Contrast and Readability
Fighters and their weapons are the primary focal point at all times.

- **Figure-ground separation:** Keep fighters (`#090B13` with `#171C2B` shadow depth and subtle rim light) clearly separable from background layers (`#101727` and `#25344D`).
- **Midground/background restraint:** Avoid high-contrast `#090B13` shapes with sharp internal detail directly behind active fighter silhouettes at eye/torso/weapon height.
- **Weapon & accent clarity:** Keep weapon silhouettes clean and distinct (Vesper Blade, Twin Fangs, Iron Reaver). Use `#42E9FF`, `#FFB547`, `#FF465C`, and `#F4F7FF` purposefully so attacks, parries, and stances read immediately at 60 FPS on mobile screens.
- **Foreground non-occlusion:** Foreground elements (Layer 4) must frame the arena and abyss without blocking the main fighting lane or obscuring fighter readouts/hitboxes.

---

## 4. Asset Pipeline, Texture Filtering, and Resolution Guidelines
- **Original text-based assets only:** Create static visual art as clean, original SVG files (`assets/backgrounds/*.svg`, `assets/arena/*.svg`) imported natively by Godot 4.7.2, and animate dynamic behavior via GDScript and `.gdshader` files. Do not use external downloads, paid tools, or binary image blobs.
- **Reference scale:** Author character-scale proportions around the `210 px` reference height at `540p` scale (`1280x720` logical viewport). Design arena floor and props so the combat lane sits comfortably centered across `16:9`, `19.5:9`, and `20:9` aspect ratios with `canvas_items` stretch mode and `expand` aspect.
- **Texture filtering & mipmaps:** Use crisp filtering/import settings appropriate for 2D vector-imported art and sprites; enable mipmaps only when needed to prevent shimmer during camera zoom-out without inflating texture memory past budget.

---

## 5. Six-Layer Parallax & Broken Sanctum Arena
The arena depicts **Broken Sanctum**: a ruined ceremonial structure suspended above a dark abyss, featuring broken stone pillars, distant towers, floating fragments, faint energy streams, distant lightning, wind-driven dust, and glowing floor cracks.

### Parallax Layers
Implement at least five layers, using six layers as the target layout:

| Layer | Content | Scroll Factor |
| --- | --- | --- |
| 0 | Distant Sky | `0.05` |
| 1 | Mountains and Distant Structures | `0.15` |
| 2 | Large Ruined Architecture | `0.30` |
| 3 | Midground Pillars | `0.55` |
| 4 | Foreground Decorations | `0.85` |
| 5 | Combat Floor | `1.00` |

### Camera & Aspect Ratio Rules
- The arena must remain visually coherent and free of exposed void/empty edges when the camera is centered, pans left or right within arena bounds, zooms in, or zooms out.
- Keep the combat floor and fighter staging centered horizontally and grounded cleanly along the combat floor plane.
- Verify framing across `16:9` (1280x720), `19.5:9` (tall mobile), and `20:9` (ultra-tall mobile) aspect ratios.

---

## 6. Shader Conventions and Required Uniforms
Create and maintain these four shaders under `shaders/`:
- `shaders/silhouette.gdshader`
- `shaders/rim_light.gdshader`
- `shaders/damage_flash.gdshader`
- `shaders/energy_distortion.gdshader`

### Required Uniform Names
All shaders in Package 2 must expose the required contract parameters consistently where applicable (using clean defaults so each shader works standalone and when driven by scripts):
- `silhouette_color` (`vec4`)
- `rim_color` (`vec4`)
- `rim_strength` (`float`)
- `rim_width` (`float`)
- `shadow_opacity` (`float`)
- `damage_flash` (`float`)
- `flash_color` (`vec4`)
- `flash_strength` (`float`)
- `energy_intensity` (`float`)

### Shader Behavior Rules
- **Alpha preservation:** `rim_light.gdshader` and `silhouette.gdshader` must preserve transparent sprite edges (`ALPHA` / `COLOR.a`) without creating rectangular quad artifacts.
- **Impact flash:** `damage_flash.gdshader` must support crisp short impact flashes (including `#F4F7FF` white flashes) controlled cleanly by `damage_flash` and `flash_strength`.
- **Energy & distortion:** `energy_distortion.gdshader` must animate energy streams, floor cracks, and subtle atmospheric shimmer smoothly at `energy_intensity` without heavy multi-pass screen sampling.

---

## 7. Lighting and Atmosphere Rules
- **CanvasModulate:** Use a single `CanvasModulate` to unify ambient scene tinting with the dark/blue sanctum palette.
- **Dynamic light cap:** Keep active `PointLight2D` nodes at **4 or fewer** (`<= 4`) in active gameplay to protect mobile GPU frame times.
- **Selective occluders:** Use `LightOccluder2D` selectively only where shadow casting adds clear depth without unnecessary polygon overhead.
- **Atmosphere & lightning:** Drive distant lightning pulses, animated background gradients, faint energy streams, and sparse wind-driven dust particles with lightweight shaders/particles so visual motion never clutters combat or drops FPS.

---

## 8. Android Performance Targets and Verification
- **Target Frame Rate:** `60 FPS` on Android (`physics_ticks_per_second = 60`).
- **Active Dynamic Lights:** `<= 4` maximum.
- **Texture Memory:** Within overall `120 MB` prototype texture budget (keep arena textures compact and reusable).
- **Draw Calls & Frame Time:** Minimize arena draw calls via grouped layers/meshes/SVGs and keep frame times well inside a `16.67 ms` (`60 FPS`) budget.
- **Overall Prototype Budgets:** Texture memory `< 120 MB`, APK preferably `< 150 MB`, typical combat RAM `< 350 MB`, arena load time `< 3 s` on target device.
- **Verification Suite:** `tests/performance/graphics/arena_graphics_audit.gd` validates scene loading, texture/shader references, light count (`<= 4`), parallax behavior, camera zoom/pan bounds, multi-aspect-ratio framing, and performance counters.
