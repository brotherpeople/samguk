class_name Hover

# What the mouse is on in a story scene: a figure, else a door or an exit, else nothing. It agrees
# with what a click there would do.

# {kind: "actor"|"door"|"exit"|"", name: String, target: Object}. The target is the ActorSprite, or
# the outline of a door's or exit's picture, null for one without a picture.
static func at(view: SceneView, pos: Vector2) -> Dictionary:
	if FrameUi.WINDOW.has_point(pos) and view.hoverable():
		var c := view.cell_at(pos)
		var who := view.other_at(c)
		if who != null:
			return {"kind": "actor", "name": who.data.get("name",
					Game.items.officer_names.get(who.id, "")), "target": who}
		var door := view.door_at(c)
		if not door.is_empty():
			return {"kind": "exit" if view.is_exit(door) else "door", "name": door.get("name", ""),
					"target": view.glow(door.get("prop", ""))}
	return {"kind": "", "name": "", "target": null}
