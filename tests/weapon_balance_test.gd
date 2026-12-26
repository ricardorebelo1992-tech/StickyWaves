extends "res://tests/weapon_dps_sim.gd"
## Headless test for the weapon balance: every weapon type, as a ring of 6 Rares, runs the DPS sim
## (tests/weapon_dps_sim.gd, short scenes) against each Book band's crowd and its range-keeping
## boss. No weapon may fall far below the median weapon, and every one has to hurt every boss.
## Run: godot --headless --fixed-fps 60 -s res://tests/weapon_balance_test.gd

const MIN_BAND := 0.5 ## A weapon's band score (crowd and boss, each vs the median) must reach this.
const MIN_BOSS := 0.25 ## ...and on its own it must still do this share of the median weapon to a boss.

var _failures := 0


func _init_args() -> void:
	seconds = 4.0
	verbose = false


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_failures += 1


func on_finished() -> void:
	var rel := relative()
	print("Every weapon keeps up with the median one, in every Book band:")
	for t: String in results:
		for band: String in BANDS:
			var crowd := float(rel[t][band + "_crowd"])
			var boss := float(rel[t][band + "_boss"])
			var score := (crowd + boss) * 0.5
			if score < MIN_BAND or boss < MIN_BOSS:
				_check(false, "%s %s: crowd %.2f, boss %.2f of the median" % [t, band, crowd, boss])
	_check(_failures == 0, "all %d weapons reach %d%% of the median in each band, and %d%% on bosses" % [
		results.size(), int(MIN_BAND * 100), int(MIN_BOSS * 100)])
	print("Short-range weapons reach a boss that keeps its distance:")
	for t in ["sword", "ruler_blade", "paper_cutter", "mouse_trap", "glue_puddle", "anchor"]:
		if results.has(t):
			_check(float(results[t]["late_boss"]) > 0.0, "%s hurts the late boss" % t)
	print("TESTS ", "PASSED" if _failures == 0 else "FAILED (%d)" % _failures)
	quit(0 if _failures == 0 else 1)
