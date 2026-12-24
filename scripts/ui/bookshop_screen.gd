class_name BookshopScreen
extends NotebookScreen
## The Bookshop, as a picture shop: the Doodle in a mirror, outfits as picture cards (the Doodle
## wearing each one), inks as paint blobs, a gift box for the Supporter Pack, a coffee cup for
## the tip. Prices hang on paper tags, owned things get a green tick stamp, and outfits won
## from bosses show as a padlocked silhouette with the boss beside it. Looks only: nothing here
## makes the Doodle stronger, and ads are never forced. Buying goes through Store; the screen
## refreshes on its signals. Every card's tooltip says in words what the picture shows.

signal studio_requested

const CHEST_PATH := "res://scripts/ui/daily_chest_button.gd"
const GOLD := Color("f2c12e")
const WORN := Color("fff07a")
const PENCIL_GREY := Color("4a4f63")

var _animated: Array[CanvasItem] = []
var _t := 0.0


func _init() -> void:
	super("Bookshop")
	Sketchbook.skin_changed.connect(mark_dirty)
	Store.owned_changed.connect(mark_dirty)
	Store.equipped_changed.connect(mark_dirty)
	Store.purchased.connect(_on_purchased)


func _process(delta: float) -> void:
	_t += delta
	if not is_visible_in_tree():
		return
	for ci in _animated:
		if is_instance_valid(ci):
			ci.queue_redraw()


func rebuild() -> void:
	_animated.clear()
	if Store.test_mode():
		_test_stamp()
	_your_doodle()
	_studio()
	_supporter_pack()
	_shop()
	_free_rewards()
	_tip()


# --- sections ------------------------------------------------------------------

func _your_doodle() -> void:
	var outfit_id := String(Store.equipped.get("outfit", ""))
	var ink_id := String(Store.equipped.get("ink", "black"))
	# The mirror: the Doodle as it looks now, idling and cheering now and then.
	var mirror_card := _card(340, Callable(), false, false,
		"Wearing: %s. Ink: %s." % [String(Store.outfit(outfit_id).get("name", "Nothing")), String(Store.ink(ink_id).get("name", "Pencil"))])
	body.add_child(mirror_card)
	var mirror := DoodlePreview.new(Vector2(0, 320), 220.0, 6.0)
	mirror.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mirror.wear(outfit_id, ink_id, Ink.DARK_INK)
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

	add_section("Outfits")
	var outfits := add_grid()
	outfits.add_child(_outfit_card("", "None", outfit_id == "", true, ""))
	var locked: Array[Dictionary] = []
	for o: Dictionary in Store.data.get("outfits", []):
		var id := String(o["id"])
		if Store.owns(id):
			outfits.add_child(_outfit_card(id, String(o["name"]), outfit_id == id, true, ""))
		elif String(o.get("source", "")) == "earn":
			locked.append(o)
	for o in locked:
		outfits.add_child(_outfit_card(String(o["id"]), String(o["name"]), false, false, String(o.get("boss", ""))))

	add_section("Inks")
	var inks := _flow()
	for k: Dictionary in Store.data.get("inks", []):
		var id := String(k["id"])
		if Store.owns(id):
			inks.add_child(_ink_blob(id, String(k["name"]), ink_id == id))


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
	var grid := add_grid()
	for o: Dictionary in Store.data.get("outfits", []):
		if String(o.get("source", "")) != "shop":
			continue
		grid.add_child(_shop_outfit(o))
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


# --- buying ----------------------------------------------------------------------

func _buy(product_id: String) -> void:
	Store.buy(product_id)


func _on_purchased(product_id: String) -> void:
	var p := Store.product(product_id)
	var kind := String(p.get("kind", ""))
	if kind == "outfit":
		# A new outfit goes straight on.
		for g: String in p.get("grants", []):
			if not Store.outfit(g).is_empty():
				Store.equip("outfit", g)
				break
	var text := "Thank you! Enjoy your %s." % String(p.get("name", "goodies"))
	if kind == "tip":
		text = "Thank you so much! That coffee keeps the pencil moving."
	elif product_id == "supporter_pack":
		text = "Thank you for supporting The Last Doodle!"
	GameState.announce(text)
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


## A small Doodle on the card, wearing `outfit_id`.
func _thumb(card: Control, outfit_id: String, box_h: float, h: float) -> DoodlePreview:
	var thumb := DoodlePreview.new(Vector2(0, box_h), h, 4.0, false)
	thumb.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	thumb.offset_bottom = box_h
	thumb.wear(outfit_id, "black", Ink.DARK_INK)
	card.add_child(thumb)
	return thumb


## An outfit you have (tap to wear it), or one a boss still holds: the Doodle's silhouette
## under a padlock, with the boss beside it.
func _outfit_card(id: String, title: String, worn: bool, owned: bool, boss: String) -> Button:
	var tip := title if owned else "%s: Beat %s" % [title, _boss_name(boss)]
	var b := _card(190, func() -> void: Store.equip("outfit", id), owned, worn, tip)
	var thumb := _thumb(b, id, 170, 120.0)
	if not owned:
		thumb.modulate = Color(0.0, 0.0, 0.0, 0.2)
		if boss != "" and Balance.data.get("enemies", {}).has(boss):
			var frame := Control.new()
			frame.clip_contents = true
			frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
			frame.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
			frame.offset_left = -78
			frame.offset_top = -92
			frame.offset_right = -4
			frame.offset_bottom = -26
			b.add_child(frame)
			var fig := Enemy.new()
			fig.setup(boss, 1)
			fig.portrait = true
			fig.scale = Vector2.ONE * clampf(56.0 / fig.height, 0.3, 1.2)
			fig.position = Vector2(37, 62)
			fig.move_speed = 0.0
			frame.add_child(fig)
		var boss_name := _boss_name(boss)
		_overlay(b, func(ci: Control) -> void:
			var s := ci.size
			Pics.padlock(ci, Vector2(s.x * 0.45, s.y * 0.48), 54.0, Ink.boil_seed(id.length()))
			Ink.text(ci, Vector2(s.x * 0.5, s.y - 8), boss_name, 16, Color(Ink.DARK_INK, 0.6)))
	elif worn:
		_overlay(b, func(ci: Control) -> void:
			Pics.tick_stamp(ci, Vector2(ci.size.x - 30, 30), 22.0, 71))
	elif id == "":
		_overlay(b, func(ci: Control) -> void:
			# "Nothing on": a hat crossed out.
			var c := Vector2(ci.size.x - 32, 30)
			StickyTab.draw_icon(ci, "hat", c, 20.0, Color(Ink.DARK_INK, 0.6))
			Ink.stroke(ci, PackedVector2Array([c + Vector2(-20, -18), c + Vector2(20, 18)]), Ink.HIT, 3.0, 72, 0.4))
	if id == "" and worn:
		_overlay(b, func(ci: Control) -> void:
			var c := Vector2(32, 30)
			StickyTab.draw_icon(ci, "hat", c, 20.0, Color(Ink.DARK_INK, 0.6))
			Ink.stroke(ci, PackedVector2Array([c + Vector2(-20, -18), c + Vector2(20, 18)]), Ink.HIT, 3.0, 72, 0.4))
	return b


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


func _shop_outfit(o: Dictionary) -> Button:
	var pid := String(o.get("product", ""))
	var owned := Store.owns(String(o["id"])) or Store.owns(pid)
	var p := Store.product(pid)
	var b := _card(230, _buy.bind(pid), not owned, false, "%s: %s" % [String(o["name"]), "Owned" if owned else _price(p)])
	_thumb(b, String(o["id"]), 170, 120.0)
	_overlay(b, func(ci: Control) -> void:
		var s := ci.size
		if owned:
			Pics.tick_stamp(ci, Vector2(s.x * 0.5, s.y - 36), 26.0, 90)
		else:
			Pics.price_tag(ci, Vector2(s.x * 0.5 + 6, s.y - 56), _price(p), 28, 91 + pid.length(), -0.08))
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
