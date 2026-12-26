class_name FieldGuideScreen
extends NotebookScreen
## The Field Guide: one entry per Scribble type. An entry fills in the first time you
## meet that Scribble (kept across every New Page) and counts how many you've beaten.
## Each entry is a picture card (see GuideCard). A switch at the top shows Achievements instead.
## Tap any card or row and a paper note explains it (InfoNote): phones have no hover tooltips.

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
		if page == "Achievements" and Sketchbook.unread_achievements and _page != page:
			b.add_child(NewDot.new()) # A red "!" on the switch: something was earned since you last looked.
	if _page == "Achievements":
		Sketchbook.unread_achievements = false
		_achievements()
	else:
		_scribbles()


func _achievements() -> void:
	var list: Array = Balance.data.get("achievements", [])
	body.add_child(explains(CountLine.new("tick", "%d / %d" % [Sketchbook.achieved.size(), list.size()],
		"Achievements earned. Each pays a little Ink.")))
	for a: Dictionary in list:
		body.add_child(explains(AchievementRow.new(a)))


func _scribbles() -> void:
	var ids := guide_ids()
	var found := ids.filter(func(id: String) -> bool: return Sketchbook.met.has(id)).size()
	body.add_child(explains(CountLine.new("scribble", "%d / %d" % [found, ids.size()], "Scribbles met. Entries stay across every page.")))
	# Picture cards three to a row; each boss breaks the row with a wide card of its own.
	var grid: GridContainer = null
	for id: String in ids:
		var card := explains(GuideCard.new(id)) as GuideCard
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


## The red "!" dot in a button's top-right corner (like the sticky tabs' badge).
class NewDot extends Control:
	func _init() -> void:
		name = "NewDot"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_TOP_RIGHT)
		position = Vector2(-34, 3)
		size = Vector2(28, 28)

	func _draw() -> void:
		Ink.disc(self, Vector2(14, 14), 13.0, Ink.HIT)
		Ink.circle(self, Vector2(14, 14), 13.0, Ink.DARK_INK, 2.0, 71, 0.4)
		Ink.text(self, Vector2(14, 23), "!", 22, Color.WHITE)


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
		have = goal if done else mini(Sketchbook.stat_value(a["stat"]), goal) # Earned stays full.
		tooltip_text = "%s\n%s" % [a["name"], a["desc"]]
		custom_minimum_size = Vector2(0, HEIGHT)
		mouse_filter = Control.MOUSE_FILTER_PASS
		var stat := String(a["stat"])
		if stat.begins_with("boss_with_") and Balance.data.get("friends", {}).has(stat.trim_prefix("boss_with_")):
			# The friend itself (the real Doodle Friend art, idling) in front of a beaten eraser.
			var f := DoodleFriend.new()
			f.friend_id = stat.trim_prefix("boss_with_")
			f.portrait = true
			f.position = Vector2(34, 66)
			f.scale = Vector2.ONE * 1.1
			add_child(f)

	## The picture's goal label: "×500", or "3·10" for a Book and Page.
	func goal_label() -> String:
		if String(def["stat"]) == "best_line":
			return "%d·%d" % [GameState.book_of(goal), GameState.page_of(goal)]
		if String(def["stat"]) == "gem_tier":
			return "" # The picture already shows the top tier.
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
			"gear_worn":
				# All four slots filled, each piece its own rarity.
				var cols := ["uncommon", "rare", "common", "epic"]
				for i in 4:
					var at := c + Vector2(-15 + 30 * (i % 2), -15 + 30 * (i / 2))
					GearPics.piece(self, String(Gear.slots()[i]), at, 30.0, Balance.rarity_color(cols[i]), 30 + i)
			"gear_epic_slots":
				# The same four slots, every piece Epic, glowing.
				Ink.glow_dot(self, c, 34.0, Balance.rarity_color("epic"), 0.6)
				for i in 4:
					var at := c + Vector2(-15 + 30 * (i % 2), -15 + 30 * (i / 2))
					GearPics.piece(self, String(Gear.slots()[i]), at, 30.0, Balance.rarity_color("epic"), 34 + i)
			"gear_legendary":
				# Three Epic helmets go into one glowing Legendary helmet.
				Ink.glow_dot(self, c + Vector2(0, -14), 28.0, Balance.rarity_color("legendary"), 1.0)
				GearPics.piece(self, "helmet", c + Vector2(0, -14), 38.0, Balance.rarity_color("legendary"), 41)
				for i in 3:
					GearPics.piece(self, "helmet", c + Vector2(-24 + 24 * i, 24), 22.0, Balance.rarity_color("epic"), 38 + i)
				for x: float in [-14.0, 14.0]:
					HintPics._up_arrow(self, c + Vector2(x, 8), 6.0, Pics.GREEN, 1.0)
			"daily_runs":
				_calendar(c, 50)
				HintPics._scribble(self, c + Vector2(0, 6), 12.0, 51, 0.0)
			"daily_best_days":
				_calendar(c, 52)
				HintPics._star_sticker(self, c + Vector2(0, 6), 15.0, 0.0)
			"goal_days":
				# The Daily Doodles sticky note, all three boxes ticked.
				var r := Rect2(c - Vector2(27, 27), Vector2(54, 54))
				draw_rect(r, Color("#fff3a6"))
				draw_colored_polygon(PackedVector2Array([r.end - Vector2(12, 0), r.end, r.end - Vector2(0, 12)]), Color("#e6d77f"))
				for i in 3:
					var box := Rect2(c + Vector2(-17, -20 + i * 15), Vector2(10, 10))
					Ink.stroke(self, PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end,
						Vector2(box.position.x, box.end.y), box.position]), Ink.DARK_INK, 1.6, 53 + i, 0.3)
					Ink.line(self, PackedVector2Array([box.position + Vector2(14, 5), box.position + Vector2(34, 5)]), Color("#2f9e57"), 4.0)
					Pics.tick(self, box.get_center() + Vector2(2, -2), 16.0, Ink.HIT, 56 + i)
			"extra_rings":
				# The Doodle's ring of six and a gold ring of three around it.
				Ink.circle(self, c, 16.0, Color(Ink.DARK_INK, 0.6), 2.0, 60, 0.4)
				Ink.circle(self, c, 31.0, Color("e8b52e"), 3.0, 61, 0.4)
				for i in 6:
					Ink.disc(self, c + Vector2.from_angle(TAU * i / 6.0) * 16.0, 4.0, Ink.DARK_INK)
				for i in 3:
					var at := c + Vector2.from_angle(TAU * i / 3.0 + 0.5) * 31.0
					Ink.disc(self, at, 6.0, Color("e8b52e"))
					Ink.circle(self, at, 6.0, Ink.DARK_INK, 1.6, 62 + i, 0.2)
				HintPics._doodle(self, c + Vector2(0, 8), 16.0, 0.0)
			"bucket_fills":
				# A tipped paint pail pouring into a Doodle's head.
				var paint := Color("#e0574f")
				Ink.disc(self, c + Vector2(10, 16), 15.0, paint)
				Ink.circle(self, c + Vector2(10, 16), 15.0, Ink.DARK_INK, 2.5, 65, 0.4)
				Ink.disc(self, c + Vector2(6, 12), 1.8, Ink.DARK_INK)
				Ink.disc(self, c + Vector2(14, 12), 1.8, Ink.DARK_INK)
				var tilt := Transform2D(-0.6, c + Vector2(-12, -14))
				var body := tilt * PackedVector2Array([Vector2(-12, -10), Vector2(10, -10), Vector2(7, 12), Vector2(-9, 12)])
				Ink.fill(self, PackedVector2Array([body[0], body[1], body[1].lerp(body[2], 0.35), body[0].lerp(body[3], 0.35)]), paint)
				Ink.stroke(self, PackedVector2Array([body[0], body[1], body[2], body[3], body[0]]), Ink.DARK_INK, 2.5, 66, 0.4)
				Ink.disc(self, c + Vector2(2, -6), 3.5, paint)
				Ink.disc(self, c + Vector2(6, 0), 2.5, paint)
			"template_doodles":
				# A starter card (a cat face) traced over in pencil.
				var r := Rect2(c - Vector2(24, 28), Vector2(48, 54))
				draw_rect(r, DoodleStudio.card())
				Ink.stroke(self, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]),
					Ink.DARK_INK, 2.0, 67, 0.3)
				var f := c + Vector2(0, 2)
				var face := PackedVector2Array()
				for v: Vector2 in [Vector2(-14, -4), Vector2(-12, -18), Vector2(-4, -10), Vector2(4, -10), Vector2(12, -18), Vector2(14, -4),
						Vector2(8, 12), Vector2(-8, 12), Vector2(-14, -4)]:
					face.append(f + v)
				HintPics._dashes(self, face[0], face[3], Color(Ink.DARK_INK, 0.35), 2.0, 4.0)
				Ink.stroke(self, face, Ink.PLAYER, 2.4, 68, 0.3)
				Ink.disc(self, f + Vector2(-5, -1), 2.0, Ink.DARK_INK)
				Ink.disc(self, f + Vector2(5, -1), 2.0, Ink.DARK_INK)
				Pics.pencil(self, c + Vector2(30, -26), c + Vector2(12, 0), 69, Ink.DARK_INK, 8.0)
			"volume_2":
				# Volume 2's book, its ink stain soaking through.
				VolumeChoice.draw_volume_2_book(self, Rect2(c - Vector2(22, 30), Vector2(44, 60)), 0.6)
			"met_v2":
				# The Other Side's three: a grey blot, a faded Echo and a backwards R, under the magnifier.
				Ink.disc(self, c + Vector2(-16, 10), 9.0, Color("#6e6e72"))
				Ink.disc(self, c + Vector2(-10, 4), 4.0, Color("#6e6e72"))
				HintPics._doodle(self, c + Vector2(2, 24), 30.0, 0.0, Color("#8a8a90", 0.6))
				draw_set_transform(c + Vector2(22, 14), 0.0, Vector2(-1, 1))
				draw_string(Ink.FONT, Vector2(-8, 0), "R", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("#4f4f58"))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				Ink.circle(self, c + Vector2(4, -10), 15.0, Ink.DARK_INK, 3.0, 72, 0.6)
				Ink.stroke(self, PackedVector2Array([c + Vector2(15, 1), c + Vector2(26, 12)]), Ink.DARK_INK, 5.0, 73, 0.3)
			"boss_the_mirror":
				# A tall mirror, cracked right across, with a little crown on top.
				var r := Rect2(c - Vector2(18, 26), Vector2(36, 54))
				draw_rect(r, Color("#cfd6de"))
				HintPics._doodle(self, c + Vector2(0, 20), 30.0, 0.0, Color("#7d7f88", 0.7))
				Ink.stroke(self, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]),
					Ink.DARK_INK, 3.0, 74, 0.4)
				Ink.stroke(self, PackedVector2Array([r.position + Vector2(4, 14), c + Vector2(-4, -4), c + Vector2(6, 2), c + Vector2(0, 12),
					r.end - Vector2(4, 8)]), Ink.DARK_INK, 2.0, 75, 0.3)
				Ink.stroke(self, PackedVector2Array([c + Vector2(-4, -4), r.position + Vector2(r.size.x - 6, 6)]), Ink.DARK_INK, 1.6, 76, 0.3)
				Pics.crown(self, c + Vector2(0, -32), 20.0, 77)
			"rush_clears":
				# The Boss Rush medal: the crowned skull.
				RushCard.medal(self, c, 56.0, 0.0, 78)
			"rush_fast":
				# A stopwatch, the crown on top of it.
				DailyCard.stopwatch(self, c + Vector2(0, 6), 22.0, 0.4, 79)
				Pics.crown(self, c + Vector2(0, -26), 22.0, 80)
			"rush_flawless":
				# A full heart in front of the skull, not a scratch on it.
				RushCard.skull(self, c + Vector2(14, -12), 30.0, 81)
				Pics.heart(self, c + Vector2(-4, 8), 40.0, Ink.HIT, 82)
				for v: Vector2 in [Vector2(-26, -12), Vector2(16, 22), Vector2(-20, 26)]:
					KitPics.sparkle(self, c + v, 5.0, Pics.GOLD)
			"boss_with_duck":
				_beaten_eraser(c)
			"boss_with_ghost":
				_beaten_eraser(c)
			"boss_with_compass":
				_beaten_eraser(c)
			"daily_streak":
				# Calendar sheets in a row, each one ticked.
				for i in 3:
					var at := c + Vector2(-18 + i * 18, -6 + i * 6)
					var r := Rect2(at - Vector2(15, 15), Vector2(30, 30))
					draw_rect(r, Pics.CREAM)
					draw_rect(Rect2(r.position, Vector2(r.size.x, 8)), Color("#e0574f"))
					Ink.stroke(self, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]),
						Ink.DARK_INK, 1.8, 85 + i, 0.3)
					Pics.tick(self, at + Vector2(0, 4), 16.0, Pics.GREEN, 88 + i)
			"sharpened":
				# The Sharpener, a weapon popping out of it.
				Pics.shaving(self, c + Vector2(-22, 20), 14.0, 0.4, 91)
				Pics.sharpener(self, c + Vector2(-4, 12), 40.0, 92)
				HintPics._sword(self, c + Vector2(16, -16), -0.8, 0.9, Balance.rarity_color("rare"))
			"sharpened_legendary":
				# The Sharpener, a glowing Legendary coming out.
				Ink.glow_dot(self, c + Vector2(14, -16), 26.0, Balance.rarity_color("legendary"), 1.0)
				Pics.sharpener(self, c + Vector2(-6, 14), 40.0, 93)
				HintPics._sword(self, c + Vector2(16, -16), -0.8, 1.1, Balance.rarity_color("legendary"))
			"full_kit":
				# A sword with every sticker spot and gem socket filled.
				Ink.glow_dot(self, c, 30.0, Balance.rarity_color("epic"), 0.5)
				HintPics._sword(self, c + Vector2(2, 2), -0.8, 1.2, Balance.rarity_color("epic"))
				var cols := [Color("#e0574f"), Color("#4fa3e0"), Color("#f0c33c")]
				for i in 3:
					var at := c + Vector2.from_angle(PI * 0.75 + i * 0.75) * 30.0
					Ink.disc(self, at, 7.0, cols[i])
					Ink.circle(self, at, 7.0, Ink.DARK_INK, 1.6, 94 + i, 0.2)
				for i in 2:
					var at := c + Vector2.from_angle(-PI * 0.4 + i * 0.75) * 30.0
					KitPics.diamond(self, at, 8.0, Color("#9b4fd0") if i == 0 else Color("#e0384a"), Ink.DARK_INK, false)
			"gem_tier":
				# Three gems merge up into one Radiant gem, shining.
				Ink.glow_dot(self, c + Vector2(0, -12), 30.0, Color("#ffe27a"), 1.0)
				HintPics._gem_shape(self, c + Vector2(0, -12), 20.0, Color("#e0384a"), 97)
				for v: Vector2 in [Vector2(-24, -26), Vector2(24, -22), Vector2(0, -38)]:
					KitPics.sparkle(self, c + v, 5.0, Pics.GOLD)
				for i in 3:
					HintPics._gem_shape(self, c + Vector2(-22 + 22 * i, 26), 8.0, Color("#e0384a"), 98 + i)
				for x: float in [-11.0, 11.0]:
					HintPics._up_arrow(self, c + Vector2(x, 14), 5.0, Pics.GREEN, 1.0)
			_:
				Ink.circle(self, c, 20.0, Ink.DARK_INK, 3.0, 28, 0.6)

	## A boss's eraser, crossed out in red; the friend stands in front of it (a DoodleFriend child).
	func _beaten_eraser(c: Vector2) -> void:
		HintPics._eraser(self, c + Vector2(12, -14), 0.5)
		Ink.stroke(self, PackedVector2Array([c + Vector2(-2, -28), c + Vector2(26, 0)]), Ink.HIT, 3.0, 83, 0.3)
		Ink.stroke(self, PackedVector2Array([c + Vector2(26, -28), c + Vector2(-2, 0)]), Ink.HIT, 3.0, 84, 0.3)

	## A tear-off calendar sheet (the Daily Page), the red band on top.
	func _calendar(c: Vector2, seed_v: int) -> void:
		var r := Rect2(c - Vector2(27, 26), Vector2(54, 54))
		draw_rect(r, Pics.CREAM)
		draw_rect(Rect2(r.position, Vector2(r.size.x, 14)), Color("#e0574f"))
		Ink.stroke(self, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]),
			Ink.DARK_INK, 2.0, seed_v, 0.4)
		for x: float in [-13.0, 13.0]:
			Ink.disc(self, c + Vector2(x, -25), 4.0, Color.WHITE)
			Ink.circle(self, c + Vector2(x, -25), 4.0, Ink.DARK_INK, 1.6, seed_v + 2, 0.2)
