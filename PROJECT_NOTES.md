# The Last Doodle: Project Notes

The working memory for this project: what we decided, what's built, what's in
progress and what's next. Update it whenever any of that changes.
The full game design is in [The_Last_Doodle_GDD.md](The_Last_Doodle_GDD.md); how to run
and test the game is in [README.md](README.md).

## Standing rules from Ricardo

- **Every change is followed by screenshots** sent to Ricardo (SendUserFile), so he can follow
  what's happening: the new screen or effect, before/after when something changed.
- Never use the old name; the game is **The Last Doodle** (only the repo keeps the old name).
- After each tested feature: push to the branch and `main`, update the browser game, keep this
  file and the roadmap board current.
- Claude picks the next task itself (roadmap board order) unless Ricardo says otherwise. Music,
  cloud save and money decisions are Ricardo's.
- **Every change is web-ready and app-ready, and follows what each platform's players expect.**
  Phone (Android/iOS, and the browser game on a phone): no hover, so nothing important lives only
  in a tooltip. Tap opens an explanation window (with the action button in it: Equip, Use...);
  long-press is for lifting or dragging; touch targets are at least 48 px (dp); Back closes the top
  window; no right-click. Desktop browser: hover tooltips are fine as extras, click = tap, Esc
  closes a window, the mouse wheel scrolls. Both: the same feature works with one finger or one
  mouse and nothing is lost on either.

## Decisions

| Topic | Decision | Why |
|---|---|---|
| Engine | Godot 4.6, GDScript, GL Compatibility renderer | Best fit for lots of enemies and effects on phones; free; exports to Android and iOS |
| Replaced | The original Flutter project was removed | It was only the Flutter starter template |
| Premise | **The Last Doodle**: a stick figure in a notebook margin fighting scribbles | Explains the stick-figure look and makes prestige ("New Page") make sense |
| Art | Everything drawn in code as wobbly, "boiling" ink; no image files | Crisp on every screen, easy to animate, cheap to add new enemies |
| Animation | Procedural stick-figure skeletons (walk gaits, flinch, lunge, cheer, cross-out death, draw-in) | Feels hand-animated without drawing frames |
| Font | Patrick Hand (SIL Open Font License) | Handwritten look; free to ship |
| Tuning | Every gameplay number lives in `data/balance.json` | Retune without touching code |
| Starting weapons | Two common weapons (bow and sword) | Design doc: early waves have "1–2 weapons" |
| Saves | Local file `user://save.json`; off in headless runs | Tests never touch a real save |
| App name | **The Last Doodle** on the home screen; "The Last Doodle" everywhere (the old working name is retired; only the GitHub repo is still called StickyWaves until renamed in its Settings) | Home screens cut names off after about 12 characters |
| Android | Package `com.ricardo.thelastdoodle`, 64-bit ARM only, Android 7.0+, portrait, immersive | Covers practically every phone in use; smaller download |
| App icon | Doodle with a highlighter-glowing sword and a red scribble on notebook paper (`assets/icons/`) | Matches the game's look; adaptive layers for Android |

### In-game names

Wave = **Line**, gold = **shavings**, prestige currency = **Ink**, prestige reset = **New Page**,
prestige tree = **Sketchbook**, shop = **Pencil Case**, inventory = **Margin**,
miniboss = **Smudge**, boss = **Eraser Spawn**, ranged enemy = **Blotter**.

## Done

- **Scribbles with weapons (session 3):** two armed Scribbles; gear is drawn with `WeaponArt` in
  their own ink (new `ink_override` argument).
  - *Duelist* (orange, from Line 5): raises its sword with a red "!" for 0.8 s, then slashes. The
    hit only lands if the Doodle is still within reach, so walking away dodges it.
  - *Shield-bearer* (brown, from Line 8): a round shield blocks arrows and staff orbs coming at
    its front (`Enemy.blocks(velocity)`, "blocked" text + tink sound). Orbs still splash the
    others nearby. Sword swipes and shots from above, below or behind get through.
  - New sounds: `block`, `windup`. Sim: active players beat the first boss in 5–14 min; idle
    walls at Lines 6–7 (the bot never dodges).
- **Bow Scribble (session 3, `archer`, green, from Line 6):** keeps 300 px away, then draws its
  bow for 1 s with a red "!", a creak (`bowdraw` sound) and a dotted aim line. The aim locks
  where the Doodle stood when it started drawing, so walking off the line dodges the arrow
  (`Enemy.aim_at`; `EnemyShot.kind = "arrow"`, 460 px/s, 7 damage).
- **Field Guide (session 3):** a fifth sticky-note tab (magnifier icon) listing every Scribble
  type. An entry fills in (name, description, tip, HP, damage, first Line, how many you've beaten)
  the first time you meet that Scribble, and stays across New Pages (`Sketchbook.met`, saved).
  Unmet ones show a grey silhouette and "???". Meeting a new type announces it and puts a "!"
  badge on the tab. Names, descriptions and tips live in `balance.json` (`name`, `desc`, `tip`,
  `guide_order`). Tabs shrank to 132 px so all five fit across the screen.
- **Legendary perks (session 3):** each Legendary weapon gets a perk, shown as "★ …" on its
  card: Sword *Wide sweep* (+30% reach, +30° swipe), Bow *Piercing* (arrows pass through 3
  Scribbles), Staff *Big blots* (+40% blast), Quill *Splatter* (5 drops). Data in
  `balance.json → weapons.<type>.legendary`; `GameState.perk(w)`; `Projectile.pierce`.
  Weapon cards are 196 px tall to fit the extra line.
- **Volume sliders (session 3):** Music and Sound effects each get a 0–100% slider (default
  80%) under their On/Off switch: thick highlighter track, big round handle. Saved in
  `settings.json` (`music_volume`, `sounds_volume`); `Settings.volume_changed` updates the music
  live while dragging, and only saves when the slider is let go.
- **Weapon merging (session 3, first part of "Gear + crafting"):** pick up a weapon in the
  Margin; with 2 spare copies of the same type and rarity, a "Merge with 2 spare … → Epic Bow"
  button uses them up and raises it one rarity, for free (the shavings upgrade still exists).
  A note in the Margin says when any trio can merge. `GameState.merge_partners / can_merge /
  merge / any_mergeable`; tested in `economy_test.gd`; the sim's bots merge whenever they can.
- **Glow fix (session 3, Ricardo: "the glows are fucked"):** glows were thick see-through
  polylines, so bent shapes (Quill feather, bow arc) grew miter spikes and crossing strokes
  stacked into hard patches. Now `Ink.glow` dabs a soft round brush (`Ink.soft_brush()`, a radial
  gradient texture) along the stroke, and `glow_dot` is one soft dab. Weapons glow only on their
  main stroke (blade, arc, shaft), so the sword glows along the blade, not at the hilt. The
  slash arc and staff blast use the same brush.
- **Doodle Friends, first slice (session 3):** companions that follow the Doodle and help.
  One comes along at a time; pick it in the Margin's new "Doodle Friend" section (tap again to go
  alone) and level it up with Ink (levels 1–5, +30% strength each, costs 3/6/12/24 Ink).
  - *Cat* (unlocks on beating the first Eraser Spawn): pounces on the nearest Scribble within
    280 px of the Doodle for 14 damage every 1.8 s, then trots back.
  - *Paper Plane* (unlocks at Line 15): circles overhead; every 4 s it dive-bombs 560 px
    straight through the Scribbles in its way, 12 damage to each.
  - *Ink Pot* (unlocks on the first New Page): heals 5% max HP every 6 s with a "+N".
  - Unlocking announces it, auto-brings your first friend, and is saved in `Sketchbook.friends` /
    `Sketchbook.friend`. Data in `balance.json → friends, friend_levels`. Code:
    `DoodleFriend` (behaviour + drawing), `FriendCard`, `Battlefield._sync_friend()`.
  - *Balance (45-min sim, Cat along from the first boss):* pro players now all beat the Line 20
    boss (27–40 min) and reach Lines 21–28; active players without New Page still wall at 19–20.
  - *Bookworm* (unlocks after 20 ink blots or arrows hit you, stat `shots_taken`): gobbles an
    enemy shot within 170 px of the Doodle every 2.2 s (faster with levels).
  - *Sticky Bird* (unlocks after meeting 6 kinds of Scribble): slaps a sticky note on the
    nearest unfrozen Scribble (not bosses/Smudges), freezing it 2 s (longer with levels): no
    moving, no attacks, wind-ups cancelled (`Enemy.stuck`).
  - *Paper Clip Snake* (unlocks on beating The Compass, `best_line` 21): every 3.5 s slithers to
    the free Scribble with the most HP within 300 px (not bosses/Smudges) and coils round it,
    holding it 3 s (longer with levels; `Enemy.stuck` + `Enemy.held`, which hides the sticky note).
  - *Shavings Hedgehog* (unlocks after 500 Scribbles, stat `kills`): every 2.6 s rolls into the
    nearest Scribble within 300 px (6 damage) and hoovers up 60% of its shavings value (more with
    levels), paid at once through `earn_shavings`; the shavings are drawn flying into its snout.
  - *Origami Crane* (unlocks on beating The Big Spill, `best_line` 31): once a page, a single hit
    of 10%+ max HP (after armour) makes it swoop in and fly the Doodle 170 px to the emptiest of 8
    spots around it; no hits land for the 0.45 s hop + 0.5 s (longer with levels)
    (`Battlefield.lifted`, `DoodleFriend.hop_line`).
  - *Friend cards* show a tiny looping picture of what each friend does (`FriendDemo`: a mini
    Doodle, red Scribbles and the real friend art acting it out every 3 s) instead of a sentence.
    Tests: `tests/friends_test.gd`.
  - *Next ideas:* a
    friend slot from the Sketchbook, friend skins in the shop.
- **Lines 10–20 balance (session 3):** the 40-minute sim showed a New Page made you *weaker*
  (all gear lost for 1–2 Sketchbook ranks). Fixes:
  - *New Page pays Ink:* round((furthest Line on this page − 9)^1.5) × Ink bonus, shown on the
    button ("Flip to a New Page: +27 Ink" after Line 18). `GameState.page_best`, `new_page_ink()`,
    `balance.json → new_page`.
  - *Eraser Spawn:* HP 140→130, damage 10→9, no extra HP per 10-Line tier (was +25%).
  - *Sim:* new `pro` player (`balance_sim.gd -- pro 45`) that spends Ink on core upgrades and
    flips when stuck (3 erasures without a new best on the page, and the flip pays ≥ 8 Ink); the
    RESULT line now shows when Lines 11/13/15/17/20/… were first reached.
  - *Result (45 min, 4 runs each):* active players without New Page wall at Lines 17–19; pro
    players reach Line 20 in 20–31 min and half beat its boss (24–36 min), reaching Lines 24–26.
    First boss still at 3–11 min for active players; idle still walls at 6–8.
- **Settings gear (session 3):** top-left corner, 80 px tap area, drawn bigger.
- **Tutorial hints (session 3):** six one-time tips on a yellow sticky note above the tabs, shown
  when useful: moving (on start), the red "!" (first wind-up), the first 40 shavings (packs),
  boss loot, the first erasure, and when a New Page starts paying (Line 12). Tap to close.
  `GameState.HINTS` / `request_hint()`, `Sketchbook.hints_seen` (saved), `HintNote`.
  Since then the tips are told as tiny looping cartoons (`HintPics`: the Doodle steps out of a
  Scribble's dotted danger lane, 3 gems make 1, spares feed a weapon...) with a 2-3 word label
  and a tapping-finger "tap to close"; the sentence in `HINTS` is only the tooltip. Story notes
  (`story_*` / `outro_*`) still show as text. A new tip needs a `HintPics.PICS` entry (tested).
- **Sounds (session 3):** `new_page` (rising pluck arpeggio + paper swoosh) and `discover`
  (two-note chime: new Field Guide entry, achievements).
- **Achievements (session 3):** 13, in the Field Guide behind a Scribbles / Achievements switch,
  with progress bars; each pays 1–8 Ink. Stats in `Sketchbook.stats` (kills, bosses, erased,
  legendary) plus best Line, pages and Field Guide entries; old saves get credit on load.
  List in `balance.json → achievements`.
- **Quill, the 4th weapon (session 3):** a feather pen that flicks a fan of 3 ink drops (5 dmg
  each, 14° apart, 300 range, 0.9 s) at the nearest Scribble ahead; short range, good against
  crowds. In every pack. Cards show "3×5 dmg". New `quill` sound.
- **Tap fix (session 3):** only a drag that starts on the open page moves the Doodle. Taps, and
  presses on the sticky-note bar, the gear or an open screen, never move it.
- **Phase 1, core game:** the Doodle, 6-slot weapon ring (sword, bow, staff), basic, fast and
  tanky Scribbles, the Line loop with shavings, erase-and-redraw on death (back 5 Lines), HUD and tabs.
- **Phase 2, weapons and loot:** Smudges (Line 5+) drop a weapon; Eraser Spawn every 10 Lines drop
  2–3; the Margin (equip and swap); the Pencil Case (packs, rarity upgrades, boss loot rerolls).
- **Phase 3, prestige and polish:** Ink from bosses, 19 Sketchbook upgrades, New Page with a
  page-turn animation, Blotters (Line 8+), saving and shavings for time away.
- **Feedback pass 1:** body-shaped (capsule) hit areas on Scribbles; sword swipes from the blade
  itself toward the nearest Scribble in reach (inward or outward), and the slash draws that arc; bow arrows and staff orbs all fly straight from the Doodle out
  through the weapon (no homing), so Scribbles inside the ring can still be shot; the staff head
  gathers an ink ball while it charges (like the bow string pulling back); erase now plays a pen redrawing
  the Doodle while HP refills, then a page turn, then the Lines resume; animated launch card
  (the Doodle sword-fights a red Scribble); tapping the open tab goes back to the Page; the
  game is called **The Last Doodle** everywhere (package `com.ricardo.thelastdoodle`).
  Debug: set `Enemy.show_hitboxes = true` to draw hit areas.
- **Boss balance fix (session 2):** the sim's damage-by-type showed Blotters doing 50–70% of all
  damage from Line 8, not the Eraser. Blotter damage 5 → 3.5, throw every 2.8 s (was 2.2), keep
  range 220 (was 260). 15-min sims: all 4 active runs beat the first boss (3 at ~9 min, 1 at
  13 min); idle still walls at Line 6–7. All tests pass again.
- **Combat rework (session 2):** weapons only attack in front of them. Melee Scribbles can't
  cross the weapon ring: they stop just outside the dashed circle and attack from there. Bows
  and staffs launch from their own slot, turn to aim at the nearest Scribble in their forward
  arc (90°, never behind) and fire a straight, non-homing shot; the weapon art turns with the
  aim. The sword swipes a 120° arc ahead of its blade. Ring spin 1.6 rad/s.
- **Erase sequence (session 2):** an eraser comes on and rubs the Doodle out (with crumbs), the
  page turns to a fresh sheet, then the pen draws the Doodle back in while HP refills; Lines
  restart after that.
- **Walk fix (session 2):** knees now lift on the forward swing for every gait, so Scribbles no
  longer look like they walk backwards.
- **Weapon stats per rarity (session 2):** base attacks are slower (sword 1.1 s, bow 0.7 s,
  staff 2.2 s) with bigger hits; each rarity adds attack speed (x1.0 to x1.5), damage
  (x1.0 to x2.2) and, for bows and staffs, range (x1.0 to x1.35). Weapon cards show damage,
  seconds per attack and range. Sims: active players beat the first boss in 5–8.5 min (3 of 4),
  idle walls at Line 7.
- **Bottom bar (session 2):** sticky-note tab strip (`scripts/ui/sticky_tab.gd`): each tab is a
  colored note with a doodle icon; the open one sticks up with an outline; a red "!" flags boss
  loot waiting in the Pencil Case. It scrolls sideways when more tabs are added (add them to
  `GameUI.TABS`). Tapping the open tab goes back to the Page.
- **Settings (session 2):** gear in the top-left corner (in the margin) opens Settings: Night page (dark-blue
  paper, chalky ink), Screen shake, Damage numbers, and Music / Sound switches (greyed out until
  there is audio), plus a note on saving. Stored in `user://settings.json` by the `Settings`
  autoload, apart from progress. Page colors in `Ink` are static vars swapped by
  `Ink.set_night()`; sticky notes always use `Ink.DARK_INK`.
- **Sound and music (session 2):** every sound is synthesized by `tools/make_audio.py` (numpy +
  ffmpeg; original, license-free): pencil-scratch sword, paper "thwip" bow, bubbly staff, ink
  splash burst, hits, splats, Doodle hurt, ink blots, Line-cleared jingle, Eraser Spawn sting
  and fanfare, eraser rubbing, pen scratching, page turn, sharpener crank for buying,
  highlighter squeak for upgrades, loot ding, tab taps. Music: a calm lo-fi plucked loop
  (C–Am–F–G, 84 BPM) and a darker boss loop (Am–F–G–E, 96 BPM) that crossfade on Eraser Spawn
  Lines. `Audio` autoload plays them with per-sound rate limits; the Settings switches work.
- **Player movement (session 2):** drag anywhere on the page and the Doodle walks toward your
  finger (230 px/s, new WALK gait), carrying the weapon ring; let go and it stays and fights on
  its own. It can't move while being erased/redrawn; a New Page puts it back in the middle.
  Scribbles spawn at least 260 px away from it, and melee Scribbles walk all the way in and hit
  the Doodle's body (they used to stop at the ring and back out; Ricardo wanted the Doodle itself
  to be the target). A weapon that can reach a Scribble inside the ring turns inward and attacks
  it (`Battlefield.nearest_inside_ring`). Not yet tuned for balance (walking away from crowds makes it easier); the
  sim bot doesn't move.
- **Notebook worlds, first slice:** the paper changes every 10 Lines (data: `balance.json → worlds`).
  Lines 1–10 lined notebook, 11–20 graph paper, 21–30 a napkin (embossed diamonds, a coffee ring),
  31+ a yellow sticky-note pad. `Paper.set_style()` draws each one; `main.gd` watches
  `line_changed` and, on moving forward into a new world mid-fight, plays the page turn and
  announces "A new page: …". Every page turn (new world or after an erasure) puts the Doodle back
  in the middle of the page while the turning page hides it. Going back (an erasure or New Page) just swaps the paper. Each world
  has a one-time story comic strip (see "Book comic strips").
  Not done yet: world bosses (every boss is still the Eraser Spawn), and the ending. Night mode keeps
  the dark paper and only changes the pattern.
- **Eraser animation, second pass:** the eraser (×1.1) is held at a slant from above and rubs the
  Doodle out with its worn bottom corner, line by line from the top down: strokes vanish in the
  order the pen draws them (head, body, arms, legs), each from its start
  (`StickFigure.erased` 0 → 1 over 2.2 s; the corner follows `erase_tip()`, scrubbing in small
  quick circles). Rolled eraser crumbs flick off, drop and sit on the page before fading; a dust
  puff and a faint grey smear are left when it lifts away. Tried and dropped: wiping a band with
  the whole block (covered the Doodle), and un-drawing in reverse, feet first (Ricardo preferred
  top down).
- **Weapons rework, Phase A (see `docs/combat_rethink.md`):**
  - *Families:* every weapon has a `family` (blade, bow, staff, pen) that decides how it attacks;
    the weapons themselves are data in `balance.json → weapons` (`name`, `element`, `art` = which
    drawing to reuse, `ink` = crayon colour). Old saves keep working (ids unchanged).
  - *Elements* (`balance.json → elements`): fire (burn over time), frost (chill stacks slow;
    5 freeze), spark (chains to 2 nearby), ink (stacking poison that splashes on death),
    graphite (smudge: takes more damage), glitter (more crits). Combos: **Melt** (fire on frozen,
    ×2.5) and **Shatter** (spark on a Scribble with 3+ chill spreads the chill). Statuses are
    drawn on the Scribble (flames, frost ticks, ice block, green drips, grey smears).
  - *Crits:* 5% base for ×2, "!!" on the number.
  - *First elemental weapons:* Crayon Flamberge (fire blade), Frost Wand (frost staff),
    Storm Bow (spark bow), Green Marker (ink pen). All in the shop pool.
  - *Mythic:* 6th rarity, only by merging 3 Legendaries; rainbow-shifting colour; keeps the
    Legendary perk (`mythic` key overrides).
  - *Traits:* rolled per weapon by rarity (0/1/1/2/2/3): +dmg, +speed, +range, +crit, +vs
    bosses. Merges and upgrades add the missing ones; older saves get theirs on load.
  - Cards: weapon name in the rarity colour, a "Mythic · Fire" line, two traits per line.
  - 30-min sims after: idle 16–20, active 20, pro 28–30 (about the same as before).
- **Weapons rework, Phase B (24 weapons, 8 families):** four new families, coded in
  `weapon_ring._try_attack`:
  - *throw* (`projectile kind "thrown"`, drawn as the weapon spinning): Paper Plane (`homing`
    rad/s, flies nose first), Protractor (`returns`: boomerang, hits everything out and back;
    perk = `stun`), Paper Shuriken (`bounces` 3). Perks `bounces_bonus`.
  - *beam* (`battlefield.beam`, `InkEffect.Kind.BEAM`): hits every Scribble along a line out to
    its range. Laser Pointer, Magnifying Glass (fire), Highlighter (spark). Perk `width_mult`.
  - *aura* (`battlefield.pulse`, `InkEffect.Kind.PULSE`): pulses around the Doodle, radius =
    weapon range. Ice Pack (frost), Eraser Shield (`blocks_shots`: rubs out enemy shots inside
    it). Perk `radius_mult`.
  - *trap* (`scripts/combat/trap.gd`, on the Stains layer so page turns clear them): placed
    55% of the way to the nearest Scribble ahead; `max_traps` per slot (perk `extra_traps`).
    Mouse Trap (`mine`: snaps once, small blast), Stapler Turret (`turret`: shoots every 0.8 s
    within 300 px, 10 s), Glue Bottle (`puddle`: slows + ink poison, 6 s).
  - Old families got new members: Ruler Blade (long narrow jab), Paper Cutter (slow huge chop,
    `execute` 0.15 finishes Scribbles under 15% HP, not bosses), Rubber Band (fast bow shots
    that bounce once), Crayon Staff (fire), Glitter Gel Pen (glitter).
  - New drawings in `weapon_art.gd` (ruler, cutter, slingshot, crayon, plane, protractor,
    shuriken, laser, magnifier, highlighter, icepack, eraser, stapler, mousetrap, glue).
  - All 24 are in the shop pool. Tests cover every family and every new weapon attacking.
- **Economy and rarity gates (Ricardo: "a Legendary should feel like a reward"):**
  - `balance.json → rarity_gates`: the Line *this page* must reach before a rarity can drop,
    merge or be bought with shavings: Rare 5, Epic 10, Legendary 30, Mythic 30 **and** a New
    Page done. One rule in `GameState.rarity_cap()` / `gated_weights()` covers packs, Smudge
    drops, boss loot, rerolls, merges and upgrades. The Pencil Case shows locked tiers as "?"
    and lists "Locked for now: …"; upgrade rows and the Margin say when a merge opens.
  - **Showcase drops:** the first time ever each world boss is beaten it leaves one extra
    guaranteed drop (`showcase` on the boss: Eraser and Compass Epic, Spill and Old Sticky
    Legendary). Lifetime flag `Sketchbook.stats["showcase_<boss>"]`.
  - **Slower shavings:** `economy.shavings_scale` 0.65 on every shavings reward; Doodle Pack
    40 → 30; upgrade costs 60 / 220 / 900 / 3200 (was 60 / 180 / 500 / 1400).
  - **The reveal** (`scripts/ui/rare_reveal.gd`, canvas layer 9): every Legendary and Mythic
    (and the first Epic ever) gets a full-screen moment: the page darkens, rays and blots in the
    rarity colour, the weapon drops in big, the pen writes its name, then its element, perk and
    traits. Tap after 0.7 s or it goes by itself after 3.6 s; finds queue up. The fight pauses
    underneath (not in headless runs). `GameState.rare_find` signal, `GameState.celebrate()`.
  - The balance sim prints `RESULT firsts rare@… epic@… legendary@… mythic@…`.
- **No buying weapons, no rerolls (Ricardo's call):** weapon packs and boss-loot rerolls are
  gone. Weapons only drop: Smudges (from Line 3 now, 40% per Line) and bosses (3–4 drops, straight
  into the ring's empty slots or the Margin, with a "Dropped: …" announcement).
  - The Pencil Case is now "raise a weapon one rarity": every weapon (ring, then Margin) has
    **Upgrade** (shavings) and **Merge**. **Merging = a weapon eats 2 spare weapons of the same
    rarity, any kind, and goes up one rarity, keeping its own kind** (`merge_partners` picks the
    weakest spares; ring weapons are never eaten). With 24 kinds, "3 identical" almost never
    happened. Same rarity gates as everything else. The Pencil Case tab badge means "something
    can merge".
  - Sketchbook: Lucky Packs → **Lucky Loot** (boss and Smudge drops lean rarer); Cheap Rerolls
    removed (old ranks refund their Ink). Old saves: waiting loot joins the weapons on load.
  - Loading a save never reuses weapon ids (`_next_weapon_id` ≥ every saved id + 1).
- **Waves rework (`balance.json → waves`):**
  - *Bigger waves:* `count_mult` 2.2× as many Scribbles per Line, each with `hp_mult` 0.5 HP,
    `damage_mult` 0.6 damage and `shavings_mult` 0.45 shavings (bosses and Smudges unchanged).
    At most `max_alive` 70 on the page; spawning waits while it's full. Shavings now keep their
    fractions (`GameState._shavings_frac`) so many small kills still pay.
  - *Patterns* (picked per Line, announced): **trickle** (one at a time, as before), **swarm**
    (bursts of 6 bunched up from one edge), **rows** (5 spread along one edge), **ring** (10
    evenly around the page, all closing in). `waves.patterns` has weight, first Line, burst.
  - *Elites* (from Line 8, 35% of Lines): one Scribble with ×4 HP, ×1.5 damage, 1.35× size,
    a gold halo and crown, an HP bar, and 4 escorts; ×5 shavings and a 50% weapon drop.
  - *New Scribbles* (drawn in `enemy._draw_body`, `body` key): **Flying Paper** (Line 4, `flier`:
    floats over mouse traps and glue, flutters), **Horse Scribble** (Line 7, fast, `zigzag`),
    **Big Blob** (Line 9, splits into 2 Blobs, each into 2 Bloblings), **Scribble Rider** (Line
    14, horse + rider; the rider "Falls off!" and fights on foot), **Scribble Car** (Line 16,
    fast, rams hard, the driver "Climbs out!"). `split_text` shows over a split. Long bodies
    (car, horse) have a horizontal hit capsule; Flying Paper is hit up in the air.
- **Compass wall softened (after the waves rework):** the sims showed the real killers on Lines
  15–20 were the shooters (archers ~1,500 damage per run, blue ink-throwers ~700), since bigger
  waves meant more of them firing at once. Archer damage 7 → 5 and weight 3 → 2, ink-thrower
  3.5 → 2.6; The Compass windup 1.4 → 1.8 s, damage 9 → 7, every 3.6 s (was 3.2). 45-min sims:
  active gets past Line 20 in 3 of 4 runs (was 0 of 4), pro reaches Line 30 at 27–30 min.
- **Juice pass: crits and the HP bar:**
  - *Crits* (`InkEffect.Kind.CRIT`): a gold comic "pow" starburst behind a big number that pops
    in (1.7× → 1× with overshoot), tilted, with a pen underline; no more "!!". At most 3 on
    screen (extra crits get a bigger red number). A crit also snaps (`block` sound) and gives the
    page a small shake. (It used to freeze the game for ~45 ms, "hit-stop"; removed Dec 16
    because with many crits it made fights stutter. Never freeze the game for juice.)
  - *Juicier hits (Dec 24):* a crit's first ~3 frames are a solid ink star (an "impact frame",
    doing hit-stop's job without freezing anything), then the gold burst with a comic word on top
    (POW!/CRIT!/BAM!/WHAM!). Normal hits are small wobbly hand-written numbers (`Kind.NUMBER`,
    outlined in paper color, drawn once, then only moved/rotated/faded). Hits on the same Scribble
    within 0.4 s add up into one growing number; at most 18 numbers on screen
    (`Battlefield.MAX_NUMBERS`), past that a hit joins the nearest number or goes unshown. A beaten
    Scribble gets a quick pencil scribble-out and pink eraser crumbs (`Kind.ERASE`, at most 10).
    Every weapon hit rubs a graphite smudge onto the paper that fades in 1.4 s (`Kind.SMUDGE`, own
    "Smudges" layer, at most 24; dots only, so they batch). A hit on the Doodle shakes the page in
    proportion to the HP lost (2–12 px; still off with Screen shake off). `tests/juice_test.gd`.
  - *HP bar* (`hud._draw_hp_bar`): a lost slice is scribbled over in pencil (0.15 s), then a
    tiny eraser rubs it out from the right (0.4 s); hits close together join one slice. Big hits
    (>15%) jolt the bar and flick eraser crumbs. Healing is drawn back in by the pen. Under 25%
    the box is redrawn in shaky red pencil every frame and the numbers turn red.
- **World bosses:** each world's boss Line has its own boss (`worlds[].boss`; any enemy with
  `"boss": true` gets boss loot, Ink, the boss HP rules and its name in the announcements).
  Line 10 Eraser Spawn; Line 20 **The Compass** (`gear: compass`: stays back at 270 px, marks a
  red circle of 125 px around the Doodle for 1.4 s, then digs in; only hurts if the Doodle is
  still inside, so dragging out dodges it); Line 30 **The Big Spill** (shakes loose 3 Crumbs every
  7 s via `Battlefield.summon`, slowly soaks back up); Lines 40+ **Old Sticky** (3 sticky notes
  that grow back every 4.5 s, folds 160 px closer every 6 s).
  Sims (75 min, the bot never drags so it eats every Compass circle): The Compass was the top
  damage source and active players stalled at Line 20, so it now hits for 9 (was 14) every 3.2 s
  (was 2.6). Pro players reach 22–30. Not re-simmed after that nerf.
- **Ranged bosses (Ricardo: "all bosses ranged, unless a fast melee one"):** every boss has
  `attack_range` 9999, so it attacks from anywhere on the page as soon as it's drawn in, even
  while still walking. It still walks in to 190 px (`keep_range`) so sword builds can reach it.
  Eraser Spawn flings rubber crumbs, The Big Spill hot coffee drops, Old Sticky flicks notes;
  The Compass marks its circle from anywhere. Normal Scribbles only attack once stopped, as
  before. No fast melee boss yet (an idea for later). Throwing from the moment they appear made
  Eraser Spawn a 40-minute wall for active players in sims, so boss shots are softer: Eraser 5 dmg
  every 2.4 s, Spill 7 every 2.4 s, Old Sticky 7 every 2.2 s. 30-min sims after that (and after
  melee Scribbles walking in to the Doodle): first boss at ~3 min for active/pro, 3–16 min idle;
  pro reaches Lines 23–30, active 20, idle 15–19.
- **World Scribbles:** two per new world. They spawn only on their own paper (`"world"` in their
  balance.json entry), mixed in with the older Scribbles:
  - *Graph paper:* **Ruler Scribble** (`grid_walk`: only moves straight across or straight
    up/down, fast) and **Long Division** (`splits_into: half`: dies into two quick Remainders).
    Remainders (`spawnable: false`) never spawn on their own.
  - *Napkin:* **Soggy Scribble** (`regen_pct`: heals 4.5% of its max HP a second) and **Crumbs**
    (`group: 3`: tiny, fast, always three together).
  - *Sticky notes:* **Note-Shell** (`armor_hits: 2`: the first two hits only peel a note off,
    shown as "peeled") and **Folded Note** (`blink_interval`/`blink_distance`: every 3.2 s it pops
    up 150 px closer).
  - New heads in `stick_figure.gd`: square ruler, ÷ sign, coffee drip, sticky note, paper fold.
  - Tests: `progression_test.gd` checks the world filter, the split and the peeling.
- **Slime, Rider charge, Paper Plane (Dec 24):** the Scribbles Ricardo asked for early on.
  - *Ink Slime* (napkin, Line 23, weight 2, `body: ink_slime`): a glossy ink drop that oozes in
    squashy hops; erased, it splits into 2 *Ink Drops* (`ink_slime_s`), which don't split again.
  - *Scribble Rider* now charges (`charge: [3.0, 0.6]`, `charge_mult` 3.2, `charge_range` 340;
    zigzag removed, walk 120 → 95): the horse rears up with a red "!" and a dotted lane, then
    gallops straight through where the Doodle was (hurts once per charge). Beaten, the rider
    falls off whole (`split_reveal: 1.0`) and walks on. `Enemy._charge_move`.
  - *Paper Plane* (`world: ["notebook", "desktop"]`, Line 7, weight 2, `plane: [3.2, 0.8]`):
    circles at 230 px, aims with a red "!", a dotted line and a target mark (spot locked), then
    dives at ×3.6 speed; dragging off the line dodges it. `Enemy._plane_move`.
  - `"world"` can now be a list of Book ids. Shared `Enemy._draw_alert` / `telegraphing()`.
  - Tests in `progression_test.gd`: slime split count, world filters, rider rear → charge →
    dismount, plane telegraph → dive → dodge.
  - Balance (75-min sims): pro reaches Lines 27–29 and active players 20–23, a bit harder than
    before. Soggy was the top damage dealer on the napkin, so it was cut (HP 34 → 28, regen 7% →
    4.5%), and Remainders now hit for 2 instead of 3. Not re-simmed after those nerfs.
- **Epic perks:** Epic weapons now get a half-strength version of the Legendary perk
  (`weapons.<type>.epic` in balance.json): sword +15% reach and +15° swipe, bow pierces 1,
  staff +20% blast, quill 4 drops. Bow `pierce` counts Scribbles hit in total
  (1 = no piercing): Epic 2, Legendary 3. Ricardo felt arrows were strong but chose to keep
  Legendary at 3 (Dec 16). `GameState.perk()` returns it for Epic and Legendary.
- **Late-game Ink sink:** 75-minute pro sims maxed every Sketchbook upgrade and sat on 28–113
  unspent Ink while stuck at Lines 27–29. The core upgrades now go higher: Sharper Lines, Quick
  Hand, Thicker Ink and More Shavings to rank 10; Laminated to rank 8. Cards with more than 6
  ranks draw smaller, tighter rank dots. Scribble HP growth softened 1.09 → 1.085 per Line.
  After both (75-min sims, 4 seeds): pro reaches Lines 27–32 and one run beat the Line 30 boss
  at 73 min (before: 27–30, none past 30); active without New Page reaches 20–24.
- **Weapon skills and stickers (Dec 16):**
  - Every family has a skill (`skills` in balance.json) that charges with each attack and fires
    by itself when full: blade **Whirlwind** (8 hits, hits everything around ×2), bow **Volley**
    (10 hits, 7-arrow fan), staff **Meteor** (5 hits, ×3 blast, ×1.7 radius), pen **Ink Flood**
    (8 hits, big ink puddle), throw **Ricochet Storm** (7 hits, 10 bounces), beam **Overcharge**
    (6 hits, ×2.5 width, ×2 dmg), aura **Big Pulse** (6 hits, ×2 radius and dmg), trap **Snap!**
    (4 hits, sets off every trap at ×2.5 radius). If there's nothing to hit it stays charged.
    `WeaponRing._charge_skill` / `fire_skill`; the charge is a coloured arc along the ring under
    each weapon, glowing when ready; the skill name pops up when it fires.
  - **Stickers** (`stickers` in balance.json): slots by rarity 1,1,2,2,3,3. Kinds: Fire, Snowflake,
    Bolt (element, only if the weapon has none), Lucky Star (+8% crit), Double Tap (15% to attack
    again at once), Fangs (heal 1% max HP per kill), Battery (+30% skill charge), Gold Star (+15% dmg).
    Drops: elites 40%, Smudges 30%, bosses always. Loose stickers live in `GameState.stickers`
    (saved; cleared on a New Page). Margin: pick up a weapon to see its skill, peel its stickers,
    or stick loose ones on. Weapon cards show ●○ slots. Merging hands the eaten weapons' stickers back.
  - Sims after skills and stickers (30 min, 4 seeds): pro Lines 21–29, active ~20: about the same as before.
- **Title screen (Dec 16):** `scripts/ui/title_screen.gd`, the first thing shown on every launch
  (under the loading card): title, the Doodle with weapons circling, a big yellow sticky-note
  **Play** button, "Best: Line N" and "Now on Page P · Line L", and the Settings gear (opens the
  same Settings screen). The fight is paused until Play. Skipped in headless runs and with
  `-- --no-title` (use that in capture scripts). Ricardo decided: **no "stop run" button** in Settings.
- **Bottom bar rework (Dec 16):** the "Page" tab is gone: the fight is the default view. Tabs are
  now Margin, Pencil Case, Sketchbook, Field Guide, **Bookshop** and **Hall of Fame** (notes 112 px
  wide so six fit). Every screen closes from a dog-eared top-right corner with a pencil ✕
  (`PageCloser`; `NotebookScreen.close_requested`), or by tapping its tab again.
  - Bookshop: placeholder list of cosmetic items, nothing for sale (what to sell is Ricardo's call).
  - Hall of Fame: your records now; other players' best runs need online saves/backend (ties to the
    cloud-save decision).
- **Doodle Studio v1 (Dec 16):** Bookshop → "Open the Doodle Studio". Players draw their Doodle's
  head (10 pen colours, Fine/Medium/Bold, eraser, mirror, undo, clear) on a board whose dashed
  circle is the usual head size; the drawing area reaches 3 head radii (`DoodleSkin.SPAN`), so
  custom heads read as chunky cartoon heads even at fight size. Plus a body ink colour. Live
  previews close up and at fight size. Saved as strokes in `Sketchbook.skin` (kept through New
  Pages; `DoodleSkin.sanitize` cleans loads; caps 120 strokes / 6000 points). Shown on the fight
  Doodle and the title screen. "Use the classic Doodle" switches back but keeps the drawing.
  Labelled premium, free while the game is being made (no purchases exist yet). The fight pauses
  while the Studio is open.
- **Doodle Studio v2 (Dec 16):** two modes. **Draw anything** (`mode: "free"`): one whole drawing
  (a dog, a robot...) replaces the stick figure; it's a box as tall and wide as the figure,
  standing on the bottom line, and moves as one piece (hops and sways when walking, breathes,
  leans into attacks, squashes on hits, flips with facing, crossed out and fades when erased;
  `StickFigure._draw_free`). **Dress the Doodle** (`mode: "parts"`): drawings on the head, body
  (neck→hips), arms (shoulder→hand) and legs (hip→foot) ride on the bones and bend at elbows and
  knees (`DoodleSkin.draw_part`); both arms share one drawing, as do both legs; "Stick line" per
  part hides the plain line under it. The fight-size preview walks in place.
- **Performance pass (Dec 16):** the browser game lagged and froze in busy fights. Cause: every
  `draw_polyline`/`draw_circle`/`draw_arc`/`draw_colored_polygon` is its own GPU draw call (an
  antialiased polyline is 3), so a fight sent 900–1,400+ draw calls a frame. Fixes:
  - `Ink.line`, `Ink.disc`, `Ink.arc` and `Ink.fill` draw with `draw_line` segments and 4-point
    `draw_primitive` pieces, which Godot batches into one call. Use them, never the raw calls,
    in anything drawn during a fight. Now ~100 draw calls at Line 16, ~200 at Line 40.
    `Ink.dot` (a texture quad) is for things made only of dots, like ink stains.
  - Ink stains and damage numbers are drawn once, then only scaled/moved/faded (`modulate`).
  - At most 50 ink stains on the page (`Battlefield.MAX_STAINS`; the oldest goes).
  - In a crowd (16+ Scribbles) each Scribble redraws its pose every 2nd frame, 36+ every 3rd,
    staggered (`StickFigure.crowd`, `crowd_throttle`); movement stays smooth. Never the Doodle.
  - The crit hit-stop freeze was removed.
  - How to measure: `Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME` in an xvfb run (the
    software renderer's frame times say little); CPU in a headless run, hiding layers to A/B.
- **Spawns from every side (Dec 16):** Scribbles used to start at a random point on the page's
  edge, so on a tall phone screen most came from the long left/right edges and it often felt
  one-sided. Now each one comes from the next step round the Doodle (golden angle + jitter),
  at the same distance all round (`waves.spawn_radius` 560, or the page edge if nearer).
  Swarms and rows take the next side from a shuffled bag of all 4 sides each burst ("swarms
  from every side!"). Measured: even over all 4 sides in portrait and wide windows.
- **Books and Pages, part 1 (Dec 16):** on screen, Lines are now Pages and every 10 make a
  Book: Line 14 shows as "Book 2 · Page 4", and the boss is the Book's last page. The prestige
  reset "New Page" is now **New Edition** ("3rd Edition"). Decided by Claude with the doc's
  recommendations (Ricardo can still change them): New Edition, always 10 pages per Book, no
  replaying pages for now. The code still counts `line`; helpers `GameState.book_of/page_of/
  page_label/page_words/edition_name`, `PAGES_PER_BOOK`. Saves are unchanged (same numbers, same
  keys), so no migration. HUD: "Book 2 · Page 4" heading and the Book's 10 pages as boxes next to
  "Scribbles left" (ticked, current circled, boss face last). Past the last built world its paper
  carries on but a new Book is still announced ("Book 5: Sticky Notes, continued"). Returning
  players get a one-time note.
- **The Bookshelf (Dec 16, `bookshelf_screen.gd`):** the map screen. A shelf of Book spines in
  each world's color (gold ribbon = finished, the current one sticks up, grey "?" = locked, one
  locked spine past the furthest Book). Tap a spine: that Book's 10 pages on its own paper
  (ticked = done this Edition, red bookmark = current, boss face on 10, faded once beaten), its
  boss (??? until met) and the Scribbles that first turn up there. Opens by tapping the HUD's
  "Book 2 · Page 4" heading, or "Open the Bookshelf" on the title screen.
- **Theme packs (Dec 17):** how a Book looks is data: `themes` in balance.json, and each world
  picks one with `"theme"` (was `"paper"`). A theme has a `spine` color (Bookshelf), a `paper`
  block (`drawer` + optional colors `base/rule/margin/hole/stain`, each with a `_night` variant;
  a missing one falls back to the `Ink` palette), a `decor` list (shared decorations in
  `scripts/world/papers/decor.gd`: margin, holes, coffee_ring, glue_strip, chalk_ledge), and an
  optional `ink` palette (+ `ink_night`) for dark Books, applied by `Ink.apply_theme` on top of
  day/night (the UI restyles through `Settings.changed`, like Night mode). Drawers are one small
  file each in `scripts/world/papers/` (`lined`, `graph`, `napkin`, `sticky`, `board`) with
  `static func draw(ci, rect, theme, scale)`; `BookTheme.draw_page` draws page + decor, at any
  scale, so the Bookshelf thumbnails reuse them. A demo `chalkboard` theme exists (dark green,
  chalk ink, chalk ledge) but no Book uses it yet. **A new Book's look is now: a theme block, maybe
  one drawer file (~20-60 lines).** Not done yet from the plan: per-theme stroke styles (chalk,
  pixel), tools (cursor, duster), Scribble skins and sound variants.
- **Margin Notes (Dec 17):** run perks. On Page 5 of every Book and right after every boss
  (`margin_notes.offer_pages` [5, 1]), the fight pauses and 3 sticky notes drop in; pick 1, it
  lasts until the New Edition, and picking the same note again stacks it. If nobody taps for 8 s
  a pencil line runs out and the note you've picked most (else the first) is taken. Once per page
  per Edition (`GameState.notes_upto`), so being erased and replaying doesn't farm them. 12 notes
  in `balance.json` (damage, attack speed, HP, armor, shavings, ring size, crit, skill charge,
  sticker drops, Friend speed, heal per page, Glass Pen); "Best Friend" only with a Friend along.
  Effects: `GameState.note_bonus(key)` in `recalculate()`, `hit_bonus()`, the skill charge, sticker
  drops, the Friend's timer and the per-page heal. Picker: `margin_notes_picker.gd` (waits for a
  rare-weapon reveal to finish). Active notes are listed on the Margin tab. Headless runs (tests,
  sim) pick at once.
- **Page events (Dec 17):** about 1 page in 4 (`page_events.chance`) from Page 3 on, never on a
  boss page, gets a twist that pays ×1.5 shavings (`reward_mult`). The HUD shows an orange tag
  under the HP bar. Ink Rain (shadows, then blots that hurt the Doodle and Scribbles), Windy Page
  (every shot drifts with `events.wind`: projectile.gd and enemy_shot.gd), Coffee Spill (puddles;
  `Battlefield.slow_at(pos)` slows the Doodle and Scribbles), Lights Out (from Page 6: only 250 px
  around the Doodle is lit, the HUD band stays lit, announcements turn light), and Double Elites
  (from Page 8). All of it lives in `scripts/world/page_events.gd` (a PageEvents node, plus an
  "EventGround" layer under the actors). `Battlefield.forced_event` forces the next one (tests and
  screenshots). Ends when the page is cleared, the Doodle is erased or a page starts.
- **Path fork (Dec 17):** when Page 7 of a Book starts (`page_paths.fork_page`), the game pauses
  for "Which way?": Treasure Page (×0.6 Scribbles, ×3 shavings per kill, a sticker when cleared),
  Challenge Page (a forced page event + an Elite, ×2.5 page shavings) or Rest Page (heal to full,
  ×0.5 Scribbles). Idle: the first (Treasure) after 8 s. Once per page per Edition
  (`GameState.paths_upto`), and `GameState.path` is saved. `PathPicker` extends
  `MarginNotesPicker` (now with overridable `_take/_auto/_heading/_card_text/_card_color`) and waits
  for the notes picker. The HUD tag shows the path too.
- **Boss phases (Dec 17):** each boss has `phases` in balance.json: at 66% and 33% HP it roars
  (red glow, "ANGRY!", shake, boss sound, a 1 s breather) and its stats change (`set`:
  attack_interval/speed/windup/slam_radius/summon_interval/blink_interval/armor_regen `_mult`,
  `shot_count` for a fan of shots, `max_armor_add`). Eraser Spawn 3 then 5 crumbs and faster;
  Compass bigger circles then quicker strikes; Big Spill 3 drops then twice the Crumbs; Old
  Sticky a 4th note then 3-note fans and more blinks. Notches on its HP bar show the phases to
  come; red anger marks by its head show the ones passed. `Enemy.enter_phase()`.
- **Book stars (Dec 17):** 3 per Book, kept forever in `Sketchbook.stars` ({"2": ["boss", ...]}):
  beat the boss; "clean" (not erased since the Book's Page 1: `GameState.erased_in_book`, set by
  `apply_setback`, cleared when a Book's Page 1 starts, saved); "healthy" (≥50% HP when the boss
  dies). `GameState.boss_beaten_stars()` runs on the boss kill; each new star pays
  `ink_share` (0.5) × that Book's boss Ink, once ever. Bookshelf: 3 little stars under each spine,
  a star list with how to earn them in the Book section, and the total in the status line
  (`BookshelfScreen.draw_star`). Roadmap item 7 (page events and special pages) is now complete.
- **Bomb family (Dec 17):** the first of the new weapon families (roadmap todo02). Bombs are
  lobbed (`Bomb` node, `scripts/combat/bomb.gd`) at the thickest crowd in range
  (`Battlefield.densest_near`), land, show a dashed ring in the weapon's colour while the fuse
  fizzes, then `blast()`. Chalk Dust Bomb (graphite: smudges), Water Balloon (frost, short fuse,
  big splash), Ink Grenade (ink + a poison puddle Trap). Skill "The Big One": one giant bomb,
  ×2.6 radius, ×4 damage. Art: `bomb`, `balloon`, `grenade` in weapon_art.gd. **Weapons now have
  an optional `first_line`:** `GameState.weapon_types()` only drops types reached in any Edition
  (bombs from Book 3, line 21), and `announce_new_weapons()` says so once ever (stat
  `family_<id>`).
- **Gun family (Dec 17):** drops from Book 4 (line 31). A gun fires its `magazine` fast (each
  shot sets the normal cooldown), then waits `reload` seconds (`Slot.ammo`; it also tops up
  quietly after 1.5 s with nothing to shoot). A pip bar by each gun shows the shots left, or the
  reload filling. Shots are the new "bullet" projectile kind (a short ink dash). Staple Gun
  (10, pins 0.3 s), Squirt Pen (ink, 12), Nail Gun (pierce 2, 8), Rivet Rifle (18 dmg, 4, long
  range). Perks: +4/+8 magazine (rifle +2/+4). Skill Full Auto (24 hits to charge): 1.2 s spinning
  spray, a shot every 0.04 s at ×0.7 (`WeaponRing._full_auto`).
- **Launcher family (Dec 17):** drops from Book 5 (line 41). `WeaponRing._launch()` fires a
  Projectile of kind "missile" (homing onto `lock`, an aoe blast on hit or at max range) or
  "cannonball" (`"shot": "cannonball"`: no homing, `pierce`, big `knock`). New Projectile fields:
  knock, lock, wobble, sparkles/sparkle_damage (`_burst()` throws glitter quill drops). Bottle
  Rocket (fire, wobbly), Pirate Cannon (through 4, knockback 380), Firework Launcher (glitter, 6
  sparks). Skill Barrage (6 hits): 8 missiles fanned out, each locked onto one of the nearest
  Scribbles in turn.
- **Flame family (Dec 17):** drops from Book 6 (line 51). Every 0.25-0.3 s a short cone
  (`cone_degrees`) hits everything in it for a little, with the element (burn stacks, frost
  freezes); drawn as `InkEffect.Kind.FLAME` puffs (`Battlefield.spawn_flame`). Hot Sauce Sprayer,
  Dragon Kettle (longer, narrower), Frost Spray (frost). Perks `reach_mult` (flame reach is like a
  blade's: `weapon_range`). Skill Dragon's Breath (30 hits): 2.5 s sweeping all the way round
  (`WeaponRing._dragon_breath`, same `auto_*` slot state as Full Auto), then 8 fire puddles in a
  ring (`Trap.slows = false` unless frost).
- **Bolt family (Dec 17):** drops from Book 7 (line 61). `Battlefield.lightning_strike()`: a
  long ZAP from the sky (or from `sky`) onto a random Scribble in range (any side, no cone),
  then `chains` jumps, each to the closest unhit Scribble near any hit one (so it spreads
  through a crowd), ×`chain_mult` each; only the first hit carries the element (spark then adds
  its own chain). Static Balloon (2 jumps), Charging Cable Whip (10 short jumps), Thundercloud in
  a Jar (slow, 26 dmg, blast 50). Perks `chains_bonus`. Skill Thunderstorm (7 hits): a cloud
  drawn over the Doodle (`WeaponRing._draw_cloud`) strikes 12 times in 4 s out of the cloud.
  **All 5 planned families are in** (bomb B3, gun B4, launcher B5, flame B6, bolt B7). Remaining
  named weapons from big_vision.md (Zip Bomb, Firewall, Pixel Blaster, Tesla Pencil, Comet
  Launcher, Black Hole Bomb...) belong to Books that don't exist yet.
- **Gems (Dec 18):** a tier above Stickers (big_vision.md section 6, option B). A gem is a
  `"kind:tier"` key ("ruby:2" = Polished Ruby). Tiers Chipped, Polished, Brilliant, Flawless,
  Radiant; 3 of one merge into 1 of the next (`GameState.merge_gems`). The pouch is
  `Sketchbook.gems` (saved there, **kept forever**): a New Edition (`start_page`) and merging a
  weapon away hand socketed gems back (`return_gems`). Sockets by rarity `gems.sockets`
  [0,0,0,1,1,2] (Epic 1, Legendary 1, Mythic 2) up to `gems.max_tier` (Epic Polished, Legendary
  Brilliant, Mythic Radiant). `socket()`/`unsocket()`/`socket_block()` mirror stick/peel; saved
  in `w["gems"]` (`_clean_weapon` puts gems that no longer fit back in the pouch). 5 kinds, each
  with `values` per tier: Ruby (kills can explode, `explode_radius`/`explode_damage`), Sapphire
  (crits freeze, half on bosses), Topaz (crits arc to N more, `Battlefield.gem_arc`), Onyx
  (execute non-bosses under X% HP, "EXECUTE!"), Amethyst (skill charge, in `_charge_skill`).
  Hits get them via `hit_bonus()` keys gem_explode/gem_freeze/gem_chain/gem_execute, handled in
  `Enemy.take_hit` (follow-up hits pass no bonus, so no endless chains). Drops from line
  `gems.first_line` 21 (Book 3): every boss, 8% of Elites ("GEM!" text + announce + hint "gem").
  **Never sold** (money rule). UI: a Gems section in the Margin under the stickers (sockets, the
  pouch with descriptions, Merge 3 → buttons), ◆/◇ next to the rarity on weapon cards (cards
  are 270 tall now), little diamonds on ring weapons. Not done yet from the vision doc: Emerald,
  Opal, Diamond, Moonstone, and "skill fires twice".
- **Save codes + cloud save groundwork (Dec 18):** Ricardo chose "prep now, connect later".
  `SaveGame.snapshot()` is the one save dict (device, code, cloud). Save codes
  `"LD1.<sha256 first 8>.<gzip+base64 JSON>"` (`encode`/`decode`, `export_code`/`import_code`,
  `replace_with` + `loaded` signal); a cut-off code is refused by the checksum. Settings →
  Saving → Save code: Copy (clipboard + a selectable box) / paste + "Load this code" (tap twice).
  `SaveGame.is_ahead(a, b)` picks the save that got further (best_line_ever, pages, ink, then
  saved_at). **CloudSave autoload** (`scripts/autoload/cloud_save.gd`): Firebase over REST, so no
  plugin. Anonymous guest sign-up (identitytoolkit), token refresh (securetoken), one Firestore doc
  `saves/<uid>` holding the save code + best_line/edition/saved_at, upload every
  `upload_every_seconds` and on pause, on start a cloud copy that's ahead is loaded, in-app
  delete. Account kept in user://cloud_account.json. **Off until `data/cloud.json` has
  firebase_api_key + firebase_project_id** (Ricardo creates the project: docs/cloud_save_setup.md,
  rules included). **Live since Dec 18:** Firebase project "Last Doodle"
  (`project-6d908a9e-45c3-4900-af8`, Blaze plan with a €5/month budget alert), Anonymous sign-in on
  (auto clean-up off), Firestore `(default)` in production mode with the rules from the doc. Checked
  over REST with throwaway guests: sign-up, write/read own save OK; another guest's read and a
  non-string `code` are refused (403). Not yet checked from inside the running game.
  Google/Apple account linking is later.
- **Hall of Fame online (Dec 18):** after each cloud backup, `CloudSave.post_score()` writes
  `scores/<uid>` = {name, best_line, edition, kills}; name is a made-up guest name from the uid
  (`guest_name`: "Sleepy Pencil #4821", 20 adjectives × 16 nouns × 4 digits), so no typed names
  to moderate yet. Settings → Saving → "Show me in the Hall of Fame" (`Settings.hall_of_fame`,
  default on) deletes the row when off; Delete cloud save removes it too. The Hall of Fame tab
  (`HallOfFameScreen`) shows the top 25 (`runQuery`, orderBy best_line desc) and your place
  (`runAggregationQuery` count of best_line > yours, + 1), refreshed at most once a minute.
  Firestore rules for `scores/` are in docs/cloud_save_setup.md and published on the live project.
  Checked live: own row writes, others' rows/extra fields/best_line 0 refused, unsigned reads
  refused, the game's own GDScript flow (start → board → hide → delete) works. **Not cheat-proof:**
  rules only check the shape; a server check (Cloud Function) is needed before prizes.
  Also fixed: `delete_account` sent the Firebase token as a Bearer header, which identitytoolkit
  rejects (401), so the guest account was never deleted; it now goes in the body only.
- **Book 5: Retro Desktop (Dec 18):** world `desktop` from Line 41 (so Book 6+ is "Retro
  Desktop, continued"), `"tools": "digital"`. Theme `desktop`: drawer `papers/desktop.gd` (pale
  teal wallpaper, pixel grid, scanlines; night variant) + decor `desktop_icons` (My Doodles
  folder, Recycle Bin, notes.txt; skipped on Bookshelf thumbnails). Scribbles (Enemy `body`
  "window"/"bug"/"spinner"): **Pop-up Window** (flier, keeps range, blinks closer, throws
  `"shot": "error"` shots = little error dialogs in `EnemyShot`), **Bug** (groups of 4, fast,
  zigzag, never an Elite), **Loading Spinner** (slow, a loading bar fills, then it summons Bugs).
  Boss **The Frozen Window** (Line 50): throws errors, spills Bugs; at 2/3 "Not Responding"
  (2 frosted panes = armor_hits that regrow), at 1/3 crashes (blue screen face, 5 errors a throw,
  starts blinking). Boss phases now also take plain `blink_interval`/`summon_interval`/
  `armor_regen` values to switch on things a boss didn't do before. In the digital world
  `RedrawPen.digital` draws a mouse cursor with a pencil badge and `EraserTool.digital` a
  marching-ants selection box dragged over the Doodle + a "Delete" key, deleting it as pixels.
  The "Click" weapon family is below.
- **Click weapon family (Dec 18, Book 5):** family `click`, drops from Line 41/42. **Cursor
  Clicker** (art `clicker`, fast single clicks on the nearest Scribble; perks add targets, so a
  Legendary clicks 3), **Drag Select** (art `selectbox`, drags a marching-ants box of `box` half
  size around the nearest Scribble and hits all inside; perks grow the box), **Delete Key** (art
  `deletekey`, slow, goes for the toughest Scribble in range, deletes it outright under `execute`
  HP share). Skill `click` "Select All": a page-wide selection box ("Ctrl+A: Select All") that
  hits every Scribble. Visuals are `InkEffect` kinds CLICK (rings + arrow cursor) and SELECT
  (marching-ants box) via `battlefield.spawn_click/spawn_select`; `enemies_in_box` finds targets.
- **Book 6: Phone Screen (Dec 18):** world `phone` from Line 51, `"tools": "touch"`. Theme
  `phone`: drawer `papers/phone.gd` (lavender lock-screen wallpaper, warm glow, blurry light
  spots; no lines) + decor `phone_apps` (Camera, Chats, Clock icons down the left). Scribbles:
  **Notification** (`from_top`: always spawns above the Doodle and drops in; bursts into 3
  **Badges** via `splits_into`; Badges are `spawnable: false`), **Typing Bubble** (keeps range,
  `windup` fills its "..." and locks its aim, so the message (`"shot": "bubble"`) flies where you
  were), **Low Battery** (`drain_radius`/`drain_mult`: while the Doodle is inside its red dashed
  circle, `Battlefield.weapon_drain()` slows every weapon's cooldown to half and the ring turns
  red with a low-battery icon). Boss **The Group Chat** (Line 60): a stack of reply bubbles =
  `armor_hits` 3 that regrow (`armor_text` "popped"), summons Notifications; at 2/3 "is typing...
  a lot!" (3 messages a throw), at 1/3 "TURNED ON ALL CAPS!" (red, 5 a throw, 4 bubbles).
  `RedrawPen.touch` / `EraserTool.touch` draw a fingertip with a glowing swipe trail
  (`scripts/world/finger.gd`); the eraser swipes side to side and wipes the Doodle off as sparks.
  The HP bar is a battery here (world `"hp_bar": "battery"`, `Hud._draw_battery_bar`): green,
  yellow below half, red and blinking below a quarter, lost charge drains away as a pale slice,
  a lightning bolt while it refills. Not done: a Lightning weapon family (Bolt already covers it).
- **Book 7: The Arcade (Dec 18):** world `arcade` from Line 61, `"tools": "pixel"`. Theme
  `arcade` has an `ink` block (light Doodle ink on the dark screen, like the chalkboard theme);
  drawer `papers/arcade.gd` (near-black, purple pixel grid, scanlines, dark corners) + decor
  `arcade_credit` (pixel stars, "CREDIT 00" / "PRESS START"). Scribbles are pixel sprites
  (`Enemy._sprite` draws rows of "#"/"o"/"x"): **Block Invader** (`formation` 5: spawns as a row
  across its path via `Battlefield._spawn_formation`, all sharing one hop timer; `step_interval`
  makes it hop instead of walk; shoots `"shot": "pixel"`), **Pixel Slime** -> 2 **Slime Blocks**
  -> 2 **Slime Bits**, **Bouncer** (`bounce`: flies straight, reflects off the screen edges,
  turning 30% toward the Doodle each bounce, hurts on contact and bounces off it). Boss
  **The High Score** (Line 70): pixel digits = `armor_hits` 4 (`armor_text` "-1000"), summons a
  row of Invaders; at 2/3 "NEW HIGH SCORE" (+2 digits, 3 shots), at 1/3 "BONUS ROUND" (+1
  digit, red flashing digits, 5 shots, faster). `RedrawPen.pixel` / `EraserTool.pixel` are an
  8-bit pencil and a blocky eraser with square crumbs. Not done from the vision: coins instead
  of shavings, a "Ready?" countdown page turn. The vision's "Mythic gems from here" doesn't fit:
  gem tiers go by weapon rarity, not Book.
- **Book 8: Neon City (Dec 20):** world `neon` from Line 71 (default pen/eraser, light ink from
  the theme's `ink` block). Drawer `papers/neon.gd` (dark sky, skyline of glowing pink/cyan tube
  buildings with lit windows, stars) + decor `neon_signs` (HOTEL down the left, an OPEN box).
  Glow helpers in Enemy: `_neon(points, col, width)` and `_neon_letter(...)`. Scribbles:
  **Flicker** (stick figure; `flicker_on`/`flicker_off`: while dark `phased` is true, it fades to
  12% and `is_targetable()`/`take_hit` ignore it), **Sign Snake** (body "snake", `snake_text`
  "OPEN": its letters are laid along `_trail`, the head's past path; only the head is hittable;
  the word flips so it always reads left to right), **Neon Moth** (`eats_beams`: in
  `Battlefield.beam` hits are sorted nearest first and a moth stops the beam, heals by half its
  damage and shows "nom!"). Boss **The Broken Sign** (Line 80, "DINER"): phases use
  `"drop_letters": 2`, so `Battlefield.drop_letters` pulls the last letters off `word` and spawns
  them as **Fallen Letters** (`neon_letter`, tough walkers); shoots `"shot": "spark"`, summons
  Moths, hangs more crooked each phase.
- **Book 9: The Star Chart (Dec 24):** world `starchart` from Line 81 (vision table's Book 13,
  built 9th), `"drift": 0.2` = the Doodle's projectiles turn 0.2 rad/s (low gravity; set in
  `_start_line` as `Battlefield.drift`). Drawer `papers/starchart.gd` (navy, curved coordinate
  grid, stars, 3 dot-to-dot constellations, a sun with dashed orbits, a ringed planet).
  Scribbles: **Constellation** (body "constellation": a stick figure of twinkles on dashed
  lines; `splits_into` 3 **Loose Stars** `star_bit`), **Comet** (`comet`: `_comet_move` flies
  straight at where the Doodle is, re-aims once 140 px past the page edge, tail from `_trail`,
  contact damage), **Satellite** (`orbit`: at its `keep_range` it circles the Doodle and shoots
  sparks). Boss **The Black Hole** (Line 90): `pull`/`pull_radius`; `Battlefield._pull_doodle`
  drags the Doodle in (up to 55 px/s, more close up) and hurts it (30% damage every 0.5 s)
  within 0.45× its size; `Battlefield.hole` also bends projectiles in (1.6 rad/s within 420 px).
  Phases `pull_mult` 1.4 / 1.3, 3 and 5 sparks, summons Comets. Space weapons (`"space": true`,
  own announcement via the `set_space` stat): **Comet Launcher** (launcher, `"shot": "comet"`
  projectile kind, fire), **Black Hole Bomb** (bomb with `pull` 150: while the fuse burns it drags
  non-boss Scribbles within 2.2× its radius in), **Orbital Laser** (beam, range 950, fires any
  direction; the vision had it Mythic-only, here it's a normal drop from Line 82).
- **Book 10: The Chalkboard (Dec 24):** world `chalkboard` from Line 91 (vision's Book 5, built
  10th), reusing the old `chalkboard` theme (drawer `board`, decor `chalk_ledge`), `"tools":
  "chalk"`: `RedrawPen.chalk` (a chalk stick dropping dust) and `EraserTool.chalk` (a felt board
  duster, pale smear instead of crumbs). `Enemy._chalk(a, b, col, w)` draws a broken, dusty chalk
  stroke. Scribbles: **Times Table** (a × on legs; `double_hit` 0.25: its melee hit lands again
  0.25 s later if still in reach), **Pop Quiz** (a "?"; `swap_interval` 4: `Battlefield.quiz_swap`
  swaps it with a random non-boss Scribble), **Chalk Dust** (`dust_radius` 120: the Battlefield
  keeps `_dust` each frame and `hidden_in_dust` makes everything inside untargetable; the cloud
  itself can be hit). Boss **The Final Exam** (Line 100): `questions` 3 =
  `Battlefield.write_questions` puts 3 **Exam Questions** (stationary, they shoot) round it; while
  any is alive `damage_taken_mult` × `question_shield` 0.15 (a dashed chalk ring shows it);
  both phases write 3 more; summons Pop Quizzes; its grade box goes ? → D → F. Weapons: **Board
  Duster** (bomb, graphite, leaves a dust puddle) and **Abacus** (throw, 4 bounces).
- **Book 11: The Blueprint (Dec 24):** world `blueprint` from Line 101 (vision's Book 6), theme
  `blueprint` (light ink on blue), drawer `papers/blueprint.gd` (fine white grid with a bold line
  every 5th, dimension lines with arrows and sizes, a cog, an L bracket, a title block). Blueprint
  Scribbles are drawn with `Enemy._bp` (a ruler line plus a faint construction-line ghost).
  **Gearling** (body "gear", reuses `bounce`), **Drafting Triangle** (`gear: "triangle"`:
  `blocks()` stops any shot coming from the left or right, |x| > 0.6; above/below get through),
  **Measuring Tape Worm** (`dash_interval` 3: `_tape_move` shoots out at 4× speed for 0.45 s, then
  reels back at 1.5× for 0.6 s; only the metal end is hittable; the tape is drawn along
  `_trail`). Boss **The Machine** (Line 110): `builds` ["legs", "arms", "cannon"], `build_time` 9:
  `_build` spawns a **Machine Part** (`Battlefield.spawn_part`, the part kind in `word`, its
  `part_progress` drawn as dashed lines filling in and a red ring); if the part is still there
  when time's up it snaps on (legs ×2.2 speed, arms +2 shots, cannon ×1.4 damage and 25% faster
  attacks); if it's broken first, the Machine starts that part again with 1.5× the time. Weapons:
  **Set Square** (throw, returns like the Protractor) and **Laser Level** (beam, spark).
- **Book 12: The Treasure Map (Dec 24):** world `treasure` from Line 111 (vision's Book 7),
  theme `treasure` (brown ink on parchment), drawer `papers/treasure.gd` (stains, burnt edges, an
  island coast, a dotted trail to a red X, a compass rose, "here be scribbles"). **Skeleton
  Doodle** (`rebuilds` 0.5: `_on_enemy_died` puts a new one in its place once, `rebuilt` true, half
  HP, `reveal` -1 so the bones fly back together first), **Sea Serpent** (`dive` [2.4, 2.0]:
  `_serpent` keeps it `phased` (unhittable, drawn as ripples) and swimming at 2× speed for 2.4 s,
  then up beside the Doodle for 2 s), **Parrot** (`steal` 4: its melee hit calls `_steal`, taking 4
  kills' worth of shavings (never more than you have); `_flee` then flies it off the page, where
  the shavings are lost; kill it first and `_on_enemy_died` gives them back). Boss **The Ink
  Kraken** (Line 120, `tentacles` 4 → 5 → 6 by phase, `surface_time` 9): `_kraken` keeps it
  `phased` in its ink pool while `Battlefield.raise_tentacles` has **Kraken Tentacles** up round
  the edges (stationary, `gear: "tentacle"` = the Compass's mark-then-slam); once
  `tentacles_left()` is 0 its head comes up for 9 s, then it sinks and raises a new set. Any boss
  now takes its non-spawnable helpers with it when it dies (parts, questions, tentacles).
  Weapons: **Anchor** (blade, slow, 150° swing, `knock` 320: blades now read `knock`) and
  **Spyglass** (beam, range 1100, glitter).
- **The Last Page (Dec 24), endless:** world `last_page` from Line 121 with `"endless": true`,
  theme `last_page` (a white page; `papers/last_page.gd` draws faint doodles from every Book, more
  the further your best Line). On an endless world `_pick_enemy_type` ignores the `world` filter
  (every Book's Scribbles), every page rolls an event (like a challenge path), and
  `boss_for_line` picks an old boss: the list of every world's boss, index `(book × 5) % n`, which
  never gives the same one twice in a row. Book numbers carry on (Book 13, 14...). The Hall of
  Fame's best Line is the natural ranking.
- **Wardrobe: head, body, legs (Dec 24):** clothes are 3 slots the player mixes freely
  (`slot` on every outfit in cosmetics.json; Store.equipped = {head, body, legs, ink}; old saves'
  single `outfit` goes into its own slot). A *set* (`sets`: Santa, Police, Robber, Knight, Chef,
  Wizard) is one piece per slot: €1.99 for the 3, or €0.99 a piece, plus loose pieces (T-shirt,
  Hoodie, Cape, Space Suit, Jeans, Sneakers, Rain/Moon Boots). Body pieces draw on the torso and
  arms, legs pieces on the legs (`Outfits`, DoodleSkin "parts" bones), so Santa's head + the
  Robber's stripes + Police trousers just work, on the classic Doodle and on Studio drawings.
  Bookshop: mirror → Wardrobe (one row per slot, cards crop to that part of the Doodle; tap to
  wear, tap again to take off) → "Today": a showcase of 3 sets + 7 pieces, deterministic per
  local date (`Store.showcase(day)`, fixed shuffled order, everything back within 5 days), with a
  small clock for the hours left. No FOMO pop-ups, no loot boxes; owned things always wearable.
- **Studio stickers (Dec 24):** the Doodle Studio's drawer (bottom) holds every owned wardrobe
  piece as a picture tile. Open it and the board shows the whole Doodle: drag a tile on (or tap it:
  it goes where it's worn) and it sticks to the nearest part (head, body, one arm, one leg; the
  whole drawing in Draw anything), up to 12, on top of the 3 worn slots — three hats stacked,
  glasses on the belly, a sneaker on the head. Drag to move, pinch / corner handle / wheel
  (shift = turn) to size and turn, drop on the bin or hold still to peel off. Saved in
  `Sketchbook.skin.stickers` ({id, on, side, x, y, s, r} in that part's DoodleSkin frame; the
  frames run on straight past a bone's ends) and expanded into strokes by `DoodleSkin._dress`, so
  fight, title, Bookshop mirror and thumbnails all show them; unowned pieces are skipped. One-limb
  strokes ride in `arm_0`/`leg_1`... keys (`StickFigure._bone_strokes`). Free for everyone (not
  behind Studio Pro). First time: a finger drags the first tile onto the head.
- **Studio + wardrobe polish (Dec 24):** the Studio's previews and board wear the worn wardrobe
  too (the full fight look). Stickers stick to the truly nearest part and rest within
  `DoodleSkin.REACH` head radii of it (more above the head, for stacked hats). On a dark page dark
  strokes get a thin light halo (`DoodleSkin.halo`). A drawn torso goes over the arms
  (StickFigure), so Santa's belt, the knight's cross and badges read at fight size; Santa's beard
  hangs from the chin; head pieces grow with a big drawn head (`head_fit`). The open drawer has no
  words (the finger shows how, while nothing is stuck on) and the board grows down to it.
- **Difficulty round 7 (3 h, no changes):** Line 30 passed at 26–36 min; then **every boss from
  Line 40 was a ~1 h wall** (Pad: 48–67 min; Frozen Window: 14–68 min, two still stuck after 67+),
  while the 10 Lines between bosses take only 4–19 min. Best Line in 3 h: 50–58 (Book 12 would be
  ~10 h of active play). So, like the Spill: Pad `armor_regen` 4.5 → 6; Frozen Window HP 170 → 140,
  `summon_interval` 8 → 10, phase-2 `armor_regen` 4 → 6. Round 8 (3 h) checks it.
  **Round 8:** Line 40 took 0–43 min for three agents (was 48–67; Eva, the weakest strategy, 71);
  Line 50 was passed by 3 of 4 (22–62 min; was 2 of 4); best Line in 3 h 50–60. Kept. Regular
  **Archers** (5 base damage, ×1.06 per Line) are now the biggest damage source, even for the
  agents that dodge: next candidate. Round 9 repeats round 8 with new seeds to rule out luck.
  **Round 9** (same values, new seeds): Line 40 31–67 min, Line 50 back to ~1 h+ (2 of 4 passed);
  round 8 was partly luck. **Round 10** (10 agents, two seeds each): archer damage 5 → 4, Frozen
  Window HP 140 → 120. Line 40 median ~40 min (was ~52), archer damage down ~40%; kept. Line 50
  still the wall (3 of 7 failed in 3 h). Round 11 tries Frozen Window damage 8 → 7, final-phase
  shots 5 → 4.
  **Round 11** (8 agents): Line 50 passed by 6 of 8, most in under 40 min (was 4 of 7); one
  agent reached Line 79 in 3 h. Kept. Difficulty tuning paused here: Lines 1–50 now have no
  boss that holds an active player more than about an hour.
  **Round 12 (Dec 24), Books 6–12:** `agent_sim ... start=<line>` begins at a late Line with the
  gear a player would have there (see `_late_start`). With the old growth every agent slid back
  from Line 71/91 to 50–58 within an hour. Now, after `lines.late_from` (50), Scribbles grow
  `hp_growth_late` ×1.01 and `damage_growth_late` ×1.00 per Line (Book base stats still rise);
  1.03/1.015 still slid back. Two sim-only artefacts hid the real walls: the auto-picked Margin
  Note stacked Glass Pen/Overcharge to 90–119 max HP (`GameState.auto_note` now skips notes that
  cost HP when another choice doesn't; this also helps idle players), and the bot never walked to
  Kraken Tentacles / Exam Questions at the page edge (`_dodge` now does). Boss outliers: Final
  Exam questions HP 55 → 30, shield 0.15 → 0.3, damage 10 → 8, final-phase shots 5 → 4; Kraken
  Tentacle HP 55 → 40, damage 9 → 6; Ink Kraken damage 9 → 8 and its head stays up 12 s (was 9);
  Block Invader damage 4 → 3 and Group Chat 8 → 7 (Bruno's walls). Result (20–30 min runs): active
  agents climb ~1.5–2 Lines a minute between bosses; Black Hole, Final Exam and The Machine fall
  first try or in 3–5 min; Carla went 81 → 120 in 18 min without an erasure. With the head up 9 s
  the Kraken held a 300-HP Carla 25+ min (twice) and Diogo 10+ min; with 12 s two Carlas (300
  and 600 HP) beat it first try. Bruno (casual, never moves) is slower (71 → 91 in 25 min, 91 → 110 in 30) and his
  wall is The Machine (Line 110, 20+ min at 300 HP): next candidate. Max HP (300–1200, from the
  Notes) decides boss time more than anything. Biggest damage left: the plain Archers/Shooters
  (22%), as in Books 1–5; the charging Rider ~4%. If the late Books feel too quick, try
  `hp_growth_late` 1.015–1.02 (keep damage at 1.0). Line 121+ (The Last Page) is untuned.
- **Rule (Ricardo, Dec 24): show, don't tell.** Nobody reads text. Whatever the game wants to
  say (story, rewards, tutorials, shop) is animated or shown in pictures; text is a few words at
  most (sound effects, labels, short bubbles).
- **Book comic strips (Dec 24):** the Books' story notes, closing notes and boss taunts are gone;
  each is now a short animated comic strip (`StoryStrip`, `scripts/ui/story_strip.gd`, on the
  reveal layer beside `StoryPage`). A card drops in over the paused fight, 1-3 live panels
  (`StripScene` extends `ComicScene`: the Book's own paper, the real boss Enemy, the player's
  Doodle via DoodleSkin) pop in 1.1 s apart, it leaves by itself ~2.5 s after the last one (a tap
  closes it). Kinds: `open` (page turns, Doodle drops in FWUMP!, looks round "?", the boss's
  silhouette looms with glowing eyes and its word), `boss` (first time a boss is met ever: it
  bursts onto the page and roars; replaces the taunt), `outro` (POW, flash, its POOF word; the
  Doodle cheers and the outfit that boss gives drops onto its head, PLOP!; the page turns to the
  next Book's paper). Sound words per Book: `worlds[].strip` {"loom", "poof"} in balance.json.
  Shown once ever via `GameState.show_strip_once` (ids `story_<world>`, `boss_<boss>`,
  `outro_<world>` in `hints_seen`). The Ink Kraken's outro has no page turn and carries
  `"then": VOLUME_1_END`, so the full Volume 1 page follows it. Strips wait for the cover, the
  launch card and any other overlay with `showing()`; the Margin Notes picker waits for a strip.
  Bookshelf "The Story So Far": per Book, buttons Opening / Boss / Ending replay the strips.
- **Stuck nudge (Dec 24):** `GameState.apply_setback` counts erasures on the same Line; at 3 in a
  row it announces "Stuck here? A New Edition (Sketchbook) pays +N Ink now..." (only if
  `new_page_ink()` > 0), then counts again. Round 7's Ana stayed on Lines 20–27 for 2.5 h without
  ever trying one.
- **Direction (Ricardo, Dec 24):** each Book is a world with its own story; keep that idea. The
  long-term plan (endgame, Volume 2, monetization) is brainstormed in the Claude Doc "The Last
  Doodle: e depois do Livro 12?" (decisions for Ricardo at its end).
- **Floating joystick (Dec 20, Ricardo's request):** movement is no longer "drag to a spot".
  Touch and hold anywhere on the open page and a `Joystick` (`scripts/world/joystick.gd`, a child
  of the Battlefield) appears under the finger; slide and the Doodle walks that way at
  `MOVE_SPEED` scaled by how far the knob is pushed (dead zone 18% of the 70 px radius, then
  35%..100% speed). Past the rim the stick's base follows the finger. Let go and it fades out and
  the Doodle stops. The press is taken in `_unhandled_input` (so UI buttons still win), but
  slides and the release are read in `_input`, so letting go over a button never leaves it stuck.
- **Smooth scrolling (Dec 16):** every notebook screen scrolls through `SmoothScroll`: the mouse
  wheel glides, a finger flick keeps going and slows to a stop, and the content fades into the
  paper at the top/bottom edges (only where there's more to scroll) instead of being cut off.
- **Tests:** `tests/smoke_test.gd`, `tests/economy_test.gd`, `tests/progression_test.gd`, all headless.

## Early-game balance (first pass done)

Tool: `tests/balance_sim.gd` plays the game headless with an **idle** player (never buys anything)
or an **active** player (keeps loot, buys packs, upgrades the weakest weapon), and logs each minute.

```bash
godot --headless --fixed-fps 60 -s res://tests/balance_sim.gd -- active 15
```

Targets for the first 15 minutes, and where the game landed (4 runs each):

| Player | Target | Result |
|---|---|---|
| Idle | Wall around Lines 6–8 | Best Line 7–10; erased mostly on Lines 6–7; never beats the boss |
| Active | Beat the first boss (Line 10) in ~6–10 min | Beaten in 3 of 4 runs, at 6–10 min; best Line 15–17 |

What changed and why:
1. Before tuning, even active players were erased 7 times and never beat a boss, because HP never
   came back between Lines. → Heal 25% max HP after each Line; basic damage 4→3; damage growth
   1.07→1.06; HP growth 1.12→1.11.
2. Active players then stalled at Lines 8–10. Bows and staffs only fired inside a narrow 24–30° cone
   and sat idle most of each rotation, and Line 9 sent 22 enemies. → Aim cones: bow 80°, staff 64°,
   sword 100°; ring speed 1.1→1.4; enemies per Line: 7 + 1 per Line (was 6 + 2); slower spawn speed-up.
3. First Eraser Spawn: HP 200→140, damage 18→12.

### Second pass: a harder start, weapons are earned (Dec 23, Ricardo's request)

Ricardo: the start was far too easy ("a bow and a sword from the start is ridiculous") and weapons
came too freely. He wants getting a good weapon to take farming and boss kills, and to be able to
lose early. Measured first with the simulator (20-minute runs, several seeds), then tuned.

The simulator now also takes a starting loadout and a balance patch, and logs every weapon drop
(time, Line, source) and the lowest HP share on each Line:

```bash
godot --headless --fixed-fps 60 -s res://tests/balance_sim.gd -- active 20 1 bow /path/patch.json
#   4th arg: "default", "bow", "sword", "bow+sword", "none"; 5th: JSON merged over balance.json
```

| Active player, 20 min | Before (bow + sword) | After (bow only, less loot) |
|---|---|---|
| First weapon drop | ~1 min, every run | 2–9 min |
| Weapons dropped | 31–33 | 10–18 |
| First erasure | minute 4–7 | minute 2–4 |
| First boss (Line 10) beaten | 3–9 min | 6–13 min |
| First Epic | 3–9 min | 6–13 min (mostly from the boss) |
| Best Line | 28–30 | 20–30 |

Findings that drove it: before, Lines 1–4 never cost any HP, the first Smudge dropped a weapon at
about one minute, the ring was full of six weapons by minute 10, and only the bosses on Lines
10/20/30 ever erased the Doodle. Idle play reached Line 21, almost as far as active play.
Starting with the sword alone was tested too and is a wall: standing still it never got past
Line 3–6 in 20 minutes and never reached the Lines where loot starts, so it's not used.

Changes: `starting_loadout` is only a Common **Doodle Bow** (the Sketchbook's head-start weapon
still adds one); Smudges from Line 5 (was 3) at 25% a Line (was 40%); Elites drop a weapon 25%
of the time (was 50%); bosses drop 1–2 weapons (was 3–4) weighted `[10, 45, 35, 10, 0]` (was
`[0, 30, 40, 24, 6]`, no more Legendaries from a boss before the gates allow). The first-kill
showcase weapon is kept: beating a boss is the big reward. Not tuned yet: Lines 11–30 still go
quickly once the first boss loot arrives (one seed reached Line 30 in 12 minutes).

### Five-agent playtest, 1 hour each (Dec 24, Ricardo's request)

`tests/agent_sim.gd` plays a fresh save as one of five player "agents" and writes a JSON log of
every weapon drop (time, Line, source, rarity), every decision (merge, upgrade, ring change,
sticker, Sketchbook buy, New Edition), every announcement and a snapshot a minute:

```bash
godot --headless --fixed-fps 60 -s res://tests/agent_sim.gd -- <ana|bruno|carla|diogo|eva> 60 1 /path/out.json
```

Agents: Ana AFK; Bruno casual (menus every 2 min, doesn't move); Carla active (weakest-first,
dodges); Diogo focused (best-first, flips early); Eva farmer (kites, flips late). The report
(an artifact page, "The Last Doodle: teste com 5 jogadores") was built from the logs.
Results after the harder start: first weapon 3:27–10:49; 38–67 weapons in the hour, almost all
after Line 10 (about one a minute, half from Smudges); first Legendary 11–28 min, often the
Line 30 boss's first-kill showcase; 40 of 42 deaths of the deciding agents were on boss Lines
(10/30/40/50); flipping an Edition early held Carla and Diogo back; Bruno (casual) and Eva
reached Line 50. Proposed next (not done yet, waiting for Ricardo): Smudges 25% → 10–12% per
page after Line 10, Line 30 showcase Epic instead of Legendary, HP growth 1.085 → 1.10.

Bug found: Carla's page on Line 8 (3rd Edition, bow + Ruler Blade, Windy) stalled for 19 minutes
with nobody dying. Not reproduced in 40+ retries, so `Battlefield._watch_stall` now guards
every non-boss page: after `STALL_CHARGE` (40 s) with no Scribble gone the stragglers lose
`keep_range`/flicker and charge in; after `STALL_CLEAR` (75 s) the page clears itself (with a
warning). The agent sim logs who was on the page ("stall" entries) to catch the cause.

### Rounds 2 to 4 (Dec 23–24)
Applied the three proposals (round 2, 1 hour each): fewer drops mid-game (Eva 48 → 20), Line 30
became the wall (Diogo 8 deaths there), Eva and Diogo stuck at 30: too harsh. Two stalls, both a
lone **Soggy Scribble** out-healing weak weapons: that was the stall cause. Round 3 (15 min) tried
bad-luck protection: `loot.miniboss_pity` 4 (pages without a Smudge before one is forced, to Line
10) and `miniboss_pity_late` 8; first weapon at 1:22–2:35 (was 3:27–10:49), longest wait without a
new weapon ≤ 4:20. Final (round 4): `miniboss_chance_late` 0.11 from `miniboss_late_line` 11,
`hp_growth` 1.095, Line 30 showcase Epic, pity on, and `Enemy.REGEN_DELAY` (a Soggy only heals
after 2 s without a hit). The full report with every round's numbers and parameters is the
artifact "The Last Doodle: teste com 5 jogadores"; its generator and the raw logs are in the
session scratchpad (`agents/`), not in the repo.
Round 4 fixed the wait for the first weapon (1:25–2:41 for all) and brought Legendaries back (4 of
5), but Line 30 was still a 20–38 minute wall. The Big Spill had more base HP than any other early
boss (150 vs 110–130) and called Crumbs every 7 s: now 125 HP and every 9 s (round 5 checks it).
Also fixed: a boss page could keep the previous page's event.
Round 5 (35 min): Carla passed 30 at minute 26 (was 44), but Diogo and Eva were still stuck after
20 min, and the Spill itself was the biggest damage source for everyone, so its base damage went
7 → 6. **Round 6 (45 min, the 0.9.0 values): all four who reached Line 30 passed it, at 16, 30,
32 and 44 min** (6–29 min there, was 20–38). The next wall is Line 40 (The Sticky Pad, 2–7
erasures each); left as is for now. Next: longer runs to measure Lines 40+.

Known limits: `main.gd` calls `randomize()`, so the simulator's seed doesn't make runs repeatable;
compare several runs. The active bot shops simply, so real players should do a bit better.
Balance beyond Line 15 (Ink pacing, Sketchbook costs, when a New Page pays off) is not tuned yet.

## Publishing: Android and iOS

Full step-by-step guide: **`docs/publishing_guide.md`**. Store rules (fees, tester counts, API
levels) change often, so check the official pages linked there. Short version:

**Android (debug APK for testing, what we've done so far):**
1. In Godot: Editor > Manage Export Templates > Download and Install.
2. Install Android Studio (for the SDK) and a JDK 17+; set both paths in Editor Settings > Export > Android.
3. Project > Export > Android > Export Project with "Export With Debug" → `build/TheLastDoodle.apk`.
   Version 0.1.0 (build 1) was installed on a phone this way. 0.2.0 (build 2, Dec 18, up to Book 6)
   was built headless in a cloud session: `godot --headless --export-debug Android build/TheLastDoodle.apk`
   (SDK in the session scratchpad, JDK 21, Godot's debug keystore). Bump `version/code` each build. 0.3.0 (build 3) adds Book 7; 0.4.0 (build 4) the joystick; 0.5.0 (build 5) Book 8; 0.6.0 (build 6) the harder start; 0.6.1 (build 7) turns on cloud save and the online Hall of Fame (the Android preset needs `permissions/internet=true` for them); 0.6.2 (build 8) the stalled-page safety; 0.7.0 (build 9) the loot pacing and Book 9; 0.8.0 (build 10) a softer Line 30 boss and Book 10; 0.9.0 (build 11) Book 11; 0.10.0 (build 12) Book 12; 0.11.0 (build 13) The Last Page and softer Line 40/50 bosses.

**Android (Google Play release):**
1. Play Console developer account ($25 once, ID check). A new *personal* account must run a closed
   test with 12+ testers for 14 days before production (check current rule).
2. Make an **upload keystore** (`keytool -genkeypair … -alias upload`). Back it up and never commit it.
   Godot keeps its paths and passwords in `.godot/export_credentials.cfg`, which git ignores.
3. Project > Install Android Build Template; in the Android preset turn on **Use Gradle Build**,
   set Export Format **AAB**, check the Target SDK Play requires (API 35+ in 2025), and set the release keystore.
4. Bump **version/code** (+1 on every upload) and **version/name**; export `TheLastDoodle.aab`
   with "Export With Debug" off.
5. Play Console: create the app; fill in the privacy policy URL, ads, content rating, target
   audience (13+), data safety and the store listing (512 icon, 1024×500 feature graphic,
   screenshots); then internal test → closed test → apply for production → staged rollout.

**iOS (App Store):**
1. You need a **Mac with Xcode** (or a cloud Mac / macOS CI) and the **Apple Developer Program** ($99/yr).
2. Create an App ID `com.ricardo.thelastdoodle` and the app in App Store Connect.
3. Godot: add an **iOS** export preset (Team ID, bundle ID, 1024 icon, portrait, privacy manifest);
   it exports an Xcode project.
4. Xcode: automatic signing → run on an iPhone → Product > Archive → Distribute > App Store Connect.
5. TestFlight for testers → fill in age rating, App Privacy and screenshots → submit for review.

**Paperwork that comes with later features:** accounts need in-app account deletion (both
stores), and on iOS usually Sign in with Apple if Google sign-in is offered. Ads need the store
ads/data declarations, a GDPR consent screen and the iOS tracking (ATT) prompt. Purchases need
Play Billing / StoreKit and payout, bank and tax setup.

The export presets live in `export_presets.cfg` (Android and Web today; no iOS preset yet).

## Expanded scope (agreed)

Chosen together at the start of session 2. These are the big pillars beyond the core idle loop;
design them in `The_Last_Doodle_GDD.md` before building.

- **Notebook worlds + story** (first slice done: paper styles and story notes): each world is a kind of paper with its own Scribble families and
  boss: school notebook (now), math notebook (graph paper, number Scribbles), art sketchbook
  (paint blobs), napkin, chalkboard. Beating a world's last boss opens the next notebook. Story:
  a kid is cleaning out their notebook and the Doodle is the last one left; told through short
  margin notes between worlds; at the end the kid keeps the Doodle.
- **Doodle Friends** (first slice done, see Done): collectible companion doodles placed in the ring (a cat that pounces, a
  paper plane that dive-bombs, ...), a second collection next to weapons.
- **Gear + crafting:** hats, capes and shoes with stats (cosmetic versions in the shop); merge 3
  weapons of one rarity into 1 of the next rarity, so spare loot has a use (merging done).
- **Modes + collection:** Daily Page challenge with a leaderboard, Boss Rush, an endless
  "Last Page" mode for late game, a Scribble encyclopedia (done: the Field Guide), and
  achievements with small rewards.

## To do

- **How to pick work (Ricardo, Dec 16):** "just do whatever you think is best, unless I tell you
  otherwise." Claude chooses the next task with the board as a guide, not a strict order.
- **Roadmap board (source of truth for priorities):** https://claude.ai/artifact/RH2B2z8wHR7r61js5DohtH
  (slug `c497f377-f3c6-4023-a353-63887630a72e`, page in `docs/roadmap/index.html`). Ricardo
  reorders and edits it; **read it before choosing the next task** (`db_list` on collection
  `items`: fields title, notes, category, status doing/todo/later/done, priority, where lower = first).
  When a task is finished, set its status to done there too.

- **Skins, gear and names (Ricardo, Dec 16):** a premium **Doodle Studio** where players draw their
  own Doodle (strokes per body part, so it animates; private to the player; cosmetic only).
  **Gear** (helmet, armour, boots, charm) gives stats but is **not drawn** on the Doodle, so skins
  stay clean. Guest by default; linking an account lets you pick a **Doodle name** (first free,
  renames paid). Money rule: real-money prices, no premium currency, never sell gems.
- **Big vision (Ricardo, Dec 16): `docs/big_vision_todo.md`.** Books and Pages with a map
  (every 10 Pages a new Book), many more themed worlds (incl. a digital retro-desktop world with
  a cursor instead of a pen), guns, missiles, bombs, flamethrowers and lightning with cool skills, a gem
  system, Google/Apple sign-in with cloud save, an online Hall of Fame, optional-only rewarded ads.
  Investigated in `docs/big_vision.md` (top 10, roadmap, 14 questions for Ricardo).

- **Combat rethink (proposal, waiting on Ricardo):** `docs/combat_rethink.md`. About 50 weapons in
  ~10 families, 6 rarities (adds Mythic), elements and status combos, Friends 2.0, wave
  patterns and page events. Nothing is built until he answers the questions at the end.

- **Balance past Line 25:** Lines 10–20 are tuned (see "Lines 10–20 balance" under Done).
  Next: Lines 20–40, Sketchbook costs at higher ranks, and the Quill's place among the weapons.
- **Settings, still to do:** decide cloud save. **Open question:** Google Play Games plus iCloud (free, but no Android↔iPhone
  transfer) or our own server or backend (cross-platform, but needs accounts and has costs).
- **Monetization** (no forced ads, nothing pay-to-win):
  - *Optional rewarded ads*, each one a player choice, with a daily cap (e.g. 5–10):
    double the shavings earned while away; a free boss-loot reroll; a free Doodle Pack;
    a "Touch-Up" that saves the Doodle from being erased once per page
  - *Store page* ("The Stationery Shop"): Doodle skins (hats, scarves, pen colors), ink colors,
    paper styles (graph paper, napkin, sticky note, chalkboard), weapon glow trails, ring decorations
  - *One-time "Supporter" purchase:* skip the ad and keep the bonus, plus a cosmetic badge
  - *Maybe later:* a cosmetic-only season pass
  - *Tech to choose:* an AdMob plugin for Godot 4 (rewarded ads), Google Play Billing and StoreKit
    plugins for purchases; ad consent screens (GDPR, ATT on iOS); store purchases saved with the
    player's account so they can't be lost (ties into the cloud-save question)
- Playtest the APK on a real phone; then release signing and Google Play setup
- **Music, revisit later (Ricardo):** the current calm and boss loops stay for now, but they are
  not what he wants. Before replacing them, ask what he has in mind (mood, instruments,
  reference tracks) and whether to keep generating music or use licensed / commissioned tracks.
- **Audio, next steps:** the generated sounds are a first pass; listen on a phone and tune
  them in `tools/make_audio.py`, or swap in CC0 packs / commissioned music later.
- **Ricardo's next topics (raised during Phase B, see `docs/next_ideas.md`):** extra weapon
  circles from perks (zoom out per circle), skins, new pets, what to gate behind rewards /
  monetization, an animated HP bar, slower economy (Legendary/Mythic should feel earned),
  juicier crits, bigger waves and many more Scribble types (flying papers, Scribbles on cars,
  horses, riders, a slime-like Scribble that splits).

## Working notes

- **Browser build, keep it current:** after every new feature, re-pack and republish the web
  build at https://claude.ai/artifact/Y9woa7dBkEHERrCEQp9tCD (slug
  fc4b05aa-b1c2-44b5-b2b7-4425f74f9306). The engine (`index.wasm.gz.b64.txt`) only changes with
  a new Godot version, so normally: `godot --headless --export-pack Web build/web/index.pck`,
  `base64 -w0 build/web/index.pck > build/web/index.pck.b64.txt`, update the pck size in
  `"fileSizes"` in `build/web/index.html` (it holds a fetch shim that decodes the .b64.txt
  files, so never overwrite it with a fresh export), then republish those two files.

- Branch: `claude/confident-gates-rqmgco`.
- Scripts that run with `-s` can't use `class_name` types or autoload names at compile time;
  load them by path (`load("res://...").new()`) and get autoloads with `root.get_node("GameState")`.
- Autoloads finish `_ready()` after a test's `_initialize()`, so set up game state on the first frame.

## Powers on screen (Margin Notes)
- NotesStrip: the powers picked this Edition as tiny sticky notes under the top bar, each with
  its picture (NoteIcon) and "×2" when stacked; a new one pops in. Hidden on notebook screens.
- Tap the strip: NotesPanel, big cards with picture, the number (+15%) and the name; tap to close.
- The pick cards show the same pictures. A small red heart with a minus marks a note with a downside.
- SmoothScroll: dragging scrolls the page even when the finger starts on a button or card
  (the button lets go without pressing); taps still press.

## The Margin, shown not told (Dec 24)
- The ring is drawn (`RingView`): a big pencil circle, six round slots around a little Doodle.
  The picked-up weapon glows and lifts; the other slots pulse, with a green up / red down arrow
  when the picked-up one is stronger / weaker there. A finger taps "pick up, put down" until the
  first real move (hint id `margin_ring`). Under the ring: just "Epic Bow · 42 dmg".
- Margin Notes are little sticky notes (`NoteCard`, sharing `NoteCard.paint` with NotesPanel);
  none yet = a dashed blank note with "?".
- The friend along gets `FriendLevel`: one pip per level (filled = reached) and an Ink-drop
  button with the price. FriendCard itself is unchanged.

## 0.12.0 (Dec 24): show-don't-tell round
- Merged agents: sounds for new UI, Pencil Case rows, Sketchbook cards + New Edition animation,
  tutorial hints as cartoons (HintPics), Margin ring view + note cards, wardrobe (head/body/legs
  slots, 6 sets, 8 loose pieces, 10-item daily showcase), Book story strips (opening / boss /
  ending, replace story text and taunts), Ink Slime + Paper Plane + charging Rider, Field Guide
  picture cards, 3 new Friends (Paper Clip Snake, Shavings Hedgehog, Origami Crane), combat juice
  (crit impact frame + words, merged numbers, scribble-out, smudges; no hit-stop), Studio stickers
  (drag owned pieces anywhere, pinch, bin, 12 max).
- Margin name stays "Margin" (Ricardo, final for now).
- APK 0.12.0 / code 14; browser game updated (1798119680-ce3a).
- Open: late-books playtest (Books 6–12) still running; new Scribbles/friends not yet run through
  the balance sims; phone performance of the Field Guide (66 animated cards) unmeasured.

## The Margin's stickers, gems and spares, pictured (Dec 24)
- Stickers are a real sticker sheet (`StickerSheet`): tap one (it peels up and wiggles), then tap
  a ring slot or spare card (they pulse) to stick it on; with a weapon picked up, a tap sticks it
  straight on. A finger shows "tap, carry it up" until the first sticker (hint id `margin_sticker`).
- Gems: a drawn drawstring pouch (`GemPouch`) with each gem and "×3"; tap to set it (or hold it,
  then tap a weapon, like stickers). 3 of a gem show a little "3 → 1" picture: tap to merge.
- The picked-up weapon shows `WeaponKit`: a charging battery with the skill's name, round sticker
  slots (tap to peel) and diamond gem sockets (tap to take out).
- Merging weapons is a picture: the weapon and its 2 partners slide into one, a rarity up (pips);
  locked = the same behind a padlock. Spares are `SpareCard`s (WeaponCard wrapped): doodle, rarity
  pips, damage, sticker/gem dots, a green arrow when they can merge. Words live in tooltips.
- Shared pictures in `MarginPics` (sticker, gem by tier, pouch, rarity pips, "3 → 1"); `PicButton`
  is a flat button that is only a drawing.
## Daily Doodles (Dec 24)
- `Goals` autoload (`scripts/autoload/goals.gd`, saved to `user://goals.json`): three small goals a
  day, rolled from the local date (same day + same progress = same goals); kinds the player can't
  do yet (boss before Line 11, dodges/notes before Line 6, outfit with no clothes owned) are skipped.
  Kinds: erase Scribbles, clear Lines, push a weapon up a rarity (merge or upgrade), dodge a
  Duelist's slash / a slam, pick Margin Notes, beat a boss, put on a piece of clothing.
- No pressure: no streaks, no timers, nothing to buy; a finished goal left uncollected is paid
  when the day rolls over. Each pays ~1.5 Lines of shavings + 1 Ink; collecting all three adds a sticker.
- Progress comes from signals: new `Sketchbook.bumped(stat, amount)` (stats `kills`, `bosses`,
  new `dodges` and `rarity_ups`), `GameState.line_changed` / `notes_changed`, `Store.equipped_changed`.
- UI: `GoalsButton` (yellow sticky note under the gear, ticks + red count badge) opens `GoalsCard`
  (picture, bar and number per goal; red tick stamp; yellow collect button, shavings shower).
## Ring styles and weapon trails (Dec 24)
- Two more looks-only Bookshop slots, `Store.equipped["ring"]` ("dashes" default, always owned) and
  `["trail"]` ("" = none). Data in `data/cosmetics.json` "rings"/"trails"; drawing in
  `scripts/combat/ring_style.gd` (`RingStyle`), used by `WeaponRing._draw` and the Bookshop cards.
- Rings: Pencil Dashes (free), Ruler (earned: Margin to Margin, line_20), Gold Stars, Paper-Clip
  Chain, Rainbow Highlighter, Chalk (€0.99 each). Trails: Pencil Graphite (earned: Scribble
  Sweeper, kills_500), Rainbow, Sparkles, Ink Drips, Comet (€0.99 each). Not in the daily showcase.
- An "earn" ring/trail is owned while its achievement is in `Sketchbook.achieved` (no grant step).
- Trails keep no history: the weapons ride a circle, so each trail is the arc just behind its weapon
  from the ring angle, a fixed 10 points per weapon. The skill meters' paper strip is faint under a
  fancy ring so the style shows through.
## Phone performance (Dec 24)
- `OnScreen.seen()`: animated cards (GuideCard, SketchCard, FriendDemo, DoodlePreview, PencilCaseRow,
  WeaponIcon, portrait Scribbles) only step and redraw while inside their scroll view; decorative loops
  step at `OnScreen.ANIM_FPS` (30); lines that only boil redraw at `Ink.BOIL_FPS`. Closed notebook
  screens stop processing. Scribble separation uses a per-frame grid. Field Guide over a 60-Scribble
  fight: ~235 → ~37 redraws a frame. Guarded by `tests/perf_test.gd`.
## Top bar and announcements, shown not told
- Hud: a tiny red Scribble + number (Scribbles left), a shaving + short number (223.5M, `Hud.compact`),
  an Ink drop + number, the Edition as a little notebook with "3rd"; HP numbers small inside the bar.
- `GameState.announce(text, pic)`: `pic` ({"kind": ...}) shows an `AnnouncePic` card instead of text;
  `announced(text)` still fires with the same words (agent_sim reads them). Kinds: scribble (the real
  Scribble + NEW! stamp, flies to the Field Guide tab), erased (eraser rubs a mini Doodle out), redrawn
  (page number counts back), outfit (gift drops on a mini Doodle, flies to the Bookshop), drop (weapons
  in rarity circles, flies to the Pencil Case), shavings / ink (+amount). Rare messages stay text.

## Loose ends (Dec 24)
- Daily Doodles: the all-three prize is now a Chipped gem (gems outlive a New Edition; stickers didn't).
- Margin: "Move to Margin" and "Equip best" are picture buttons (words in the tooltip); ring weapons
  that can merge get the green up arrow too; the Margin's ring is drawn in the worn ring style.
- Trails: Rainbow Trail has a pencil edge and a white core (reads over the Rainbow Highlighter ring);
  Graphite is stronger on light paper.
- Picture announcements for the daily chest (chest opens, weapon jumps out, +shavings), the Studio
  ("doodle": your Doodle cheering under a pencil), a new Edition (notebook with "2nd"), the
  "stuck? New Edition pays +N Ink" hint (flies to the Sketchbook) and a new Doodle Friend (its demo,
  flies to the Margin). Cloud-save messages stay text (cloud_save.gd is not ours).
- Performance: Bookshop picture cards redraw at 30 fps and only on screen; the HUD boils on
  OnScreen.boil_step() instead of every 8th frame.

## 0.13.0 (Dec 24)
- APK 0.13.0 / code 15 and the browser game rebuilt with: late Books tuning, phone performance,
  illustrated Bookshelf, picture HUD/announcements, Margin in pictures, Daily Doodles, ring styles and
  trails, Studio/wardrobe polish, sounds round 2, robust saves, and the loose-ends pass.
- Open: casual players (agent Bruno) still stall ~20+ min at The Machine (Line 110); next step would be
  its damage 10 → 9. Between bosses the late Books may now be quick for active players (try HP growth
  1.015–1.02). Line 121+ (The Last Page) is untuned.

## 0.13.1 fixes (Dec 24)
- Close corner redone as a page folded in: DogEarBox draws the straight 3 px edges as pixel-exact rects and the fold as one smooth 3 px line; PageCloser's flap (Ricardo picked style B) is the page's back, a shade darker, no outline, faint 1 px creases and a soft 4-step shadow; the fold is the only strong line (`DogEarBox.fold_ends()`, `fold_inner()`).
- Drag-to-scroll from buttons/cards never worked on a real phone: open notebook screens inherited the
  paused tree, so SmoothScroll._input never ran. Open screens now run PROCESS_MODE_ALWAYS (perf_test
  guards it). The drag also cancels a card's press with a fake move away first (toggle cards like
  SpareCard otherwise still counted the release).
- On phones a touch also arrives as a mouse click: RingView, RareReveal, StoryPage, StoryStrip,
  NotesPanel and NotesStrip counted both, so the Margin ring picked a weapon up and dropped it at once
  (the ring tutorial "didn't work"), and comic panels skipped two at a time. All now take the mouse
  event only; the ring taps on release and ignores drags.
- The close dog-ear no longer draws the white "page underneath" triangle above the panel.
- The Machine damage 10 → 9.
- Tested with simulated finger drags (xvfb, push_input) on Margin, Bookshop, Pencil Case, Field Guide
  and Bookshelf: script in scratchpad touchtest/t.gd.

## Doodle Studio extras (Dec 24)
- **Fill bucket** (picture button, a tipped pail in the pen colour): a tap fills the closed area
  under it with the current pen colour, so only colours the player already has (free: pencil ink
  only). `DoodleSkin.flood_fill` rasterises the part's lines (their real width) on a 96-cell grid,
  flood-fills from the tap, and gives up if the paint reaches the box edge (open shape) or the tap
  is on a line. Saved as one stroke `{"c", "w", "fill": true, "p": [x0, y, x1, y, ...]}` (row ends;
  `w` = row height), drawn flat and under the pencil lines (`DoodleSkin._paint_fill`), grown one
  cell under the lines so no paper peeks through. Filling again recolours (covered fills are
  replaced); Mirror fills the mirror side too; the eraser rubs out a fill from inside; undo works.
  Works in both modes and on every part.
- **Starter templates** (picture button, a fan of cards): a picker of thumbnails (cat, robot, ghost,
  knight, blob, `DoodleTemplates`, pencil ink only) that load as a "Draw anything" drawing, ready to
  draw on, fill and save. Since they are "Draw anything" drawings they are Pro like that mode (padlock
  on the thumbnails, a tap offers Pro).
- **Walking legs:** a free drawing without legs of its own (`DoodleSkin.free_legs`: fewer than two
  separate bits in its lowest band, or it floats) gets two little pencil legs under it that step with
  the walk cycle (`StickFigure._draw_free_legs`), lifted so a drawing sitting on the ground still
  stands on them; it hops less, so it no longer slides. Shows in the Studio previews too.
- Test: `tests/studio_fill_test.gd` (bounded fills, no leaks, open shapes, rings, templates, legs).
## Pencil Case, Sketchbook, Field Guide and pop-ups, shown not told (Dec 24)
- `StatChips` (`scripts/ui/stat_chips.gd`): a change as icon + green up / red down arrow + number,
  built from the data (`for_note`, `for_path`, `for_traits`). Margin Notes cards ("+12% attack
  speed", "Skills charge 30% faster, but -10% max HP") and the path fork (Treasure: Scribbles ↓×0.6,
  shavings ↑×3, sticker +1; Challenge: event, Elite crown, ×2.5; Rest: heart 100%, Scribbles ×0.5)
  now show chips under the name; no sentence under the headings; "Picking for you in 7…" is a
  running-down clock + "7", and a finger taps the middle card after 1.6 s.
- Rare-find reveal: the duplicate weapon-kind line is gone (element and ★ perk name stay), traits
  are chips (eraser = boss, pencil = dmg, bolt = speed, ring = range, star = crit); "tap to carry
  on" is a tapping finger.
- Field Guide: "9 / 13" with a tick stamp and "66 / 69" with a Scribble replace the sentences;
  each achievement is an `AchievementRow`: a picture of what it counts with the goal on it
  (Scribble ×500, book 3·10, eraser ×10, two notebooks, lens, glowing sword, rubbed-out Doodle),
  name, Ink drop +N, a pencil bar with the count; tick stamp when done. Sentence in the tooltip.
- Sketchbook: the armed New Edition button ("Sure?") shows what goes (shavings, a weapon: red
  crosses) and what stays (Ink, upgrades: green tick) with a tapping finger.
- Left as text: boss-intro / page / Elite / event announcements (they go through hud.gd /
  announce_pic.gd, done by another pass); the Pencil Case lock label ("Book 3, Page 10") is short.
- Test: `tests/pictures_test.gd`.
## The Doodle's gear (Dec 24)
- `Gear` autoload (`scripts/autoload/gear.gd`, tuning in `data/gear.json`, saved as `"gear"` next to
  `"sketchbook"`/`"page"` in the save): helmet, armour, boots, charm. Stats only, never drawn on the Doodle.
  Main stat per slot (helmet max HP %, armour = armour points, boots move speed %, charm dodge % or heal
  per page %) plus 0–3 random side stats by rarity (common..mythic, the weapon rarities). Modest: a Mythic
  main stat is +10% HP / +4 armour; each stat has a cap over all worn gear (HP 25%, armour 10, heal 8%,
  dodge 10%, move 20%).
- Earned only through play, never sold, kept forever (like gems): bosses always drop a piece (from Line 10,
  rarer every 10 Lines), Elites 10%, a cleared Treasure Page 50%. A piece for an empty slot is worn at once.
  3 spares of one slot + rarity merge into 1 a rarity up (main stat to the new rarity, sides scale, a side may
  join; counts as a Daily Doodles rarity-up). Spares stop at 40 (the weakest go).
- In the fight: `GameState.recalculate` multiplies max HP and adds armour, `Battlefield` uses the move speed,
  heals `Gear.page_heal()` on a cleared page, and a dodge roll in `hurt_player` skips the hit ("dodge!").
- Margin: a Gear section (`GearRack`, pictures in `GearPics`): four pictured slots (dashed outline when
  empty), the totals as stat icons + numbers, spares as tiles. Tap a piece: a stat card (icon + number,
  green/red arrow vs the worn main stat), a "wear"/"take off" picture button and the 3 → 1 merge picture.
  A drop announces as an AnnouncePic `gear` card that flies to the Margin.
- Tests: `tests/gear_test.gd`; `save_test` round-trips gear and checks broken gear data.
- Capture scripts must free the CloudSave node first: on a desktop run it signs in and can replace the
  page with (or back up over) a cloud copy mid-capture.
## Daily Page (Dec 24)
- `Daily` autoload (`scripts/autoload/daily.gd`, saved to `user://daily.json`, off in headless runs). One
  page a day, the same for everyone: `Daily.page_for(day)` seeds from the UTC day (`hash("daily_page_<day>")`)
  and picks a Volume 1 Book (never The Last Page) and a twist: `fast` (Scribbles ×1.8 speed), `one_weapon`
  (a single Epic bow; a lone sword could not keep up with the Arcade swarms), `giant` (bosses ×1.6 size, ×1.3 HP, every 5 pages) or `ink_rain` (every page
  rains). Fixed loadout otherwise: Uncommon sword, bow and staff. No Sketchbook upgrades, no Friend, no
  Margin Notes or forks, no loot, Ink, outfits or stars inside the run. The Book's own Scribbles come from
  page 1 (`pool_line`, ×3 weight) and are softened to first-Book strength (`WORLD_SOFTEN` 0.55); difficulty
  ramps like Book 1 from page 1. The global RNG is seeded with the day too.
- Score = 10 × Scribbles erased + seconds survived. Retries are free; `record()` keeps the day's best
  (last 30 days) and pays the prize once a day: +3 Ink (no gems, nothing sold).
- How a run works: `Daily.start()` deep-copies the save snapshot aside and loads the daily page into
  GameState/Sketchbook; the normal Battlefield plays it with small hooks (`is_boss_line`, `_pick_enemy_type`,
  `_place_enemy` → `Daily.tweak`, the forced event, no Smudge/loot). While `Daily.active`,
  `SaveGame.snapshot()` returns the notebook put aside (cloud/device never see the daily page) and
  `GameState.world_index()` stays on the day's Book. Erased (or the white flag) → `Daily.end_run()` scores
  it (the prize goes straight into the put-aside notebook), the result card shows, then `Daily.restore()`
  under a page turn. Goals, strips, hints and Book news are skipped during a run and while swapping;
  `SaveGame.replace_with` drops a run. No New Edition from inside a run.
- UI: `DailyButton` (a tear-off calendar sheet in today's Book paper colour with the twist icon, under the
  Daily Doodles note at (2, 212); an Ink drop bobs until today's prize is won, then a gold star; shows once
  `best_line_ever` ≥ 11). `DailyCard` intro: calendar band with the date, `DailyScene` (a ComicScene: the
  twist played live on the Book's paper with the real Scribble/boss and the player's Doodle), the loadout in
  rarity circles, today's best, the prize, a big Play button. Result: stopwatch + time, Scribble + kills,
  the score counting up on a gold star (crown on a new best), the Ink drop falling in, again / done.
  `DailyBar` during a run: twist tag, ticking stopwatch, kills; a white flag in the margin gives up.
- Idle-bot check (never moves): a run lasts ~1–5 min depending on Book and twist.
- `tests/daily_test.gd`: deterministic page per day, best kept, prize once a day, save/load, twist hooks,
  a real run (fixed loadout, no upgrades, the real notebook saved meanwhile, everything back after).
## Second Circle: extra weapon rings from a Margin Note (Dec 24)
- New rare Margin Note `second_circle` (effect `rings: 1`, weight 2, `from_line` 41, `max` 2): each pick
  adds an outer ring of `ring.outer_slots` (3) weapon slots, `ring.ring_gap` (66 px) further out, turning
  the other way (`outer_spin` -0.7). Two picks = a third ring. Gone on a New Edition like every note.
  `roll_notes` now honours `from_line` and `max` on any note.
- `GameState.ring_sizes()` ([6 or 7, 3, 3]) drives everything: `equipped` is all rings in a row (inner
  first), so saves, `add_weapon` (fills outer slots), Equip best and the Margin work unchanged.
  `WeaponRing` places slots per ring (`ring_of`, `slot_angle`, `slot_radius`, `slot_origin`) and draws one
  orbit per ring in the worn ring style; skill arcs and trails follow each ring.
- The camera: `Battlefield.zoom` eases (`ring.zoom_speed`) to `target_zoom()` = (ring + margin) /
  (outermost ring + margin), `ring.zoom_margin` 300 px, so the page around the rings looks as roomy as with
  one ring (0.86 with one outer ring, 0.77 with two). The battlefield node is scaled and `play_rect` grows
  to match (`set_page_rect`, called by main's layout); the paper isn't scaled. Back to 1 on a New Edition.
  Big Circle doesn't zoom.
- The Margin's `RingView` draws every ring (inner one shrinks, outer slots sit in the gaps); it no longer
  assumes 6 slots (the Seventh Slot now shows there too).
- The pick card is a looping picture only (`NoteIcon.rings`): ring of six, a gold ring grows out, three
  slots pop on and fill, the view zooms out and two Scribbles come into view. The small note icon uses it too.
- Tested in `tests/rings_test.gd`. Balance (balance_sim, active, 3 seeds, ~25 min): with the note forced
  from Line 1 (two outer rings by Line 11, far stronger than the real Line 41+ offer) best Line 29/30/29
  vs 21/28/30 without it; both stall at the Line 30 boss. A nice edge, not a must-have; spare weapons
  are what limit it.

## Sounds round 3: cues for today's features (Dec 25)
- 15 new procedural sounds in `tools/make_audio.py` → `make_sfx_extra3()` (own seed 31). Regenerate only
  these with `python3 tools/make_audio.py extra3` (doesn't touch the older sounds or the music).
  Listed in `Audio.SFX` with a `MIX` level (-4…-10 dB) and gap like the rest. No music changes.
- Spam guard: `dodge` keeps a 0.25 s gap (a crowd of misses = one whoosh per gap), `tally` 0.07 s,
  the fanfares 1 s. The zoom whoosh waits 0.45 s so it lands after the ring swirl, and a loaded save
  that already has outer rings zooms out silently.

| Cue | Trigger |
|---|---|
| `gear_drop` (metal clink + bounce) | `Gear.add` (not quiet): a gear piece drops (was `loot`) |
| `gear_merge` (two anvil taps + rising chime) | `Gear.merge` (was `upgrade`) |
| `gear_on` (buckle click) | `Gear.wear` (was the wardrobe's `wear` swish) |
| `dodge` (airy whoosh) | `Battlefield.hurt_player` charm dodge (was silent); Compass / Duelist dodged in `enemy.gd` |
| `tear_off` (calendar sheet rip) | `DailyButton` tapped (was `tap`) |
| `daily_open` (sheet flap + two-note chime) | `DailyCard.open_intro` (was `panel_open`) |
| `daily_go` (desk bell) | Daily card's Play button (was `tap`) |
| `stopwatch` (two clicks) | `DailyCard.open_result` (was `panel_open` / `stamp`) |
| `tally` (tiny tick) | result card, while the score counts up (0.8–1.6 s) |
| `new_best` (fanfare) | result card at 1.7 s when the crown lands on a new best |
| `bucket` (two glugs + spread) | `DoodleStudio.fill_at` succeeds (was `pour`) |
| `template` (sheet slide + pencil scritch) | `DoodleStudio.load_template` (was `page`) |
| `ring_grow` (rising swirl that rings) | `MarginNotesPicker._take` when Second Circle adds a ring |
| `zoom_out` (long falling whoosh) | `Battlefield._ease_zoom` when the zoom target shrinks |
| `prize_all` (arpeggio + sparkles) | `Goals.collect` of the third Daily Doodle (the card's `sparkle` removed) |

- Tested in `tests/audio_test.gd` (`_new_cues`): every cue loads and is mixed, and fires from its trigger
  (dodge spam waits its gap, the result card ticks only during the count-up, the crown fanfare plays
  once and only on a new best, the zoom whoosh plays once). The test now loads main with its save,
  shop, ads, goals and daily paths pointed at `user://audio_test_*.json`.
## Doodle Studio without words (Dec 25)
- Every Studio button is a pencil picture (`DoodleStudio.ToolIcon`, kinds listed in its doc): the mode
  tabs (a scribbled blob creature vs a dressed stick figure), the parts (a stick figure with that part
  bold), the stick line (a solid vs dotted bone in a sleeve), pens (one dot of the pen's size, in the pen
  colour), eraser, fill, templates, mirror (half a heart and its faint mirror), undo (curved arrow), clear
  (crumpled page), classic (stick figure + curly arrow) and save (a big tick). The colour rows start with a
  pen nib / a body in the body colour, the previews with a magnifier / crossed swords. The words live on
  only as `tooltip_text`. A tool that's on gets a highlighter blob; locked tools fade their picture.
- The instruction sentences and the "Free: ..." line are gone. An empty board plays a looping pencil
  (`StudioCanvas.hint_on()` / `hint_path()`): it traces the dashed head circle, draws the ground line and a
  blob standing on it (Draw anything), or a sleeve down the bone (body, arm, leg); it stops at the first
  stroke and while the drawer is open. The bone ends show little pictures (head, joint, hand, foot) instead
  of "neck/hips". A full page just plays the "block" sound.
- `tests/studio_test.gd` checks no button has words, all keep tooltips, no visible label but the title,
  and the pencil hint on/off.
## More achievements (Dec 25)
- 12 new in `balance.json → achievements` (25 in all): Book 6/9/12 (`best_line` 60/90/120, 10/12/15 Ink),
  Fully Dressed (`gear_worn` 4), Golden Merge (`gear_legendary`, a merge into Legendary), Epic Kit
  (`gear_epic_slots` 4: an Epic+ piece owned for every slot), Page of the Day (`daily_runs`), A Week of Bests
  (`daily_best_days` 7: days with a Daily score), Second Circle (`extra_rings` 1), Paint Bucket
  (`bucket_fills`), Traced It (`template_doodles`: saving a drawing started from a template), A Week of
  Doodles (`goal_days` 7: all three Daily Doodles collected). All live in `Sketchbook.stats` (saved as before).
- Event counters are bumps where it happens (`Gear.merge`, `Goals.collect`, Studio `fill_at` / `_on_save`).
  "Best ever" ones use `Sketchbook.record()` (never goes down) from `sync_records()`, which listens to
  `Gear.changed`, `GameState.notes_changed` and `Daily.changed`, and runs after every load. It skips while a
  Daily Page run's stand-in notebook is loaded, so nothing is paid into a notebook that gets thrown away.
- Each kind has its own picture in `AchievementRow._picture` (four gear pieces, Epic set glowing, 3 helmets →
  a Legendary one, calendar sheet with a Scribble / gold star, two rings, paint pail, traced cat card,
  ticked sticky note). Test: `tests/achievements_test.gd` (also checks every stat has a picture).
## Favourite paper (Dec 25)
- A fourth looks-only Bookshop slot, `Store.equipped["paper"]` ("" = the plain page): the paper drawn
  behind every notebook screen (Margin, Pencil Case, Bookshop, ... all `NotebookScreen`s). Earned only,
  never sold: each Book's own paper (`paper_<theme>`, built from `worlds` by `Store.papers()`) once that
  Book is beaten (`best_line_ever >= from_line + 10`), plus 3 extra papers in cosmetics.json `papers`
  that carry their own theme block: Dot-grid journal (`page_1`, first New Edition), Kraft paper
  (`kills_5000`), Watercolour paper (`boss_10`). Drawers `papers/dotgrid.gd`, `kraft.gd`, `watercolor.gd`.
- `PaperBackdrop` (first child of every NotebookScreen, spread back over the 28 px content margin):
  `BookTheme.draw_page` of the chosen paper, clipped (`clip_children`) to the page inside its 3 px edges
  and cut along the dog-ear's fold centre line, which PageCloser's antialiased fold line covers. A wash of
  `Ink.PAPER` (0.3, or 0.72 when paper and ink palette are of opposite lightness) keeps text readable;
  DogEarBox's fill takes the same washed tone. Restyles on `Store.equipped_changed` and `Settings.changed`.
- Bookshop → "Paper": swatch cards (no text; tooltip in words), plain page first; locked ones are faded
  with a padlock and the Book to beat (its spine colour + number) or the goal picture.
- Saved with the till (`store.json` equipped.paper); a paper no longer earned loads as plain.
  Tests: `tests/papers_test.gd` (+ bookshop/save tests updated for the new slot).
## Sketchbook, Pencil Case and weapon cards: chips and pictures (Dec 25)
- `StatChips.draw_change(now, next)`: the value now (faded), a bobbing green up arrow and the next
  value in green. Sketchbook cards and Pencil Case stat lines use it for "now → next".
  `StatChips.draw_row(..., backing = true)` puts a cream sticker under each icon so it reads on dark pages.
- `LockPics` (`scripts/ui/lock_pics.gd`): "where it opens" as a picture, a closed book with its
  number on a per-Book coloured cover and a dog-eared page with the page number (`book_page`), or
  the next edition's book with a turning green arrow (`new_edition`). `weapon_target(w)` /
  `line_target(line)` give the data. Pencil Case padlocks and the New Edition button's "reach this
  page first" use it instead of "Book 3, Page 10" (the words stay in the row's tooltip).
- `WeaponCard`: stats are StatChips rows (pencil damage, bolt speed, ring range, then green trait
  chips), a star + the perk's name, a dot or sticker per sticker slot. `words()` gives the old text
  for the tooltip; `SpareCard` uses it.
- Test: `tests/case_pics_test.gd` (lock targets, chips, and the screens build with no visible label
  over 30 characters).

## Phone scroll fix (Dec 25)
- Real cause of "can't scroll when starting on a button" on phones: SmoothScroll's fake mouse events (sent to cancel the button's tap when a drag starts) are parsed in window pixels and Godot scales them into the 720×1280 view, so on any phone screen they missed the exact `CANCEL_AT` check. The fake move was then taken for the finger and threw the page to its end, and the fake release ended the drag. Now anything beyond -9999 on both axes counts as ours (`SmoothScroll._is_cancel`). Tests only ever ran at a 720×1280 window, which is why they passed; the touch check now also runs at 540×960. `tests/scroll_test.gd`.
## First-time hints without words: the Coach (Dec 25)
- Played a fresh notebook (own XDG data dir, screenshots every 30 s). Confusing moments for a new player:
  nothing says the page can be dragged (the old "Hold & slide" note sat at the bottom, far from the
  Doodle); the red "!" on the Field Guide tab shows within the first minute and nothing says "tap me";
  60 shavings arrive at ~1.5 min (idle) with only a note, nothing pointing at the Pencil Case or its
  button; the first Ink upgrade, the first new weapon (it goes straight into the ring, the Margin is never
  opened) and the first boss (it hits hard, idle players stand still) had nothing at all.
- `Coach` (`scripts/ui/coach.gd`, in GameUI over the tabs and screens, under the page turn): one hint at
  a time, mouse_filter IGNORE (never takes a touch), waits while anything else is up (paused tree, the
  hint note, the page turn, story strips/pages, rare reveal, Margin Notes / path pickers, ad card,
  welcome back, Studio, notes panel, Daily card). Steps, most urgent first:
  - `move`: a ghost stick under the Doodle, the finger presses and slides left-right with a glowing trail
    (replaces the old 4.5 s "move" note; same id, so old saves skip it). Done after 0.6 s of walking.
  - `coach_boss`: the first boss gets a pulsing red ring; the ghost finger slides from under the Doodle
    away from it along a dashed arrow. Done after 1 s of walking while a boss is up, or a boss kill.
  - `coach_raise`: a weapon can go up (shavings for an upgrade, or two spares): the Pencil Case tab
    glows (highlighter outline + tapping finger), then inside, the merge (preferred) or upgrade button.
    Done by the Pencil Case itself on the first successful raise (`Coach.mark`).
  - `coach_sketch`: Ink buys an upgrade: the Sketchbook tab, then the first affordable card. Done on buy.
  - `coach_weapon`: a new weapon this page: the Margin tab (the ring has its own finger inside). Done when
    the Margin is opened.
  - `coach_guide`: the Field Guide's red "!": its tab. Done when opened.
- A showing lasts 12 s; ignored, it rests 40 s and comes back, and after 3 showings it's dropped for good.
  A showing cut short in its first 3 s (a card came up) doesn't count. Done ids live in
  `Sketchbook.hints_seen` (saved). A notebook past its 1st Edition or Page 15 gets none of them.
- `tests/coach_test.gd`: each hint shows at its moment, points at the right tab/button, ends when done,
  an ignored one is dropped after 3 showings, none come back, ids survive save/load, veterans skip them.
- Checked with a 10-minute fresh-notebook run (a bot that walks now and then and taps where the Coach
  points): ghost stick at 3 s, Field Guide at 42 s, Pencil Case at 2.5 min (after the "Rarity up!" note),
  Sketchbook (2 Ink) and Margin right after, the first boss at ~3 min; each once, none came back.
## Boss Rush (Dec 25)
- Endgame mode, `BossRush` autoload (`scripts/autoload/boss_rush.gd`, `user://boss_rush.json`, off headless).
  Unlocked once `best_line_ever` > the last Book's boss page (121). Every Volume 1 Book's boss in order
  (`order()`: Book 1 → 12, each on its own boss page 10, 20 … 120, so HP and paper are that Book's), with the
  real loadout (weapons, Sketchbook, Friend, gear, this Edition's notes). No loot, Ink, outfits or stars inside.
- Reuses the Daily Page machinery: `Daily.put_aside(kind)` (shared by `Daily.start`) sets `Daily.active` and
  `Daily.kind = "rush"`; Daily's hooks (`world_index`, `boss_every`, `pool_line`, `tweak`, `twist`) answer for
  the rush; `Daily.end_run()` scores through `BossRush.score_run()` and fires `BossRush.run_ended`;
  `Daily.restore()` brings the notebook back. SaveGame keeps saving the notebook put aside (the run-time
  snapshot now also carries `gear`, which was missing for the Daily Page too).
- Breather: `Battlefield._line_cleared` → `_rush_breather()` → `BossRush.boss_down()`: heal 50% and three
  boons (plain one-effect Margin Notes, rush-only) on `BoonPicker` (MarginNotesPicker subclass, pictures and
  chips only); the next boss waits (`BossRush.picking`) until one is taken, then the page turns to the next Book.
- Kept: fastest full clear, most bosses in one run. +5 Ink per new best (paid into the put-aside notebook).
  First full clear grants the **Crown Ring** ring style (`cosmetics.json` rings, `"rush": true`, earned only;
  drawn in `RingStyle`, the Bookshop shows the skull medal as its goal).
- UI: `RushButton` (dark book with a crowned skull, under the Daily calendar, sparkles until the crown is won),
  `RushCard` (extends DailyCard): intro = 12 boss portraits on sheets of their paper (ticked up to the best run),
  stopwatch + best time, Ink +5, Crown Ring with padlock, Play; result = time, skull n/12, bosses crossed out in
  red, the one that erased you ringed, the rest faded, crown / Ink / Crown Ring, again / done. `DailyBar` shows
  the medal and bosses beaten during a rush. Tested in `tests/boss_rush_test.gd`.
## Fight announcements as pictures (Dec 25)
- Every `GameState.announce()` in the fight (`Battlefield`, `Enemy`) now passes a picture kind; the text is
  still announced (the sims read it) but the Hud shows only the card. New `AnnouncePic` kinds, drawn in
  `scripts/ui/fight_pics.gd` (`FightPics`) unless they need a real figure:
  `last_page` (ticked pages, then the last page box red and pulsing with an angry face and warning rings),
  `boss` (the boss's own drawing slides in from the card edge with a skid, its name big under it, underlined
  in red; shows 3 s), `rage` (a boss phase: the boss shakes and flashes red, "!!"), `smudge` (the Smudge with a
  red "!"), `page` (the page number on a sheet + arrows in from every side / rows marching for the wave
  pattern), `event` (ink rain cloud, wind curls, coffee cup and puddle, lights out with blinking eyes, two
  crowns; one word at most: `FightPics.EVENT_TAGS`), `elite` (a crown drops onto a Scribble, sparkles),
  `elite_down` (it poofs, the crown tumbles off, a tick), `charge`, `machine` (part bolts on / breaks off),
  `kraken` (head rises in a red target / sinks), `parrot` (a winged shaving flies off, "-n").
- `AnnouncePic.duration(pic)` per kind; tall cards sit lower so they never cover the top bar. On dark
  pages (`Ink.PAPER` dark) dark figures get a pale halo (`FightPics.dark_halo`).
- Pick cards: a Margin Note with no stat chips now shows a bigger picture of its effect, never its sentence;
  the path fork cards got pictures (chest, "!" under a crown, heart with an up arrow).
- `tests/fight_announce_test.gd`: scans every fight announce call for a drawable kind, every page event and
  wave pattern, an intro card for every boss (fits under the top bar), the Hud shows it as a card.
- **Three late-Book Doodle Friends (Dec 25):** data in `balance.json → friends`, behaviour and art
  in `DoodleFriend`, card loops in `FriendDemo`, levels as usual (`friend_power` scales damage/slow).
  - *Rubber Duck* (`duck`, beat The Frozen Window, `best_line` 51): hops in arcs from Scribble to
    Scribble (`bounces` 4, next one within `bounce_range` 240, never the same twice), 7 dmg each.
  - *Chalk Ghost* (`ghost`, beat The Final Exam, 101): drifts slowly in a straight line (`sweep`
    380 px) through Scribbles; each one it passes takes 6 dmg and gets `Enemy.chalked` for
    `slow_time` 2.5 s: `_speed_mult` × (1 − `chalk_slow` 0.45), drawn as rising chalk puffs.
  - *Little Compass* (`compass`, beat The Machine, 111): walks to `crowd_center()` (where a circle
    of `radius` 95 catches the most Scribbles), swings its pencil leg round (`draw_time`), pulls
    every moving non-special Scribble inside towards the needle (`pull` px/s for `pull_time`), then
    stabs all inside (11 dmg); the pencil circle fades from the page (`_mark`).
  - Locked friends with `unlock_boss` (also the Snake and Crane now) show the boss to beat (dark
    silhouette until met) beside a little book with its number (`FriendCard.UnlockPic`), no text.
  - `friends_test` covers unlocks, each mechanic, the locked picture and a 20 s level-1 damage sim:
    Duck ~0.8× and Compass ~0.6× the Cat/Plane average (Compass also bunches Scribbles for the ring),
    Ghost ~0.7× the Hedgehog (both are mostly utility).
## Volume 2, Phase 1: the choice, two tracks, Book 13 "The Other Side" (Dec 25)
- After the Ink Kraken's ending the End of Volume 1 page ends with a choice (`GameState.VOLUME_1_CHOICE`,
  `StoryPage` builds a `VolumeChoice`): a white book with an endless loop (The Last Page, as before) and the
  Volume 2 cover with an ink stain soaking through. Tap one, no words. Picked once (`"volume_choice"` in
  `hints_seen`); players who beat the Kraken before this get the same choice on their next start
  (`offer_volume_choice`, called from main). Replays from the Bookshelf show the old page with "Carry on".
- Tracks: `GameState.track` is `"v1_endless"` (Books 1–12 then The Last Page, Lines 121+) or `"v2"`
  (Books 1–12 then Volume 2, Books 13–24 = Lines 121–240). `switch_track` parks this track's place in
  `GameState.parked` and comes back to the other one's (first time: Line 121); the Edition (weapons,
  shavings, Sketchbook) comes along. No switching inside the Daily Page. Saves without `track` load as
  `v1_endless`, so nothing changes for old saves.
- World lookup per track: worlds have an optional `volume` (2 for Volume 2). `GameState.world(line, track)`
  and `BookTheme.of_line(line, track)` skip Volume 2 worlds off the v2 track and The Last Page on it. The
  Last Page never gets Volume 2 Scribbles, bosses or weapons (`volume: 2` on weapons); the Daily Page uses
  Volume 1 Books only.
- New Edition on Volume 2 restarts at Book 13 (`first_line()` = 121), setbacks never go back past it, and
  New Edition Ink only counts climbing past where the Edition started (`edition_from`). A New Edition also
  forgets the parked place of the other track (it restarts at Line 121 too).
- Bests per track: `Sketchbook.bests` (`track_best`, `last_page_best()`, `volume_2_best()`). Old saves get
  `v1_endless = best_line_ever`. Stars for Volume 2 Books are keyed `"v2:13"` (`Sketchbook.star_key`).
  **Hall of Fame**: unchanged on purpose; it still posts `best_line_ever` (best over both tracks). A later
  change can post `last_page_best()` and `volume_2_best()` as two boards.
- Bookshelf: Volume 1 shelf, a picture switch (both books, the current one glowing with a bookmark; only
  once Volume 2 is open, not in the Daily Page), then the Volume 2 shelf (12 spines, unbuilt ones blank,
  padlock before it opens). The open Book sits under the shelf it came from; `BookSpread.new(book, track)`.
- Book 13 "The Other Side" (`verso`, Line 121, paper `papers/verso.gd`: the back of a page, mirrored margin,
  holes and writing showing through, smudges). Scribbles: Smudge Blot (leaves grey smears that slow the
  Doodle, `smear*`, `Battlefield.add_smear/smear_slow`), Echo (walks the Doodle's own path `echo_delay` s
  late, `Battlefield.trail/echo_point`, see-through), Backwards Letter (stays across the page, mirrored,
  throws mirrored letters). Boss The Mirror (`copies_ring`): a standing mirror with the Doodle's reflection
  and a copy of your weapon ring; throws grey copies of your own weapons (`enemy_shot` kind `copy`), calls
  Echoes, cracks at 66% and 33%. Beating it brings back grey (`Sketchbook.colors`, see "found colours" below).
- Stamp weapons (family `stamp`, Volume 2 only): Rubber Stamp (Line 121), Wax Seal (fire, Line 124). A stamp
  drops on the densest crowd (`Bomb.stamp`), slams and leaves an inky `mark` trap that keeps hurting. Skill
  Stamp Rain stamps several Scribbles at once.
- Strips: `story_volume_2` (kind `volume`: ink soaks through the last page, the Doodle wakes on the back,
  the Master Eraser's silhouette) plays before Book 13's opening; Book 13 has opening/boss/ending strips.
- Tested in `tests/volume2_test.gd` (old saves, world lookup, choice and switching, bests, New Edition,
  Book 13 data and Scribbles, The Mirror, stamps); `bookshelf_story_test` covers the Volume 2 shelf.

## Stickers and gems by drag and drop (Dec 25)
- Ricardo: "the sticker and gem system is not really intuitive". A new-player walkthrough found: the sheet
  sat ~700 px under the ring (never on screen together), a tapped sticker barely changed, every ring slot
  pulsed the same while one was held (no sign of where it goes), nothing on the weapon changed after sticking,
  removal needed "pick up the weapon, then tap its slot", what a sticker does lived only in tooltips, and
  stickers and gems looked like the same kind of thing.
- **Drag and drop** (`KitDrag`, top-level overlay on the Margin): press and hold a sticker or gem for 0.25 s
  (a ring fills round the finger) and it lifts, wiggling under the finger; a card at the top or bottom of the
  page (away from the finger) shows what it does: a tiny looping cartoon (`KitPics.demo`: the Scribble burns,
  freezes, the bolt jumps, the crit star, the heart flies back, the battery fills...) and stat chips
  (`KitPics.chips`). Every weapon that can take it glows with its matching empty pips big and pulsing (dashed
  circle = sticker, dashed diamond = gem); the rest dim. Drop on a weapon: slap sound and the weapon bounces
  with a burst of the effect (`KitPics.burst`, `KitDrag.flash`). Anywhere else it flies back (on nothing in
  particular it stays picked, for tap-then-tap). Near the top/bottom edge the page scrolls along (only in the
  direction the finger went). A quick drag is never a hold: SmoothScroll scrolls as before (it got `let_go()`,
  `nudge()`, `touching()` and a static `cancel_tap()`); KitDrag reads the press position in `_input`, because on
  phones the mouse position lags the finger. Tap-then-tap still works and also shows the card under the sheet.
- **Taking off**: tap a weapon, then tap its sticker/gem in the kit (it flies back to the sheet/box), or hold
  and drag it off: onto another weapon (moves it) or anywhere else (back to the sheet/box).
- **Auto** (wand over a stickered sword, next to Equip best): `GameState.auto_kit()` fills the ring weapons'
  empty slots, strongest weapon first, stickers by `STICKER_RANK` (Gold Star, Double Tap, Lucky Star, elements,
  Battery, Fangs; an element only on a weapon with none) and the highest-tier gem that fits. Never moves what's on.
- **Slot pips** everywhere (`KitPics.pips` / `pip_row`): round each ring weapon, on spare cards and on
  WeaponCards (the ◆◇ text next to the rarity is gone).
- **Stickers vs gems**: the sheet has a peeling corner; gems sit in a sturdy wooden box with a gold padlock
  marked ∞ (`KitPics.gem_box`). 3 → 1: carry a gem onto its twins, or tap the glowing "three into one" card.
- Layout: the sheet and the box now sit straight under the ring (no headings), before the buttons and Gear.
- First time: the Coach's new `coach_sticker` step (in `Coach.LATE_STEPS`, so seasoned notebooks get it too):
  the ghost finger holds the first sticker and carries it onto an empty pip of a ring weapon, until one is
  stuck on (`margin_sticker`). The old sheet finger is gone (and `MarginPics.Finger`).
- Rules unchanged (slots by rarity, drops). `tests/kit_drag_test.gd` (hold + drop sticks, no-socket drop returns,
  quick drag scrolls, tap-tap, removal by tap and by drag, merge by drag, Auto, Coach once); windowed touch check
  at 720×1280 and 540×960 with real ScreenTouch events.

## The way into Volume 2 (VolumeTransition)
- `scripts/ui/volume_transition.gd`: a wordless cinematic between the tracks, drawn in code, tap to skip.
  Modes: **LONG** (~6 s, first time only; `Sketchbook.hints_seen` gets `volume_2_transition`): The Last
  Page's book slides off, Volume 2's book comes to the middle and its stain beats like a heart, the cover
  swings open (a skewed quad, outside then endpaper) on Volume 1's last page (lined, the crossed-out Kraken,
  "~ the end ~"), zooms in, the page flips (card flip with shading) to the verso (`verso` theme + the Kraken
  ghost mirrored), grey ink blooms with drips, the Doodle (`StripScene.StripDoodle`) tumbles in, lands in a
  puff, "?!", and a red "2" stamp slams down. **SHORT** (~2 s): flip, soak, stamp. **BACK** (~2 s, to The
  Last Page): ink drains, page flips to its front, the endless loop draws itself. Timings in `TIMES`, sounds
  (existing sfx only) in `CUES`. The shake respects `Settings.screen_shake`; there is no flash/motion
  setting in the project, and the transition has no flashes.
- `finished` fires at the end (or on the skip), then it fades out (`done`). `VolumeTransition.mode_for(track)`
  picks the mode.
- `VolumeChoice`: tapping Volume 2 plays it (LONG/SHORT) and only then emits `picked`, so the story page
  closes, `choose_track` moves to Book 13 and the `story_volume_2` strip follows. The Last Page's book is
  unchanged (quick lift).
- Bookshelf switch: `VolumeTransition.play_switch(node, track)` puts it on its own CanvasLayer
  (`VolumeTransitionLayer`, layer 9), pauses the fight (not headless) and calls `GameState.switch_track` at
  the end; a second tap while it plays is ignored.
- Tested in `tests/volume_transition_test.gd`.
## Casual balance, Books 10–11 (Dec 25)
Goal: a casual player (agent Bruno: never moves, shops every 2 min) gets past The Machine (Line 110)
in ~10–20 min without making Books 10–11 trivial for active agents. Runs: `agent_sim ... start=91`,
`start=96` or `start=101`, 12–25 min each; logs and the baseline copy in the session scratchpad (`bal/`).
- **Sim artefact fixed first:** after `start=<line>` Bruno fought with bare weapons until his first
  shop at 2:00 (his ~30 stickers weren't stuck, merges not done), so 2 of 3 runs were erased in the
  first 15–80 s and slid back a whole Book. `_late_start` now shops once.
- **What held casual players:** (1) the slide back: from Lines 91–93, three erasures in a row put
  Bruno (and once Carla) on Line 80, where The Broken Sign held them 15–24 min; (2) the Final Exam:
  a standing player doesn't break the questions, so the Exam is shielded almost all the time (attempts
  ended with 50–97% of its HP left); (3) The Machine: rings of blades can't reach a boss that keeps
  250 px away (ring radius 118), and nobody stops its parts, so it fights fully built.
- **Changes:** `lines.setback_floor_from` 51: from Book 6 on an erasure never sends the Doodle behind
  the first page of its Book (`GameState.setback_line`). Final Exam damage 8 → 6, HP 260 → 230,
  `question_shield` 0.3 → 0.5, `keep_range` 240 → 200, Exam Question HP 30 → 15. The Machine `keep_range` 250 → 200 (HP 270 and
  damage 9 kept: tried 250/8, no clear gain).

Times are from the start Line; "x%" = boss HP left when that attempt ended. One row per run.

| Run (agent, start) | Before: Final Exam (100) | Before: The Machine (110) | After: Final Exam | After: The Machine |
|---|---|---|---|---|
| Bruno 91/96, run 1 | 1st try, 4:27 | 1st try, 8:54 | 1st try, 2:12 | 1st try, 5:48 |
| Bruno 91/96, run 2 | 6th try, 18:55 (93/96/46/32/97%) | 1st try, 23:59 | 1st try, 2:36 | 1st try, 7:08 |
| Bruno 91/96, run 3 | — | — | 4 tries in 10 min (56/75/30/50%) | — |
| Bruno 91/96, run 4 | — | — | 2 tries in 6 min (89/86%) | — |
| Bruno 101, run 1 | | 2nd try, 8:01 (5%) | | 1st try, 3:48 |
| Bruno 101, run 2 | | 3rd try, 12:28 (16/41%) | | 1st try, 6:18 |
| Bruno 101, run 3 | | | | 1 try by 12 min (34%), weak ring |
| Carla 91/96 (active) | slid 93 → 80 by 5:23, never reached 100 in 20 min | — | 1st try, 1:58 | 1 try (8%) by 8 min |
| Diogo 101 (focused) | | 1st try, 5:01 | | 3 tries by 12 min (39/30/43%) |
| Bruno 91, before the sim fix (3 runs) | 2 of 3 erased in the first 2 min, slid to 75–81, one stuck 24 min at Line 80 | | | |

"After" Final Exam rows are with the final values except runs 1–2 (Exam damage 7, HP 260, questions
30 HP). In-between tries (damage 7 + shield 0.5: 1 of 4 Bruno runs passed; 250 HP/8 damage Machine:
5 tries in 15 min) are in the scratchpad logs. Result: **The Machine now falls in 4–8 min for most
casual runs (was 8–24)**; the slide back is gone. **Still open: the Final Exam is a wall for about half
of the casual runs** (it still had 30–97% left per try), because a player who never moves can't answer
the questions. Next candidates: questions placed nearer the Doodle (`Battlefield.write_questions`
uses 230 px from the Exam) or `question_shield` 0.5 → 0.7. Active agents are not trivialised (Carla
and Diogo still lose tries to both bosses).

Not repeatable run to run (`main.gd` calls `randomize()`) and the late-start ring is random, so the
gear decides more than any of these numbers: blade-heavy rings are the slow ones. The machine was
shared and slow (0.2–0.5× real time), so only a few runs each.

## The Sharpener: shavings buy weapons (Dec 25, Ricardo's decision)
- Ricardo: "Shavings buy weapons, and it gets more expensive with each purchase." Paying shavings to
  raise a weapon's rarity is gone (`GameState.upgrade()`/`upgrade_cost()` and `shop.upgrade_costs`
  removed, the Upgrade button left the Pencil Case rows). A weapon goes up a rarity **only by merging**
  (it plus 2 spares of the same rarity; since the same-type change below: same type too).
- `GameState.sharpen()` buys one weapon: price `sharpener.base × growth^n` (n = buys this Edition,
  `GameState.sharpened`, saved in the page; Steady Hand `upgrade_discount` takes 8/16/24% off). It starts
  over at a New Edition, like the shavings. Type: any from `weapon_types()` (the drop unlocks). Rarity
  from `sharpener_odds()`: `weights` [60, 30, 10, 3, 0.5, 0] shifted rarer by `book_luck` 0.35 per Book
  this Edition reached (and Lucky Loot), locked tiers never roll (`rarity_cap()`), and a rarity you hold
  1 or 2 of gets ×1.5 (`merge_nudge`) so merges come together (replaced by the type lean, see
  "Merging needs 3 of the same weapon"). Lifetime count in the `sharpened` stat.
- `Sharpener` (`scripts/ui/sharpener.gd`) at the top of the Pencil Case, under the wallet: a drawn crank
  sharpener with a pencil in its port, a price card (shaving + number, red while short; the crank wiggles
  when affordable) and the odds as rarity-coloured bars (padlocks for tiers not open). Tap: the pencil
  pushes in, the crank turns twice, shavings curl out (1 s); the weapon pops out over a burst in its colour
  with its rarity pips, then flies into its row (the row's doodle stays empty until it lands, then pops).
  Legendary / first Epic also get the full-screen RareReveal. The widget survives the page's rebuild
  (`PencilCaseScreen._rebuild_now`). A tap while cranking is ignored; during the reveal it lands the last
  one and buys the next.
- Coach `coach_raise` now fires for an affordable Sharpener or a ready merge and points at Merge first,
  else the Sharpener. The "pack" hint fires at the first Sharpener price, its cartoon is shavings into a
  sharpener and a weapon popping out ("New weapon!"). Steady Hand's card shows a sharpener with a "-%" tag.
  Note: the Sketchbook's start_shavings upgrade is still called "Pencil Sharpener" (rename if confusing).
- Sims: `balance_sim` and `agent_sim` bots buy from the Sharpener until short, then merge (agent_sim also
  takes `patch=<json>`, like balance_sim's 5th arg). Best Line at 30 min, seeds 1/2, before → after:
  pro 30/34 → 30/30, active 29/26 → 26/20, Bruno (casual) 40/40 → 40/40, Carla 40/40 → 40/39. At 10 min
  the new start is a bit quicker (pro 11/28 → 26/25, Bruno 25/20 → 30/25). Bots buy ~20 (active) to
  ~33 (pro) weapons in 30 min; tried base 40 (faster start, same end) and base 60/growth 1.12 (slower).
- Tests: `tests/sharpener_test.gd` (price grows, resets on New Edition, needs shavings, cap and unlocks,
  odds lean rarer, nudge, merge, save/load, the Pencil Case widget); economy/coach tests updated.
## Final Exam for casual players (Dec 25, follow-up)
What actually stopped casual Bruno (never moves) on the Final Exam: **not mainly the shield**.
`question_shield` is a damage-taken multiplier (0.5 = the Exam takes half damage while any Exam
Question is alive, `Enemy.damage_taken_mult`). A new probe in `tests/agent_sim.gd` (`_exam_probe`,
printed on each erasure/boss kill) showed the Exam was shielded only 2–6 s of each 10–13 s try. The
tries were short because the Doodle (300 max HP in the late start) was erased in ~12 s: Exam blots
(~104 each at Line 100) plus the three questions' own blots (~70 each, a third of all damage taken),
and the questions sat 500–600 px away, out of reach of short-range rings (blades, clickers, traps).
- **Exam Questions drift in:** speed 0 → 40, `keep_range` 9999 → 150, so they float toward the Doodle
  and hover just outside the weapon ring, where any ring breaks them (readable: the chalk "?" boxes
  come to you). Their blots 4 → 2 damage (their job is the shield, not the damage).
- **The shield shows what's left:** the chalk ring round the Exam has one arc per question still on
  the board; an answered question sends a chalk zap back to the Exam and its arc goes; the last one
  shatters the ring with a bigger pulse and a shake (`Battlefield._question_answered`, `_draw_exam`).
- Exam speed 45 (was 18) was tried too: no clear gain, made two runs worse, so it stays 18. Shield 0.5,
  Exam HP/damage unchanged.
- **Sim seeds now repeat:** `agent_sim` re-seeds after `main.tscn` is added (main.gd calls
  `randomize()`), so the same seed gives the same late-start ring; runs still drift a little.
- Check in `progression_test`: questions drift from ~315 px to 150 px (outside the 118 px ring).

Bruno, `start=99`, 8–10 min per run, same seed before/after (logs in the session scratchpad `bal2/`):

| Seed | Before | After |
|---|---|---|
| 1 | not beaten: 5 tries in 10 min (47/54/53/29/50% left) | 3rd try, 4:41 (11/24%) |
| 2 | 1st try, 0:56 | 1st try, 0:52 |
| 3 | 1st try, 1:08 | 1st try, 1:00 |
| 4 (weak short-range ring) | not beaten: 1 try in 8 min (84%), erased on Lines 94–99 | not beaten: 2 tries (80/39%) |
| 5 | not beaten: 2 tries (62/14%) | 3rd try, 7:13–7:33 (24/4%) |
| 6 | 1st try, 0:46 | 1st try, 0:45 |
| 7 | 1st try, 0:47 | 1st try, 0:46 |
| 8 | 2nd try, 2:47 (23%) | 1st try, 0:41 |
| Carla seed 1 (active) | 2nd try, 2:42 (3%) | 1st try, 0:37 |
| Diogo seed 1 (focused) | 1st try, 0:35 | 1st try, 0:37 |

Result: Bruno beats the Final Exam in 7 of 8 seeds within 3 tries / ~8 min (was 5 of 8). Seed 4
(Squirt Pens, Mouse Trap, a Ruler Blade) is still weak everywhere, also dying on the waves of
Lines 94–99. Active and focused players were already beating the Exam first try or nearly, and still do;
they lose the 2 extra question-blot damage but the fight is otherwise the same. Rows for seeds 1, 5–7
are with the final values; 2–4 and 8 are from the variant with Exam speed 45 (same question changes).

## Volume 2 pages feel like Volume 2: the Volume pool (Dec 25)
- Before, every Scribble with `first_line <= line` could spawn, so Book 13 (Lines 121–130) was ~83% ordinary
  Volume 1 Scribbles (horses, cars, riders...) and The Mirror's page had ~65 of them on screen at once.
- `volume_pools` in balance.json (keyed by world `volume`, only "2" so far) and
  `Battlefield.volume_pool(line, world)` (static, returns {type_id: weight} summing to 1). On a Volume 2+
  Book: the Book's own Scribbles (`"world"` = its id, still gated by `first_line`) fill the rest of the
  pool; Scribbles of *earlier* Books of the same Volume share `earlier_share` (0.2); a curated set of
  Volume 1 **guests** (`guests`: basic, fast, tanky, ranged, shield, paper; a world can override with its own
  `"guests"`) share `guest_share_start` (0.45) on the Book's first page, easing to `guest_share` (0.2) by its
  last: the Book soaks through page by page. Book 14+ plug in by data alone: give their Scribbles
  `"world": "<book id>"` and the world `"volume": 2`.
- Guests are **inked through**: `Battlefield.is_guest` → `Enemy.ink_through(guest_ink)`: faded blue-grey ink (kept apart from the grey Echo), a
  little see-through, a faint grey stain under them. Specials, bosses and Smudges never are.
- Volume 2 pages have `count_mult` 0.6 Scribbles (they are tougher than the Volume 1 fodder they replace);
  boss pages use `boss_line_enemy_factor` 0.3 instead of 0.5, and `Battlefield._max_alive()` caps the page at
  `boss_max_alive` 18 while it is a boss page, so The Mirror reads.
- Untouched: Volume 1 Books, The Last Page (`volume_cfg` is {} for `endless` and volume 1) and the Daily Page
  (skips the Volume pool). `tests/volume_pool_test.gd` checks those, the shares, a fake later Book, inking,
  counts and the boss cap.
- `agent_sim.gd` takes `track=v2` (with `start=121`) to simulate Volume 2 instead of The Last Page.
- Tuning (agent_sim, `start=121 track=v2`, 4 sim-minutes; the box was heavily loaded so runs are short and
  rings differ between runs of a seed): with Book 13's own Scribbles now most of the page, static Bruno
  got stuck on Line 121–122 (Smudge Blots and Echoes standing on him: 5–8 erasures). Fixes: guests ease out
  across the Book (above), page count 0.6, Smudge Blot damage 5 → 4, Echo weight 3 → 2. Then: Bruno seed 4
  0 erasures and beat The Mirror (Line 134 by 4 min; was 8 erasures stuck on 121), Bruno seed 1 3 erasures
  (best 123, its ring drifts to single-target guns), Carla seeds 1/4 one erasure each, best 130/128 (Mirror
  at 2%). Old pool, Bruno seeds 3–5: 0 erasures, Lines 125–128 by 2–3 min. The Backwards Letter is now the
  top damage source on Volume 2 pages; watch it.
- Crash hunt ("FATAL: Index p_index = 1 is out of bounds" once on Book 13): not reproduced. Book 13's new
  drawings broke the rule that enemy fills go through `_fill_poly`: Smudge Blot and The Mirror called
  `draw_colored_polygon`/`draw_polyline` directly. They now use `_fill_poly` (also skips non-finite shapes)
  and `_outline` (`Ink.safe_points`: drops repeated points, skips < 2 distinct or non-finite points); the
  Smudge Blot skips its smear wedge when shrunk; the Backwards Letter skips a letter under 2 px font size
  (and uses `posmod` for its letter); the Echo's footprints need 2+ trail points; The Mirror skips its copied
  ring under a flat transform. `Ink.safe_polygon` is there for other direct polygon fills.

## Start over and Restore purchases (Dec 25)
- Settings → "Start over" (two taps): `SaveGame.start_over()` wipes the notebook to a brand-new game (save, Daily, Boss Rush, goals files; Sketchbook/Gear/GameState from `{}` + `start_page()`), saves, overwrites the cloud copy if cloud save is READY (so it can't restore the old one on next start), then reloads the main scene from the title. Kept: settings, store.json (bought things), the cloud account. `tests/start_over_test.gd`.
- Bookshop → "Bought before?" → "Restore purchases": calls `Store.restore_purchases()`, which now emits `restore_finished(found)` (-1 in test mode). The real Google Play Billing backend isn't in yet: when it is, it must call `_complete` per owned product and then `restore_finished(count)`.
- Capture scripts: besides removing CloudSave from the tree, also set `cs.config = {}` in `_initialize`, or its deferred `start()` still signs in and can pull a cloud save.
## Sounds round 4: Volume 2, stamps, new friends, Boss Rush, Sharpener, gems, Coach (Dec 25)
- 21 new procedural sounds in `tools/make_audio.py` → `make_sfx_extra4()` (own seed 41). Regenerate only
  these with `python3 tools/make_audio.py extra4`. Listed in `Audio.SFX` with a `MIX` level (-4…-14 dB)
  and gap. The repeating ones (footsteps, smears, squeaks, the compass scratch) are the quietest and every
  call passes a pitch spread, so a crowd doesn't drone. No music changes.

| Cue | Trigger (was) |
|---|---|
| `ink_beat` (soft low thump) | `VolumeTransition` LONG: the stain's heartbeat, 4 cues (`blot`) |
| `ink_seep` (wet swell + bubbles) | `VolumeTransition` LONG/SHORT: ink soaks through (`pour`) |
| `ink_drain` (reverse seep + gulp) | `VolumeTransition` BACK: ink drains away (`glub`) |
| `mirror_crack` (snap + icy pings) | `Enemy.enter_phase` when `copies_ring` (The Mirror), on top of `boss` |
| `mirror_shatter` (crash + falling glass) | `Enemy.die(true)` when `copies_ring` |
| `echo_step` (breathy tap + faint echo) | Echo walking, once per stride (`_process` echo branch) |
| `smear` (wet squish) | Smudge Blot dropping a smear |
| `letter_throw` (reversed paper flick) | `Battlefield.enemy_attacks` for `mirror_walk` (`blot`) |
| `stamp_thunk` (heavy rubber thud) | `Bomb._explode` stamp, Rubber Stamp (`stamp`) |
| `wax_sizzle` (press + hiss) | `Bomb._explode` stamp, Wax Seal (`stamp`) |
| `duck_squeak` | Rubber Duck bonk (`note_pop`) |
| `chalk_whoosh` | Chalk Ghost sets off drifting (`poof`) |
| `compass_scratch` / `compass_stab` | Little Compass starts its circle (`scratch`) / stabs (`pow`) |
| `rush_breather` (two soft bells) | `BossRush.boss_down` breather (the boon cards no longer add `discover`) |
| `boon_pick` (note slap + up-pluck) | `BoonPicker` pick (`note_pick`) |
| `crown_win` (short fanfare) | `RushCard` result at 2.0 s when the Crown Ring pops out (first clear only) |
| `crank` (ratchet ticks, ~1 s) | `Sharpener._on_pressed` (`shavings`) |
| `pencil_pop` (pop + pluck) | Sharpener at `GRIND`, the weapon pops out (`loot`; `sparkle` for Epic+ kept) |
| `gem_clink` | Margin: a gem goes in its socket (`KitDrag.drop_sound(it)`; stickers still `sticker_slap`) |
| `coach_pop` (soft bubble) | `Coach` when a hint starts showing |

- `MarginNotesPicker._open_sound()` / `_pick_sound()` are overridable; `BoonPicker` returns "" / `boon_pick`.
- Tested in `tests/audio_test.gd`: `_play_ids` scans every script's `Audio.play(...)` lines (plus the
  ComicScene / VolumeTransition cue tables, `KitDrag.drop_sound` and the picker sounds) and checks each id is
  a listed sound; `_round4_cues` checks each new cue loads, is mixed, and fires from its trigger (and that the
  crack/shatter/letter/crown ones don't fire elsewhere).
## Volume 2's found colours, in pictures (Dec 25)
- The story thread of Volume 2: each Volume 2 boss holds a lost colour. `FoundColours`
  (`scripts/ui/found_colours.gd`) is the one place for it. **Data-driven:** a boss declares its colour
  with `"found_colour": "<id>"` on its enemy entry in balance.json (or its world does, with
  `found_colour` or the older `color`, which is how The Mirror gives `grey`); optional `"found_hex"`
  for paint not in `FoundColours.HUES` (unknown ids get a hue from their name). The palette has 12
  wells, one per Volume 2 Book in shelf order (`slots()`).
- `GameState.boss_story(boss_id, at)` (the battlefield passes the boss's screen position) saves the
  colour once on the Volume 2 track (`Sketchbook.colors`, not in the Daily Page) and emits
  `GameState.colour_found(id, at)`.
- **FoundColourFx** (`scripts/ui/found_colour_fx.gd`, on the reveal layer in main): ~3.8 s, no words,
  never blocks taps. The colour swells out of where the boss stood, drips into a paint pot that fills,
  the palette slides up, a dab flies from the pot into its well (splat, sparkle ring, glow), fades.
  It waits for a big find (RareReveal) or story page that is up, and the Book's ending strip waits for it.
- **Palette on the Bookshelf** (`FoundColours.Palette`, under the Volume 2 shelf once Volume 2 is open):
  a wooden painter's palette, found colours as paint dabs, the rest as dashed empty wells, and a brush
  dipped in the latest colour.
- **Inks:** each found colour is a Doodle ink `found_<colour>` (Store slot "ink"). `Store.ink()` falls
  back to `FoundColours.ink_entry()`, `Store.owns()` is true once the colour is found, `Store.inks()`
  lists cosmetics.json's inks then the found ones (the Bookshop's ink row uses it). Earned only, no
  product grants them.
- Tested in `tests/found_colours_test.gd` (data, a boss's own `found_colour`/`found_hex`, found once
  on Volume 2 only, the drip plays and ends, the strip waits, save/load, ink locked then wearable and
  kept on reload, the palette on the Bookshelf only once Volume 2 is open).
## Text-to-pictures sweep (Dec 25)
- Audit of text players were expected to read: the Book heading ("Book N: name", `main.gd`), Margin Note /
  path / sticker / gem / gem merge / weapon merge / Book star / achievement / Bookshop thank-you announcements
  (all text-only), the weapon kit's skill button (wrote the skill's name), the cloud-load line
  (`cloud_save.gd`, off limits, stays text). Already pictures: every fight announcement, the "stuck here?" New
  Edition tip (`stuck` card), the hint notes (`HintPics`, label of 2-3 words), Sketchbook cards (name + picture,
  sentence in tooltip), the New Edition button (animated books; "New Edition" / "Sure?" kept as names).
- New `scripts/ui/news_pics.gd` (`NewsPics`), drawn on an `AnnouncePic` card like `FightPics`: `book` (a cover
  in the Book's shelf colour with its number swings open onto a page of its paper; `continued` adds a curly
  carry-on arrow), `note` (a yellow note slaps down with `NoteIcon` on it), `path` (a signpost, the picked
  branch lights up, `PathPicker.path_picture` pops), `sticker` (spins in, slaps, "NEW!"), `gem` (drops into the
  pouch; `merged`: `MarginPics.merge_anim` 3 → 1), `merge` (three weapons of the rarity below → one),
  `star` (gold star spins in over what earned it, Ink +n), `achievement` (a medal swings on its ribbon, Ink +n),
  `thanks` (a beating heart). Sticker/gem fly to the Margin, merge to the Pencil Case, achievement to the
  Field Guide. The announced text is unchanged (sims read it).
- Weapon kit skill button: no name; a battery with one cell per hit fills up, an arrow, and the weapon lets
  its move go (spin, fan, blot, puddle, wide beam or burst by family). Name + sentence stay in the tooltip.
- `tests/announce_pics_test.gd`: scans every `announce(` call in `scripts/` for a kind `AnnouncePic` draws
  (only `cloud_save.gd`'s one call is allowed as text), draws every new kind (every note, path and star),
  checks the Hud shows a card and the kit never writes the skill's name.

## Phone performance, pass 2 (Dec 26)
Measured with `tests/perf_bench.gd` (one scene per process; CPU ms a frame from /proc, so other
programs don't count; process + draw, headless, desktop CPU: a low/mid phone is several times
slower). 60 Scribbles kept on the page. Median of 3 runs, before → after:

| Scene | CPU ms/frame | Redraws/frame |
|---|---|---|
| Volume 1 fight (Book 6) | 7.1 → 5.5 (−23%) | 42 → 38 |
| The Machine (Book 11 boss) | 6.6 → 5.1 (−23%) | 47 → 39 |
| Ink Kraken (Book 12 boss) | 7.3 → 5.4 (−27%) | 50 → 39 |
| The Mirror (Book 13 boss) | 7.6 → 6.0 (−21%) | 53 → 48 |
| Book 13, Smudge Blots + smears | 6.2 → 4.7 (−25%) | 42 → 39 |
| Full kit (2 Second Circles, mythics, every sticker/gem) | 14.2 → 8.0 (−44%) | 72 → 65 |
| Daily Page | 4.8 → 3.6 (−26%) | 32 → 28 |
| Boss Rush (full kit) | 14.1 → 8.8 (−38%) | 96 → 75 |
| Margin, sticker carried round the ring | 20.1 → 7.8 (−61%) | 84 → 50 |
| Volume transition | 4.6 → 2.7 (−42%) | 24 → 23 |
| Bookshelf over a fight | 7.3 → 4.4 (−39%) | 47 → 31 |

What dominated and what changed (looks unchanged: compared side by side):
- **Shots hitting Scribbles** (Projectile loop: 550 `is_targetable` + 370 `touches` calls a frame
  with a full kit). Enemy caches its body's centre offset, width and a bounding radius per height
  (`_cache_geo`), `touches` rejects far points before the capsule, and every hit loop (shots,
  blasts, traps, the Friend's dives, cones) tests geometry before `is_targetable`. Same results
  (perf_test checks every body, grown or not). `Battlefield.any_dust` skips the Chalk Dust check.
- **Ink.disc / Ink.line** (every doodle): a disc is now n/2−1 quads with cached corner directions
  (half the cost, same pixels); a thick line only gets a round cap where it bends enough to show a
  notch (> ~0.4 px). Lines/discs rendered pixel-identical in a before/after capture.
- **Hidden things don't redraw**: Scribbles (and the Doodle, the weapon ring) wholly under an open
  notebook screen (`OnScreen.cover`, set by NotebookScreen; `StickFigure.cover`) or off screen
  (`StickFigure.view`) redraw every 8th frame; closing the screen redraws them at once. In very big
  crowds a hit or dying Scribble redraws on twos instead of every frame.
- **Idle UI**: the Margin's RingView redraws on a change (signature), at 30 fps while something
  moves (carry, pick-up, burst, gems twinkling, spinning ring style, finger), else at the boil rate,
  never off screen. PicButton, DailyButton, RushButton, DailyBar step at `OnScreen.ANIM_FPS`;
  GoalsButton at the boil rate unless it wiggles. The HUD no longer redraws every frame during an
  announcement (only a text one's last half second fade).
- **Halftone dots** (`ComicArt.halftone`, ~1500 draw_circle calls a frame in the Volume transition
  and choice) are baked once into a small texture of just their corner, filled like draw_circle.
- Already capped before: stains 50, smudges 24, numbers 18, erases 10, smears 40.
- Web export (`--export-release Web`) built and loaded to the title screen in headless Chrome with
  no script errors.
- Left open: WeaponRing still redraws all weapons every frame (the ring turns); a rotating child
  for the static skill tracks would save ~1 ms with a full kit. Enemy `_compute_pose` runs every
  frame even when the redraw is skipped.


## Phone and web habits: info windows, Back, weapon switching (Dec 26)

Ricardo's rule (see Standing rules): every change is web- and app-ready. Applied across the app:
- **InfoNote** (`scripts/ui/info_note.gd`): the "what's this?" window. A yellow paper card grows
  out of the finger: optional moving picture, title, short line, optional action button (greyed with
  the reason when it can't be done). Tap outside, ×, Back or Esc closes it. Every NotebookScreen has
  one (`info`) and `explains(control)` makes a tap on an info-only control open it.
- **Field Guide**: tap any Scribble card, achievement row or count to read it.
- **Stickers and gems** (Margin): tap one → window with its cartoon, name, effect and **Equip**
  (onto the picked weapon, or held for the next weapon tapped). Press-and-hold still lifts it to drag.
- **Weapon switching**: with a ring weapon picked, tapping another ring weapon picks that one
  (it used to swap their places, so you couldn't kit out one weapon after another). A spare still
  goes into the slot you tap; an empty slot still takes the picked weapon.
- **HoldInfo** autoload (`scripts/autoload/hold_info.gd`): press and hold (0.5 s) anything with a
  tooltip → the same window. A quick tap still presses it; the release after a hold never does.
  Groups `no_hold_info` (sticker sheet, gem pouch, ring) keep their own hold-to-lift.
- **Tooltips off on phones** (`gui/timers/tooltip_delay_sec.mobile`, web_android, web_ios): the
  black box never shows on a phone. On a computer hover tooltips stay as extras.
- **Back never quits the game** (`config/quit_on_go_back=false`): Back (Android) and Esc close the
  info window, then the open page (`GameUI.go_back`).
## Achievements for the newer features (Dec 25)
- 15 more in `balance.json → achievements` (40 in all), each with its own picture in `AchievementRow._picture`:
  The Other Side (`volume_2`: Volume 2 opened, 3 Ink), Through the Page (`met_v2` 3: Smudge Blot, Echo,
  Backwards Letter met, 4), Broken Mirror (`boss_the_mirror`: Book 13's boss star, 8), Boss Rush! (`rush_clears`,
  8), Rush Hour (`rush_fast`: a full clear under `Sketchbook.RUSH_FAST` = 600 s, 10), Not a Scratch
  (`rush_flawless`: a rush boss page without a hit, 5), Duck Duty / Ghost Writer / Full Circle
  (`boss_with_duck|ghost|compass`: a boss beaten with that friend along, 3 each), Three in a Row / Every Day
  This Week (`daily_streak` 3 / 7: Daily Page days in a row, 2 / 6), Sharp Shopper (`sharpened` 25, 3), Lucky
  Shavings (`sharpened_legendary`: a Legendary out of the Sharpener, 5), Fully Stuck (`full_kit`: every sticker
  slot and gem socket of one weapon filled, 3), Radiant! (`gem_tier` 5, 6).
- Hooks: `Battlefield` bumps `boss_with_<friend>` next to `bosses`; `Sharpener._on_pressed` bumps
  `sharpened_legendary` (one line, amount 0 or 1). `BossRush` keeps `flawless` (saved in boss_rush.json): a boss
  page counts if `GameState.hp_changed` never went down on it (heals and page swaps don't count).
  `Sketchbook.sync_records()` also records `daily_streak` (`daily_streak()`: longest run of days in `Daily.best`
  with tries), `volume_2`, `boss_the_mirror` (from `stars["v2:13"]`, so old saves get it) and the rush stats
  from `BossRush` (clears, best_time, flawless); it now also listens to `GameState.loadout_changed`,
  `track_changed`, `gems_changed`, `stars_changed` and `BossRush.changed`. Rush stats are only paid after
  `Daily.restore()` (sync skips while a run is on, the rush's notebook copy would be thrown away).
- `gem_tier` and `full_kit` are read live in `stat_value` (`Sketchbook.LIVE`), not stored, and `_check_live()`
  only runs the check when one is actually reached: a save written before they existed loads exactly as saved
  (save_test compares snapshots). `Sketchbook._loading` keeps `from_dict`'s own signals from syncing half a notebook.
- Field Guide: an earned achievement sets `unread_guide` (tab "!") and `unread_achievements`: a red "!" dot
  (`FieldGuideScreen.NewDot`) on the Achievements switch until that page is opened. `GameUI` re-checks badges on
  `achievements_changed` and clears the tab's "!" if the Field Guide is already open. Earned rows keep a full bar.
- Volume 2 cards: new trait pictures in `GuideCard.draw_trait`: `smear` (grey blot leaving a wet trail),
  `echo` (a faded copy walking your path late), `mirror` (dashed middle line, a backwards R opposite you),
  `copies` (a mirror throwing your sword back, grey); they come first in `traits_of`. `GuideCard.track_of(id)`
  puts Volume 2 cards (The Mirror) on the verso paper instead of The Last Page's.
- Tests: `tests/achievements_v2_test.gd`; `boss_rush_test` marks the rush achievements as earned before its
  Ink check (their Ink is checked in the new test).
## UI polish: pencil loops, Boss Rush ring, duck hops, notch (Dec 26)
- `Ink.loop_points(center, radii, seed, wobble, turns)`: a smooth hand-drawn loop (ellipse when the radii
  differ). The wobble is a few slow bulges, not per-point jitter, with enough points to stay round at any
  size, and it goes round a bit more than once and ends off its start, like a pencil circling something.
  The wobble is capped at 10% of the radius.
- Coach: the tab/button hint is now a highlighter-yellow pencil loop round the tab, drawn in over 0.45 s,
  boiling, with a lighter second pass (was a glowing rectangle). The boss ring, the ghost stick's rings and
  the tap ripple use `loop_points` too (they looked like polygons). See-through loops go down as one
  `draw_polyline` (`Coach._loop`), because `Ink.line` draws segment by segment and its overlapping joints
  showed as beads at low alpha.
- Boss Rush result card: the red ring round the boss that erased you is now an ellipse round the figure
  (`RushCard.lost_loop`), and the sheet edges and Book number tabs are drawn last (`_draw_tabs`), so neither
  the ring nor the red crosses cover a Book's number any more.
- Rubber Duck demo (`FriendDemo`): the duck springs from home onto each Scribble's top and back
  (`DUCK_STOPS`/`DUCK_LEGS`/`DUCK_HOP`), hangs at the top of each hop (`_hang` eases it), each hop draws a
  dashed pencil arc, and each bonk gets little impact strokes.
- Phones with a notch: the game runs immersive, so `GameUI` now keeps the whole UI inside the display's
  safe area (`safe_insets()`, phones only; `GameUI.fake_insets` pretends one in tests/captures), and
  `Main._layout` starts the fight's page under the lowered HUD. Daily, Goals and Rush cards' dim covers the
  notch strip too.
- Locked Doodle Friend cards drop the "???" line: the faded picture says locked, and the two-line unlock
  text ("Get hit by 20 ink blots or arrows") no longer spills out of the card.
- Checked every screen at 540×960, 720×1280 and 1080×2400 (with and without a pretend notch), and the
  dog-ear close corner on every paper (all Book papers incl. verso and the dark ones, dotgrid, kraft,
  watercolor, plain day and night): it was fine, no change.
- `tests/ui_polish_test.gd`.

## Weapon balance pass: short-range weapons (Dec 26)

- **DPS sim** `tests/weapon_dps_sim.gd` (`-- [seconds] [types|all] [json out]`): a ring of 6 identical
  Rares (no traits) fights, per Book band (early L15 / mid L55 / late L105), a crowd of that band's
  Scribbles and the band's range-keeping boss (Eraser Spawn 190 px, Group Chat 210, Broken Sign 230,
  HP ×100 so it never dies). Weapon damage is scaled by the band's HP growth, so DPS compares
  across bands. Seeded per case; the battlefield is hidden while it runs (≈2× faster). Full run ≈5 min.
- **Test** `tests/weapon_balance_test.gd` (4 s scenes, ≈3 min): every weapon's band score (crowd and
  boss, each vs the median weapon) ≥ 50%, its boss DPS ≥ 25% of the median, and the short-range
  weapons hurt the late boss.
- **What the sim found:** blades (85 px from the ring) and flames couldn't reach a boss at 230 px;
  mouse traps / glue never hurt bosses (bosses are fliers and traps were set halfway to them, where
  they never walk); stamps missed flying bosses (stamped at their feet); the Eraser Shield did nothing
  to bosses. Aim-anywhere weapons (bolts, clickers, bombs, stamps) are 2–3× the median vs a lone
  boss because all 6 hit, not just the 1–2 facing it; that is structural, only trimmed.
- **Fixes (small, identity kept):**
  - *Lunge* (`weapons.<blade>.lunge`, px): a blade with nothing in its arc but a Scribble just past it
    steps out toward it and swings from there (drawn stepped out: `Slot.lunge`). Sword/Flamberge 60,
    Paper Cutter 50, Ruler/Anchor 40. Sword 12→14, Flamberge 9→11 damage.
  - *Traps*: aimed at a Scribble that keeps its range (or doesn't move) they're set right under it
    (under a flier's body); a boss is too big to float over a mouse trap or glue (`Trap._grounded`).
    Mouse Trap 26→22, Glue 3→4 damage.
  - *Flames* swivel onto the nearest Scribble in `fire_degrees` 120 (like guns); Frost Spray 1.8→2.4.
  - *Stamps* land on a flier's body. Rubber Stamp 20→17, Wax Seal 16→13, marks 3.5/3.0→2.0/1.8 s.
  - *Eraser Shield* `reflect` 6: each enemy shot it rubs out flicks back at the shooter
    (`EnemyShot.shooter`, `Battlefield.pulse(..., reflect)`). Ice Pack range 120→150.
  - Laser Pointer fire 60→90°, Storm Bow 7→8. Trims: Static Balloon 7→6, Cursor Clicker 0.3→0.34 s,
    Board Duster 17→15 (dust 4→2.5 s).
- **Result (score = mean of the 6 scenes vs median):** bottom went from Mouse Trap 0.29 / blades and
  flames ~0.6 to 0.75+ (Rubber Band, Shuriken, Abacus, Sword ~0.78); the late boss went from 0 DPS to
  ~30 for Sword/Flamberge and ~120 for traps. Top: Board Duster 2.7, stamps ~2.5, Static Balloon 2.5.
## Volume 2, Phase 2: Book 14 "The Quiet Song" (Dec 25)
- Story: on the back of the pages the Doodle finds a sheet of music the Master Eraser rubbed out. The
  loose notes run wild, and a metronome hangs upside down over the page, ticking. Beating it brings
  **blue** back (`"found_colour": "blue"` on the boss; see "found colours").
- World `music` (Volume 2, Line 131, boss `the_metronome`, strip words "TICK... TOCK" / "BOING!"), theme
  `music`, paper `papers/music.gd`: cream manuscript paper with staves, treble clefs and bar lines; the song
  is rubbed out (grey ghost notes, white eraser smears, pink crumbs, a quiet "pp"). **The staves are grey
  until blue is found, then they print in blue** (`music.gd staff_color()`), the first place a found
  colour shows. Background notes are kept faint so the Scribble notes read at a glance.
- Scribbles (each asks the player to move, each a different shape of danger: circle, line, cone):
  - **Hopping Note** (`hop` [sit s, air s], `slam_radius`): a fat quarter note with eyes. It jumps at
    the Doodle (at most `HOP_REACH` 230 px a jump); a red ring fills where it will land, and the landing
    hurts only if the Doodle is still inside (`Enemy._hop_move/_land`). Weapons can hit it in the air.
  - **Eighth Notes** (`baton` half-length, `baton_spin`): two notes joined by a thick beam, twirling like a
    baton. It drifts to about half a beam from the Doodle so the beam's end sweeps over it; the beam
    hurts on touch (once per `attack_interval`). Weapons hit it anywhere on the beam (`body_segment`
    = `beam_points()`).
  - **Forte** (`gear: "forte"`, `windup`, `shout_range`, `shout_degrees`): a bold purple "ff" on legs. It
    stops at `keep_range`, breathes in (it swells, a red cone fills toward where the Doodle was) and
    shouts: hurts only inside the cone (`_shout`), else counts a dodge.
- Boss **The Metronome** (`tempo` s per swing, `arm_length` 470, `arm_swing` 62°): a wooden pyramid
  hanging upside down at the top of the page (pivot `play_rect.top + 1.45 × size`), slowly following
  the Doodle along it. Its long steel arm and brass weight swing across the page (the reach is a faint
  red fan with a dashed edge, a ghost of the arm shows which way it's going); arm or weight touching the
  Doodle hurts (`_metronome`, cooldown `attack_interval`). TICK / TOCK at each end (`_tick`). It calls
  Hopping Notes every 10 s. Phases: 66% "speeds up!" (`tempo_mult` 0.78 and `tick_shots` 1: each tick
  flings a note, `Battlefield.throw_shots`, shot kind `note`), 33% "goes presto!" (`tempo_mult` 0.8,
  `tick_shots` 3, summons faster). The safe spots: right beside it (out of the 62° swing) or far below
  the arm's reach; slipping past just after the arm goes by.
- Wave weapons (family `wave`, Volume 2 only): **Toy Trumpet** (Line 131, wide 70° arc, big knockback)
  and **Tuning Fork** (Line 134, spark, narrow 38°, long range, blue ink). A wave is a `Projectile` of
  kind `wave`: an arc that grows from where it started and hits every Scribble it crosses once
  (`arc_half`, `_wave_step`). Perks widen it (`arc_mult`). Skill **Crescendo**: three full rings roll
  out from the Doodle, each a bit slower and harder. Weapon art `trumpet` / `fork`.
- Strips: Book 14's opening/boss/ending use the usual panels (the Metronome's portrait swings its arm).
  **Volume 2 endings now show the found colour**: the outro's second panel is `found` instead of
  `dressed` (Volume 2 bosses give no outfit): a drop of the colour falls, splashes (PLIP!) and soaks
  into the page (`StripScene._paint_found`, colour from `FoundColours`). Book 13's ending gets it too and
  now turns the page to Book 14.
- Bookshelf: the V2 shelf's second spine is Book 14 (data-driven from `worlds`).
- `tests/agent_sim.gd` takes `track=v2` (with `start=` > 120) to run late starts on Volume 2.
- **Winding up** (`rest_every` 6 ticks, `rest_time` 3.5 s): every 3 full swings the Metronome stops, its
  arm goes limp and short (harmless, no fan), its key spins, and it sinks down next to the Doodle where
  short-range rings reach it, then rises and swings again. Added after the first sims (below).
- `agent_sim._dodge` knows the Metronome like a player would: stand beside it (out of the swing), walk in
  to hit it while it winds up.
- Sims (`agent_sim ... start=131|139 track=v2`, late loadout: mythic/legendary ring, Edition 8–10; one run
  each, a shared slow machine, 4–8 game min):

| Run | First version (damage 8, no wind-up, old dodge) | Final |
|---|---|---|
| Bruno (casual, never moves) start 131 | Lines 131–139 in 4:07, Metronome 1st try in 19 s, best 148 in 8 min | (same values for him; not re-run) |
| Bruno start 139, seed 2 | Metronome 1st try in 42 s, best 150 | — |
| Bruno start 139, seed 1 | — | through the Metronome, best 150 in 5 min, no erasure |
| Carla (active, dodges) start 139, seed 1 | erased 3 times by the arm (556–695 damage a try, boss left at 69/45/57%), stuck | Metronome 1st try in 39 s, best 150, no erasure |
| Carla start 139, seed 2 (wind-up, old dodge) | — | Metronome 1st try in 73 s, best 148 |

  What held Carla: her old dodge drifted back to the middle of the page, right under the swing, and ran
  away from the boss, and her ring was short-range. A careless dodger can still lose tries (seed 1 with
  the old dodge was still stuck at 140 when the run was cut), which is the point of the boss; a standing
  player with a long-range ring beats it first try. Lines 141+ on Volume 2 still read as Book 14 until
  Book 15 exists (world lookup takes the last Volume 2 world).
- Tested in `tests/book14_test.gd` (data, world lookup, Scribble picks, each Scribble's dodge/hit, the
  Metronome's swing, safe spot, phases and notes, blue, the wave and Crescendo, strips, shelf).
## Bug hunt: long soaks (Dec 26)
Windowed (xvfb) and headless `--verbose` soaks through Books 1–13, page turns, Book changes, bosses,
erases, the Volume switch from the Bookshelf, Daily Page, Boss Rush, New Edition and every screen.
- "Lambda capture at index 0 was freed" on every Book change: main.gd connected a lambda holding the
  TitleScreen to `Settings.changed`; after Play the cover is freed but the lambda stayed (each paper
  change emits `Settings.changed`). Now `Main._follow_theme(c)` disconnects on `tree_exiting`.
- Wrong paper after a Book change: `GameUI.turn_page` kept ONE callback, so a second turn asked for
  while the sheet swept (an erase, a Daily start, another Book change) dropped the first; and the
  Book-change callback applied the paper captured when the turn began, so an erase setback into the
  Book before got the newer Book's paper. Turns now queue (`_turn_only: Array[Callable]`, all run
  in order when the sheet covers; a New Edition clears them) and the callback reads
  `GameState.world()` at cover time.
- Paper stuck on the Daily Page's / Boss Rush's Book after a run: `Daily.restore()` reloaded the
  notebook while `active` was still true, so its `line_changed` looked the Line up on the run's Book.
  It now leaves the run first.
- Story strip vs Margin Notes deadlock: a strip counting down its DELAY counted as `showing()`, a
  pick offered in that moment waited for it and the strip waited for the pick, forever (no strip or
  pick again that session; mid-fade it also left the fight paused). `showing()` is now past DELAY.
- `Ink.text` with size 0 (labels popping in from 0, e.g. the Daily result's score) made the text
  server log errors; it now draws nothing at size <= 0.
- Counts overflowing: `line_reward` grows 1.1^Line, so a long Last Page run passed int64 and
  shavings went negative ("-5654.3Q" at Book 103). `SaveFile.MAX_COUNT` (4e18), `SaveFile.count(f)`
  (float -> clamped int) and `SaveFile.add(a, b)` (clamped sum) now guard shavings, Ink, stats, prices
  (Sharpener, Sketchbook ranks), boss/New Edition Ink, the Parrot's theft and damage/heal labels;
  loading clamps shavings/Ink to the cap.
- Capture scripts: start the TitleScreen (`start()`) instead of freeing it, or the fight stays paused.
Tests: `tests/page_turn_test.gd` (turn queue, paper at cover time, Daily paper, theme follow
disconnect, strip/pick deadlock), `tests/overflow_test.gd`.
## Merging needs 3 of the same weapon (Dec 26, Ricardo's decision)
- `GameState.merge_partners()` / `can_merge()` / `merge()`: a weapon merges with **2 other copies of the
  same type and rarity** (was: 2 spares of its rarity, any type). Copies in the ring count too (spares are
  eaten first): three of one kind often all sit in the ring after "best ring". An eaten ring copy's slot
  goes to the merged weapon if it was a spare, else it's left empty. The result keeps its type, goes up one rarity; the eaten copies'
  stickers go back on the sheet and their gems home, as before. Everything that asks "can it merge"
  (`any_mergeable()`, Pencil Case rows, Margin spare-card arrows and Merge button, ring arrows, the tab badge,
  coach `coach_raise`, the sims' bots) goes through `can_merge()`, so all follow the rule.
- Getting the third copy: `merge_wants(rarity)` lists the types you hold 1 or 2 of at that rarity (2 weighs
  double, and double again if a copy is in the ring); `pick_type(rarity, lean)` picks one of those with
  chance `lean`, else any unlocked type. The Sharpener uses `sharpener.type_lean` 0.85 (replaces the old
  rarity `merge_nudge`: the odds bars are now just the Book-shifted rarity odds), boss/elite/Smudge/start
  drops (`roll_weapon`) use `loot.type_lean` 0.5. To keep the pace, the Sharpener got cheaper:
  `base` 80 → 60, `growth` 1.1 → 1.08. Showcase drops stay random. `copies_of(type, rarity)`.
  No picker in the UI: it just leans.
- Pencil Case Merge button (`pencil_case_row.gd`): three little doodles of that weapon, the ones you have
  in ink with their glow, the missing ones as faint pencil outlines, three dots under them (filled = have),
  an arrow and the weapon in the next rarity's colour. Disabled buttons now fade to 0.7 (was 0.55) so the
  "2/3" stays readable. The merge animation slides three copies of the weapon together (was cards).
- Tests: `economy_test` (different types refuse, 2 + a stranger is one short, other rarity doesn't count,
  3 staffs merge and the strangers stay), `sharpener_test` (no rarity nudge, merge_wants weights, full/no
  lean, the Sharpener leans to the third copy ~65%, drops lean gently, save/load keeps a merge ready),
  ring copies merge (spare first, slot handover, all-ring trio).
- Sims, best Line at 10 / 30 min, seeds 1 and 2 (balance_sim pro/active, agent_sim Bruno/Carla). Before =
  main (any-type merges); "same type, untuned" = lean 0.6/0.3, old prices; "final" = the values above.
  | bot | before | same type, untuned | final |
  | pro | 24, 29 / 35, 39 | 26, 17 / 40, 29 | 21, 24 / 34, 32 |
  | active | 23, 20 / 30, 30 | 18, 17 / 21, 23 | 20, 19 / 25, 22 |
  | Bruno | 30, 30 / 45, 47 | 23, 28 / 31, 30 | 29, 30 / 38, 40 |
  | Carla | 28, 29 / 39, 30 | 20, 22 / 30, 36 | 29, 19 / 40, 34 |
  The 10-minute pace is back; at 30 min the final values are still a few Lines behind for pro/active/Bruno
  (the Line-40 boss wall needs Epics, and 3 Epics of one type take longer). Also tried lean 0.85/0.5 with old
  prices (Bruno 30, 21 / 30, 39) and growth 1.08 alone (Bruno 25, 28 / 39, 40). Next knob if it's still
  slow: `book_luck` 0.35 → 0.45, or `type_lean` 0.95. Runs were on a shared, slow machine; seeds 1–2 only.
