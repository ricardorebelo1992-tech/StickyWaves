class_name DoodlePreview
extends Control
## The Doodle standing on a scrap of paper, wearing an outfit and an ink: the Bookshop's mirror
## (big, idling and cheering now and then) and its outfit thumbnails (small and still).
## Wears the player's Doodle Studio drawing too, so the preview is what you'll see in a fight.

const OUTFITS_PATH := "res://scripts/figures/outfits.gd"

var figure: StickFigure
var animated := true
var _time := 0.0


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


## Dresses the figure: the Studio drawing (if any), then `ink_id`'s colour, then outfit `outfit_id`.
func wear(outfit_id: String, ink_id: String) -> void:
	DoodleSkin.apply(figure, Ink.PLAYER)
	var hex := String(Store.ink(ink_id).get("color", ""))
	if hex != "":
		figure.ink_color = Color(hex)
	dress(figure, outfit_id)
	figure.queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	if fmod(_time, 5.0) < delta:
		figure.cheer = 1.0
	figure.animate(delta)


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
