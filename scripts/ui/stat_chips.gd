class_name StatChips
extends RefCounted
## A change shown as a little picture instead of a sentence: an icon, a green up / red down
## arrow and the number ("[bolt] ↑ +12%"). Used for the Margin Notes and path-fork cards, and the
## traits on the rare-find reveal. A chip is a Dictionary:
##   {"icon": String, "text": String, "dir": 1 | -1 | 0, "good": bool}
## `icon` is a NoteIcon effect ("damage", "attack_speed", "max_hp", "armor", "shavings", "ring",
## "crit", "skill_charge", "sticker_drops", "friend_speed", "page_heal") or one of "scribbles",
## "event", "elite", "boss", "heal_full".

const RED := Color("d9443a")


static func chip(icon: String, text: String, dir: int, good := true) -> Dictionary:
	return {"icon": icon, "text": text, "dir": dir, "good": good}


## "+15%" for fractions, "+6%" for percent points, "+16" for pixels, "×2" for doubling.
static func _num(fx: String, v: float) -> String:
	var sign := "+" if v > 0.0 else "-"
	match fx:
		"armor":
			return "%s%d%%" % [sign, roundi(absf(v))]
		"ring":
			return "%s%d" % [sign, roundi(absf(v))]
		"sticker_drops", "friend_speed":
			return "×%s" % _short(1.0 + v)
	return "%s%d%%" % [sign, roundi(absf(v) * 100.0)]


## 2 -> "2", 2.5 -> "2.5", 0.6 -> "0.6".
static func _short(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else ("%.1f" % v)


## A Margin Note's effects, the upsides first.
static func for_note(id: String) -> Array:
	var fx: Dictionary = GameState.note_def(id).get("effects", {})
	var up: Array = []
	var down: Array = []
	for k: String in fx:
		var v := float(fx[k])
		if v >= 0.0:
			up.append(chip(k, _num(k, v), 1, true))
		else:
			down.append(chip(k, _num(k, v), -1, false))
	return up + down


## A path-fork page (Treasure / Challenge / Rest), from its numbers in balance.json.
static func for_path(id: String) -> Array:
	var def := GameState.path_def(id)
	var out: Array = []
	if float(def.get("heal", 0.0)) > 0.0:
		out.append(chip("heal_full", "%d%%" % roundi(float(def["heal"]) * 100.0), 1, true))
	if def.has("count_mult"):
		var m := float(def["count_mult"])
		out.append(chip("scribbles", "×" + _short(m), -1 if m < 1.0 else 1, m < 1.0))
	if bool(def.get("event", false)):
		out.append(chip("event", "", 0, true))
	if bool(def.get("elite", false)):
		out.append(chip("elite", "", 0, true))
	if def.has("kill_mult"):
		out.append(chip("shavings", "×" + _short(float(def["kill_mult"])), 1, true))
	if def.has("reward_mult"):
		out.append(chip("shavings", "×" + _short(float(def["reward_mult"])), 1, true))
	if int(def.get("stickers", 0)) > 0:
		out.append(chip("sticker_drops", "+%d" % int(def["stickers"]), 1, true))
	return out


## A weapon's traits ("+12% dmg · +28% boss") as chips.
static func for_traits(w: Dictionary) -> Array:
	var icons := {"dmg": "damage", "speed": "attack_speed", "range": "ring", "crit": "crit", "boss": "boss"}
	var out: Array = []
	for t: Dictionary in w.get("traits", []):
		out.append(chip(String(icons.get(t["id"], "damage")), "+%d%%" % int(t["v"]), 1, true))
	return out


## The width a chip row takes at height `h`.
static func row_width(chips: Array, h: float) -> float:
	var total := 0.0
	for c: Dictionary in chips:
		total += _chip_width(c, h)
	return total + maxf(0.0, chips.size() - 1) * h * 0.45


static func _chip_width(c: Dictionary, h: float) -> float:
	var w := h * 0.9 # the icon
	if int(c["dir"]) != 0:
		w += h * 0.42
	if String(c["text"]) != "":
		w += h * 0.08 + Ink.FONT.get_string_size(String(c["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, _font(h)).x
	return w


static func _font(h: float) -> int:
	return roundi(h * 0.72)


## Draws `chips` in a row centred on `center`, each `h` tall. They pop in one after another
## over `appear` (0..1) and the arrows bob with `t`. `ink` is the number colour when it's neither
## good nor bad (on a dark backdrop pass white).
static func draw_row(ci: CanvasItem, chips: Array, center: Vector2, h: float, t: float, alpha := 1.0,
		appear := 1.0, ink := Ink.DARK_INK, seed_v := 11, backing := false) -> void:
	var x := center.x - row_width(chips, h) * 0.5
	for i in chips.size():
		var c: Dictionary = chips[i]
		var w := _chip_width(c, h)
		var pop := clampf(appear * (chips.size() + 1.0) - i, 0.0, 1.0)
		if pop > 0.0:
			# Each chip drops in a little, then sits.
			var drop := (1.0 - pop) * -h * 0.4
			if backing:
				# A cream sticker under the icon, so its pencil lines read on any page.
				Ink.disc(ci, Vector2(x + h * 0.45, center.y + drop), h * 0.5, Color(Pics.CREAM, 0.95 * alpha * pop))
			_draw_chip(ci, c, Vector2(x, center.y + drop), h, t + i * 0.4, alpha * pop, ink, seed_v + i * 7)
		x += w + h * 0.45


static func _draw_chip(ci: CanvasItem, c: Dictionary, left: Vector2, h: float, t: float, alpha: float, ink: Color, s: int) -> void:
	var r := h * 0.42
	var at := left + Vector2(h * 0.45, 0)
	icon(ci, String(c["icon"]), at, r, s, t)
	var x := left.x + h * 0.9
	var dir := int(c["dir"])
	var col := Pics.GREEN if bool(c["good"]) else RED
	if ink.get_luminance() > 0.5:
		col = col.lightened(0.35)
	if dir != 0:
		var bob := sin(t * 4.0) * h * 0.05
		var a := Vector2(x + h * 0.2, left.y + bob)
		var sz := h * 0.26
		var tip := a + Vector2(0, -sz * dir)
		var tail := a + Vector2(0, sz * dir)
		var wd := maxf(2.5, h * 0.07)
		Ink.stroke(ci, PackedVector2Array([tail, tip]), Color(col, alpha), wd, s + 1, 0.2)
		Ink.stroke(ci, PackedVector2Array([tip + Vector2(-sz * 0.6, sz * 0.6 * dir), tip, tip + Vector2(sz * 0.6, sz * 0.6 * dir)]),
			Color(col, alpha), wd, s + 2, 0.2)
		x += h * 0.42
	var text := String(c["text"])
	if text != "":
		var fs := _font(h)
		var num_col := col if dir != 0 else ink
		ci.draw_string(Ink.FONT, Vector2(x + h * 0.08, left.y + fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(num_col, alpha))


## One chip's picture, about `r` in radius.
static func icon(ci: CanvasItem, kind: String, c: Vector2, r: float, s: int, t := 0.0) -> void:
	match kind:
		"scribbles":
			HintPics._scribble(ci, c + Vector2(-r * 0.3, r * 0.15), r * 0.55, s, sin(t * 3.0) * r * 0.1)
			HintPics._scribble(ci, c + Vector2(r * 0.35, -r * 0.2), r * 0.45, s + 3, sin(t * 3.0 + 1.0) * r * 0.1)
		"event":
			HintPics._bang(ci, c, r * (0.85 + 0.08 * sin(t * 5.0)))
		"elite":
			Pics.crown(ci, c, r * 1.8, s)
		"boss":
			HintPics._eraser(ci, c, r / 30.0)
		"heal_full":
			NoteIcon._heart(ci, c, r * (0.9 + 0.08 * sin(t * 6.0)), NoteIcon.HEART, s)
		_:
			NoteIcon.effect(ci, kind, c, r, s)


## "now ↑ next": the value now (faded), a bobbing green up arrow and the next value in green, the
## numbers `h` tall, starting at `left` (vertically centred on it). `next` "" draws just the value
## now, full strength. Returns the width drawn. Used by the Sketchbook cards and Pencil Case rows.
static func draw_change(ci: CanvasItem, now: String, next: String, left: Vector2, h: float, t: float,
		alpha := 1.0, ink := Ink.DARK_INK, seed_v := 11) -> float:
	var fs := _font(h)
	var x := left.x
	var base := left.y + fs * 0.36
	if next == "":
		ci.draw_string(Ink.FONT, Vector2(x, base), now, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(ink, alpha))
		return Ink.FONT.get_string_size(now, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var small := roundi(fs * 0.8)
	ci.draw_string(Ink.FONT, Vector2(x, base), now, HORIZONTAL_ALIGNMENT_LEFT, -1, small, Color(ink, 0.5 * alpha))
	x += Ink.FONT.get_string_size(now, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x + h * 0.12
	var col := Pics.GREEN.lightened(0.35) if ink.get_luminance() > 0.5 else Pics.GREEN
	var bob := sin(t * 4.0) * h * 0.05
	var a := Vector2(x + h * 0.2, left.y + bob)
	var sz := h * 0.28
	var wd := maxf(2.5, h * 0.08)
	Ink.stroke(ci, PackedVector2Array([a + Vector2(0, sz), a + Vector2(0, -sz)]), Color(col, alpha), wd, seed_v + 1, 0.2)
	Ink.stroke(ci, PackedVector2Array([a + Vector2(-sz * 0.6, -sz * 0.4), a + Vector2(0, -sz), a + Vector2(sz * 0.6, -sz * 0.4)]),
		Color(col, alpha), wd, seed_v + 2, 0.2)
	x += h * 0.48
	ci.draw_string(Ink.FONT, Vector2(x, base), next, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col, alpha))
	x += Ink.FONT.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	return x - left.x
