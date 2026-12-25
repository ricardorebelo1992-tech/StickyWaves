class_name SpareCard
extends WeaponCard
## A spare weapon in the Margin as a picture card: the weapon's doodle, its rarity as pips, its
## damage, and its slot pips (KitPics.pips: stickers and gems on it, dashed outlines for the empty
## slots). The words WeaponCard shows go in the tooltip. `glow` rings it (it can take the sticker
## or gem you're holding, `drag_item`; then its matching empty pips glow too, and a card that can't
## take it dims); an up arrow means it can merge now.

var glow := false
var drag_item: Dictionary = {} ## The sticker or gem carried or picked, or {}.
var mergeable := false
var _t := 0.0
var _top: Control


func _init(w: Dictionary) -> void:
	super(w)
	custom_minimum_size = Vector2(176, 190)
	for c: Control in [_name, _kind, _stats]:
		c.visible = false
	tooltip_text = words()
	# The doodle takes the top; the pips and numbers are drawn under it.
	var box: Control = get_child(0)
	box.offset_bottom = -78
	# The merge arrow and the "can take it" ring go on top of the doodle's glow.
	var top := Control.new()
	top.set_anchors_preset(Control.PRESET_FULL_RECT)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.draw.connect(_draw_marks.bind(top))
	add_child(top)
	_top = top


func _process(delta: float) -> void:
	_t += delta
	if is_visible_in_tree() and (glow or not drag_item.is_empty() or not KitDrag.flash_of(weapon).is_empty()):
		_top.queue_redraw()
		queue_redraw()
	modulate.a = 0.4 if not drag_item.is_empty() and not KitDrag.fits(weapon, drag_item) else 1.0


func _draw() -> void:
	var rarity := Balance.rarity(weapon["rarity"])
	var col := Color(String(rarity["color"]))
	var x := size.x * 0.5
	var y := size.y - 66.0
	MarginPics.rarity_pips(self, Vector2(x, y), Balance.rarity_index(weapon["rarity"]) + 1, col, 7.0, 11)
	Ink.text(self, Vector2(x, y + 40), str(roundi(GameState.weapon_damage(weapon))), 32, Color(Ink.PLAYER, 0.85))
	# Every slot along the bottom: stickers round, gems diamonds, dashed when empty.
	var takes := not drag_item.is_empty() and KitDrag.fits(weapon, drag_item)
	var want := ("g" if KitPics.is_gem(drag_item) else "s") if takes else ""
	_draw_pips(Vector2(x, y + 56), want)


## The pips in a straight row centred on `c`.
func _draw_pips(c: Vector2, want: String) -> void:
	KitPics.pips_at(self, weapon, KitPics.pip_row(weapon, c, 24.0), 9.0, _t, want)


func _draw_marks(ci: Control) -> void:
	var f := KitDrag.flash_of(weapon)
	if not f.is_empty():
		KitPics.burst(ci, f["item"], Vector2(ci.size.x * 0.5, ci.size.y * 0.35), 44.0, float(f["k"]))
	if mergeable:
		var a := Vector2(ci.size.x - 24, 26)
		Ink.disc(ci, a, 15.0, Color(Pics.GREEN, 0.9))
		Ink.stroke(ci, PackedVector2Array([a + Vector2(-7, 3), a + Vector2(0, -6), a + Vector2(7, 3)]), Color.WHITE, 3.5, 13, 0.3)
		Ink.stroke(ci, PackedVector2Array([a + Vector2(0, -5), a + Vector2(0, 8)]), Color.WHITE, 3.5, 14, 0.3)
	if glow:
		var pulse := 0.5 + 0.5 * sin(_t * 5.0)
		var r := Rect2(Vector2(4, 4), ci.size - Vector2(8, 8))
		Ink.stroke(ci, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]),
			Color(Ink.HIGHLIGHT, 0.4 + 0.5 * pulse), 7.0, 15, 0.8)
