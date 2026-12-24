class_name GemPouch
extends HBoxContainer
## The gem pouch, drawn: a drawstring bag, and next to it each kind of gem you own with "×3".
## Tap a gem to set it in the picked-up weapon (or to hold it, then tap a weapon). Under a gem
## you have 3 of, a little "3 → 1" picture merges them into one of the next tier.

signal picked(key: String)
signal merge(key: String)

const TILE := Vector2(104, 100)

var held := "" ## The gem being held (picked up with no weapon), or "".


## `pouch`: Sketchbook.gems. `usable`: can this gem go in now (false fades it).
func _init(pouch: Dictionary, held_key: String, usable: Callable) -> void:
	held = held_key
	add_theme_constant_override("separation", 8)
	var keys: Array = pouch.keys()
	keys.sort_custom(func(a: String, b: String) -> bool:
		return GameState.gem_tier(a) > GameState.gem_tier(b) if GameState.gem_tier(a) != GameState.gem_tier(b) else a < b)
	var bag := Control.new()
	bag.custom_minimum_size = Vector2(120, 120)
	bag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bag.draw.connect(func() -> void: MarginPics.pouch(bag, Vector2(60, 64), 120.0, 81, String(keys[0]) if not keys.is_empty() else ""))
	add_child(bag)
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	add_child(flow)
	var need := int(Balance.section("gems")["merge"])
	for key: String in keys:
		var tile := VBoxContainer.new()
		tile.add_theme_constant_override("separation", 0)
		flow.add_child(tile)
		var count := int(pouch[key])
		var b := PicButton.new(TILE, _paint_gem.bind(key, count), "%s ×%d\n%s" % [GameState.gem_name(key), count, GameState.gem_desc(key)])
		b.name = "Gem_" + key.replace(":", "_")
		b.disabled = not usable.call(key)
		b.pressed.connect(func() -> void: picked.emit(key))
		tile.add_child(b)
		if can_merge(key, count):
			var up := next_tier(key)
			var m := PicButton.new(Vector2(150, 64), _paint_merge.bind(key, up), "%d × %s → %s" % [need, GameState.gem_name(key), GameState.gem_name(up)])
			m.name = "Merge_" + key.replace(":", "_")
			m.pressed.connect(func() -> void: merge.emit(key))
			tile.add_child(m)


## True if `count` of gem `key` are enough to merge into the next tier (and there is one).
static func can_merge(key: String, count: int) -> bool:
	return count >= int(Balance.section("gems")["merge"]) and GameState.gem_tier(key) < Balance.section("gems")["tiers"].size()


## "ruby:2" -> "ruby:3".
static func next_tier(key: String) -> String:
	return "%s:%d" % [GameState.gem_kind(key), GameState.gem_tier(key) + 1]


func _paint_gem(b: Button, t: float, key: String, count: int) -> void:
	var c := b.size * 0.5 + Vector2(0, -6)
	var alpha := 0.35 if b.disabled and key != held else 1.0
	if key == held:
		Ink.glow_dot(b, c + Vector2(0, -8), 34.0, Ink.HIGHLIGHT, 0.6 + 0.3 * sin(t * 6.0))
		c += Vector2(0, -8 + sin(t * 6.0) * 2.0)
	MarginPics.gem(b, key, c, 30.0, 82, alpha, t)
	if count > 1:
		var at := Vector2(b.size.x - 36, b.size.y - 4)
		b.draw_string_outline(Ink.FONT, at, "×%d" % count, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 6, Ink.PAPER)
		b.draw_string(Ink.FONT, at, "×%d" % count, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(Ink.PLAYER, alpha))


func _paint_merge(b: Button, t: float, key: String, up: String) -> void:
	var r := Rect2(Vector2(2, 2), b.size - Vector2(4, 4))
	Pics.paper(b, r, Color(Ink.PLAYER, 0.06), Color(Ink.PLAYER, 0.5), 83, 2.0)
	MarginPics.merge_anim(b, r, fmod(t / 2.2, 1.0), func(ci: CanvasItem, p: Vector2, k: float, which: int) -> void:
		if which < 3:
			MarginPics.gem(ci, key, p, 13.0 * k, 84 + which)
		else:
			MarginPics.gem(ci, up, p, 19.0 * k, 88, 1.0, t))
