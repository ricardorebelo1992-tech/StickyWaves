class_name WeaponKit
extends HFlowContainer
## What's on the picked-up weapon, in pictures: its skill (a battery of one cell per hit filling
## up, then the weapon letting its move go: no name, the name is the tooltip), its sticker slots (round; tap a sticker to peel it off) and its gem sockets
## (diamond settings; tap a gem to take it out). Empty slots are dashed and pulse while you have
## something that would fit. Press and hold a sticker or gem on it to carry it off: onto another
## weapon, or anywhere else to put it back on the sheet / in the box.

signal peel(index: int)
signal unsocket(index: int)
signal held_down(item: Dictionary, button: Control) ## A press began on a filled slot (KitDrag may lift it).

var weapon: Dictionary = {}


## `invite_sticker` / `invite_gem`: there's a loose one that could go in, so empty slots pulse.
func _init(w: Dictionary, invite_sticker := false, invite_gem := false) -> void:
	weapon = w
	alignment = FlowContainer.ALIGNMENT_CENTER
	add_theme_constant_override("h_separation", 6)
	add_theme_constant_override("v_separation", 6)
	var skill := WeaponRing.skill_def(w)
	if not skill.is_empty():
		add_child(PicButton.new(Vector2(230, 104), _paint_skill.bind(String(w["type"]), GameState.weapon_family(w), int(skill.get("hits", 8))),
			"%s: %s.\nFires by itself every %d hits." % [skill.get("name", "?"), String(skill.get("desc", "")).trim_suffix("."), int(skill.get("hits", 0))]))
	var on: Array = w.get("stickers", [])
	for k in GameState.sticker_slots(w):
		var kind := String(on[k]) if k < on.size() else ""
		var d := GameState.sticker_def(kind)
		var b := PicButton.new(Vector2(92, 104), _paint_sticker_slot.bind(kind, invite_sticker),
			"%s\n%s" % [d.get("name", ""), d.get("desc", "")] if kind != "" else "")
		b.name = "StickerSlot%d" % k
		if kind != "":
			b.pressed.connect(func() -> void: peel.emit(k))
			b.button_down.connect(func() -> void: held_down.emit({"sticker": kind, "from": w, "index": k}, b))
		add_child(b)
	var gems: Array = w.get("gems", [])
	var top := String(Balance.section("gems")["tiers"][maxi(0, GameState.gem_max_tier(w) - 1)])
	for k in GameState.gem_sockets(w):
		var key := String(gems[k]) if k < gems.size() else ""
		var b := PicButton.new(Vector2(92, 104), _paint_socket.bind(key, invite_gem),
			"%s\n%s" % [GameState.gem_name(key), GameState.gem_desc(key)] if key != "" else "Up to %s" % top)
		b.name = "GemSocket%d" % k
		if key != "":
			b.pressed.connect(func() -> void: unsocket.emit(k))
			b.button_down.connect(func() -> void: held_down.emit({"gem": key, "from": w, "index": k}, b))
		add_child(b)


## The battery has one cell per hit it needs (up to 12) and fills cell by cell; when it's full the
## weapon on the right lets its move go: a spin for blades and guns, a fan for bows and launchers,
## a big blot for staffs and bombs, a puddle for pens, a wide beam, a burst for the rest.
func _paint_skill(b: Button, t: float, type_id: String, family: String, hits: int) -> void:
	var c := Vector2(36, b.size.y * 0.5)
	var loop := fmod(t, 2.4)
	var cells := clampi(hits, 2, 12)
	var fill := clampf(loop / 1.6, 0.0, 1.0)
	var body := Rect2(c + Vector2(-16, -34), Vector2(32, 68))
	Ink.fill(b, _rect(body), Color(1, 1, 1, 0.5))
	var lit := floori(fill * cells + 0.001)
	var cell_h := body.size.y / cells
	for i in lit:
		var cell := Rect2(Vector2(body.position.x + 3, body.end.y - (i + 1) * cell_h + 1), Vector2(body.size.x - 6, cell_h - 2))
		b.draw_rect(cell, Color(NoteIcon.GREEN, 0.9))
	for i in range(1, cells):
		var y := body.end.y - i * cell_h
		b.draw_line(Vector2(body.position.x + 2, y), Vector2(body.end.x - 2, y), Color(Ink.PLAYER, 0.35), 1.0)
	var outline := _rect(body)
	outline.append(body.position)
	Ink.stroke(b, outline, Ink.PLAYER, 3.0, 61, 0.4)
	Ink.stroke(b, PackedVector2Array([c + Vector2(-6, -39), c + Vector2(6, -39)]), Ink.PLAYER, 4.0, 62, 0.2)
	# The arrow from the battery to the weapon.
	var a0 := Vector2(64, c.y)
	var a1 := Vector2(96, c.y)
	Ink.stroke(b, PackedVector2Array([a0, a1]), Color(Ink.PLAYER, 0.6), 3.0, 68, 0.4)
	Ink.stroke(b, PackedVector2Array([a1 + Vector2(-8, -7), a1, a1 + Vector2(-8, 7)]), Color(Ink.PLAYER, 0.6), 3.0, 69, 0.2)
	# The weapon, and its move when the battery is full.
	var w := Vector2(160, c.y)
	var go := clampf((loop - 1.6) / 0.6, 0.0, 1.0)
	var col := NoteIcon.GREEN
	if go > 0.0:
		Ink.glow_dot(b, c, 26.0, col, (1.0 - go) * 0.8)
		_skill_move(b, family, w, go, col)
	var spin := go * TAU if family in ["blade", "gun"] else 0.0
	b.draw_set_transform(w + Vector2(-2, 2), -PI / 4.0 + spin, Vector2.ONE * 1.7)
	WeaponArt.draw(b, type_id, col, 0.25 + go * 0.6, fill, t, 70)
	b.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The move's shape around the weapon at `w`, `k` 0..1 through it.
func _skill_move(b: Button, family: String, w: Vector2, k: float, col: Color) -> void:
	var fade := Color(col, 1.0 - k)
	match family:
		"blade", "gun":
			Ink.arc(b, w, 30.0 + 12.0 * k, -PI * 0.5, -PI * 0.5 + TAU * k, 18, fade, 4.0)
		"bow", "launcher", "throw":
			for i in 5:
				var d := Vector2.from_angle(-0.5 + i * 0.25)
				b.draw_line(w + d * 18.0, w + d * (24.0 + 40.0 * k), fade, 3.0)
		"staff", "bomb", "stamp":
			Ink.disc(b, w + Vector2(10, 0), 14.0 + 30.0 * k, Color(Ink.PLAYER, 0.35 * (1.0 - k)))
		"pen", "flame":
			Ink.disc(b, w + Vector2(0, 30), 14.0 + 26.0 * k, Color(Pics.ink_blue(), 0.4 * (1.0 - k)))
		"beam", "bolt":
			b.draw_rect(Rect2(w + Vector2(10, -6 - 10 * k), Vector2(60, 12 + 20 * k)), Color(col, 0.5 * (1.0 - k)))
		_:
			for i in 8:
				var d := Vector2.from_angle(TAU * i / 8.0)
				b.draw_line(w + d * (20.0 + 14.0 * k), w + d * (28.0 + 26.0 * k), fade, 3.0)


func _paint_sticker_slot(b: Button, t: float, kind: String, invite: bool) -> void:
	var c := b.size * 0.5
	if kind != "":
		MarginPics.sticker(b, kind, c, 36.0, 63)
		return
	var pulse := 0.5 + 0.5 * sin(t * 5.0) if invite else 0.0
	if invite:
		Ink.circle(b, c, 40.0 + 3.0 * pulse, Color(Ink.HIGHLIGHT, 0.3 + 0.5 * pulse), 6.0, 64, 0.8)
	for k in 10:
		var a := TAU * k / 10.0
		Ink.arc(b, c, 34.0, a, a + TAU / 20.0, 3, Ink.PENCIL, 3.0)


func _paint_socket(b: Button, t: float, key: String, invite: bool) -> void:
	var c := b.size * 0.5
	var r := 38.0
	var setting := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0), c + Vector2(0, -r)])
	Ink.fill(b, setting.slice(0, 4), Color(Ink.PENCIL, 0.18))
	Ink.stroke(b, setting, Ink.PLAYER, 3.0, 65, 0.6)
	if key != "":
		MarginPics.gem(b, key, c + Vector2(0, -2), 24.0, 66, 1.0, t)
	elif invite:
		var pulse := 0.5 + 0.5 * sin(t * 5.0)
		Ink.stroke(b, setting, Color(Ink.HIGHLIGHT, 0.3 + 0.5 * pulse), 7.0, 67, 0.8)


static func _rect(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
