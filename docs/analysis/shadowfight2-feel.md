# Shadow Fight 2 — Feel Analysis (original spec, public sources only)

> **What this document is.** An original specification, written in our own
> words, of how Shadow Fight 2 *feels* to play — hit feel, animation timing,
> controls and progression — assembled from public sources only. It is design
> analysis, not a copy of the game: no Shadow Fight files were downloaded,
> decompiled, disassembled, unpacked or inspected, and no Shadow Fight assets,
> names, animations, sounds, weapons, abilities, UI, story or lore are reused
> here or in Doodle Fight. Doodle Fight's own names, characters and systems
> stay entirely separate; where this document suggests a portable feel
> principle, it is phrased in Doodle Fight's own terms.
>
> **Grounding rules.** Every factual claim below cites the public source it
> rests on, using the source numbers in §0. Claims we could *not* ground in
> any public source are labelled **[ASSUMPTION]** and collected in §6 — they
> are design guesses, not facts about Shadow Fight 2. Where two public
> sources disagree, the disagreement is flagged, not resolved (§7).
>
> **Status.** Research note: `~/workspace/rea-install/sf2-research.md`
> (compiled 2026-12-02, 31 sources). This document was written from that
> note; the note itself is not part of the repository.

## 0. Sources

Only the sources actually cited below are listed. "Opened" means the page
text was fetched and read; "Snippet" means the claim comes from a search
result excerpt and is weaker grounding.

### A. Developer / official

1. Nekki, "Designing a Hardcore Game for the Mobile Masses", Game Developer,
   2015-02-13 (updated 2023-12-08) — OPENED.
   <https://staging.gamedeveloper.com/business/designing-a-hardcore-game-for-the-mobile-masses>
2. Shadow Fight 2 — Google Play store page (NEKKI; 4.6, ~16.7M reviews,
   100M+ downloads; "nail-biting mix of RPG and classical Fighting") —
   SNIPPET.
   <https://play.google.com/store/apps/details/%E3%82%B7%E3%83%A3%E3%83%89%E3%82%A6%E3%83%95%E3%82%A1%E3%82%A4%E3%83%882?id=com.nekki.shadowfight&hl=en>
3. Official browser version / guide — SNIPPET.
   <https://www.shadowfight2.com/>
4. Official trailer (YouTube, ID `hVy58hG30zM`) — title/URL only, not
   watched or downloaded.
   <https://www.youtube.com/embed/hVy58hG30zM>
5. Switch launch trailer (YouTube, ID `eZNnk1GVCqA`) — title/URL only.
   <https://www.youtube.com/embed/eZNnk1GVCqA>

### B. Wiki / encyclopedia

6. Shadow Fight Wiki — "Fight Terms" — OPENED.
   <https://shadowfight.fandom.com/wiki/Fight_Terms>
7. Shadow Fight Wiki — "Moves (SF2)" — OPENED.
   <https://shadowfight.fandom.com/wiki/Moves_(SF2)>
8. Shadow Fight Wiki — "Equipment (SF2)" — OPENED.
   <https://shadowfight.fandom.com/wiki/Equipment_(SF2)>
9. Shadow Fight Wiki — "Currencies (SF2)" — OPENED.
   <https://shadowfight.fandom.com/wiki/Currencies_(SF2)>
10. Shadow Fight Wiki — "Modes of Play (SF2)" — OPENED.
    <https://shadowfight.fandom.com/wiki/Modes_of_Play_(SF2)>
11. Wikipedia — "Shadow Fight 2" — SNIPPET.
    <https://en.wikipedia.org/wiki/Shadow_Fight_2>
12. NamuWiki — "Shadow Fight 2" — SNIPPET.
    <https://en.namu.wiki/w/%EC%84%80%EB%8F%84%EC%9A%B0%20%ED%8C%8C%EC%9D%B4%ED%8A%B8%202>

### C. Reviews / press

13. Nintendojo — "Review: Shadow Fight 2 (Switch)", 2018-10-22 — OPENED.
    <https://www.nintendojo.com/reviews/review-shadow-fight-2-switch>
14. Softonic — "Shadow Fight 2" review by Jeremy Milliner (updated
    2026-11-19) — OPENED.
    <https://shadow-fight-2.en.softonic.com/>
15. Pocket Gamer — Shadow Fight 2 hub and news items (Switch launch,
    Special Edition launch, co-op raids) — SNIPPETS.
    <https://www.pocketgamer.com/shadow-fight-2/>
16. Download.it — "Shadow Fight 2" review — SNIPPET.
    <https://shadow-fight-2.en.download.it/>
17. HandDaily Reviews — "Shadow Fight 2 review: energy meter and boss
    tips", 2026-06-29 — SNIPPET.
    <https://reviews.handdaily.com/games/shadow-fight-2/>

### D. Guides / secondary write-ups (fan/SEO content — use with care)

18. ModPlays — "Shadow Fight 2" guide — SNIPPET.
    <https://modplays.com/games/fighting/shadow-fight-2>
19. Xyber Strategy — "Shadow Fight 2 - Complete Guide & Tips" — SNIPPET.
    <https://xyberstrategy.com/shadow-fight-2/>
20. TapTap post by AURA MODDERS — "Shadow Fight 2: The Silhouette
    Masterpiece" — SNIPPET.
    <https://www.taptap.io/post/10563139>
21. Tokenpedia / Paxe.blog / Reviewed.app / Unlimiteds.app — short reviews
    — SNIPPETS.
    <https://new.tokenpedia.com/com.nekki.shadowfight>
    <https://paxe.blog/app/1261834568>
    <https://reviewed.app/game/shadow-fight-2/>
    <https://unlimiteds.app/action/shadow-fight-2.html>

### E. Social gameplay clips (titles/descriptions only — NOT watched/downloaded)

22. Instagram Reel by @i_am__soumadip (2026-09-17) — critical-hit montage;
    summary notes red "CRITICAL!" text pop-ups and fast health-bar drops.
    <https://www.instagram.com/reel/DdZHAwnxfvq/>
23. Facebook group clip (2026-10-07) — summary notes "HEAD HIT!"
    notifications, "BRUTAL!" health label, final blow, screen flashing to
    grayscale.
    <https://www.facebook.com/groups/2374936733027366/permalink/2553529708501400/>
24. Facebook clip (2026-07-22) — summary notes performance labels
    "HARD!" → "BRUTAL!" → "CRAZY!", a 60-second timed round, and 2,029
    total damage shown on a results screen.
    <https://www.facebook.com/groups/895335214454343/permalink/1964555690865618/>

---

## 1. Hit feel

### 1.1 Contact is precise, not zone-based

The developer's own account is the anchor for the whole feel: damage
registers only when the attacking limb or weapon *actually touches the
opponent's silhouette* — "the hit only counts if the attacking hand (or
foot or weapon) actually makes contact with the body of the enemy, and
not just a conditional zone." Other fighters use rectangular low/mid/high
zones and hide the inaccuracy "with big, bright effects"; this game
deliberately does not. [1]

**Portable principle:** hit detection should follow the visible body,
not an invisible box, so a hairline miss reads as a miss and a connect
reads as a connect. The visual and the rule agree.

### 1.2 Stop-frames and slow motion sell the connect

Because contact is precise, the game can "show effective stop-frames of
the hit and slow-motion visuals. This adds an intense contact element to
the fight, letting players see hairline misses or connecting blows up
close." [1] A review adds that the game "slows down slightly to
dramatize the movement when the finishing blow is delivered." [16] A
clip summary describes the final blow flashing the screen to grayscale
before a stylised transition. [23]

**[ASSUMPTION]** — No public source gives the hit-stop duration (frames
or ms), the slow-motion time-scale, or how long either lasts, or whether
they differ by hit type. Any numbers we pick for our own game are our
own tuning, not Shadow Fight 2's. Likewise **[ASSUMPTION]** no source
confirms hit-stop on blocked hits or whiffs — the developer describes
stop-frames only for connecting hits. [1]

### 1.3 Critical hits: on-screen text + knockdown

The wiki: a critical hit deals bonus damage and makes the victim fall to
the ground. [6] Clip summaries corroborate the presentation: red
"CRITICAL!" text pops up and the opponent's health bar drops fast. [22]

**Conflict — do not state either figure as settled fact (§7):** the
developer's 2015 article says any hit has a 10% chance to be critical
and doubles the damage [1]; the current wiki says +50% damage with the
chance unspecified [6]. The 2015 figure likely predates balance changes.

### 1.4 Head hits: bonus damage + on-screen label

Landing a strike on the opponent's head triggers a head hit worth 60%
more damage, per the wiki [6]; reviewers confirm "bonus damage when
your strike connects with your foe's head" [13], and a clip summary
records a "HEAD HIT!" notification appearing on screen [23]. A head hit
also has a small chance to cause a *shock*: the victim is disarmed, falls
to the ground, and fights barehanded for the rest of the round. If a
critical hit and a shock land together, the victim stays standing and is
instead knocked back. [6] That combined case is the only knockback
behaviour any source actually describes.

**[ASSUMPTION]** — No source gives a knockback distance, speed or decay
for any hit. Heavy weapons are only described qualitatively as slow,
high-damage, and likely to knock an enemy down. [19]

### 1.5 Combos and style labels are the feedback loop

A combo counter starts at 3+ unblocked attacks landed "in a short time"
and grows with each further unblocked hit; the highest combo earns bonus
coins at the end of a fight. [6] A separate style rating climbs through
escalating labels as the fighter deals damage with varied moves, and
falls when hits are blocked, the fighter goes passive, or the same moves
are repeated. [6] Clip summaries show the labels escalating live during
a round ("HARD!" → "BRUTAL!" → "CRAZY!"). [24]

Round-end labels are also part of the feedback: first unblocked hit of
a round earns a "First Strike" bonus; winning a round without taking a
hit is "PERFECT"; winning at 10% health or less is "GREAT"; a timeout
loss is "TIME'S UP". [6]

**[ASSUMPTION]** — No source gives the combo window in seconds, any
input-buffer length, or cancel rules. The wiki says only "in a short
time". [6]

### 1.6 Sound: praised, but only in general terms

"Good sound design" is listed as a pro [14]; one review says the impact
sounds "seem to have been taken straight from a Kung Fu film and matches
the style of the game well" [16]; other write-ups say "the hits land
like real thumps" and call the combat "satisfying, tactile" and
"silky-smooth". [21]

**[ASSUMPTION]** — No source names individual hit sounds, their timing
relative to impact, or any audio mixing behaviour. Nothing specific
about sound design can be grounded.

### 1.7 Restrained effects — what the game does NOT do

The developer explicitly contrasts the game with fighters that hide
inaccuracy "with big, bright effects" [1]; a review agrees the
presentation is "relatively restrained compared with fighting games that
fill the screen with bright effects" [21].

**[ASSUMPTION]** — No source mentions screen shake in Shadow Fight 2 at
all (no magnitude, duration or trigger). No source describes hit sparks,
impact particles or hit-flash visuals. No source shows or describes
floating damage numbers popping over a fighter mid-fight; the only
numeric damage display found anywhere is a *post-fight total* on a
results screen (2,029 total damage) [24]. Do not claim this game uses
screen shake, hit sparks, or floating damage numbers — those are our
own design choices if we use them, not something Shadow Fight 2 does.

---

## 2. Animation timing

### 2.1 Deliberately slow and readable

"Most attacks and movements will likely feel pretty slow for most
fighter veterans, but this is done quite intentionally… Most moves are
slow enough that skilled players will be able to reasonably read their
opponent's attacks and react accordingly." [13] Another review: "combat
is extremely slow when compared to fighting games like Tekken and Mortal
Kombat… You have to watch your enemies carefully and plan out your
attacks. Button mashing doesn't work well." [14]

**Portable principle:** slowness is a readability feature, not a flaw.
Attacks telegraph long enough to be read and reacted to; mashing is
punished by the design, not by input complexity.

### 2.2 Commitment and punishable recovery

"Bigger, stronger, and slower moves require more commitment and a grain
of hope that you won't be countered." [13] The official guide tells
players to "punish an opponent's recovery frames" and to "read your
opponent's stance before committing" [3]. A fan write-up puts it
viscerally: "If you miss a heavy [slash], you feel the recovery frames
as your opponent closes in." [20]

**[ASSUMPTION]** — No public source gives windup / active / recovery
frame counts or timings in seconds for any move. Only the qualitative
shape is grounded: slow, deliberate, readable, recovery punishable.

### 2.3 The weapon changes the timing and the geometry

"For every weapon type, these moves vary greatly in geometry and timing,
which is why users have to master the gameplay from scratch with each
new selection… the game isn't about different characters, but rather
different weapon types." Each weapon type has seven attacks. [1]
Reviewers agree: "Different weapons feature different attack strengths
and speeds… you also have access to a universal set of kick attacks
regardless of weapon choice." [13]

**Portable principle:** variety comes from the weapon, not from a
roster. One fighter, many weapons, each with its own timing, reach and
move set — the player re-learns the game per weapon.

### 2.4 Move data exists, but only as base damage and level gates

The wiki lists roughly 40 moves with community-recorded base damage
values (for example a straight punch at 11, an uppercut at 20, a sweep
at 8, a throw at 35, a spinning jump kick at 15) and level gates for the
later ones. [7] These are base values, not frame data, and they are
community-recorded, not developer-published.

### 2.5 Short chains, not long juggles

The combo counter starts at three unblocked attacks "in a short time"
and resets if no hit lands "for a some time" [6]; typical chains are
two-hit sequences [7]. The game is not a juggle fighter.

### 2.6 Movement vocabulary

Walk, dash (double-tap the direction), jump, crouch, flips, rolls and
wall jumps. [18, 7] The move list includes a long step forward (double
forward), a back handspring (double back), front and back flips, forward
and back rolls, and a wall jump. [7]

### 2.7 Round structure

Fights are best-of-three rounds (win 2); boss fights run up to five
rounds (win 3). [10, 11] The round timer is 99 seconds (per a wiki
snippet) [12]; "TIME'S UP" is a loss on timeout unless the fight rule
says otherwise. [6]

### 2.8 Silhouette animation is the readability device

"Characters are entirely silhouettes, but the animations are
semi-realistic and physics-based." [11] The silhouette choice means
"those animations help enhance not just the visual experience, but the
gameplay as well." [13] A review puts it plainly: "Watching a
silhouette wind up a spinning kick… reads more clearly than a lot of
games with faces and textures, and the physics-driven movement gives
every swing weight." [17]

**Portable principle:** a readable silhouette with weighty,
physics-flavoured motion carries the gameplay — the animation *is* the
telegraph.

---

## 3. Controls

### 3.1 Two action buttons + direction = every attack

"All attacks in the game are just the combination of any direction plus
an action button (of which we've boiled it down to just two), and
blocking is done automatically." [1]

### 3.2 Touch layout: joystick left, buttons right

"You control [the fighter] using the virtual joystick on the left side
of the screen, while the buttons on the right are used to perform
punches, kicks, or weapon attacks." [18] Other write-ups agree: "a
joystick for movement on the left and action buttons on the right" [21];
"simple controls — just directions plus two buttons — punch and kick.
Combine the two buttons with various directions on the stick to create
new moves." [14] The fist button is the punch/weapon attack, the foot
button is the kick; the joystick is also the main tool for moving on the
ground and dodging. (Search-result summary of a controls guide.)

### 3.3 Blocking is automatic — there is no block button

Blocking is "done automatically" [1]; the wiki's move list states
"Block — Performed automatically if no other moves are being
performed." [7] Blocking greatly reduces incoming damage (a secondary
wiki summary; the primary wiki page itself only states that blocking is
automatic).

### 3.4 Direction + attack produces the move set

The mapping is systematic: forward + weapon attack is a strong
straight attack; up + weapon is an uppercut-style attack; down + weapon
is a low attack; back + weapon is a spinning attack; forward + kick is
a front kick; back + kick is a back kick; up + kick is a spinning jump
kick; down + kick is a sweep; a close-range forward + weapon attack is
a throw. [7] Ranged gear and magic are separate inputs — on keyboard,
separate keys from punch/kick; on touch, separate buttons. [3] Ranged
weapons unlock after the first story boss; magic unlocks after the
second, and uses a meter that recharges as the fighter deals or takes
damage. [8] Ranged projectiles "cannot be blocked by opponents,
although they can still be avoided by crouching or rolling." [18]

### 3.5 Dodging is movement, not a button

No public source describes a dedicated dodge/evade button. Evasion is
via dash (double-tap direction), jump, crouch/duck, rolls and flips.
[7, 18] Guides say "learn to block. Then learn to parry." [21] — but
**[ASSUMPTION]** no source documents a parry button, a parry timing
window, or a parry-specific animation in this game; "parry" in guides
appears to mean blocking at the right moment or a chance-based skill
effect, not a documented input. Likewise **[ASSUMPTION]** no dedicated
dodge button and no invincibility frames are documented anywhere; a
forum complaint about "3 seconds of invincibility every time they fall
down" is a player complaint about post-knockdown get-up, unverified,
and is not a dodge mechanic.

### 3.6 Touch controls are the known weak point

"Sloppy controls" is listed as a con [14]. "Compared to other
fighters, I did feel [the game] was more prone to misreading my
attempts at certain direction attacks as jumps or dodges." [13] Forum
users agree: "hitting exactly where you want, especially diagonals and
such, on the v-pad can be challenging"; "An unintended jump or missed
combination can undo a good decision." [21]

**Portable principle (and warning):** a two-button + direction scheme
is only as good as its direction reading. Diagonal misreads — an
intended forward attack read as a jump — are the failure mode reviewers
actually hit. Our own touch controls need generous, forgiving direction
zones and must never turn a mistyped diagonal into a jump the player
didn't ask for.

### 3.7 A sparring mode teaches the moves

"These mechanics are as described in the game's Sparring mode." [13]
The sparring mode is the teaching tool on mobile; the Switch version
also has local multiplayer sparring. [10, 13]

---

## 4. Progression

### 4.1 One fighter, no roster — progression is gear

The game "has no roster. Players control one character throughout the
entire game and build that single fighter by upgrading equipment."
(Guide snippet.) The developer: "the game isn't about different
characters, but rather different weapon types." [1]

### 4.2 Story structure: seven acts, one boss each

The game contains seven different provinces (story acts), each with a
main boss [11]: six story bosses, then an interlude, then a final boss
in the seventh act [10, 11, 19]. After the sixth boss, a gauntlet mode
requires fighting all six bosses again in succession before the story
can be closed. [10] Each boss is gated by five bodyguard fights; the
player must beat each bodyguard one-on-one to reach the boss. Bodyguard
fights are best-of-three rounds; boss fights up to five rounds (win
3). Boss fights award premium currency and unlock the next act. [10]

**[ASSUMPTION]** — Boss-specific mechanics in detail (exact durations,
heal rates, summon counts) rest only on fan summaries; only the
qualitative descriptions are grounded (for example, the first boss uses
poison and a smoke bomb — corroborated by a review [13]).

### 4.3 Five equipment slots

Weapon, armor, helm, ranged weapon, magic. [8] Weapons are the main
damage source; armor reduces body damage and raises unarmed (punch /
kick / throw) damage; helms reduce head damage; ranged weapons are
throwable projectiles with unlimited use (except a mine-type weapon
with a cooldown); magic is described as the most powerful attack in
the player's arsenal if upgraded, and uses a rechargeable meter. [8]

### 4.4 Level-gated gear, one weapon per level

"There is a weapon for every level in the game, and at least one or more
weapons are unlocked when the players level up… It cannot be upgraded to
a level greater than the player's." [8] Max level is 52 (guide snippet).
[19]

### 4.5 Upgrades: 3–4 per level, coins or premium currency

Equipment "can be upgraded using either coins or gems up to 3–4 times in
each level (using gems skips the delivery time). A piece of equipment can
be brought to the next level using coins or gems." [8] The wiki's damage
formula is: damage = max(weapon, unarmed) + power, with the defender's
armor subtracted. [8]

Standard items cost coins or premium currency with no initial
enchantment; premium ("super") items cost premium currency, come
pre-enchanted, and scale to the player's level on purchase. [8]

### 4.6 Enchantments and chance-based skills

Enchantments apply to all equipment pieces, cost a crafting currency
(Shadow Orbs), take time based on recipe quality, and are random — "the
player cannot control which enchantment they will get"; one recipe per
piece at a time. Orbs come from harder-mode wins, a mystery box, or a
chest. [8, 9] Chance-based skills are chosen on level-up and trigger by
chance on hits [1]; guide examples include a first-strike bonus, bonus
damage at low health, surviving a death blow at low health, and
block-triggered bonuses [19]. Exact trigger percentages in guides differ
between sources — **[ASSUMPTION]** do not quote precise percentages as
fact. Resetting the skill tree costs 35 premium currency. [9]

### 4.7 Currencies

Gold is the first currency; it is replaced by platinum at the interlude
at a 1:100,000 exchange, and platinum is replaced by credits in the
final act (1 credit per 100,000 platinum). Premium currency (gems /
rubies) buys anything coins can buy (except one weapon type), buys
premium items, skips delivery times, resets the skill tree (35 gems),
buys rematches and consumables; sources are boss first-kills (6 gems),
achievements (1 gem, 3 for harder-mode ones), ads (3 gems each, up to
30/day), and purchase; players start with 9 gems (50 in the Special
Edition). [9]

### 4.8 Modes of play and their rewards

- **Tournament:** 24 stages, best-of-3, win 2 rounds; rewards coins +
  XP; the backbone of progression. [10]
- **Survival:** 10 successive rounds; rewards coins, small XP, and
  crafting orbs. [10]
- **Duel:** unlocked after two bodyguards; random equipment + altered
  rules; every 4 hours; internet required. [10]
- **Challenge:** unlocked after six tournament stages; 24 stages with
  altered rules. [10]
- **Challenger fights:** random appearances after the first bodyguard;
  winning awards the challenger's weapon. [10]
- **Harder replays ("Eclipse"):** harder replays of tournaments /
  challenges (8 stages) and bosses (1–2 levels harder); first boss
  defeat awards the boss's weapon; rewards crafting orbs. [10]
- **Co-op raids ("Underworld"):** team up with four to nine allies
  against giant bosses; a key is required; one 45-second round; the
  boss's shield must be broken in time; premium currency is the only
  currency there. [10, 15]
- **Gauntlet ("Gates of Shadows"):** see §4.2. [10]

Enemies are labelled EASY, NORMAL, HARD, INSANE, IMPOSSIBLE (guide
snippet). [19]

### 4.9 Energy gate: five fights, then wait / pay / watch ads

"The player can enter only five fights before their energy must be
replenished, which is done by waiting, paying real money, or watching a
limited number of ads." [11] "An energy meter which depletes every time
you fight." [14] **[ASSUMPTION]** — the exact refill rate ("10 minutes
per bar") appears only in one guide snippet [19]; the stronger sources
confirm only that waiting refills it. The Special Edition removes energy
and ads. [15]

### 4.10 Rewards scale with performance

"Each fight rewards you with coins… additional coins for pulling off
long combos and fighting with style." [14] The wiki confirms bonus coins
for first strikes, highest combo, shocks and perfect rounds. [6]
"Players who win quickly and take less damage earn more." (Guide
snippet.)

### 4.11 The XP / level loop — and the repetition complaint

"Fighting to gain experience so that you can raise your level, which
then unlocks gear, which then makes tougher foes more manageable so you
can fight them for more experience so you can unlock more gear." [13]
Reviewers criticise the loop as repetitive: "By the time you take out
the boss, you'll have fought in dozens of very similar fights and then
you'll have to do it six more times." [13]

**Portable principle:** the loop works (gear gates progress, progress
unlocks gear), but its failure mode is repetition — dozens of near-
identical fights per boss. Any progression we build should vary the
fight, not just the numbers.

---

## 5. What Shadow Fight 2 deliberately does NOT do

Well supported by the sources, and worth stating plainly:

- No big, bright hit effects to hide inaccuracy [1, 21].
- No long, complex combos — short chains, deliberate pace [1, 13, 6].
- No block button — blocking is automatic [1, 7].
- No character roster — one fighter, progression through weapons and
  gear [1].
- No floating damage numbers mid-fight (only a post-fight total) [24]
  — **[ASSUMPTION]** see §1.7.
- No dedicated dodge or parry button — evasion is movement [7, 18]
  — **[ASSUMPTION]** see §3.5.

---

## 6. Assumption register

Everything in this section is **not** grounded in any public source
found during the research (2026-12-02, 31 sources). These are design
guesses. Do not present any of them as facts about Shadow Fight 2.

1. **Screen shake** — no source mentions camera/screen shake at all (no
   magnitude, duration or trigger).
2. **Hit sparks / particle effects on impact** — no source describes
   sparks, impact particles or hit-flash visuals; the developer's article
   implies the opposite emphasis (precise contact instead of "big,
   bright effects" [1]).
3. **Floating damage numbers during fights** — no source shows or
   describes damage numbers popping over a fighter mid-fight; the only
   numeric damage display found is a post-fight total on a results
   screen [24].
4. **Hit-stop duration in frames/ms** — sources confirm stop-frames
   exist [1] but give no duration, frame count or per-hit-type variation.
5. **Slow-motion duration / time-scale value** — sources confirm slow-mo
   on hits [1] and on the finishing blow [16] but give no duration or
   slowdown factor.
6. **Knockback distance / velocity** — no source gives a distance, speed
   or decay; only qualitative knockdown / knock-back descriptions [6, 19].
7. **Windup / active / recovery frame counts or timings in seconds** —
   no source gives frame data for any move; only qualitative slowness,
   readability and punishable recovery [13, 3, 20].
8. **Combo window in seconds / input buffer / cancel windows** — the
   wiki says only "3 or more unblocked attacks in a short time" [6]; no
   numeric window, buffer or cancel rules found.
9. **A dedicated parry input or parry window** — guides say "learn to
   parry" [21] but no source documents a parry button, timing window or
   parry-specific animation; blocking is automatic [1, 7].
10. **A dedicated dodge/evade button or i-frames** — evasion in sources
    is movement (dash, jump, crouch, roll, flip) [7, 18]; no dodge button
    and no invincibility frames are documented. (A forum complaint about
    post-knockdown invincibility is a player complaint, unverified, about
    get-up — not a dodge mechanic.)
11. **Damage-formula constants beyond the wiki's** — the wiki gives
    damage = max(weapon, unarmed) + power, armor subtracted [8]; exact
    per-move "power" values, enchantment proc rates and skill trigger
    percentages in guides are community estimates that differ between
    sources.
12. **Sound-effect specifics** — no source names individual hit sounds,
    their timing relative to impact, or any audio ducking/mixing
    behaviour; only general praise [14, 16].
13. **Exact energy refill rate** — "10 minutes per bar" appears only in
    one guide snippet [19]; stronger sources confirm only that waiting
    refills it [11, 14].
14. **Boss mechanics in detail** (exact durations, heal rates, summon
    counts) — only fan summaries exist; treat as ungrounded beyond the
    qualitative descriptions in §4.2.
15. **Whether hit-stop applies to blocked hits, whiffs, or only connects**
    — no source distinguishes; the developer's stop-frames are described
    only for connecting hits [1].
16. **Input latency / touch responsiveness measurements** — reviewers call
    controls "sloppy" / misreading inputs [13, 14] but no source measures
    latency or gives a frame budget.

---

## 7. Open conflicts between sources

- **Critical hits.** Developer's 2015 article: 10% chance, double
  damage [1]. Current wiki: chance unspecified, +50% damage, knockdown
  [6]. The 2015 figure likely predates balance changes. State neither
  as current fact.
- **Survival length.** Wiki (opened): ten successive rounds [10]. A
  guide (snippet): "beat all six of them using a single HP bar" [19].
  Prefer the wiki; the "six" may describe an older version or a
  different mode.
- **Source reliability.** Fan/SEO guides (ModPlays, Xyber Strategy,
  TapTap, Tokenpedia) are secondary and sometimes paraphrase the wiki;
  claims resting only on one of these are marked "(snippet only)" or
  "(guide snippet)" above. No formal TouchArcade review exists (forum
  threads only) — do not cite TouchArcade as a review source. Pocket
  Gamer has no full review found (news/listicle items only) — do not cite
  it as a review-score source. No review score was found in any opened
  source (the store page gives 4.6/5 from ~17M ratings [2]).

---

## 8. Portable feel principles for Doodle Fight (our own words)

Principles distilled from the analysis above, phrased for our game.
None of these copies Shadow Fight 2 content; they are general fighting-
game feel choices, and each is our own design decision.

1. **Contact must read.** A hit should land exactly where the visible
   body is, so a near-miss reads as a miss. (From §1.1.)
2. **Freeze the connect, briefly.** A short stop-frame on a connecting
   hit, and a brief slow-down on the finishing blow, makes impact legible.
   Our durations are our own tuning — nothing here is Shadow Fight 2's
   number. (From §1.2; durations are §6 items 4–5.)
3. **Name the big moments on screen.** A short text label for a critical
   hit, a head hit, a first strike, a perfect round — the label is the
   reward, not just the damage. (From §1.3–1.5.)
4. **Reward variety, punish repetition.** A style rating that climbs when
   the player varies their attacks and falls when they repeat the same
   move or go passive. (From §1.5.)
5. **Slow is readable.** Attacks should telegraph long enough to react
   to; heavy attacks should carry real commitment and punishable
   recovery. Mashing should fail. (From §2.1–2.2.)
6. **The weapon is the character.** One fighter, several weapons, each
   with its own timing, reach and move set — the player re-learns the
   game per weapon. (From §2.3, §4.1.)
7. **Two buttons + direction, no block button.** Every attack is a
   direction plus one of two attack buttons; blocking is automatic when
   idle. Dodging is movement (dash, jump, crouch, roll) — no dedicated
   dodge or parry button. (From §3.1–3.5; the parry/dodge absence is
   §6 items 9–10, so our choice to follow it is a design decision, not
   a claim about Shadow Fight 2.)
8. **Forgiving direction reading.** The documented failure mode of this
   control scheme is diagonal misreads turning attacks into jumps. Our
   touch zones must be generous and must never turn a mistyped diagonal
   into a jump. (From §3.6.)
9. **Silhouette readability.** A clean silhouette with weighty,
   physics-flavoured motion carries both the look and the telegraph.
   (From §2.8.)
10. **Progression through gear, varied fights.** Gear gates progress and
    progress unlocks gear — but the failure mode is dozens of identical
    fights, so fights must vary, not just scale numbers. (From §4.11.)
