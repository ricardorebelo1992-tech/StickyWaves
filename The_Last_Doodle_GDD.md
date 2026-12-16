# The Last Doodle — Game Design Document

---

## Overview

The Last Doodle is a mobile AFK wave-clearing game played from a top-down perspective. The player controls a stick figure that automatically fights off endless waves of enemy stick figures attacking from all directions. Progression is driven by weapon collection, gold economy, and a prestige system that makes each run stronger than the last.

---

## Premise — The Last Doodle

You are a stick figure doodled in the margin of a school notebook. You were drawn on purpose, but nobody drew anything to protect you. Scribbles keep crawling in from the edges of the page: angry ink blots, half-finished doodles and crossed-out sketches, all heading for you.

To survive, you arm yourself with what the pen gives you: doodled swords, staffs and bows that circle around you. Every wave you clear leaves more of your lines intact. Every boss you beat spills **Ink**, the one thing that lasts beyond a single page.

When a page gets too crowded with scribbles, you flip to a **New Page**. The page is blank again, and so are your weapons and your gold, but the Ink you collected stays with you. You spend it to draw yourself stronger, so each page goes further than the last.

The threat behind it all is **The Eraser**. Bosses come from it, and the deeper you go, the closer it gets. Its full role (final boss, recurring villain, or endless threat) is still open.

### Theme Mapping

| Mechanic | In-world name | Notes |
|---|---|---|
| Player | The Doodle | Stick figure, clean dark ink |
| Enemies | Scribbles | Messy, jittery lines; color by type |
| Wave | Line | "Line 23" instead of "Wave 23" (ruled notebook lines) |
| Gold | Shavings | Pencil shavings dropped by defeated scribbles |
| Prestige currency | Ink | Drips from bosses |
| Prestige reset | New Page | Page-flip transition back to Line 1 |
| Prestige Tree | The Sketchbook | Upgrades drawn as sketches that fill in when bought |
| Shop | The Pencil Case | Buy, reroll and upgrade weapons |
| Inventory | The Margin | Where unequipped weapons are kept |
| Miniboss | Smudge | Random chance per Line |
| Boss | Eraser Spawn | Every 10 Lines, guaranteed |

### Art Direction

- **Background:** off-white paper with faint blue ruled lines and a red margin line; slight paper texture.
- **Line style:** everything drawn procedurally in code as ink strokes, with slight wobble and per-frame "boil" (lines redraw a little differently, like hand-animated doodles).
- **Rarity glow:** highlighter colors around weapons (white → green → blue → purple → gold), stronger glow at higher rarity.
- **Hit effects:** ink splats, scribble bursts and short screen shake; defeated enemies get crossed out and fade.
- **UI:** looks taped, stuck or written onto the page; handwritten-style font for numbers and labels.
- **Page flip:** prestige plays a full-screen page-turn animation.

---

## Core Loop

1. Enemies spawn from all directions and walk toward the player
2. Equipped weapons orbit the player in a rotating ring, auto-attacking in their outward direction
3. Clearing a wave earns gold and a chance to spawn a miniboss
4. Every 10 waves a boss spawns guaranteed
5. Bosses drop prestige currency and item loot
6. Player pushes as far as possible, then voluntarily resets (prestiges) to start from wave 1 stronger

---

## Screens

| Screen | Purpose |
|---|---|
| Game | Live wave combat, always running |
| Inventory | View and equip collected weapons |
| Shop | Buy, reroll, and upgrade weapons with gold |
| Prestige Tree | Spend prestige on permanent cross-run upgrades |

---

## Combat System

### Player
- Stick figure centered on screen
- No weapons drawn on the figure itself
- 6 weapon slots orbiting the player in a ring
- The ring rotates continuously at a speed that scales with the attack speed stat
- Each weapon fires in its current outward direction as it rotates

### Weapon Types

| Weapon | Attack Style | Strength | Weakness |
|---|---|---|---|
| Staff | Slow projectile, AOE explosion on hit | Clumped enemies | Fast single targets |
| Sword | Fast cone swipe in outward direction | Close range swarms | Spread formations |
| Bow / Gun | Rapid single-target projectile, long range | Sustained DPS | Multi-direction swarms |

### Weapon Slots
- 6 total slots in an orbit ring around the player
- All 6 weapons fire simultaneously on their own cooldowns
- Empty slots are visible in the ring as placeholders
- Filling all 6 slots is a major power spike

---

## Enemy System

### Scaling
- Higher waves = higher HP and damage
- Higher waves = new enemy types introduced alongside existing ones

### Enemy Types

| Type | Behavior |
|---|---|
| Basic | Standard HP, standard speed, walks toward player |
| Tanky | High HP, slow speed |
| Fast | Low HP, high speed |
| Ranged ("Blotter") | Attacks from a distance, keeps range from player, throws ink blots |

### Bosses

| Type | Spawn Condition | Loot |
|---|---|---|
| Miniboss | Random chance per wave | 1 weapon drop |
| Boss | Every 10 waves, guaranteed | 2–3 weapon drops + prestige currency |

---

## Weapon System

### Rarity Tiers

| Tier | Glow Color | Power Level |
|---|---|---|
| Common | White | Base |
| Uncommon | Green | Low bonus |
| Rare | Blue | Medium bonus |
| Epic | Purple | High bonus |
| Legendary | Gold | Max bonus |

- Weapons are drawn as stick-style shapes with a colored glow matching their rarity
- Glow intensity increases with rarity
- Rarity affects damage output and any special stat bonuses on the weapon

### Weapon Appearance
- Each weapon is a simple stick/line drawing representing its type
- The rarity glow is a colored outline/halo around the weapon shape
- Weapons are visible on the orbit ring during gameplay

---

## Gold Economy

Gold is earned every wave and has three uses:

| Use | Description |
|---|---|
| Shop purchase | Buy a random weapon (rarity pool weighted by gold spent) |
| Reroll | Spend gold to reroll boss loot drop choices |
| Upgrade | Spend gold to push a weapon up one rarity tier |

---

## Prestige System

### How It Works
- Defeating bosses awards prestige currency (amount scales with wave number)
- Player can voluntarily reset the run at any time
- On reset: back to wave 1, all gold and weapons reset
- Prestige currency is permanent and carries across all runs
- Spent in the Prestige Tree on permanent upgrades

### Prestige Tree Categories

#### Combat
- Base damage bonus (multiple ranks)
- Attack speed bonus (multiple ranks)
- Orbit ring size (multiple ranks)
- AOE radius bonus — staff specialization
- Cone width bonus — sword specialization
- Projectile speed bonus — bow specialization

#### Survival
- Max HP increase (multiple ranks)
- HP regen per wave clear
- Damage reduction %

#### Economy
- Starting gold amount
- Gold per wave bonus
- Shop reroll cost reduction
- Boss loot +1 extra item chance

#### Luck
- Miniboss spawn rate increase
- Shop rarity weight shift toward higher tiers
- Weapon upgrade cost reduction

#### Prestige Meta
- Unlock 7th weapon slot (one time, expensive)
- Start each run with 1 random weapon already equipped
- Prestige gain multiplier (earn more prestige per boss)

---

## Progression Feel

| Phase | Feel |
|---|---|
| Early waves | Slow orbit, 1–2 weapons, surviving is the challenge |
| Mid waves | Ring filling up, gold decisions matter, minibosses appear |
| Late waves | Full 6-weapon ring, fast rotation, boss runs |
| Prestige reset | Back to wave 1 but visibly stronger, push further each cycle |

---

## Technical Stack

| Layer | Technology |
|---|---|
| Engine | Godot 4.6 (GL Compatibility renderer, for the widest phone support) |
| Language | GDScript |
| Rendering | Everything drawn in code as wobbly "boiling" ink (`scripts/world/ink.gd`) |
| Animation | Procedural stick-figure skeletons (`scripts/figures/stick_figure.gd`) |
| Balance data | `data/balance.json`: all tuning numbers, no code changes needed |
| Font | Patrick Hand (SIL Open Font License) |
| Mobile packaging | Godot export to Android and iOS |

### Build Phases

**Phase 1** — Core game
- Game screen with stick figure
- Orbiting weapon ring (6 slots)
- Basic enemies walking inward from screen edges
- Wave counter and wave loop (die = wave −5)
- Bottom navigation between screens

**Phase 2** — Weapons and loot
- Weapon drops from minibosses and bosses
- Rarity system with glow rendering
- Inventory screen — view and equip weapons
- Shop screen — buy, reroll, upgrade

**Phase 3** — Prestige and polish
- Prestige currency and tree screen
- Enemy type variety (tanky, fast, ranged)
- Attack speed scaling with orbit rotation
- Boss scaling per wave milestone
- Visual polish — glows, hit effects, projectiles

---

## Building & Publishing

Godot exports to Android and iOS from the editor (Project > Export) after installing the export templates.

- **Android:** needs the Android SDK and a keystore configured in Editor Settings.
- **iOS:** export the Xcode project from Godot, then build and sign it in Xcode on a Mac.
