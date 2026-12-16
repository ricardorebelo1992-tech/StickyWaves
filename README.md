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
| `scripts/combat/` | Weapon ring, arrows and staff orbs, ink effects (splats, slashes, blasts) |
| `scripts/world/` | The notebook page background and the battlefield (Line loop, spawning, targeting) |
| `scripts/ui/` | HUD and the bottom tabs: Page, Margin, Pencil Case, Sketchbook |
| `scripts/autoload/` | `Balance` (reads balance.json) and `GameState` (Line, shavings, HP, weapons) |
| `tests/smoke_test.gd` | Headless test that plays 90 seconds and checks Lines get cleared |

## Testing

```bash
godot --headless --fixed-fps 60 -s res://tests/smoke_test.gd
```

## Status

Phase 1 (core game) is playable: the Doodle, a 6-slot weapon ring with sword, bow and
staff, Scribbles of three types (basic, fast, tanky) walking in from the page edges,
the Line loop with shavings, and erase-and-redraw on death (back 5 Lines).
The Margin, Pencil Case and Sketchbook screens are placeholders until Phases 2 and 3.
