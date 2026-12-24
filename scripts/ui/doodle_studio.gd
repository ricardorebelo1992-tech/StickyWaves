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

signal closed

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
var _canvas: StudioCanvas
var _big: StickFigure
var _small: StickFigure
var _note: Label
var _pro_note: Label
var _paywall: Control
var _time := 0.0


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
	if _mode == "parts" and not DoodleSkin.has_drawing({"mode": "parts", "head": _parts["head"], "torso": _parts["torso"], "arm": _parts["arm"], "leg": _parts["leg"]}):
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
	title.text = "Doodle Studio"
	title.add_theme_font_size_override("font_size", 46)
	col.add_child(title)
	_pro_note = Label.new()
	_pro_note.text = "Free: pencil, fine and medium pens. Pro unlocks the rest."
	_pro_note.add_theme_font_size_override("font_size", 22)
	_pro_note.add_theme_color_override("font_color", Ink.PLAYER)
	col.add_child(_pro_note)
	_note = Label.new()
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.add_theme_font_size_override("font_size", 21)
	_note.modulate.a = 0.75
	col.add_child(_note)
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 8)
	col.add_child(modes)
	for m in [["free", "Draw anything"], ["parts", "Dress the Doodle"]]:
		var b := _tool_button(m[1], func() -> void: pick_mode(m[0]))
		b.set_meta("mode", m[0])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		modes.add_child(b)
	var parts_row := HFlowContainer.new()
	parts_row.name = "PartsRow"
	parts_row.add_theme_constant_override("h_separation", 8)
	parts_row.add_theme_constant_override("v_separation", 8)
	col.add_child(parts_row)
	for p in [["head", "Head"], ["torso", "Body"], ["arm", "Arms"], ["leg", "Legs"]]:
		var b := _tool_button(p[1], func() -> void: _part = p[0]; _changed_view())
		b.set_meta("part", p[0])
		parts_row.add_child(b)
	var keep := _tool_button("Stick line", func() -> void:
		if _part != "head":
			_keep[_part] = not bool(_keep[_part])
			_changed_view(), "keep")
	parts_row.add_child(keep)

	var row := HBoxContainer.new()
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
	_big = _preview(side, "Close up", 150.0, 5.0, Vector2(150, 260))
	_small = _preview(side, "In a fight", 76.0, 4.0, Vector2(150, 140))

	col.add_child(_label("Pen colour"))
	col.add_child(_swatches(DoodleSkin.COLORS, pick_color, "ink"))
	var tools := HFlowContainer.new()
	tools.add_theme_constant_override("h_separation", 8)
	tools.add_theme_constant_override("v_separation", 8)
	col.add_child(tools)
	var names := ["Fine", "Medium", "Bold"]
	for k in 3:
		var b := _tool_button(names[k], func() -> void: pick_width(DoodleSkin.WIDTHS[k]))
		b.set_meta("width", DoodleSkin.WIDTHS[k])
		tools.add_child(b)
	tools.add_child(_tool_button("Eraser", func() -> void: _eraser = not _eraser; _refresh_tools(), "eraser"))
	tools.add_child(_tool_button("Mirror", func() -> void: _mirror = not _mirror; _refresh_tools(), "mirror"))
	tools.add_child(_tool_button("Undo", _on_undo))
	tools.add_child(_tool_button("Clear", _on_clear))
	col.add_child(_label("Body ink"))
	col.add_child(_swatches(DoodleSkin.BODY_COLORS, pick_body, "body"))

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 10)
	col.add_child(bottom)
	var classic := _wide_button("Use the classic Doodle", _on_classic)
	bottom.add_child(classic)
	var save := _wide_button("Save my Doodle", _on_save)
	save.add_theme_color_override("font_color", Color("1d2340"))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#ffe066")
	sb.border_color = Ink.PLAYER
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(6)
	save.add_theme_stylebox_override("normal", sb)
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


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Ink.PAPER)
	var y := 40.0
	while y < size.y:
		draw_line(Vector2(0, y), Vector2(size.x, y), Ink.RULE, 1.0)
		y += 40.0
	draw_line(Vector2(56, 0), Vector2(56, size.y), Ink.MARGIN, 2.0)


# --- building blocks ---------------------------------------------------------

func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 26)
	return l


func _preview(parent: Control, caption: String, h: float, lw: float, box: Vector2) -> StickFigure:
	parent.add_child(_label(caption))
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
	_changed_view()


func selected(group: String, hex: String) -> bool:
	return hex == (_body if group == "body" else _color) and (group == "body" or not _eraser)


func _refresh_tools() -> void:
	for b in find_children("*", "Button", true, false):
		var on := false
		if b.has_meta("width"):
			on = not _eraser and is_equal_approx(float(b.get_meta("width")), _width)
		elif String(b.get_meta("tag", "")) == "eraser":
			on = _eraser
		elif String(b.get_meta("tag", "")) == "mirror":
			on = _mirror
		elif String(b.get_meta("tag", "")) == "keep":
			on = _part != "head" and bool(_keep.get(_part, true))
			(b as Button).disabled = _part == "head"
			(b as Button).text = "Stick line: " + ("on" if on else "off")
		elif b.has_meta("mode"):
			on = _mode == String(b.get_meta("mode"))
		elif b.has_meta("part"):
			on = _part == String(b.get_meta("part"))
		var toggles := b.has_meta("width") or b.has_meta("tag") or b.has_meta("mode") or b.has_meta("part")
		var shut := (b.has_meta("width") and width_locked(float(b.get_meta("width")))) \
				or (b.has_meta("mode") and mode_locked(String(b.get_meta("mode"))))
		(b as Button).modulate = Color(1, 1, 1) if not toggles or on or shut else Color(1, 1, 1, 0.45)
		# Locked tools are greyed (the padlock on them stays crisp).
		(b as Button).self_modulate = Color(0.55, 0.55, 0.55, 0.6) if shut and not on else Color(1, 1, 1)
		var lock := b.get_node_or_null("Padlock")
		if lock:
			(lock as Control).visible = shut
	if _pro_note:
		_pro_note.visible = not _pro()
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
	if _note:
		_note.text = {
			"free": "Draw anything: a dog, a robot, a wizard... It replaces the stick figure and hops around as one piece. Stand it on the bottom line.",
			"head": "Draw the head. The dashed circle is its usual size; go as big as the box.",
			"torso": "Draw the body, from the neck (top) to the hips (bottom): a shirt, armour, a cape...",
			"arm": "Draw an arm, from the shoulder (top) to the hand (bottom). Both arms wear it and bend at the elbow.",
			"leg": "Draw a leg, from the hip (top) to the foot (bottom). Both legs wear it and bend at the knee.",
		}[current()]
		if mode_locked(_mode):
			_note.text = "Your Draw anything Doodle stays as it is. Doodle Studio Pro lets you keep drawing it."
	_refresh_tools()
	_sync_previews()


func _draft() -> Dictionary:
	var d := {"on": true, "mode": _mode, "body": _body, "keep": _keep.duplicate()}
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
		_note.text = "That's a full page! Erase or undo something to keep drawing."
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
		var hit := false
		var flat: Array = st["p"]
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
	for f: StickFigure in [_big, _small]:
		if f == null:
			continue
		DoodleSkin.wear(f, _draft(), Ink.PLAYER)
	if _canvas:
		_canvas.queue_redraw()


func _on_save() -> void:
	var d := _draft()
	d["on"] = DoodleSkin.has_drawing(d)
	Sketchbook.skin = DoodleSkin.sanitize(d)
	Sketchbook.skin_changed.emit()
	Audio.play("upgrade")
	GameState.announce("Your Doodle is redrawn!" if DoodleSkin.active() else "Back to the classic Doodle.")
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


# --- the drawing board -------------------------------------------------------

class StudioCanvas extends Control:
	var studio: DoodleStudio
	var _drawing: Dictionary = {}
	var _down := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		resized.connect(queue_redraw)

	func _side() -> float:
		return minf(size.x, size.y)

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
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_down = event.pressed
			if event.pressed:
				var u := _to_unit(event.position)
				if studio.eraser_on():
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
		var box := Rect2(c - Vector2(side, side) * 0.5, Vector2(side, side))
		draw_rect(box, Color(1, 1, 1, 0.55) if not Ink.night else Color(1, 1, 1, 0.06))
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
			var ends: Array = {"torso": ["neck", "hips"], "arm": ["shoulder", "hand"], "leg": ["hip", "foot"]}[part]
			Ink.text(self, top + Vector2(0, 26), String(ends[0]), 22, Color(Ink.PLAYER, 0.45))
			Ink.text(self, bottom + Vector2(0, -10), String(ends[1]), 22, Color(Ink.PLAYER, 0.45))
			var head_r := r.size.y * 0.1 / float(DoodleSkin.LENGTH[part])
			DoodleSkin.draw_part(self, PackedVector2Array([top, bottom]), part, studio.strokes(), Ink.PLAYER, 0.0, head_r, 77, 1.0, 0.0)
		if studio.strokes().is_empty():
			Ink.text(self, c + Vector2(0, side * 0.32), "draw here", 30, Color(Ink.PLAYER, 0.35))
		draw_rect(box, Ink.PLAYER, false, 3.0)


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
