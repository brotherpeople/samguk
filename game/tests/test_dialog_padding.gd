extends "res://tests/t.gd"

const ROW := 16  # the font's height

func test_text_rect_keeps_8px_inside_the_border():
	eq(DialogBox.TEXT_INSET, 14)
	var box := Rect2(Vector2.ZERO, DialogBox.SIZE)
	for face in [true, false]:
		ok(box.grow(-DialogBox.TEXT_INSET).encloses(DialogBox.text_rect(face)), str(face))
	eq(DialogBox.text_rect(true).size.x, float(DialogLayout.MAX_WIDTH))
	eq(DialogBox.text_rect(false).size.x, float(DialogLayout.NARRATION_WIDTH))

# Where the name, the three lines and the end marker are drawn.
func test_drawn_words_stay_in_the_text_rect():
	var block := Vector2(0, (DialogLayout.LINES - 1) * DialogBox.LINE + ROW)
	for face in [true, false]:
		var room := DialogBox.text_rect(face)
		var at := DialogBox.BODY_AT if face else DialogBox.NARRATION_AT
		ok(room.encloses(Rect2(at, Vector2(room.size.x, block.y))), "body %s" % face)
	ok(DialogBox.text_rect(true).encloses(Rect2(DialogBox.NAME_AT, Vector2(16, ROW))), "name")
	ok(DialogBox.NAME_AT.y + ROW <= DialogBox.BODY_AT.y, "name above the words")
	ok(DialogBox.FACE_AT.x + FrameUi.FACE_SIZE.x < DialogBox.BODY_AT.x, "face beside the words")
	ok(Rect2(Vector2.ZERO, DialogBox.SIZE).grow(-DialogBox.TEXT_INSET).encloses(
			Rect2(DialogBox.MARK_AT, Vector2(8, 8))), "end marker")

func test_both_windows_stay_in_the_scene_window():
	var box := DialogBox.new()
	for slot in [TalkSlots.TOP, TalkSlots.BOTTOM]:
		ok(FrameUi.WINDOW.encloses(Rect2(box.box(slot).position, DialogBox.SIZE)), str(slot))
	eq(box.at.y, float(DialogBox.BOTTOM_Y))
	box.free()

func test_every_line_fits_the_padded_box():
	var lines := _all_lines()
	ok(lines.size() > 162, str(lines.size()))
	for line in lines:
		var width := DialogLayout.MAX_WIDTH if line.has_face else DialogLayout.NARRATION_WIDTH
		for page in DialogLayout.pages(line.text, width):
			var rows: PackedStringArray = page.split("\n")
			ok(rows.size() <= DialogLayout.LINES, line.text)
			for row in rows:
				ok(Hud.FONT.get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1, Hud.FONT_SIZE).x
						<= DialogBox.text_rect(line.has_face).size.x, row)

# Every text a dialog window can show: {text, has_face}.
func _all_lines() -> Array:
	var found: Array = []
	for dir in ["res://data/scenes/", "res://data/maps/"]:
		for file in DirAccess.get_files_at(dir):
			if file.ends_with(".json"):
				_collect(JSON.parse_string(FileAccess.get_file_as_string(dir + file)), found)
	return found

func _collect(value: Variant, found: Array) -> void:
	if value is Array:
		for item in value:
			_collect(item, found)
	elif value is Dictionary:
		if value.get("cmd", "") in ["say", "narrate"] and value.has("text"):
			found.append({"text": value.text, "has_face": value.cmd == "say"})
		for text in value.get("lines", []):  # what a figure says in passing
			found.append({"text": text, "has_face": true})
		if value.get("retreat_line") != null:
			found.append({"text": value.retreat_line, "has_face": true})
		for item in value.values():
			_collect(item, found)
