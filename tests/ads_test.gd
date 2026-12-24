extends SceneTree
## Rewarded ads in headless runs: no card, the reward is given straight away; the daily cap
## (5) and each reward's own "per_day" (daily_chest: 1) hold.

var _failed := false


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed = true
		push_error("FAIL: " + what)
		print("FAIL: ", what)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var ads: Node = root.get_node("Ads")
	var store: Node = root.get_node("Store")
	ads.counts = {}
	ads.day = ""
	_check(ads.test_mode(), "test mode until AdMob is wired")
	_check(int(store.data["ads"]["daily_cap"]) == 5, "daily cap is 5")
	_check(int(store.data["ads"]["rewards"]["daily_chest"]["per_day"]) == 1, "daily_chest per_day is 1")
	_check(ads.left_today() == 5, "5 left at the start of the day")
	_check(not ads.is_showing(), "nothing showing")
	var got: Array = []
	var heard: Array = []
	ads.watched.connect(func(id: String) -> void: heard.append(id))
	ads.show_rewarded("daily_chest", func(ok: bool) -> void: got.append(ok))
	_check(got == [true], "headless show_rewarded calls on_done(true) at once")
	_check(heard == ["daily_chest"], "watched emitted")
	_check(not ads.is_showing(), "not showing after a headless ad")
	_check(ads.left_today() == 4, "count went up")
	_check(not ads.can_show("daily_chest"), "daily_chest only once a day")
	got.clear()
	ads.show_rewarded("daily_chest", func(ok: bool) -> void: got.append(ok))
	_check(got == [false], "second daily_chest refused")
	_check(ads.left_today() == 4, "refused ad not counted")
	for i in 4:
		_check(ads.can_show("offline_double"), "offline_double allowed #%d" % i)
		ads.show_rewarded("offline_double", func(ok: bool) -> void: got.append(ok))
	_check(got == [false, true, true, true, true], "four more ads rewarded")
	_check(ads.left_today() == 0, "cap reached")
	_check(int(ads.counts["_all"]) == 5, "5 counted today")
	_check(not ads.can_show("offline_double"), "capped at 5")
	got.clear()
	ads.show_rewarded("offline_double", func(ok: bool) -> void: got.append(ok))
	_check(got == [false], "sixth ad refused")
	_check(int(ads.counts["_all"]) == 5, "still 5")
	# A new day resets the counts.
	ads.day = "1999-01-01"
	_check(ads.left_today() == 5, "new day resets")
	print("ads_test PASSED" if not _failed else "ads_test FAILED")
	quit(1 if _failed else 0)
