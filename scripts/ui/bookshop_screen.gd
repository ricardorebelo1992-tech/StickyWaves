class_name BookshopScreen
extends NotebookScreen
## The Bookshop: dress your Doodle, open the Doodle Studio, and (only if you want to) support
## the game. Looks only: nothing here makes the Doodle stronger, there's no premium currency,
## and ads are never forced. Buying goes through Store; the screen refreshes on its signals.

signal studio_requested

const CHEST_PATH := "res://scripts/ui/daily_chest_button.gd"
const GOLD := Color("f2c12e")


func _init() -> void:
	super("Bookshop")
	Sketchbook.skin_changed.connect(mark_dirty)
	Store.owned_changed.connect(mark_dirty)
	Store.equipped_changed.connect(mark_dirty)
	Store.purchased.connect(_on_purchased)


func rebuild() -> void:
	if Store.test_mode():
		_test_banner()
	_your_doodle()
	_studio()
	_supporter_pack()
	_shop()
	_free_rewards()
	_tip()


# --- sections ------------------------------------------------------------------

func _your_doodle() -> void:
	add_section("Your Doodle")
	var outfit_id := String(Store.equipped.get("outfit", ""))
	var ink_id := String(Store.equipped.get("ink", "black"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	body.add_child(row)
	var mirror := DoodlePreview.new(Vector2(220, 250), 170.0, 5.0)
	mirror.wear(outfit_id, ink_id)
	row.add_child(mirror)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(info)
	info.add_child(_label("Wearing", 22, 0.6))
	info.add_child(_label(String(Store.outfit(outfit_id).get("name", "Nothing")), 30))
	info.add_child(_label("Ink", 22, 0.6))
	info.add_child(_label(String(Store.ink(ink_id).get("name", "Pencil")), 30, 1.0, _ink_color(ink_id)))
	info.add_child(_label("Looks only: your Doodle fights the same in any outfit.", 20, 0.55))

	body.add_child(_label("Outfits", 26))
	var outfits := add_grid()
	outfits.add_child(_outfit_chip("", "None", outfit_id == "", true, ""))
	var locked: Array[Dictionary] = []
	for o: Dictionary in Store.data.get("outfits", []):
		var id := String(o["id"])
		if Store.owns(id):
			outfits.add_child(_outfit_chip(id, String(o["name"]), outfit_id == id, true, ""))
		elif String(o.get("source", "")) == "earn":
			locked.append(o)
	for o in locked:
		outfits.add_child(_outfit_chip(String(o["id"]), String(o["name"]), false, false, "Beat " + _boss_name(String(o.get("boss", "")))))

	body.add_child(_label("Inks", 26))
	var inks := _flow()
	for k: Dictionary in Store.data.get("inks", []):
		var id := String(k["id"])
		if Store.owns(id):
			inks.add_child(_ink_chip(id, String(k["name"]), ink_id == id))
	if not Store.owns("ink_colours"):
		add_note("More inks come with Ink Colours in the Shop below.", 0.55)


func _studio() -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	body.add_child(head)
	var title := _label("Doodle Studio", 34)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	head.add_child(title)
	if Store.studio_pro():
		var badge := _badge("Pro")
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(badge)
	add_note("Draw your Doodle's own head, pick its colours, and watch it fight.", 0.8)
	if not Store.studio_pro():
		add_note("Doodle Studio Pro adds every pen colour, the bold pen, body colours and Draw Anything mode.", 0.6)
	var open := make_button("Open the Doodle Studio", func() -> void: studio_requested.emit())
	open.custom_minimum_size = Vector2(0, 64)
	body.add_child(open)
	if DoodleSkin.active():
		add_note("You're using your own drawing.", 0.6)


func _supporter_pack() -> void:
	var p := Store.product("supporter_pack")
	if p.is_empty():
		return
	var card := PanelContainer.new()
	var box := GameUI.paper_box()
	box.bg_color = Color(GOLD, 0.28 if not Ink.night else 0.18)
	box.border_color = GOLD.darkened(0.25)
	box.set_border_width_all(4)
	box.set_content_margin_all(20)
	box.shadow_size = 0
	card.add_theme_stylebox_override("panel", box)
	body.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	card.add_child(col)
	col.add_child(_label("Supporter Pack", 36))
	col.add_child(_label("Everything you'd want to look your best, and a big thank-you.", 22, 0.75))
	for line in ["Doodle Studio Pro", "The Golden Crown outfit", "Gold Ink", "A warm thank-you from the author"]:
		col.add_child(_label("✓  " + line, 24, 0.9))
	col.add_child(_label("Looks only. The game stays free forever.", 20, 0.55))
	var owned := Store.owns("supporter_pack")
	var buy := _price_button("supporter_pack")
	buy.custom_minimum_size = Vector2(0, 68)
	if not owned:
		buy.text = "Support for " + _price(p)
	col.add_child(buy)
	if owned:
		col.add_child(_label("Thank you for supporting The Last Doodle!", 22, 0.8))


func _shop() -> void:
	add_section("Shop")
	body.add_child(_label("Outfits", 26))
	var grid := add_grid()
	for o: Dictionary in Store.data.get("outfits", []):
		if String(o.get("source", "")) != "shop":
			continue
		grid.add_child(_shop_outfit(o))
	body.add_child(_label("More", 26))
	_shop_row("ink_colours", "Ink Colours", _ink_names())
	_shop_row("studio_pro", "Doodle Studio Pro", "")


func _free_rewards() -> void:
	add_section("Free rewards")
	if ResourceLoader.exists(CHEST_PATH):
		var script := load(CHEST_PATH) as Script
		if script != null and script.can_instantiate():
			var chest: Variant = script.new()
			if chest is Control:
				body.add_child(chest as Control)
	add_note("Ads are always optional. At most 5 a day.", 0.65)


func _tip() -> void:
	var p := Store.product("tip")
	if p.is_empty():
		return
	add_section("Tip the author")
	add_note("Enjoying the game? Buy the author a coffee.", 0.8)
	add_note("Nothing in return but a thank-you.", 0.6)
	var b := _price_button("tip")
	b.text = "Tip " + _price(p)
	b.custom_minimum_size = Vector2(0, 64)
	body.add_child(b)


func _test_banner() -> void:
	var panel := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(Ink.HIT, 0.12)
	box.border_color = Color(Ink.HIT, 0.7)
	box.set_border_width_all(2)
	box.set_corner_radius_all(6)
	box.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", box)
	panel.add_child(_label("Test build: everything here is free, no real money.", 22, 1.0))
	body.add_child(panel)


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

func _label(text: String, font_size: int, alpha := 1.0, color := Color(0, 0, 0, 0)) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", font_size)
	if color.a > 0.0:
		l.add_theme_color_override("font_color", color)
	l.modulate.a = alpha
	return l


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
	var l := _label(text, 22, 1.0, Ink.DARK_INK)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	p.add_child(l)
	return p


func _flow() -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 10)
	f.add_theme_constant_override("v_separation", 10)
	body.add_child(f)
	return f


func _chip(on_press: Callable, pressed: bool, enabled: bool) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.button_pressed = pressed
	b.disabled = not enabled
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(on_press)
	# What's being worn is highlighted like a marker, in dark ink on any page theme.
	var worn := GameUI.paper_box()
	worn.set_content_margin_all(8)
	worn.shadow_size = 0
	worn.bg_color = Color("fff07a")
	worn.border_color = Ink.DARK_INK
	worn.set_border_width_all(4)
	b.add_theme_stylebox_override("pressed", worn)
	b.add_theme_stylebox_override("hover_pressed", worn)
	for state: String in ["font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(state, Ink.DARK_INK)
	return b


func _outfit_chip(id: String, title: String, worn: bool, owned: bool, hint: String) -> Button:
	var b := _chip(func() -> void: Store.equip("outfit", id), worn, owned)
	var thumbs := DoodlePreview.outfits_ready()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 150 if thumbs else 64)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 0)
	b.add_child(col)
	if thumbs:
		var thumb := DoodlePreview.new(Vector2(0, 80), 60.0, 3.0, false)
		thumb.wear(id, "black")
		if not owned:
			thumb.modulate.a = 0.3
		col.add_child(thumb)
	var name_l := _label(title, 22 if owned else 20, 1.0 if owned else 0.45, Ink.DARK_INK if worn else Color(0, 0, 0, 0))
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(name_l)
	if hint != "":
		var h := _label(hint, 16, 0.5)
		h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(h)
		b.custom_minimum_size.y += 30
	return b


func _ink_chip(id: String, title: String, worn: bool) -> Button:
	var b := _chip(func() -> void: Store.equip("ink", id), worn, true)
	b.text = "●  " + title
	b.custom_minimum_size = Vector2(0, 56)
	b.add_theme_font_size_override("font_size", 22)
	var c := _ink_color(id)
	for state: String in ["font_color", "font_hover_color"]:
		b.add_theme_color_override(state, c)
	if String(Store.ink(id).get("color", "")) != "":
		for state: String in ["font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(state, c.darkened(0.15))
	return b


func _shop_outfit(o: Dictionary) -> Button:
	var pid := String(o.get("product", ""))
	var owned := Store.owns(String(o["id"])) or Store.owns(pid)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var thumbs := DoodlePreview.outfits_ready()
	b.custom_minimum_size = Vector2(0, 190 if thumbs else 110)
	b.disabled = owned
	b.pressed.connect(_buy.bind(pid))
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 2)
	b.add_child(col)
	if thumbs:
		var thumb := DoodlePreview.new(Vector2(0, 80), 60.0, 3.0, false)
		thumb.wear(String(o["id"]), "black")
		col.add_child(thumb)
	var n := _label(String(o["name"]), 23)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(n)
	var price := _label("Owned" if owned else _price(Store.product(pid)), 24, 0.6 if owned else 1.0)
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(price)
	return b


func _shop_row(product_id: String, title: String, extra: String) -> void:
	var p := Store.product(product_id)
	if p.is_empty():
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	body.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	col.add_child(_label(title, 28))
	col.add_child(_label(String(p.get("desc", "")), 20, 0.6))
	if extra != "":
		col.add_child(_label(extra, 18, 0.5))
	var b := _price_button(product_id)
	b.custom_minimum_size = Vector2(140, 64)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(b)


## "€0.99" (or "Owned", greyed out, once it's yours). Tips can always be given again.
func _price_button(product_id: String) -> Button:
	var p := Store.product(product_id)
	var owned := Store.owns(product_id) and String(p.get("kind", "")) != "tip"
	var b := make_button("Owned" if owned else _price(p), _buy.bind(product_id), not owned)
	b.add_theme_font_size_override("font_size", 28)
	return b


func _price(p: Dictionary) -> String:
	return "€%.2f" % float(p.get("price_eur", 0.0))


func _ink_color(id: String) -> Color:
	var hex := String(Store.ink(id).get("color", ""))
	return Ink.PLAYER if hex == "" else Color(hex)


func _ink_names() -> String:
	var names: Array[String] = []
	for g: String in Store.product("ink_colours").get("grants", []):
		var k := Store.ink(g)
		if not k.is_empty():
			names.append(String(k["name"]))
	return ", ".join(names)


func _boss_name(boss: String) -> String:
	if boss == "" or not Balance.data.get("enemies", {}).has(boss):
		return "a boss"
	return String(Balance.enemy(boss).get("name", "a boss"))
