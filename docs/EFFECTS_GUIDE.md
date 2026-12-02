# VEILBREAK — Effects Guide (Package 4: Visual Effects and Audio)

Hit feedback for every resolved attack: hit-stop, slow motion, camera shake
and zoom, slash trails, impact particles, flashes and sound. Presentation
only — nothing here changes health, stamina or positions.

Godot 4.7.2, GDScript, 2D, `gl_compatibility`. Source of truth for the
numbers: `COMBAT-CONTRACT.md` §3.3 and GDD §7 / §13.

## 1. What is where

| Path | Contents |
|---|---|
| `scenes/effects/combat_effects.tscn` | The effects manager scene (register as the `EffectsManager` autoload) |
| `scenes/effects/impact_effect.tscn` | One pooled impact visual, reused by all six categories |
| `scenes/effects/slash_trail.tscn` | One weapon trail |
| `scenes/effects/effects_demo.tscn` | Preview scene with stand-in fighters (dev tool) |
| `scripts/effects/` | All effect scripts (one class per file) |
| `assets/effects/impact_<category>/` | `HitEffectConfig` resource per category |
| `assets/effects/slash_<colour>/` | `SlashTrailConfig` per energy colour |
| `assets/effects/{weapon_sparks,shadow_splash,energy_ring,dust_ground,defeat_burst}/` | Textures (white, tinted at runtime) |
| `assets/audio/sfx_*/` | Two WAV variants per sound identifier |
| `tests/effects/` | Headless test runner, mocks and a shader fixture |

Manager scene tree:

```
CombatEffects (Node2D, effects_manager.gd)   <- autoload "EffectsManager"
├── HitStop        (TimeScaleController)  only writer of Engine.time_scale
├── CameraEffects  (CameraEffects)        only writer of combat shake / zoom
├── SlashTrails    (Node2D)               one SlashTrail per registered weapon
├── ImpactEffects  (Node2D)               pool of 8 ImpactEffect nodes
├── ScreenFlash    (CanvasLayer, layer 5) full-screen impact flash
├── DamageFlash    (DamageFlash)          drives the target's flash shader
└── CombatAudio    (CombatAudio)          8 pooled AudioStreamPlayers
```

Each `ImpactEffect` contains `ImpactParticles` (sparks), `ShadowParticles`,
`ShadowShards`, `Smoke`, `EnergyRing`, `SlashMark`, `Burst`, `ContactFlash`.

## 2. Integration (for the human integrator)

Package 4 does not edit shared files. Three hook-ups are needed:

1. **Autoload** — in `project.godot`:
   `EffectsManager="*res://scenes/effects/combat_effects.tscn"`.
   If an autoload named `EventBus` exists and has the contract signal
   `attack_connected(attacker, defender, hit_data)`, the manager connects
   to it by itself. Otherwise call `EffectsManager.connect_event_bus(bus)`.
2. **Camera** — whoever owns the arena camera calls
   `EffectsManager.register_camera(camera)` once. Without it the manager
   uses the viewport's current `Camera2D`.
3. **Animation events** — Package 1's event dispatcher forwards events:
   `EffectsManager.handle_animation_event(fighter, event_name)`, and the
   weapon is registered once when equipped:
   `EffectsManager.register_weapon_trail(fighter, tip_node, base_node, weapon_id, trail_set_id)`.

`handle_animation_event` reacts to `trail_enable`, `trail_disable`,
`sound_whoosh` and `attack_finished` (closes a trail an interrupted attack
left open). The other contract events are ignored. No new events, sockets
or bone names are introduced.

**Still open until Packages 1 and 3 publish:** the exact dispatcher
signal/callback of Package 1 and the weapon tip node path are not known
yet, so step 3 is a one-line call on their side rather than an automatic
connection. `HitData` is read by field name only (`hit_type`,
`is_critical`, `hit_position`, `hit_direction`, `attacker`, `defender`,
`weapon_id`), so the real class works without changes here.

### Public API (`EffectsManager`)

| Call | Purpose |
|---|---|
| `feedback(tier, position, direction, defender, accent, category, fatal) -> bool` | **The one entry point for hit/death feedback** (see §3.1) |
| `play_hit(hit_data, defender_override) -> bool` | Full feedback for one resolved hit (adapter over `feedback`) |
| `play_hit_effect(category, position, direction, defender, accent) -> bool` | Same, without a HitData object (adapter over `feedback`) |
| `tier_for_category(category) -> StringName` | Tier a contract category maps to |
| `set_hit_feel_settings(shake_strength, reduced_flashing)` / `reload_hit_feel_settings()` | Hit-feel toggles in memory / from the settings file |
| `play_ground_dust(position)` | Dust puff (landing, knockdown) |
| `register_camera(camera)` | Camera that receives shake / zoom |
| `register_weapon_trail(fighter, tip, base, weapon_id, trail_set_id) -> SlashTrail` | Bind a weapon's trail (Twin Fangs: call once per blade) |
| `unregister_fighter(fighter)` | Drop a fighter's trails (weapon swap) |
| `handle_animation_event(fighter, event_name) -> bool` | Feed an animation event |
| `trail_set_for_color(color) -> StringName` | Map `WeaponData.trail_color` to a trail set |
| `get_hit_config(category) -> HitEffectConfig` | Read a category's values |
| `get_active_particle_count() -> int` | Live particles (budget 120) |
| `reset_all()` | Stop everything and restore time scale and camera |
| signal `hit_effect_played(category, position)` | Emitted after a hit's effects start |

## 3. Hit categories and timing

`HitData.hit_type` selects the category: `light`, `heavy`, `critical`,
`block`, `parry`, `kill`. A `light` or `heavy` hit with `is_critical` set
uses `critical`. Any other value is rejected with an error and plays
nothing.

| Property | Light | Heavy | Critical | Block | Parry | Kill |
|---|---|---|---|---|---|---|
| Hit-stop (60 FPS frames) | 3 | 7 | 10 | 2 | 6 | 12 |
| Shake intensity | 2 px | 6 px | 9 px | 1 px | 4 px | 12 px |
| Shake duration | 0.08 s | 0.16 s | 0.22 s | 0.06 s | 0.13 s | 0.28 s |
| Camera zoom | 1.00 | 1.015 | 1.025 | 1.00 | 1.02 | 1.04 |
| Slow motion | none | 0.90x | 0.65x | none | 0.75x | 0.40x |
| Impact flash | 0.04 s | 0.07 s | 0.10 s | 0.03 s | 0.08 s | 0.12 s |
| Sparks | 4–8 | 10–16 | 16–24 | 4–6 | 12–18 | 20–30 |

These rows are frozen by the contract. `HitEffectLibrary` holds a copy and
reports an error at startup if a `.tres` drifts from it.

### 3.1 Hit-feel tiers and `feedback()` (hit-feel polish pass)

Every hit and death is one tier, and one `feedback(tier, pos)` call plays
that tier's whole bundle: normal hit = `medium`, boss hit and kill =
`large`, `small` is the lightest bundle. `play_hit`, `play_hit_effect` and
the `fighter_defeated` handler are adapters over `feedback()` — nothing
plays hit feedback except through it.

The tier drives the physical extras; the category (when given) picks the
frozen bundle above. A fatal hit plays the kill bundle plus ground dust at
the defender's feet. The death signal fires right after the killing hit in
the same `resolve_hit` call, so `feedback()` dedupes: a kill bundle on the
same fighter within 0.25 s of real time is skipped and only the physical
extras run, so the flash, sound and shake are never doubled.

| Tier | Knockback | Squash | Bundle (no category given) |
|---|---|---|---|
| `small` | none | none | `block` |
| `medium` | 200 px/s | 0.10 | `light` (3-frame stop = 0.05 s) |
| `large` | 380 px/s | 0.20 | `critical` (fatal: `kill`) |

Knockback is a positional slide on the fighter's body (friction 900 px/s²,
so medium settles in ~0.22 s, large in ~0.42 s); squash is a
stretch-and-spring-back on the `SkeletonContainer` only, never the physics
body, and always ends at exactly its rest scale. Both are duck-typed: a
defender without `apply_knockback` or without a `SkeletonContainer`
simply skips that layer.

The defender the combat signal carried is passed through `play_hit`
(`defender_override`): `HitData` only stores `Node2D` defenders, and the
real fighter handle is the `FighterController` (a plain `Node`), so
`HitData.defender` is null in a real duel while the signal has the fighter.
`DuelManager` and `PracticeManager` pass it along for the same reason.

Settings (same `user://veilbreak_settings.cfg` file, `hit_feel` section,
read through `GameSettings`): shake strength 0–100 % scales the shake and
the zoom punch (0 = the camera does not move); reduced flashing drops the
full-screen flash and dims the target flash to 0.35. Deliberately left
out: damage numbers (no HUD number system exists), camera roll, slow-motion
retuning (contract-frozen), and slash-trail wiring (no production code
calls `handle_animation_event` yet — pre-existing integration gap).

Values chosen by Package 4 (not in the contract, free to tune):

| Property | Light | Heavy | Critical | Block | Parry | Kill |
|---|---|---|---|---|---|---|
| Slow-motion length (real s) | – | 0.12 | 0.25 | – | 0.20 | 0.60 |
| Screen flash peak opacity | 0 | 0.06 | 0.14 | 0 | 0.10 | 0.22 |
| Shadow fragments | 3 | 6 | 10 | 0 | 0 | 18 |
| Smoke puffs | 0 | 3 | 0 | 0 | 0 | 8 |
| Energy ring radius | – | – | 90 px | 26 px | 70 px | 130 px |
| Slash mark scale | 0.6 | 1.1 | 1.4 | – | – | 1.6 |
| Ink burst scale | – | 0.45 | 0.55 | – | – | 1.1 |

Order of events for one hit: freeze (hit-stop) → slow motion → normal
speed. Shake, zoom, screen flash and target flash run on the real clock, so
they play through the freeze; particles and trails use game time, so they
hold still during the freeze and continue afterwards.

## 4. Hit-stop and slow motion (`TimeScaleController`)

- Only this node writes `Engine.time_scale`. A second instance disables
  itself with an error.
- Hit-stop sets time scale to 0; slow motion sets it to
  `previous speed × category speed`. The speed in use before the first
  request is restored when the last one ends.
- Timers use `Time.get_ticks_usec()` (real time) and the node processes
  while the tree is paused, so a freeze always ends.
- Overlapping hit-stops keep the longer remaining time (never added
  together). Overlapping slow motions keep the slower speed and the longer
  duration. Slow motion starts counting after the freeze.
- Restored automatically on scene change, when the manager leaves the
  tree, and on `NOTIFICATION_APPLICATION_PAUSED` (app sent to background).
- Safety caps: 0.5 s per hit-stop, 2 s per slow motion.

Other systems must not write `Engine.time_scale` during combat. A pause
menu should use `get_tree().paused`.

## 5. Camera (`CameraEffects`)

- Default zoom 1.0, zoom in at most 1.04, zoom out at most 0.92, shake at
  most 12 px.
- Shake amplitude: `intensity × e^(−3p) × (1 − p)`, `p` = progress 0..1.
- Zoom: 0.05 s in, held for hit-stop + slow motion, 0.22 s back.
- Applied as a removable layer: each frame the previous contribution is
  removed from `Camera2D.offset` / `zoom` and the new one applied, so a
  follow camera can keep moving and nothing accumulates. At the end the
  camera is exactly where its owner left it.
- Priority: a weaker shake or smaller zoom never interrupts a stronger one
  in progress; an equal or stronger one replaces it.

## 6. Slash trails (`SlashTrail`)

Samples the weapon **tip** node every frame in global space (up to 24
points, 3 px minimum spacing).

| Setting | Meaning |
|---|---|
| start / end position | `begin(tip, base)` follows nodes; `play_arc(start, end, bulge)` draws a fixed arc |
| `width` | Line thickness in px |
| `color`, `core_color` | Energy colour and bright leading edge |
| `duration` | Seconds a point stays visible (0.18) |
| `fade_curve` | Opacity over a point's life |
| `weapon_id` | Weapon identity |
| `wide` | Polygon2D sheet between blade base and tip instead of a Line2D |

| Weapon | Geometry | Width |
|---|---|---|
| `vesper_blade` | Line2D | 10 px |
| `twin_fangs` | Line2D (one per blade) | 6 px |
| `iron_reaver` | Polygon2D sheet (needs a base node) | 16 px |

Colour sets: `slash_cyan` `#42E9FF` (Kael), `slash_amber` `#FFB547`
(Ryka), `slash_red` `#FF465C` (Veil Guard).

## 7. Impact particles

Starting values from the brief (Light / Heavy): amount 8 / 20, lifetime
0.25 / 0.45 s, velocity 90 / 180, scale 0.5 / 1.0, gravity 80 / 120,
spread 100° / 150°. Critical, block, parry and kill have their own
resources. All emitters are `CPUParticles2D`, one-shot, additive blending
for sparks and rings, normal blending for ink and smoke.

Spark colour is the attacker's energy colour (registered trail colour →
`WeaponData.trail_color` → Impact White). Block sparks are metallic white.

**Blood-free:** only sparks, black ink splashes, shadow fragments, energy
rings, smoke and an ink burst. No red fluid, no gore assets.

## 8. Flashes

- **Target flash** (`DamageFlash`): sets `flash_color`, switches
  `damage_flash` on, and lowers `flash_strength` from 1 to 0 over the
  category's flash duration on every `ShaderMaterial` under the defender
  that declares `flash_strength`. Sets the optional `flash_invert` for
  critical hits when the shader has it. It never replaces a material. If
  the defender has no such shader the flash is skipped with one warning.
- **Screen flash** (`ScreenFlash`): faint Impact White overlay on canvas
  layer 5. `EffectsManager.screen_flash.enabled = false` turns it off
  (photosensitivity option for the settings screen).

**Shader dependency:** Package 2's `shaders/damage_flash.gdshader` must
declare `damage_flash` (bool or float), `flash_color` (vec4) and
`flash_strength` (float). `tests/effects/fixtures/flash_fixture.gdshader`
is a minimal reference with those uniforms; it is used only by tests and
the preview scene.

## 9. Audio (`CombatAudio`)

Files: `res://assets/audio/<id>/<id>_01.wav`, `_02.wav` — 44.1 kHz, 16-bit
mono. Each play picks a variant different from the previous one and a
random pitch within ±6 %. Eight pooled voices; bus `SFX` if it exists,
otherwise `Master`. `EffectsManager.combat_audio.volume` (0..1) is the
volume hook for the settings screen / `AudioManager`.

| Trigger | Sounds |
|---|---|
| Light hit | `sfx_impact_light` + `sfx_weapon_light` |
| Heavy hit | `sfx_impact_heavy` + `sfx_weapon_heavy` |
| Critical hit | `sfx_impact_critical` + `sfx_weapon_heavy` |
| Block | `sfx_weapon_block` |
| Parry | `sfx_parry` |
| Kill | `sfx_defeat` + `sfx_impact_heavy` |
| `sound_whoosh`, Vesper Blade | `sfx_swing_sword` |
| `sound_whoosh`, Twin Fangs | `sfx_swing_dual` |
| `sound_whoosh`, Iron Reaver | `sfx_swing_heavy` |

Licences: `assets/audio/LICENSES.md` (everything is generated by scripts
in this repository; no third-party assets).

## 10. Performance limits

- At most 120 live particles. One kill uses up to 56 (30 sparks + 18
  shadow + 8 smoke). When a new hit would exceed the budget, the oldest
  playing impacts are stopped first.
- 8 impact nodes and 8 audio voices are created once; no nodes are created
  per hit. One trail node per registered weapon.
- No dynamic lights. No per-frame node allocation.
- Not yet measured on an Android device (see Known limits).

## 11. Tests

```
godot --headless --path . --import
godot --headless --path . res://tests/effects/effects_test_runner.tscn
```

Exit code 0 = all checks passed. Covers the 14 tests in the brief plus
slow motion, app pause, the single-writer guard, the damage flash shader
parameters, the EventBus path and weapon swap. Three error/warning lines
in the output are deliberate and announced in the log.

Preview: run `res://scenes/effects/effects_demo.tscn`; keys 1–6 play the
categories, W changes weapon and colour, a tap cycles.

## 12. Known limits

- Built against mocks: Packages 1 and 3 had not published the fighter
  scene, event dispatcher or `HitData` class when this was written.
- Frame rate and particle cost were not measured on Android hardware.
- Sounds are synthesised placeholders of production format; they were
  generated and validated as files but not auditioned by ear.
- The parry "defensive arc" trail exists as `SlashTrail.play_arc()` but is
  not triggered automatically, because the defender's weapon position is
  not part of `HitData`.
