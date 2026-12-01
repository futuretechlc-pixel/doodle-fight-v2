# VEILBREAK (Doodle Fight v2)

2D weapon-based fighting game for Android — Godot 4.7.2 (target 4.7.x),
landscape 1280×720, 60 FPS. Cinematic silhouette / stylised dark fantasy:
warriors of living shadow, outlined by coloured energy, fighting with
distinct weapons in the ruined ceremonial arena of the Broken Sanctum.

The old arena game lives in the private repo
`futuretechlc-pixel/doodle-fight`, archived at tag `v0.1.1` — nothing from
it was copied here. Originality rule (GDD §1.3): the general concept of
silhouette-based weapon combat is fine, but no Shadow Fight designs,
silhouettes, animations, backgrounds, sounds, weapons, abilities, logos,
UI, story or lore — every asset and system is independently created.

## Design document

`docs/VEILBREAK-GDD.md` — the full GDD from Ahmed. It governs everything.
`COMBAT-CONTRACT.md` is the frozen shared interface derived from it —
read it before touching combat code.

## Prototype scope (GDD §23 — nothing wider)

- 1 arena: The Broken Sanctum
- 2 playable fighters: Kael (balanced swordsman, cyan), Ryka (fast and
  aggressive, amber)
- 1 enemy archetype: Veil Guard (dark red)
- 3 weapons: Vesper Blade, Twin Fangs, Iron Reaver
- 2 modes: Practice and Duel (best of three, 90-second rounds)

## How work is split (GDD §17–18)

Six parallel packages, one AI assistant each, with the human owner as
technical director and integration reviewer:

1. Character rigging and animation — `scenes/fighters`,
   `assets/characters`, `scripts/fighter`
2. Graphics and arena — `scenes/arenas`, `assets/backgrounds`, `shaders`
3. Combat and weapon systems — `scripts/combat`, `scripts/weapons`,
   `resources/weapons`
4. Visual effects and audio — `scenes/effects`, `scripts/effects`,
   `assets/effects`
5. AI and game flow — `scripts/ai`, `scripts/core/game_flow`
6. Android UI, input and integration — `scenes/ui`, `scripts/input`,
   Android configuration

Shared files (`project.godot`, `event_bus.gd`, `game_manager.gd`,
`fighter_base.tscn`) belong to the human integrator — no assistant changes
them without approval. Package 1 publishes the final fighter scene and
skeleton contract first; packages 3 and 4 build against it.

This scaffold is the `main` baseline. Every slice after this is its own
branch with a pull request. Nothing merges without Ahmed's OK.

## Opening the project

1. Godot 4.7.2 (target 4.7.x).
2. Open `project.godot` in the editor. No gameplay scenes exist yet.
3. Never commit signing material: see `.gitignore` — keystores, keys,
   export presets and build outputs are all excluded.
