class_name SpareCard
extends WeaponCard
## A spare weapon in the Margin as a picture card: the weapon's doodle, its rarity as pips, its
## damage, and dots for its stickers and gems. The words WeaponCard shows go in the tooltip.
## `glow` rings it (it can take the sticker or gem you're holding); an up arrow means it can
## merge now.

var glow := false
var mergeable := false
var _t := 0.0
var _top: Control


func _init(w: Dictionary) -> void:
	super(w)
	custom_minimum_size = Vector2(176, 190)
	var lines := PackedStringArray()
	for l: Label in [_name, _kind, _stats]:
		if l.text != "":
			lines.append(l.text)
		l.visible = false
	tooltip_text = "\n".join(lines)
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
	if glow and is_visible_in_tree():
		_top.queue_redraw()


func _draw() -> void:
	var rarity := Balance.rarity(weapon["rarity"])
	var col := Color(String(rarity["color"]))
	var x := size.x * 0.5
	var y := size.y - 66.0
	MarginPics.rarity_pips(self, Vector2(x, y), Balance.rarity_index(weapon["rarity"]) + 1, col, 7.0, 11)
	Ink.text(self, Vector2(x, y + 40), str(roundi(GameState.weapon_damage(weapon))), 32, Color(Ink.PLAYER, 0.85))
	# Stickers (little dots) and gems (diamonds) along the bottom.
	var marks: Array = []
	for kind: String in weapon.get("stickers", []):
		marks.append(["s", kind])
	for key: String in weapon.get("gems", []):
		marks.append(["g", key])
	for i in marks.size():
		var p := Vector2(x + (i - (marks.size() - 1) * 0.5) * 22.0, y + 58)
		if marks[i][0] == "s":
			MarginPics.sticker(self, marks[i][1], p, 9.0, 20 + i)
		else:
			MarginPics.gem(self, marks[i][1], p, 9.0, 30 + i)


func _draw_marks(ci: Control) -> void:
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
