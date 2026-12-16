# StickWaves: The Last Doodle

A mobile idle game about a stick figure doodled in the margin of a notebook,
surviving endless waves of scribbles with a ring of orbiting weapons.
See [StickWaves_GDD.md](StickWaves_GDD.md) for the full design.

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
| `scripts/autoload/` | `Balance` (reads balance.json) and `GameState` (Line, shavings, HP, weapons) |
| `tests/` | Headless tests: a 90-second play-through, plus the shop, equipping and a boss fight |

## Testing

```bash
godot --headless --fixed-fps 60 -s res://tests/smoke_test.gd
godot --headless --fixed-fps 60 -s res://tests/economy_test.gd
```

## Status

**Phase 1 (core game):** the Doodle, a 6-slot weapon ring with sword, bow and staff,
Scribbles of three types (basic, fast, tanky) walking in from the page edges, the Line
loop with shavings, and erase-and-redraw on death (back 5 Lines).

**Phase 2 (weapons and loot):**
- **Smudges** (minibosses) can appear from Line 5 and drop one weapon.
- **Eraser Spawn** (bosses) arrive every 10 Lines and drop 2–3 weapons into the Pencil Case.
- **The Margin:** see your ring and spare weapons; tap a weapon, then a slot, to equip or swap. "Equip best" fills the ring automatically.
- **The Pencil Case:** buy weapon packs (Doodle, Fancy, Masterpiece), upgrade a weapon's rarity, and reroll boss loot before keeping it.

**Next, Phase 3:** Ink, New Page (prestige) and the Sketchbook, ranged Scribbles, and saving progress.
