class_name GearRack
extends VBoxContainer
## The Margin's Gear section, drawn: the four slots (helmet, armour, boots, charm) with what's
## worn in each (a dashed outline when nothing is), the worn gear's totals as icons and numbers,
## and every spare piece. Tap a piece to see its stats (icon + number, a green/red arrow against
## what's worn there), then wear it, take it off, or merge it with 2 spares of its slot and rarity.

signal poked ## The picked piece changed: the Margin redraws.

const SLOT_TILE := Vector2(128, 150)
const SPARE_TILE := Vector2(104, 112)

static var picked_id := -1 ## The piece tapped last (-1 = none); kept while the Margin redraws.


func _init() -> void:
	add_theme_constant_override("separation", 10)
	if Gear.by_id(picked_id).is_empty():
		picked_id = -1
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	for slot: String in Gear.slots():
		var b := PicButton.new(SLOT_TILE, _paint_slot.bind(slot), Gear.slot_name(slot))
		b.name = "Slot_" + slot
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void: _pick(Gear.worn_piece(slot)))
		row.add_child(b)
	var totals := Control.new()
	totals.name = "Totals"
	totals.custom_minimum_size = Vector2(0, 56)
	totals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	totals.draw.connect(_draw_totals.bind(totals))
	add_child(totals)
	var p := Gear.by_id(picked_id)
	if not p.is_empty():
		_card(p)
	var spares := Gear.spares()
	if spares.is_empty():
		return
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	add_child(flow)
	for sp in spares:
		var b := PicButton.new(SPARE_TILE, _paint_spare.bind(sp), "%s %s" % [Balance.rarity(sp["rarity"])["name"], Gear.slot_name(sp["slot"])])
		b.name = "Spare_%d" % int(sp["id"])
		b.pressed.connect(func() -> void: _pick(sp))
		flow.add_child(b)


func _pick(p: Dictionary) -> void:
	Audio.play("page")
	picked_id = -1 if p.is_empty() or int(p["id"]) == picked_id else int(p["id"])
	poked.emit()


## The picked piece: its picture and stats, and what can be done with it.
func _card(p: Dictionary) -> void:
	var card := Control.new()
	card.name = "StatCard"
	card.custom_minimum_size = Vector2(0, 52 + 50 * p["stats"].size())
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.draw.connect(_draw_card.bind(card, p))
	add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	if Gear.is_worn(p):
		var off := PicButton.new(Vector2(0, 84), _paint_take_off.bind(p), "Take off")
		off.name = "TakeOff"
		off.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		off.pressed.connect(func() -> void: Gear.take_off(String(p["slot"])))
		row.add_child(off)
	else:
		var on := PicButton.new(Vector2(0, 84), _paint_wear.bind(p), "Wear")
		on.name = "Wear"
		on.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		on.pressed.connect(func() -> void: Gear.wear(p))
		row.add_child(on)
	if Gear.can_merge(p):
		var next: Dictionary = Balance.rarity_at(Balance.rarity_index(p["rarity"]) + 1)
		var m := PicButton.new(Vector2(0, 84), _paint_merge.bind(p, next), "3 → 1: %s %s" % [next["name"], Gear.slot_name(p["slot"])])
		m.name = "MergeGear"
		m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		m.pressed.connect(func() -> void: Gear.merge(p))
		row.add_child(m)


func _paint_slot(b: Button, t: float, slot: String) -> void:
	var p: Dictionary = Gear.worn_piece(slot)
	var r := Rect2(Vector2(3, 3), b.size - Vector2(6, 6))
	var picked: bool = not p.is_empty() and int(p["id"]) == picked_id
	Pics.paper(b, r, Color(Ink.PLAYER, 0.1 if picked else 0.04), Color(Ink.PLAYER, 0.7 if not p.is_empty() else 0.3), 401 + slot.length(), 2.5)
	var c := r.get_center() + Vector2(0, -12)
	if p.is_empty():
		GearPics.ghost(b, slot, c, 90.0)
		return
	var col := Balance.rarity_color(String(p["rarity"]))
	if picked:
		Ink.glow_dot(b, c, 44.0, Ink.HIGHLIGHT, 0.6 + 0.25 * sin(t * 6.0))
		c.y += sin(t * 6.0) * 2.0
	GearPics.piece(b, slot, c, 90.0, col, 410 + slot.length())
	MarginPics.rarity_pips(b, Vector2(r.get_center().x, r.end.y - 16), Balance.rarity_index(p["rarity"]) + 1, col, 4.5, 420)
	if Gear.can_merge(p):
		_up_arrow(b, Vector2(r.end.x - 16, r.position.y + 22), 8.0)


func _paint_spare(b: Button, t: float, p: Dictionary) -> void:
	var r := Rect2(Vector2(3, 3), b.size - Vector2(6, 6))
	var picked := int(p["id"]) == picked_id
	var col := Balance.rarity_color(String(p["rarity"]))
	Pics.paper(b, r, Color(col, 0.12), Color(Ink.PLAYER, 0.45), 430 + int(p["id"]) % 50, 2.0)
	var c := r.get_center() + Vector2(0, -8)
	if picked:
		Ink.glow_dot(b, c, 34.0, Ink.HIGHLIGHT, 0.6 + 0.25 * sin(t * 6.0))
		c.y += sin(t * 6.0) * 2.0
	GearPics.piece(b, String(p["slot"]), c, 70.0, col, 440 + int(p["id"]) % 50)
	MarginPics.rarity_pips(b, Vector2(r.get_center().x, r.end.y - 12), Balance.rarity_index(p["rarity"]) + 1, col, 3.5, 450)
	if Gear.can_merge(p):
		_up_arrow(b, Vector2(r.end.x - 14, r.position.y + 18), 7.0)


## The worn gear's totals in a row: icon + number for each stat that has any.
func _draw_totals(c: Control) -> void:
	var stats: Array = Gear.data["stats"].keys()
	var shown: Array[String] = []
	for st: String in stats:
		if Gear.total(st) > 0.0:
			shown.append(st)
	if shown.is_empty():
		# Nothing worn: the five stat icons, faded, so the row still says what gear gives.
		for i in stats.size():
			var at := Vector2(c.size.x * (i + 0.5) / stats.size(), c.size.y * 0.5)
			GearPics.stat_icon(c, String(stats[i]), at, 14.0, 460 + i)
			Ink.disc(c, at, 22.0, Color(Ink.PAPER, 0.6))
		return
	var step := c.size.x / shown.size()
	for i in shown.size():
		var st := shown[i]
		var text: String = Gear.format(st, Gear.total(st))
		var w := 34.0 + Ink.FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		var at := Vector2(step * i + (step - w) * 0.5 + 14, c.size.y * 0.5)
		GearPics.stat_icon(c, st, at, 14.0, 470 + i)
		c.draw_string(Ink.FONT, at + Vector2(20, 9), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Ink.PLAYER)


## The stat card: the piece, big, and one row per stat (the main one first and larger). A spare
## shows a green up / red down arrow when its main stat beats / trails the one worn in its slot.
func _draw_card(c: Control, p: Dictionary) -> void:
	var r := Rect2(Vector2(2, 2), c.size - Vector2(4, 4))
	var col := Balance.rarity_color(String(p["rarity"]))
	Pics.paper(c, r, Color(col, 0.1), Color(Ink.PLAYER, 0.6), 480, 2.5)
	var pc := Vector2(r.position.x + 90, r.get_center().y - 8)
	Ink.glow_dot(c, pc, 50.0, col, 0.45)
	GearPics.piece(c, String(p["slot"]), pc, 120.0, col, 481)
	MarginPics.rarity_pips(c, Vector2(pc.x, r.end.y - 18), Balance.rarity_index(p["rarity"]) + 1, col, 5.0, 482)
	var worn: Dictionary = {} if Gear.is_worn(p) else Gear.worn_piece(String(p["slot"]))
	var stats: Array = p["stats"]
	for i in stats.size():
		var st: Dictionary = stats[i]
		var y := r.position.y + 50 + i * 50
		var x := r.position.x + 200
		var big := i == 0
		GearPics.stat_icon(c, String(st["s"]), Vector2(x, y - 10), 20.0 if big else 15.0, 483 + i)
		var text: String = Gear.format(String(st["s"]), float(st["v"]))
		c.draw_string(Ink.FONT, Vector2(x + 32, y + 2), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 38 if big else 30, Ink.PLAYER)
		if i == 0 and not worn.is_empty():
			var diff: float = float(st["v"]) - Gear.value_on(worn, String(st["s"]))
			if absf(diff) > 0.05:
				var at := Vector2(x + 50 + Ink.FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x, y - 12)
				if diff > 0.0:
					_up_arrow(c, at, 9.0)
				else:
					_down_arrow(c, at, 9.0)


## "Wear": the piece hops onto a little Doodle.
func _paint_wear(b: Button, t: float, p: Dictionary) -> void:
	var r := Rect2(Vector2(3, 3), b.size - Vector2(6, 6))
	Pics.paper(b, r, Color(Pics.GREEN, 0.12), Color(Ink.PLAYER, 0.6), 490, 2.5)
	var c := r.get_center()
	var col := Balance.rarity_color(String(p["rarity"]))
	var k := fmod(t / 1.6, 1.0)
	var hop := smoothstep(0.1, 0.6, k)
	var from := c + Vector2(-70, 0)
	var to := _doodle(b, c + Vector2(60, 0), String(p["slot"]))
	_hop_arrow(b, from, to)
	var at := from.lerp(to, hop) + Vector2(0, -sin(hop * PI) * 26.0)
	GearPics.piece(b, String(p["slot"]), at, lerpf(54.0, 30.0, hop), col, 491)


## "Take off": the piece hops off the little Doodle.
func _paint_take_off(b: Button, t: float, p: Dictionary) -> void:
	var r := Rect2(Vector2(3, 3), b.size - Vector2(6, 6))
	Pics.paper(b, r, Color(Ink.PLAYER, 0.05), Color(Ink.PLAYER, 0.6), 492, 2.5)
	var c := r.get_center()
	var col := Balance.rarity_color(String(p["rarity"]))
	var k := fmod(t / 1.6, 1.0)
	var hop := smoothstep(0.1, 0.6, k)
	var from := _doodle(b, c + Vector2(-50, 0), String(p["slot"]))
	var to := c + Vector2(70, 10)
	_hop_arrow(b, from, to)
	var at := from.lerp(to, hop) + Vector2(0, -sin(hop * PI) * 26.0)
	GearPics.piece(b, String(p["slot"]), at, lerpf(30.0, 50.0, hop), Color(col, 1.0 - 0.4 * hop), 493)


## A faint dotted hop from `from` to `to`, with an arrow head.
static func _hop_arrow(ci: CanvasItem, from: Vector2, to: Vector2) -> void:
	var col := Color(Ink.PLAYER, 0.35)
	var prev := from
	for i in range(1, 11):
		var k := i / 10.0
		var p := from.lerp(to, k) + Vector2(0, -sin(k * PI) * 34.0)
		if i % 2 == 1:
			Ink.line(ci, PackedVector2Array([prev, p]), col, 2.5)
		prev = p
	var back := Vector2(-8, -8) if to.x > from.x else Vector2(8, -8)
	Ink.line(ci, PackedVector2Array([to + back, to, to + Vector2(back.x, 2)]), col, 2.5)


## A tiny stick Doodle standing at `c`; returns where piece `slot` sits on it.
func _doodle(b: Button, c: Vector2, slot: String) -> Vector2:
	var ink := Ink.PLAYER
	var s := Ink.boil_seed(494)
	var head := c + Vector2(0, -22)
	Ink.circle(b, head, 9.0, ink, 2.5, s, 0.4)
	Ink.stroke(b, PackedVector2Array([head + Vector2(0, 9), c + Vector2(0, 12)]), ink, 2.5, s + 1, 0.3)
	Ink.stroke(b, PackedVector2Array([c + Vector2(-12, -2), c + Vector2(0, -6), c + Vector2(12, -2)]), ink, 2.5, s + 2, 0.3)
	Ink.stroke(b, PackedVector2Array([c + Vector2(-9, 30), c + Vector2(0, 12), c + Vector2(9, 30)]), ink, 2.5, s + 3, 0.3)
	match slot:
		"helmet":
			return head + Vector2(0, -6)
		"boots":
			return c + Vector2(0, 26)
		"charm":
			return c + Vector2(0, -6)
	return c + Vector2(0, 2)


## 3 → 1: the piece and its 2 partners slide into one, a rarity up.
func _paint_merge(b: Button, t: float, p: Dictionary, next: Dictionary) -> void:
	var r := Rect2(Vector2(3, 3), b.size - Vector2(6, 6))
	Pics.paper(b, r, Color(Ink.PLAYER, 0.06), Color(Ink.PLAYER, 0.6), 495, 2.5)
	var col := Balance.rarity_color(String(p["rarity"]))
	var next_col := Color(String(next["color"]))
	MarginPics.merge_anim(b, r.grow_individual(-4, 0, -4, 0), fmod(t / 2.4, 1.0), func(ci: CanvasItem, at: Vector2, f: float, which: int) -> void:
		GearPics.piece(ci, String(p["slot"]), at, (30.0 if which < 3 else 46.0) * f, next_col if which == 3 else col, 496 + which))


static func _up_arrow(ci: CanvasItem, at: Vector2, s: float) -> void:
	var g := Pics.GREEN
	Ink.stroke(ci, PackedVector2Array([at + Vector2(0, s), at + Vector2(0, -s)]), g, 4.0, 3, 0.3)
	Ink.stroke(ci, PackedVector2Array([at + Vector2(-s * 0.8, -s * 0.2), at + Vector2(0, -s), at + Vector2(s * 0.8, -s * 0.2)]), g, 4.0, 4, 0.3)


static func _down_arrow(ci: CanvasItem, at: Vector2, s: float) -> void:
	Ink.stroke(ci, PackedVector2Array([at + Vector2(0, -s), at + Vector2(0, s)]), Ink.HIT, 4.0, 5, 0.3)
	Ink.stroke(ci, PackedVector2Array([at + Vector2(-s * 0.8, s * 0.2), at + Vector2(0, s), at + Vector2(s * 0.8, s * 0.2)]), Ink.HIT, 4.0, 6, 0.3)
