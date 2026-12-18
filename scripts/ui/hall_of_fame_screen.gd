class_name HallOfFameScreen
extends NotebookScreen
## Hall of Fame: your own records, then the furthest pages other players have reached
## (from Firestore through CloudSave), with your place among them.

const REFRESH_SECONDS := 60.0 ## Ask the cloud again at most this often.

var _board: Dictionary = {} ## The last answer from CloudSave.fetch_hall_of_fame().
var _fetched_at := -1000.0
var _loading := false


func _init() -> void:
	super("Hall of Fame")
	GameState.line_changed.connect(func(_l: int) -> void: mark_dirty())
	CloudSave.status_changed.connect(func() -> void:
		mark_dirty()
		if is_visible_in_tree():
			_refresh())
	visibility_changed.connect(func() -> void: if visible: _refresh())


func rebuild() -> void:
	add_section("Your best")
	var best := maxi(Sketchbook.best_line_ever, GameState.best_line)
	var rows := [
		["Furthest page", "%s (page %d)" % [GameState.page_words(best), best]],
		["Now", "%s · %s" % [GameState.edition_name(Sketchbook.pages), GameState.page_words(GameState.line)]],
		["Editions finished", str(Sketchbook.pages - 1)],
		["Scribbles erased", str(Sketchbook.stat_value("kills"))],
	]
	for r in rows:
		_row(String(r[0]), String(r[1]))
	add_section("Other Doodlers")
	_others()


func _others() -> void:
	if not CloudSave.is_configured():
		add_note("Soon you'll see how far other players' Doodles got, and where you rank.", 0.7)
		return
	if CloudSave.state != CloudSave.State.READY:
		add_note("Connecting to the Hall of Fame…" if CloudSave.state == CloudSave.State.SIGNING_IN
			else "Can't reach the Hall of Fame right now.", 0.7)
		return
	if _board.is_empty():
		add_note("Opening the Hall of Fame…", 0.7)
		return
	if _board.has("error"):
		add_note("Can't load the Hall of Fame right now.", 0.7)
		body.add_child(make_button("Try again", func() -> void: _refresh(true)))
		return
	var top: Array = _board.get("top", [])
	if top.is_empty():
		add_note("No one's here yet. Keep doodling!", 0.7)
	var me_listed := false
	for i in top.size():
		var e: Dictionary = top[i]
		var mine := String(e["uid"]) == CloudSave.uid
		me_listed = me_listed or mine
		var l := _row("%d. %s%s" % [i + 1, e["name"], "  (you)" if mine else ""],
			GameState.page_words(int(e["best_line"])))
		if mine:
			l.add_theme_color_override("font_color", Color("#d0452f"))
	var rank := int(_board.get("rank", 0))
	if not Settings.hall_of_fame:
		add_note("You're hidden from the Hall of Fame (Settings → Saving).", 0.6)
	elif rank > 0 and not me_listed:
		add_note("You: %s, around place %d." % [GameState.page_words(maxi(Sketchbook.best_line_ever, GameState.best_line)), rank], 0.8)
	else:
		add_note("You show up as %s." % CloudSave.guest_name(CloudSave.uid), 0.6)


## A name on the left and a value on the right; returns the name label.
func _row(name_text: String, value_text: String) -> Label:
	var row := HBoxContainer.new()
	var name_l := Label.new()
	name_l.text = name_text
	name_l.add_theme_font_size_override("font_size", 28)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(name_l)
	var value := Label.new()
	value.text = value_text
	value.add_theme_font_size_override("font_size", 28)
	row.add_child(value)
	body.add_child(row)
	return name_l


## Asks the cloud for the board (not more than once a minute unless forced).
func _refresh(force := false) -> void:
	if _loading or CloudSave.state != CloudSave.State.READY:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if not force and now - _fetched_at < REFRESH_SECONDS:
		return
	_loading = true
	await CloudSave.post_score() # so your own row is current
	_board = await CloudSave.fetch_hall_of_fame()
	_fetched_at = now
	_loading = false
	mark_dirty()
