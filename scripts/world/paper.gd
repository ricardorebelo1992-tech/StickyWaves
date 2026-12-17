class_name Paper
extends Node2D
## The page the fight happens on. Its look comes from the current Book's theme pack
## (`themes` in balance.json, drawn by `BookTheme`): lined notebook, graph paper, napkin,
## sticky notes, chalkboard... It only redraws when the Book, the window or Night mode changes.

var theme_id := "notebook"


func _ready() -> void:
	get_viewport().size_changed.connect(queue_redraw)
	Settings.changed.connect(queue_redraw)


func set_theme(id: String) -> void:
	theme_id = id
	queue_redraw()


func _draw() -> void:
	BookTheme.draw_page(self, get_viewport_rect(), BookTheme.get_theme(theme_id))
