class_name WeaponKit
extends HFlowContainer
## What's on the picked-up weapon, in pictures: its skill (a charging battery and the skill's
## name), its sticker slots (round; tap a sticker to peel it off) and its gem sockets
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
		add_child(PicButton.new(Vector2(230, 104), _paint_skill.bind(String(skill.get("name", ""))),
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


func _paint_skill(b: Button, t: float, skill_name: String) -> void:
	var c := Vector2(42, b.size.y * 0.5)
	# A battery filling up, over and over: the skill charges as the weapon attacks.
	var fill := fmod(t * 0.6, 1.0)
	var body := Rect2(c + Vector2(-16, -30), Vector2(32, 60))
	Ink.fill(b, _rect(body), Color(1, 1, 1, 0.5))
	var level := Rect2(body.position + Vector2(0, body.size.y * (1.0 - fill)), Vector2(body.size.x, body.size.y * fill))
	Ink.fill(b, _rect(level), Color(NoteIcon.GREEN, 0.9))
	var outline := _rect(body)
	outline.append(body.position)
	Ink.stroke(b, outline, Ink.PLAYER, 3.0, 61, 0.4)
	Ink.stroke(b, PackedVector2Array([c + Vector2(-6, -35), c + Vector2(6, -35)]), Ink.PLAYER, 4.0, 62, 0.2)
	if fill > 0.9:
		Ink.glow_dot(b, c, 26.0, NoteIcon.GREEN, (fill - 0.9) * 8.0)
	b.draw_string(Ink.FONT, Vector2(76, c.y + 12), skill_name, HORIZONTAL_ALIGNMENT_LEFT, b.size.x - 80, 32, Ink.PLAYER)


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
