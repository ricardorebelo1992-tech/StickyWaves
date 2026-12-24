extends SceneTree
## Headless test for the Bookshop: it builds cleanly with nothing owned and with everything
## owned, and buying an outfit through Store makes it wearable.
## Run: godot --headless --fixed-fps 60 -s res://tests/bookshop_test.gd


class ErrorCounter extends Logger:
	var count := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, rationale: String,
			_editor_notify: bool, _error_type: int, _script_backtrace: Array[ScriptBacktrace]) -> void:
		count += 1
		print("  error: ", rationale)


var _failures := 0
var _frame := 0
var _errors := ErrorCounter.new()
var _store: Node
var _shop: Control


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_failures += 1


func _initialize() -> void:
	OS.add_logger(_errors)


func _build() -> void:
	_store = root.get_node("Store")
	_store.owned.clear()
	_store.equipped = {"outfit": "", "ink": "black"}
	print("Bookshop:")
	_shop = load("res://scripts/ui/bookshop_screen.gd").new()
	_shop.size = Vector2(640, 1100)
	root.add_child(_shop)
	_shop._rebuild_now()


func _labels(node: Node) -> String:
	var out := ""
	for c in node.find_children("*", "Label", true, false):
		out += (c as Label).text + "\n"
	for c in node.find_children("*", "Button", true, false):
		out += (c as Button).text + "\n"
	# The shop is drawn in pictures; each card's tooltip says in words what it shows.
	for c in node.find_children("*", "Control", true, false):
		if (c as Control).tooltip_text != "":
			out += (c as Control).tooltip_text + "\n"
	return out


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		_build()
	if _frame == 3:
		var text := _labels(_shop)
		_check(_shop.body.get_child_count() > 10, "builds with nothing owned")
		for want in ["Outfits", "Inks", "Studio", "Doodle Studio", "Supporter Pack", "Shop", "Free", "Tip the author", "€0.99", "Beat The Compass"]:
			_check(want in text, "shows \"%s\"" % want)
		_check(not "Coming soon" in text and not "Premium: free" in text, "the old placeholder is gone")
		if _store.test_mode():
			_check("Test build: everything here is free, no real money." in text, "test builds say nothing costs money")
		_check(_errors.count == 0, "no errors building it empty")
		# Buy an outfit: it becomes owned and wearable, and goes straight on.
		_check(not _store.owns("wizard_hat"), "the Wizard Hat starts unowned")
		_store.equip("outfit", "wizard_hat")
		_check(String(_store.equipped["outfit"]) == "", "an unowned outfit can't be worn")
		_store.buy("outfit_wizard_hat")
		_check(_store.owns("wizard_hat"), "buying the Wizard Hat makes it yours")
		_check(String(_store.equipped["outfit"]) == "wizard_hat", "a bought outfit goes straight on")
		_store.equip("outfit", "")
		_store.equip("outfit", "wizard_hat")
		_check(String(_store.equipped["outfit"]) == "wizard_hat", "a bought outfit can be worn again")
	if _frame == 6:
		_check("Owned" in _labels(_shop), "the shop now says Owned")
		# Own everything.
		for p: Dictionary in _store.data["products"]:
			_store.buy(String(p["id"]))
		for o: Dictionary in _store.data["outfits"]:
			_store.grant(String(o["id"]))
		_store.equip("ink", "gold")
		_store.equip("outfit", "golden_crown")
	if _frame == 9:
		var text := _labels(_shop)
		_check("Pro" in text, "Doodle Studio shows the Pro badge")
		_check(not "Beat " in text, "nothing left locked once everything is owned")
		_check(not "€0.99" in text, "every outfit says Owned")
		_check("Golden Crown" in text and "Gold Ink" in text, "supporter cosmetics are wearable")
		_check(_errors.count == 0, "no errors building it with everything owned")
		print("BOOKSHOP TEST ", "PASSED" if _failures == 0 else "FAILED")
		OS.remove_logger(_errors)
		_shop.queue_free()
		quit(0 if _failures == 0 else 1)
		return true
	return false
