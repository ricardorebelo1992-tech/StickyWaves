# StickWaves: The Last Doodle

A mobile idle game about a stick figure doodled in the margin of a notebook,
surviving endless waves of scribbles with a ring of orbiting weapons.
See [StickWaves_GDD.md](StickWaves_GDD.md) for the full design and
[PROJECT_NOTES.md](PROJECT_NOTES.md) for decisions, progress and the to-do list.

## Running it

1. Install [Godot 4.6](https://godotengine.org/download) (the standard build, not .NET).
2. Open Godot, choose **Import**, and select this folder's `project.godot`.
3. Press **F5** to play. The window is phone-shaped (portrait).

## Project layout

| Path | What's there |
|---|---|
| `data/balance.json` | Every tuning number: enemy stats, Line scaling, weapons, rarities, starting loadout |
| `scripts/world/ink.gd` | Hand-drawn ink helpers: wobbly "boiling" lines, circles, scribbles, highlighter glow |
| `scripts/figures/` | Animated stick-figure skeleton, the Doodle (player) and Scribbles (enemies) |
| `scripts/combat/` | Weapon ring, weapon doodles, arrows and staff orbs, ink effects (splats, slashes, blasts) |
| `scripts/world/` | The notebook page background and the battlefield (Line loop, spawning, targeting) |
| `scripts/ui/` | HUD, bottom tabs, weapon cards, and the Margin, Pencil Case and Sketchbook screens |
| `scripts/autoload/` | `Balance` (reads balance.json), `Sketchbook` (Ink, upgrades), `GameState` (Line, shavings, HP, weapons), `SaveGame` |
| `tests/` | Headless tests: a play-through, the shop and a boss fight, and Ink, New Page and saving |

## Testing

```bash
godot --headless --fixed-fps 60 -s res://tests/smoke_test.gd
godot --headless --fixed-fps 60 -s res://tests/economy_test.gd
godot --headless --fixed-fps 60 -s res://tests/progression_test.gd
```

Headless runs never read or write your save file.

To check balance, `tests/balance_sim.gd` plays the game with a scripted idle or active player
and prints a log for each minute (see PROJECT_NOTES.md).

## Status

**Phase 1 (core game):** the Doodle, a 6-slot weapon ring with sword, bow and staff,
Scribbles of three types (basic, fast, tanky) walking in from the page edges, the Line
loop with shavings, and erase-and-redraw on death (back 5 Lines).

**Phase 2 (weapons and loot):**
- **Smudges** (minibosses) can appear from Line 5 and drop one weapon.
- **Eraser Spawn** (bosses) arrive every 10 Lines and drop 2–3 weapons into the Pencil Case.
- **The Margin:** see your ring and spare weapons; tap a weapon, then a slot, to equip or swap. "Equip best" fills the ring automatically.
- **The Pencil Case:** buy weapon packs (Doodle, Fancy, Masterpiece), upgrade a weapon's rarity, and reroll boss loot before keeping it.

**Phase 3 (prestige and polish):**
- **Ink:** Eraser Spawn drop Ink, more at each 10-Line milestone. Deeper bosses also have more HP and roll rarer loot.
- **The Sketchbook:** 19 permanent upgrades in five groups (Combat, Survival, Economy, Luck, Meta), including a 7th ring slot. Tuning is in `balance.json` under `sketchbook`.
- **New Page:** flip back to Line 1 with a page-turn animation; Ink and upgrades carry over.
- **Blotters:** blue ranged Scribbles from Line 8 that keep their distance and throw ink blots.
- **Saving:** progress saves to the device every 15 seconds, on each Line, and when the app is paused or closed. Time away pays out shavings (up to 8 hours).
- The ring now starts with two common weapons, as in the design doc.

## Ideas for later

- More weapon types and special stats per rarity
- Sound effects and music
- **Settings menu** (a gear or tab), with:
  - Dark theme: a "night page" look, e.g. dark paper with light chalk-style ink
  - Sound and music mute/unmute (once there is audio)
  - Cloud save. Open question: where saves live. Options are Google Play Games
    Saved Games plus iCloud (free, but separate per platform, so no Android↔iPhone
    transfer) or our own server or a backend service (works across platforms, but
    needs accounts and has running costs)
- A tutorial for the first page
- Balance pass with real play sessions
