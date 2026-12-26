extends SceneTree
## Counts never wrap round to negative: endless Last Page rewards grow exponentially (a save at
## Book 103 showed -5654.3Q shavings). Shavings, Ink, stats and prices stop at SaveFile.MAX_COUNT.
## Run: godot --headless --fixed-fps 60 -s res://tests/overflow_test.gd

var _failures := 0


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_failures += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var gs := root.get_node("GameState")
	var sb := root.get_node("Sketchbook")
	var cap := SaveFile.MAX_COUNT
	_check(SaveFile.count(1e30) == cap and SaveFile.count(-1e30) == -cap, "huge floats clamp")
	_check(SaveFile.count(NAN) == 0 and SaveFile.count(12.9) == 12, "NaN is 0, fractions round down")
	_check(SaveFile.add(cap, cap) == cap and SaveFile.add(-cap, -cap) == -cap, "adding clamps")
	_check(SaveFile.add(5, -3) == 2, "ordinary sums unchanged")

	print("Shavings on a very late Last Page")
	gs.shavings = 0
	var got: int = gs.earn_shavings(gs.line_reward(1030) * 50.0)
	_check(got == cap and gs.shavings == cap, "a reward past int64 pays the cap (%d)" % gs.shavings)
	gs.earn_shavings(gs.line_reward(1030))
	gs.add_shavings(cap)
	_check(gs.shavings == cap, "more on top stays at the cap, never negative")
	_check(gs.spend(1000) and gs.shavings == cap - 1000, "spending still works")
	_check(gs.sharpener_price(300) > 0, "Sharpener price stays positive")
	gs.from_dict({"line": 1, "shavings": 9.1e18})
	_check(gs.shavings == cap, "a saved number past the cap loads as the cap")

	print("Ink, stats and New Edition Ink")
	sb.ink = cap - 1
	sb.add_ink(cap)
	_check(sb.ink == cap, "Ink stops at the cap")
	sb.bump("kills", cap)
	sb.bump("kills", cap)
	_check(int(sb.stats["kills"]) == cap, "a stat stops at the cap")
	gs.page_best = 1000000
	gs.edition_from = 1
	_check(gs.new_page_ink() > 0, "New Edition Ink on a huge page stays positive")
	_check(sb.boss_ink(1000000) > 0, "boss Ink stays positive")

	print("PASSED" if _failures == 0 else "FAILED (%d)" % _failures)
	quit(1 if _failures else 0)
