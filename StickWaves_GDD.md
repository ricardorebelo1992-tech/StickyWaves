# StickWaves — Game Design Document

---

## Overview

StickWaves is a mobile AFK wave-clearing game played from a top-down perspective. The player controls a stick figure that automatically fights off endless waves of enemy stick figures attacking from all directions. Progression is driven by weapon collection, gold economy, and a prestige system that makes each run stronger than the last.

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
| Ranged | Attacks from a distance, keeps range from player |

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
| Framework | Flutter |
| Rendering | Flutter CustomPainter |
| IDE | Android Studio |
| Mobile packaging | Native — no wrapper needed |
| Language | Dart |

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

Flutter compiles natively to Android and iOS with no wrapper needed.

**Android (APK / Play Store):**
```bash
flutter build apk
```

**iOS (App Store):**
```bash
flutter build ios
```

Open the project in Android Studio for Android builds. Use Xcode on Mac for iOS builds.
