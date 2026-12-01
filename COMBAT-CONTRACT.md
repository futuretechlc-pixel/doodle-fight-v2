# COMBAT-CONTRACT.md — VEILBREAK (doodle-fight-v2) shared interface

**Source of truth: `docs/VEILBREAK-GDD.md`.** This file is the frozen
interface derived from that GDD (sections cited per rule). Where this file
and the GDD disagree, the GDD wins and this file gets amended. Changing this
contract needs agreement of the slice owners — do not silently drift from it.

**Game:** VEILBREAK — 2D weapon-based fighting, Android first, Godot 4.7.x
(target 4.7.2), GDScript, side view, **landscape 1280×720**, 60 FPS.
World: NARAKH. Characters are living shadows outlined by coloured energy.
Originality (GDD §1.3): the general concept of silhouette-based weapon
combat is allowed, but **no Shadow Fight designs, silhouettes, animations,
backgrounds, sounds, weapons, abilities, logos, UI, story or lore** — every
asset and system is independently created.

## 0. Units and baselines (GDD §6.4, §10.2)

- **Tick rate:** 60 fps fixed (`physics/common/physics_ticks_per_second=60`).
  All frame counts are frames at 60 fps. AnimationPlayer evaluates at 60 FPS;
  authored poses are 12 per second (§5.1).
- **Viewport:** 1280×720 landscape, stretch `canvas_items`, aspect `expand`.
- **Character scale:** 210 px internal height at the 540p base resolution
  (§4.3). Bone lengths in §2.
- **Fighters (GDD §2.2, §10.2):**

  | | Kael | Ryka | Veil Guard (enemy) |
  |---|---|---|---|
  | Role | Balanced swordsman | Fast, aggressive | Standard arena opponent |
  | Max health | 1,000 | 900 | per GDD tuning |
  | Max stamina | 100 | 110 | per GDD tuning |
  | Movement speed | 260 | 290 | medium |
  | Jump velocity | -420 | -440 | — |
  | Light base damage | 100 | 90 | — |
  | Heavy base damage | 180 | 155 | — |
  | Stamina regen | 18/s | 20/s | — |
  | Block stability | 100 | 85 | — |
  | Energy colour | Cyan `#42E9FF` | Amber `#FFB547` | Dark red `#FF465C` |

- **Damage formula (GDD §10.3):** Final = Base × Weapon Multiplier ×
  Attack Multiplier × Critical Multiplier × Defense Multiplier, rounded to
  the nearest integer. Example: Kael, Vesper Blade, heavy, critical:
  100 × 1.0 × 1.8 × 1.5 × 1.0 = 270.
- **Stamina costs (GDD §10.5):** light 12, heavy 25, block contact 8,
  parry attempt 10, jump 0, movement 0. Regen pauses briefly after an
  attack; blocking continuously does not regenerate. At 0 stamina: heavy
  unavailable, block stability drops, light only if ≥ 12 stamina remains.
- **Block (GDD §11.1):** blocked damage = incoming × 0.25.
- **Parry (GDD §11.2):** 0.12 s window. On success: damage negated, parry
  effect, attacker staggered, defender +15 stamina, 0.5 s counterattack
  opportunity. Heavy attacks are harder to parry through timing and
  animation readability, never randomness.
- **Combos (GDD §10.6):** three-hit combinations (Light 1 → Light 2 →
  Heavy Finisher). Combo window 0.35 s after a successful attack; input
  buffering up to 0.15 s before the next attack becomes available.
  Twin Fangs has the strongest combo potential; Iron Reaver is slower
  but heavier.
- **Fighter IDs:** `kael`, `ryka`, `veil_guard`. **Weapon IDs:**
  `vesper_blade`, `twin_fangs`, `iron_reaver`. All lowercase `snake_case`.

## 1. Weapons and attack data (GDD §3, §5.3, §5.4, §5.5)

Exactly three weapons in the prototype (GDD §3.1):

| Weapon | Type | Damage | Speed | Range | Special |
|---|---|---|---|---|---|
| Vesper Blade | Long sword | 100% | Medium | Medium | Balanced |
| Twin Fangs | Dual short blades | 65% per hit | Fast | Short | Combo potential |
| Iron Reaver | Heavy axe | 155% | Slow | Long | Strong impact, guard pressure |

Each weapon is one reusable resource, `WeaponData.gd` (GDD §3.2), stored
at `res://resources/weapons/<weapon_id>.tres` with exactly these fields:

| Property | Type | Example |
|---|---|---|
| `weapon_id` | String | `vesper_blade` |
| `display_name` | String | Vesper Blade |
| `damage_multiplier` | float | 1.0 |
| `attack_speed` | float | 1.0 |
| `reach` | float | 105 |
| `stamina_cost_light` | float | 12 |
| `stamina_cost_heavy` | float | 25 |
| `recovery_multiplier` | float | 1.0 |
| `guard_damage` | float | 15 |
| `weapon_mass` | float | 1.0 |
| `trail_color` | Color | Cyan |
| `hit_effect_type` | String | `slash` |

Animations reference weapon identifiers — weapon behaviour is never
hardcoded into the fighter controller.

Attack animations (GDD §5.3). Each weapon has two main attacks; every
attack has Anticipation → Active → Recovery phases, and the hitbox is
enabled ONLY during the active phase, disabled immediately after.
Example (Vesper Light 1): anticipation 0.00–0.20 s, active 0.20–0.35 s,
recovery 0.35–0.75 s.

| Weapon | Animation | Frames | FPS | Duration |
|---|---|---|---|---|
| Vesper Blade | `vesper_light_1` | 9 | 12 | 0.75 s |
| Vesper Blade | `vesper_light_2` | 10 | 12 | 0.83 s |
| Vesper Blade | `vesper_heavy` | 16 | 12 | 1.33 s |
| Twin Fangs | `twin_light_1` | 7 | 12 | 0.58 s |
| Twin Fangs | `twin_light_2` | 7 | 12 | 0.58 s |
| Twin Fangs | `twin_heavy` | 12 | 12 | 1.00 s |
| Iron Reaver | `reaver_light` | 11 | 12 | 0.92 s |
| Iron Reaver | `reaver_heavy` | 18 | 12 | 1.50 s |

Animation names (GDD §5.4, exact): `idle`, `walk`, `run`, `jump_start`,
`jump_air`, `jump_land`, `crouch`, `crouch_idle`, `block_start`,
`block_loop`, `parry`, `vesper_light_1`, `vesper_light_2`,
`vesper_heavy`, `twin_light_1`, `twin_light_2`, `twin_heavy`,
`reaver_light`, `reaver_heavy`, `hit_light`, `hit_heavy`, `knockback`,
`grounded`, `get_up`, `death`, `victory`. Names stay consistent across
all characters. Where an animation is unavailable for a weapon, the weapon
must NOT silently fall back to an unrelated attack.

Animation events (GDD §5.5, exact marker names): `attack_started`,
`hitbox_enable`, `hitbox_disable`, `trail_enable`, `trail_disable`,
`sound_whoosh`, `attack_recovery`, `attack_finished`. Animation controls
presentation and timing; the combat controller owns combat rules — never
put damage calculations in AnimationPlayer tracks.

Validation rule: weapon resources and attack data are validated at startup
in debug builds. A bad weapon file or a missing attack animation blocks
startup with a loud error — no silent defaults, no silent fallbacks.

## 2. Rig and bone naming (GDD §4 — exact, mandatory)

Fighters are **2D** (`Skeleton2D` + `Bone2D`, `AnimationPlayer`;
`AnimationTree` optional later). Side view, fighter faces **+X**; the
**`root`** bone sits on the ground line. Every character MUST use exactly
these bone identifiers — same spelling, same case — so animation resources
and combat logic are reusable across fighters (GDD §4.2). `_l` = the
character's anatomical left, `_r` = right.

```
root
pelvis
spine_lower
spine_upper
neck
head
shoulder_l
shoulder_r
upper_arm_l
upper_arm_r
forearm_l
forearm_r
hand_l
hand_r
thigh_l
thigh_r
shin_l
shin_r
foot_l
foot_r
```

Hierarchy (GDD §4.1) — exactly this tree, no extra bones in the core chain:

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

- **Pivots and proportions (GDD §4.3):** base height 210 px. Head 28,
  neck 9, spine lower 35, spine upper 36, upper arm 31, forearm 28,
  hand 13, thigh 43, shin 38, foot 22. Every bone rotates around its
  actual joint (pelvis = hip centre, shoulders = shoulder joint, elbows,
  wrists, knees, ankles). Never place a pivot at a sprite's centre unless
  that is the real joint.
- **Sprite separation (GDD §4.4):** one image per body component
  (`head.png`, `neck.png`, `torso_lower.png`, `torso_upper.png`,
  `shoulder_l/r.png`, `upper_arm_l/r.png`, `forearm_l/r.png`,
  `hand_l/r.png`, `thigh_l/r.png`, `shin_l/r.png`, `foot_l/r.png`, plus
  per-character extras like `scarf.png`, `armor_detail.png`), transparent
  backgrounds, consistent pixel scale, same joint position across related
  parts, enough overlap at joints to prevent gaps, clean alpha edges, no
  baked-in shadows. Max working canvas: head 128×128, torso 256×256,
  arms/legs 128×256, hands/feet 128×128, decorative 256×128.
- **Draw order (GDD §4.5, z_index):** rear weapon -8, rear foot -7,
  rear shin -6, rear thigh -5, rear arm -4, rear shoulder -3, torso 0,
  neck 1, head 2, front shoulder 3, front arm 4, front leg 5,
  front weapon 7, energy effects 10. The order may change during an
  attack (e.g. weapon behind the head in wind-up, in front during the
  strike) — use controlled z_index changes, never scene-tree order alone.
- **Mirroring (GDD §4.6):** `facing_direction` (1 / -1); mirror the
  visual rig by scaling `SkeletonContainer.scale.x` — never apply negative
  scale to the whole `FighterRoot`. Collision shapes, weapon sockets and
  hitbox direction are computed from `facing_direction`.
- **Weapon attachment (GDD §4.7):** bone-driven only. `WeaponSocket_R`
  follows `hand_r`, `WeaponSocket_L` follows `hand_l` (bone-attached
  `Marker2D` or equivalent bone-following attachment — never a fixed
  global position). Vesper Blade: handle at `WeaponSocket_R`, origin at
  the grip. Twin Fangs: one blade per socket, the attack controller picks
  the active blade. Iron Reaver: primary at the right socket, left hand
  on a secondary grip marker; both arms in the two-handed animation.
  Weapon source sizes: Vesper 256×512, Twin Fangs 128×256 each,
  Iron Reaver 384×384; every weapon sprite has a clearly marked grip origin.
- **IK (GDD §4.8):** manual bone animation first, limited IK second
  (two-handed grip alignment, ground contact). Never build a fully
  procedural IK combat system for the prototype; IK must never override
  authored attack poses.
- **Character hierarchy (GDD §4.1):** `FighterRoot (CharacterBody2D)` →
  `FighterController`, `FighterStateMachine`, `SkeletonContainer (Node2D)`
  → `Skeleton2D`, `WeaponSockets` (`WeaponSocket_R`, `WeaponSocket_L`),
  `AnimationPlayer`, `AnimationTree` (optional), `Combat` (`Hurtbox`,
  `LightHitbox`, `HeavyHitbox`), `GroundCheck`, `Audio`.
- **Hitboxes and hurtboxes (GDD §10.4):** `Area2D` for both. Main body
  physics collision + head/torso/lower-body hurtboxes + attack hitboxes.
  Collision layers: 1 player body, 2 enemy body, 3 player hurtbox,
  4 enemy hurtbox, 5 player hitbox, 6 enemy hitbox. One attack must not
  hit the same target twice unless explicitly configured; a brief
  damage-lockout window prevents duplicate overlapping hits; friendly
  fire is disabled; damage is validated by the combat manager.

## 3. Communication contracts (GDD §16.3, §18.2, §7, §13)

### 3.1 Combat signals (GDD §16.3 — exact names and arguments)

All modules communicate through these signals, on the `EventBus`
autoload (§4). Argument types are consistent and typed GDScript is used
wherever practical.

| Signal | Arguments | When |
|---|---|---|
| `attack_started` | `(attacker, attack_id)` | An attack begins. |
| `attack_connected` | `(attacker, defender, hit_data)` | An attack connects (`hit_data` is a `HitData`, §3.2). |
| `fighter_damaged` | `(fighter, damage)` | A fighter takes damage. |
| `fighter_blocked` | `(fighter)` | A fighter blocks a hit. |
| `fighter_parried` | `(fighter)` | A fighter parries. |
| `fighter_defeated` | `(fighter)` | A fighter is defeated. |
| `round_finished` | `(winner)` | A round ends. |

### 3.2 Hit data (GDD §18.2 — exact structure)

```gdscript
class_name HitData
extends RefCounted

var attacker: Node2D
var defender: Node2D

var attack_id: StringName
var weapon_id: StringName

var base_damage: float
var damage_multiplier: float

var hit_type: StringName
var is_critical: bool

var hit_position: Vector2
var hit_direction: Vector2
```

### 3.3 Per-hit effects (GDD §7 — the numbers slices build against)

Hit categories: Light, Heavy, Critical, Block, Parry, Kill. All hit-stop
values are 60 FPS frames; shake is max camera offset in px at 1280×720.

| Effect | Light | Heavy | Critical | Block | Parry | Kill |
|---|---|---|---|---|---|---|
| Hit-stop frames | 3 | 7 | 10 | 2 | 6 | 12 |
| Shake intensity | 2 px | 6 px | 9 px | 1 px | 4 px | 12 px |
| Shake duration | 0.08 s | 0.16 s | 0.22 s | 0.06 s | 0.13 s | 0.28 s |
| Camera zoom | 1.00 | 1.015 | 1.025 | 1.00 | 1.02 | 1.04 |
| Slow motion | None | 0.90x | 0.65x | None | 0.75x | 0.40x |
| Impact flash | 0.04 s | 0.07 s | 0.10 s | 0.03 s | 0.08 s | 0.12 s |
| Slash trail | Small | Large | Large + accent | None | Defensive arc | Large |
| Sparks | 4–8 | 10–16 | 16–24 | 4–6 | 12–18 | 20–30 |

Rules: hit-stop is owned by one central manager (real-time timers,
overlapping requests handled, time scale always restored — never stacked
uncontrolled multipliers). Camera shake uses a damped decay curve and
always returns to the original offset. Slash trails follow the weapon tip,
not the fighter root. Effects are blood-free: ink splashes, shadow
fragments, energy rings, coloured sparks, smoke (§7.4). Effects
structure (GDD §7.6): `CombatEffects (Node2D)` → `SlashTrail`,
`ImpactParticles`, `ShadowParticles`, `EnergyRing`, `ScreenFlash`,
`DamageFlash`, `CameraEffects`. Effect code never changes combat state
(HP, stamina, positions) — visual/audio only.

Audio cue identifiers (GDD §7.6): `sfx_weapon_light`,
`sfx_weapon_heavy`, `sfx_impact_light`, `sfx_impact_heavy`,
`sfx_impact_critical`, `sfx_weapon_block`, `sfx_parry`, `sfx_defeat`,
`sfx_swing_sword`, `sfx_swing_heavy`, `sfx_swing_dual`. Randomised pitch
within a small controlled range; never the same pitch every time.

Camera (GDD §13): one manager owns hit-stop, zoom, shake and slow motion.
Default zoom 1.0, max zoom in 1.04, max zoom out 0.92, follow smoothing 6,
shake maximum 12 px. Camera follows the centre point between the fighters.

### 3.4 Input actions (GDD §9)

`move_left`, `move_right`, `jump`, `crouch`, `attack_light`,
`attack_heavy`, `block`. One dedicated input controller translates
touchscreen and keyboard input into the same gameplay commands.
Touch targets ≥ 64×64 dp; buttons support simultaneous touch.

## 4. Folder structure and autoloads (GDD §16.1, §16.2)

The project tree is exactly the GDD's (§16.1). A slice adds files only
under its own folders (§5) plus the shared files the human integrator owns.

```
VEILBREAK/
├── project.godot
├── scenes/
│   ├── main/
│   │   ├── main_menu.tscn
│   │   └── game_root.tscn
│   ├── fighters/
│   │   ├── fighter_base.tscn
│   │   ├── kael.tscn
│   │   ├── ryka.tscn
│   │   └── veil_guard.tscn
│   ├── weapons/
│   │   ├── vesper_blade.tscn
│   │   ├── twin_fangs.tscn
│   │   └── iron_reaver.tscn
│   ├── arenas/
│   │   └── broken_sanctum.tscn
│   ├── ui/
│   │   ├── combat_hud.tscn
│   │   ├── pause_menu.tscn
│   │   └── result_screen.tscn
│   └── effects/
│       ├── impact_light.tscn
│       ├── impact_heavy.tscn
│       ├── impact_parry.tscn
│       └── impact_kill.tscn
├── scripts/
│   ├── core/
│   │   ├── game_manager.gd
│   │   ├── event_bus.gd
│   │   └── save_manager.gd
│   ├── fighter/
│   │   ├── fighter_controller.gd
│   │   ├── fighter_state_machine.gd
│   │   ├── fighter_stats.gd
│   │   ├── fighter_animation.gd
│   │   └── fighter_facing.gd
│   ├── combat/
│   │   ├── combat_manager.gd
│   │   ├── hitbox.gd
│   │   ├── hurtbox.gd
│   │   ├── damage_calculator.gd
│   │   ├── combo_manager.gd
│   │   ├── stamina_manager.gd
│   │   ├── hit_stop_manager.gd
│   │   └── parry_manager.gd
│   ├── weapons/
│   │   ├── weapon_base.gd
│   │   ├── weapon_data.gd
│   │   └── weapon_controller.gd
│   ├── ai/
│   │   ├── enemy_controller.gd
│   │   └── enemy_state_machine.gd
│   ├── effects/
│   │   ├── effects_manager.gd
│   │   ├── camera_effects.gd
│   │   ├── slash_trail.gd
│   │   └── impact_effect.gd
│   └── input/
│       ├── input_manager.gd
│       └── mobile_controls.gd
├── assets/
│   ├── characters/
│   ├── weapons/
│   ├── backgrounds/
│   ├── effects/
│   ├── ui/
│   ├── audio/
│   └── fonts/
├── resources/
│   ├── weapons/
│   ├── fighters/
│   └── effects/
├── shaders/
│   ├── silhouette.gdshader
│   ├── rim_light.gdshader
│   ├── damage_flash.gdshader
│   └── energy_distortion.gdshader
├── tests/
│   ├── combat/
│   ├── animation/
│   ├── ai/
│   └── performance/
└── docs/
    ├── VEILBREAK-GDD.md        # the GDD (stored under this name)
    ├── TECHNICAL_SPEC.md
    ├── ANIMATION_GUIDE.md
    └── ASSET_NAMING.md
```

Autoloads (GDD §16.2 — no more, no fewer, unless the human integrator
agrees): `GameManager` (match state, scene transitions), `EventBus`
(global signals), `SaveManager` (local save data), `AudioManager` (audio
playback and volume), `EffectsManager` (global combat effects),
`InputManager` (unified input handling). Never turn every manager into a
global singleton — fighter-specific logic stays inside the fighter scene.

Naming rules: all files and folders lowercase `snake_case`. Scenes end in
`.tscn`, scripts in `.gd`. No spaces or capitals in any `res://` path.

## 5. Six parallel work packages (GDD §17) and ownership (GDD §18.1)

One human owner (technical director + integration reviewer) and six AI
assistants. Each package has clear boundaries; no assistant modifies
another package's files.

### Package 1 — Character Rigging and Animation (AI Assistant 1)

Scope: reusable `Skeleton2D` hierarchy with the exact bone names (§2);
Kael's, Ryka's and Veil Guard's rigs; weapon sockets; `AnimationPlayer`
tracks; idle, walk, jump, crouch, attacks, block, parry, hit reactions,
knockback, death and victory animations.
Deliverables: reusable fighter base scene, three character scenes, rig
documentation, animation naming documentation, animation validation scene.
Acceptance: all fighters use compatible skeleton naming; weapon
attachments stay stable; all required animations play correctly; no
visible limb separation.

### Package 2 — Graphics and Arena (AI Assistant 2)

Scope: visual direction; the Broken Sanctum arena; background layers and
parallax; silhouette shaders and rim lighting; arena floor; character and
weapon visual assets.
Deliverables: arena scene, background assets, shaders, lighting setup,
visual asset guidelines.
Acceptance: clear fighter visibility; distinct character silhouettes;
consistent visual palette; smooth parallax; acceptable Android performance.

### Package 3 — Combat and Weapon Systems (AI Assistant 3)

Scope: fighter combat states; hitboxes and hurtboxes; damage calculations
(§0 formula); stamina; blocking; parrying; combo handling; the three
weapon definitions; weapon-specific attack timing.
Deliverables: combat manager, damage calculator, weapon resources,
hitbox system, combo manager, combat test scene.
Acceptance: attacks connect correctly; damage values are correct;
blocking and parrying work; no duplicate hits from one attack; each
weapon feels mechanically distinct.

### Package 4 — Visual Effects and Audio (AI Assistant 4)

Scope: hit-stop; camera shake; slash trails; impact particles; energy
rings; shadow splashes; character damage flash; audio integration;
slow motion.
Deliverables: effects manager, six impact categories (§3.3), weapon
trails, shader effects, audio event library.
Acceptance: all hit categories trigger the correct effects; effects are
reusable; no permanent camera offsets; no broken time-scale restoration;
no excessive particle usage.

### Package 5 — AI and Game Flow (AI Assistant 5)

Scope: Veil Guard AI; state machine; distance evaluation; attack
selection; defence decisions; round timer; match flow; victory and
defeat logic; basic reward handling.
Deliverables: Veil Guard AI, duel manager, practice mode, round system,
result screen integration.
Acceptance: enemy behaves predictably; enemy can attack, block and
recover; round completion works; no infinite states; practice mode
remains accessible.

### Package 6 — Android UI, Input and Integration (AI Assistant 6)

Scope: mobile virtual joystick; touch buttons; combat HUD; main menu;
pause menu; results screen; settings; Android project configuration;
integration and testing automation.
Deliverables: mobile input system, UI scenes, main menu, Android export
configuration, integration test checklist.
Acceptance: touch controls work simultaneously; UI adapts to Android
screen sizes; game runs in landscape; no missing assets; Android build
launches successfully.

### Ownership boundaries (GDD §18.1 — exact)

| Package | Allowed main folders |
|---|---|
| 1 | `scenes/fighters`, `assets/characters`, `scripts/fighter` |
| 2 | `scenes/arenas`, `assets/backgrounds`, `shaders` |
| 3 | `scripts/combat`, `scripts/weapons`, `resources/weapons` |
| 4 | `scenes/effects`, `scripts/effects`, `assets/effects` |
| 5 | `scripts/ai`, `scripts/core/game_flow` |
| 6 | `scenes/ui`, `scripts/input`, Android configuration |

Shared files are owned by the human integrator: `project.godot`,
`event_bus.gd`, `game_manager.gd`, `fighter_base.tscn`. An assistant must
not change a shared file without approval.

Shared technical contracts (GDD §18.2 — all six packages agree on these):
fighter scene structure, fighter identifiers, bone names, weapon
identifiers, combat signal names, damage event structure (`HitData`,
§3.2), input action names, scene loading interfaces, effects manager
interface, coordinate and scaling conventions.

Integration rules (GDD §18.3): every package delivers complete source
files, scene files, resource files, required assets, dependency list,
setup instructions, test results and known issues. No incomplete scripts
with large placeholder sections. The human owner integrates each package
in a separate branch or isolated worktree and runs Godot project
validation after every integration.

**Coordination point (GDD closing note): Package 1 must publish the final
fighter scene and skeleton contract FIRST. Packages 3 and 4 build against
that contract and must not independently invent bone names, weapon sockets
or animation events.**

## 6. Prototype scope — and what is NOT in it (GDD §23, §25, §24)

Prototype scope (GDD header + §23 checklist — nothing wider):

- 1 arena: The Broken Sanctum (ruined ceremonial structure above a dark
  abyss; parallax layers 0–5: distant sky 0.05, mountains 0.15, large
  ruined architecture 0.30, midground pillars 0.55, foreground 0.85,
  combat floor 1.00).
- 2 playable fighters: Kael, Ryka.
- 1 enemy archetype: Veil Guard (configurable character using the same
  skeletal framework as the fighters — not a separate animation system).
- 3 weapons: Vesper Blade, Twin Fangs, Iron Reaver.
- 6 weapon light attacks + 3 weapon heavy attacks (per §1 table).
- 2 game modes (GDD §8.2): Practice (no timer, configurable enemy,
  regenerating health, reset button) and Duel (one opponent, best of
  three rounds, 90-second round timer, winner by remaining health on
  time-out, three rounds max). No online multiplayer in the prototype.
- 1 main menu, 1 combat HUD, 1 result screen, 1 currency (Veil Shards:
  victory 100, defeat 35, practice 0, perfect victory +30), 3 upgrade
  categories (max health, stamina regeneration, weapon damage — 3 levels
  each, modest bonuses). Save via `ConfigFile`/JSON in `user://`
  (fighter, weapon, currency, upgrades, unlocks, audio, controls);
  corrupted/missing saves handled gracefully.
- 5 basic movement animations, 2 defensive animations, 3 hit reactions,
  2 finishing animations, 6 hit effect categories.

Definition of done (GDD §25.1, condensed): player can pick Kael or Ryka,
equip any weapon, enter the Broken Sanctum, fight the Veil Guard; every
weapon has working light and heavy attacks with properly timed hitboxes;
blocking and parrying work; the AI behaves reasonably; every major hit
type has its own visual and audio response; characters have polished
skeletal animations; touch controls work; Practice and Duel work;
progress saves locally; the game exports and runs on Android; critical
gameplay and performance tests pass.

NOT in the first prototype (GDD §24): additional combo chains,
weapon-specific specials, air attacks, disarms, advanced counters; extra
fighters, enemies, arenas, weapons; character customisation; survival,
tournament, story campaign, challenge modes; controller support, cloud
saving, online PvP, replay system, advanced animation blending.

## 7. Performance budget and acceptance (GDD §6.8, §21, §22)

Targets on mid-range Android: 60 FPS, frame time under 16.67 ms,
2 active fighters, max 120 active particles, max 4 dynamic lights,
texture memory under 120 MB, prototype APK preferably under 150 MB,
typical combat RAM under 350 MB, input latency under 50 ms, arena load
under 3 s. Low-end Android: 30 FPS fallback. Test on real hardware
(§22): 10- and 15-minute combat sessions, max-particle test, rapid
attack + hit-stop test, repeated scene loading, background/resume,
low-memory simulation where possible; device matrix low-end / mid-range /
high-end / tablet.

Acceptance (GDD §21, condensed): Kael, Ryka and Veil Guard have complete
recognisable silhouettes with consistent rim lighting; arena has ≥ 5
parallax layers; weapons visually distinct; no limb gaps; readable UI;
idle loops smoothly; no foot sliding; jump/crouch work; fighters face
the opponent; knockback, death and victory play once and transition;
weapons stay attached; all three weapons work with distinct light/heavy
attacks; damage correct; hitboxes only during attack windows; block,
parry, stamina and three-hit combos work; AI completes a full duel; no
repeat damage from one attack; all six hit effects trigger at the right
position; camera shake returns; hit-stop restores time scale; slow motion
never permanent; trails follow the weapon; no blood; game installs,
launches, runs landscape, touch responsive (two simultaneous inputs),
no missing resources, no critical script errors, stable 60 FPS target,
no sustained overheating or memory growth in a 15-minute session.
