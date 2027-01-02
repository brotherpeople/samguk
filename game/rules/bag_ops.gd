class_name BagOps
extends RefCounted

# Moving consumables between the officers' bags and throwing them away.

# "" if the thing at `index` of `from` moved to `to`; "full" if `to` can carry no more and "same" if
# they are one officer, and nothing moves.
static func give(state: GameState, from: String, index: int, to: String) -> String:
	if from == to:
		return "same"
	if state.bag[to].size() >= GameState.BAG_SIZE:
		return "full"
	state.bag[to].append(state.bag[from].pop_at(index))
	return ""

static func drop(state: GameState, officer: String, index: int) -> void:
	state.bag[officer].remove_at(index)
