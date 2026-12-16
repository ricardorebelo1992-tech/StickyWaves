extends Node
## Builds the game: the paper page, the battlefield on top of it, and the UI.

var paper: Paper
var battlefield: Battlefield
var ui: GameUI


func _ready() -> void:
	randomize()
	paper = Paper.new()
	add_child(paper)
	battlefield = Battlefield.new()
	battlefield.name = "Battlefield"
	add_child(battlefield)
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = GameUI.new()
	layer.add_child(ui)
	battlefield.enemies_left_changed.connect(ui.hud.set_enemies_left)
	get_viewport().size_changed.connect(_layout)
	_layout()


## Centers the Doodle in the space between the HUD and the bottom tabs.
func _layout() -> void:
	var view := get_viewport().get_visible_rect().size
	var top := Hud.HEIGHT
	var bottom := view.y - GameUI.NAV_HEIGHT
	var center := Vector2(view.x * 0.5, (top + bottom) * 0.5 + 30.0)
	battlefield.base_position = center
	battlefield.position = center
	battlefield.play_rect = Rect2(Vector2(0, top) - center, Vector2(view.x, bottom - top))
