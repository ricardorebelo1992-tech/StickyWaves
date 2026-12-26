class_name DoodlePreview
extends Control
## The Doodle standing on a scrap of paper, wearing an outfit and an ink: the Bookshop's mirror
## (big, idling and cheering now and then) and its outfit thumbnails (small and still).
## Wears the player's Doodle Studio drawing too, so the preview is what you'll see in a fight.

const OUTFITS_PATH := "res://scripts/figures/outfits.gd"

var figure: StickFigure
var animated := true
var _time := 0.0
var _step := 1.0 ## Time since the figure last moved: it steps at OnScreen.ANIM_FPS.


func _init(box: Vector2, h: float, line_w: float, live := true) -> void:
	custom_minimum_size = box
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	animated = live
	figure = StickFigure.new()
	figure.height = h
	figure.line_width = line_w
	figure.position = Vector2(box.x * 0.5, box.y - maxf(8.0, h * 0.08))
	add_child(figure)
	resized.connect(func() -> void: figure.position.x = size.x * 0.5)


func _ready() -> void:
	figure.animate(0.0)
	set_process(animated)


## Dresses the figure: the Studio drawing (if any), then `ink_id`'s colour, then `outfits` (one
## piece id or a list: head, body and legs pieces, see DoodleSkin.look).
## `pencil` is the plain pencil colour (dark ink on the Bookshop's cream picture cards).
## `studio` false: the plain Doodle, without the Studio drawing (the Bookshop's item cards).
func wear(outfits: Variant, ink_id: String, pencil := Ink.PLAYER, studio := true) -> void:
	var look := DoodleSkin.look(outfits, ink_id, studio)
	if pencil != Ink.PLAYER:
		look = _repencil(look, "#" + Ink.PLAYER.to_html(false), "#" + pencil.to_html(false))
	DoodleSkin.wear(figure, look, pencil)
	figure.queue_redraw()


## `look` with every stroke drawn in colour `from` redrawn in `to` (outfit lines on a coloured
## Doodle are pencil-coloured, and the pencil is dark on a cream card even on a night page).
static func _repencil(look: Dictionary, from: String, to: String) -> Dictionary:
	var out := look.duplicate()
	for part: String in DoodleSkin.PARTS + DoodleSkin.LIMB_KEYS:
		var strokes: Array = look.get(part, [])
		if strokes.is_empty():
			continue
		var fixed: Array = []
		for st: Dictionary in strokes:
			if String(st.get("c", "")).to_lower() == from.to_lower():
				var copy := st.duplicate()
				copy["c"] = to
				fixed.append(copy)
			else:
				fixed.append(st)
		out[part] = fixed
	return out


## Idles only while on screen, at OnScreen.ANIM_FPS; cheers every five seconds.
func _process(delta: float) -> void:
	_step += delta
	if _step + 0.001 < 1.0 / OnScreen.ANIM_FPS or not OnScreen.seen(self):
		return
	var dt := minf(_step, 0.1)
	_step = 0.0
	_time += dt
	if fmod(_time, 5.0) < dt:
		figure.cheer = 1.0
	figure.animate(dt)


## True once the outfit drawings are in the game.
static func outfits_ready() -> bool:
	return ResourceLoader.exists(OUTFITS_PATH)


## Puts outfit `outfit_id` on `f`, if outfit drawings exist. Works with either a figure that
## draws its own outfit (an `outfit` property) or `Outfits.skin(id)` strokes in the Doodle
## Studio format, which are layered on top of whatever the figure already wears.
static func dress(f: StickFigure, outfit_id: String) -> void:
	if "outfit" in f:
		f.set("outfit", outfit_id)
		return
	if outfit_id == "" or not outfits_ready():
		return
	var script := load(OUTFITS_PATH) as Script
	if script == null:
		return
	var s: Variant = script.call("skin", outfit_id)
	if not s is Dictionary:
		return
	var skin := s as Dictionary
	var head: Array = skin.get("head", [])
	if not head.is_empty():
		f.custom_head = f.custom_head + head
		f.head_style = "custom"
	var parts := f.custom_parts.duplicate()
	for part: String in ["torso", "arm", "leg"]:
		var extra: Array = skin.get(part, [])
		if not extra.is_empty():
			parts[part] = (parts.get(part, []) as Array) + extra
	f.custom_parts = parts
