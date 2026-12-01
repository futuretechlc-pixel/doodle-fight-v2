PART III: PACKAGE 2
GRAPHICS, ART DIRECTION AND ARENA

<details>
<summary>Assistant assignment: Graphics and Arena</summary>

1. Goal

Create VEILBREAK's visual identity and the complete Broken Sanctum arena.

Your responsibility is the visual environment, backgrounds, parallax, arena architecture, shaders and supporting graphical assets.

The game must use high-quality silhouette graphics with atmospheric lighting.

2. Branch
ai/package-2-graphics-arena
3. Owned Files and Folders

You exclusively own:

scenes/arenas/
assets/backgrounds/
assets/arena/
shaders/
docs/ART_GUIDE.md
tests/performance/graphics/

Do not modify fighter skeleton files.

Do not modify combat logic.

4. Dependencies

You depend on:

Godot 4.7.2 (target 4.7.x).

Common viewport configuration.

Shared palette.

Fighter reference dimensions.

Character silhouettes from Package 1 when available.

You may use temporary silhouettes while Package 1 is in progress.

Do not edit Package 1's assets or scenes.

5. Visual Direction

The arena is:

BROKEN SANCTUM

A ruined ceremonial structure suspended above a dark abyss.

Required features:

Broken stone pillars.

Distant towers.

Floating fragments.

Faint energy streams.

Distant lightning.

Wind-driven dust.

Glowing floor cracks.

Visual priority:

Fighters remain readable.

Weapons remain readable.

Background supports atmosphere.

Lighting does not obscure combat.

6. Palette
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

Use the palette consistently.

Do not introduce unrelated bright colors without approval.

7. Resolution

Logical viewport:

1280 × 720

Use:

canvas_items
expand

as the intended stretch configuration.

Test composition on:

16:9.

19.5:9.

20:9.

Keep the fighting area visually centered.

Do not assume every Android device has the same aspect ratio.

8. Parallax Requirements

Create at least five background layers, preferably six.

Layer	Content	Scroll Speed
0	Distant Sky	0.05
1	Mountains and Distant Structures	0.15
2	Large Ruined Architecture	0.30
3	Midground Pillars	0.55
4	Foreground Decorations	0.85
5	Combat Floor	1.00

Use Parallax2D or an equivalent Godot 4 implementation.

The arena must look good when:

Camera is centered.

Camera moves left.

Camera moves right.

Camera zooms in.

Camera zooms out.

9. Lighting

Use:

CanvasModulate.

PointLight2D.

LightOccluder2D selectively.

Character rim-light shaders.

Animated background gradients.

Maximum active dynamic lights target: 4.

Do not create an expensive lighting system requiring dozens of dynamic lights.

10. Required Shaders

Create:

shaders/silhouette.gdshader
shaders/rim_light.gdshader
shaders/damage_flash.gdshader
shaders/energy_distortion.gdshader

Required shader parameters:

silhouette_color
rim_color
rim_strength
rim_width
shadow_opacity
damage_flash
flash_color
flash_strength
energy_intensity

The damage flash shader must support a short white impact flash.

The rim-light shader must preserve transparent sprite edges.

11. Step-by-Step Tasks
Step 1: Establish Art Guide

Create:

docs/ART_GUIDE.md

Document:

Palette.

Character contrast requirements.

Texture filtering.

Sprite resolution guidelines.

Shader conventions.

Background composition.

Android performance restrictions.

Step 2: Create Background Assets

Build:

Sky.

Distant mountains.

Distant towers.

Ruined architecture.

Midground pillars.

Foreground fragments.

Use original artwork.

Step 3: Build Arena Floor

Create:

Combat platform.

Cracks.

Edge details.

Background abyss.

Decorative energy features.

The floor must provide a clear ground plane for fighter movement.

Step 4: Implement Parallax

Configure six layers.

Verify scroll factors.

Ensure foreground objects do not obscure combat.

Step 5: Implement Shaders

Create and test the four shaders.

Document shader uniforms.

Step 6: Lighting and Atmosphere

Add controlled lights.

Add subtle atmospheric particles if necessary.

Avoid excessive effects.

Step 7: Android Optimization

Measure:

Draw calls.

Texture memory.

Shader performance.

Light count.

Frame time.

Step 8: Deliver Arena Scene

Create:

scenes/arenas/broken_sanctum.tscn

The scene must be reusable and expose a clear entry point for the game root.

12. Performance Targets
Metric	Target
FPS	60
Active Dynamic Lights	4 maximum
Texture Memory	Within overall 120 MB budget
Arena Draw Calls	Minimize and document
Background Layers	5 minimum, 6 preferred
Loading Time	Under 3 seconds on target device

Overall prototype budgets:

Texture memory: under 120 MB.

Total APK: preferably under 150 MB.

Typical combat RAM: under 350 MB.

13. Tests

Arena loads without errors.

All textures exist.

No missing shader references.

Parallax works.

Camera zoom does not expose empty regions.

Fighters remain readable against all backgrounds.

Rim lighting is visible but not excessive.

No severe performance drop from lighting.

Arena works at different aspect ratios.

14. Acceptance Criteria

One complete Broken Sanctum scene.

Six parallax layers.

Four working shaders.

Consistent palette.

Clear fighter visibility.

No excessive visual clutter.

Stable Android performance.

15. Git Rules

Branch:

ai/package-2-graphics-arena

Suggested commits:

feat(package-2): add broken sanctum background
feat(package-2): implement parallax environment
feat(package-2): add silhouette and rim lighting shaders
feat(package-2): optimize arena rendering
test(package-2): validate arena performance

</details>

