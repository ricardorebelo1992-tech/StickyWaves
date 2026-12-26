class_name GemPouch
extends VBoxContainer
## The gems, kept forever: a sturdy little box with a padlock marked "∞" (gems survive every New
## Edition, unlike the stickers on their peelable sheet), and next to it each gem you own with
## "×3". Press and hold a gem to carry it into a weapon's diamond socket (KitDrag), or tap it, then
## tap a weapon. Three of a gem merge into one of the next tier: carry one onto its twins, or tap
## the glowing "three → one" picture under it. The picked gem shows what it does below.

signal picked(key: String)
signal merge(key: String)
signal held_down(key: String, button: Control) ## A press began on a gem (KitDrag may lift it).

const TILE := Vector2(104, 100)

var held := "" ## The gem being held (picked up with no weapon), or "".
var lifted := "" ## The gem being carried right now.


## `pouch`: Sketchbook.gems. `usable`: can this gem go in now (false fades it).
func _init(pouch: Dictionary, held_key: String, usable: Callable) -> void:
	add_to_group("no_hold_info") # press-and-hold here lifts / moves (HoldInfo stays out)
	held = held_key
	add_theme_constant_override("separation", 6)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	var keys: Array = pouch.keys()
	keys.sort_custom(func(a: String, b: String) -> bool:
		return GameState.gem_tier(a) > GameState.gem_tier(b) if GameState.gem_tier(a) != GameState.gem_tier(b) else a < b)
	var box := PicButton.new(Vector2(130, 130), func(c: Button, t: float) -> void:
		KitPics.gem_box(c, Vector2(65, 66), 130.0, 81, String(keys[0]) if not keys.is_empty() else "", t),
		"Gems are kept forever")
	box.name = "GemBox"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(box)
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	row.add_child(flow)
	var need := int(Balance.section("gems")["merge"])
	for key: String in keys:
		var tile := VBoxContainer.new()
		tile.add_theme_constant_override("separation", 0)
		flow.add_child(tile)
		var count := int(pouch[key])
		var b := PicButton.new(TILE, _paint_gem.bind(key, count, usable.call(key)), "%s ×%d\n%s" % [GameState.gem_name(key), count, GameState.gem_desc(key)])
		b.name = "Gem_" + key.replace(":", "_")
		b.pressed.connect(func() -> void: picked.emit(key))
		b.button_down.connect(func() -> void: held_down.emit(key, b))
		tile.add_child(b)
		if can_merge(key, count):
			var up := next_tier(key)
			var m := PicButton.new(Vector2(150, 64), _paint_merge.bind(key, up), "%d × %s → %s" % [need, GameState.gem_name(key), GameState.gem_name(up)])
			m.name = "Merge_" + key.replace(":", "_")
			m.pressed.connect(func() -> void: merge.emit(key))
			tile.add_child(m)
	if held != "":
		var info := PicButton.new(Vector2(0, 150), func(c: Button, t: float) -> void:
			KitPics.info_card(c, {"gem": held}, Rect2(Vector2(c.size.x * 0.5 - 150, 4), Vector2(300, c.size.y - 8)), t + 0.5))
		info.name = "GemInfo"
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(info)


## True if `count` of gem `key` are enough to merge into the next tier (and there is one).
static func can_merge(key: String, count: int) -> bool:
	return count >= int(Balance.section("gems")["merge"]) and GameState.gem_tier(key) < Balance.section("gems")["tiers"].size()


## "ruby:1" -> "ruby:2".
static func next_tier(key: String) -> String:
	return "%s:%d" % [GameState.gem_kind(key), GameState.gem_tier(key) + 1]


func _paint_gem(b: Button, t: float, key: String, count: int, usable: bool) -> void:
	var c := b.size * 0.5 + Vector2(0, -6)
	var left := count - (1 if key == lifted else 0)
	if left <= 0:
		KitPics.diamond(b, c, 26.0, Color(0, 0, 0, 0), Color(Ink.PENCIL, 0.6), true)
		return
	var alpha := 0.35 if not usable and key != held else 1.0
	if key == held:
		Ink.glow_dot(b, c + Vector2(0, -8), 34.0, Ink.HIGHLIGHT, 0.6 + 0.3 * sin(t * 6.0))
		c += Vector2(0, -8 + sin(t * 6.0) * 2.0)
	MarginPics.gem(b, key, c, 30.0, 82, alpha, t)
	if left > 1:
		var at := Vector2(b.size.x - 36, b.size.y - 4)
		b.draw_string_outline(Ink.FONT, at, "×%d" % left, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 6, Ink.PAPER)
		b.draw_string(Ink.FONT, at, "×%d" % left, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(Ink.PLAYER, alpha))


## Three gems slide into one bigger one, on a glowing card (it's ready to tap).
func _paint_merge(b: Button, t: float, key: String, up: String) -> void:
	var r := Rect2(Vector2(4, 4), b.size - Vector2(8, 8))
	var pulse := 0.5 + 0.5 * sin(t * 4.0)
	var edge := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position])
	Ink.glow(b, edge, Ink.HIGHLIGHT, 8.0, 0.4 + 0.5 * pulse)
	Pics.paper(b, r, Color(Ink.PLAYER, 0.08), Color(Ink.PLAYER, 0.6), 83, 2.0)
	MarginPics.merge_anim(b, r, fmod(t / 2.2, 1.0), func(ci: CanvasItem, p: Vector2, k: float, which: int) -> void:
		if which < 3:
			MarginPics.gem(ci, key, p, 13.0 * k, 84 + which)
		else:
			MarginPics.gem(ci, up, p, 19.0 * k, 88, 1.0, t))
