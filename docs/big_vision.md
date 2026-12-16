# The Last Doodle: the big vision (investigation, Dec 16)

Status: **investigation and proposal. Nothing here is built.** This answers each item in
[`big_vision_todo.md`](big_vision_todo.md). For every idea it says whether it fits, how we would
build it in *this* codebase, how big the job is, and what Ricardo needs to decide.

Effort sizes: **S** = a day or two, **M** = about a week, **L** = several weeks.
Facts from the web were checked on Dec 16, 2026, and have links. Anything I could not confirm is
marked **(uncertain)**.

Contents
1. Books and Pages (structure, naming, map, save migration)
2. Worlds: 13 Books and an endless page
3. Theme packs: making a new Book cheap
4. The digital Book, in depth
5. New weapon families
6. Gems (and how they sit with Stickers)
7. Keeping it fresh: the anti-monotony toolbox
8. Accounts, cloud save and the online Hall of Fame
9. Money with no forced ads
10. Top 10 ideas
11. Suggested roadmap
12. Questions for Ricardo
13. Sources

---

## 1. Books and Pages

### Does it fit?
**Yes, very well.** The game already works in blocks of 10: a world changes every 10 Lines and a
boss ends each block. So the mapping is almost one to one:

| Today | New name | Example |
|---|---|---|
| Line (a wave) | **Page** | "Page 3" |
| World (10 Lines, paper style, boss) | **Book** | "Book 1: The Notebook" |
| Boss Line (every 10th) | **The last page** of a Book (shown with the boss's face) | "Book 1, Page 10: Eraser Spawn" |
| Line 1–∞ (absolute count) | **Total pages**, for records and rankings | "Best: Book 4, Page 7 (page 37)" |

"You're on Book 2, Page 4" is short, easy to understand in any language, and feels like Mario's
"World 2-4". It also fits the story: the Doodle moves from one of the kid's books to the next.

**Conflict: "New Page" is the prestige name today.** If a wave is now a Page, the reset can't also
be called "New Page". The current game also uses "Page" for the run count (`Sketchbook.pages`,
the page-flip shows "Page 3", the title screen says "Now on Page P · Line L").

### New name for the prestige reset
| Option | How it reads | Notes |
|---|---|---|
| **New Edition** (my pick) | "Start a New Edition: +27 Ink". "2nd Edition", "3rd Edition" | Books have editions, so it fits Books. The edition number becomes a badge of honour ("I'm on my 12th Edition"). Easy to translate. |
| New Draft | "Draft 3" | Also good. Feels more like a sketch, but "draft" is a harder word for non-native players. |
| Rewrite | "Rewrite the story" | Nice story feel, but sounds like losing work. |
| Reprint | "Reprint #4" | Fine, but less exciting. |

Ink and the Sketchbook (the permanent upgrade tree) stay as they are. Only the button and the
counter change: "Flip to a New Page" → "Start a New Edition".

### What it looks like in the game
- **HUD (top of the fight):** "Book 2 · Page 4" in place of "Line 14". Under it, 10 small boxes
  for the Book's pages: ticked ones are done, the current one is circled, the last one shows a
  tiny boss face.
- **Big moments:**
  - Clearing a page: "Page 4 ✓" written by the pen.
  - Reaching the boss: "Last page!" and the boss name.
  - Beating it: the book **closes**, slides onto a shelf, and the next Book opens with its title
    page (the story note we already show once per world).
- **Title screen:** "Best: Book 4, Page 7" and "Now on Book 2, Page 4 · 3rd Edition".

### The map screen: "The Bookshelf"
Two levels, both drawn in ink like everything else.

1. **Shelf view.** A wooden shelf drawn in pencil, one spine per Book in its own colour and
   pattern (lined blue, green grid, coffee-stained, yellow...).
   - Books you have finished get a gold star or a bookmark ribbon.
   - The current Book sticks out a bit.
   - Locked Books are plain grey spines with "?".
   - Later shelves can hold event Books and the endless "Last Page".
2. **Book view (tap a spine).** The Book opens to a "table of contents": 10 page thumbnails in two
   rows of five, drawn on that Book's paper.
   - Each thumbnail shows its state: done (tick), current (a bookmark), upcoming (blank) or boss
     (the boss's doodle face).
   - Special pages (Section 7) get small icons: a treasure chest, a skull, a question mark.
   - Below that are the Book's facts: its boss, the Scribbles met there (links to the Field
     Guide), its weapon family, and the stars earned (see 7.6).
   - **Replay (later):** tapping a finished page could start "farming" it. This is the "bookmarks"
     idea from `combat_rethink.md`, section 3d. It's a separate decision (question 3).

**Where it opens.** The tab bar is full (6 tabs). Two options:
- Tap the "Book 2 · Page 4" label on the HUD, and the same from the title screen.
- Or a shelf icon next to the settings gear.

**Files touched:**
- New `scripts/ui/bookshelf_screen.gd`, a `NotebookScreen` so it gets the dog-eared ✕ closer.
- `scripts/ui/hud.gd` (label and page boxes).
- `scripts/ui/title_screen.gd`.
- `scripts/ui/game_ui.gd` (opening it).
- `GameState` helpers `book_of(line)`, `page_of(line)`, `page_label(line)`.

### Code plan: rename on screen, not in the code
- **Keep the code names** (`GameState.line`, `best_line`, `world_index()`, `"worlds"` in
  `balance.json`). Change only the text the player sees. This avoids a risky rename across about
  45 places in `battlefield.gd`, `game_state.gd`, the tests and the sim.
- **One helper turns a line number into text:** `GameState.page_label(line)` gives
  "Book 2 · Page 4". It looks up the Book with `world_index()`, so Books could have different
  lengths later.
- **Text to update** (around 30 strings):
  - `hud.gd`, `title_screen.gd`, `hall_of_fame_screen.gd`, `sketchbook_screen.gd`,
    `field_guide_screen.gd` ("first seen on Line N"), `page_flip.gd`.
  - Hint and story texts and achievement names in `balance.json`.
  - The announcements in `battlefield.gd`.
- **"Lines" in the Doodle's notebook paper** (the ruled lines) are unaffected. In fact the
  rename removes the confusing double meaning of "Line".

### Migrating old saves
Small, because the numbers do not change; only the words do.
1. Raise `SaveGame.VERSION` from 1 to 2.
2. `Sketchbook.from_dict`: read `"editions"`, and fall back to the old `"pages"` key. Keep writing
   both for one release, in case a player downgrades.
3. Line numbers stay as they are. A save on Line 37 simply shows "Book 4, Page 7".
4. **Players past the last built Book** (for example Line 45 today, while Book 5 isn't built):
   the last Book keeps going, as the Sticky Notes do now. When Book 5 ships, those players are
   already inside it. Their first visit plays its title page.
5. Hint and story ids (`hints_seen`) stay the same, so nobody sees a story note twice.
6. Show a one-time note: "Your notebook is now a Book! Lines are Pages, and New Page is now New
   Edition."
7. Add a migration test in `tests/progression_test.gd`: an old v1 save must load with its numbers
   unchanged.

**Effort:** M (renaming and the HUD: S; the Bookshelf screen: M).
**Risks:** stray "Line" texts we miss (a grep fixes it); the balance sim's output still says
"Line", which is fine because it's a developer tool.

**Questions:** the prestige name; always exactly 10 pages per Book?; is replaying finished pages
allowed?

---

## 2. Worlds: 13 Books plus an endless page

### Does it fit?
- **More paper styles:** clearly yes. They are cheap and on-brand.
- **Whole themed worlds** (digital, arcade, space): yes, **if** one rule holds:
  > **The Doodle and his weapons always stay hand-drawn ink. The *world* changes around him.**

  A scanned pencil doodle walking around a computer desktop is funny and charming, because of the
  contrast. If the Doodle himself turned into pixels or vectors, we would lose the identity.
  The story can explain it: *the kid scans the page into the computer, and the Doodle wakes up
  inside the screen.*

  Ricardo said "the assets kind of transform". So the **tools and the world** transform: the pen
  becomes a cursor, the eraser becomes a selection box with Delete. The Doodle is still pencil.
  Weapons from a digital Book can have a digital look (a pixel blaster), but are still drawn with
  our wobbly line.
- **Original art only:**
  - No recreations of other games, brands or operating systems: no copies of a famous OS
    wallpaper, logos, start buttons or trademarked UI designs, and no famous arcade characters.
  - Generic ideas are fine: "a window with a ✕", "an arrow cursor", "a loading spinner",
    "pixel squares", "a constellation". The specific *look* must be ours.
  - Not legal advice: for anything close to a real product, check first.

### The Books
Books 1–4 exist (built). Weapon families are spread out so each Book brings something new
(details in Section 5). "Tier" means how strong that Book's weapons are (see 5.3).

| # | Book | Paper / background | How the art and tools change | Scribbles (2–3 new per Book) | New weapons | Boss idea |
|---|---|---|---|---|---|---|
| 1 | **The Notebook** (built) | Lined paper, red margin, holes | The base look: pen draws, eraser erases | Basic, Zigzag, Heavy Scrawl, Duelist, Shield-bearer, Bow Scribble, Flying Paper, Horse, Blob | Blades, bows (tier 1) | **Eraser Spawn** (built) |
| 2 | **Graph Paper** (built) | Fine square grid | Same | Ruler Scribble (grid walk), Long Division (splits) | Staves, pens | **The Compass** (built: red circle to dodge) |
| 3 | **The Napkin** (built) | Embossed diamonds, coffee ring | Same | Soggy (regen), Crumbs (groups of 3) | Throwables, traps | **The Big Spill** (built: shakes out Crumbs) |
| 4 | **Sticky Notes** (built) | Yellow pad, glue strip | Same | Note-Shell (armour), Folded Note (blinks) | Beams, auras | **Old Sticky** (built) |
| 5 | **The Chalkboard** | Dark green board, chalk dust smudges, a wooden ledge with chalk at the bottom | All ink turns to **chalk**: rough, dotted strokes, light-on-dark. The pen becomes a chalk stick; the eraser becomes a felt **board duster** that leaves a smear | **Times Table** (×: hits twice), **Pop Quiz** (a "?" that swaps places with another Scribble), **Chalk Dust** cloud (hides Scribbles inside it) | **Bombs** (tier 5) | **The Final Exam**: a giant test sheet. It writes 3 questions on the board (3 weak spots); wrong spots shield it |
| 6 | **The Blueprint** | Deep blue with white grid and dimension lines (arrows with "120 mm") | White ink on blue; things are drawn with **ruler-straight** lines; the Doodle gets construction-line "ghosts" when he moves | **Gearling** (rolls, bounces off walls), **Drafting Triangle** (shield on two sides), **Measuring Tape Worm** (long body, pulls back) | **Guns** (tier 6) | **The Machine**: assembles itself part by part (legs, arms, cannon). Breaking a part before it's built slows it |
| 7 | **The Treasure Map** | Old parchment, burnt edges, dotted trail, a compass rose, an "X" | Brown ink, sepia; the page turn becomes **map unrolling**; ink drops look like wax seals | **Skeleton Doodle** (rebuilds once), **Sea Serpent** (dives under the paper and pops up), **Parrot** (flier that steals shavings until hit) | **Missiles and launchers** (tier 7) | **The Ink Kraken**: tentacles come up from the edges of the map and slam lanes; hit the tentacles to bring out the head |
| 8 | **The Comic Page** | Panels with thick borders, halftone dots, speech bubbles | Bold black outlines, flat colour fills, "POW!" and "FWOOSH!" words on hits; page turn = **panel wipe** | **Henchman** (comes in pairs, one buffs the other), **Speech Bubble** (says "!" and stuns), **Sidekick** (copies the nearest elite's power) | **Flamethrowers** (tier 8) | **The Villain**: monologues in speech bubbles (a warning of the next move), moves between panels; damage only lands in the panel he's in |
| 9 | **The Retro Desktop** (digital) | Our own wallpaper on a pretend desktop (see Section 4) | Cursor in place of the pen; selection box + Delete in place of the eraser; pixel-snapped strokes for the *world* (the Doodle stays pencil) | **Pop-up Window**, **Bug**, **Loading Spinner**, **Error Dialog**, **Spam Envelope** | **Click** family + **lasers 2.0** (tier 9) | **The Frozen Window** (Section 4) |
| 10 | **The Phone Screen** | A big phone screen: notification banners, app grid in soft colours, battery icon in a corner | Rounded shapes, **swipe** trails; the page turn = a swipe; the Doodle's HP bar looks like a battery | **Notification** (drops from the top, explodes into 3 small badges), **Typing Bubble** ("..." charges a shot), **Low Battery** (slows the Doodle's weapons nearby) | **Lightning / thunder** (tier 10) | **The Group Chat**: a stack of chat bubbles that keeps "replying" (spawning). Mute it by breaking the bubbles in order |
| 11 | **The Arcade** | A black screen with a chunky pixel grid and scanlines; a "score" in the corner | The world is pixel art (squares), **coin** pickups in place of shavings; the page turn is a "Ready?" countdown | **Block Invader** (our own design: moves in formation, steps down), **Pixel Slime** (splits into smaller squares; we avoid anything that looks like a famous arcade character), **Bouncer** (bounces off the screen edges) | Pixel versions of every family; **Mythic gems** start dropping | **The High Score**: a giant number that fights you, its digits are separate parts; each digit you break lowers its "score" |
| 12 | **Neon City** | A dark night page with glowing tube lines (a skyline, signs) | All ink **glows** (we already have `Ink.glow`); a soft flicker in place of the "boil"; colours from a neon palette | **Flicker** (invisible every other second), **Sign Snake** (a long glowing word that winds through the page), **Moth** (drawn to your beams, eats their damage) | Lasers, lightning, flame "neon" versions (tier 12) | **The Broken Sign**: a huge sign whose letters drop off and fight as mini-bosses |
| 13 | **The Star Chart** | Deep navy paper, dotted constellations, orbit circles, little planet sketches | Lines drawn as **dot-to-dot**; a slight "drift" (low gravity: shots curve a little) | **Constellation** (stars joined by lines; break the lines to split it), **Comet** (crosses fast, leaves burning trail), **Satellite** (orbits the Doodle, shoots inward) | **Space weapons**: orbital laser, black-hole bomb, comet launcher (tier 13) | **The Black Hole**: pulls everything in (also your shots); you must fight while walking *away* from it |
| ∞ | **The Last Page** (endless) | A blank white page that slowly fills with doodles from every Book | Everything mixed: Scribbles from any Book, random page modifiers stacked | All | All | A random past boss every 10 pages, with stacking modifiers |

More ideas for later or for events (not in the main line):
- **The Watercolour Pad** (paint blobs; from the GDD).
- **The Newspaper** (columns of tiny text, a crossword boss).
- **The Recipe Card** (kitchen Scribbles).
- **The Receipt** (a long thin strip).
- **The Calendar** (each page is a day; good for the daily challenge).
- **The Lunchbox Napkin note** (a holiday or love-note event).

### Weapon tier vs Book
Ricardo wants "bigger weapons as the game goes on". If new families were just stronger, the
pencil sword would become trash. Recommendation:
- Each weapon gets a **`tier`** in `balance.json` (the Book it belongs to). Its base damage is
  multiplied by the tier, for example about ×1.9 per Book. That is about the same as the Scribble
  HP growth over 10 pages (1.085^10 ≈ 2.3), minus what Sketchbook upgrades give.
- **Re-ink an old favourite:** for Ink or shavings, raise a weapon's tier to your current Book, so
  a beloved Pencil Sword can keep up. Many looter games have a step like this.
- Families from later Books are mainly **new ways to fight**, not just bigger numbers.

---

## 3. Theme packs: making a new Book cheap

Today a world is just `{"paper": "graph", "boss": "compass"}` in `balance.json`, and all the
drawing is a `match` in `scripts/world/paper.gd`. Colours are static vars in
`scripts/world/ink.gd`, switched only by Night mode. To make 10 more Books cheap, a Book should
be mostly **data plus one small drawing file**.

### The data (in `balance.json`)
```json
"themes": {
  "chalkboard": {
    "paper": {"drawer": "board", "base": "#2f4a3a", "rule": null, "decor": ["chalk_ledge", "dust_smudges"]},
    "ink":   {"player": "#f4f1e6", "pencil": "#e8e4d8aa", "hit": "#ff8a7a", "glow_mult": 0.6},
    "stroke":{"style": "chalk", "wobble": 1.3, "boil_fps": 6, "pixel_snap": 0},
    "tools": {"redraw": "chalk", "erase": "duster", "page_turn": "flip"},
    "skins": {"basic": "chalk_basic", "fast": "chalk_zigzag"},
    "audio": {"music": "calm_chalk", "hit": "chalk_tap", "erase": "duster_rub"},
    "night": "self"
  }
}
```
- `worlds[]` (shown to players as Books) gets a `"theme"` key in place of `"paper"`.
- **Bookshop paper skins come for free:** the same themes can be bought as cosmetic paper for any
  Book (Section 9), with gameplay unchanged.

### The code
| Part | Today | Change | File(s) |
|---|---|---|---|
| Paper | One `match` in `Paper._draw()` | A small **drawer** per paper kind: `scripts/world/papers/lined.gd`, `graph.gd`, `board.gd`... each with `draw(ci, rect, theme)`. Plus shared **decorations** (coffee ring, holes, a ledge, a compass rose) that any theme can list | `paper.gd` → `papers/*.gd` |
| Ink palette | Static vars swapped by `Ink.set_night()` | `Ink.apply_theme(theme)` sets the same vars from data. Night mode becomes "a night variant per theme", or is ignored for dark themes | `ink.gd`, `settings` |
| Stroke style | `Ink.stroke` + `wobble_path` | Options on the stroke: `chalk` (dotted dabs with gaps), `pixel_snap` (round points to a grid), `neon` (always glow), `ruler` (less wobble). One place, so every drawing picks it up. **But: the Doodle always uses the default pencil style.** | `ink.gd`, `stick_figure.gd` (a flag "always pencil") |
| Tools | `redraw_pen.gd`, `eraser_tool.gd`, `page_flip.gd` | A tool id from the theme picks the drawing and the motion. Cursor, chalk and duster reuse the same timing as pen and eraser | `world/redraw_*.gd`, `world/erase_*.gd` |
| Scribble skins | `body` / `head` keys in each enemy, drawn in `enemy._draw_body` and `stick_figure.gd` | A theme's `skins` maps an existing enemy to a different look, **with the same behaviour**. A Book needs only 2–3 truly new behaviours; the rest of its crowd is old Scribbles in new clothes | `scripts/figures/enemy.gd`, `stick_figure.gd` |
| Sounds | `Audio` plays by name; sounds made by `tools/make_audio.py` | Look up a theme-specific variant first (`hit@chalkboard`), then the default. New variants come from `make_audio.py`, still original and license-free | `audio.gd`, `make_audio.py` |
| Music | 2 loops (calm, boss) | One calm loop per Book family (paper / digital / space) to start | `audio.gd` |

### Cost of a new Book after this refactor
- About 60–120 lines for the paper drawer.
- The palette and skins as data.
- 2–3 new Scribble behaviours.
- 1 boss.
- 3–6 weapons (mostly data plus a drawing in `weapon_art.gd`).
- A story note.

**Roughly S–M per Book**, compared with M–L if done one-off.

**Effort of the refactor itself:** M. **Risks:**
- Performance on phones if a paper draws many lines every frame. The fix is to draw the paper
  once into a cached texture, which Godot can do with a `SubViewport`, or to redraw only on
  change, as now.
- Readability: dark Books need enough contrast for the Scribbles and the numbers.

---

## 4. The digital Book in depth: "The Retro Desktop"

### Story
> *Book 9. The kid scanned your page. Everything goes white... and you wake up inside the
> computer. The Scribbles came too, and they found new shapes.*

### Background: our own wallpaper
**Not** a copy of any real OS wallpaper (no green hill under a blue sky with white clouds,
which is too close to the famous one).

Ideas for our own:
- **"Doodle Valley Sunset":** a low-poly purple and orange sunset over a lake, drawn with
  pixel-stepped lines.
- **Or a tiled pattern wallpaper:** little Doodle heads and pencils in a repeating pattern.
- **Or "the kid's scanned page":** a slightly blue-tinted, crooked scan of the Notebook paper as
  the wallpaper. Story-wise this is the cutest.

On top of it, drawn in our style:
- A **taskbar** along the bottom, which our sticky-note tab bar becomes: in this Book it is
  skinned as taskbar buttons.
- **Desktop icons** we invent: "Doodle.exe", "Homework (final) (FINAL 2)", a "Trash" bin.
- A clock in the corner that shows the real time.
- Window title bars use our own colours (for example a mint and lilac theme). No look-alikes of
  a real OS theme.

### How the tools transform
| Paper Books | Desktop Book |
|---|---|
| The pen draws the Doodle back in | **The arrow cursor** clicks and a "paste" draws the Doodle in (a quick top-to-bottom reveal, like a slow image loading) |
| The eraser rubs him out | A **selection box** is dragged around the Doodle, then a "Delete" key press; he breaks into pixels that fall into the Trash icon |
| Page turn | The window **minimises** and a new one opens; or a progress bar "Loading Page 5..." |
| Ink splats | **Pixel bursts** (little squares) and short "glitch" stripes |
| Damage numbers in Patrick Hand | The same font (the Doodle's handwriting), but enemy numbers could use a free pixel font under the SIL Open Font License (check the license before adding one) |
| Shavings | **Bits** (tiny 0 and 1 shapes) in the Desktop Book, shown as shavings in the wallet |

### Scribbles of the Desktop
| Scribble | Behaviour (reuses existing systems) | Counter-play |
|---|---|---|
| **Pop-up Window** | A floating window that blocks shots from the front (like the Shield-bearer). Every few seconds it spawns a smaller pop-up | Hit its **✕ corner** (a weak spot on top-right): double damage. Beams and auras go around it |
| **Bug** | Tiny, fast, in groups (like Crumbs). If not killed within 6 s it **duplicates** | Area damage; kill fast |
| **Loading Spinner** | **Can't be hurt while spinning** (3 s), then stops for 2 s | Timing: skills charged and ready do best |
| **Error Dialog** | Ranged: a "!" triangle that fires a beep wave in a line (an aim line first, like the Bow Scribble) | Walk off the line |
| **Spam Envelope** | A flier (like Flying Paper): flies over traps, then opens and drops 3 tiny "junk mail" Scribbles | Ranged weapons |
| **Virus** | Touching another Scribble "infects" it (+50% speed). A green outline shows it | Kill it first; poison fights poison |
| **Folder** | A summoner: opens and lets out 2 "files" every 5 s | Focus it |

### Weapons of the Desktop: the **Click** family plus lasers 2.0
- **Cursor Clicker** (Click family): auto-clicks the nearest Scribble with a click ripple. Very
  fast, small hits. *Skill: **Double-Click**, every hit lands twice for 4 s.*
- **Drag Select** (Click): draws a selection box over the biggest group and hits all of it.
  *Skill: **Select All**, hits every Scribble on screen once.*
- **Copy-Paste Wand** (Click): copies the last projectile any weapon fired and fires it again.
  *Skill: **Ctrl+V ×5**, five copies in a fan.*
- **Undo Arrow** (Click): pushes Scribbles back to where they were 3 s ago (knockback).
  *Skill: **Undo Everything**, every Scribble goes back to the edge of the screen.*
- **Delete Key** (Click): a slow, huge single hit that **executes** below 20% HP.
- **Laser Mouse** (beam): a red beam that follows the cursor.
- **Firewall** (aura, fire): a ring of pixel flames.
- **Zip Bomb** (bomb): a small file that "unzips" into a big blast.
- **Antivirus Shield** (aura): rubs out enemy shots, like the Eraser Shield, in digital form.

### Boss: **The Frozen Window**
A giant program window with the title "Not Responding".
1. **Phase 1:** it stays at the top of the page and opens pop-ups (spawns Pop-up Windows) every
   6 s. Its own **✕ button** is the weak spot and moves from corner to corner.
2. **Phase 2 (50% HP):** it "cascades": three copies of itself slide down in a staircase. Only
   one is real (it flickers less).
3. **Phase 3 (20% HP):** it freezes the screen. The page tints white, the Doodle's weapons slow
   down for 4 s, and a loading spinner shows over the boss. When the spinner stops, the boss
   takes double damage for 5 s.

**Showcase drop:** a guaranteed Epic+ **Cursor Clicker**.

**Effort:** L for the whole Book (after the theme-pack refactor: M). **Risks:**
- The look must be clearly ours.
- Too many pop-ups can make the screen noisy on a phone; cap the pop-ups on screen at about 6.

---

## 5. New weapon families

### Does it fit?
**Yes**, because they come later. Bows and swords stay the "early Book" weapons. The rule from
`combat_rethink.md` was "stationery, not swords and sorcery". We keep the same idea: **every
weapon is something from that Book's world**. A staple gun in the Blueprint, a bottle rocket on
the Treasure Map, a laser mouse on the Desktop. Early names are school supplies; later names get
wilder.

### New code families
Each new family is one attack routine in `scripts/combat/weapon_ring.gd` (`_try_attack`) plus
data. Most parts already exist:

| Family | How it attacks | Built from | Unlocks in | Family skill |
|---|---|---|---|---|
| **gun** | Fast straight shots from a **magazine** (e.g. 8 shots, then a 1.5 s reload, shown as an emptying bar) | `projectile.gd` (bow shots) + a new magazine counter | Book 6 (Blueprint) | **Full Auto:** the magazine empties at 3× speed while the gun sweeps a full circle (bullet storm) |
| **launcher** (missiles) | A slow rocket that **homes** and **explodes** on hit | `throw` homing + `staff` blast | Book 7 (Treasure Map) | **Barrage:** 8 small missiles, each locks onto a *different* Scribble |
| **bomb** | **Lobbed** in an arc, lands, a fuse burns (0.8 s), big blast, leaves a crater that slows | `trap` mine with a delay + an arc flight | Book 5 (Chalkboard) | **The Big One:** one giant bomb, the screen shakes, everything in half the page takes ×4 |
| **flame** | A short **cone** sprayed every frame; stacks Burn; leaves short burning ground | `pen` cone + fire element + `Glue` puddle | Book 8 (Comic) | **Dragon's Breath:** the flame spins all the way round the ring for 2.5 s and leaves a ring of fire |
| **bolt** (lightning) | **Strikes from the sky** onto a random Scribble in range, then **chains** to 3 more | `spark` element chain + an effect from above | Book 10 (Phone) | **Thunderstorm:** a cloud doodle appears over the page and strikes 12 times in 4 s |
| **beam** (exists) → lasers 2.0 | New: a **sweeping** beam and a **charge-up** beam | `battlefield.beam` | Book 9 (Desktop) | Existing **Overcharge**; laser variants can have **Orbital Strike:** a beam from above slowly crosses the page |
| **click** (digital, optional) | Instant hit at a point (no projectile) | `battlefield` damage at a point | Book 9 | **Select All** (see Section 4) |

**Status effects stay the same 6 elements** (fire, frost, spark, ink, graphite, glitter), so the
combos (Melt, Shatter) work with the new weapons for free. Lightning weapons are spark, and
flamethrowers are fire.

**New skills fit the existing `"skills"` block:** one entry per family with `hits`, `name`,
`desc` and numbers.

### Example weapons (25)
Names start as school and office supplies and get wilder in later Books. ★ = has an element.

| # | Weapon | Family | Book | Element | Idea / signature |
|---|---|---|---|---|---|
| 1 | **Chalk Dust Bomb** | bomb | 5 Chalkboard | graphite ★ | Blast leaves a dust cloud: Smudged (take more damage) |
| 2 | **Water Balloon** | bomb | 5 | frost ★ | Splash chills everything wet |
| 3 | **Ink Grenade** | bomb | 5 | ink ★ | Poison puddle where it lands |
| 4 | **Staple Gun** | gun | 6 Blueprint | none | 10-shot magazine; staples pin a Scribble for 0.3 s |
| 5 | **Squirt Pen** | gun | 6 | ink ★ | A water-pistol pen; poison shots |
| 6 | **Nail Gun** | gun | 6 | none | Shots pierce 2 |
| 7 | **Rivet Rifle** | gun | 6 | none | Slow, heavy, long range; the gun's "sniper" |
| 8 | **Bottle Rocket** | launcher | 7 Treasure Map | fire ★ | Wobbly flight, small fire blast |
| 9 | **Pirate Cannon** | launcher | 7 | none | No homing, huge knockback, cannonball rolls on |
| 10 | **Firework Launcher** | launcher | 7 | glitter ★ | Blast splits into 6 sparkles that crit often |
| 11 | **Hot Sauce Sprayer** | flame | 8 Comic | fire ★ | Short cone, stacks Burn fast |
| 12 | **Dragon Kettle** | flame | 8 | fire ★ | A whistling kettle; longer cone, whistles before the skill |
| 13 | **Frost Spray** | flame | 8 | frost ★ | A "cold" flamethrower; freezes |
| 14 | **Cursor Clicker** | click | 9 Desktop | none | Very fast point hits |
| 15 | **Laser Mouse** | beam | 9 | spark ★ | A sweeping beam |
| 16 | **Zip Bomb** | bomb | 9 | none | Small, unzips into a big blast |
| 17 | **Firewall** | aura | 9 | fire ★ | Ring of pixel flames |
| 18 | **Static Balloon** | bolt | 10 Phone | spark ★ | Rub it on your hair: small zaps, chains 2 |
| 19 | **Charging Cable Whip** | bolt | 10 | spark ★ | A whip that chains to everything it touches |
| 20 | **Thundercloud in a Jar** | bolt | 10 | spark ★ | Big strikes from above, slow |
| 21 | **Pixel Blaster** | gun | 11 Arcade | none | Shots bounce off screen edges |
| 22 | **Neon Lance** | beam | 12 Neon | glitter ★ | A thin piercing beam that glows; high crit |
| 23 | **Tesla Pencil** | bolt | 12 | spark ★ | A pencil that crackles; every 5th hit is a storm |
| 24 | **Comet Launcher** | launcher | 13 Star Chart | fire ★ | Comets leave burning trails |
| 25 | **Black Hole Bomb** | bomb | 13 | none | Pulls Scribbles together, then pops |
| + | **Orbital Laser** (Mythic only) | beam | 13 | spark ★ | A beam from the sky that crosses the whole page |

**Effort:**
- Each new family: M (code + effects + tests + balance sim).
- Each weapon after its family exists: S (data + a drawing in `weapon_art.gd`).

**Risks:**
- Performance with many projectiles (guns) and fire cones. Keep caps like `max_alive`.
- Visual noise. The rule: one clear shape per family.
- Balance. The sim (`tests/balance_sim.gd`) must learn the new families.

**Questions:** should guns feel like "real guns" (a nail gun is fine; a realistic rifle maybe
not, for an all-ages game)? Is the tier multiplier plus "re-ink" OK?

---

## 6. Gems (and how they sit with Stickers)

### Does it fit?
**Partly. There is a real overlap.** Stickers were just added. They already are "things you put
in a weapon's slots by rarity" (1, 1, 2, 2, 3, 3 slots), with effects like Fire, +crit, Double
Tap. Gems as described ("put a gem in a weapon for an extra effect; cooler weapons have cooler
slots") would be the **same system** under another name. Two near-identical systems confuse
players and double the UI work.

### Three ways to do it
| Option | What it means | Good | Bad |
|---|---|---|---|
| A. Gems replace Stickers | Rename and rework | One system | Throws away fresh work; stickers are very on-theme |
| **B. Gems are a tier above (my pick)** | **Stickers** = small, common, movable stat tweaks (many slots). **Gems** = rare, **one special socket** that changes *how* the weapon works | Each has a clear job; a long-term chase; Ricardo gets his gems | One more screen section |
| C. Gems = Stickers in later Books | The same system, re-skinned "jewels" on digital/space Books | No new system | Not what Ricardo asked for |

### The design (option B)
**On theme:** kids glue **rhinestones** onto pencil cases. Gems are drawn as faceted crayon gems
with a glint, and stay "Gems" in the UI.

**Sockets.** One **Gem socket**, from Epic up. The socket's **quality** caps which gem tier fits
("cooler weapons have cooler slots"):

| Weapon rarity | Sticker slots (today) | Gem sockets | Best gem tier the socket holds |
|---|---|---|---|
| Common | 1 | 0 | — |
| Uncommon | 1 | 0 | — |
| Rare | 2 | 0 | — |
| Epic | 2 | 1 | Polished (tier 2) |
| Legendary | 3 | 1 | Brilliant (tier 3) |
| Mythic | 3 | **2** | Radiant (tier 5) |

Later-Book weapons (tier 9+) could get an extra socket, so new weapons feel special.

**Gem tiers, merged 3 → 1** (like weapons):
1. Chipped
2. Polished
3. Brilliant
4. Flawless
5. Radiant

A higher tier makes the effect stronger and, at Brilliant and Radiant, adds a **second line** to
it.

**Gem kinds: signature effects that change behaviour (not +%):**

| Gem | Effect (Polished) | Brilliant adds | Radiant adds |
|---|---|---|---|
| **Ruby** | Kills explode for 30% damage nearby | Explosions burn | Chain explosions |
| **Sapphire** | Crits freeze for 1 s | Frozen Scribbles take +25% | Shatter spreads freeze |
| **Emerald** | Poison spreads to 1 nearby Scribble on death | Spreads to 3 | Poison stacks never fall off |
| **Topaz** | Every 4th attack chains to 2 targets | Chains crit | Chains loop back |
| **Amethyst** | The skill fires twice | Skill charge +30% | 25% chance the skill doesn't use its charge |
| **Onyx** | Executes non-boss Scribbles under 10% HP | Executions refund skill charge | 15%, also on elites |
| **Opal** | Each attack gets a random element | Two elements | Combos from any pair |
| **Diamond** | Projectiles split in 2 on hit | Split in 3 | Splits split again |
| **Moonstone** | A tiny copy of this weapon orbits the Doodle | Copy uses the skill too | 2 copies |

**Where gems come from:**
- From **Book 5 on**: boss first-kills and elites in later Books, and a "Gem page" special page
  (Section 7).
- Never sold for money (no pay-to-win; Section 9).

**How they work together with Stickers:** stickers tune numbers; gems change behaviour. Merging
a weapon returns its gems, like stickers today. Gems stay through a New Edition? **Suggested:
yes**, since they are rare and long-term. Stickers are cleared, as now.

**Evolutions (a later bonus):**
- A *specific* weapon with a *specific* gem at Radiant evolves into a new Mythic look. For
  example Crayon Flamberge + Ruby → "Phoenix Crayon".
- This is a hidden combo to discover, logged in the Field Guide.
- Survivor-style games use weapon "evolutions" like this to great effect.

**Code:**
- `balance.json → "gems"` (kinds, tiers, sockets by rarity).
- `GameState.gems` and `socket()` / `unsocket()`, mirroring `stick()` / `peel()`.
- `hit_bonus()` and `weapon_ring.gd` hooks for each effect.
- A socket row on `weapon_card.gd` and in `margin_screen.gd`.
- Tests in `economy_test.gd`.

**Effort:** M (system + 4 gems), then S per gem. **Risks:**
- Effects that stack too well (Diamond + bounces + guns) can blow up performance or balance. Cap
  child projectiles.
- UI clutter on small cards.

---

## 7. Keeping it fresh: the anti-monotony toolbox

### What successful idle and roguelite mobile games do (in general)
- **Choices during a run:** pick 1 of 3 upgrades on each level-up or room. This is the core of
  "survivor" and arcade-roguelite hits. Every run plays differently.
- **Chapters with their own enemies, hazards and a boss**, shown on a map, so progress is
  *visible*.
- **Several prestige layers** (reset for currency, later a bigger reset for a rarer currency),
  each opening new systems.
- **Daily and weekly goals** with small rewards. A **daily seeded challenge** that everyone plays
  the same way, with a leaderboard.
- **Limited-time events** with their own map and cosmetics.
- **Collections** (bestiary, weapon index, achievements) and **mastery** levels for weapons.
- **Builds and synergies:** sets, tags and combos you discover.
- **Pets and companions** with their own progression.
- **Offline progress** and a "welcome back" moment.

We already have some of this:
- the Field Guide and achievements,
- elements and combos,
- friends,
- wave patterns and elites,
- world-specific Scribbles.

The missing pieces, in order of value:

### 7.1 Run perks: "Margin Notes" (best value)
- After each boss (and on Page 5 of each Book) the game pauses and offers **3 Margin Notes**;
  you pick 1. Notes last until the New Edition. Examples:
  - "+1 bounce for every throw".
  - "Fire spreads on death".
  - "Your Friend attacks twice as often".
  - "Skills charge 25% faster, but you have −10% HP".
  - "Scribbles drop 2× stickers".
- **Idle-friendly:** if you don't pick in 8 s, it picks the one that fits your ring best (or the
  last kind you picked).
- **Data:** `balance.json → "margin_notes"`, with weights, family/element tags, rarities.
- **Code:** a pick screen like the rare reveal (`rare_reveal.gd`); effects read in
  `GameState.recalculate()` and `hit_bonus()`.
- **Effort:** M.

### 7.2 Page events and modifiers
From `combat_rethink.md` section 6, still not built:
- **Ink Rain:** blots fall; stand clear.
- **Windy Page:** shots drift.
- **Coffee Spill:** slow ground.
- **Lights Out:** only a circle around the Doodle is visible.
- **Mirror Page:** Scribbles come from the side you're facing.
- **Double Elites.**
- **Bonus Doodles:** golden Scribbles that run away.

About 1 page in 4 gets one; shown on the HUD with a small icon. Book themes can add their own
(the Desktop gets "Lag": everything stutters at half speed for 3 s).

### 7.3 Special pages
Marked on the Book map:
- **Treasure page:** golden Scribbles, lots of shavings, a chest at the end.
- **Elite page:** fewer, tougher Scribbles; a guaranteed weapon or gem.
- **Challenge page** ("Pop Quiz"): clear in 30 s, or don't get hit, for a sticker chest.
- **Rest page:** no fight; pick heal + a free merge or a Margin Note.
- **Mystery page:** any of the above, or a story moment.

### 7.4 Route choice
On Page 5 of a Book the page **forks**: "the left page" (an Elite page, more loot) or "the right
page" (a Treasure page, safer). It's a small map choice, inspired by roguelite map paths. It
auto-picks after 8 s for idle players.

### 7.5 Boss mechanics
Every boss already has one trick. Next:
- **Phases** at 50% and 20% HP (the Frozen Window is the template).
- **Weak spots.**
- **Arena changes** (the Kraken's lanes).
- A **mini-boss on Page 5** of every Book (a named elite).
- **Boss mastery:** beating a boss on a higher Edition gives it a star and a better showcase drop.

### 7.6 Stars per Book
Each Book can earn **3 stars**: clear it; clear its boss without being erased; clear it within
a time. Stars unlock Bookshop *cosmetics* (earned, never bought) and show on the Bookshelf.
This gives players a reason to look back at old Books.

### 7.7 Daily Page
- One seeded page per day, the same for everyone: a fixed ring, a fixed modifier, a fixed Book
  theme.
- Score = time or kills. Rewards: Ink and a sticker.
- An online leaderboard needs the backend (Section 8). A local "your best" works on day one.
- **Weekly:** a Boss Rush (every built boss in a row).

### 7.8 Endless: "The Last Page"
After the last built Book, a mixed endless page. Every 10 pages a random past boss comes, and
modifiers stack. This is also the **Hall of Fame** metric ("deepest page reached").

### 7.9 Synergies and tags
From `combat_rethink.md` 3.5: School ×3 = +15% speed, Art set ×3 = longer statuses, etc. Show
the bonus on the Margin screen. **Effort:** S–M, because it's mostly data.

### 7.10 Pets (Friends 2.0)
Already planned in `next_ideas.md` 3 and `combat_rethink.md` 5. **Each Book should bring 1 new
Friend** (Chalkboard: a chalk owl; Desktop: a pixel cat; Star Chart: a little alien), so Books
add a collection, not just enemies.

### 7.11 Big numbers
With Scribble HP growing about 8.5% per page, Page 100 has about 3,000× the HP of Page 1. The UI
needs short number formatting: 12.3K, 4.5M, 1.2B, then aa, ab... Add
`GameState.short_number()` early, before Book 5. **S**.

---

## 8. Accounts, cloud save and the online Hall of Fame

### What we need
1. **Guest first.** The player opens the app and plays. No sign-in wall, ever.
2. **Optional sign-in** with Google (Android, web) and Apple (iPhone), to keep the save safe and
   move it between phones.
3. **Account linking:** the guest account gets "upgraded" in place when you sign in, keeping
   the progress.
4. **Cross-platform:** Android ↔ iPhone ↔ web, same save.
5. **An online Hall of Fame:** other players' best pages, Daily Page scores.
6. **Anti-cheat good enough for a leaderboard.**
7. **In-app account deletion** (both stores require it) and GDPR basics.
8. **Low cost**, and little server work for a solo developer.

Note: there is **no iOS export preset yet** (only Android and Web in `export_presets.cfg`).
iPhone needs a Mac with Xcode and a paid Apple Developer account.

### The options
| Option | What it is | Free tier / cost | Godot 4 support | Google + Apple sign-in, guest, linking | Cross-platform | Leaderboards | Anti-cheat | Effort |
|---|---|---|---|---|---|---|---|---|
| **Firebase** (Auth + Firestore + Cloud Functions) | Google's managed backend | **Auth:** social, anonymous and phone sign-in are Tier 1 and free up to 50,000 monthly active users, then $0.0055 each. **Firestore:** 50,000 reads and 20,000 writes a day free, 1 GiB stored. **Cloud Functions need the pay-as-you-go Blaze plan** (still a free monthly allowance; set a budget alert) | **Community only.** GodotNuts "GodotFirebase" (GDScript over REST; Auth, Firestore, Storage, Functions; 4.x branch). Native sign-in plugins: GodotFirebaseAndroid (Google sign-in, Firestore; updated Feb 2026) + Somni's iOS plugin (same API, Apple sign-in). On web we can call the Firebase JS SDK through Godot's `JavaScriptBridge` **(uncertain how smooth)** | Yes: anonymous accounts + `linkWithCredential` is a standard Firebase flow | Yes (Android, iOS, web) | DIY: a Firestore collection, written only by a Cloud Function | Function checks + **App Check** (Play Integrity / App Attest / reCAPTCHA). App Check from Godot: **uncertain**, likely needs plugin work | M–L |
| **Supabase** | Open-source Postgres + Auth + functions | Free: 50,000 monthly active users, 500 MB database, 2 projects. **But free projects pause after 1 week with no activity.** Pro is $25/month | Community addon, or plain `HTTPRequest` to the REST API **(addon status uncertain)** | Yes (Google, Apple, anonymous sign-in, linking) | Yes | DIY with SQL (easy: a view + a database function) | Row-level security + edge functions | M–L |
| **PlayFab** (Microsoft) | Game backend: player data, leaderboards, CloudScript | "Free to start"; pricing changed in 2026 (a new "Foundation Mode" in March 2026). Third-party pages disagree **(uncertain)** | **No official Godot SDK**; REST only | Yes (custom ID guest, Google, Apple, linking) | Yes | Built in | Server-side stats, CloudScript | L |
| **Nakama** (open source) / **Heroic Cloud** (hosted) | Game server: accounts, storage, leaderboards, tournaments, chat | Open source and free if you host it (a small VPS, about $5–20/month **(estimate)**). Heroic Cloud prices by CPU, "contact us"; no free tier listed | **Official Godot 4 client** (GDScript, Asset Library) | Yes: device ID (guest), Google, Apple, Game Center, Play; link/unlink built in | Yes | **Built in**, with tournaments and resets | **Server-authoritative**: only server code may write scores | M to start, but you run a server |
| **W4 Cloud** | Godot-focused backend by W4 Games | Launched Oct 2024, open source (AGPLv3). W4 Games shut down its other cloud product, W4 Build. No sign that W4 Cloud closed, but no recent news found **(uncertain)** | Native | Some (check) | Yes | Yes | ? | Not recommended: vendor risk |
| **Talo** | Open-source, Godot-first game backend | Free "Indie" plan up to about 10,000 players **(uncertain)**; self-host possible | **Godot plugin** (leaderboards, saves, stats) | Its own accounts; Google/Apple **unclear** | Yes | Yes | Basic | S–M; interesting for leaderboards only |
| **Google Play Games Services v2** (saved games) + **Game Center / iCloud** | Store-platform services | Free | Play: `godot-play-game-services` plugin (v2.0.0 for Godot 4.3+). iOS: GameCenterKit (Godot 4.5–4.7) or GodotApplePlugins | Auto sign-in on Android; Game Center on iOS. **No web, no Android ↔ iPhone transfer.** Google says Play Games v2 must **not** be the main identity for progress; use your own backend or Sign in with Google | No | Yes, but separate per platform | Platform-level | M (two separate systems) |

### Rules from Apple and Google
- **Apple, Guideline 4.8 (current wording):**
  > "Apps that use a third-party or social login service (such as Facebook Login, Google Sign-In,
  > ...) to set up or authenticate the user's primary account with the app must also offer as
  > an equivalent option another login service with the following features: the login service
  > limits data collection to the user's name and email address; the login service allows users
  > to keep their email address private ...; and the login service does not collect
  > interactions with your app for advertising purposes without consent."

  **What it means for us:** if the iPhone app offers "Sign in with Google", it must also offer
  an equivalent private login. **Sign in with Apple** is the usual way to meet this; Apple's
  reviewers say it meets all the requirements. Guest play with no sign-in is fine.
- **Apple, Guideline 5.1.1(v):** "If your app supports account creation, you must also offer
  account deletion within the app." I also remember, but could **not** re-check today, that
  apps using Sign in with Apple must revoke the user's Apple tokens when the account is deleted
  **(uncertain; check Apple's docs before the iOS launch)**.
- **Google Play account deletion:** apps that let users create accounts must offer **both** a
  way to delete the account **in the app** and a **web link** where users can ask for deletion
  without reinstalling. The data must be deleted too (except what the law requires us to keep,
  which must be explained in the privacy policy). This is declared in the Play Console Data
  safety form.
- **GDPR (EU) basics:**
  - a privacy policy;
  - only collect what we need (an id, the save, scores, a display name);
  - let players see and delete their data;
  - get consent before ad tracking (Section 9);
  - a data processing agreement with the backend provider (Firebase and Supabase offer these).
  - Leaderboard names are public, so let players pick a nickname, and filter bad words.
- **Children:** a cute doodle game may attract kids. If Google Play's "target audience" includes
  children under 13, the **Families policy** applies, and only Families-certified ad SDKs may be
  used. Apple has similar rules for the Kids category. **Decide the target age** (question 9).

### How leaderboard anti-cheat would work (for any backend)
A single-player game can't stop all cheating. The aim is to keep the top of the board believable.
- **Only the server writes scores.** The game sends a *run summary*: best page, time played on
  this Edition, Edition number, kills, game version, and a hash of the save.
- **Plausibility checks on the server:**
  - Is the page reachable in that time? Use the balance sim's fastest "pro" pace as the limit,
    plus a margin.
  - Did the page go up by a believable amount since the last submit?
  - Rate-limit submits.
- **Device checks:** Play Integrity on Android, App Attest on iOS, through Firebase App Check
  (Godot support **uncertain**).
- **Shadow-ban:** suspicious scores are only visible to their owner.
- **Daily Page** scores are easier to check because the seed and the loadout are fixed.
- **Keep the board cheap:** a scheduled function writes a "top 100" document every 5 minutes, so
  showing the board costs 1 read, not 100.

### Recommendation
**Firebase**, in three steps:
1. **Now (S):** keep the local save as the source of truth (offline-first, as today). Add
   **"Export / Import save code"** in Settings, a copyable text code. It's free and also helps
   web players.
2. **Accounts and cloud save (L):**
   - Firebase Auth starts every player as an **anonymous (guest) account** on first launch,
     silently.
   - Settings → "Save my progress" links it to **Google** (Android and web) or **Apple** (iPhone,
     and offered on Android too, for people who switch phones).
   - The save JSON goes into one Firestore document per player, `saves/{uid}`, written on Line
     clear and app pause, at most once a minute. That stays far inside the free quota.
   - **Conflict rule:** if the cloud and the phone disagree, show both ("Cloud: Book 4 Page 3 ·
     Phone: Book 2 Page 8") and let the player choose. Never merge silently.
   - **Account deletion:** a button in Settings, plus a small web page for Google's web link. A
     Cloud Function deletes the auth user, the save and the leaderboard rows.
3. **Online Hall of Fame (M):** a Cloud Function accepts run summaries, checks them, writes
   scores and builds the cached top-100 list. Categories: Deepest page, Highest Edition, Daily
   Page.

**Why Firebase:**
- Fully managed (no server to babysit), and a generous free tier.
- Guest-then-link is a standard flow.
- It works on Android, iOS and web.
- Google sign-in is native to it.

**The weak spot is that Godot support is community-made**, so allow time for plugin work.

**Alternative:** **Nakama** (self-hosted) is the most "game-shaped" option, with an official
Godot client, built-in leaderboards and tournaments, and server-only score writes. Choose it if
we later want real-time features (co-op, chat, guilds) or want to avoid Google lock-in. The
price is running a server.

**Play Games and Game Center:** use them only for **achievements**, if at all. Not for saves,
because they can't move a save between Android and iPhone, and Google itself says not to use
Play Games as the main identity.

---

## 9. Money with no forced ads

### Ricardo's rules
- The game is **fully playable forever** without ads and without paying.
- Ads are **only ever** something the player taps to get a bonus.
- **Nothing is pay-to-win.**
- The earlier decisions stand: no buying weapons, no rerolls.

### Optional rewarded ads
What other idle games do:
- They offer small boosts at natural moments: "double your offline earnings", "×2 production
  for a few hours", "revive", "extra chest".
- **Caps are common.** One well-known idle-game example caps it at **6 ads a day, each giving
  4 hours of a production bonus**. CrazyGames suggests about **5 a day** for premium-currency
  rewards.
- Unity's guidance warns not to make rewards so big that the game becomes too easy.

Proposed rewarded ads (total cap about **8 a day**; each line has its own cap):

| Button | When it shows | Reward | Daily cap |
|---|---|---|---|
| **"Double it!"** | Welcome-back screen (shavings while away) | ×2 offline shavings | 1 per return, 3/day |
| **Sharpened Pencils** | A small button in the corner of the HUD | ×2 shavings for 20 minutes | 2/day |
| **Touch-Up** | When the Doodle is about to be erased | Keep 50% HP and the page, no setback | 1 per Book attempt, 2/day |
| **Extra Ink** | After beating a boss | +50% Ink from that boss | 1/day |
| **Daily chest +1** | Daily rewards | One extra sticker | 1/day |

**Never:**
- ads on app start;
- ads between pages;
- banners;
- ads that interrupt a fight.

The web build has no AdMob. Web portals like CrazyGames or Poki have their own rewarded-ad SDKs
if we ever publish there (optional).

### "Supporter" one-time purchase
Suggested name: **"Patron of the Arts"**, about $4.99 **(price is Ricardo's call)**:
- All rewarded-ad bonuses **without watching**, with **the same daily caps**. A free player who
  watches ads gets exactly the same, so payers are not stronger.
- A cosmetic: a gold pen trail, a "Patron" ribbon on the Hall of Fame, and a gold bookmark on
  the Bookshelf.
- Honest note: this is "pay for convenience", not power. It fits the rule because the caps match.

### The Bookshop (cosmetics only)
- **Paper skins:** play any Book on Chalkboard, Blueprint, Star Chart paper... These fall out of
  the theme packs (Section 3) almost for free.
- **Doodle looks:** hats, scarves, pen colours (see `next_ideas.md` 2).
- **Ring skins**, **weapon trails**, **erase / redraw animations** (erased by a "rubber duck"
  eraser, redrawn with a glitter pen).
- **Friend skins.**
- **Bookshelf decorations** and Hall of Fame frames.

Some cosmetics are **earned only** (Book stars, boss mastery, achievements), so free players have
things to show off.

**Pricing model:** direct prices in real money, plus bundles. **No premium currency** at first.
It's more honest and simpler. Never sell random boxes: Apple requires odds to be shown for paid
random items, and some countries restrict them.

### A season pass (later, maybe)
- A cosmetic-only "Sketch Pass" with a free track and a paid track. Each season is tied to an
  event Book (e.g. a winter notebook).
- Only worth it once we can ship new cosmetics regularly (every 6–8 weeks). Not for launch.

### Tech (current state)
- **Rewarded ads:** Poing Studios' **AdMob plugin** for Godot (Android and iOS, Godot 4.2+,
  v5.0.0 on the Asset Library). It has rewarded ads and **built-in UMP consent** (GDPR / CCPA).
  Always test with test ads; live ads during testing can get the AdMob account suspended.
- **Android purchases:** the official **Godot Google Play Billing** plugin
  (`godot-sdk-integrations`, 3.x, Godot 4.2+, MIT). It needs a Gradle build, which the Play
  Store needs anyway (for AAB).
- **iOS purchases:** the official `InAppStore` plugin still uses **StoreKit 1**, and StoreKit 2
  pull requests wait for review. Community StoreKit 2 options: "Godot StoreKit" (Godot 4.3),
  **godot-iap** (OpenIAP; StoreKit 2 + Play Billing 8 in one API; 1.0-beta), and hrk4649's
  plugin. **Pick one when the iOS port starts.**
- **Purchases must survive reinstall:**
  - A "Restore purchases" button (Apple expects it).
  - On Android, check owned purchases at start.
  - Once accounts exist, also store the entitlement on the account and check receipts in a Cloud
    Function.
- **Consent:**
  - **EEA, UK and Switzerland:** Google requires a **Google-certified consent tool (CMP)**. UMP is
    one. Without it, only "Limited Ads" serve. Consent is needed **even for non-personalised
    ads**.
  - **iOS:** the App Tracking Transparency prompt is only needed if we want personalised ads (IDFA
    tracking). AdMob works without it, with less relevant ads (per a Google forum answer,
    **uncertain**). Simplest privacy-friendly choice: **non-personalised ads only, no ATT
    prompt**, but UMP still shows in the EEA and UK.
  - Show the consent form **only when the player first taps an ad button**, not on first launch.
    This keeps the "no ads unless you want them" feel **(check that UMP allows this timing)**.

**Effort:**
- Ads with consent: M.
- Supporter pack (Android first): M.
- Bookshop v1 with 10–15 cosmetics: M–L. Cosmetics are the bulk of the work; theme packs make
  paper skins cheap.

---

## 10. Top 10 ideas (ranked)

1. **Books and Pages with a Bookshelf map.** "Book 3, Page 7": the game finally *looks* big,
   and every boss closes a book on the shelf.
2. **Theme-pack engine.** A new Book becomes mostly data plus one small drawing file, so the
   world can keep growing cheaply (and paper skins for the shop come for free).
3. **Margin Notes (pick 1 of 3 run perks).** The roguelite spark: every Edition plays
   differently, and idle players get an auto-pick.
4. **The Retro Desktop Book.** A scanned pencil Doodle inside a computer, fighting pop-ups and
   bugs with a cursor. A showcase world and a trailer moment.
5. **Big new weapon families, one per Book.** Bombs, guns, missiles, flamethrowers, lightning,
   lasers 2.0, each with a huge auto-skill (Full Auto, Barrage, Thunderstorm).
6. **Special pages and route choices.** Treasure, Elite, Challenge and Rest pages, a fork at
   Page 5, and page modifiers. No two Books feel the same twice.
7. **Gems, a tier above Stickers.** Rare rhinestone gems that change *how* a weapon works, with
   secret weapon+gem evolutions to discover.
8. **Guest-first cloud save with Google and Apple sign-in.** Never lose a Doodle; move between
   phones; no sign-in wall.
9. **Online Hall of Fame + Daily Page.** Everyone plays the same seeded page each day, with a
   real leaderboard.
10. **Honest monetisation.** Optional capped ad boosts, a "Patron of the Arts" pack that gives
    the same bonuses without ads, and a cosmetic Bookshop. Never pay-to-win.

Runners-up:
- the endless "Last Page";
- 3 stars per Book;
- a new Friend per Book;
- boss phases and weak spots;
- weapon "re-ink" to a new tier;
- Boss Rush;
- an event Book each season.

---

## 11. Suggested roadmap

Each phase ships to the browser build, as now, so Ricardo can play it as it grows.

| Phase | What | Why now | Size |
|---|---|---|---|
| **0. Words and numbers** | Lines → Pages, worlds → Books, New Page → New Edition; HUD page boxes; save v2 migration; short big-number format | Cheap, and every later feature uses the new words | S–M |
| **1. Theme packs + Bookshelf** | Refactor `Paper`/`Ink`/tools into data-driven themes (Books 1–4 converted, no visual change); Bookshelf and Book screens | Makes every new Book cheaper; shows progress | M |
| **2. Freshness pack** | Page modifiers, special pages, Page 5 fork, Margin Notes, mini-boss on Page 5 | Biggest effect on "20 levels of the same thing" | M–L |
| **3. Books 5–6** | Chalkboard (bombs) and Blueprint (guns): 2 families, ~8 weapons, 6 Scribbles, 2 bosses with phases; a new Friend each; weapon tier + re-ink | Proves the theme-pack pipeline; delivers "bigger weapons" | L |
| **4. Gems** | Sockets, 5 tiers, 4–6 gem kinds, drops from Book 5+ | Needs later-Book drops to exist | M |
| **5. Accounts, cloud save, online Hall of Fame** | Firebase guest + Google/Apple linking, cloud save with conflict choice, account deletion (app + web), privacy policy; online boards; Daily Page | Do this **before** money, so purchases are tied to an account | L |
| **6. Money** | Rewarded ads + UMP consent; Patron pack; Bookshop v1 (paper skins, Doodle looks, trails) | Needs accounts for safe purchases | M–L |
| **7. Books 7–10** | Treasure Map (missiles), Comic (flame), **Retro Desktop** (cursor, Click family), Phone (lightning) | The big content run; the Desktop Book is the highlight | L each, less with the pipeline |
| **8. Endgame** | Books 11–13, The Last Page (endless), Boss Rush, Book stars, evolutions | For long-term players | L |
| **9. Live** | Event Books, a cosmetic season pass (if content can keep up) | Only once regular content is possible | ongoing |

**If Ricardo wants the Desktop Book sooner:** it can move up to right after Phase 3 as a
"preview". Content then becomes non-linear (Book 5, 6, then 9), which is fine as long as the
Bookshelf shows gaps as "coming soon".

**The iOS port** (Mac, Xcode, Apple account, Sign in with Apple, a StoreKit plugin) fits best
alongside Phase 5 or 6.

---

## 12. Questions for Ricardo

1. **Prestige name:** "New Edition" (my pick), "New Draft", or something else?
2. **Books:** always exactly **10 pages**, with the boss on page 10?
3. **Replay:** may players replay finished pages and Books to farm them, or is it always "push
   forward"?
4. **Book order:** is the list in Section 2 good? Do you want the **Retro Desktop** earlier, as a
   preview?
5. **The digital look:** OK with the rule "the world turns digital, but the Doodle always stays
   pencil"?
6. **Guns:** cartoon/tool guns (staple gun, nail gun, water pistol, pixel blaster) only, or
   realistic ones too? (This matters for the age rating.)
7. **Gems:** a tier above Stickers (my pick), or replace Stickers? Do gems survive a New
   Edition?
8. **Run perks (Margin Notes):** do you like "pick 1 of 3" choices during a run, given it's an
   idle game (with an auto-pick)?
9. **Target age:** is the game for everyone including under-13s? That changes which ad SDKs we
   may use.
10. **Backend:** OK with Firebase (managed, free to start, Google), or do you prefer Nakama (own
    server, more game features)?
11. **Ads:** are the 5 rewarded-ad placements and the ~8/day cap OK? Is "Touch-Up" (skip an
    erasure) too strong?
12. **Patron pack:** price, and should it give the ad bonuses without watching (same caps)?
13. **Bookshop:** direct prices with no premium currency (my pick), or a shop currency?
14. **iPhone:** when do you want the iOS version (it needs a Mac and an Apple Developer
    account)?

---

## 13. Sources

Accounts and backends:
- Firebase pricing (Spark/Blaze, Firestore free quotas, Auth MAUs): https://firebase.google.com/pricing
- Identity Platform pricing (Tier 1 social/anonymous free to 49,999 MAU): https://cloud.google.com/identity-platform/pricing
- GodotFirebase (GodotNuts, GDScript, 4.x branch): https://github.com/GodotNuts/GodotFirebase · Asset Library: https://www.godotengine.org/asset-library/asset/1645
- GodotFirebaseAndroid: https://syntaxerror247.github.io/GodotFirebaseAndroid
- Godot Firebase iOS (Somni): https://somnigamestudios.github.io/godot-firebase-ios · cross-platform wrapper: https://somnigamestudios.github.io/godot-firebase-ios/cross-platform-wrapper
- Supabase pricing (50k MAU free, pause after 1 week, Pro $25): https://supabase.com/pricing
- PlayFab pricing: https://developer.microsoft.com/games/products/playfab/pricing/ · pricing overview: https://devdocs.xbox.com/services/playfab/pricing/pricing-overview · 2026 change (competitor's blog, read with care): https://accelbyte.io/blog/playfab-just-cut-its-free-tier-by-99.-heres-what-that-means-for-your-game
- Nakama Godot client: https://github.com/heroiclabs/nakama-godot · docs: https://heroiclabs.com/docs/nakama/client-libraries/godot/
- Heroic Cloud pricing: https://heroiclabs.com/pricing
- W4 Cloud launch: https://w4games.com/blog/w4-games-news-1/w4-cloud-launches-today-44 · W4 Build ended: https://gamefromscratch.com/w4-games-kill-off-w4-build/
- Talo: https://github.com/TaloDev/godot · https://www.godotengine.org/asset-library/asset/2936
- Play Games Services sign-in (v2, "not the primary identity", Recall API): https://developer.android.com/games/pgs/signin · account linking: https://developer.android.com/games/pgs/account-linking
- Godot Play Games Services plugin: https://github.com/godot-sdk-integrations/godot-play-game-services · https://www.godotengine.org/asset-library/asset/2440
- Game Center for Godot: https://store.godotengine.org/asset/keremvatandas/gamecenterkit/ · https://migueldeicaza.github.io/GodotApplePlugins/gamecenter_gamecenterguide.html

Store rules:
- Apple App Review Guidelines (4.8 Login Services, 5.1.1(v) account deletion, 3.1.1 loot box odds, 3.2.2 incentives): https://developer.apple.com/app-store/review/guidelines/
- Google Play account deletion requirements: https://support.google.com/googleplay/android-developer/answer/13327111
- Google's 2023 announcement: https://android-developers.googleblog.com/2023/04/giving-people-more-control-over-their-data.html

Ads, purchases, consent:
- Poing Studios AdMob plugin: https://store.godotengine.org/asset/poingstudios/admob/ · rewarded docs: https://poingstudios.github.io/godot-admob-plugin/latest/ad_formats/rewarded · UMP: https://poingstudios.github.io/godot-admob-plugin/privacy/user_messaging_tools/get_started
- Godot Google Play Billing: https://github.com/godot-sdk-integrations/godot-google-play-billing · Godot docs: https://docs.godotengine.org/en/4.5/tutorials/platform/android/android_in_app_purchases.html
- iOS purchases: official plugin docs https://docs.godotengine.org/en/4.4/tutorials/platform/ios/plugins_for_ios.html · forum on StoreKit 1: https://forum.godotengine.org/t/ios-in-app-purchase-godot-4-4/106649 · Godot StoreKit: https://godotengine.org/asset-library/asset/4096 · godot-iap: https://hyochan.github.io/godot-iap/1.0
- AdMob EU consent and certified CMPs: https://support.google.com/admob/answer/10113207 · https://developers.google.com/admob/ios/privacy/gdpr
- ATT not strictly required for AdMob (forum answer): https://groups.google.com/g/google-admob-ads-sdk/c/MBd90U3m4oQ
- Rewarded ad caps and placements: https://blog.kongregate.com/from-a-dev-optimizing-ad-revenue-through-gameplay-experiences · https://docs.crazygames.com/resources/monetizing-midcore-idle/ · https://docs.crazygames.com/resources/rewarded-ads-deep-dive/ · https://unity.com/blog/how-to-level-up-your-rewarded-video-monetization
