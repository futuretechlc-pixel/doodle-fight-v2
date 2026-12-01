PART VII: PACKAGE 6
MOBILE INPUT, UI AND ANDROID INTEGRATION

<details>
<summary>Assistant assignment: UI and Android</summary>

1. Goal

Create the complete mobile user interface and Android input layer.

You are responsible for:

Virtual joystick.

Touch buttons.

Combat HUD.

Main menu.

Pause menu.

Result screen.

Settings.

Android project configuration.

Input integration.

The final game must be fully playable without a keyboard.

2. Branch
ai/package-6-ui-android
3. Owned Files and Folders

You exclusively own:

scenes/ui/
scripts/input/
scripts/ui/
assets/ui/
docs/UI_GUIDE.md
docs/ANDROID_BUILD.md
tests/input/
tests/ui/

Android configuration files may only be modified when specifically authorized by the human owner.

Do not independently modify project.godot without approval.

Do not modify:

Fighter skeleton.

Combat scripts.

Effects scripts.

Arena scene.

AI scripts.

4. Dependencies

Required:

Shared input action names.

Fighter movement interface.

Combat attack interface.

Game mode flow contract.

Package 5 result and reward signals.

5. Resolution and Orientation

Logical resolution:

1280 × 720

Orientation:

Landscape

Intended stretch configuration:

Mode: canvas_items
Aspect: expand

Validate:

16:9.

19.5:9.

20:9.

6. Input Actions

Use these exact identifiers:

move_left
move_right
jump
crouch
attack_light
attack_heavy
block

Keyboard and touchscreen must map to the same actions.

Do not create a separate combat command system for touchscreen input.

7. Touch Layout

Left side:

Virtual joystick.

Right side:

Light.

Heavy.

Block.

Jump.

Recommended minimum touch target:

64 × 64 dp

The buttons must support simultaneous touch.

Example layout:

┌────────────────────────────────────────────┐
│                                            │
│                                            │
│                                            │
│                                            │
│                                            │
│                                            │
│  JOYSTICK                  [BLOCK]         │
│                            [HEAVY]         │
│                       [LIGHT]     [JUMP]   │
└────────────────────────────────────────────┘

The visual layout may be refined for usability.

8. Required UI Screens
Main Menu

Must contain:

VEILBREAK logo/title.

Play.

Practice.

Fighter selection.

Weapon selection.

Settings.

Exit where supported.

Fighter Selection

Two selectable fighters:

Kael.

Ryka.

Display:

Fighter name.

Basic statistics.

Character preview.

Weapon Selection

Three selectable weapons:

Vesper Blade.

Twin Fangs.

Iron Reaver.

Display:

Name.

Damage.

Speed.

Range.

Description.

Combat HUD

Must display:

Player health.

Enemy health.

Round timer.

Character names.

Current round.

Stamina.

Touch controls.

Pause Menu

Must contain:

Resume.

Restart.

Settings.

Return to menu.

Result Screen

Must display:

Victory or defeat.

Rewards.

Rematch.

Return to menu.

Settings

Must support:

Master volume.

Music volume.

SFX volume.

Control layout adjustment if feasible.

Vibration toggle.

Save settings locally.

9. Visual UI Direction

Palette:

Element	Color
Main UI	#E5EAF2
Secondary UI	#8491A8
Cyan Accent	#42E9FF
Amber Accent	#FFB547
Enemy Red	#FF465C
Dark Background	#101727

Style:

Dark metal.

Angular panels.

Thin borders.

Limited glow.

Large readable touch buttons.

Avoid excessive UI animation during combat.

10. Health Bar Behavior

Health bars must:

Animate damage.

Display current health.

Use a delayed trailing damage bar.

Remain readable during effects.

Delayed bar timing:

0.25 seconds
11. Step-by-Step Tasks
Step 1: Establish UI Guide

Create:

docs/UI_GUIDE.md

Document:

Screen layouts.

Colors.

Anchors.

Scaling.

Input behavior.

Touch targets.

Step 2: Implement Unified Input Mapping

Connect touchscreen controls to the same actions used by keyboard input.

Step 3: Build Virtual Joystick

Requirements:

Configurable dead zone.

Smooth directional output.

Correct touch release.

Multi-touch support.

No stuck input after interruption.

Step 4: Build Attack Buttons

Implement:

Light.

Heavy.

Block.

Jump.

Ensure simultaneous touches work.

Step 5: Build Combat HUD

Connect health, stamina, timer and round signals.

Step 6: Build Menus

Implement all required screens.

Step 7: Integrate Fighter and Weapon Selection

Use existing fighter and weapon identifiers.

Do not create duplicate character definitions.

Step 8: Integrate Game Flow

Consume Package 5's mode and result signals.

Step 9: Implement Settings

Store settings locally.

Step 10: Android Configuration

Document the required:

Android SDK.

OpenJDK.

Export template.

Package identifier.

Landscape orientation.

Permissions.

Do not add unnecessary permissions.

Step 11: Build and Test

Perform an Android export when the required environment is available.

If export cannot be performed, document the exact missing prerequisite.

12. Performance and Usability Targets
Metric	Target
FPS	60
Input Latency	Under 50 ms
Minimum Button Target	64 × 64 dp
Orientation	Landscape
Main Resolution	1280 × 720
Touch Inputs	Simultaneous
Loading Screen	Optional
13. Tests

Joystick moves left.

Joystick moves right.

Joystick dead zone works.

Touch release resets movement.

Light attack works.

Heavy attack works.

Block works.

Jump works.

Two simultaneous touches work.

No stuck buttons after focus loss.

UI works at 16:9.

UI works at 19.5:9.

UI works at 20:9.

Health bars update.

Stamina updates.

Timer updates.

Result screen receives correct reward.

Settings persist after restart.

14. Acceptance Criteria

Fully functional virtual joystick.

Four combat buttons.

Multi-touch support.

Complete combat HUD.

Main menu.

Fighter selection.

Weapon selection.

Pause menu.

Result screen.

Settings.

Correct landscape behavior.

Android export documentation.

No critical UI or input bugs.

15. Git Rules

Branch:

ai/package-6-ui-android

Suggested commits:

feat(package-6): add mobile virtual joystick
feat(package-6): implement combat touch controls
feat(package-6): build combat HUD
feat(package-6): add menu and selection screens
feat(package-6): configure android export documentation
test(package-6): validate touch input and UI scaling

</details>

