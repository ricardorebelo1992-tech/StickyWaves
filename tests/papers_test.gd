extends SceneTree
## Headless test for favourite papers (Bookshop → Paper): every Book's paper is earned by beating
## that Book, the extra cosmetic papers by their achievement; nothing is sold; the choice is saved
## and loaded; the notebook screens show it behind their pages; the Bookshop's picker works.
## Run: godot --headless --fixed-fps 60 -s res://tests/papers_test.gd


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
var _sb: Node
var _shop: Control


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_failures += 1


func _initialize() -> void:
	OS.add_logger(_errors)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		_store = root.get_node("Store")
		_sb = root.get_node("Sketchbook")
		_store.reset_for_tests()
		_sb.best_line_ever = 1
		_sb.achieved = []
		print("Papers:")
		_data_checks()
		_shop = load("res://scripts/ui/bookshop_screen.gd").new()
		_shop.size = Vector2(640, 1100)
		root.add_child(_shop)
		_shop._rebuild_now()
	if _frame == 3:
		_picker_checks()
	if _frame == 6:
		_backdrop_checks()
		_check(_errors.count == 0, "no errors")
		print("PAPERS TEST ", "PASSED" if _failures == 0 else "FAILED")
		return true
	return false


func _data_checks() -> void:
	var papers: Array[Dictionary] = _store.papers()
	var worlds: Array = root.get_node("Balance").data["worlds"]
	var extra := 0
	for e in papers:
		if not e.has("from_line"):
			extra += 1
			_check(String(e.get("achievement", "")) != "", "%s is earned by an achievement" % e["id"])
			_check(load("res://scripts/world/book_theme.gd").DRAWERS.has(String(e["theme"]["paper"]["drawer"])), "%s has a drawer" % e["id"])
		_check(not e.has("product") and String(e.get("source", "")) != "shop", "%s is never sold" % e["id"])
	_check(extra == 3, "3 extra cosmetic papers (%d)" % extra)
	_check(papers.size() == worlds.size() + 3, "one paper per Book plus the extras")
	# Nothing is owned at the start; a paper you don't own can't be chosen.
	_check(not _store.owns("paper_notebook") and not _store.owns("paper_dotgrid"), "nothing earned at the start")
	_store.equip("paper", "paper_notebook")
	_check(_store.paper_style() == "", "an unearned paper can't be chosen")
	# Beating Book 1 (reaching Book 2) earns its paper; Book 2's waits.
	_sb.best_line_ever = 10
	_check(not _store.owns("paper_notebook"), "Page 10 isn't beaten yet")
	_sb.best_line_ever = 11
	_check(_store.owns("paper_notebook") and not _store.owns("paper_graph"), "beating Book 1 earns the notebook paper only")
	_store.equip("paper", "paper_notebook")
	_check(_store.paper_style() == "paper_notebook", "an earned Book paper is chosen")
	_check(String(_store.paper_theme("paper_notebook").get("name", "")) == "Lined notebook", "it draws with the Book's theme")
	_sb.achieved = ["kills_5000"]
	_check(_store.owns("paper_kraft") and not _store.owns("paper_watercolor"), "an achievement earns its extra paper")
	_store.equip("paper", "paper_kraft")
	_check(_store.paper_style() == "paper_kraft" and _store.paper_theme("paper_kraft")["paper"]["drawer"] == "kraft", "an extra paper is chosen")
	_store.equip("paper", "made_up")
	_check(_store.paper_style() == "paper_kraft", "unknown ids are refused")
	_store.equip("paper", "")
	_check(_store.paper_style() == "", "back to the plain page")
	# Save and load.
	_store.equip("paper", "paper_kraft")
	var saved := {"owned": _store.owned.duplicate(), "equipped": _store.equipped.duplicate()}
	var json: Variant = JSON.parse_string(JSON.stringify(saved))
	_store.reset_for_tests()
	_check(_store.paper_style() == "", "a fresh till has the plain page")
	_store.apply_save(json)
	_check(_store.paper_style() == "paper_kraft", "the chosen paper survives save + load")
	_store.reset_for_tests()
	_sb.achieved = []
	_store.apply_save(json)
	_check(_store.paper_style() == "", "a saved paper no longer earned loads as the plain page")
	_store.apply_save({"equipped": {"paper": 42}})
	_check(_store.paper_style() == "", "broken paper data is ignored")
	_store.reset_for_tests()
	_store.apply_save({"owned": [], "equipped": {"head": ""}})
	_check(_store.paper_style() == "", "old saves without a paper get the plain page")
	_sb.achieved = ["kills_5000"]


func _cards() -> Array[Node]:
	return _shop.get_tree().get_nodes_in_group("paper_card")


func _picker_checks() -> void:
	var cards := _cards()
	_check(cards.size() == _store.papers().size() + 1, "the picker has a swatch per paper plus the plain page (%d)" % cards.size())
	var notebook: Button = null
	var graph: Button = null
	for c: Button in cards:
		_check(c.text == "", "swatches have no text")
		if c.get_meta("paper") == "paper_notebook":
			notebook = c
		if c.get_meta("paper") == "paper_graph":
			graph = c
	_check(notebook != null and not notebook.disabled, "an earned paper's swatch can be tapped")
	_check(graph != null and graph.disabled, "an unearned paper's swatch is locked")
	_check("Beat Book 2" in graph.tooltip_text, "a locked Book paper says which Book to beat")
	notebook.pressed.emit()
	_check(_store.paper_style() == "paper_notebook", "tapping a swatch picks that paper")


func _backdrop_checks() -> void:
	var bd_script: GDScript = load("res://scripts/ui/paper_backdrop.gd")
	var bd: Control = null
	for c in _shop.find_children("*", "Control", true, false):
		if c.get_script() == bd_script:
			bd = c
	_check(bd.visible and String(bd.theme_dict.get("name", "")) == "Lined notebook", "the screen's page shows the chosen paper")
	_check(bd.size.x > _shop.size.x - 2.0 and bd.size.y > _shop.size.y - 2.0, "it covers the whole panel (%s)" % bd.size)
	var o: PackedVector2Array = bd_script.outline(bd.size)
	_check(o[0] == Vector2(3, 3), "it stays inside the page's edge")
	_check(is_equal_approx(o[1].y - o[1].x, o[2].y - o[2].x), "the cut corner runs along the fold")
	_store.equip("paper", "")
	_check(not bd.visible, "the plain page hides it")
