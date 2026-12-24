class_name DoodleSkin
extends RefCounted
## The Doodle Studio's drawing: the player's own look for the Doodle (head, body, arms, legs),
## kept as pen strokes so it stays crisp at any size and wobbles like the rest of the ink.
##
## Saved in `Sketchbook.skin`:
##   {"on": bool, "body": "" or "#rrggbb", "keep": {"torso": bool, "arm": bool, "leg": bool},
##    "mode": "parts" or "free",
##    "head" / "torso" / "arm" / "leg" / "free": [{"c": "ink" or "#rrggbb", "w": float, "p": [x, y, ...]}]}
## Mode "free" ("Draw anything"): one whole drawing replaces the stick figure. Its points are in a
## box as tall as the figure and as wide (y = -1 top, +1 the feet), and it moves as one piece:
## it hops and sways when walking, squashes when hit, leans into attacks.
## Mode "parts" ("Dress the Doodle"): drawings ride on the stick figure's head and bones.
## Head points are in a unit square (-1..1) centred on the head, where 1 = SPAN head radii.
## Body-part points ride on their bone: y runs from the bone's root (-1: neck, shoulder, hip) to
## its tip (+1: hip, hand, foot), so arms and legs bend at the elbow and knee; x is across the
## bone, 1 = ACROSS[part] bone lengths. Both arms share one drawing, as do both legs. "keep" says
## whether the plain stick line is still drawn under that part. Widths are in head radii; "ink"
## strokes use the Doodle's own ink, so they follow the night page.
##
## The Bookshop's clothes (head, body and legs pieces, Store.worn(), see Outfits) and ink are worn
## on top: `current()` is the look the Doodle really has. The clothes' strokes join the Studio
## drawing's own ("parts" mode; a "Draw anything" drawing replaces the whole figure, so it wears
## no outfit), or sit on the classic Doodle, whose head and eyes are then drawn as strokes too
## ("classic_head": true) so the hat goes over them. The equipped ink is the body colour unless the drawing sets its own.

const SPAN := 3.0 ## The drawing area reaches this many head radii out from the head's centre.
const PARTS := ["head", "torso", "arm", "leg"]
const ALL_PARTS := ["head", "torso", "arm", "leg", "free"]
const ACROSS := {"torso": 0.5, "arm": 0.3, "leg": 0.25}
const LENGTH := {"torso": 0.33, "arm": 0.35, "leg": 0.47} ## Bone length as a share of the figure's height.
const MAX_STROKES := 200
const MAX_POINTS := 6000
const WIDTHS := [0.2, 0.32, 0.5] ## Fine, medium and bold pens, in head radii.
const COLORS := ["ink", "#e0413a", "#f08c2a", "#f2c12e", "#3fae5a", "#3a7bd5", "#8a4fd0", "#ec6fae", "#8b5a2b", "#ffffff"]
const BODY_COLORS := ["", "#e0413a", "#3fae5a", "#3a7bd5", "#8a4fd0", "#ec6fae", "#8b5a2b", "#2b2b2b"]


static func active() -> bool:
	return bool(Sketchbook.skin.get("on", false)) and has_drawing(Sketchbook.skin)


static func has_drawing(s: Dictionary) -> bool:
	if String(s.get("mode", "parts")) == "free":
		return not (s.get("free", []) as Array).is_empty()
	for part: String in PARTS:
		if not (s.get(part, []) as Array).is_empty():
			return true
	return false


## The Doodle's body ink: the chosen colour, or the page's ink.
static func body_color(default_col: Color) -> Color:
	var hex := String(current().get("body", ""))
	return default_col if hex == "" else Color(hex)


## Puts the Doodle's look (Studio drawing, outfit and ink) on a figure, or the classic Doodle.
## Cheap enough to call every frame: the merged look is only rebuilt when something changes.
static func apply(f: StickFigure, default_col: Color) -> void:
	wear(f, current(), default_col)


static var _look: Dictionary = {}
static var _look_key: Array = []
static var _look_src: Dictionary = {}
static var _look_dirty := true
static var _hooked := false


## The look the Doodle has now: the Studio drawing (if on) with the Bookshop clothes and ink.
static func current() -> Dictionary:
	var studio := active()
	var ids := _known(Store.worn())
	var ink_hex := String(Store.ink(String(Store.equipped.get("ink", "black"))).get("color", ""))
	if ids.is_empty() and ink_hex == "":
		return Sketchbook.skin if studio else {}
	if not _hooked:
		_hooked = true
		Store.equipped_changed.connect(func() -> void: _look_dirty = true)
		Sketchbook.skin_changed.connect(func() -> void: _look_dirty = true)
	var key := [ids, ink_hex, studio, Ink.PLAYER]
	if _look_dirty or key != _look_key or not is_same(_look_src, Sketchbook.skin):
		_look = _dress(Sketchbook.skin if studio else {}, ids, ink_hex)
		_look_key = key
		_look_src = Sketchbook.skin
		_look_dirty = false
	return _look


## The Doodle's look as if it wore `outfits` (one piece id, or a list of them: head, body and
## legs, mixed from anywhere) and ink `ink_id`, for previews and thumbnails: the Studio drawing
## (if on) dressed like `current()` would dress it.
static func look(outfits: Variant, ink_id: String) -> Dictionary:
	var ink_hex := String(Store.ink(ink_id).get("color", ""))
	var ids: Array[String] = []
	if outfits is String:
		ids.append(String(outfits))
	elif outfits is Array:
		for id: Variant in outfits:
			ids.append(String(id))
	ids = _known(ids)
	var base: Dictionary = Sketchbook.skin if active() else {}
	if ids.is_empty() and ink_hex == "":
		return base
	return _dress(base, ids, ink_hex)


## The ids in `ids` that have a drawing.
static func _known(ids: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for id in ids:
		if id != "" and not Outfits.skin(id).is_empty():
			out.append(id)
	return out


## Drawing `s` ({} = the classic Doodle) wearing the clothes `ids` with body ink `ink_hex`.
static func _dress(s: Dictionary, ids: Array[String], ink_hex: String) -> Dictionary:
	var out := s.duplicate()
	if s.is_empty():
		out = {"on": true, "body": "", "mode": "parts", "keep": {"torso": true, "arm": true, "leg": true}}
	if String(out.get("body", "")) == "":
		out["body"] = ink_hex
	if ids.is_empty() or String(out.get("mode", "parts")) == "free":
		return out
	# Outfit lines drawn in "ink" stay pencil-coloured even on a coloured Doodle.
	var pencil := "ink" if String(out["body"]) == "" else "#" + Ink.PLAYER.to_html(false)
	for id in ids:
		var outfit := Outfits.skin(id)
		for part: String in PARTS:
			var extra: Array = outfit.get(part, [])
			if extra.is_empty():
				continue
			var merged: Array = (out.get(part, []) as Array).duplicate()
			for st: Dictionary in extra:
				merged.append(st if String(st["c"]) != "ink" else {"c": pencil, "w": st["w"], "p": st["p"]})
			out[part] = merged
			if part == "head" and (s.get("head", []) as Array).is_empty():
				out["classic_head"] = true
	return out


## The classic head (a loop and two eyes) as strokes, so an outfit can be drawn over it.
static func _classic_head(f: StickFigure) -> Array:
	var r := 1.0 / SPAN
	var w := f.line_width / maxf(0.1 * f.height, 0.001)
	var loop: Array = []
	for i in 16:
		var a := -PI * 0.6 + TAU * 1.06 * i / 15.0
		var rr := r * (1.0 + 0.04 * sin(i * 2.3))
		loop.append_array([cos(a) * rr, sin(a) * rr])
	return [{"c": "ink", "w": w, "p": loop},
		{"c": "ink", "w": w * 0.9, "p": [0.2 * r, -0.15 * r]},
		{"c": "ink", "w": w * 0.9, "p": [0.6 * r, -0.15 * r]}]


## Puts drawing `s` (same format as the save) on figure `f`.
static func wear(f: StickFigure, s: Dictionary, default_col: Color) -> void:
	var free := String(s.get("mode", "parts")) == "free"
	f.free_drawing = s.get("free", []) if free else []
	var head: Array = s.get("head", []) if not free else []
	if bool(s.get("classic_head", false)) and not head.is_empty():
		head = _with_classic_head(f, s, head)
	f.custom_head = head
	f.head_style = "custom" if not head.is_empty() else "face"
	f.custom_parts = s if not free else {}
	var hex := String(s.get("body", ""))
	f.ink_color = default_col if hex == "" else Color(hex)


## `head` with the classic head under it, kept on the figure until the look or its size changes.
static func _with_classic_head(f: StickFigure, s: Dictionary, head: Array) -> Array:
	var key := [f.line_width, f.height]
	if f.has_meta("skin_src") and is_same(f.get_meta("skin_src"), s) and f.get_meta("skin_key") == key:
		return f.get_meta("skin_head")
	var full := _classic_head(f) + head
	f.set_meta("skin_src", s)
	f.set_meta("skin_key", key)
	f.set_meta("skin_head", full)
	return full


## Draws the strokes around `center`. `ink` is the figure's ink (already tinted by hits);
## `flash` tints coloured strokes red too. `reveal` < 1 draws only the first strokes.
static func draw_head(ci: CanvasItem, center: Vector2, head_r: float, strokes: Array, ink: Color,
		flash: float, seed_value: int, reveal := 1.0, wobble := 0.5) -> void:
	var span := head_r * SPAN
	var shown := strokes.size() * clampf(reveal, 0.0, 1.0)
	for k in strokes.size():
		var part := clampf(shown - k, 0.0, 1.0)
		if part <= 0.0:
			break
		var st: Dictionary = strokes[k]
		var col := ink if String(st.get("c", "ink")) == "ink" else Color(String(st["c"])).lerp(Ink.HIT, flash * 0.8)
		col.a = ink.a
		var w := maxf(1.0, float(st.get("w", 0.3)) * head_r)
		var flat: Array = st.get("p", [])
		if flat.size() == 2:
			Ink.disc(ci, center + Vector2(flat[0], flat[1]) * span, w * 0.5, col)
			continue
		var pts := PackedVector2Array()
		for i in range(0, flat.size() - 1, 2):
			pts.append(center + Vector2(float(flat[i]), float(flat[i + 1])) * span)
		Ink.stroke(ci, pts, col, w, seed_value + k * 3, wobble, part)


## Draws a body part's strokes along its bone `path` (root first; 2 or 3 points).
static func draw_part(ci: CanvasItem, path: PackedVector2Array, part: String, strokes: Array, ink: Color,
		flash: float, head_r: float, seed_value: int, reveal := 1.0, wobble := 0.4) -> void:
	if path.size() < 2 or strokes.is_empty():
		return
	var cum: Array[float] = [0.0]
	for i in range(1, path.size()):
		cum.append(cum[i - 1] + path[i].distance_to(path[i - 1]))
	var total: float = maxf(cum[cum.size() - 1], 0.001)
	var across := float(ACROSS.get(part, 0.3)) * total
	var shown := strokes.size() * clampf(reveal, 0.0, 1.0)
	for k in strokes.size():
		var part_shown := clampf(shown - k, 0.0, 1.0)
		if part_shown <= 0.0:
			break
		var st: Dictionary = strokes[k]
		var col := ink if String(st.get("c", "ink")) == "ink" else Color(String(st["c"])).lerp(Ink.HIT, flash * 0.8)
		col.a = ink.a
		var w := maxf(1.0, float(st.get("w", 0.3)) * head_r)
		var flat: Array = st.get("p", [])
		var pts := PackedVector2Array()
		for i in range(0, flat.size() - 1, 2):
			pts.append(_on_bone(path, cum, total, across, float(flat[i]), float(flat[i + 1])))
		if pts.size() == 1:
			Ink.disc(ci, pts[0], w * 0.5, col)
		else:
			Ink.stroke(ci, pts, col, w, seed_value + k * 3, wobble, part_shown)


## A point x across / y along the bone, in the figure's space.
static func _on_bone(path: PackedVector2Array, cum: Array[float], total: float, across: float, x: float, y: float) -> Vector2:
	var d := (y + 1.0) * 0.5 * total
	var i := 1
	while i < path.size() - 1 and cum[i] < d:
		i += 1
	var seg := path[i] - path[i - 1]
	var seg_len := maxf(seg.length(), 0.001)
	var t := clampf((d - cum[i - 1]) / seg_len, 0.0, 1.0)
	var tangent := seg / seg_len
	return path[i - 1].lerp(path[i], t) + tangent.rotated(-PI * 0.5) * x * across


## Draws a whole free drawing standing on `feet`, `height` tall (y = -1 is the top).
static func draw_free(ci: CanvasItem, feet: Vector2, height: float, strokes: Array, ink: Color,
		flash: float, seed_value: int, reveal := 1.0, wobble := 0.5) -> void:
	var half := height * 0.5
	var center := feet - Vector2(0, half)
	var head_r := height * 0.1
	var shown := strokes.size() * clampf(reveal, 0.0, 1.0)
	for k in strokes.size():
		var part_shown := clampf(shown - k, 0.0, 1.0)
		if part_shown <= 0.0:
			break
		var st: Dictionary = strokes[k]
		var col := ink if String(st.get("c", "ink")) == "ink" else Color(String(st["c"])).lerp(Ink.HIT, flash * 0.8)
		col.a = ink.a
		var w := maxf(1.0, float(st.get("w", 0.3)) * head_r)
		var flat: Array = st.get("p", [])
		var pts := PackedVector2Array()
		for i in range(0, flat.size() - 1, 2):
			pts.append(center + Vector2(float(flat[i]), float(flat[i + 1])) * half)
		if pts.size() == 1:
			Ink.disc(ci, pts[0], w * 0.5, col)
		else:
			Ink.stroke(ci, pts, col, w, seed_value + k * 3, wobble, part_shown)


## Cleans a drawing loaded from a save or the cloud: known keys only, numbers in range, size caps.
static func sanitize(d: Variant) -> Dictionary:
	if typeof(d) != TYPE_DICTIONARY:
		return {}
	var out := {"on": bool(d.get("on", false)), "body": "", "keep": {},
		"mode": "free" if String(d.get("mode", "parts")) == "free" else "parts"}
	var body := String(d.get("body", ""))
	if body == "" or body.is_valid_html_color():
		out["body"] = body
	var keep: Variant = d.get("keep", {})
	for part: String in ["torso", "arm", "leg"]:
		out["keep"][part] = bool(keep.get(part, true)) if typeof(keep) == TYPE_DICTIONARY else true
	var total := 0
	var count := 0
	for part: String in ALL_PARTS:
		out[part] = []
		var raw: Variant = d.get(part, [])
		if typeof(raw) != TYPE_ARRAY:
			continue
		for st: Variant in raw:
			if typeof(st) != TYPE_DICTIONARY or count >= MAX_STROKES:
				continue
			var cleaned := _clean_stroke(st, MAX_POINTS - total)
			if not cleaned.is_empty():
				out[part].append(cleaned)
				count += 1
				total += (cleaned["p"] as Array).size() / 2
	return out


static func _clean_stroke(st: Dictionary, budget: int) -> Dictionary:
	if budget <= 0:
		return {}
	var c := String(st.get("c", "ink"))
	if c != "ink" and not c.is_valid_html_color():
		c = "ink"
	var flat: Array = st.get("p", []) if typeof(st.get("p", [])) == TYPE_ARRAY else []
	var pts: Array = []
	for i in range(0, flat.size() - 1, 2):
		if pts.size() / 2 >= budget:
			break
		pts.append(clampf(float(flat[i]), -1.0, 1.0))
		pts.append(clampf(float(flat[i + 1]), -1.0, 1.0))
	if pts.size() < 2:
		return {}
	return {"c": c, "w": clampf(float(st.get("w", 0.3)), 0.05, 1.5), "p": pts}
