class_name Shop
extends RefCounted

# "ok", "no_gold", "full" or "not_sold". Only consumables are sold.
static func buy(state: GameState, items: Dictionary, item_id: String, officer: String) -> String:
	if not items.consumables.has(item_id):
		return "not_sold"
	var carried: Array[String] = state.bag[officer]
	if carried.size() >= GameState.BAG_SIZE:
		return "full"
	var price := int(items.consumables[item_id].price)
	if state.gold < price:
		return "no_gold"
	state.gold -= price
	carried.append(item_id)
	return "ok"
