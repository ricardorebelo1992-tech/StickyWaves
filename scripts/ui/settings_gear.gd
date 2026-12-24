class_name SettingsGear
extends Control
## The hand-drawn gear that opens Settings.

signal tapped

var active := false:
	set(v):
		active = v
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	Settings.changed.connect(queue_redraw)


var _boil := -1


func _process(_delta: float) -> void:
	# Keep the ink boiling: redraw when the boil steps (Ink.BOIL_FPS), not every frame.
	var b := OnScreen.boil_step()
	if b != _boil:
		_boil = b
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		Audio.play("tap")
		tapped.emit()
		accept_event()


func _draw() -> void:
	var c := Vector2(36, 40)
	if active:
		Ink.disc(self, c, 30.0, Ink.HIGHLIGHT)
	StickyTab.draw_icon(self, "gear", c, 32.0, Ink.PLAYER)
