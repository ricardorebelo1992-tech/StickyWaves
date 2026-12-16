class_name BookshopScreen
extends NotebookScreen
## The Bookshop: the game's market. A placeholder for now: what's sold here (and whether
## anything costs real money) is still Ricardo's call, so nothing is for sale yet.

signal studio_requested


func _init() -> void:
	super("Bookshop")
	Sketchbook.skin_changed.connect(mark_dirty)


func rebuild() -> void:
	add_section("Doodle Studio")
	add_note("Draw your Doodle's own head, pick its colours, and watch it fight. Premium: free while the game is being made.", 0.8)
	var open := make_button("Open the Doodle Studio", func() -> void: studio_requested.emit())
	body.add_child(open)
	if DoodleSkin.active():
		add_note("You're using your own drawing.", 0.6)
	add_section("Coming soon")
	add_note("The Bookshop is still stocking its shelves. Coming soon:", 0.85)
	for line in [
		"Doodle skins: hats, scarves and pen colours",
		"Paper styles: graph paper, napkin, chalkboard",
		"Ink colours and weapon glow trails",
		"Ring decorations",
	]:
		add_note("•  " + line, 0.7)
	add_note("Everything here will be for looks only: nothing that makes your Doodle stronger.", 0.55)
