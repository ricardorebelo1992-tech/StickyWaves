class_name SketchbookScreen
extends NotebookScreen
## The Sketchbook: spend Ink on permanent upgrades, and start a New Edition (the prestige reset).

signal new_page_requested

const CATEGORIES := ["Combat", "Survival", "Economy", "Luck", "Meta"]

var _confirming := false


func _init() -> void:
	super("The Sketchbook")
	Sketchbook.ink_changed.connect(func(_i: int) -> void: mark_dirty())
	Sketchbook.ranks_changed.connect(mark_dirty)
	GameState.line_changed.connect(func(_l: int) -> void: mark_dirty())
	GameState.page_started.connect(mark_dirty)


func rebuild() -> void:
	add_note("You have %d Ink. Beat a boss (the last page of every Book) or start a New Edition for more.\nUpgrades last forever, across every Edition." % Sketchbook.ink, 1.0)

	add_section("New Edition")
	var payout := GameState.new_page_ink()
	var min_line := int(Balance.section("new_page")["min_line"])
	add_note("You're on the %s. Furthest in this Edition: %s (best ever: %s).\nA New Edition starts again from Book 1, Page 1: it resets shavings and weapons, but keeps your Ink and upgrades. %s" % [
		GameState.edition_name(Sketchbook.pages), GameState.page_words(GameState.page_best), GameState.page_words(Sketchbook.best_line_ever),
		"The further this Edition gets, the more Ink the new one pays." if payout > 0 else "Reach %s in this Edition and a New Edition pays Ink." % GameState.page_words(min_line)])
	var label := "Start a New Edition" + (": +%d Ink" % payout if payout > 0 else "")
	var flip := make_button("Tap again to start it" if _confirming else label, _on_flip)
	if _confirming:
		flip.add_theme_color_override("font_color", Ink.HIT)
	body.add_child(flip)

	for cat: String in CATEGORIES:
		add_section(cat)
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 10)
		body.add_child(grid)
		for e: Dictionary in Sketchbook.entries():
			if e["category"] == cat:
				var card := SketchCard.new(e["id"])
				card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				grid.add_child(card)


func _on_flip() -> void:
	if not _confirming:
		_confirming = true
		mark_dirty()
		get_tree().create_timer(3.0).timeout.connect(func() -> void:
			if _confirming:
				_confirming = false
				mark_dirty())
		return
	_confirming = false
	mark_dirty()
	new_page_requested.emit()
