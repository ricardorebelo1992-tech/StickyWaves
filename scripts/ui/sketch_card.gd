class_name SketchCard
extends Button
## One Sketchbook upgrade: name, what the next rank does, cost, and rank pips
## that fill in like a sketch being inked as ranks are bought.

var upgrade_id := ""
var _seed := 0


func _init(id: String) -> void:
	upgrade_id = id
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(260, 182)
	_seed = randi() % 10000
	var e := Sketchbook.entry(id)
	var rank := Sketchbook.rank(id)
	var cost := Sketchbook.cost(id)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	box.offset_bottom = -36
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 2)
	add_child(box)
	box.add_child(_label(e["name"], 26, 1.0))
	var shown := mini(rank + 1, int(e["max"])) if int(e["max"]) > 1 else 1
	var what := Sketchbook.describe(id, shown)
	if rank > 0 and int(e["max"]) > 1:
		what = "Now: %s" % Sketchbook.describe(id, rank) + ("" if cost < 0 else "\nNext: %s" % what)
	box.add_child(_label(what, 19, 0.75))
	box.add_child(_label("Done" if cost < 0 else "%d Ink" % cost, 22, 1.0))
	disabled = cost < 0 or cost > Sketchbook.ink
	pressed.connect(func() -> void: Sketchbook.buy(upgrade_id))


func _label(text: String, font_size: int, alpha: float) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", font_size)
	l.modulate.a = alpha
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _draw() -> void:
	var e := Sketchbook.entry(upgrade_id)
	var max_rank := int(e["max"])
	var rank := Sketchbook.rank(upgrade_id)
	var step := 26.0 if max_rank <= 6 else 17.0
	var r := 8.5 if max_rank <= 6 else 6.5
	for i in max_rank:
		var c := Vector2(22 + i * step, size.y - 20)
		if i < rank:
			Ink.disc(self, c, r - 0.5, Color(Ink.PLAYER, 0.85))
		Ink.circle(self, c, r, Ink.PLAYER, 2.0, _seed + i, 1.0)
