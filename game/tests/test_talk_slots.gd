extends "res://tests/t.gd"

const H := 352
const HIGH := 40  # in the upper half of the window
const LOW := 300

func test_first_speaker_by_position():
	eq(TalkSlots.new().slot_for("a", HIGH, H, "", false), TalkSlots.BOTTOM)
	eq(TalkSlots.new().slot_for("a", LOW, H, "", false), TalkSlots.TOP)

func test_reply_takes_other_slot():
	var s := TalkSlots.new()
	eq(s.slot_for("a", LOW, H, "", false), TalkSlots.TOP)
	eq(s.slot_for("b", LOW, H, "", false), TalkSlots.BOTTOM, "whatever b's position")
	eq(s.slot_for("a", HIGH, H, "", false), TalkSlots.TOP, "a keeps its slot")
	eq(s.slot_for("b", LOW, H, "", false), TalkSlots.BOTTOM)

func test_third_speaker_by_position():
	var s := TalkSlots.new()
	s.slot_for("a", LOW, H, "", false)
	s.slot_for("b", LOW, H, "", false)
	eq(s.slot_for("c", LOW, H, "", false), TalkSlots.TOP)
	eq(s.slot_for("d", HIGH, H, "", false), TalkSlots.BOTTOM)

func test_override_wins():
	var s := TalkSlots.new()
	eq(s.slot_for("a", HIGH, H, "top", false), TalkSlots.TOP)
	eq(s.slot_for("a", HIGH, H, "bottom", false), TalkSlots.BOTTOM)
	eq(s.slot_for("b", LOW, H, "top", false), TalkSlots.TOP)

func test_voice_goes_bottom():
	var s := TalkSlots.new()
	eq(s.slot_for("voice", -1, H, "", false), TalkSlots.BOTTOM)
	eq(s.slot_for("a", LOW, H, "", false), TalkSlots.TOP, "the voice is not remembered")

func test_picture_forces_bottom():
	var s := TalkSlots.new()
	eq(s.slot_for("a", LOW, H, "top", true), TalkSlots.BOTTOM)
	eq(s.slot_for("a", LOW, H, "", false), TalkSlots.TOP, "not remembered under a picture")

func test_reset_forgets():
	var s := TalkSlots.new()
	s.slot_for("a", LOW, H, "", false)
	s.reset()
	eq(s.slot_for("b", LOW, H, "", false), TalkSlots.TOP)

func test_override_is_one_off():
	var s := TalkSlots.new()
	eq(s.slot_for("a", LOW, H, "", false), TalkSlots.TOP)
	eq(s.slot_for("a", LOW, H, "bottom", false), TalkSlots.BOTTOM)
	eq(s.slot_for("a", LOW, H, "", false), TalkSlots.TOP, "back to its own slot")

func test_override_is_for_that_line_only():
	var s := TalkSlots.new()
	eq(s.slot_for("a", HIGH, H, "top", false), TalkSlots.TOP)
	eq(s.slot_for("a", HIGH, H, "", false), TalkSlots.BOTTOM, "a's next line follows the position rule")
	eq(s.slot_for("b", HIGH, H, "", false), TalkSlots.TOP, "b is not pulled by a's one-line override")
