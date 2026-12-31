class_name TalkSlots
extends RefCounted

# Which of the two dialog boxes each speaker of a scene talks in.

const TOP := 0
const BOTTOM := 1

var _slots := {}  # who -> slot

# speaker_y is inside the scene window, -1 if the speaker is not in the scene; override is "top",
# "bottom" or "" and holds for that line only. The second speaker answers in the box the first left free.
func slot_for(who: String, speaker_y: int, window_h: int, override: String, picture: bool) -> int:
	if picture:
		return BOTTOM
	if override != "":
		return TOP if override == "top" else BOTTOM  # not remembered
	var slot := TOP if DialogLayout.box_on_top(speaker_y, window_h) else BOTTOM
	if speaker_y == -1:
		return BOTTOM
	elif _slots.has(who):
		return _slots[who]
	elif _slots.size() == 1:
		slot = BOTTOM if _slots.values()[0] == TOP else TOP
	if speaker_y != -1 and not _slots.has(who):
		_slots[who] = slot
	return slot

func reset() -> void:
	_slots.clear()
