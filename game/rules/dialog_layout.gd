class_name DialogLayout
extends RefCounted

const MAX_WIDTH := 336  # the box is 448: 92 left of the words, 20 right, for the end marker
const NARRATION_WIDTH := 384  # no face: 32 on each side
const LINES := 3

# HBIOS-SYS 16px: ASCII is half width.
static func text_width(s: String) -> int:
	var width := 0
	for i in s.length():
		width += 8 if s.unicode_at(i) < 128 else 16
	return width

# Lines break at spaces, or inside a word too long for one line; "\n" always breaks. A paragraph
# that fits on one page is not split across two.
static func pages(text: String, width := MAX_WIDTH) -> Array[String]:
	var lines: Array[String] = []
	for paragraph in text.split("\n"):
		var own := _lines(paragraph, width)
		var room := LINES - lines.size() % LINES
		if own.size() <= LINES and own.size() > room and room < LINES:
			for i in room:
				lines.append("")  # pads the page, so the paragraph starts the next one
		lines.append_array(own)
	var result: Array[String] = []
	for i in range(0, lines.size(), LINES):
		var page := "\n".join(lines.slice(i, i + LINES)).strip_edges()
		if not page.is_empty():  # nobody should have to click through an empty box
			result.append(page)
	return result

# One paragraph broken into lines.
static func _lines(paragraph: String, width := MAX_WIDTH) -> Array[String]:
	var lines: Array[String] = []
	var line := ""
	for word in paragraph.split(" ", false):
		var joined: String = word if line.is_empty() else line + " " + word
		if text_width(joined) <= width:
			line = joined
			continue
		if not line.is_empty():
			lines.append(line)
		line = ""
		for character in word:
			if text_width(line + character) > width:
				lines.append(line)
				line = ""
			line += character
	lines.append(line)
	return lines

# speaker_y is inside the scene window, -1 if the speaker is not in the scene.
static func box_on_top(speaker_y: int, window_h: int) -> bool:
	return speaker_y >= window_h / 2
