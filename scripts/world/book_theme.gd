class_name BookTheme
extends RefCounted
## Theme packs: how a Book looks, as data (`themes` in balance.json) plus one small paper drawer.
##
## A theme: {"name", "spine": "#hex", "paper": {"drawer": "lined", "base": "#hex", "base_night": ...,
## "rule": ..., "margin": ..., "hole": ...}, "decor": ["margin", "holes", ...]}.
## Every color is optional: a missing one falls back to the page palette in `Ink`, which already
## follows Night mode. A "<key>_night" color is used instead of "<key>" on the night page.
## Worlds (Books) pick a theme with "theme"; Bookshop paper skins can reuse the same themes later.

## Paper drawers, one small script each: `static func draw(ci, rect, theme, scale)`.
const DRAWERS := {
	"lined": preload("res://scripts/world/papers/lined.gd"),
	"graph": preload("res://scripts/world/papers/graph.gd"),
	"napkin": preload("res://scripts/world/papers/napkin.gd"),
	"sticky": preload("res://scripts/world/papers/sticky.gd"),
	"board": preload("res://scripts/world/papers/board.gd"),
	"desktop": preload("res://scripts/world/papers/desktop.gd"),
	"phone": preload("res://scripts/world/papers/phone.gd"),
	"arcade": preload("res://scripts/world/papers/arcade.gd"),
	"neon": preload("res://scripts/world/papers/neon.gd"),
	"starchart": preload("res://scripts/world/papers/starchart.gd"),
	"blueprint": preload("res://scripts/world/papers/blueprint.gd"),
	"treasure": preload("res://scripts/world/papers/treasure.gd"),
	"last_page": preload("res://scripts/world/papers/last_page.gd"),
	"verso": preload("res://scripts/world/papers/verso.gd"),
	"music": preload("res://scripts/world/papers/music.gd"),
	# Cosmetic papers (Bookshop → Paper, data in cosmetics.json "papers").
	"dotgrid": preload("res://scripts/world/papers/dotgrid.gd"),
	"kraft": preload("res://scripts/world/papers/kraft.gd"),
	"watercolor": preload("res://scripts/world/papers/watercolor.gd"),
}
const DECOR := preload("res://scripts/world/papers/decor.gd")


static func get_theme(id: String) -> Dictionary:
	var themes: Dictionary = Balance.data.get("themes", {})
	return themes.get(id, themes.get("notebook", {}))


## The theme of the Book that `at_line` is in.
static func of_line(at_line: int, on_track := "") -> Dictionary:
	var w := GameState.world(at_line, on_track)
	return get_theme(String(w.get("theme", "notebook")))


## A color from the theme's paper block, or `fallback` (the `Ink` palette, which follows Night
## mode). At night only a "<key>_night" color counts, so day colors like a yellow sticky pad
## don't glare on the night page unless the theme says how it should look at night.
static func color(theme: Dictionary, key: String, fallback: Color) -> Color:
	var p: Dictionary = theme.get("paper", {})
	var k := key + "_night" if Ink.night else key
	return Color(String(p[k])) if p.has(k) else fallback


static func spine(theme: Dictionary) -> Color:
	return Color(String(theme.get("spine", "#aaaaaa")))


## Draws a whole page of this theme into `rect` (the fight's page, or a small Bookshelf thumbnail
## at `scale` < 1).
static func draw_page(ci: CanvasItem, rect: Rect2, theme: Dictionary, scale := 1.0) -> void:
	var drawer_id := String(theme.get("paper", {}).get("drawer", "lined"))
	var drawer = DRAWERS.get(drawer_id, DRAWERS["lined"])
	drawer.draw(ci, rect, theme, scale)
	for d in theme.get("decor", []):
		DECOR.draw(ci, rect, theme, String(d), scale)
