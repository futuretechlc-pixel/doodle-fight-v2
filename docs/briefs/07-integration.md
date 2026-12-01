PART VIII: INTEGRATION AND DELIVERY MANAGEMENT
1. Required Development Sequence

Although development is parallel, certain dependencies must be respected.

Order	Package	Required Action
1	Package 1	Publish fighter contract
2	Package 2	Establish visual foundation
3	Package 3	Build against fighter contract
4	Package 4	Build against fighter and combat contracts
5	Package 5	Integrate AI with combat
6	Package 6	Integrate UI with gameplay and game flow

Packages 2 and 6 can begin independently using mock scenes and data.

Packages 3 and 4 must not finalize their integrations until Package 1 has published the actual contract.

Package 4 must also use Package 3's finalized hit-event structure.

2. Integration Gates
Gate A: Fighter Contract Published

Required:

Fighter scene.

Bone names.

Socket names.

Animation names.

Event names.

Exact node paths.

Human owner approves this contract.

Gate B: Combat Functional

Required:

Movement integration.

Attack execution.

Hitboxes.

Damage.

Stamina.

Block.

Parry.

Gate C: Visual Combat Functional

Required:

Hit-stop.

Shake.

Trails.

Particles.

Damage flash.

Sound.

Gate D: Complete Duel

Required:

AI opponent.

Practice mode.

Duel mode.

Round timer.

Results.

Gate E: Android Playable

Required:

Touch controls.

UI.

Android build.

Device testing.

3. Shared File Change Approval

The following files are controlled by the human owner:

project.godot
scripts/core/game_manager.gd
scripts/core/event_bus.gd
scenes/main/game_root.tscn
scenes/fighters/fighter_base.tscn

Package 1 may create the initial fighter base scene, but subsequent changes to its shared structure must be coordinated.

No other package may edit these files without explicit approval.

If an interface change is necessary:

Explain the problem.

Identify affected packages.

Propose the smallest change.

Wait for owner approval.

Document the change.

Update tests.

4. Integration Test Checklist

Before the final merge, verify:

Test	Required
All fighter scenes load	Yes
All bones exist	Yes
All weapon sockets exist	Yes
All weapon scenes load	Yes
All animations load	Yes
All attacks work	Yes
Hitboxes work	Yes
Damage calculation correct	Yes
Stamina works	Yes
Block works	Yes
Parry works	Yes
Hit-stop works	Yes
Camera shake restores	Yes
Slow motion restores	Yes
All impact effects work	Yes
Veil Guard AI works	Yes
Practice mode works	Yes
Duel mode works	Yes
Touch controls work	Yes
Save system works	Yes
Android export works	Yes
5. Final Prototype Performance Budget
Metric	Target
FPS	60
Frame Time	Under 16.67 ms
Active Fighters	2
Active Particles	Maximum target 120
Dynamic Lights	Maximum target 4
Texture Memory	Under 120 MB
APK Size	Preferably under 150 MB
Combat RAM	Under 350 MB
Input Latency	Under 50 ms
Arena Loading	Under 3 seconds

Test actual Android hardware.

Do not report performance based exclusively on desktop testing.

6. Final Repository Structure

The final project should resemble:

VEILBREAK/
│
├── project.godot
│
├── scenes/
│   ├── main/
│   ├── fighters/
│   ├── weapons/
│   ├── arenas/
│   ├── effects/
│   ├── ui/
│   ├── game_modes/
│   └── results/
│
├── scripts/
│   ├── core/
│   ├── fighter/
│   ├── combat/
│   ├── weapons/
│   ├── ai/
│   ├── effects/
│   ├── input/
│   └── ui/
│
├── assets/
│   ├── characters/
│   ├── weapons/
│   ├── backgrounds/
│   ├── arena/
│   ├── effects/
│   ├── audio/
│   ├── ui/
│   └── fonts/
│
├── resources/
│   ├── fighters/
│   ├── weapons/
│   ├── effects/
│   └── ai/
│
├── shaders/
│
├── tests/
│   ├── animation/
│   ├── combat/
│   ├── effects/
│   ├── ai/
│   ├── input/
│   ├── ui/
│   └── performance/
│
└── docs/
    ├── GDD.md
    ├── FIGHTER_CONTRACT.md
    ├── ANIMATION_GUIDE.md
    ├── ART_GUIDE.md
    ├── COMBAT_SPEC.md
    ├── EFFECTS_GUIDE.md
    ├── AI_BEHAVIOR.md
    ├── UI_GUIDE.md
    └── ANDROID_BUILD.md
7. Final Definition of Done

The first VEILBREAK prototype is complete when:

Kael and Ryka are playable.

Veil Guard is a functional enemy.

All three weapons are implemented.

Each weapon has light and heavy attacks.

All fighters use the shared skeletal contract.

Weapon sockets function correctly.

Idle, movement, attack, defense, hit and death animations work.

All six hit categories have unique effects.

Camera effects restore correctly.

Stamina and combo systems work.

AI respects attack timing and recovery.

Practice mode works.

Duel mode supports three rounds.

Mobile controls work.

UI scales across common Android aspect ratios.

Local progress saves.

Android build installs and launches.

No critical gameplay errors remain.

Performance targets are verified on a reference Android device.

FINAL INSTRUCTIONS TO ALL SIX AI ASSISTANTS

This is a production implementation task, not a design brainstorming exercise.

Do not expand the prototype scope.

Do not add online multiplayer.

Do not introduce additional fighters, weapons, arenas or enemy types.

Do not replace the specified architecture with an unrelated framework.

Do not modify another package's files.

Do not claim incomplete work is complete.

Every function, class and non-obvious block must have a short explanatory comment.

Build modular, testable, maintainable Godot 4.7.2 code.

The human owner is responsible for final integration, artistic approval and release decisions.

The objective is not to build the biggest fighting game possible. The objective is to deliver one small fighting game that looks, moves and feels exceptionally good.

END OF SIX-PACKAGE DEVELOPMENT HANDOFF DOCUMENT

My recommended execution strategy

There is one important improvement I'd make to the actual delegation process: don't launch all six assistants with unrestricted write access simultaneously.

Use this sequence:

Start Package 1 and require its first commit to contain FIGHTER_CONTRACT.md.

Have the human owner approve the contract.

Start Packages 2 and 6 immediately.

Release Packages 3 and 4 against the approved contract.

Release Package 5 against the approved combat interface.

Integrate each branch separately, running Godot validation after each integration.

One additional safeguard: require each assistant to return its exact changed-file list before committing. That makes accidental cross-package modifications much easier to catch.

This should give you a much cleaner six-agent development pipeline without six assistants accidentally building six different versions of the same fighter.

