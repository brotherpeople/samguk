class_name DialogLayout
extends RefCounted

const MAX_WIDTH := 352
const LINES := 3

# HBIOS-SYS 16px: ASCII is half width.
static func text_width(s: String) -> int:
	var width := 0
	for i in s.length():
		width += 8 if s.unicode_at(i) < 128 else 16
	return width

# Lines break at spaces, or inside a word too long for one line; "\n" always breaks.
static func pages(text: String) -> Array[String]:
	var lines: Array[String] = []
	for paragraph in text.split("\n"):
		var line := ""
		for word in paragraph.split(" ", false):
			var joined: String = word if line.is_empty() else line + " " + word
			if text_width(joined) <= MAX_WIDTH:
				line = joined
				continue
			if not line.is_empty():
				lines.append(line)
			line = ""
			for character in word:
				if text_width(line + character) > MAX_WIDTH:
					lines.append(line)
					line = ""
				line += character
		lines.append(line)
	var result: Array[String] = []
	for i in range(0, lines.size(), LINES):
		var page := "\n".join(lines.slice(i, i + LINES)).strip_edges()
		if not page.is_empty():  # nobody should have to click through an empty box
			result.append(page)
	return result

# speaker_y is inside the scene window, -1 if the speaker is not in the scene.
static func box_on_top(speaker_y: int, window_h: int) -> bool:
	return speaker_y >= window_h / 2
