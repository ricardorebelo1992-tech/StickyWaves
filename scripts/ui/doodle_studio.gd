class_name DoodleStudio
extends Control
## The Doodle Studio. Two ways to make your Doodle your own:
## - "Draw anything": draw a whole character (a dog, a robot...) that replaces the stick figure
##   and moves as one piece.
## - "Dress the Doodle": draw on the stick figure's head, body, arms and legs; the drawings ride
##   on its bones, so they walk and swing with it.
## Pens, colours, eraser, mirror, undo, body ink, and live previews close up and at fight size.
## The fight waits while the Studio is open.
##
## Free tier: the pencil ink ("ink") only, fine and medium pens, "Dress the Doodle", the classic
## body. Doodle Studio Pro (Store.studio_pro()) opens every pen colour, the bold pen, body colours
## and "Draw anything". Locks only apply to the tools while editing: a saved drawing keeps showing
## exactly as it is, Pro colours and all, and opening the Studio never changes it.
##
## The sticker drawer (at the bottom) holds the Bookshop clothes the player owns: drag one onto
## the Doodle and it sticks to the nearest part (head, body, arm, leg; the whole drawing in
## "Draw anything"), as many as DoodleSkin.MAX_STICKERS. Drag to move, pinch (or the corner
## handle; mouse wheel = size, shift + wheel = turn) to size and turn, drop on the bin or hold
## to peel off. Free for everyone: the player already owns the pieces.

signal closed

const FINGER := preload("res://scripts/world/finger.gd")
const STICKER_HINT := "studio_stickers" ## Sketchbook.hints_seen id: the drawer's finger stops once a sticker is placed.

var _parts: Dictionary = {} ## part -> strokes, for every part in DoodleSkin.ALL_PARTS.
var _keep: Dictionary = {"torso": true, "arm": true, "leg": true}
var _mode := "free"
var _part := "head" ## The part being drawn in "Dress the Doodle".
var _body := ""
var _undo: Array = []
var _color := "ink"
var _width: float = DoodleSkin.WIDTHS[1]
var _eraser := false
var _mirror := false
var _bucket := false ## The fill bucket: a tap fills the closed area under it with the pen colour.
var _templates: Control ## The starter-drawing picker, while open.
var _from_template := false ## A starter drawing was loaded this visit (for the "Traced It" achievement).
var _canvas: StudioCanvas
var _big: StickFigure
var _small: StickFigure
var _paywall: Control
var _time := 0.0
var _stickers: Array = [] ## Placed stickers (see DoodleSkin).
var _drawer_open := false
var _sel := -1 ## The selected sticker, or -1.
var _pen_tools: VBoxContainer
var _spacer: Control ## Pushes the shut drawer down; the open drawer fills the room itself.
var _drawer: Drawer
var _ghost: Ghost
var _drag_id := "" ## The drawer piece being dragged onto the canvas.
var _drag_pos := Vector2.ZERO ## Where it is, in the Studio's space.


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var saved := DoodleSkin.sanitize(Sketchbook.skin)
	for part: String in DoodleSkin.ALL_PARTS:
		_parts[part] = saved.get(part, []).duplicate(true)
	if not saved.is_empty():
		_keep = saved["keep"].duplicate()
		_mode = String(saved["mode"])
	_stickers = (saved.get("stickers", []) as Array).duplicate(true)
	if _mode == "parts" and not DoodleSkin.has_drawing({"mode": "parts", "head": _parts["head"], "torso": _parts["torso"], "arm": _parts["arm"], "leg": _parts["leg"], "stickers": _stickers}):
		_mode = "free"
	_body = String(saved.get("body", ""))
	# Without Pro the Studio opens on "Dress the Doodle", unless there is a saved "Draw anything"
	# drawing to show (it stays visible; drawing on it asks for Pro).
	if not _pro() and not (_mode == "free" and not (_parts["free"] as Array).is_empty()):
		_mode = "parts"


func _ready() -> void:
	_set_paused(true)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	margin.add_theme_constant_override("margin_left", 70)
	add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)

	var title := Label.new()
	title.name = "Title"
	title.text = "Doodle Studio"
	title.add_theme_font_size_override("font_size", 46)
	col.add_child(title)
	# No instruction sentences: pictures on every button (words only in their tooltips), and an
	# empty board shows a pencil drawing where to draw.
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 8)
	col.add_child(modes)
	for m in [["free", "Draw anything"], ["parts", "Dress the Doodle"]]:
		var b := _icon_button("mode_" + m[0], func() -> void: pick_mode(m[0]), "", m[1])
		b.set_meta("mode", m[0])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 72)
		modes.add_child(b)
	var parts_row := HFlowContainer.new()
	parts_row.name = "PartsRow"
	parts_row.add_theme_constant_override("h_separation", 8)
	parts_row.add_theme_constant_override("v_separation", 8)
	col.add_child(parts_row)
	for p in [["head", "Head"], ["torso", "Body"], ["arm", "Arms"], ["leg", "Legs"]]:
		var b := _icon_button("part_" + p[0], func() -> void:
			_part = p[0]
			if _drawer_open:
				open_drawer(false)
			_changed_view(), "", p[1])
		b.set_meta("part", p[0])
		parts_row.add_child(b)
	var keep := _icon_button("keep", func() -> void:
		if _part != "head":
			_keep[_part] = not bool(_keep[_part])
			_changed_view(), "keep", "Stick line")
	parts_row.add_child(keep)

	var row := HBoxContainer.new()
	row.name = "BoardRow"
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	_canvas = StudioCanvas.new()
	_canvas.studio = self
	_canvas.custom_minimum_size = Vector2(430, 430)
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_canvas)
	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(150, 0)
	row.add_child(side)
	_big = _preview(side, "zoom", "Close up", 150.0, 5.0, Vector2(150, 260))
	_small = _preview(side, "fight", "In a fight", 76.0, 4.0, Vector2(150, 140))

	_pen_tools = VBoxContainer.new()
	_pen_tools.add_theme_constant_override("separation", 10)
	col.add_child(_pen_tools)
	_pen_tools.add_child(_swatch_row("pen", "Pen colour", DoodleSkin.COLORS, pick_color, "ink"))
	var tools := HFlowContainer.new()
	tools.add_theme_constant_override("h_separation", 8)
	tools.add_theme_constant_override("v_separation", 8)
	_pen_tools.add_child(tools)
	var names := ["Fine pen", "Medium pen", "Bold pen"]
	for k in 3:
		var b := _icon_button("width", func() -> void: pick_width(DoodleSkin.WIDTHS[k]), "", names[k])
		b.name = "Width%dButton" % k
		b.set_meta("width", DoodleSkin.WIDTHS[k])
		tools.add_child(b)
	tools.add_child(_icon_button("eraser", func() -> void: _eraser = not _eraser; _bucket = false; _refresh_tools(), "eraser", "Eraser"))
	tools.add_child(_icon_button("bucket", func() -> void: _bucket = not _bucket; _eraser = false; _refresh_tools(), "bucket", "Fill"))
	tools.add_child(_icon_button("templates", show_templates, "", "Start from a drawing"))
	tools.add_child(_icon_button("mirror", func() -> void: _mirror = not _mirror; _refresh_tools(), "mirror", "Mirror"))
	tools.add_child(_icon_button("undo", _on_undo, "", "Undo"))
	tools.add_child(_icon_button("clear", _on_clear, "", "Clear"))
	_pen_tools.add_child(_swatch_row("body", "Body ink", DoodleSkin.BODY_COLORS, pick_body, "body"))

	_spacer = Control.new()
	_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_spacer)
	_drawer = Drawer.new()
	_drawer.studio = self
	col.add_child(_drawer)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 10)
	col.add_child(bottom)
	var classic := _icon_button("classic", _on_classic, "", "Use the classic Doodle")
	classic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	classic.custom_minimum_size = Vector2(0, 64)
	bottom.add_child(classic)
	var save := _icon_button("save", _on_save, "", "Save my Doodle")
	save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save.size_flags_stretch_ratio = 1.6
	save.custom_minimum_size = Vector2(0, 64)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#ffe066")
	sb.border_color = Ink.PLAYER
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(6)
	for state in ["normal", "hover", "pressed"]:
		save.add_theme_stylebox_override(state, sb)
	bottom.add_child(save)

	var closer := PageCloser.new()
	closer.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	closer.offset_left = -PageCloser.SIZE
	closer.offset_bottom = PageCloser.SIZE
	closer.tapped.connect(close)
	add_child(closer)
	for b in find_children("*", "Button", true, false):
		if b.has_meta("width") or b.has_meta("mode"):
			var lock := Padlock.new()
			lock.name = "Padlock"
			# A little badge on the top-right corner, clear of the button's text.
			lock.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
			lock.offset_left = -14
			lock.offset_top = -12
			lock.offset_right = 8
			lock.offset_bottom = 14
			b.add_child(lock)
	_ghost = Ghost.new()
	_ghost.studio = self
	add_child(_ghost)
	Store.owned_changed.connect(_on_owned_changed)
	_changed_view()


func _process(delta: float) -> void:
	_time += delta
	for f in [_big, _small]:
		f.animate(delta)
	# The fight-size preview walks in place, so you can see how the drawing moves.
	_small.move_speed = 45.0 if fmod(_time, 5.0) < 3.0 else 0.0
	if fmod(_time, 4.0) < delta:
		_big.cheer = 1.0
	queue_redraw()
	if _ghost:
		_ghost.tick(delta)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Ink.PAPER)
	var y := 40.0
	while y < size.y:
		draw_line(Vector2(0, y), Vector2(size.x, y), Ink.RULE, 1.0)
		y += 40.0
	draw_line(Vector2(56, 0), Vector2(56, size.y), Ink.MARGIN, 2.0)


# --- building blocks ---------------------------------------------------------

## The drawing board's and the drawer tiles' paper: a little whiter than the page on a light
## Book, a little lighter on a dark one.
static func card() -> Color:
	return Ink.PAPER.lerp(Color.WHITE, 0.55) if Ink.PAPER.get_luminance() > 0.5 else Ink.PAPER.lerp(Ink.PLAYER, 0.07)


## A live preview of the Doodle under a little picture caption (`kind`: see ToolIcon).
func _preview(parent: Control, kind: String, tip: String, h: float, lw: float, box: Vector2) -> StickFigure:
	var cap := ToolIcon.new()
	cap.kind = kind
	cap.name = kind.capitalize() + "Icon"
	cap.tooltip_text = tip
	cap.mouse_filter = Control.MOUSE_FILTER_PASS
	cap.custom_minimum_size = Vector2(box.x, 50)
	parent.add_child(cap)
	var holder := Control.new()
	holder.custom_minimum_size = box
	parent.add_child(holder)
	var f := StickFigure.new()
	f.height = h
	f.line_width = lw
	f.position = Vector2(box.x * 0.5, box.y - 12)
	holder.add_child(f)
	return f


func _tool_button(text: String, on_press: Callable, tag := "") -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 52)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(on_press)
	if tag != "":
		b.set_meta("tag", tag)
	return b


## A tool button with a drawn picture instead of words (`kind`: see ToolIcon); `tip` is its
## name for tooltips and screen readers.
func _icon_button(kind: String, on_press: Callable, tag := "", tip := "") -> Button:
	var b := _tool_button("", on_press, tag)
	b.name = kind.capitalize().replace(" ", "") + "Button"
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(60, 56)
	var icon := ToolIcon.new()
	icon.kind = kind
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(icon)
	return b


## A colour row: a little picture of what it colours (`kind`: "pen" or "body"), then the swatches.
func _swatch_row(kind: String, tip: String, colors: Array, on_pick: Callable, group: String) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	var icon := ToolIcon.new()
	icon.kind = kind
	icon.name = kind.capitalize() + "Icon"
	icon.tooltip_text = tip
	icon.mouse_filter = Control.MOUSE_FILTER_PASS
	icon.custom_minimum_size = Vector2(40, 52)
	line.add_child(icon)
	var flow := _swatches(colors, on_pick, group)
	flow.add_theme_constant_override("h_separation", 3)
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(flow)
	return line


func _wide_button(text: String, on_press: Callable) -> Button:
	var b := _tool_button(text, on_press)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 64)
	return b


## A row of round colour swatches. "" or "ink" means the page's own ink.
func _swatches(colors: Array, on_pick: Callable, group: String) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	for c: String in colors:
		var sw := Swatch.new()
		sw.hex = c
		sw.group = group
		sw.studio = self
		sw.tapped.connect(func() -> void: on_pick.call(c))
		flow.add_child(sw)
	return flow


# --- Doodle Studio Pro --------------------------------------------------------

func _pro() -> bool:
	return Store.studio_pro()


## True if `hex` is a Pro tool here: any pen colour but the pencil ink, any body colour but
## the classic one.
func locked(group: String, hex: String) -> bool:
	if _pro():
		return false
	return hex != "" if group == "body" else hex != "ink"


func width_locked(w: float) -> bool:
	return not _pro() and is_equal_approx(w, DoodleSkin.WIDTHS[2])


func mode_locked(m: String) -> bool:
	return not _pro() and m == "free"


## The tool pickers: each refuses a locked tool (and offers Pro instead). True if it took.
func pick_color(c: String) -> bool:
	if locked("ink", c):
		show_paywall()
		return false
	_color = c
	_eraser = false
	_refresh_tools()
	return true


func pick_width(w: float) -> bool:
	if width_locked(w):
		show_paywall()
		return false
	_width = w
	_eraser = false
	_bucket = false
	_refresh_tools()
	return true


func pick_body(c: String) -> bool:
	if locked("body", c):
		show_paywall()
		return false
	_body = c
	_sync_previews()
	_refresh_tools()
	return true


func pick_mode(m: String) -> bool:
	if mode_locked(m):
		show_paywall()
		return false
	_mode = m
	_changed_view()
	return true


func pen_color() -> String:
	return _color


func pen_width() -> float:
	return _width


func body() -> String:
	return _body


func mode() -> String:
	return _mode


func paywall_open() -> bool:
	return _paywall != null and is_instance_valid(_paywall)


## A small friendly panel offering Doodle Studio Pro.
func show_paywall() -> void:
	if paywall_open():
		return
	Audio.play("page")
	_paywall = Control.new()
	_paywall.name = "Paywall"
	_paywall.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_paywall.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_paywall)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			hide_paywall())
	_paywall.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paywall.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Ink.PAPER
	sb.border_color = Ink.PLAYER
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(26)
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)
	var lock := Padlock.new()
	lock.custom_minimum_size = Vector2(44, 52)
	lock.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(lock)
	var p := Store.product("studio_pro")
	var price := "€%.2f" % float(p.get("price_eur", 2.99))
	var text := Label.new()
	text.text = "Doodle Studio Pro: every pen colour, the bold pen, body colours and Draw Anything. %s — looks only, never power." % price
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.add_theme_font_size_override("font_size", 28)
	text.add_theme_color_override("font_color", Ink.PLAYER)
	col.add_child(text)
	var buy := _wide_button("Unlock (free in this test build)" if Store.test_mode() else "Unlock for " + price, func() -> void:
		Audio.play("tap")
		Store.buy("studio_pro"))
	buy.name = "Buy"
	buy.add_theme_color_override("font_color", Color("1d2340"))
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color("#ffe066")
	bsb.border_color = Ink.PLAYER
	bsb.set_border_width_all(3)
	bsb.set_corner_radius_all(6)
	buy.add_theme_stylebox_override("normal", bsb)
	col.add_child(buy)
	var later := _wide_button("Not now", hide_paywall)
	later.name = "NotNow"
	col.add_child(later)


func hide_paywall() -> void:
	if paywall_open():
		_paywall.queue_free()
	_paywall = null


func _on_owned_changed() -> void:
	if _pro():
		hide_paywall()
	if _drawer:
		_drawer.rebuild()
	_changed_view()


func selected(group: String, hex: String) -> bool:
	return hex == (_body if group == "body" else _color) and (group == "body" or not _eraser)


func _refresh_tools() -> void:
	for b in find_children("*", "Button", true, false):
		var on := false
		if b.has_meta("width"):
			on = not _eraser and not _bucket and is_equal_approx(float(b.get_meta("width")), _width)
		elif String(b.get_meta("tag", "")) == "eraser":
			on = _eraser
		elif String(b.get_meta("tag", "")) == "bucket":
			on = _bucket
		elif String(b.get_meta("tag", "")) == "mirror":
			on = _mirror
		elif String(b.get_meta("tag", "")) == "keep":
			on = _part != "head" and bool(_keep.get(_part, true))
			(b as Button).disabled = _part == "head"
		elif b.has_meta("mode"):
			on = _mode == String(b.get_meta("mode"))
		elif b.has_meta("part"):
			on = _part == String(b.get_meta("part")) and not _drawer_open
		var toggles := b.has_meta("width") or b.has_meta("tag") or b.has_meta("mode") or b.has_meta("part")
		var shut := (b.has_meta("width") and width_locked(float(b.get_meta("width")))) \
				or (b.has_meta("mode") and mode_locked(String(b.get_meta("mode"))))
		(b as Button).modulate = Color(1, 1, 1) if not toggles or on or shut else Color(1, 1, 1, 0.45)
		# Locked tools are greyed (the padlock on them stays crisp).
		(b as Button).self_modulate = Color(0.55, 0.55, 0.55, 0.6) if shut and not on else Color(1, 1, 1)
		var lock := b.get_node_or_null("Padlock")
		if lock:
			(lock as Control).visible = shut
		b.set_meta("on", on and toggles)
		for icon in b.get_children():
			if icon is ToolIcon:
				(icon as Control).modulate.a = 0.45 if shut and not on else 1.0
				(icon as Control).queue_redraw()
	for sw in find_children("*", "Control", true, false):
		if sw is Swatch:
			(sw as Control).queue_redraw()


# --- editing -----------------------------------------------------------------

## The part the canvas is drawing right now ("free" in Draw anything).
func current() -> String:
	return "free" if _mode == "free" else _part


func _changed_view() -> void:
	var row := find_child("PartsRow", true, false)
	if row:
		(row as Control).visible = _mode == "parts"
	_refresh_tools()
	_sync_previews()


func _draft() -> Dictionary:
	var d := {"on": true, "mode": _mode, "body": _body, "keep": _keep.duplicate(), "stickers": _stickers}
	for part: String in DoodleSkin.ALL_PARTS:
		d[part] = _parts[part]
	return d

func push_undo() -> void:
	_undo.append(_parts.duplicate(true))
	if _undo.size() > 40:
		_undo.pop_front()


func begin_stroke(u: Vector2) -> Dictionary:
	if mode_locked(_mode):
		show_paywall()
		return {}
	if _stroke_count() >= DoodleSkin.MAX_STROKES or _point_count() >= DoodleSkin.MAX_POINTS:
		Audio.play("block") # A full page: erase or undo something to keep drawing.
		return {}
	push_undo()
	var st := {"c": _color, "w": _width, "p": [snappedf(u.x, 0.001), snappedf(u.y, 0.001)]}
	strokes().append(st)
	return st


func end_stroke(st: Dictionary) -> void:
	if _mirror and not st.is_empty():
		var flat: Array = st["p"]
		var m: Array = []
		for i in range(0, flat.size() - 1, 2):
			m.append(-float(flat[i]))
			m.append(flat[i + 1])
		strokes().append({"c": st["c"], "w": st["w"], "p": m})
	_sync_previews()


func erase_at(u: Vector2) -> void:
	if mode_locked(_mode):
		show_paywall()
		return
	var r := 0.07
	var kept: Array = []
	for st: Dictionary in strokes():
		var hit := bool(st.get("fill", false)) and DoodleSkin.fill_has(st, u)
		var flat: Array = st["p"] if not hit else []
		for i in range(0, flat.size() - 1, 2):
			if Vector2(flat[i], flat[i + 1]).distance_to(u) < r + float(st["w"]) / DoodleSkin.SPAN * 0.5:
				hit = true
				break
		if not hit:
			kept.append(st)
	if kept.size() != strokes().size():
		_parts[current()] = kept
		_sync_previews()


func strokes() -> Array:
	return _parts[current()]


func bucket_on() -> bool:
	return _bucket


## The fill bucket at unit point `u`: fills the closed area there with the pen colour (with
## Mirror on, its mirror image too). False if there's nothing closed to fill.
func fill_at(u: Vector2) -> bool:
	if mode_locked(_mode):
		show_paywall()
		return false
	if _stroke_count() >= DoodleSkin.MAX_STROKES or _point_count() >= DoodleSkin.MAX_POINTS:
		Audio.play("block")
		return false
	var fills: Array = []
	var first := DoodleSkin.flood_fill(strokes(), current(), u, _color)
	if not first.is_empty():
		fills.append(first)
		var m := Vector2(-u.x, u.y)
		if _mirror and not DoodleSkin.fill_has(first, m):
			var second := DoodleSkin.flood_fill(strokes(), current(), m, _color)
			if not second.is_empty():
				fills.append(second)
	if fills.is_empty() or _point_count() + (first["p"] as Array).size() / 2 > DoodleSkin.MAX_POINTS:
		Audio.play("block")
		return false
	push_undo()
	# A fill that covers an older one replaces it (filling again recolours).
	var kept: Array = []
	for st: Dictionary in strokes():
		if not bool(st.get("fill", false)) or not _covered(st, fills):
			kept.append(st)
	# Fills go under the lines.
	var at := 0
	while at < kept.size() and bool((kept[at] as Dictionary).get("fill", false)):
		at += 1
	for f: Dictionary in fills:
		kept.insert(at, f)
		at += 1
	_parts[current()] = kept
	Audio.play("bucket")
	_sync_previews()
	Sketchbook.bump("bucket_fills")
	return true


## True if every row of fill `st` lies inside one of `fills`.
static func _covered(st: Dictionary, fills: Array) -> bool:
	var flat: Array = st["p"]
	for i in range(0, flat.size() - 3, 4):
		var mid := Vector2((float(flat[i]) + float(flat[i + 2])) * 0.5, float(flat[i + 1]))
		var any := false
		for f: Dictionary in fills:
			if DoodleSkin.fill_has(f, mid):
				any = true
				break
		if not any:
			return false
	return true


# --- starter templates ---------------------------------------------------------

func templates_open() -> bool:
	return _templates != null and is_instance_valid(_templates)


## Starts a "Draw anything" drawing from template `id` (see DoodleTemplates), ready to edit.
func load_template(id: String) -> bool:
	var tpl := DoodleTemplates.strokes(id)
	if tpl.is_empty():
		return false
	if mode_locked("free"):
		show_paywall()
		return false
	push_undo()
	_parts["free"] = tpl
	_mode = "free"
	_from_template = true
	if _drawer_open:
		open_drawer(false)
	hide_templates()
	Audio.play("template")
	_changed_view()
	return true


## The picker: a picture of each starter drawing; tap one to start from it.
func show_templates() -> void:
	if templates_open():
		return
	Audio.play("page")
	_templates = Control.new()
	_templates.name = "Templates"
	_templates.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_templates.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_templates)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			hide_templates())
	_templates.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_templates.add_child(center)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Ink.PAPER
	sb.border_color = Ink.PLAYER
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	panel.add_child(grid)
	for id: String in DoodleTemplates.IDS:
		var t := TemplateThumb.new()
		t.id = id
		t.name = "Template_" + id
		t.locked = mode_locked("free")
		t.tapped.connect(func() -> void: load_template(id))
		grid.add_child(t)


func hide_templates() -> void:
	if templates_open():
		_templates.queue_free()
	_templates = null


func eraser_on() -> bool:
	return _eraser


func keeps_line() -> bool:
	return bool(_keep.get(_part, true))


func _point_count() -> int:
	var n := 0
	for part: String in _parts:
		for st: Dictionary in _parts[part]:
			n += (st["p"] as Array).size() / 2
	return n


func _stroke_count() -> int:
	var n := 0
	for part: String in _parts:
		n += (_parts[part] as Array).size()
	return n


func _on_undo() -> void:
	if _undo.is_empty():
		return
	_parts = _undo.pop_back()
	_sync_previews()


func _on_clear() -> void:
	if mode_locked(_mode):
		show_paywall()
		return
	if strokes().is_empty():
		return
	push_undo()
	_parts[current()] = []
	_sync_previews()


func _sync_previews() -> void:
	var look := DoodleSkin.dressed(_draft())
	for f: StickFigure in [_big, _small]:
		if f == null:
			continue
		DoodleSkin.wear(f, look, Ink.PLAYER)
		f.redo_legs()
	if _canvas:
		_canvas.wear(look)
		_canvas.queue_redraw()


func _on_save() -> void:
	var d := _draft()
	d["on"] = DoodleSkin.has_drawing(d)
	Sketchbook.skin = DoodleSkin.sanitize(d)
	Sketchbook.skin_changed.emit()
	if _from_template and DoodleSkin.active():
		Sketchbook.bump("template_doodles")
	Audio.play("upgrade")
	GameState.announce("Your Doodle is redrawn!" if DoodleSkin.active() else "Back to the classic Doodle.", {"kind": "doodle"})
	close()


func _on_classic() -> void:
	# Keeps the drawing for later; just switches back to the classic look.
	var d := _draft()
	d["on"] = false
	Sketchbook.skin = DoodleSkin.sanitize(d)
	Sketchbook.skin_changed.emit()
	Audio.play("page")
	close()


func close() -> void:
	_set_paused(false)
	closed.emit()
	queue_free()


func _set_paused(on: bool) -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	get_tree().paused = on


# --- stickers -----------------------------------------------------------------

func stickers() -> Array:
	return _stickers


func drawer_open() -> bool:
	return _drawer_open


## Opens the sticker drawer (the canvas shows the whole Doodle to stick things on) or shuts it.
func open_drawer(on: bool) -> void:
	_drawer_open = on
	_sel = -1
	if _pen_tools:
		_pen_tools.visible = not on
	# Open, the board grows down to the drawer (a bigger Doodle to dress), no gap between them.
	if _spacer:
		_spacer.visible = not on
	var row := find_child("BoardRow", true, false) as Control
	if row:
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL if on else Control.SIZE_FILL
	if _drawer:
		_drawer.set_open(on)
	if _canvas:
		_canvas.layout_doll()
	_changed_view()


## The owned pieces that can be stickers, in the Bookshop's order.
func sticker_ids() -> Array[String]:
	var out: Array[String] = []
	for o: Variant in Store.data.get("outfits", []):
		var id := String((o as Dictionary).get("id", "")) if o is Dictionary else ""
		if id != "" and Store.owns(id) and not DoodleSkin.sticker_art(id).is_empty():
			out.append(id)
	return out


func stickers_full() -> bool:
	return _stickers.size() >= DoodleSkin.MAX_STICKERS


func selected_sticker() -> int:
	return _sel


func select_sticker(i: int) -> void:
	_sel = i if i >= 0 and i < _stickers.size() else -1
	if _canvas:
		_canvas.queue_redraw()


## Sticks owned piece `id` on the Doodle where canvas point `at` lands, or (no `at`) where the
## piece is usually worn. Returns its index, or -1 if it can't (not owned, drawer full).
func place_sticker(id: String, at: Variant = null) -> int:
	if not Store.owns(id) or DoodleSkin.sticker_art(id).is_empty():
		return -1
	if stickers_full():
		if _drawer:
			_drawer.shake()
		return -1
	var st := {"id": id, "s": 1.0, "r": 0.0}
	if at is Vector2:
		_attach_at(st, at, 0.0)
	else:
		st = DoodleSkin.natural_sticker(id)
		if _mode == "free":
			var spot: Vector2 = DoodleSkin.frame_point(_canvas.doll_bones(), String(st["on"]), 0, Vector2(st["x"], st["y"]))[0]
			_attach_at(st, spot + _canvas.doll_origin(), 0.0)
	_stickers.append(st)
	_sel = _stickers.size() - 1
	if not STICKER_HINT in Sketchbook.hints_seen:
		Sketchbook.hints_seen.append(STICKER_HINT)
	Audio.play("sticker_slap")
	_sync_previews()
	return _sel


## Sticker `st` re-attached to the part under canvas point `at`, keeping its turn on screen.
func _attach_at(st: Dictionary, at: Vector2, screen_angle: float) -> void:
	var bones := _canvas.doll_bones()
	var hit := DoodleSkin.attach(bones, at - _canvas.doll_origin(), _mode == "free")
	var where: Vector2 = hit["at"]
	st["on"] = hit["on"]
	st["side"] = hit["side"]
	st["x"] = where.x
	st["y"] = where.y
	var frame_angle: float = DoodleSkin.frame_point(bones, String(hit["on"]), int(hit["side"]), where)[1]
	st["r"] = wrapf(screen_angle - frame_angle, -PI, PI)


## Sticker `i` on the canvas: [centre, turn on screen, half-size in px].
func sticker_pose(i: int) -> Array:
	var st: Dictionary = _stickers[i]
	var bones := _canvas.doll_bones()
	var fp := DoodleSkin.frame_point(bones, String(st["on"]), int(st.get("side", 0)), Vector2(st["x"], st["y"]))
	var art := DoodleSkin.sticker_art(String(st["id"]))
	var half: Vector2 = art.get("half", Vector2.ONE) * float(st["s"]) * float(bones["head_r"])
	return [(fp[0] as Vector2) + _canvas.doll_origin(), float(fp[1]) + float(st["r"]), half]


## True if sticker `i` shows now (owned, and on the drawing of the current mode).
func sticker_shown(i: int) -> bool:
	var st: Dictionary = _stickers[i]
	return Store.owns(String(st["id"])) and (String(st["on"]) == "free") == (_mode == "free")


## The top sticker under canvas point `p`, or -1.
func sticker_at(p: Vector2) -> int:
	for i in range(_stickers.size() - 1, -1, -1):
		if not sticker_shown(i):
			continue
		var pose := sticker_pose(i)
		var local := (p - (pose[0] as Vector2)).rotated(-float(pose[1]))
		var half: Vector2 = pose[2]
		if absf(local.x) <= half.x + 12.0 and absf(local.y) <= half.y + 12.0:
			return i
	return -1


## Moves sticker `i`'s middle to canvas point `p` (it sticks to the part there now).
func move_sticker(i: int, p: Vector2) -> void:
	if i < 0 or i >= _stickers.size():
		return
	_attach_at(_stickers[i], p, float(sticker_pose(i)[1]))
	_sync_previews()


## Sizes sticker `i` by `factor` and turns it by `angle` radians.
func turn_sticker(i: int, factor: float, angle: float) -> void:
	if i < 0 or i >= _stickers.size():
		return
	var st: Dictionary = _stickers[i]
	st["s"] = clampf(float(st["s"]) * factor, 0.25, 4.0)
	st["r"] = wrapf(float(st["r"]) + angle, -PI, PI)
	Audio.play("sticker_tick")
	_sync_previews()


func remove_sticker(i: int) -> void:
	if i < 0 or i >= _stickers.size():
		return
	_stickers.remove_at(i)
	_sel = -1
	Audio.play("crumple")
	_sync_previews()


## A drawer piece is being dragged: the ghost follows the finger (`global` position).
func drag_tile(id: String, global: Vector2) -> void:
	if _drag_id != id: Audio.play("sticker_lift")
	_drag_id = id
	_drag_pos = global - global_position


## The dragged piece is let go at `global`: it sticks if it landed on the canvas.
func drop_tile(id: String, global: Vector2) -> void:
	_drag_id = ""
	var local := _canvas.get_global_transform().affine_inverse() * global
	if Rect2(Vector2.ZERO, _canvas.size).has_point(local):
		place_sticker(id, local)


func dragging_tile() -> String:
	return _drag_id


func drag_pos() -> Vector2:
	return _drag_pos


## True while the drawer's little finger should show how to drag a piece on: the drawer is open
## and nothing is stuck on yet (the finger is the drawer's only explanation).
func show_hint() -> bool:
	return _drawer_open and _drag_id == "" and _stickers.is_empty() and not sticker_ids().is_empty()


## The first drawer tile's centre, in the Studio's space.
func first_tile() -> Vector2:
	return _drawer.first_tile() - global_position if _drawer else Vector2.ZERO


## The canvas Doodle's head centre, in the Studio's space.
func canvas_head() -> Vector2:
	return canvas_to_studio(_canvas.doll_origin() + (_canvas.doll_bones()["head"] as Vector2))


## Pixels per head radius on the canvas Doodle.
func doll_px() -> float:
	return float(_canvas.doll_bones()["head_r"])


## Canvas point `p` in the Studio's space.
func canvas_to_studio(p: Vector2) -> Vector2:
	return _canvas.get_global_transform() * p - global_position


# --- the drawing board -------------------------------------------------------

class StudioCanvas extends Control:
	const HOLD := 0.7 ## Seconds of holding a sticker still to peel it off.
	var studio: DoodleStudio
	var _drawing: Dictionary = {}
	var _down := false
	var _doll: StickFigure ## The whole Doodle, while the sticker drawer is open.
	var _over: Control ## Selection, handle and bin, drawn over the Doodle.
	var _touches: Dictionary = {} ## Finger index -> position, for the two-finger pinch.
	var _pinch: Array = [] ## [distance, angle] of the two fingers last time.
	var _grab := -1 ## The sticker being moved.
	var _grab_off := Vector2.ZERO
	var _press := Vector2.ZERO
	var _moved := false
	var _turning := false ## Dragging the corner handle.
	var _hold := 0.0
	var _hint_t := 0.0 ## Clock for the empty board's pencil hint.

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = true
		_doll = StickFigure.new()
		_doll.visible = false
		add_child(_doll)
		_over = Control.new()
		_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_over.draw.connect(func() -> void: _draw_over(_over))
		add_child(_over)
		resized.connect(func() -> void: layout_doll(); queue_redraw())
		layout_doll()

	func sticker_view() -> bool:
		return studio.drawer_open()

	## Stands the whole Doodle in the box, with room above its head for tall hats.
	func layout_doll() -> void:
		var box := _box()
		var tall := maxf(minf(box.size.y, box.size.x * 1.5), 100.0)
		_doll.height = tall * 0.56
		_doll.line_width = maxf(3.0, tall * 0.016)
		_doll.position = Vector2(box.get_center().x, box.end.y - tall * 0.08)
		_doll.visible = sticker_view()
		_doll.animate(0.0)

	func wear(look: Dictionary) -> void:
		DoodleSkin.wear(_doll, look, Ink.PLAYER)
		_doll.queue_redraw()
		_over.queue_redraw()

	func doll_bones() -> Dictionary:
		return _doll.bones()

	func doll_origin() -> Vector2:
		return _doll.position

	func queue_redraw_all() -> void:
		queue_redraw()
		_over.queue_redraw()

	func _process(delta: float) -> void:
		if not sticker_view():
			_hint_t += delta
			if hint_on():
				queue_redraw() # The pencil hint keeps drawing.
			return
		_doll.animate(0.0) # Still, but redrawn so the pencil keeps its boil.
		if _grab >= 0 and not _moved and _pinch.is_empty():
			_hold += delta
			if _hold >= HOLD:
				studio.remove_sticker(_grab)
				_grab = -1
		_over.queue_redraw()

	## The bin in the box's bottom-right corner: drop a sticker on it to peel it off.
	func trash_rect() -> Rect2:
		return Rect2(_box().end - Vector2(78, 84), Vector2(66, 72))

	func _handle(i: int) -> Vector2:
		var pose := studio.sticker_pose(i)
		var half: Vector2 = pose[2]
		return (pose[0] as Vector2) + (Vector2(half.x, -half.y) + Vector2(12, -12)).rotated(float(pose[1]))

	func _sticker_input(event: InputEvent) -> void:
		accept_event()
		if event is InputEventScreenTouch:
			if event.pressed:
				_touches[event.index] = event.position
			else:
				_touches.erase(event.index)
			_pinch = []
			if _touches.size() >= 2:
				_grab = -1
				_turning = false
				var keys := _touches.keys()
				if studio.selected_sticker() < 0:
					studio.select_sticker(studio.sticker_at((_touches[keys[0]] as Vector2).lerp(_touches[keys[1]], 0.5)))
				var v: Vector2 = _touches[keys[1]] - _touches[keys[0]]
				_pinch = [v.length(), v.angle()]
			return
		if event is InputEventScreenDrag:
			_touches[event.index] = event.position
			if _touches.size() >= 2 and not _pinch.is_empty():
				var keys := _touches.keys()
				var v: Vector2 = _touches[keys[1]] - _touches[keys[0]]
				studio.turn_sticker(studio.selected_sticker(), v.length() / maxf(float(_pinch[0]), 1.0), angle_difference(float(_pinch[1]), v.angle()))
				_pinch = [v.length(), v.angle()]
			return
		if event is InputEventMagnifyGesture:
			studio.turn_sticker(studio.selected_sticker(), event.factor, 0.0)
			return
		if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var i := studio.sticker_at(event.position)
			if i < 0:
				i = studio.selected_sticker()
			studio.select_sticker(i)
			var up: bool = event.button_index == MOUSE_BUTTON_WHEEL_UP
			if event.shift_pressed:
				studio.turn_sticker(i, 1.0, 0.12 if up else -0.12)
			else:
				studio.turn_sticker(i, 1.08 if up else 1.0 / 1.08, 0.0)
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				if _touches.size() >= 2:
					return
				var sel := studio.selected_sticker()
				_turning = sel >= 0 and event.position.distance_to(_handle(sel)) < 30.0
				if _turning:
					_grab = sel
					_press = event.position
					return
				_grab = studio.sticker_at(event.position)
				studio.select_sticker(_grab)
				if _grab >= 0:
					_grab_off = event.position - (studio.sticker_pose(_grab)[0] as Vector2)
					Audio.play("sticker_lift")
					_press = event.position
					_moved = false
					_hold = 0.0
			else:
				if _grab >= 0 and not _turning and _moved and trash_rect().has_point(event.position):
					studio.remove_sticker(_grab)
				_grab = -1
				_turning = false
			queue_redraw_all()
			return
		if event is InputEventMouseMotion and _grab >= 0 and _pinch.is_empty():
			if _turning:
				var c: Vector2 = studio.sticker_pose(_grab)[0]
				var was := _press - c
				var now: Vector2 = event.position - c
				if was.length() > 4.0 and now.length() > 4.0:
					studio.turn_sticker(_grab, now.length() / was.length(), angle_difference(was.angle(), now.angle()))
				_press = event.position
			else:
				if event.position.distance_to(_press) > 10.0:
					_moved = true
				if _moved:
					studio.move_sticker(_grab, event.position - _grab_off)
			queue_redraw_all()

	func _side() -> float:
		return minf(size.x, size.y)

	## The board: a square for drawing; with the drawer open, all of the canvas (it grows taller).
	func _box() -> Rect2:
		if sticker_view():
			return Rect2(Vector2.ZERO, size)
		var side := _side()
		return Rect2(_center() - Vector2(side, side) * 0.5, Vector2(side, side))

	func _center() -> Vector2:
		return Vector2(size.x * 0.5, _side() * 0.5)

	## The drawing area for the current part: a square for the head and Draw anything, a band
	## around the bone for body parts.
	func _region() -> Rect2:
		var side := _side()
		var part := studio.current()
		var c := _center()
		if part == "head" or part == "free":
			return Rect2(c - Vector2(side, side) * 0.5, Vector2(side, side))
		var h := side * 0.96
		var w := minf(side, 2.0 * float(DoodleSkin.ACROSS[part]) * h)
		return Rect2(c - Vector2(w, h) * 0.5, Vector2(w, h))

	func _to_unit(p: Vector2) -> Vector2:
		var r := _region()
		return ((p - r.get_center()) / (r.size * 0.5)).clamp(Vector2(-1, -1), Vector2(1, 1))

	func _gui_input(event: InputEvent) -> void:
		if sticker_view():
			_sticker_input(event)
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_down = event.pressed
			if event.pressed:
				var u := _to_unit(event.position)
				if studio.bucket_on():
					_down = false
					studio.fill_at(u)
				elif studio.eraser_on():
					studio.push_undo()
					studio.erase_at(u)
				else:
					_drawing = studio.begin_stroke(u)
			else:
				if not _drawing.is_empty():
					studio.end_stroke(_drawing)
				_drawing = {}
			queue_redraw()
			accept_event()
		elif event is InputEventMouseMotion and _down:
			var u := _to_unit(event.position)
			if studio.eraser_on():
				studio.erase_at(u)
			elif not _drawing.is_empty():
				var flat: Array = _drawing["p"]
				var last := Vector2(flat[flat.size() - 2], flat[flat.size() - 1])
				if last.distance_to(u) >= 0.012:
					flat.append(snappedf(u.x, 0.001))
					flat.append(snappedf(u.y, 0.001))
			queue_redraw()
			accept_event()

	func _draw() -> void:
		var side := _side()
		var c := _center()
		var box := _box()
		draw_rect(box, DoodleStudio.card())
		if sticker_view():
			# The whole Doodle (a child) stands on a pencil ground line.
			var ground := _doll.position.y + 2.0
			Ink.stroke(self, PackedVector2Array([Vector2(box.position.x + 16, ground), Vector2(box.end.x - 16, ground)]),
				Color(Ink.PLAYER, 0.35), 3.0, 91, 0.6)
			draw_rect(box, Ink.PLAYER, false, 3.0)
			return
		var guide := Color(Ink.PLAYER, 0.22)
		var part := studio.current()
		var r := _region()
		if part == "head":
			var head_r := side * 0.5 / DoodleSkin.SPAN
			for k in 24:
				if k % 2 == 0:
					Ink.arc(self, c, head_r, TAU * k / 24.0, TAU * (k + 1) / 24.0, 4, Color(Ink.PLAYER, 0.3), 2.0)
			draw_line(c + Vector2(0, head_r), Vector2(c.x, box.end.y), guide, 3.0)
			DoodleSkin.draw_head(self, c, head_r, studio.strokes(), Ink.PLAYER, 0.0, 77, 1.0, 0.0)
		elif part == "free":
			# A faint stick Doodle for scale, and the ground line to stand the drawing on.
			var h := side
			var feet := Vector2(c.x, box.end.y)
			var hip := feet + Vector2(0, -0.46 * h)
			var neck := hip + Vector2(0, -0.33 * h)
			Ink.arc(self, neck + Vector2(0, -0.115 * h), 0.1 * h, 0.0, TAU, 24, guide, 3.0)
			draw_line(neck, hip, guide, 3.0)
			for sgn in [-1.0, 1.0]:
				draw_line(hip, feet + Vector2(sgn * 0.1 * h, 0), guide, 3.0)
				draw_line(hip.lerp(neck, 0.88), hip + Vector2(sgn * 0.16 * h, -0.02 * h), guide, 3.0)
			draw_line(Vector2(box.position.x, box.end.y - 2), Vector2(box.end.x, box.end.y - 2), Color(Ink.PLAYER, 0.5), 4.0)
			DoodleSkin.draw_free(self, feet, h, studio.strokes(), Ink.PLAYER, 0.0, 77, 1.0, 0.0)
		else:
			# The bone runs down the middle; arms and legs bend halfway.
			var top := Vector2(r.get_center().x, r.position.y)
			var bottom := Vector2(r.get_center().x, r.end.y)
			draw_rect(r, Color(Ink.PLAYER, 0.06))
			if studio.keeps_line():
				draw_line(top, bottom, guide, 5.0)
			if part != "torso":
				Ink.disc(self, top.lerp(bottom, 0.5), 7.0, guide)
			_paint_ends(part, top, bottom, Color(Ink.PLAYER, 0.4))
			var head_r := r.size.y * 0.1 / float(DoodleSkin.LENGTH[part])
			DoodleSkin.draw_part(self, PackedVector2Array([top, bottom]), part, studio.strokes(), Ink.PLAYER, 0.0, head_r, 77, 1.0, 0.0)
		if hint_on():
			_paint_hint(part, c, side, box, r)
		draw_rect(box, Ink.PLAYER, false, 3.0)

	## True while the empty board shows a pencil drawing where to draw (instead of words).
	func hint_on() -> bool:
		return not sticker_view() and studio.strokes().is_empty() and not studio.mode_locked(studio.mode())

	## The path the hint's pencil draws for `part`: the head's dashed circle, a ground line and a
	## blob standing on it (Draw anything), or a sleeve down the bone (body, arm, leg).
	func hint_path(part: String, c: Vector2, side: float, box: Rect2, r: Rect2) -> PackedVector2Array:
		var pts := PackedVector2Array()
		if part == "head":
			var hr := side * 0.5 / DoodleSkin.SPAN
			for i in 33:
				pts.append(c + Vector2.from_angle(-PI * 0.5 + TAU * 1.04 * i / 32.0) * hr)
		elif part == "free":
			var y := box.end.y - 8.0
			pts.append(Vector2(box.position.x + side * 0.12, y))
			pts.append(Vector2(box.end.x - side * 0.12, y))
			# Then up into a round blob sitting on the line, like a quick scribbled creature.
			var bc := Vector2(c.x, y - side * 0.17)
			for i in 29:
				var a := PI * 0.5 + TAU * 1.05 * i / 28.0
				pts.append(bc + Vector2(cos(a) * side * 0.15, sin(a) * side * 0.17))
		else:
			var w := r.size.x * 0.3
			var t := Vector2(r.get_center().x, r.position.y + r.size.y * 0.1)
			var b := Vector2(r.get_center().x, r.end.y - r.size.y * 0.1)
			pts.append_array(PackedVector2Array([t + Vector2(-w * 0.8, 0), b + Vector2(-w, 0), b + Vector2(w, 0), t + Vector2(w * 0.8, 0)]))
		return pts

	## A looping pencil that draws `hint_path` in faint ink, then lifts off and fades.
	func _paint_hint(part: String, c: Vector2, side: float, box: Rect2, r: Rect2) -> void:
		const LOOP := 3.2
		var k := fmod(_hint_t, LOOP) / LOOP
		var reveal := smoothstep(0.08, 0.72, k)
		var alpha := clampf(minf(k / 0.08, (1.0 - k) / 0.15), 0.0, 1.0)
		var path := hint_path(part, c, side, box, r)
		var drawn := Ink.trim(path, reveal)
		if reveal > 0.0 and drawn.size() >= 2:
			Ink.stroke(self, drawn, Color(Ink.PLAYER, 0.45 * alpha), 4.0, 83, 0.8)
		var tip := drawn[drawn.size() - 1]
		# Drawing: the point touches the paper; before and after it hovers a little above.
		var lift := 0.0 if reveal > 0.0 and reveal < 1.0 else 10.0
		tip += Vector2(0, -lift)
		if alpha > 0.02:
			var shade := Color(Ink.DARK_INK, alpha)
			Pics.pencil(self, tip + Vector2(0.5, -1.0).normalized() * side * 0.2, tip, 87, shade, maxf(12.0, side * 0.035))

	## Little pictures at the ends of a body part's bone, where the drawing joins the Doodle:
	## the head over the body, a joint at the shoulder / hip, a hand, a foot.
	func _paint_ends(part: String, top: Vector2, bottom: Vector2, col: Color) -> void:
		if part == "torso":
			Ink.arc(self, top + Vector2(0, 2), 12.0, 0.15, PI - 0.15, 10, col, 3.0)
			for sgn in [-1.0, 1.0]:
				draw_line(bottom + Vector2(0, -16), bottom + Vector2(sgn * 14.0, 0), col, 3.0)
		else:
			Ink.disc(self, top + Vector2(0, 8), 6.0, col)
			if part == "arm":
				Ink.arc(self, bottom + Vector2(0, -14), 9.0, 0.0, TAU, 14, col, 3.0)
			else:
				draw_line(bottom + Vector2(0, -8), bottom + Vector2(20, -8), col, 4.0)

	## Over the Doodle: the bin, the selected sticker's dashed box and handle, the peel-off ring.
	func _draw_over(ci: Control) -> void:
		if not sticker_view():
			return
		var grabbing := _grab >= 0 and _moved and not _turning
		var tr := trash_rect()
		var over_bin := grabbing and tr.has_point(get_local_mouse_position())
		_paint_bin(ci, tr, 0.9 if grabbing else 0.3, over_bin)
		var sel := studio.selected_sticker()
		if sel < 0 or sel >= studio.stickers().size():
			return
		var pose := studio.sticker_pose(sel)
		var c: Vector2 = pose[0]
		var rot: float = pose[1]
		var half: Vector2 = (pose[2] as Vector2) + Vector2(8, 8)
		var corners := [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y)]
		var col := Color(Ink.HIGHLIGHT.darkened(0.2), 0.9)
		for k in 4:
			var a: Vector2 = c + (corners[k] as Vector2).rotated(rot)
			var b: Vector2 = c + (corners[(k + 1) % 4] as Vector2).rotated(rot)
			ci.draw_dashed_line(a, b, col, 2.5, 9.0)
		# The handle: a round knob with a curled arrow (turn) and a stretch arrow (size).
		var h := _handle(sel)
		Ink.disc(ci, h, 17.0, Ink.PAPER)
		Ink.arc(ci, h, 17.0, 0.0, TAU, 20, Ink.PLAYER, 2.5)
		Ink.arc(ci, h, 9.0, -PI * 0.9, PI * 0.4, 10, Ink.PLAYER, 2.5)
		var tip := h + Vector2.from_angle(PI * 0.4) * 9.0
		ci.draw_line(tip, tip + Vector2(-6, -1), Ink.PLAYER, 2.5)
		ci.draw_line(tip, tip + Vector2(1, -6), Ink.PLAYER, 2.5)
		if _grab == sel and not _moved and not _turning and _hold > 0.15:
			# Holding still: a ring fills up, then the sticker peels off.
			var k := clampf((_hold - 0.15) / (HOLD - 0.15), 0.0, 1.0)
			Ink.arc(ci, c, maxf(half.x, half.y) + 10.0, -PI * 0.5, -PI * 0.5 + TAU * k, 28, Color(Ink.HIT, 0.85), 5.0)

	## A pencil waste-paper bin; its lid lifts when a sticker hovers over it.
	func _paint_bin(ci: Control, r: Rect2, alpha: float, open: bool) -> void:
		var col := Color(Ink.HIT if open else Ink.PLAYER, alpha)
		var top := r.position.y + 18.0
		var body := PackedVector2Array([Vector2(r.position.x + 8, top), Vector2(r.end.x - 8, top),
			Vector2(r.end.x - 14, r.end.y), Vector2(r.position.x + 14, r.end.y), Vector2(r.position.x + 8, top)])
		Ink.fill(ci, body.slice(0, 4), Color(Ink.PAPER, alpha))
		Ink.stroke(ci, body, col, 3.0, 61, 0.5)
		for k in 3:
			var x := lerpf(r.position.x + 22, r.end.x - 22, k / 2.0)
			Ink.stroke(ci, PackedVector2Array([Vector2(x, top + 9), Vector2(x, r.end.y - 8)]), col, 2.0, 63 + k, 0.3)
		var lid_y := top - (12.0 if open else 4.0)
		var tilt := -0.35 if open else 0.0
		var lc := Vector2(r.get_center().x, lid_y)
		var la := lc + Vector2(-r.size.x * 0.5 + 2, 0).rotated(tilt)
		var lb := lc + Vector2(r.size.x * 0.5 - 2, 0).rotated(tilt)
		Ink.stroke(ci, PackedVector2Array([la, lb]), col, 4.0, 67, 0.3)
		Ink.stroke(ci, PackedVector2Array([lc + Vector2(-7, -6).rotated(tilt), lc + Vector2(7, -6).rotated(tilt)]), col, 3.0, 69, 0.2)


# --- the sticker drawer ------------------------------------------------------

## The drawer at the bottom: a handle (the first few owned pieces and an arrow) that opens a
## tray of picture tiles, one per owned piece. Nothing owned yet: three padlocked ghosts.
class Drawer extends VBoxContainer:
	var studio: DoodleStudio
	var _handle: DrawerHandle
	var _scroll: ScrollContainer
	var _grid: GridContainer
	var _shake := 0.0

	func _ready() -> void:
		add_theme_constant_override("separation", 6)
		_handle = DrawerHandle.new()
		_handle.drawer = self
		add_child(_handle)
		_scroll = ScrollContainer.new()
		_scroll.name = "Tray"
		_scroll.custom_minimum_size = Vector2(0, StickerTile.SIZE * 2 + 18)
		_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_scroll.visible = false
		add_child(_scroll)
		_grid = GridContainer.new()
		_grid.add_theme_constant_override("h_separation", 8)
		_grid.add_theme_constant_override("v_separation", 8)
		_scroll.add_child(_grid)
		rebuild()

	func is_open() -> bool:
		return _scroll.visible

	func set_open(on: bool) -> void:
		_scroll.visible = on
		_handle.queue_redraw()

	func toggle() -> void:
		Audio.play("page")
		studio.open_drawer(not is_open())

	## One tile per owned piece (two rows, scrolling sideways).
	func rebuild() -> void:
		for c in _grid.get_children():
			c.queue_free()
		var ids := studio.sticker_ids()
		var locked := ids.is_empty()
		if locked:
			ids.assign(["top_hat", "t_shirt", "sneakers"])
		_grid.columns = maxi(1, ceili(ids.size() / 2.0)) if ids.size() > 6 else maxi(1, ids.size())
		for id in ids:
			var t := StickerTile.new()
			t.id = id
			t.studio = studio
			t.locked = locked
			_grid.add_child(t)
		_handle.queue_redraw()

	## The first tile's centre (global), for the drawer's little finger.
	func first_tile() -> Vector2:
		for t in _grid.get_children():
			if t is StickerTile and not t.is_queued_for_deletion():
				return (t as Control).get_global_rect().get_center()
		return global_position

	## A little no-shake: the drawer is full, or nothing to stick yet.
	func shake() -> void:
		_shake = 1.0
		Audio.play("block")

	func _process(delta: float) -> void:
		if _shake > 0.0:
			_shake = maxf(0.0, _shake - delta * 3.0)
			_grid.position.x = sin(_shake * 40.0) * 8.0 * _shake


## The drawer's handle: a paper tab with the first owned pieces peeking out and an arrow.
class DrawerHandle extends Control:
	var drawer: Drawer
	var _t := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(0, 64)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			drawer.toggle()
			accept_event()

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var studio := drawer.studio
		var open := drawer.is_open()
		var r := Rect2(Vector2(0, 4), size - Vector2(0, 4))
		var tab := PackedVector2Array([r.position + Vector2(0, r.size.y), r.position + Vector2(10, 0),
			Vector2(r.end.x - 10, r.position.y), r.end])
		Ink.fill(self, tab, Color(Ink.HIGHLIGHT, 0.35) if not open else Color(Ink.PLAYER, 0.06))
		Ink.stroke(self, tab, Ink.PLAYER, 3.0, 41, 0.6)
		var ids := studio.sticker_ids()
		# A gentle bob until the first sticker is placed, so the eye finds the drawer.
		var bob := 0.0
		if not open and not DoodleStudio.STICKER_HINT in Sketchbook.hints_seen and not ids.is_empty():
			bob = absf(sin(_t * 3.0)) * -6.0
		var x := 46.0
		for id in ids.slice(0, 5):
			var art := DoodleSkin.sticker_art(id)
			var half: Vector2 = art["half"]
			var px := minf(22.0 / half.x, 22.0 / half.y)
			DoodleSkin.draw_sticker(self, Vector2(x, r.get_center().y + bob), px, id, 0.0, Ink.PLAYER, 5)
			x += 56.0
		if ids.is_empty():
			DoodleSkin.draw_sticker(self, Vector2(x, r.get_center().y), 7.0, "top_hat", 0.0, Color(Ink.PLAYER, 0.3), 5)
			Padlock.paint(self, Vector2(x + 16, r.get_center().y + 10), 0.8, Ink.PLAYER)
		# The arrow: up to open, down to shut.
		var a := Vector2(r.end.x - 40, r.get_center().y)
		var d := 9.0 if open else -9.0
		Ink.stroke(self, PackedVector2Array([a + Vector2(-14, -d * 0.6), a + Vector2(0, d * 0.6), a + Vector2(14, -d * 0.6)]),
			Ink.PLAYER, 4.0, 47, 0.3)


## One owned piece in the drawer. Tap: stick it where it's worn. Drag it out (up, on a touch
## screen, so sideways still scrolls the tray): stick it where it's dropped.
class StickerTile extends Control:
	const SIZE := 84.0
	var id := ""
	var studio: DoodleStudio
	var locked := false
	var _down := false
	var _from := Vector2.ZERO
	var _dragging := false

	func _init() -> void:
		custom_minimum_size = Vector2(SIZE, SIZE)
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_down = true
				_dragging = false
				_from = event.position
			elif _down:
				_down = false
				if _dragging:
					_dragging = false
					studio.drop_tile(id, event.global_position)
					accept_event()
				elif event.position.distance_to(_from) < 14.0:
					if locked or studio.place_sticker(id) < 0:
						studio._drawer.shake()
					accept_event()
				queue_redraw()
		elif event is InputEventMouseMotion and _down and not locked:
			var mv: Vector2 = event.position - _from
			if not _dragging and mv.length() > 14.0 and not studio.stickers_full() \
					and (not DisplayServer.is_touchscreen_available() or absf(mv.y) > absf(mv.x)):
				_dragging = true
			if _dragging:
				studio.drag_tile(id, event.global_position)
				accept_event()
			queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2(3, 3), size - Vector2(6, 6))
		Ink.fill(self, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
			DoodleStudio.card())
		var faded := locked or studio.stickers_full() or _dragging
		var ink := Color(Ink.PLAYER, 0.3 if faded else 1.0)
		var box := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position])
		Ink.stroke(self, box, ink, 2.5, id.hash() % 97, 0.6)
		var art := DoodleSkin.sticker_art(id)
		if art.is_empty():
			return
		var half: Vector2 = art["half"]
		var px := minf((r.size.x * 0.5 - 10.0) / half.x, (r.size.y * 0.5 - 10.0) / half.y)
		DoodleSkin.draw_sticker(self, r.get_center(), px, id, 0.0, ink, 7)
		if locked:
			Padlock.paint(self, r.end - Vector2(16, 18), 0.9, Ink.PLAYER)


## On top of the whole Studio: the piece being dragged out of the drawer, and the first-time
## finger that drags a piece from the drawer onto the Doodle's head.
class Ghost extends Control:
	const LOOP := 2.6
	var studio: DoodleStudio
	var _t := 0.0
	var _finger: Node2D
	var _trail: Array = []
	var _alpha := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_finger = Node2D.new()
		_finger.draw.connect(func() -> void:
			FINGER.draw(_finger, _finger.position, _trail, _alpha, Ink.HIGHLIGHT))
		_finger.visible = false
		add_child(_finger)

	func tick(delta: float) -> void:
		_t += delta
		_finger.visible = studio.show_hint()
		if _finger.visible:
			var k := fmod(_t, LOOP) / LOOP
			var from := studio.first_tile()
			var hr := studio.doll_px()
			var to := studio.canvas_head() + Vector2(0, -hr * 1.4)
			var move := smoothstep(0.15, 0.7, k)
			var lift := sin(move * PI) * 60.0
			_finger.position = from.lerp(to, move) + Vector2(0, -lift)
			_alpha = clampf(minf(k / 0.08, (1.0 - k) / 0.12), 0.0, 1.0)
			FINGER.track(_trail, _finger.position, delta)
			_finger.queue_redraw()
		queue_redraw()

	func _draw() -> void:
		var id := studio.dragging_tile()
		var at := studio.drag_pos()
		var alpha := 1.0
		var ids := studio.sticker_ids()
		if id == "" and _finger.visible and not ids.is_empty():
			id = ids[0]
			at = _finger.position + Vector2(0, -10)
			alpha = _alpha * 0.8
		if id == "":
			return
		var art := DoodleSkin.sticker_art(id)
		if art.is_empty():
			return
		var px := studio.doll_px()
		# Lifted off the page: a soft shadow under the piece.
		Ink.disc(self, at + Vector2(5, 8), minf((art["half"] as Vector2).x, (art["half"] as Vector2).y) * px * 0.6, Color(0, 0, 0, 0.07 * alpha))
		DoodleSkin.draw_sticker(self, at, px, id, 0.0, Color(Ink.PLAYER, alpha), 9)


# --- colour swatch -----------------------------------------------------------

class Swatch extends Control:
	signal tapped
	var hex := ""
	var group := ""
	var studio: DoodleStudio

	func _init() -> void:
		custom_minimum_size = Vector2(52, 52)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			Audio.play("tap")
			tapped.emit()
			accept_event()

	func _draw() -> void:
		var c := size * 0.5
		var col := Ink.PLAYER if hex == "" or hex == "ink" else Color(hex)
		var shut := studio != null and studio.locked(group, hex)
		if studio and studio.selected(group, hex):
			Ink.disc(self, c, 25.0, Ink.HIGHLIGHT)
		if shut:
			# Greyed out: a faded swatch with a pencil padlock on it.
			var grey := col.lerp(Color(0.6, 0.6, 0.6), 0.55)
			grey.a = 0.45
			Ink.disc(self, c, 18.0, grey)
			Ink.arc(self, c, 18.0, 0.0, TAU, 24, Color(Ink.PLAYER, 0.4), 2.0)
			Padlock.paint(self, c + Vector2(9, 9), 0.6, Ink.PLAYER)
		else:
			Ink.disc(self, c, 18.0, col)
			Ink.arc(self, c, 18.0, 0.0, TAU, 24, Ink.PLAYER, 2.0)


# --- padlock -----------------------------------------------------------------

## A small padlock drawn in pencil: a wobbly shackle, a hand-drawn body and a keyhole.
class Padlock extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(22, 26)

	func _draw() -> void:
		var s := minf(size.x / 22.0, size.y / 26.0)
		Padlock.paint(self, size * 0.5, s, Ink.PLAYER)

	## Draws the padlock centred on `c`; `s` 1.0 is about 22 x 26 px.
	static func paint(ci: CanvasItem, c: Vector2, s: float, ink: Color) -> void:
		var w := 18.0 * s
		var h := 13.0 * s
		var top := c.y - h * 0.5 + 5.0 * s
		var lw := maxf(1.5, 2.4 * s)
		# The shackle: a wobbly arch over the body.
		var arch := PackedVector2Array()
		for i in 9:
			var a := PI + PI * i / 8.0
			arch.append(Vector2(c.x, top) + Vector2(cos(a) * 6.0 * s, sin(a) * 8.0 * s))
		arch.insert(0, Vector2(c.x - 6.0 * s, top + 1.0 * s))
		arch.append(Vector2(c.x + 6.0 * s, top + 1.0 * s))
		Ink.stroke(ci, arch, ink, lw, 31, 0.5 * s)
		# The body: paper inside, a pencil outline that overshoots its start a little.
		var r := Rect2(c.x - w * 0.5, top, w, h)
		Ink.fill(ci, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), Ink.PAPER)
		var box := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end,
				Vector2(r.position.x, r.end.y), r.position, r.position + Vector2(3.0 * s, -0.6 * s)])
		Ink.stroke(ci, box, ink, lw, 57, 0.6 * s, 1.0)
		# The keyhole.
		Ink.disc(ci, r.get_center() + Vector2(0, -1.0 * s), 1.9 * s, ink)
		ci.draw_line(r.get_center() + Vector2(0, -1.0 * s), r.get_center() + Vector2(0, 3.2 * s), ink, maxf(1.2, 1.6 * s))


## A tool's picture, drawn in pencil on its button (or as a caption): pens ("width", one dot
## of the pen's size, in the pen colour), "eraser", "bucket" (in the pen colour), "templates",
## "mirror", "undo", "clear" (a crumpled page), "pen" and "body" (the two colour rows), "zoom"
## and "fight" (the previews), "part_head/torso/arm/leg", "keep" (the stick line), "mode_free"
## and "mode_parts", "classic" and "save". A tool that's on gets a highlighter blob behind it.
class ToolIcon extends Control:
	var kind := ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_delta: float) -> void:
		if kind in ["bucket", "width", "pen", "body"]:
			queue_redraw() # Follows the pen / body colour.

	func _p(c: Vector2, s: float, list: Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for v: Vector2 in list:
			out.append(c + v * s)
		return out

	func _draw() -> void:
		var c := size * 0.5
		var s := minf(size.x, size.y) / 46.0 ## 1.0: drawn in a 46 px box.
		var parent := get_parent() as Control
		var ink := Ink.DARK_INK if kind == "save" else Ink.PLAYER
		var lw := maxf(2.0, 2.6 * s)
		var studio := _studio()
		var pen := Ink.PLAYER
		if studio and studio.pen_color() != "ink":
			pen = Color(studio.pen_color())
		if parent is Button and bool(parent.get_meta("on", false)):
			Ink.disc(self, c, 21.0 * s, Ink.HIGHLIGHT)
		match kind:
			"width":
				var w := float(parent.get_meta("width", DoodleSkin.WIDTHS[1])) if parent else DoodleSkin.WIDTHS[1]
				var k := 0
				for i in DoodleSkin.WIDTHS.size():
					if is_equal_approx(w, DoodleSkin.WIDTHS[i]):
						k = i
				var r := (3.0 + 4.5 * k) * s
				Ink.disc(self, c, r, pen)
				Ink.circle(self, c, r, ink, maxf(1.5, 1.8 * s), 7 + k, 0.4)
			"eraser":
				var t := Transform2D(-0.6, c)
				var body := t * _p(Vector2.ZERO, s, [Vector2(-15, -7), Vector2(15, -7), Vector2(15, 7), Vector2(-15, 7)])
				Ink.fill(self, body, Color("ef8f9a"))
				var sleeve := t * _p(Vector2.ZERO, s, [Vector2(-3, -7), Vector2(15, -7), Vector2(15, 7), Vector2(-3, 7)])
				Ink.fill(self, sleeve, Color("8fb3e0"))
				body.append(body[0])
				Ink.stroke(self, body, ink, lw, 3, 0.4)
				Ink.stroke(self, PackedVector2Array([sleeve[0], sleeve[3]]), ink, lw * 0.8, 5, 0.3)
				for i in 3:
					Ink.disc(self, c + Vector2(-12 + i * 5, 16 + (i % 2) * 2) * s, 1.4 * s, Color(ink, 0.6))
			"bucket":
				var paint := pen
				# A tipped pail pouring a drop of paint.
				var body := PackedVector2Array([c + Vector2(-13, -8), c + Vector2(9, -8), c + Vector2(6, 13), c + Vector2(-10, 13)])
				var tilt := Transform2D(-0.35, c) * Transform2D(0.0, -c)
				body = tilt * body
				Ink.fill(self, PackedVector2Array([body[0], body[1], body[1].lerp(body[2], 0.35), body[0].lerp(body[3], 0.35)]), paint)
				Ink.stroke(self, PackedVector2Array([body[0], body[1], body[2], body[3], body[0]]), ink, 2.5, 11, 0.4)
				var handle := PackedVector2Array()
				for i in 9:
					var a := PI + PI * i / 8.0
					handle.append(tilt * (c + Vector2(-2, -8) + Vector2(cos(a) * 11.0, sin(a) * 9.0)))
				Ink.stroke(self, handle, ink, 2.0, 13, 0.3)
				Ink.disc(self, c + Vector2(15, 4), 4.0, paint)
				Ink.disc(self, c + Vector2(16, 13), 3.0, paint)
			"templates":
				# Three cards fanned out, a little cat face on the top one.
				for k in 3:
					var off := Vector2(-8 + k * 6, -4 + k * 3)
					var r := Rect2(c + off - Vector2(11, 14), Vector2(22, 26))
					var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
					Ink.fill(self, pts, DoodleStudio.card())
					pts.append(r.position)
					Ink.stroke(self, pts, ink, 2.0, 21 + k, 0.3)
				var f := c + Vector2(4, 4)
				Ink.stroke(self, PackedVector2Array([f + Vector2(-7, -2), f + Vector2(-6, -9), f + Vector2(-2, -5), f + Vector2(2, -5),
					f + Vector2(6, -9), f + Vector2(7, -2), f + Vector2(4, 5), f + Vector2(-4, 5), f + Vector2(-7, -2)]), ink, 1.8, 29, 0.2)
				Ink.disc(self, f + Vector2(-3, -1), 1.4, ink)
				Ink.disc(self, f + Vector2(3, -1), 1.4, ink)
			"mirror":
				# Half a heart, a dashed fold, and its faint mirror image.
				var half := [Vector2(0, 14), Vector2(-9, 5), Vector2(-14, -3), Vector2(-13, -10), Vector2(-8, -14), Vector2(-3, -13), Vector2(0, -8)]
				Ink.stroke(self, _p(c, s, half), ink, lw, 31, 0.3)
				var back: Array = []
				for v: Vector2 in half:
					back.append(Vector2(-v.x, v.y))
				Ink.stroke(self, _p(c, s, back), Color(ink, 0.4), lw, 33, 0.3)
				for i in 5:
					draw_line(c + Vector2(0, -18 + i * 8) * s, c + Vector2(0, -14 + i * 8) * s, Color(ink, 0.7), maxf(1.5, 1.6 * s))
			"undo":
				var pts := PackedVector2Array()
				for i in 13:
					var a := lerpf(-PI * 0.05, -PI * 1.0, i / 12.0)
					pts.append(c + Vector2(2, 6) * s + Vector2(cos(a) * 13.0, sin(a) * 11.0) * s)
				Ink.stroke(self, pts, ink, lw * 1.1, 41, 0.3)
				var tip := pts[pts.size() - 1]
				Ink.stroke(self, PackedVector2Array([tip + Vector2(-6, -7) * s, tip, tip + Vector2(7, -4) * s]), ink, lw * 1.1, 43, 0.2)
			"clear":
				# A crumpled ball of paper: a lumpy outline and creases.
				var ball := PackedVector2Array()
				for i in 11:
					var a := TAU * i / 10.0
					ball.append(c + Vector2.from_angle(a) * (13.0 + (3.0 if i % 2 == 0 else -1.5)) * s)
				Ink.fill(self, ball, DoodleStudio.card())
				ball.append(ball[0])
				Ink.stroke(self, ball, ink, lw, 51, 0.4)
				Ink.stroke(self, _p(c, s, [Vector2(-9, -6), Vector2(-2, -1), Vector2(3, -9)]), Color(ink, 0.6), lw * 0.7, 53, 0.3)
				Ink.stroke(self, _p(c, s, [Vector2(-6, 8), Vector2(1, 3), Vector2(9, 6)]), Color(ink, 0.6), lw * 0.7, 55, 0.3)
				Ink.stroke(self, _p(c, s, [Vector2(-2, -1), Vector2(1, 3)]), Color(ink, 0.6), lw * 0.7, 57, 0.2)
			"pen":
				# A fountain pen nib, pointing down, its tip wet with the pen colour.
				var nib := _p(c, s, [Vector2(0, 17), Vector2(-10, -2), Vector2(-7, -15), Vector2(7, -15), Vector2(10, -2)])
				Ink.fill(self, nib, DoodleStudio.card())
				Ink.fill(self, _p(c, s, [Vector2(0, 17), Vector2(-5, 7), Vector2(5, 7)]), pen)
				nib.append(nib[0])
				Ink.stroke(self, nib, ink, lw, 61, 0.3)
				Ink.stroke(self, _p(c, s, [Vector2(0, 15), Vector2(0, -3)]), ink, maxf(1.5, 1.6 * s), 63, 0.1)
				Ink.circle(self, c + Vector2(0, -4) * s, 2.4 * s, ink, maxf(1.5, 1.6 * s), 65, 0.2)
				Ink.disc(self, c + Vector2(0, 21) * s, 2.5 * s, pen)
			"body":
				# A Doodle's body inked in the body colour (the classic ink when none).
				var hex := studio.body() if studio else ""
				var col := Ink.PLAYER if hex == "" else Color(hex)
				var head := c + Vector2(0, -14) * s
				Ink.disc(self, head, 6.0 * s, Ink.PAPER)
				Ink.circle(self, head, 6.0 * s, col, lw, 71, 0.3)
				var w := maxf(3.0, 4.0 * s)
				Ink.stroke(self, _p(c, s, [Vector2(0, -8), Vector2(0, 8)]), col, w, 73, 0.2)
				Ink.stroke(self, _p(c, s, [Vector2(-10, 4), Vector2(0, -4), Vector2(10, 4)]), col, w, 75, 0.2)
				Ink.stroke(self, _p(c, s, [Vector2(-8, 21), Vector2(0, 8), Vector2(8, 21)]), col, w, 77, 0.2)
			"zoom":
				# A magnifying glass over a little head.
				var g := c + Vector2(-4, -2) * s
				Ink.disc(self, g, 12.0 * s, Color(Ink.HIGHLIGHT, 0.35))
				Ink.circle(self, g, 6.0 * s, Color(ink, 0.7), maxf(1.5, 1.8 * s), 81, 0.2)
				Ink.circle(self, g, 12.0 * s, ink, lw, 83, 0.4)
				Ink.stroke(self, _p(c, s, [Vector2(5, 7), Vector2(16, 18)]), ink, lw * 1.8, 85, 0.2)
			"fight":
				# Two crossed swords.
				for sgn in [-1.0, 1.0]:
					var a := c + Vector2(sgn * -14, 14) * s
					var b := c + Vector2(sgn * 13, -15) * s
					Ink.stroke(self, PackedVector2Array([a.lerp(b, 0.2), b]), ink, lw * 1.2, 91 + int(sgn), 0.2)
					var d := (b - a).normalized()
					var n := Vector2(-d.y, d.x)
					var guard := a.lerp(b, 0.2)
					Ink.stroke(self, PackedVector2Array([guard - n * 6.0 * s, guard + n * 6.0 * s]), ink, lw * 1.2, 95 + int(sgn), 0.2)
					Ink.stroke(self, PackedVector2Array([a, guard]), Color("a0703a"), lw * 1.6, 97, 0.1)
			"part_head", "part_torso", "part_arm", "part_leg":
				_paint_figure(c, s, ink, lw, kind.trim_prefix("part_"))
			"keep":
				# The stick line through a drawn sleeve: solid when kept, a faint dotted line when not.
				var on := studio != null and studio.keeps_line() and studio._part != "head"
				Ink.stroke(self, _p(c, s, [Vector2(-8, -17), Vector2(-11, 17)]), Color(ink, 0.5), lw * 0.8, 101, 0.6)
				Ink.stroke(self, _p(c, s, [Vector2(8, -17), Vector2(11, 17)]), Color(ink, 0.5), lw * 0.8, 103, 0.6)
				if on:
					Ink.stroke(self, _p(c, s, [Vector2(0, -21), Vector2(0, 21)]), ink, lw * 1.4, 105, 0.2)
				else:
					for i in 5:
						Ink.disc(self, c + Vector2(0, -18 + i * 9) * s, 1.6 * s, Color(ink, 0.6))
			"mode_free":
				# A free scribble: a loopy blob creature on a line, drawn in one go.
				var line := _p(c, s, [Vector2(-34, 18), Vector2(34, 18)])
				Ink.stroke(self, line, Color(ink, 0.5), lw * 0.8, 111, 0.3)
				var blob := PackedVector2Array()
				for i in 25:
					var a := PI * 0.5 + TAU * 1.06 * i / 24.0
					blob.append(c + Vector2(cos(a) * (15.0 + 2.0 * sin(a * 3.0)), sin(a) * 13.0 + 2.0) * s)
				Ink.stroke(self, blob, ink, lw, 113, 0.6)
				Ink.stroke(self, _p(c, s, [Vector2(-11, -8), Vector2(-9, -17), Vector2(-3, -11)]), ink, lw, 115, 0.3)
				Ink.stroke(self, _p(c, s, [Vector2(3, -11), Vector2(9, -17), Vector2(11, -8)]), ink, lw, 117, 0.3)
				Ink.disc(self, c + Vector2(-5, 0) * s, 1.8 * s, ink)
				Ink.disc(self, c + Vector2(5, 0) * s, 1.8 * s, ink)
				Ink.stroke(self, _p(c, s, [Vector2(16, 6), Vector2(26, -2), Vector2(24, -10)]), ink, lw, 119, 0.5)
			"mode_parts":
				# The stick figure, dressed: a party hat and a striped shirt.
				_paint_figure(c, s, ink, lw, "")
				var head := c + Vector2(0, -12) * s
				Ink.fill(self, _p(head, s, [Vector2(-6, -6), Vector2(0, -19), Vector2(6, -6)]), Color("f2c12e"))
				Ink.stroke(self, _p(head, s, [Vector2(-6, -6), Vector2(0, -19), Vector2(6, -6), Vector2(-6, -6)]), ink, maxf(1.5, 1.8 * s), 121, 0.2)
				Ink.stroke(self, _p(c, s, [Vector2(-5, -1), Vector2(5, -1)]), Ink.HIT, lw * 1.2, 123, 0.2)
				Ink.stroke(self, _p(c, s, [Vector2(-5, 5), Vector2(5, 5)]), Ink.HIT, lw * 1.2, 125, 0.2)
			"classic":
				# The plain stick Doodle with a curly arrow back to it.
				_paint_figure(c + Vector2(8, 0) * s, s, ink, lw, "")
				var pts := PackedVector2Array()
				for i in 11:
					var a := lerpf(PI * 0.15, PI * 1.6, i / 10.0)
					pts.append(c + Vector2(-20, -2) * s + Vector2.from_angle(a) * 9.0 * s)
				Ink.stroke(self, pts, ink, lw, 131, 0.2)
				var tip := pts[pts.size() - 1]
				Ink.stroke(self, PackedVector2Array([tip + Vector2(-6, -3) * s, tip, tip + Vector2(-1, 6) * s]), ink, lw, 133, 0.1)
			"save":
				Pics.tick(self, c + Vector2(0, 2) * s, 34.0 * s, ink, 141, 1.0, maxf(4.0, 5.0 * s))

	## A little stick Doodle; `bold` ("head", "torso", "arm", "leg") is drawn in full ink and
	## thick, the rest faint. "" draws it all plainly.
	func _paint_figure(c: Vector2, s: float, ink: Color, lw: float, bold: String) -> void:
		var faint := Color(ink, 0.3) if bold != "" else ink
		var strong := maxf(3.5, 4.5 * s)
		var head := c + Vector2(0, -12) * s
		var neck := c + Vector2(0, -6) * s
		var hip := c + Vector2(0, 9) * s
		var hr := 6.0 * s
		var hc: Color = ink if bold == "head" else faint
		if bold == "head":
			Ink.disc(self, head, hr + 1.0, Color(ink, 0.2))
		Ink.circle(self, head, hr, hc, strong if bold == "head" else lw, 151, 0.3)
		Ink.stroke(self, PackedVector2Array([neck, hip]), ink if bold == "torso" else faint, strong if bold == "torso" else lw, 153, 0.2)
		for sgn in [-1.0, 1.0]:
			var arm := PackedVector2Array([neck + Vector2(0, 2) * s, c + Vector2(sgn * 7, 3) * s, c + Vector2(sgn * 11, 9) * s])
			Ink.stroke(self, arm, ink if bold == "arm" else faint, strong if bold == "arm" else lw, 155 + int(sgn), 0.2)
			var leg := PackedVector2Array([hip, c + Vector2(sgn * 5, 16) * s, c + Vector2(sgn * 7, 23) * s])
			Ink.stroke(self, leg, ink if bold == "leg" else faint, strong if bold == "leg" else lw, 159 + int(sgn), 0.2)

	func _studio() -> DoodleStudio:
		var n := get_parent()
		while n and not n is DoodleStudio:
			n = n.get_parent()
		return n as DoodleStudio


## One starter drawing in the template picker: its picture on a card (a padlock without Pro).
class TemplateThumb extends Control:
	signal tapped
	var id := ""
	var locked := false
	var _down := false
	var _from := Vector2.ZERO

	func _init() -> void:
		custom_minimum_size = Vector2(150, 170)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_down = true
				_from = event.position
			elif _down:
				_down = false
				if event.position.distance_to(_from) < 14.0:
					tapped.emit()
			accept_event()

	func _draw() -> void:
		var r := Rect2(Vector2(4, 4), size - Vector2(8, 8))
		Ink.fill(self, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
			DoodleStudio.card())
		var box := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position])
		Ink.stroke(self, box, Ink.PLAYER, 2.5, id.hash() % 89, 0.6)
		var h := r.size.y - 26.0
		var feet := Vector2(r.get_center().x, r.end.y - 12.0)
		Ink.stroke(self, PackedVector2Array([Vector2(r.position.x + 12, feet.y + 2), Vector2(r.end.x - 12, feet.y + 2)]),
			Color(Ink.PLAYER, 0.3), 2.0, 5, 0.4)
		DoodleSkin.draw_free(self, feet, h, DoodleTemplates.strokes(id), Color(Ink.PLAYER, 0.45 if locked else 1.0), 0.0, 17, 1.0, 0.3)
		if locked:
			Padlock.paint(self, r.end - Vector2(18, r.size.y - 20), 1.0, Ink.PLAYER)
