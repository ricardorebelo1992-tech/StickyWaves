class_name NotebookScreen
extends PanelContainer
## A notebook page that slides over the fight. Subclasses fill `body` in `rebuild()`.

signal close_requested

var body: VBoxContainer
var _dirty := true
var _paper: PaperBackdrop
var _closer: PageCloser
## The "what's this?" window over this page (tap something on a phone; see InfoNote).
var info := InfoNote.new()


func _init(title: String) -> void:
	# The favourite paper (Bookshop → Paper) lies first, under everything; the panel fits this
	# holder to its content rect and the backdrop spreads back out over the whole page.
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	_paper = PaperBackdrop.new()
	_paper.spread()
	holder.add_child(_paper)
	Store.equipped_changed.connect(_restyle)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	add_child(outer)
	var head_row := HBoxContainer.new()
	outer.add_child(head_row)
	var heading := Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size", 46)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_row.add_child(heading)
	head_row.add_child(Control.new()) # room under the dog-ear
	head_row.get_child(1).custom_minimum_size = Vector2(56, 0)
	# The dog-eared corner that closes the screen sits on the panel's real top-right corner,
	# outside the content margin, so it reads as the page itself being folded.
	var overlay := Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	var closer := PageCloser.new()
	closer.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	# Its corner is the panel's corner (the overlay sits inside the 28 px content margin): the
	# flap folds down over DogEarBox's cut-away corner.
	closer.offset_left = -PageCloser.SIZE + 28
	closer.offset_right = 28
	closer.offset_top = -28
	closer.offset_bottom = PageCloser.SIZE - 28
	closer.tapped.connect(func() -> void: close_requested.emit())
	_closer = closer
	_restyle()
	overlay.add_child(closer)
	# Smooth scrolling, with the content fading softly at the edges instead of being cut off.
	var page := SmoothScroll.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(page)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	page.scroll.add_child(body)
	visibility_changed.connect(func() -> void:
		info.close()
		if visible: _rebuild_now())
	overlay.add_child(info)
	# Follow the page theme: fresh paper box and rebuilt contents.
	Settings.changed.connect(func() -> void:
		_restyle()
		mark_dirty())


## A fresh paper box in today's palette, toned to the favourite paper if there is one.
func _restyle() -> void:
	var box := DogEarBox.make()
	_paper.refresh()
	if _paper.visible:
		box.bg = PaperBackdrop.tone_of(_paper.theme_dict)
	add_theme_stylebox_override("panel", box)
	if _closer:
		_closer.tone = box.bg if _paper.visible else Color(0, 0, 0, 0)
		_closer.queue_redraw()


## A closed screen stops processing, so its cards and pictures cost nothing behind the fight.
func _notification(what: int) -> void:
	if what == NOTIFICATION_READY or what == NOTIFICATION_VISIBILITY_CHANGED:
		# ALWAYS while open: the fight is paused behind it, and the page must still scroll and animate.
		process_mode = Node.PROCESS_MODE_ALWAYS if visible else Node.PROCESS_MODE_DISABLED
		if visible:
			OnScreen.cover = self
		elif OnScreen.cover == self:
			OnScreen.cover = null


## Marks the screen for rebuilding; it rebuilds right away only if it's showing.
## Makes a tap (release without scrolling) on `c` open the info window with `text`. The words move
## out of the hover tooltip so a mouse doesn't get both; `opts` as in InfoNote.open.
func explains(c: Control, text := "", opts := {}) -> Control:
	if text == "":
		text = c.tooltip_text
	c.tooltip_text = ""
	c.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed \
				and c.get_global_rect().has_point(event.global_position):
			info.open(text, info.get_global_transform().affine_inverse() * event.global_position, opts))
	return c


## Back on Android / Esc: true if this page closed something (its info window, or itself).
func go_back() -> bool:
	if info.is_open():
		info.close()
		return true
	return false


func mark_dirty() -> void:
	_dirty = true
	if is_visible_in_tree():
		_rebuild_now.call_deferred()


func _rebuild_now() -> void:
	if not _dirty:
		return
	_dirty = false
	for c in body.get_children():
		c.queue_free()
	rebuild()


func rebuild() -> void:
	pass


func add_section(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 34)
	body.add_child(l)


func add_note(text: String, alpha := 0.7) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 24)
	l.modulate.a = alpha
	body.add_child(l)
	return l


func add_grid() -> GridContainer:
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	body.add_child(g)
	return g


func make_button(text: String, on_press: Callable, enabled := true) -> Button:
	var b := Button.new()
	b.text = text
	b.disabled = not enabled
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(on_press)
	return b
