class_name BookshopScreen
extends NotebookScreen
## The Bookshop, as a picture shop: the Doodle in a mirror wearing the current mix, the wardrobe
## (everything owned, one row per slot: head, body, legs, each card showing that part of the
## Doodle wearing the piece; tap to put on, tap again to take off), inks as paint blobs, today's
## showcase (10 picture cards, sets with a "3 in 1" badge, a small clock for the hours until it
## changes), a gift box for the Supporter Pack, a coffee cup for the tip. Prices hang on paper
## tags, owned things get a green tick stamp, and outfits won from bosses show as a padlocked
## silhouette with the boss beside it. Ring styles and weapon trails get picture cards with a
## little ring spinning in that style (tap to wear, tap a worn trail to take it off). Looks only: nothing here makes the Doodle stronger, and
## ads are never forced. Buying goes through Store; the screen refreshes on its signals. Every
## card's tooltip says in words what the picture shows.

signal studio_requested

const CHEST_PATH := "res://scripts/ui/daily_chest_button.gd"
const GOLD := Color("f2c12e")
const WORN := Color("fff07a")
const PENCIL_GREY := Color("4a4f63")

## How each slot's wardrobe card crops the Doodle: [figure height in pixels, how far above its
## feet the card's centre sits in figure heights].
const CROP := {"head": [190.0, 0.9], "body": [150.0, 0.6], "legs": [130.0, 0.26]}
const SLOT_TIPS := {"head": "Head", "body": "Body", "legs": "Legs"}

var _animated: Array[CanvasItem] = []
var _t := 0.0
var _day := -1
var _clock_minute := -1


func _init() -> void:
	super("Bookshop")
	Sketchbook.skin_changed.connect(mark_dirty)
	Store.owned_changed.connect(mark_dirty)
	Store.equipped_changed.connect(mark_dirty)
	Store.purchased.connect(_on_purchased)
	Store.restore_finished.connect(_on_restore_finished)


var _anim_left := 0.0


func _process(delta: float) -> void:
	_t += delta
	if not is_visible_in_tree():
		return
	# A new showcase at local midnight; the clock moves on once a minute (no ticking seconds).
	if fmod(_t, 2.0) < delta:
		var minute := int(Time.get_ticks_msec() / 60000.0)
		if _day >= 0 and Store.today() != _day:
			mark_dirty()
		elif minute != _clock_minute:
			_clock_minute = minute
			for ci in get_tree().get_nodes_in_group("bookshop_clock"):
				(ci as CanvasItem).queue_redraw()
	# Picture cards move at OnScreen.ANIM_FPS and only while they're scrolled into view.
	_anim_left -= delta
	if _anim_left > 0.0:
		return
	_anim_left = 1.0 / OnScreen.ANIM_FPS
	for ci in _animated:
		if is_instance_valid(ci) and OnScreen.seen(ci):
			ci.queue_redraw()


func rebuild() -> void:
	_animated.clear()
	if Store.test_mode():
		_test_stamp()
	_your_doodle()
	_wardrobe()
	_showcase()
	_rings_and_trails()
	_papers()
	_studio()
	_supporter_pack()
	_shop()
	_free_rewards()
	_tip()
	_restore()


# --- sections ------------------------------------------------------------------

func _your_doodle() -> void:
	var worn := Store.worn()
	var ink_id := String(Store.equipped.get("ink", "black"))
	var names: Array[String] = []
	for id in worn:
		names.append(String(Store.outfit(id).get("name", id)))
	# The mirror: the Doodle as it looks now, idling and cheering now and then.
	var mirror_card := _card(340, Callable(), false, false,
		"Wearing: %s. Ink: %s." % [", ".join(names) if not names.is_empty() else "Nothing", String(Store.ink(ink_id).get("name", "Pencil"))])
	body.add_child(mirror_card)
	var mirror := DoodlePreview.new(Vector2(0, 320), 220.0, 6.0)
	mirror.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mirror.wear(worn, ink_id, Ink.DARK_INK)
	mirror_card.add_child(mirror)
	_overlay(mirror_card, func(ci: Control) -> void:
		var s := ci.size
		# A mirror frame around the Doodle, a shine across it, and the ink it's drawn in.
		var r := Rect2(Vector2(s.x * 0.5 - 140, 18), Vector2(280, s.y - 36))
		Ink.stroke(ci, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]),
			Color("b07a3c"), 7.0, Ink.boil_seed(5), 0.8)
		Ink.stroke(ci, PackedVector2Array([r.position + Vector2(30, 60), r.position + Vector2(70, 20)]), Color(1, 1, 1, 0.8), 6.0, 7, 0.3)
		Ink.stroke(ci, PackedVector2Array([r.position + Vector2(30, 95), r.position + Vector2(100, 25)]), Color(1, 1, 1, 0.6), 4.0, 8, 0.3)
		Pics.blob(ci, Vector2(r.end.x + 60, 80), 34.0, _ink_color(ink_id), 11))


## Everything owned, one row per slot, to mix freely: tap a piece to put it on, tap the worn
## one to take it off. Boss outfits not won yet wait at the end under a padlock.
func _wardrobe() -> void:
	add_section("Wardrobe")
	for slot: String in Store.SLOTS:
		var row := _flow()
		row.add_child(_slot_sign(slot))
		var locked: Array[Dictionary] = []
		for o: Dictionary in Store.data.get("outfits", []):
			var id := String(o["id"])
			if Store.slot_of(id) != slot:
				continue
			if Store.owns(id):
				row.add_child(_piece_card(id, slot))
			elif String(o.get("source", "")) == "earn":
				locked.append(o)
		for o in locked:
			row.add_child(_locked_card(o, slot))
	var inks := _flow()
	inks.add_child(_slot_sign("ink"))
	for k: Dictionary in Store.inks():
		var id := String(k["id"])
		if Store.owns(id):
			inks.add_child(_ink_blob(id, String(k["name"]), String(Store.equipped.get("ink", "black")) == id))


## The row's sign: a little stick figure with that slot coloured in by a highlighter.
func _slot_sign(slot: String) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(56, 124)
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	c.tooltip_text = SLOT_TIPS.get(slot, "Ink")
	c.draw.connect(func() -> void:
		var col := Color(Ink.PLAYER, 0.75)
		var hl := Color(1.0, 0.85, 0.2, 0.7)
		var head := Vector2(28, 30)
		var neck := Vector2(28, 44)
		var hip := Vector2(28, 76)
		if slot == "ink":
			Pics.blob(c, Vector2(28, 62), 18.0, Color("3a7bd5"), 5)
			return
		match slot:
			"head": Ink.disc(c, head, 17.0, hl)
			"body": Ink.fill(c, PackedVector2Array([neck + Vector2(-16, -2), neck + Vector2(16, -2), hip + Vector2(14, 2), hip + Vector2(-14, 2)]), hl)
			"legs": Ink.fill(c, PackedVector2Array([hip + Vector2(-16, -4), hip + Vector2(16, -4), hip + Vector2(20, 36), hip + Vector2(-20, 36)]), hl)
		Ink.circle(c, head, 10.0, col, 3.0, 3, 0.4)
		Ink.stroke(c, PackedVector2Array([neck, hip]), col, 3.0, 4, 0.4)
		Ink.stroke(c, PackedVector2Array([neck + Vector2(0, 6), neck + Vector2(-13, 26)]), col, 3.0, 5, 0.4)
		Ink.stroke(c, PackedVector2Array([neck + Vector2(0, 6), neck + Vector2(13, 26)]), col, 3.0, 6, 0.4)
		Ink.stroke(c, PackedVector2Array([hip, hip + Vector2(-11, 32)]), col, 3.0, 7, 0.4)
		Ink.stroke(c, PackedVector2Array([hip, hip + Vector2(11, 32)]), col, 3.0, 8, 0.4))
	return c


## The slot's part of the Doodle wearing `ids`, filling `card` (just the head for a hat, the
## body for a shirt, the legs for trousers), `box_h` tall; `zoom` makes the Doodle bigger.
func _crop_thumb(card: Control, ids: Variant, slot: String, box_h: float, zoom := 1.0) -> DoodlePreview:
	var clip := Control.new()
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	clip.offset_bottom = box_h
	card.add_child(clip)
	var h: float = CROP[slot][0] * zoom
	var above: float = CROP[slot][1] * h
	var tall := h * 1.4
	var thumb := DoodlePreview.new(Vector2(0, tall), h, 4.0 * sqrt(zoom), false)
	thumb.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	# The figure's feet sit at tall - max(8, 0.08 h) in the preview; put the part mid-card.
	thumb.offset_top = box_h * 0.5 + above - (tall - maxf(8.0, h * 0.08))
	thumb.offset_bottom = thumb.offset_top + tall
	thumb.wear(ids, "black", Ink.DARK_INK, false)
	clip.add_child(thumb)
	return thumb


## A piece you own in the wardrobe: tap to wear it, tap again to take it off.
func _piece_card(id: String, slot: String) -> Button:
	var worn := String(Store.equipped.get(slot, "")) == id
	var b := _card(124, func() -> void: Audio.play("take_off" if worn else "wear"); Store.toggle_wear(id), true, worn, String(Store.outfit(id).get("name", id)))
	b.size_flags_horizontal = Control.SIZE_FILL
	b.custom_minimum_size = Vector2(112, 124)
	_crop_thumb(b, id, slot, 124)
	if worn:
		_overlay(b, func(ci: Control) -> void:
			Pics.tick_stamp(ci, Vector2(ci.size.x - 20, 20), 15.0, 71))
	return b


## A boss outfit not won yet: its silhouette under a padlock, with the boss beside it.
func _locked_card(o: Dictionary, slot: String) -> Button:
	var id := String(o["id"])
	var boss := String(o.get("boss", ""))
	var b := _card(124, Callable(), false, false, "%s: Beat %s" % [String(o["name"]), _boss_name(boss)])
	b.size_flags_horizontal = Control.SIZE_FILL
	b.custom_minimum_size = Vector2(112, 124)
	var thumb := _crop_thumb(b, id, slot, 124)
	thumb.modulate = Color(0.0, 0.0, 0.0, 0.2)
	if boss != "" and Balance.data.get("enemies", {}).has(boss):
		var frame := Control.new()
		frame.clip_contents = true
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		frame.offset_left = -50
		frame.offset_top = -56
		frame.offset_right = -2
		frame.offset_bottom = -2
		b.add_child(frame)
		var fig := Enemy.new()
		fig.setup(boss, 1)
		fig.portrait = true
		fig.scale = Vector2.ONE * clampf(40.0 / fig.height, 0.2, 1.0)
		fig.position = Vector2(24, 50)
		fig.move_speed = 0.0
		frame.add_child(fig)
	_overlay(b, func(ci: Control) -> void:
		Pics.padlock(ci, Vector2(ci.size.x * 0.4, ci.size.y * 0.45), 36.0, Ink.boil_seed(id.length())))
	return b


## Today's showcase: 10 cards (sets first, then single pieces), the same all day, changing at
## local midnight. Sets show the Doodle in the whole set with a "3 in 1" badge.
func _showcase() -> void:
	_day = Store.today()
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	body.add_child(head)
	var title := Label.new()
	title.text = "Today"
	title.add_theme_font_size_override("font_size", 34)
	head.add_child(title)
	head.add_child(_clock())
	var grid := add_grid()
	grid.columns = 2
	for e: Dictionary in Store.showcase(_day):
		if String(e["kind"]) == "set":
			grid.add_child(_set_card(String(e["id"])))
		else:
			grid.add_child(_showcase_piece(String(e["id"])))


## A small drawn clock and the hours left until the showcase changes. No seconds, no red.
func _clock() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(120, 52)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	c.add_to_group("bookshop_clock")
	c.tooltip_text = "New things in %d h" % Store.hours_left()
	c.draw.connect(func() -> void:
		var centre := Vector2(26, 26)
		var r := 21.0
		var left := Store.hours_left()
		var col := Color(Ink.PLAYER, 0.75)
		# The hours left as a soft wedge, from the top of the dial.
		var wedge := PackedVector2Array([centre])
		for i in 25:
			var a := -PI * 0.5 + TAU * (left / 24.0) * i / 24.0
			wedge.append(centre + Vector2.from_angle(a) * (r - 3.0))
		Ink.fill(c, wedge, Color(0.45, 0.65, 0.95, 0.35))
		Ink.circle(c, centre, r, col, 3.0, 9, 0.5)
		var now := Time.get_datetime_dict_from_system()
		var hr := (float(now["hour"]) + float(now["minute"]) / 60.0) / 12.0 * TAU - PI * 0.5
		var mn := float(now["minute"]) / 60.0 * TAU - PI * 0.5
		Ink.stroke(c, PackedVector2Array([centre, centre + Vector2.from_angle(hr) * r * 0.5]), col, 3.0, 10, 0.2)
		Ink.stroke(c, PackedVector2Array([centre, centre + Vector2.from_angle(mn) * r * 0.78]), col, 2.0, 11, 0.2)
		Ink.text(c, Vector2(84, 36), "%dh" % left, 26, col))
	return c


## A set in the showcase: the Doodle in all three pieces, a "3 in 1" badge and its price.
func _set_card(set_id: String) -> Button:
	var st := Store.outfit_set(set_id)
	var pid := String(st.get("product", ""))
	var p := Store.product(pid)
	var owned := Store.set_owned(set_id)
	var ids: Array[String] = []
	for slot: String in Store.SLOTS:
		ids.append(String(st.get(slot, "")))
	var on_press: Callable = (func() -> void: Audio.play("wear"); Store.wear_set(set_id)) if owned else _buy.bind(pid)
	var b := _card(290, on_press, true, false, "%s: %s" % [String(p.get("name", set_id)), "Owned" if owned else _price(p)])
	_thumb(b, ids, 250, 170.0)
	_overlay(b, func(ci: Control) -> void:
		var s := ci.size
		# A gold "3 in 1" sticker: head, body and legs together.
		Ink.disc(ci, Vector2(40, 40), 30.0, GOLD)
		Ink.circle(ci, Vector2(40, 40), 30.0, GOLD.darkened(0.4), 3.0, 130 + pid.length(), 0.8)
		Ink.text(ci, Vector2(40, 48), "3 in 1", 21, Ink.DARK_INK)
		if owned:
			Pics.tick_stamp(ci, Vector2(s.x - 36, s.y - 40), 24.0, 131)
		else:
			Pics.price_tag(ci, Vector2(s.x - 58, s.y - 92), _price(p), 26, 132 + pid.length(), -0.1))
	return b


## A single piece in the showcase: the Doodle wearing just that piece, and its price.
func _showcase_piece(id: String) -> Button:
	var o := Store.outfit(id)
	var pid := String(o.get("product", ""))
	var p := Store.product(pid)
	var owned := Store.owns(id)
	var on_press: Callable = (func() -> void: Audio.play("take_off" if Store.worn().has(id) else "wear"); Store.toggle_wear(id)) if owned else _buy.bind(pid)
	var worn := Store.worn().has(id)
	var b := _card(230, on_press, true, worn, "%s: %s" % [String(o.get("name", id)), "Owned" if owned else _price(p)])
	_crop_thumb(b, id, Store.slot_of(id), 230, 1.5)
	_overlay(b, func(ci: Control) -> void:
		var s := ci.size
		if owned:
			Pics.tick_stamp(ci, Vector2(s.x - 32, s.y - 36), 22.0, 140)
		else:
			Pics.price_tag(ci, Vector2(s.x - 58, s.y - 92), _price(p), 26, 141 + pid.length(), -0.1))
	return b


## Ring styles and weapon trails: each card spins a little ring in that style with three
## weapons riding it. Owned ones are worn by a tap (a worn trail comes off with another tap).
func _rings_and_trails() -> void:
	add_section("Ring")
	var rings := add_grid()
	for e: Dictionary in Store.data.get("rings", []):
		rings.add_child(_style_card(e, "ring"))
	add_section("Trail")
	var trails := add_grid()
	for e: Dictionary in Store.data.get("trails", []):
		trails.add_child(_style_card(e, "trail"))


func _style_card(e: Dictionary, slot: String) -> Button:
	var id := String(e["id"])
	var owned := Store.owns(id)
	var worn := (Store.ring_style() if slot == "ring" else Store.trail_style()) == id
	var p := Store.product(String(e.get("product", "")))
	var ach := _achievement(String(e.get("achievement", "")))
	var on_press := Callable()
	if owned:
		on_press = func() -> void: Store.equip(slot, "" if worn and slot == "trail" else id)
	elif not p.is_empty():
		on_press = _buy.bind(String(p["id"]))
	var tip := "%s: %s" % [String(e.get("name", id)), "Owned" if owned else (_price(p) if not p.is_empty() else String(ach.get("desc", "Earn it by playing")))]
	var b := _card(200, on_press, on_press.is_valid(), worn, tip)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_animated.append(b)
	var seed_v := 200 + id.length() * 7
	_overlay(b, func(ci: Control) -> void:
		var s := ci.size
		var c := Vector2(s.x * 0.5, 76)
		var r := minf(s.x * 0.28, 48.0)
		var ink := Color(Ink.DARK_INK, 0.55)
		var spin := _t * 1.6
		ci.draw_set_transform(c, 0.0, Vector2.ONE)
		if slot == "ring":
			RingStyle.draw_ring(ci, id, r, ink, spin, false, seed_v)
		else:
			RingStyle.draw_ring(ci, Store.DEFAULT_RING, r, Color(ink, 0.3), 0.0, false, seed_v)
		for k in 3:
			var a := spin + TAU * k / 3.0
			if slot == "trail":
				RingStyle.draw_trail(ci, id, r, a, -1.0, 1.4, ink, _t, k)
			ci.draw_set_transform(c + Vector2.from_angle(a) * r, a, Vector2.ONE * 0.85)
			WeaponArt.draw(ci, ["sword", "bow", "staff"][k], Color("b8b8b8"), 0.3, 1.0, 0.0, seed_v + k, Ink.DARK_INK)
			ci.draw_set_transform(c, 0.0, Vector2.ONE)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if owned:
			if worn:
				Pics.tick_stamp(ci, Vector2(s.x - 24, s.y - 26), 17.0, seed_v + 5)
		elif not p.is_empty():
			Pics.price_tag(ci, Vector2(s.x * 0.5 + 10, s.y - 44), _price(p), 22, seed_v + 6, -0.06)
		else:
			# Earned by playing: a padlock and a picture of the goal.
			Pics.padlock(ci, Vector2(s.x * 0.5 - 36, s.y - 30), 30.0, seed_v + 7)
			if bool(e.get("rush", false)):
				RushCard.medal(ci, Vector2(s.x * 0.5 + 18, s.y - 30), 30.0, _t, seed_v + 8) # the Boss Rush's skull
			else:
				_goal_pic(ci, Vector2(s.x * 0.5 + 18, s.y - 30), ach, seed_v + 8))
	return b


## Favourite papers for the notebook screens: a swatch of each (the plain page first). Every Book's
## paper is earned by beating that Book, the extra ones by a goal; never sold. Tap to use it.
func _papers() -> void:
	add_section("Paper")
	var grid := add_grid()
	grid.add_child(_paper_card({"id": "", "name": "Plain page"}))
	for e: Dictionary in Store.papers():
		grid.add_child(_paper_card(e))


func _paper_card(e: Dictionary) -> Button:
	var id := String(e.get("id", ""))
	var owned := id == "" or Store.owns(id)
	var worn := Store.paper_style() == id
	var from_line := int(e.get("from_line", 0))
	var ach := _achievement(String(e.get("achievement", "")))
	var how := "Owned" if owned else ("Beat Book %d" % GameState.book_of(from_line) if from_line > 0 else String(ach.get("desc", "Earn it by playing")))
	var on_press := (func() -> void: Store.equip("paper", id)) if owned else Callable()
	var b := _card(190, on_press, owned, worn, "%s: %s" % [String(e.get("name", id)), how])
	b.add_to_group("paper_card")
	b.set_meta("paper", id)
	# The swatch: a little page of that paper, clipped so busy papers stay inside it.
	var sw := Control.new()
	sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sw.clip_contents = true
	sw.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sw.offset_left = 18
	sw.offset_top = 16
	sw.offset_right = -18
	sw.offset_bottom = -16
	var pt := Store.paper_theme(id)
	sw.draw.connect(func() -> void:
		var r := Rect2(Vector2.ZERO, sw.size)
		if pt.is_empty():
			sw.draw_rect(r, Ink.PAPER)
		else:
			BookTheme.draw_page(sw, r, pt, 0.35)
		if not owned:
			sw.draw_rect(r, Color(Pics.CREAM, 0.55)))
	b.add_child(sw)
	var seed_v := 300 + id.length() * 11
	_overlay(b, func(ci: Control) -> void:
		var s := ci.size
		var r := Rect2(Vector2(18, 16), s - Vector2(36, 32))
		Ink.stroke(ci, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]),
			Color(Ink.DARK_INK, 0.6), 2.0, seed_v, 0.4)
		if worn:
			Pics.tick_stamp(ci, Vector2(s.x - 26, s.y - 28), 17.0, seed_v + 5)
		elif not owned:
			Pics.padlock(ci, Vector2(s.x * 0.5 - 22, s.y * 0.5), 30.0, seed_v + 7)
			if from_line > 0:
				# The Book to beat: its spine colour with its number.
				var br := Rect2(Vector2(s.x * 0.5 + 12, s.y * 0.5 - 18), Vector2(28, 36))
				var pts := PackedVector2Array([br.position, Vector2(br.end.x, br.position.y), br.end, Vector2(br.position.x, br.end.y)])
				Ink.fill(ci, pts, BookTheme.spine(pt))
				pts.append(br.position)
				Ink.stroke(ci, pts, Ink.DARK_INK, 2.0, seed_v, 0.4)
				Ink.text(ci, br.get_center() + Vector2(0, 8), str(GameState.book_of(from_line)), 22, Color.WHITE)
			else:
				_goal_pic(ci, Vector2(s.x * 0.5 + 26, s.y * 0.5), ach, seed_v + 8))
	return b


## A tiny picture of an achievement's goal: a book with its number for a Book goal, a
## Scribble with a count for a Scribble goal.
func _goal_pic(ci: Control, at: Vector2, ach: Dictionary, seed_v: int) -> void:
	var goal := int(ach.get("goal", 0))
	match String(ach.get("stat", "")):
		"best_line":
			var rect := Rect2(at + Vector2(-12, -15), Vector2(24, 30))
			Ink.fill(ci, PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]), Color("3a7bd5"))
			Ink.stroke(ci, PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y), rect.position]), Ink.DARK_INK, 2.0, seed_v, 0.4)
			Ink.text(ci, at + Vector2(0, 7), str(GameState.book_of(goal)), 20, Color.WHITE)
		"kills":
			Ink.scribble_fill(ci, at + Vector2(-4, 0), 12.0, Ink.DARK_INK, 2.0, seed_v)
			Ink.text(ci, at + Vector2(30, 8), str(goal), 20, Ink.DARK_INK)
		_:
			Ink.text(ci, at + Vector2(10, 8), str(goal), 20, Ink.DARK_INK)


func _achievement(id: String) -> Dictionary:
	for a: Dictionary in Balance.data.get("achievements", []):
		if String(a["id"]) == id:
			return a
	return {}


func _studio() -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	body.add_child(head)
	var title := Label.new()
	title.text = "Studio"
	title.add_theme_font_size_override("font_size", 34)
	head.add_child(title)
	if Store.studio_pro():
		var badge := _badge("Pro")
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(badge)
	var open := _card(190, func() -> void: studio_requested.emit(), true, false, "Open the Doodle Studio")
	body.add_child(open)
	_animated.append(open)
	_overlay(open, func(ci: Control) -> void:
		var s := ci.size
		var seed_v := Ink.boil_seed(31)
		# A pencil drawing a Doodle's face on a scrap of paper, over and over, and the pens.
		var c := Vector2(s.x * 0.36, s.y * 0.5)
		var k := fmod(_t * 0.45, 1.0)
		var draw_k := clampf(k / 0.7, 0.0, 1.0)
		Ink.circle(ci, c, 52.0, Ink.DARK_INK, 5.0, 33, 1.5, draw_k)
		if draw_k > 0.75:
			Ink.disc(ci, c + Vector2(-18, -8), 5.0, Ink.DARK_INK)
		if draw_k > 0.85:
			Ink.disc(ci, c + Vector2(18, -8), 5.0, Ink.DARK_INK)
		if draw_k >= 1.0:
			Ink.arc(ci, c + Vector2(0, 6), 22.0, 0.3, PI - 0.3, 10, Ink.DARK_INK, 4.0)
		var a := -PI * 0.5 + TAU * draw_k * 1.07
		var tip := c + Vector2.from_angle(a) * 52.0 if draw_k < 1.0 else c + Vector2(60, 40)
		Pics.pencil(ci, tip + Vector2(110, -90), tip, seed_v, Ink.DARK_INK, 18.0)
		for i in 5:
			var cols := ["#e0413a", "#f2c12e", "#3fae5a", "#3a7bd5", "#8a4fd0"]
			Ink.disc(ci, Vector2(s.x * 0.66 + i * 36, s.y * 0.78), 13.0, Color(String(cols[i])))
			Ink.circle(ci, Vector2(s.x * 0.66 + i * 36, s.y * 0.78), 13.0, Ink.DARK_INK, 2.0, 40 + i, 0.4)
		if not Store.studio_pro():
			Pics.padlock(ci, Vector2(s.x * 0.66 + 4 * 36 + 34, s.y * 0.72), 34.0, seed_v + 9))


func _supporter_pack() -> void:
	var p := Store.product("supporter_pack")
	if p.is_empty():
		return
	var owned := Store.owns("supporter_pack")
	var card := _card(360, _buy.bind("supporter_pack"), not owned, false,
		"Supporter Pack: Doodle Studio Pro, the Golden Crown, Gold Ink and a thank-you. " + ("Owned" if owned else _price(p)),
		Color("fbecc0"), GOLD.darkened(0.3))
	body.add_child(card)
	_animated.append(card)
	_overlay(card, func(ci: Control) -> void:
		var s := ci.size
		var seed_v := Ink.boil_seed(51)
		Ink.text(ci, Vector2(s.x * 0.5, 44), "Supporter Pack", 32, Ink.DARK_INK)
		# The gift box, its lid lifting, with everything inside floating up out of it.
		var c := Vector2(s.x * 0.32, s.y - 84)
		var open := 0.55 + 0.12 * sin(_t * 2.0)
		Pics.gift(ci, c, 82.0, seed_v, open)
		var items := [Vector2(-115, -120), Vector2(-42, -160), Vector2(42, -160), Vector2(115, -120)]
		for i in items.size():
			var p2: Vector2 = c + (items[i] as Vector2) + Vector2(0, sin(_t * 2.4 + i) * 6.0)
			match i:
				0:
					Pics.crown(ci, p2, 54.0, seed_v + 10)
				1:
					Pics.blob(ci, p2, 22.0, Color("d4a82a"), seed_v + 11)
				2:
					Pics.pencil(ci, p2 + Vector2(28, -24), p2 + Vector2(-26, 24), seed_v + 12, Ink.DARK_INK, 14.0)
				3:
					Pics.heart(ci, p2, 46.0, Ink.HIT, seed_v + 13)
		if owned:
			Pics.tick_stamp(ci, Vector2(s.x * 0.78, s.y * 0.58), 54.0, seed_v + 20)
		else:
			Pics.price_tag(ci, Vector2(s.x - 100, s.y * 0.42), _price(p), 40, seed_v + 21))


func _shop() -> void:
	add_section("Shop")
	_shop_inks()
	_shop_studio_pro()


func _free_rewards() -> void:
	add_section("Free")
	if ResourceLoader.exists(CHEST_PATH):
		var script := load(CHEST_PATH) as Script
		if script != null and script.can_instantiate():
			var chest: Variant = script.new()
			if chest is Control:
				(chest as Control).tooltip_text = "Free rewards: ads are always optional, at most 5 a day."
				body.add_child(chest as Control)


func _tip() -> void:
	var p := Store.product("tip")
	if p.is_empty():
		return
	add_section("Tip")
	var card := _card(200, _buy.bind("tip"), true, false, "Tip the author: buy them a coffee, %s" % _price(p))
	body.add_child(card)
	_animated.append(card)
	_overlay(card, func(ci: Control) -> void:
		var s := ci.size
		var seed_v := Ink.boil_seed(61)
		Pics.coffee(ci, Vector2(s.x * 0.32, s.y * 0.56), 120.0, seed_v, _t)
		Pics.price_tag(ci, Vector2(s.x * 0.6, s.y * 0.32), _price(p), 40, seed_v + 5))


## "TEST: FREE": a small red rubber stamp at the top (a test build: nothing costs money).
func _test_stamp() -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 60)
	c.tooltip_text = "Test build: everything here is free, no real money."
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	c.draw.connect(func() -> void:
		Pics.stamp(c, Vector2(c.size.x - 120, 30), "TEST: FREE", 30, Ink.HIT, -0.06, 3))
	body.add_child(c)


## "Restore purchases": asks the store again for everything this account bought (new phone,
## reinstall, something went wrong). Google Play expects this to be easy to find.
var _restore_msg := ""

func _restore() -> void:
	add_section("Bought before?")
	var b := make_button("Restore purchases", func() -> void:
		_restore_msg = "Checking…"
		mark_dirty()
		Store.restore_purchases())
	b.tooltip_text = "Bought something on another phone, or lost it after a reinstall? This brings it back."
	body.add_child(b)
	if _restore_msg != "":
		add_note(_restore_msg, 0.8)


func _on_restore_finished(found: int) -> void:
	if found < 0:
		_restore_msg = "Test build: nothing here costs money, so there's nothing to restore."
	elif found == 0:
		_restore_msg = "Nothing new found: everything you bought is already here."
	else:
		_restore_msg = "Restored %d!" % found
	mark_dirty()


# --- buying ----------------------------------------------------------------------

func _buy(product_id: String) -> void:
	Store.buy(product_id)


func _on_purchased(product_id: String) -> void:
	var p := Store.product(product_id)
	var kind := String(p.get("kind", ""))
	if kind == "ring" or kind == "trail":
		for g: String in p.get("grants", []):
			Store.equip(kind, g)
	elif kind == "outfit":
		# A new piece goes straight on, in its own slot.
		for g: String in p.get("grants", []):
			if not Store.outfit(g).is_empty():
				Store.equip("outfit", g)
				break
	elif kind == "set":
		Audio.play("set_bought")
		for st: Dictionary in Store.data.get("sets", []):
			if String(st.get("product", "")) == product_id:
				Store.wear_set(String(st["id"]))
	var text := "Thank you! Enjoy your %s." % String(p.get("name", "goodies"))
	if kind == "tip":
		text = "Thank you so much! That coffee keeps the pencil moving."
	elif product_id == "supporter_pack":
		text = "Thank you for supporting The Last Doodle!"
	GameState.announce(text, {"kind": "thanks"})
	mark_dirty()


# --- building blocks ---------------------------------------------------------

## A cream picture card: a button that the pictures are drawn on (with `_overlay`).
## `worn` highlights it like a marker.
func _card(h: float, on_press: Callable, enabled: bool, worn: bool, tip: String,
		fill := Pics.CREAM, border := Ink.DARK_INK) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, h)
	b.tooltip_text = tip
	b.disabled = not enabled
	if on_press.is_valid():
		b.pressed.connect(on_press)
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = WORN if worn else fill
		if state == "hover":
			sb.bg_color = sb.bg_color.lightened(0.25)
		elif state == "pressed":
			sb.bg_color = sb.bg_color.darkened(0.08)
		sb.border_color = border
		sb.set_border_width_all(5 if worn else 3)
		sb.set_corner_radius_all(8)
		sb.shadow_color = Color(0, 0, 0, 0.12)
		sb.shadow_size = 3
		sb.shadow_offset = Vector2(2, 3)
		if state == "focus":
			sb.draw_center = false
			sb.set_border_width_all(0)
			sb.shadow_size = 0
		b.add_theme_stylebox_override(state, sb)
	return b


## Draws `fn(control)` over `parent` and everything already in it.
func _overlay(parent: Control, fn: Callable) -> Control:
	var o := Control.new()
	o.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	o.mouse_filter = Control.MOUSE_FILTER_IGNORE
	o.draw.connect(fn.bind(o))
	parent.add_child(o)
	if parent in _animated:
		_animated.append(o)
	return o


func _badge(text: String) -> PanelContainer:
	var p := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = GOLD
	box.set_corner_radius_all(14)
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.content_margin_top = 2
	box.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", box)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Ink.DARK_INK)
	p.add_child(l)
	return p


func _flow() -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 12)
	f.add_theme_constant_override("v_separation", 12)
	body.add_child(f)
	return f


## A small Doodle on the card, wearing `outfits` (a piece id or a list of them).
func _thumb(card: Control, outfits: Variant, box_h: float, h: float) -> DoodlePreview:
	var thumb := DoodlePreview.new(Vector2(0, box_h), h, 4.0, false)
	thumb.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	thumb.offset_bottom = box_h
	thumb.wear(outfits, "black", Ink.DARK_INK, false)
	card.add_child(thumb)
	return thumb


## An ink you have, as a blob of paint (tap to draw your Doodle in it).
func _ink_blob(id: String, title: String, worn: bool) -> Button:
	var b := _card(104, func() -> void: Store.equip("ink", id), true, worn, title)
	b.size_flags_horizontal = Control.SIZE_FILL
	b.custom_minimum_size = Vector2(104, 104)
	var col := _ink_color(id)
	_overlay(b, func(ci: Control) -> void:
		Pics.blob(ci, ci.size * 0.5, 30.0, col, 80 + id.length())
		if worn:
			Pics.tick_stamp(ci, Vector2(ci.size.x - 20, 20), 16.0, 81))
	return b


## Ink Colours: five blobs of paint and a price tag.
func _shop_inks() -> void:
	var p := Store.product("ink_colours")
	if p.is_empty():
		return
	var owned := Store.owns("ink_colours")
	var cols: Array[Color] = []
	var names: Array[String] = []
	for g: String in p.get("grants", []):
		var k := Store.ink(g)
		if not k.is_empty():
			cols.append(_ink_color(g))
			names.append(String(k["name"]))
	var b := _card(150, _buy.bind("ink_colours"), not owned, false,
		"Ink Colours (%s): %s" % [", ".join(names), "Owned" if owned else _price(p)])
	body.add_child(b)
	_overlay(b, func(ci: Control) -> void:
		var s := ci.size
		for i in cols.size():
			Pics.blob(ci, Vector2(56 + i * 74, s.y * 0.5 + (10 if i % 2 == 0 else -10)), 28.0, cols[i], 100 + i)
		if owned:
			Pics.tick_stamp(ci, Vector2(s.x - 60, s.y * 0.5), 34.0, 106)
		else:
			Pics.price_tag(ci, Vector2(s.x - 80, s.y * 0.3), _price(p), 34, 107))


## Doodle Studio Pro: a fat marker, every pen colour, and a "Pro" badge, with its price tag.
func _shop_studio_pro() -> void:
	var p := Store.product("studio_pro")
	if p.is_empty():
		return
	var owned := Store.owns("studio_pro")
	var b := _card(150, _buy.bind("studio_pro"), not owned, false,
		"Doodle Studio Pro: %s" % ("Owned" if owned else _price(p)))
	body.add_child(b)
	_overlay(b, func(ci: Control) -> void:
		var s := ci.size
		Pics.pencil(ci, Vector2(150, 30), Vector2(40, s.y - 30), 110, Ink.DARK_INK, 22.0)
		var dots := DoodleSkin.COLORS
		for i in dots.size():
			var hex := String(dots[i])
			var cc := Ink.DARK_INK if hex == "ink" else Color(hex)
			var pos := Vector2(190 + (i % 5) * 34, s.y * 0.36 + int(i / 5.0) * 40)
			Ink.disc(ci, pos, 13.0, cc)
			Ink.circle(ci, pos, 13.0, Ink.DARK_INK, 2.0, 111 + i, 0.4)
		Ink.disc(ci, Vector2(372, s.y * 0.5), 26.0, GOLD)
		Ink.text(ci, Vector2(372, s.y * 0.5 + 9), "Pro", 26, Ink.DARK_INK)
		if owned:
			Pics.tick_stamp(ci, Vector2(s.x - 60, s.y * 0.5), 34.0, 120)
		else:
			Pics.price_tag(ci, Vector2(s.x - 78, s.y * 0.3), _price(p), 34, 121))


func _price(p: Dictionary) -> String:
	return "€%.2f" % float(p.get("price_eur", 0.0))


func _ink_color(id: String) -> Color:
	var hex := String(Store.ink(id).get("color", ""))
	return PENCIL_GREY if hex == "" else Color(hex)


func _boss_name(boss: String) -> String:
	if boss == "" or not Balance.data.get("enemies", {}).has(boss):
		return "a boss"
	return String(Balance.enemy(boss).get("name", "a boss"))
