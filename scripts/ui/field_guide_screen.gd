class_name FieldGuideScreen
extends NotebookScreen
## The Field Guide: one entry per Scribble type. An entry fills in the first time you
## meet that Scribble (kept across every New Page) and counts how many you've beaten.
## Each entry is a picture card (see GuideCard). A switch at the top shows Achievements instead.

var _page := "Scribbles"


func _init() -> void:
	super("Field Guide")
	Sketchbook.met_changed.connect(mark_dirty)
	Sketchbook.achievements_changed.connect(mark_dirty)


func rebuild() -> void:
	var switch := HBoxContainer.new()
	switch.add_theme_constant_override("separation", 10)
	body.add_child(switch)
	for page: String in ["Scribbles", "Achievements"]:
		var b := make_button(page, func() -> void:
			_page = page
			mark_dirty())
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.toggle_mode = true
		b.button_pressed = page == _page
		switch.add_child(b)
	if _page == "Achievements":
		_achievements()
	else:
		_scribbles()


func _achievements() -> void:
	var list: Array = Balance.data.get("achievements", [])
	body.add_child(CountLine.new("tick", "%d / %d" % [Sketchbook.achieved.size(), list.size()],
		"Achievements earned. Each pays a little Ink."))
	for a: Dictionary in list:
		body.add_child(AchievementRow.new(a))


func _scribbles() -> void:
	var ids := guide_ids()
	var found := ids.filter(func(id: String) -> bool: return Sketchbook.met.has(id)).size()
	body.add_child(CountLine.new("scribble", "%d / %d" % [found, ids.size()], "Scribbles met. Entries stay across every page."))
	# Picture cards three to a row; each boss breaks the row with a wide card of its own.
	var grid: GridContainer = null
	for id: String in ids:
		var card := GuideCard.new(id)
		if card.boss:
			body.add_child(card)
			grid = null
			continue
		if grid == null:
			grid = add_grid()
		grid.add_child(card)


## Every Scribble with a Field Guide entry, in guide order.
static func guide_ids() -> Array:
	var ids: Array = []
	for id: String in Balance.data["enemies"]:
		if Balance.enemy(id).has("guide_order"):
			ids.append(id)
	ids.sort_custom(func(a: String, b: String) -> bool:
		return int(Balance.enemy(a)["guide_order"]) < int(Balance.enemy(b)["guide_order"]))
	return ids


## A count with a little picture in front: a Scribble for "met", a tick stamp for "earned".
class CountLine extends Control:
	var _icon := ""
	var _text := ""

	func _init(icon: String, text: String, tip: String) -> void:
		_icon = icon
		_text = text
		tooltip_text = tip
		custom_minimum_size = Vector2(0, 50)
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _draw() -> void:
		var c := Vector2(24, size.y * 0.5)
		if _icon == "scribble":
			HintPics._scribble(self, c, 18.0, 5, 0.0)
		else:
			Pics.tick_stamp(self, c, 19.0, 5)
		draw_string(Ink.FONT, Vector2(54, c.y + 12), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Ink.PLAYER)


## One achievement, drawn: what it counts as a picture with the goal on it (a Scribble ×500, a
## book at Book 3 · Page 10, an eraser ×10...), its name, the Ink it pays, and a pencil bar of
## how far along you are. Done ones get a green tick stamp. The sentence is in the tooltip.
class AchievementRow extends Control:
	const HEIGHT := 96.0
	var def: Dictionary
	var done := false
	var have := 0
	var goal := 1

	func _init(a: Dictionary) -> void:
		def = a
		done = a["id"] in Sketchbook.achieved
		goal = maxi(1, int(a["goal"]))
		have = mini(Sketchbook.stat_value(a["stat"]), goal)
		tooltip_text = "%s\n%s" % [a["name"], a["desc"]]
		custom_minimum_size = Vector2(0, HEIGHT)
		mouse_filter = Control.MOUSE_FILTER_PASS

	## The picture's goal label: "×500", or "3·10" for a Book and Page.
	func goal_label() -> String:
		if String(def["stat"]) == "best_line":
			return "%d·%d" % [GameState.book_of(goal), GameState.page_of(goal)]
		return "×%s" % Pics.group(goal) if goal > 1 else ""

	func _draw() -> void:
		var ink := Ink.PLAYER
		var dim := 1.0 if done else 0.75
		var c := Vector2(40, 40)
		_picture(String(def["stat"]), c)
		var gl := goal_label()
		if gl != "":
			var fs := 22
			var w := Ink.FONT.get_string_size(gl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var at := Vector2(c.x - w * 0.5, c.y + 48)
			draw_string_outline(Ink.FONT, at, gl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Ink.PAPER)
			draw_string(Ink.FONT, at, gl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
		if done:
			Pics.tick_stamp(self, c + Vector2(26, -22), 15.0, 9)
		var x := 96.0
		draw_string(Ink.FONT, Vector2(x, 34), String(def["name"]), HORIZONTAL_ALIGNMENT_LEFT, size.x - x - 90, 28, Color(ink, dim))
		# The Ink it pays, on the right.
		var pay := "+%d" % int(def["ink"])
		var pw := Ink.FONT.get_string_size(pay, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
		draw_string(Ink.FONT, Vector2(size.x - pw - 4, 34), pay, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(ink, dim))
		Pics.ink_drop(self, Vector2(size.x - pw - 22, 24), 24.0, 4, Color(Pics.ink_blue(), dim))
		# A pencil bar and the count.
		var count := "%s / %s" % [Pics.group(have), Pics.group(goal)]
		var cw := Ink.FONT.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		var bar := Rect2(Vector2(x, 52), Vector2(size.x - x - cw - 18, 16))
		draw_rect(bar, Color(ink, 0.08))
		var k := float(have) / goal
		if k > 0.0:
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, bar.size.y)), Color(Pics.GREEN if done else Color("e8b52e"), 0.85))
		Ink.stroke(self, PackedVector2Array([bar.position, Vector2(bar.end.x, bar.position.y), bar.end,
			Vector2(bar.position.x, bar.end.y), bar.position]), Color(ink, 0.7), 2.0, 13, 0.4)
		draw_string(Ink.FONT, Vector2(bar.end.x + 10, bar.end.y), count, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(ink, 0.65))
		draw_line(Vector2(0, size.y - 2), Vector2(size.x, size.y - 2), Color(ink, 0.12), 1.5)

	## What the achievement counts, as a little picture.
	func _picture(stat: String, c: Vector2) -> void:
		match stat:
			"kills":
				HintPics._scribble(self, c, 24.0, 21, 0.0)
			"best_line":
				HintPics._book(self, c, 52.0, Color("7fb4e6"), 22)
			"bosses":
				HintPics._eraser(self, c, 0.95)
			"pages":
				HintPics._book(self, c + Vector2(-6, 2), 44.0, Color("c9a46a"), 23)
				HintPics._book(self, c + Vector2(8, -4), 44.0, Color("7fb4e6"), 24)
			"met":
				HintPics._scribble(self, c + Vector2(-8, 4), 16.0, 25, 0.0)
				Ink.circle(self, c + Vector2(6, -6), 17.0, Ink.DARK_INK, 3.0, 26, 0.6)
				Ink.stroke(self, PackedVector2Array([c + Vector2(18, 6), c + Vector2(30, 18)]), Ink.DARK_INK, 5.0, 27, 0.3)
			"legendary":
				Ink.glow_dot(self, c, 30.0, Balance.rarity_color("legendary"), 1.0)
				HintPics._sword(self, c + Vector2(2, 2), -0.8, 1.3, Balance.rarity_color("legendary"))
			"erased":
				HintPics._doodle(self, c + Vector2(-8, 24), 44.0, 0.0, Color(Ink.DARK_INK, 0.5))
				HintPics._eraser(self, c + Vector2(10, -8), 0.6)
			_:
				Ink.circle(self, c, 20.0, Ink.DARK_INK, 3.0, 28, 0.6)
