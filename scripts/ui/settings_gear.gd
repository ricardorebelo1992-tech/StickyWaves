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


func _process(_delta: float) -> void:
	queue_redraw() # keep the ink boiling


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		Audio.play("tap")
		tapped.emit()
		accept_event()


func _draw() -> void:
	var c := size * 0.5
	if active:
		draw_circle(c, size.x * 0.46, Ink.HIGHLIGHT)
	StickyTab.draw_icon(self, "gear", c, size.x * 0.42, Ink.PLAYER)
