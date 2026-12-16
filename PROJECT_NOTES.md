# StickWaves: Project Notes

The working memory for this project: what we decided, what's built, what's in
progress and what's next. Update it whenever any of that changes.
The full game design is in [StickWaves_GDD.md](StickWaves_GDD.md); how to run
and test the game is in [README.md](README.md).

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
| App name | **The Last Doodle** on the home screen; full title "StickWaves: The Last Doodle" in the game and on store pages | Home screens cut names off after about 12 characters |
| Android | Package `com.ricardo.stickwaves`, 64-bit ARM only, Android 7.0+, portrait, immersive | Covers practically every phone in use; smaller download |
| App icon | Doodle with a highlighter-glowing sword and a red scribble on notebook paper (`assets/icons/`) | Matches the game's look; adaptive layers for Android |

### In-game names

Wave = **Line**, gold = **shavings**, prestige currency = **Ink**, prestige reset = **New Page**,
prestige tree = **Sketchbook**, shop = **Pencil Case**, inventory = **Margin**,
miniboss = **Smudge**, boss = **Eraser Spawn**, ranged enemy = **Blotter**.

## Done

- **Phase 1, core game:** the Doodle, 6-slot weapon ring (sword, bow, staff), basic, fast and
  tanky Scribbles, the Line loop with shavings, erase-and-redraw on death (back 5 Lines), HUD and tabs.
- **Phase 2, weapons and loot:** Smudges (Line 5+) drop a weapon; Eraser Spawn every 10 Lines drop
  2–3; the Margin (equip and swap); the Pencil Case (packs, rarity upgrades, boss loot rerolls).
- **Phase 3, prestige and polish:** Ink from bosses, 19 Sketchbook upgrades, New Page with a
  page-turn animation, Blotters (Line 8+), saving and shavings for time away.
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

Known limits: `main.gd` calls `randomize()`, so the simulator's seed doesn't make runs repeatable;
compare several runs. The active bot shops simply, so real players should do a bit better.
Balance beyond Line 15 (Ink pacing, Sketchbook costs, when a New Page pays off) is not tuned yet.

## Android builds

Version 0.1.0 (build 1) was exported as a debug APK and sent for testing on a phone.

To rebuild (on a computer with Godot 4.6):
1. In Godot: Editor > Manage Export Templates > Download and Install.
2. Install Android Studio (for the Android SDK) and a JDK 17 or newer; set both paths in
   Editor Settings > Export > Android.
3. Project > Export > Android > Export Project, choose "Export With Debug", save `build/StickWaves.apk`.

The preset lives in `export_presets.cfg`. Keystores and passwords are never committed: Godot stores
them in `.godot/export_credentials.cfg`, which is ignored. Bump `version/code` and `version/name`
in the preset for each release.

For the Google Play Store (not set up yet):
- Create an **upload keystore** and keep it safe outside the repo; losing it blocks updates.
- Play needs an **AAB**, which means turning on "Use Gradle Build" in the preset
  (Project > Install Android Build Template first).
- Play currently requires a recent target SDK; check the requirement when publishing.

## To do

- **Settings menu:**
  - Dark theme ("night page")
  - Sound and music mute (once there is audio)
  - Cloud save. **Open question:** Google Play Games plus iCloud (free, but no Android↔iPhone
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
- **Sound and music:**
  - Background music: a calm loop (lo-fi or light acoustic, "doodling in class"), with a quieter
    or more tense variation on boss Lines
  - Stings: page flip for New Page, a dramatic cue when an Eraser Spawn arrives, a short cheer
    for a cleared Line, an eraser rub when the Doodle is erased
  - Everyday effects: pencil scratches for sword slashes, paper "thwip" for arrows, ink splats
    for kills and blots, a pencil-sharpener crank for buying, a highlighter squeak for upgrades
  - Separate music and effects volume/mute in the Settings menu
  - Sources: free CC0 packs (e.g. Kenney, freesound CC0) to start, commissioned music later
- Tutorial for the first page
- More weapon types; special stats per rarity
- Balance past Line 15 (Ink pacing, Sketchbook costs, when a New Page pays off)

## Working notes

- Branch: `claude/confident-gates-rqmgco`.
- Scripts that run with `-s` can't use `class_name` types or autoload names at compile time;
  load them by path (`load("res://...").new()`) and get autoloads with `root.get_node("GameState")`.
- Autoloads finish `_ready()` after a test's `_initialize()`, so set up game state on the first frame.
