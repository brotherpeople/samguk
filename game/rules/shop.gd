class_name Shop
extends RefCounted

# "ok", "no_gold", "full" or "not_sold". Only consumables are sold. All of count or none.
static func buy(state: GameState, items: Dictionary, item_id: String, officer: String, count := 1) -> String:
	if not items.consumables.has(item_id):
		return "not_sold"
	var carried: Array[String] = state.bag[officer]
	if carried.size() + count > GameState.BAG_SIZE:
		return "full"
	var cost := int(items.consumables[item_id].price) * count
	if state.gold < cost:
		return "no_gold"
	state.gold -= cost
	for i in count:
		carried.append(item_id)
	return "ok"

# The most that can be bought for the officer; for "", for whoever has the most room.
static func max_count(state: GameState, items: Dictionary, item_id: String, officer: String) -> int:
	if not items.consumables.has(item_id):
		return 0
	var room := 0
	for who: String in (state.officers if officer == "" else [officer]):
		room = maxi(room, GameState.BAG_SIZE - state.bag[who].size())
	return mini(state.gold / int(items.consumables[item_id].price), room)
