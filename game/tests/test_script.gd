extends "res://tests/t.gd"

func test_runner_waits_for_done():
	var r := ScriptRunner.new([{"cmd": "say", "text": "a"}, {"cmd": "wait", "frames": 3}])
	eq(r.current().cmd, "say")
	eq(r.current().cmd, "say", "asking again does not advance")
	r.done(); eq(r.current().cmd, "wait")
	r.done(); ok(r.finished()); eq(r.current(), {})

func test_pages_wrap_and_split():
	eq(DialogLayout.text_width("가a"), 24)
	var long := "가나다라마바사아자차 ".repeat(9).strip_edges()  # 9 words of 160 px
	var pages := DialogLayout.pages(long)
	eq(pages.size(), 2)
	eq(pages[0].split("\n").size(), 3)
	for line in pages[0].split("\n"):
		ok(DialogLayout.text_width(line) <= DialogLayout.MAX_WIDTH, line)
	eq(DialogLayout.pages("하나\n둘"), ["하나\n둘"] as Array[String])

func test_pages_break_long_word_by_characters():
	# 22 Korean characters fill a line (352 px); the 23rd goes to the next one.
	eq(DialogLayout.pages("가".repeat(23)), ["가".repeat(22) + "\n가"] as Array[String])
	# A long word starts on its own line, and the next word may follow its tail.
	eq(DialogLayout.pages("a " + "가".repeat(23) + " b"), ["a\n" + "가".repeat(22) + "\n가 b"] as Array[String])

func test_box_side():
	ok(DialogLayout.box_on_top(300, 352), "speaker low -> box on top")
	ok(DialogLayout.box_on_top(176, 352), "the middle counts as low")
	ok(not DialogLayout.box_on_top(175, 352))
	ok(not DialogLayout.box_on_top(40, 352))
	ok(not DialogLayout.box_on_top(-1, 352), "no speaker -> bottom")

func test_pages_are_never_blank():
	eq(DialogLayout.pages(""), [] as Array[String])
	eq(DialogLayout.pages("\n\n"), [] as Array[String])
	eq(DialogLayout.pages("하나\n둘\n셋\n"), ["하나\n둘\n셋"] as Array[String])
