# VEILBREAK UI and Touch Input Guide

## Scope and integration boundary

This package owns scenes/ui/, scripts/input/, scripts/ui/, assets/ui/, tests/input/, tests/ui/, and this guide. It deliberately does not edit project.godot, fighter/combat/AI/effects files, or Android export configuration.

The project baseline is Godot 4.7.2 (target 4.7.x), GDScript, 2D, 60 FPS, landscape, 1280 × 720 logical pixels. The shared action identifiers are move_left, move_right, jump, crouch, attack_light, attack_heavy, and block.

## Screen inventory

| Scene | Purpose | Public integration surface |
|---|---|---|
| main_menu.tscn | Title, mode choice, fighter and weapon selection | start_requested(mode_id, fighter_id, weapon_id), settings_requested, exit_requested |
| combat_hud.tscn | Player/enemy health, delayed damage bars, stamina, timer, round and touch controls | update_combat_state(...), set_practice_mode(bool), pause_requested |
| pause_menu.tscn | Modal pause actions | resume_requested, restart_requested, settings_requested, menu_requested |
| result_screen.tscn | Victory/defeat, Veil Shards and next actions | show_result(did_win, reward_amount, perfect_bonus), rematch_requested, menu_requested |
| settings_menu.tscn | Audio levels and vibration preference | back_requested, is_vibration_enabled() |

The menu exposes canonical IDs only: fighters kael and ryka; weapons vesper_blade, twin_fangs, and iron_reaver; modes duel and practice. The UI does not own combat statistics, rewards, match state, or scene transitions.

## Visual language

| Element | Color |
|---|---|
| Main text | #E5EAF2 |
| Secondary text | #8491A8 |
| Cyan accent / Kael | #42E9FF |
| Amber accent / Ryka | #FFB547 |
| Enemy accent | #FF465C |
| Main background | #101727 |
| Secondary panel | #171C2B |

Use dark metal surfaces, thin outlines, angular spacing, restrained glow and clear contrast. Keep decorative motion out of the combat HUD. The supplied assets/ui/veilbreak_mark.svg is an original geometric VEILBREAK mark, not a borrowed game logo.

## Layout, anchors and scaling

- All screen roots use full-rect anchors. Menu panels are centered; combat telemetry is anchored to the top edge.
- The intended project stretch is canvas_items / expand, at 1280 × 720. This package does not alter the human-owned project settings.
- Touch-control positions are calculated from the actual expanded viewport. The joystick sits at 19% width / 79% height. Combat buttons sit between 70–93% width and 59–87% height.
- On wider 19.5:9 and 20:9 devices, the expanded viewport exposes more horizontal space; control clusters remain tied to the edges rather than stretching across the playfield.
- Keep essential HUD text within the top safe area. During final integration, apply platform safe-area insets if device testing reveals camera cutout overlap.
- Target aspect checks: 16:9 (1.7778), 19.5:9 (2.1667), and 20:9 (2.2222). The root scenes use anchors rather than fixed screen dimensions.

## Touch behavior

The virtual joystick accepts a finger in the lower-left 43% of the viewport. It applies a configurable radial dead zone (default 0.18), clamps the stick vector to unit length, and smooths output at 18 units/second. Horizontal motion maps to move_left / move_right; downward motion maps to crouch. Touch release returns the stick to neutral.

Four right-side touch targets map directly to the shared actions: block, attack_heavy, attack_light, and jump. Buttons have a 49 px visual radius and accept a 54 px touch radius. Their target is intended to exceed the 64 × 64 dp minimum on normal Android densities; verify physical dp sizing on target devices.

Each touch finger has its own role, so a movement finger and one or more attack fingers can be active together. When the app loses focus, all synthetic touch actions are released. A mouse path is included for desktop preview.

MobileControls creates missing Input Map actions at runtime and adds standard desktop keys only when absent. This avoids modifying the human-owned project.godot; the same Input.is_action_pressed() / fighter input polling API observes both keyboard and touch input.

## HUD data flow

The combat/game-flow layer calls update_combat_state with current/max health for both fighters, stamina, remaining seconds, round number and display names. Health fills tween to the new value immediately. The trailing bar waits exactly 0.25 seconds before catching up. Negative timer values render as an unlimited timer for Practice.

## Selection and game-flow integration

The selection screen draws an original abstract shadow-fighter silhouette and uses the contract accent color for Kael and Ryka. It is a UI preview only, not a substitute for Package 1's production skeletal artwork.

Package 5's game-flow scripts are not present on the main baseline. The UI therefore publishes typed intent signals and does not guess their node paths or invent a second match controller. Connect MainMenu.start_requested to the approved game-flow entry point once Package 5 publishes it. Connect result/reward values from Package 5 to ResultScreen.show_result. The pause menu similarly emits intent; the integration owner owns pausing, restarting and scene changes.

The fighter selection displays the contract statistics: Kael 1000 HP / 100 stamina / 260 speed; Ryka 900 HP / 110 stamina / 290 speed. Weapon cards show the contract damage, speed and range: Vesper 100% / medium / medium; Twin Fangs 65% per hit / fast / short; Iron Reaver 155% / slow / long.

## Settings persistence

SettingsMenu stores master/music/SFX levels and vibration preference in user://veilbreak_settings.cfg. Audio buses are optional: values are applied only if a bus with the corresponding name exists. The vibration preference is persisted and exposed for a future Android vibration adapter; no platform-specific vibration call is made by this UI package.
