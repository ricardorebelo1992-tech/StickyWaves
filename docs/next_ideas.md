# The Last Doodle: next ideas (Ricardo's list, December 2026)

My recommendation for each topic, then the questions only Ricardo can answer. Nothing here is
built yet. Phase B (24 weapons in 8 families) is done and live in the browser build.

## 1. More circles (ring perks plus zoom out)

**Idea:** the first circle holds 3 weapons. Perks add a second circle (5 slots), then a third
(8 slots). The camera zooms out a little each time a circle is added, so the page has room.

**Recommendation**
- **Circle 1:** 3 slots at the start, growing to 4 with a Sketchbook rank. Today's 6 slots
  move to the later circles, so the early game starts simpler and grows.
- **Unlocks:** circle 2 opens at the first New Page (prestige), circle 3 later. Each is a big
  "page moment" with its own little animation, where the pencil draws the new dashed orbit.
- **Speed:** outer circles spin slower and further out. That suits long-range weapons (bows,
  beams) on the outside, and blades and auras on the inside. Which circle a weapon sits on
  becomes a build choice.
- **Zoom:** the battlefield camera eases from 1.0 to about 0.85 to 0.72. Scribbles, text and
  hit boxes keep their world sizes, so nothing needs rebalancing except the spawn ring.
- **Cost:** 6 slots of DPS becomes 3 at first. Early waves will be retuned to match. This
  also helps topic 6 (gear coming too fast).

## 2. Skins

**Recommendation:** skins change the look only, never the stats.
- **Doodle skins:** pen colour, head shape, hats, scarves, capes. These are separate from the
  equipment in `combat_rethink.md`, which changes stats and also shows on the Doodle. If both
  touch the same spot, the skin wins visually: a "wear the look, keep the stats" toggle.
- **Ring skins:** dashes, stars, ruler marks, a chain of paper clips.
- **Paper skins:** chalkboard, blueprint, parchment.
- **Weapon trails and glow colours.**
- **Where they come from:** some are earned (boss first-kills, Scribble Guide completions,
  milestones like "reach Line 50"), and some are in the Stationery Shop. The earned ones keep
  free players proud. The shop ones are the main honest income.

## 3. New pets (Friends 2.0)

Today we have one Sticky Bird. Ideas, each with one clear job:
- **Paper Clip Snake:** wraps a Scribble and holds it in place (crowd control).
- **Pencil Shavings Hedgehog:** rolls into Scribbles and picks up shavings (economy pet).
- **Origami Crane:** carries the Doodle a short hop away when it is hit hard (one dodge per wave).
- **Ink Squid:** squirts ink blots and applies poison.
- **Highlighter Firefly:** lights up the weakest Scribble so it takes +20% damage (a debuffer).
- **Rubber Duck:** blocks one enemy shot every few seconds (a tank).

**Rules:** one active pet at the start, and a second pet slot later (a perk or an achievement).
Pets level up by feeding them shavings, have no rarities, and can all be earned through play.

## 4. What to gate behind rewards or money

My line: **never sell power.** It kills the "a Legendary should feel good" goal from topic 6,
and players hate it.

| Free, earned in play | Rewarded ad (optional, daily cap) | Paid |
|---|---|---|
| All weapons, rarities and pets | ×2 shavings while away | Cosmetic skins (Doodle, ring, paper, trails) |
| Circles, perks, Sketchbook | One boss-loot reroll | "Supporter" pack: no-ad bonuses forever plus a badge |
| Earned skins (bosses, the Guide) | One free Doodle Pack | Maybe later: a cosmetic season pass |
| | One "Touch-Up" revive per page | |

Ad rewards are small conveniences, never anything you can't get by playing.

## 5. HP bar animation

**Recommendation:** a "scribble out" HP bar.
- **When the Doodle is hit:** the lost part of the bar is first crossed out by a quick pencil
  scribble (about 0.15 s, with a scratch sound), then it is rubbed away by a small eraser
  over about 0.4 s. A pale "ghost" stays where the HP was and catches up to the real value.
  This is the familiar "delayed damage" bar, drawn in our style.
- **Big hits** (more than 15% HP) shake the bar and flick a couple of graphite crumbs off it.
- **Healing:** the pen draws the bar back in.
- **Low HP** (under 25%): the bar outline wobbles and turns red pencil.

## 6. Economy: too much money, too much Legendary too early

**What the numbers show today**
- The first boss (Line 10, about 3 minutes in) drops 2–3 weapons, each with a 6% chance of
  being Legendary.
- The Masterpiece Pack has an 8% chance of a Legendary.
- Merging 3 Epics makes a Legendary.
- So most players hold a Legendary within the first 10–15 minutes.

**Recommendation:** rarity gates by progress, plus slower shavings.
- **Rarity unlocks by Line:**
  - Epic from Line 15.
  - Legendary from Line 30 (the 3rd world boss). Before that, merges cap at Epic.
  - Mythic only after the first New Page.
  - The shop shows the locked rarities as "?" so the player knows they're coming.
- **Boss loot:** more weapons per boss but lower rarities. The first time you beat each world
  boss, it drops a guaranteed showcase drop of that world's top rarity.
- **Shavings:** about −35% early, with the Doodle Pack cheaper so it still feels generous.
  Upgrade costs rise more steeply at Epic and above.
- **A real reveal moment:**
  - The pack wobbles, then the paper tears open with a glow in the rarity colour.
  - A Legendary gets a full-screen moment: the page darkens, golden ink splashes, and the name
    is written out by the pen.
  - A Mythic gets the rainbow version plus a sound sting.
- **Targets to check with the sim:** first Epic around 8–12 minutes, first Legendary around
  45–60 minutes, first Mythic after the first New Page (2–3 hours).

## 7. Crits that feel good

The "!!" goes. Instead:
- **The number:** bigger, in the weapon's ink colour with a gold outline, and drawn with a
  quick pen stroke underneath. It pops (scale 1.6 → 1.0 with a little overshoot) and tilts.
- **The hit:** a starburst "pow" behind the number (comic-book style, in pencil), a 2-frame
  hit-stop (a tiny freeze) and a short sharp sound.
- **Big crits** (over 3× the normal hit, or a crit that kills) get a tiny screen shake and the
  Scribble is "torn" in half as it dies.
- **Spam limit:** at most 3 crit bursts on screen at once.

## 8. Waves: more mobs, and many more kinds

**More mobs:** go from a trickle to swarms.
- About 2–3× as many Scribbles on screen, each one weaker, so the total HP of a wave stays
  close to today's.
- Wave patterns from the rethink doc: a swarm from one side, a ring closing in, a single
  elite with escorts, and runner lines.
- **Performance:** we would pool the Scribbles and cap the on-screen count (around 60) on
  phones.

**New mob kinds:** each changes how you fight.
- **Flying Papers:** fly over traps and ground puddles, flutter in a wavy path, and only
  ranged weapons, beams and auras can reach them while they're airborne. They land when hit.
- **Scribble on a Car:** a fast straight charge across the page that rams the Doodle. Hitting
  the car stops it; the Scribble climbs out and walks on.
- **Horse Scribble:** a fast runner that zig-zags.
- **Scribble Rider** (a Scribble on a horse): two stages. Kill the horse and the rider falls
  off and fights on foot.
- **Blob Scribble** (slime-like): a big round scribble. Killing it splits it into 2 medium
  blobs, each of which splits into 2 small ones (1 → 2 → 4). Great for staff and aura builds.
- **Also:** Paper Ball Rollers (roll, then unfold into a Scribble), a Pencil Tank (slow,
  armoured, shoots graphite), and a Bat Doodle swarm (tiny fliers in groups of 6).
- Each world gets 2–3 of these, so every world plays differently.

## Suggested order

1. **Economy and rarity gates, with the reveal moments (6)**: it makes everything else feel
   earned.
2. **Waves and new mobs (8)**: this was already next on our list after weapons.
3. **Crits and the HP bar (5, 7)**: a quick "juice" pass.
4. **Circles and zoom (1)**: a progression system that ties into New Page.
5. **Pets (3)**, then **skins (2)** together with the shop and monetization (4).

## Questions for Ricardo

1. **Circles:** start with 3 slots (simpler, slower start) or keep 6 in the first circle and
   add the circles on top?
2. **Rarity gates:** is "Legendary from Line 30, Mythic after the first New Page" the right
   feel, or should they be even rarer?
3. **Monetization:** are you OK with "cosmetics plus optional rewarded ads, never power"?
4. **Flying Papers:** should only some weapons be able to hit them (more build choices), or
   all weapons?
5. **Which order** do you want to build these in, or is the order above fine?
