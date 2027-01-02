extends "res://tests/t.gd"

const ROW := 16  # the font's height
const PADDING := 8  # 설계 3.2: from the border's inner edge to the words
const CORNER := 9  # the corner ornaments (story_ui.py LO); no words stand there

func test_text_rect_keeps_8px_inside_the_border():
	var frame := _frame_thickness()
	ok(DialogBox.TEXT_INSET - frame >= PADDING, "frame %d, inset %d" % [frame, DialogBox.TEXT_INSET])
	var box := Rect2(Vector2.ZERO, DialogBox.SIZE)
	for face in [true, false]:
		ok(box.grow(-DialogBox.TEXT_INSET).encloses(DialogBox.text_rect(face)), str(face))
	eq(DialogBox.text_rect(true).size.x, float(DialogLayout.MAX_WIDTH))
	eq(DialogBox.text_rect(false).size.x, float(DialogLayout.NARRATION_WIDTH))

# How deep the window's art reaches in from its four sides: the deepest pixel that is not the
# colour of the window's middle.
func _frame_thickness() -> int:
	var rects: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/story/story_ui.json"))
	var r: Array = rects.dialog
	var art := FrameUi.SHEET.get_image().get_region(Rect2i(r[0], r[1], r[2], r[3]))
	var size := art.get_size()
	eq(Vector2(size), DialogBox.SIZE, "the art is drawn unstretched")
	var ground := art.get_pixelv(size / 2)
	var deepest := 0
	for depth in 24:
		for x in range(CORNER, size.x - CORNER):
			if art.get_pixel(x, depth) != ground or art.get_pixel(x, size.y - 1 - depth) != ground:
				deepest = depth + 1
		for y in range(CORNER, size.y - CORNER):
			if art.get_pixel(depth, y) != ground or art.get_pixel(size.x - 1 - depth, y) != ground:
				deepest = depth + 1
	return deepest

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
	# The collector reaches every kind of text, or the loop below would pass on nothing.
	var texts: Array = lines.map(func(l): return l.text)
	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/chiyang.json"))
	var town: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/scenes/hanseong_town.json"))
	var passing: Array = town.actors.filter(func(a): return a.has("lines"))
	for sample in [map.start_talk[0].text, map.officer_lines.geunchogo.retreat_line, map.lose.any[1].talk[0].text,
			passing[0].lines[0]]:
		ok(sample in texts, sample)
	ok(lines.any(func(l): return not l.has_face), "narration")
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
		if value.has("role"):  # what a role says
			if value.has("line"):
				found.append({"text": value.line, "has_face": true})
			for said in value.get("talk", []):
				found.append({"text": said.text, "has_face": true})
		if value.get("retreat_line") != null:
			found.append({"text": value.retreat_line, "has_face": true})
		for item in value.values():
			_collect(item, found)
