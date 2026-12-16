# Combat rethink: weapons, friends and waves (proposal, Dec 16)

Status: **proposal for discussion, nothing built yet.** Updated with weapon skills, Doodle
equipment and builds/farming. Ricardo asked to rethink the whole weapon
system before doing anything: about 50 weapons, 6 rarities, elemental and magical effects, more
to do with friends, and waves that aren't so simple.

---

## 1. Where we are vs. what was planned

| Area | Original plan (GDD) | Built so far | What Ricardo wants now |
|---|---|---|---|
| Weapon types | Sword, staff, bow | Sword, bow, staff, quill (4 types) | About 50 weapons, many feel |
| Rarities | 5 (white → gold glow) | 5, with Epic/Legendary perks | 6 rarities |
| Weapon effects | Rarity = more damage | Perks: pierce, wider swipe, bigger blast, more drops | Magic, fire, burning, "go crazy" |
| Ring | 6 slots orbiting, fire outward | Same, plus a 7th slot from the Sketchbook | (keep: it's the game's identity) |
| Crafting | Merge 3 into the next rarity; hats, capes, shoes | Merging done; no gear | Fits in (see 6) |
| Friends | Pet that helps | 5 friends, 1 slot, levels 1–5 | Loves it, wants more |
| Waves | More HP per Line, new types over time | Same, plus world Scribbles and bosses | Waves feel too simple |

**The problem in one line:** every weapon right now is "hit the nearest Scribble for a number".
Rarity only makes the number bigger. There are no choices to make when building a ring, so
combat is straightforward to watch and to play.

---

## 2. What we want combat to feel like

1. **Building a ring is the game.** Which 6 weapons, in which slots, with which friends. The
   good moments are discovering combos ("my frost staff slows them so the flamethrower cooks
   them").
2. **Readable on a phone.** Effects must show at a glance: burning Scribbles have little crayon
   flames, frozen ones are coloured blue, poisoned ones drip green.
3. **Still idle-friendly.** Everything works without touching the screen. Moving the Doodle and
   the new active ability are a bonus for people who play actively.
4. **Stationery, not swords and sorcery.** Every weapon is something a kid could doodle or find
   in a pencil case. Being on-theme is what makes 50 weapons feel like ours.

---

## 3. The weapon system

### 3.1 Families (code) and weapons (data)

50 hand-coded weapons would take forever to build and to balance. So we split it in two:

- **~10 families.** Each family is one way of attacking, written once in code: swipe, shot,
  blast, spray, boomerang, beam, aura, trap, summon, chaos.
- **~5 weapons per family.** Each weapon is mostly data: name, drawing, stats, element and one
  special rule picked from a shared list ("chains", "returns", "leaves a puddle", ...).

New weapons later are mostly a JSON entry plus a small drawing.

### 3.2 Six rarities

| # | Rarity | Glow | What it adds |
|---|---|---|---|
| 1 | Common | grey | Base weapon |
| 2 | Uncommon | green | +stats, 1 minor trait |
| 3 | Rare | blue | +stats, 1 trait |
| 4 | Epic | purple | 2 traits; half-strength signature (what Epic perks do today) |
| 5 | Legendary | gold | 2 traits + the full **signature** effect |
| 6 | **Mythic** (new) | animated rainbow ink | Signature **evolved** (e.g. Flaming Sword → leaves a fire trail), plus a unique look |

- **Traits** are small random bonuses rolled on the weapon: +crit, +burn chance, +range,
  +attack speed, +damage vs bosses, ... Two weapons of the same rarity are no longer identical,
  which gives rerolling a purpose.
- **Mythic** only comes from merging 3 Legendaries, or from world bosses at high Lines. It's the
  long-term chase.

### 3.3 Elements (art supplies)

| Element | Drawn with | Status effect | Looks like |
|---|---|---|---|
| Fire | red/orange crayon | **Burn**: damage over time; stacks | little crayon flames |
| Frost | light-blue coloured pencil | **Chill**: slower; 5 stacks → **Freeze** | blue tint, frost lines |
| Spark | yellow highlighter | **Shock**: hits chain to nearby Scribbles | zig-zag lightning |
| Ink | green marker | **Poison**: stacking damage; spreads when they die | green drips |
| Glitter | gel pen | **Sparkle**: crits and random bonus effects | sparkles |
| Graphite | pencil | **Smudge**: armour shred, they take more damage | grey smears |

**Combos** are where the depth comes from:
- **Melt:** Fire on a frozen Scribble → big burst.
- **Shatter:** Spark on a chilled one → chain lightning that freezes.
- **Wildfire:** Poison plus Burn → poison spreads as fire.
- **Prism:** Glitter copies whatever statuses the target already has to the next target.

### 3.4 The ~50 weapons

★ = has an element by default. Signature effects are in italics.

**Blades** (melee swipe, the current sword)
1. Pencil Sword: basic swipe
2. Ruler Blade: long reach, narrow; *measures twice: every 3rd swing hits twice*
3. Scissors: two quick snips; *cuts shields in half*
4. Paper Cutter: huge slow chop; *executes Scribbles below 15% HP*
5. ★ Crayon Flamberge (fire): swipe leaves burning strokes; *Mythic: a fire trail behind the Doodle*

**Bows** (straight shots that pierce)
6. Doodle Bow: the current bow
7. Crossbow Clip: slow, heavy shots; *pierces everything in a line*
8. Rubber Band: fast flicks; *each shot bounces once*
9. Pencil Launcher: shoots pencils that stick and keep damaging
10. ★ Storm Bow (spark): *every arrow chains to 2 Scribbles*

**Staves** (blasts, the current staff)
11. Doodle Staff: the current staff
12. ★ Crayon Staff (fire): blast leaves a burning patch
13. ★ Frost Wand (frost): blast chills, freezes at 5 stacks
14. ★ Glitter Wand (glitter): fires 3 random magic bolts
15. ★ Ink Pot Scepter (ink): blasts leave poison puddles

**Pens** (spray and fan, the current quill)
16. Quill: the current quill
17. Fountain Pen: *ink puddles slow Scribbles*
18. ★ Spray Paint (any colour = element): short cone mist, applies its colour's status
19. Marker: draws a line on the page that damages anything crossing it
20. ★ Gel Pen (glitter): fan of sparkly drops; *high crit*

**Throwables** (thrown, comes back or bounces)
21. Paper Plane: homing
22. Protractor Boomerang: *goes out and back, hits twice*
23. Paper Shuriken: *bounces between 4 Scribbles*
24. Thumbtack Scatter: 6 tacks; *tacks left on the page hurt Scribbles that walk over them*
25. Crumpled Paper Ball: knocks back hard; *stuns*

**Beams** (continuous)
26. Laser Pointer: thin beam, ramps up the longer it holds a target
27. ★ Magnifying Glass (fire): a sun beam that sets things on fire
28. ★ Flashlight (glitter): wide cone; *dazzles: Scribbles miss attacks*
29. ★ Highlighter Beam (spark): sweeping beam, shocks
30. Overhead Projector: *slow, enormous beam across the page*

**Auras** (around the ring, close range)
31. Spinning Compass: a blade that sweeps the ring's edge
32. Eraser Shield: *blocks enemy shots that cross the ring*
33. ★ Hot Glue Gun (fire): burning aura; Scribbles get stuck
34. ★ Ice Pack (frost): chilling aura
35. Paperclip Flail: a chain that swings out and back

**Traps** (placed on the page)
36. Stapler Turret: staples a turret to the page that shoots on its own
37. Mouse Trap: snaps the first Scribble that steps on it; *huge damage*
38. ★ Glue Puddle (ink): slows and poisons
39. Push-Pin Mines: pins that pop when walked over
40. Sticky Trap: *the Scribble is stuck until something hits it*

**Summons** (they draw helpers)
41. Origami Crane Deck: folds cranes that dive-bomb
42. Chalk Golem Stick: a slow tank that walks out and fights
43. ★ Ink Spider Pen (ink): little spiders that poison
44. Sketch Clone: *a pencil copy of the Doodle with your second-best weapon*
45. Paper Doll Chain: a row of dolls that soak up hits

**Chaos** (silly, for fun builds)
46. Rubber Duck: squeaks; *confuses Scribbles so they fight each other*
47. Banana Peel: Scribbles slip and slide into each other
48. Pencil Sharpener: grinds Scribbles that get too close; *more shavings*
49. Glitter Bomb: huge sparkly explosion every 10 s
50. The Last Pen: *each hit has a 1% chance to rewrite a Scribble as a friend for this Line*

### 3.5 Synergies (set bonuses)

Weapons carry tags (School, Art, Office, Kitchen, Magic), and a ring with matching tags gets a
bonus:
- **School supplies ×3:** +15% attack speed.
- **Art set ×3:** every status lasts 50% longer.
- **Office ×3:** traps and turrets last twice as long.
- **"Same colour" ×4 of one element:** that element's combo is stronger.

The bonus shows on the Margin screen, so building a ring becomes a puzzle.

---

## 3b. Weapon skills and stickers

Every weapon gets a **skill**: a bigger move it does by itself, so it still works when idle.
Rarer weapons get a second one.

### How skills trigger (idle-friendly)
- **Charge:** fills with every hit; at 100% the skill fires. Shown as a small ring that fills
  under the weapon.
- **Trigger:** some skills fire on an event instead: on a kill, on a crit, when the Doodle drops
  below 30% HP, or when a boss shows up.
- A Common weapon has 1 skill slot; Rare 2; Legendary and Mythic 3 (the 3rd is its own,
  built-in signature).

### Skills per family (examples)
| Family | Skill | What it does |
|---|---|---|
| Blades | **Whirlwind** | Spins a full circle around the ring |
| Blades | **Lunge** | Dashes out to the farthest Scribble in its arc and back |
| Bows | **Volley** | 7 arrows in a fan |
| Bows | **Snipe** | One huge arrow at the Scribble with the most HP |
| Staves | **Meteor** | A big ink blot falls from above; leaves the staff's element on the ground |
| Pens | **Ink Flood** | Paints a wide puddle that slows everything |
| Throwables | **Ricochet Storm** | The next throw bounces 10 times |
| Beams | **Overcharge** | Beam twice as wide for 3 s |
| Auras | **Pulse** | The aura bursts out to 2× its size |
| Traps | **Snap!** | Every trap on the page goes off at once |
| Summons | **Rally** | All summons get +50% speed and damage for 5 s |
| Chaos | **Wild Card** | A random other family's skill |

### Stickers: the skill system you collect
Instead of every weapon having a fixed skill, skills come as **stickers** you stick onto
weapons. It's very on-theme: kids put stickers on their pencil cases.

- Stickers drop from elites, bosses and Smudges. They come in the same rarities as weapons.
- Each weapon has sticker slots (1–3 by rarity). Pull a sticker off and put it on another
  weapon whenever you like.
- Some stickers only fit some families (Volley needs a Bow), and some fit any weapon:
  - **Fire Sticker:** adds burn.
  - **Lucky Star:** +crit.
  - **Double Tap:** 15% chance to attack twice.
  - **Vampire Fangs:** heals on kill.
- This is the main way players **customise** a build without needing the perfect drop.

---

## 3c. Doodle equipment (changes how the Doodle looks)

The Doodle wears what you give it, drawn on in the same ink style. Six simple slots:

| Slot | Examples (drawn on the Doodle) | Main stats |
|---|---|---|
| **Hat** | paper crown, wizard hat, Viking helmet, propeller cap, chef's hat | HP, element damage |
| **Face** | glasses, eye patch, mustache, ninja mask | crit, range |
| **Body** | cape, knight's armour (cross-hatched), hoodie, lab coat | armour, HP, regen |
| **Off-hand** | shield, spell book, lunchbox, flag | block chance, skill charge |
| **Shoes** | sneakers, boots, roller skates, flippers | move speed, dodge |
| **Trinket** | backpack, badge, lucky coin, friendship bracelet | shavings, friend power, loot luck |

- Each item has a rarity (same 6) and rolls 1–4 stats, more at higher rarity.
- **Sets** give bonuses for 2/4/6 pieces, and **each world drops its own sets**:

| Set | Drops in | 2 pieces | 4 pieces | 6 pieces |
|---|---|---|---|---|
| **Knight** | Notebook | +armour | blocks every 5th hit | thorns: Scribbles that hit you take damage |
| **Mathlete** | Graph paper | +crit | crits chain | every 10th hit is a guaranteed crit |
| **Chef** | Napkin | +fire damage | burning Scribbles explode | your fire ignores resistance |
| **Office Worker** | Sticky notes | +trap damage | traps last 2× | staplers fire twice |
| **Wizard** | world bosses (rare) | +skill charge | skills cost nothing every 3rd time | a free extra skill slot on every weapon |
| **Pirate** | Bonus Doodle events | +shavings | +loot luck | golden Scribbles show up 2× as often |

- Cosmetic-only versions of the same pieces fit the store plan (skins) without being
  pay-to-win: the store sells looks, while stats only come from playing.

---

## 3d. Builds and farming

The goal is for a player to say "I'm farming the napkin for Chef pieces to finish my fire build".

### What makes builds possible
1. **Choices:** weapons (families, elements, skills, stickers), equipment (stats, sets), friends.
2. **Saved builds:** 3 **Build Pages** in the Sketchbook. Each saves a ring, equipment and
   friends, and you swap between them with one tap (e.g. one for bosses, one for farming).
3. **A stats page:** the Doodle's total damage per element, crit, armour, regen and so on, so
   people can see their build grow.

### What makes farming possible
1. **Bookmarks:** you can **replay any world you've reached**, not only push the newest Line.
   Bookmark a Line and the Doodle farms it on loop, for idle play and for offline time.
2. **Targeted drops:** each world's Scribbles, elites and bosses drop **that world's** set
   pieces, sticker kinds and ink colours. The Field Guide shows what each one drops.
3. **Salvage:** spare gear and stickers break down into **shavings and ink colours**, which
   you use to reroll stats, infuse elements and craft specific pieces (with a pity timer).

### Example builds (to check the design supports them)
| Build | Core |
|---|---|
| **Pyromaniac** | Crayon weapons, Fire stickers, Chef set, a fire dragon friend. Everything burns, burning Scribbles explode. |
| **Deep Freeze** | Frost Wand and Ice Pack, Shatter combo, Mathlete crits. Freeze, then shatter with crits. |
| **Glass Cannon** | Glitter weapons, Lucky Star stickers, crit gear. Huge numbers, low HP. |
| **Tank** | Eraser Shield, Knight set with thorns, a regen trinket. Scribbles die by hitting you. |
| **Trapper** | Stapler Turrets, Mouse Traps, the Office Worker set. The page is a minefield. |
| **Army** | Summons, Rally stickers, 2–3 friends. You barely fight; your doodles do. |

---

## 4. Combat depth beyond weapons

1. **Ring positions matter (light touch).** Slots 1–2 face the way the Doodle is facing and get
   +10% damage. Pairs of slots next to each other share combos ("Frost next to Fire: Melt +20%").
2. **One active ability** with a big button and a cooldown, picked in the Sketchbook. Idle
   players can turn on auto-cast in Settings. Choices:
   - **Scribble Shield:** blocks everything for 2 s.
   - **Ink Bomb:** a blot that hits every Scribble in a circle.
   - **Rewind:** heals what you lost in the last 3 s.
3. **Critical hits** (Glitter and traits), with a big "!!" number.
4. **Elite Scribbles:** a normal Scribble with a modifier and a coloured outline:
   - *Burning:* leaves fire behind.
   - *Armoured:* needs Smudge/Graphite.
   - *Hasty:* fast.
   - *Splitting:* splits like Long Division.
   - *Shielded:* blocks shots like the shield-bearer.
   Elites drop more shavings and sometimes a trait reroll token.
5. **World resistances:** napkin Scribbles are damp, so they take half from fire and double
   from spark. Sticky Scribbles resist knockback. Each world nudges you to change your ring.

---

## 5. Doodle Friends 2.0

What's there: 5 friends, 1 slot, levels 1–5, unlocked by milestones.

1. **More slots:** 2 slots (the 2nd from the Sketchbook), 3 later.
2. **More friends (~20):** each world brings its own:
   - Graph paper: a robot calculator, a protractor crab.
   - Napkin: a coffee-bean pup, a ketchup slime.
   - Sticky notes: an origami fox, a stapler gator.
3. **Elements on friends:** a fire dragon doodle applies Burn, and a fire friend boosts fire
   weapons.
4. **Evolution:** at level 5 a friend can evolve, redrawn bigger with a new ability. The cat
   becomes a Lion Doodle whose pounce hits everything in a circle.
5. **Friend sketches (collecting):** beating world bosses and elites drops friend sketch pages.
   Finding enough of them draws the friend in. That gives every fight a small chance of a nice
   surprise.
6. **Friend + weapon pairs:** bonuses for specific pairs (cat + Paperclip Flail = "Yarn Ball":
   the cat chases the flail). Hidden pairs to discover are fun content for the Field Guide.

---

## 6. Waves (Lines)

**Today:** Line N has 7 + N Scribbles that trickle in one at a time from random edges. Line 15
is 21 Scribbles in one long, steady stream. Nothing changes from one Line to the next except
the numbers.

**Proposal:** each Line is built from a **pattern** plus an optional **page event**:

| Pattern | What happens |
|---|---|
| Trickle | Today's version (keep, but rarer) |
| Rush | A big group of weak, fast Scribbles all at once (hordes feel great to mow down) |
| Surround | They appear in a full circle at the same moment and close in |
| March | A wall of Scribbles from one side, in formation (fits graph paper) |
| Ambush | Quiet for a moment, then elites pop out of the margins |
| Siege | Ranged Scribbles at the edges, melee in front protecting them |
| Elite pack | Fewer Scribbles, all elites, with a leader |

**Page events** (every few Lines):
- **Ink Rain:** blots fall; standing in one hurts.
- **Windy Page:** shots drift.
- **Coffee Spill:** the ground is slow.
- **Bonus Doodles:** golden Scribbles that run away and drop lots of shavings.
- **Pop Quiz:** clear the Line in 30 s for a chest.

**Numbers:** more Scribbles that each die faster, so big Lines feel like hordes. Line 15 could
be 40–60 Scribbles in 3–4 bursts rather than 21 in a stream. Weapons with area damage get
their moment, and the screen looks busy and fun.

**Mini-bosses at Line 5 of each world** (not just the Smudge): a named elite with one trick,
like the "Ruler Captain" leading a March.

---

## 7. Crafting and gear (fits with the above)

- **Merging** stays: 3 of one rarity → 1 of the next, now up to Mythic.
- **Ink colours:** a crafting material from elites and bosses. Use it to **infuse** an element
  into a weapon that has none (a fire Ruler Blade), or to **reroll** one trait.
- **Hats, capes and shoes** (planned) become simple stat gear with set bonuses, e.g. a
  "Wizard hat" gives +Glitter effects. Lower priority than weapons.

---

## 8. How to build it (phases)

| Phase | What | Rough size |
|---|---|---|
| A | Rework the weapon engine into families plus data; 6 rarities and traits; status effects (burn, chill, shock, poison) with their drawings; carry old saves over (current weapons map to new ones) | big |
| B | First 20 weapons: 2 per family, the elements, 3 combos | big |
| C | Waves: patterns, elites, 2–3 page events, more and weaker Scribbles | medium |
| D | Friends 2.0: 2nd slot, 6 new friends, sketch pages, evolution for the first 5 | medium |
| D2 | Skills and stickers: charge ring, 1 skill per family, 8 general stickers | medium |
| D3 | Equipment: 6 slots drawn on the Doodle, stats, 2 sets; Build Pages; stats page | big |
| D4 | Farming: bookmarks/replay worlds, per-world drops, salvage and crafting | medium |
| E | The rest of the 50 weapons, synergies, active ability, Mythic, world resistances | big |
| F | Balance pass with the sim, which needs to learn the new weapons | ongoing |

Each phase ships to the browser build like now, so you can play it as it grows.

---

## 9. Questions for Ricardo

1. **Families vs. one-offs:** OK with "10 families × ~5 weapons, mostly data"? The alternative
   is 50 fully unique weapons, which is much slower.
2. **The ring:** keep the 6-slot orbiting ring as the core, with new families fitting into it?
3. **Active ability:** do you want one tap ability, or should the game stay purely watch-and-build?
4. **Waves:** bursts and hordes of many weak Scribbles, or fewer and tougher ones?
5. **Line 15, page 1:** did it feel like *too many* Scribbles or *too few* / too samey?
6. **Order:** start with Phase A+B (weapons), or do waves (C) first because they're cheaper and
   change the feel right away?
7. **Skills:** fixed skills on each weapon, or **stickers** you move between weapons (my pick)?
8. **Equipment:** are 6 slots (hat, face, body, off-hand, shoes, trinket) right, or keep it to
   3 (helmet, armour, shield)?
9. **Farming:** OK to let players **replay earlier worlds** (bookmarks)? It changes the
   "always push forward" loop, but it's what makes farming specific builds work.
