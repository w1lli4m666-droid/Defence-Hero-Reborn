class_name MetaProgression
extends Node

const GameLocalization = preload("res://scripts/i18n/game_localization.gd")

signal changed
signal message(text: String)
signal forge_resolved(card_id: String, success: bool, result_text: String)
signal purchase_completed(card: Dictionary, text: String)

const ContentDatabaseScript = preload("res://scripts/data/content_database.gd")
const FORGE_MECHANICS_PATH := "res://data/forge_mechanics.json"
const ADVANCED_SHOP_UNITS := ["daredevil", "gryphonrider", "watergenie", "steamer", "golddragon", "assassin", "treant", "iceelemental"]
var RARITY_NAMES := {"common": GameLocalization.text("普通"), "rare": GameLocalization.text("稀有"), "epic": GameLocalization.text("紫色"), "legendary": GameLocalization.text("橙色")}

var content: ContentDatabase
var battle: BattleController
var gold := 0
var gems := 0
var total_gold_earned := 0
var total_gems_earned := 0
var inventory: Dictionary = {}
var shop_ids: Array[String] = []
var black_market_ids: Array[String] = []
var shop_offer_stars: Dictionary = {}
var black_market_offer_stars: Dictionary = {}
var shop_refreshes_used := 0
var black_refreshes_used := 0
var reward_manager
var forge_mechanics: Array = []
var last_purchase_card: Dictionary = {}
var last_purchase_text := ""
var rng := RandomNumberGenerator.new()


func setup(battle_ref: BattleController) -> void:
	battle = battle_ref
	content = ContentDatabaseScript.new()
	content.load_all()
	_register_advanced_shop_units()
	gold = int(content.meta_settings.get("starting_gold", 1800))
	gems = int(content.meta_settings.get("starting_gems", 6))
	rng.randomize()
	_load_forge_mechanics()
	if not battle.gold_earned.is_connected(_on_battle_gold_earned):
		battle.gold_earned.connect(_on_battle_gold_earned)
	if not battle.gems_earned.is_connected(_on_battle_gems_earned):
		battle.gems_earned.connect(_on_battle_gems_earned)
	refresh_shop(true)
	refresh_black_market(true)


func set_reward_manager(manager) -> void:
	reward_manager = manager


func reset_run() -> void:
	gold = int(content.meta_settings.get("starting_gold", 1800))
	gems = int(content.meta_settings.get("starting_gems", 6))
	total_gold_earned = 0
	total_gems_earned = 0
	inventory.clear()
	shop_ids.clear()
	black_market_ids.clear()
	shop_offer_stars.clear()
	black_market_offer_stars.clear()
	shop_refreshes_used = 0
	black_refreshes_used = 0
	last_purchase_card.clear()
	last_purchase_text = ""
	refresh_shop(true)
	refresh_black_market(true)
	changed.emit()


func _register_advanced_shop_units() -> void:
	for unit_id_value in ADVANCED_SHOP_UNITS:
		var unit_id := str(unit_id_value)
		var card_id := "unit_" + unit_id
		if content.meta_cards.has(card_id) or not content.units.has(unit_id):
			continue
		var unit: Dictionary = content.get_unit(unit_id)
		var supply_cost := int(unit.get("supply_cost", 50))
		var card_art := str(unit.get("card_art", "res://assets_local/original/assets/card/cardimg_%s.png" % unit_id))
		content.meta_cards[card_id] = {
			"id": card_id,
			"type": "unit",
			"content_id": unit_id,
			"name": GameLocalization.text("%s卡") % str(unit.get("name", unit_id)),
			"description": GameLocalization.text("高级兵种：购买后加入本局召唤栏。"),
			"price": 150 + supply_cost * 11,
			"sell_price": roundi((150 + supply_cost * 11) * 0.5),
			"max_level": 10,
			"shop_order": 18 + supply_cost,
			"art": card_art
		}


func _card_rarity(card: Dictionary) -> String:
	if card.has("rarity"):
		return str(card["rarity"])
	if str(card.get("type", "")) == "unit":
		var unit: Dictionary = content.get_unit(str(card.get("content_id", "")))
		if unit.has("rarity"):
			return str(unit["rarity"])
		var supply_cost := int(unit.get("supply_cost", 0))
		if supply_cost >= 72:
			return "legendary"
		if supply_cost >= 50:
			return "epic"
		if supply_cost >= 34:
			return "rare"
		return "common"
	var price := int(card.get("price", 0))
	if price >= 800:
		return "epic"
	if price >= 480:
		return "rare"
	return "common"


func _rarity_rank(rarity: String) -> int:
	return {"common": 0, "rare": 1, "epic": 2, "legendary": 3}.get(rarity, 0)


func _offer_draw_weight(card: Dictionary, black_market: bool) -> float:
	var rarity := _card_rarity(card)
	if black_market:
		return {"common": 1.2, "rare": 3.2, "epic": 3.8, "legendary": 2.2}.get(rarity, 1.0)
	return {"common": 4.2, "rare": 5.0, "epic": 2.0, "legendary": 0.65}.get(rarity, 1.0)


func _roll_offer_star(black_market: bool) -> int:
	var roll := rng.randf()
	if black_market:
		if roll < 0.06:
			return 3
		if roll < 0.22:
			return 2
	else:
		if roll < 0.02:
			return 3
		if roll < 0.10:
			return 2
	return 1


func _offer_price(card: Dictionary, star: int, black_market: bool) -> int:
	var star_multiplier: float = float({1: 1.0, 2: 2.2, 3: 5.0}.get(clampi(star, 1, 3), 1.0))
	var market_multiplier := 1.25 if black_market else 1.0
	return _discount_gold_cost(ceili(float(card.get("price", 0)) * star_multiplier * market_multiplier))


func get_market_gold_discount() -> float:
	return clampf(_get_star_effect_total("item_market_discount"), 0.0, 0.50)


func _discount_gold_cost(base_cost: int) -> int:
	if base_cost <= 0:
		return 0
	return maxi(1, ceili(float(base_cost) * (1.0 - get_market_gold_discount())))


func _decorate_offer(card: Dictionary, star: int, black_market: bool) -> Dictionary:
	var offer := card.duplicate(true)
	var rarity := _card_rarity(offer)
	offer["rarity"] = rarity
	offer["rarity_name"] = str(RARITY_NAMES.get(rarity, GameLocalization.text("普通")))
	offer["offer_star"] = star
	offer["offer_price"] = _offer_price(offer, star, black_market)
	if black_market:
		offer["black_market_price"] = int(offer["offer_price"])
	return offer


func _card_matches_selected_hero(card: Dictionary) -> bool:
	if str(card.get("type", "")) != "skill":
		return true
	var skill_id := str(card.get("content_id", ""))
	var skill: Dictionary = content.get_skill(skill_id)
	var owner := str(card.get("hero_id", skill.get("owner", "")))
	return owner.is_empty() or owner == battle.get_local_hero_id()


func _on_battle_gold_earned(amount: int) -> void:
	gold += amount
	total_gold_earned += maxi(0, amount)
	changed.emit()


func _on_battle_gems_earned(amount: int) -> void:
	gems += amount
	total_gems_earned += maxi(0, amount)
	changed.emit()


func get_shop_cards() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id in shop_ids:
		if content.meta_cards.has(id):
			result.append(_decorate_offer(content.meta_cards[id], int(shop_offer_stars.get(id, 1)), false))
	result.sort_custom(func(a: Dictionary, b: Dictionary): return int(a.get("shop_order", 999)) < int(b.get("shop_order", 999)))
	return result


func get_black_market_cards() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id in black_market_ids:
		var card: Dictionary = content.meta_cards[id].duplicate(true)
		result.append(_decorate_offer(card, int(black_market_offer_stars.get(id, 1)), true))
	return result


func get_unit_star_for_content(unit_id: String) -> int:
	var highest := 0
	for card_id in inventory:
		var card: Dictionary = content.meta_cards.get(card_id, {})
		if str(card.get("type", "")) != "unit" or str(card.get("content_id", "")) != unit_id:
			continue
		for copy in inventory[card_id].get("copies", []):
			highest = maxi(highest, int(copy.get("star", 1)))
	return highest


func get_unit_bonus_mechanic_for_content(unit_id: String) -> String:
	for card_id in inventory:
		var card: Dictionary = content.meta_cards.get(card_id, {})
		if str(card.get("type", "")) == "unit" and str(card.get("content_id", "")) == unit_id:
			return str(inventory[card_id].get("bonus_mechanic_name", ""))
	return ""


func buy_card(card_id: String, from_black_market := false) -> bool:
	if not content.meta_cards.has(card_id):
		return false
	var card: Dictionary = content.meta_cards[card_id]
	var offer_star := int(black_market_offer_stars.get(card_id, 1)) if from_black_market else int(shop_offer_stars.get(card_id, 1))
	var mergeable := bool(card.get("mergeable", false))
	if str(card.get("type", "")) != "unit" and not mergeable:
		offer_star = 1
	var price := _offer_price(card, offer_star, from_black_market)
	if from_black_market:
		if card_id not in black_market_ids:
			return false
	elif card_id not in shop_ids:
		return false
	if gold < price:
		message.emit(GameLocalization.text("金币不足"))
		return false
	gold -= price
	var previous_star_bonus := _get_star_effect_total(card_id) if mergeable else 0.0
	var acquisition := _add_inventory(card_id, 1, offer_star)
	if mergeable:
		_apply_star_effect_delta(card, _get_star_effect_total(card_id) - previous_star_bonus)
	var effect: Dictionary = card.get("effect", {})
	if not effect.is_empty():
		battle.apply_card({"name": card.get("name", card_id), "effects": [effect]})
	if str(card.get("type", "")) == "unit":
		battle.add_run_unit_card(str(card.get("content_id", "")))
	last_purchase_card = _decorate_offer(card, offer_star, from_black_market)
	last_purchase_card["acquired_star"] = offer_star if str(card.get("type", "")) == "unit" or mergeable else 0
	last_purchase_card["merged"] = bool(acquisition.get("merged", false))
	last_purchase_text = GameLocalization.text("已获得：%s") % str(card.get("name", card_id))
	if int(acquisition.get("star", 0)) > 0:
		last_purchase_text += "　%s" % "★".repeat(int(acquisition["star"]))
	if bool(acquisition.get("merged", false)):
		last_purchase_text += GameLocalization.text("（自动合成%s）") % (GameLocalization.text("，强化归零") if str(card.get("type", "")) == "unit" else "")
	message.emit(last_purchase_text)
	purchase_completed.emit(last_purchase_card.duplicate(true), last_purchase_text)
	if from_black_market:
		black_market_ids.erase(card_id)
		black_market_offer_stars.erase(card_id)
		_auto_refresh_if_sold_out(true)
	else:
		shop_ids.erase(card_id)
		shop_offer_stars.erase(card_id)
		_auto_refresh_if_sold_out(false)
	changed.emit()
	return true


func _auto_refresh_if_sold_out(black_market: bool) -> void:
	var shelf: Array[String] = black_market_ids if black_market else shop_ids
	if not shelf.is_empty():
		return
	if black_market:
		black_refreshes_used += 1
		refresh_black_market(true)
	else:
		shop_refreshes_used += 1
		refresh_shop(true)
	message.emit(GameLocalization.text("%s售罄：已自动刷新，后续刷新费用继续递增") % (GameLocalization.text("黑市") if black_market else GameLocalization.text("商店")))


func get_shop_refresh_cost() -> int:
	return _discount_gold_cost(100 * (shop_refreshes_used + 1))


func get_black_refresh_cost() -> int:
	return _discount_gold_cost(150 * (black_refreshes_used + 1))


func get_refreshes_left(black_market := false) -> int:
	return -1


func refresh_shop(free := false) -> bool:
	if not free:
		var refresh_cost := get_shop_refresh_cost()
		if gold < refresh_cost:
			message.emit(GameLocalization.text("刷新商店需要 %d 金币") % refresh_cost)
			return false
		gold -= refresh_cost
		shop_refreshes_used += 1
	var pool: Array[Dictionary] = []
	for card_id in content.meta_cards:
		var candidate: Dictionary = content.meta_cards[card_id]
		if bool(candidate.get("shop_available", true)) and not bool(candidate.get("black_market_only", false)) and _card_matches_selected_hero(candidate):
			var weighted_candidate := candidate.duplicate(true)
			weighted_candidate["offer_draw_weight"] = _offer_draw_weight(candidate, false)
			pool.append(weighted_candidate)
	shop_ids = _draw_with_rare_unit_guarantee(pool, 8)
	shop_offer_stars.clear()
	for card_id in shop_ids:
		var card: Dictionary = content.meta_cards.get(card_id, {})
		shop_offer_stars[card_id] = _roll_offer_star(false) if str(card.get("type", "")) == "unit" or bool(card.get("mergeable", false)) else 1
	if not free:
		message.emit(GameLocalization.text("商店货架已刷新（累计 %d 次）") % shop_refreshes_used)
	changed.emit()
	return true


func sell_card(card_id: String) -> bool:
	if not inventory.has(card_id):
		return false
	var card: Dictionary = content.meta_cards.get(card_id, {})
	var mergeable := bool(card.get("mergeable", false))
	var previous_star_bonus := _get_star_effect_total(card_id) if mergeable else 0.0
	var entry: Dictionary = inventory[card_id]
	if str(card.get("type", "")) == "unit" or mergeable:
		var copies: Array = entry.get("copies", [])
		if copies.is_empty():
			return false
		copies.pop_back()
		entry["copies"] = copies
		entry["count"] = copies.size()
	else:
		entry["count"] = int(entry.get("count", 1)) - 1
	gold += int(card.get("sell_price", 0))
	if int(entry["count"]) <= 0:
		inventory.erase(card_id)
		if str(card.get("type", "")) == "unit":
			battle.set_run_unit_forge_level(str(card.get("content_id", "")), 0)
	else:
		inventory[card_id] = entry
		if str(card.get("type", "")) == "unit":
			_sync_unit_forge_bonus(card_id)
	if mergeable:
		_apply_star_effect_delta(card, _get_star_effect_total(card_id) - previous_star_bonus)
	message.emit(GameLocalization.text("已出售：") + str(card.get("name", card_id)))
	changed.emit()
	return true


func forge_card(card_id: String, copy_index := -1) -> bool:
	if not inventory.has(card_id):
		return false
	var card: Dictionary = content.meta_cards.get(card_id, {})
	if str(card.get("type", "")) == "unit":
		return _forge_unit_copy(card_id, copy_index)
	var entry: Dictionary = inventory[card_id]
	var level := int(entry.get("level", 1))
	var max_level := int(card.get("max_level", 1))
	if level >= max_level:
		message.emit(GameLocalization.text("该卡已经达到最高等级"))
		return false
	var cost := get_forge_cost(card_id, copy_index)
	var gold_cost := int(cost["gold"])
	var gem_cost := int(cost["gems"])
	if gold < gold_cost or gems < gem_cost:
		message.emit(GameLocalization.text("强化材料不足：需要 %d 金币、%d 宝石") % [gold_cost, gem_cost])
		return false
	gold -= gold_cost
	gems -= gem_cost
	var success_chance := clampf(1.05 - level * 0.12 + float(battle.run_state.get("forge_success_bonus", 0.0)), 0.35, 1.0)
	var forged_successfully := rng.randf() <= success_chance
	var result_text := ""
	if forged_successfully:
		var new_level := level + 1
		entry["level"] = new_level
		inventory[card_id] = entry
		result_text = GameLocalization.text("强化成功：%s +%d") % [str(card.get("name", card_id)), new_level]
		message.emit(result_text)
		if new_level >= max_level and str(card.get("type", "")) == "unit":
			_grant_random_unit_mechanic(card_id)
	else:
		result_text = GameLocalization.text("强化失败，卡牌等级不会下降")
		message.emit(result_text)
	forge_resolved.emit(card_id, forged_successfully, result_text)
	changed.emit()
	return true


func _forge_unit_copy(card_id: String, copy_index: int) -> bool:
	var entry: Dictionary = inventory[card_id]
	var copies: Array = entry.get("copies", [])
	if copy_index < 0:
		copy_index = _best_unit_copy_index(copies)
	if copy_index < 0 or copy_index >= copies.size():
		return false
	var copy: Dictionary = copies[copy_index]
	var star := clampi(int(copy.get("star", 1)), 1, 3)
	var forge_level := int(copy.get("forge", 0))
	if forge_level >= star:
		if star == 3 and forge_level >= 3 and not str(entry.get("bonus_mechanic", "")).is_empty():
			return reroll_unit_mechanic(card_id)
		message.emit(GameLocalization.text("该 %d 星单位已经达到本星级强化上限") % star)
		return false
	var cost := get_forge_cost(card_id, copy_index)
	if gold < int(cost["gold"]) or gems < int(cost["gems"]):
		message.emit(GameLocalization.text("强化材料不足：需要 %d 金币、%d 宝石") % [cost["gold"], cost["gems"]])
		return false
	gold -= int(cost["gold"])
	gems -= int(cost["gems"])
	var forged_successfully := rng.randf() <= float(cost["chance"])
	var result_text := ""
	if forged_successfully:
		copy["forge"] = forge_level + 1
		copies[copy_index] = copy
		entry["copies"] = copies
		inventory[card_id] = entry
		_sync_unit_forge_bonus(card_id)
		result_text = GameLocalization.text("强化成功：%s %s +%d/%d") % [content.meta_cards[card_id].get("name", card_id), "★".repeat(star), forge_level + 1, star]
		message.emit(result_text)
		if star == 3 and int(copy["forge"]) >= 3:
			_grant_random_unit_mechanic(card_id)
	else:
		result_text = GameLocalization.text("强化失败，强化次数不会下降")
		message.emit(result_text)
	forge_resolved.emit(card_id, forged_successfully, result_text)
	changed.emit()
	return true


func _best_unit_copy_index(copies: Array) -> int:
	var best_index := -1
	var best_score := -1
	for index in copies.size():
		var copy: Dictionary = copies[index]
		var score := int(copy.get("star", 1)) * 10 - int(copy.get("forge", 0))
		if int(copy.get("forge", 0)) < int(copy.get("star", 1)) and score > best_score:
			best_score = score
			best_index = index
	return best_index


func refresh_black_market(free := false) -> bool:
	if not free:
		var refresh_cost := get_black_refresh_cost()
		if gold < refresh_cost:
			message.emit(GameLocalization.text("刷新黑市需要 %d 金币") % refresh_cost)
			return false
		gold -= refresh_cost
		black_refreshes_used += 1
	var pool: Array[Dictionary] = []
	for card_id in content.meta_cards:
		var candidate: Dictionary = content.meta_cards[card_id]
		if bool(candidate.get("black_market_available", true)) and _card_matches_selected_hero(candidate):
			var weighted_candidate := candidate.duplicate(true)
			weighted_candidate["offer_draw_weight"] = _offer_draw_weight(candidate, true)
			pool.append(weighted_candidate)
	black_market_ids = _draw_with_rare_unit_guarantee(pool, 3)
	black_market_offer_stars.clear()
	for card_id in black_market_ids:
		var card: Dictionary = content.meta_cards.get(card_id, {})
		black_market_offer_stars[card_id] = _roll_offer_star(true) if str(card.get("type", "")) == "unit" or bool(card.get("mergeable", false)) else 1
	if not free:
		message.emit(GameLocalization.text("黑市货物已经刷新（累计 %d 次）") % black_refreshes_used)
	changed.emit()
	return true


func _weighted_draw(pool: Array[Dictionary], count: int, weight_key: String) -> Array[String]:
	var remaining := pool.duplicate(true)
	var result: Array[String] = []
	while not remaining.is_empty() and result.size() < count:
		var total_weight := 0.0
		for candidate in remaining:
			total_weight += float(candidate.get(weight_key, 1.0))
		var cursor := rng.randf() * total_weight
		var selected_index := remaining.size() - 1
		for index in remaining.size():
			cursor -= float(remaining[index].get(weight_key, 1.0))
			if cursor <= 0.0:
				selected_index = index
				break
		result.append(str(remaining.pop_at(selected_index).get("id", "")))
	return result


func _draw_with_rare_unit_guarantee(pool: Array[Dictionary], count: int) -> Array[String]:
	var rare_units: Array[Dictionary] = []
	for candidate in pool:
		if str(candidate.get("type", "")) == "unit" and _rarity_rank(_card_rarity(candidate)) >= 1:
			rare_units.append(candidate)
	var result: Array[String] = _weighted_draw(rare_units, 1, "offer_draw_weight")
	var guaranteed_id := result[0] if not result.is_empty() else ""
	var remaining: Array[Dictionary] = []
	for candidate in pool:
		if str(candidate.get("id", "")) != guaranteed_id:
			remaining.append(candidate)
	result.append_array(_weighted_draw(remaining, count - result.size(), "offer_draw_weight"))
	return result


func get_run_forge_cards() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var seen: Dictionary = {}
	for card_id in inventory:
		if not content.meta_cards.has(card_id):
			continue
		var definition: Dictionary = content.meta_cards[card_id]
		if not bool(definition.get("forge_available", true)):
			seen[card_id] = true
			continue
		if str(definition.get("type", "")) == "unit":
			var copies: Array = inventory[card_id].get("copies", [])
			for copy_index in copies.size():
				var copy: Dictionary = copies[copy_index]
				var purchased_unit: Dictionary = definition.duplicate(true)
				purchased_unit["current_level"] = int(copy.get("forge", 0))
				purchased_unit["max_level"] = int(copy.get("star", 1))
				purchased_unit["star"] = int(copy.get("star", 1))
				purchased_unit["inventory_copy_index"] = copy_index
				purchased_unit["forge_source"] = "inventory"
				purchased_unit["bonus_mechanic"] = str(inventory[card_id].get("bonus_mechanic_name", ""))
				purchased_unit["mechanic_rerolls"] = int(inventory[card_id].get("mechanic_rerolls", 0))
				purchased_unit["mechanic_reroll_available"] = int(copy.get("star", 1)) == 3 and int(copy.get("forge", 0)) >= 3 and not str(inventory[card_id].get("bonus_mechanic", "")).is_empty()
				result.append(purchased_unit)
		else:
			var purchased_card: Dictionary = definition.duplicate(true)
			purchased_card["current_level"] = int(inventory[card_id].get("level", 1))
			purchased_card["forge_source"] = "inventory"
			purchased_card["bonus_mechanic"] = str(inventory[card_id].get("bonus_mechanic_name", ""))
			result.append(purchased_card)
		seen[card_id] = true
	if reward_manager != null:
		for card_value in reward_manager.cards:
			var card: Dictionary = card_value
			var card_id := str(card.get("id", ""))
			if seen.has(card_id) or int(reward_manager.owned.get(card_id, 0)) <= 0:
				continue
			seen[card_id] = true
			var copy := card.duplicate(true)
			copy["current_level"] = int(reward_manager.owned.get(card_id, 0))
			copy["forge_source"] = "reward"
			result.append(copy)
	return result


func get_run_forge_cost(card_id: String, copy_index := -1) -> Dictionary:
	if inventory.has(card_id):
		return get_forge_cost(card_id, copy_index)
	if reward_manager == null:
		return {"gold": 0, "gems": 0, "chance": 0.0}
	var level := int(reward_manager.owned.get(card_id, 0))
	return {"gold": _discount_gold_cost(180 + level * 140), "gems": 1 if level >= 3 else 0, "chance": clampf(1.02 - level * 0.12 + float(battle.run_state.get("forge_success_bonus", 0.0)), 0.4, 1.0)}


func forge_run_card(card_id: String, copy_index := -1) -> bool:
	if inventory.has(card_id):
		return forge_card(card_id, copy_index)
	if reward_manager == null:
		return false
	var card: Dictionary = {}
	for card_value in reward_manager.cards:
		if str(card_value.get("id", "")) == card_id:
			card = card_value
			break
	if card.is_empty():
		return false
	var level := int(reward_manager.owned.get(card_id, 0))
	if level <= 0 or level >= int(card.get("max_stacks", 1)):
		message.emit(GameLocalization.text("该卡已经达到本局最高阶段"))
		return false
	var cost := get_run_forge_cost(card_id)
	if gold < int(cost["gold"]) or gems < int(cost["gems"]):
		message.emit(GameLocalization.text("锻造材料不足"))
		return false
	gold -= int(cost["gold"])
	gems -= int(cost["gems"])
	var forged_successfully := rng.randf() <= float(cost["chance"])
	var result_text := ""
	if forged_successfully:
		reward_manager.owned[card_id] = level + 1
		battle.apply_card(card)
		result_text = GameLocalization.text("本局卡牌锻造成功：%s %d/%d") % [card.get("name", card_id), level + 1, int(card.get("max_stacks", 1))]
		message.emit(result_text)
	else:
		result_text = GameLocalization.text("锻造失败，卡牌阶段不会下降")
		message.emit(result_text)
	forge_resolved.emit(card_id, forged_successfully, result_text)
	changed.emit()
	return true


func _load_forge_mechanics() -> void:
	forge_mechanics.clear()
	if not FileAccess.file_exists(FORGE_MECHANICS_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(FORGE_MECHANICS_PATH))
	if parsed is Dictionary:
		forge_mechanics = GameLocalization.localize_array(parsed.get("mechanics", []), "forge_mechanics")


func _grant_random_unit_mechanic(card_id: String) -> bool:
	if not inventory.has(card_id) or not content.meta_cards.has(card_id):
		return false
	var entry: Dictionary = inventory[card_id]
	if not str(entry.get("bonus_mechanic", "")).is_empty():
		return false
	var eligible := _eligible_unit_mechanics(card_id)
	if eligible.is_empty():
		return false
	var selected: Dictionary = eligible[rng.randi_range(0, eligible.size() - 1)]
	_set_unit_bonus_mechanic(card_id, selected)
	message.emit(GameLocalization.text("满级觉醒：%s 获得【%s】") % [content.meta_cards[card_id].get("name", card_id), selected.get("name", GameLocalization.text("额外机制"))])
	return true


func _eligible_unit_mechanics(card_id: String, excluded_mechanic_id := "") -> Array[Dictionary]:
	var eligible: Array[Dictionary] = []
	if not inventory.has(card_id) or not content.meta_cards.has(card_id):
		return eligible
	var card: Dictionary = content.meta_cards[card_id]
	var unit_id := str(card.get("content_id", ""))
	if not battle.definitions.has(unit_id):
		return eligible
	var base_definition: Dictionary = battle.content.get_unit(unit_id)
	var native_traits: Array = base_definition.get("traits", [])
	for mechanic_value in forge_mechanics:
		var mechanic: Dictionary = mechanic_value
		if str(mechanic.get("id", "")) == excluded_mechanic_id:
			continue
		var duplicate_trait := false
		for trait_id in mechanic.get("traits", []):
			if native_traits.has(str(trait_id)):
				duplicate_trait = true
				break
		if not duplicate_trait:
			eligible.append(mechanic)
	return eligible


func _set_unit_bonus_mechanic(card_id: String, selected: Dictionary) -> void:
	var entry: Dictionary = inventory[card_id]
	var card: Dictionary = content.meta_cards[card_id]
	var unit_id := str(card.get("content_id", ""))
	var definition: Dictionary = battle.definitions[unit_id].duplicate(true)
	var base_definition: Dictionary = battle.content.get_unit(unit_id)
	var previous_id := str(entry.get("bonus_mechanic", ""))
	var previous: Dictionary = {}
	for mechanic_value in forge_mechanics:
		if str(mechanic_value.get("id", "")) == previous_id:
			previous = mechanic_value
			break
	var updated_traits: Array = definition.get("traits", []).duplicate()
	for trait_id in previous.get("traits", []):
		if not base_definition.get("traits", []).has(str(trait_id)):
			updated_traits.erase(str(trait_id))
	for trait_id in selected.get("traits", []):
		if not updated_traits.has(str(trait_id)):
			updated_traits.append(str(trait_id))
	definition["traits"] = updated_traits
	var values: Dictionary = definition.get("trait_values", {}).duplicate(true)
	var base_values: Dictionary = base_definition.get("trait_values", {})
	for value_key in previous.get("trait_values", {}):
		if base_values.has(value_key):
			values[value_key] = base_values[value_key]
		else:
			values.erase(value_key)
	values.merge(selected.get("trait_values", {}), true)
	definition["trait_values"] = values
	if previous.has("projectile"):
		definition["projectile"] = str(base_definition.get("projectile", ""))
	if selected.has("projectile"):
		definition["projectile"] = str(selected["projectile"])
	battle.definitions[unit_id] = definition
	entry["bonus_mechanic"] = str(selected.get("id", ""))
	entry["bonus_mechanic_name"] = str(selected.get("name", GameLocalization.text("额外机制")))
	inventory[card_id] = entry
	_replace_mechanic_on_active_units(unit_id, previous, selected, definition)


func _apply_mechanic_to_active_units(unit_id: String, mechanic: Dictionary) -> void:
	for unit in battle.allies:
		if not is_instance_valid(unit) or unit.dead or unit.content_id != unit_id:
			continue
		for trait_id in mechanic.get("traits", []):
			var normalized_id := str(trait_id)
			if not unit.traits.has(normalized_id):
				unit.traits.append(normalized_id)
		unit.trait_values.merge(mechanic.get("trait_values", {}), true)
		if mechanic.has("projectile"):
			unit.projectile_id = str(mechanic["projectile"])


func _replace_mechanic_on_active_units(unit_id: String, previous: Dictionary, selected: Dictionary, final_definition: Dictionary) -> void:
	for unit in battle.allies:
		if not is_instance_valid(unit) or unit.dead or unit.content_id != unit_id:
			continue
		for trait_id in previous.get("traits", []):
			unit.traits.erase(str(trait_id))
		for trait_id in selected.get("traits", []):
			var normalized_id := str(trait_id)
			if not unit.traits.has(normalized_id):
				unit.traits.append(normalized_id)
		for value_key in previous.get("trait_values", {}):
			if final_definition.get("trait_values", {}).has(value_key):
				unit.trait_values[value_key] = final_definition["trait_values"][value_key]
			else:
				unit.trait_values.erase(value_key)
		unit.trait_values.merge(selected.get("trait_values", {}), true)
		unit.projectile_id = str(final_definition.get("projectile", ""))


func get_unit_mechanic_reroll_cost(card_id: String) -> int:
	if not inventory.has(card_id):
		return 0
	var reroll_count := int(inventory[card_id].get("mechanic_rerolls", 0))
	return 2 if reroll_count == 0 else 3 if reroll_count == 1 else 5


func can_reroll_unit_mechanic(card_id: String) -> bool:
	if not inventory.has(card_id) or not content.meta_cards.has(card_id):
		return false
	if str(content.meta_cards[card_id].get("type", "")) != "unit":
		return false
	var entry: Dictionary = inventory[card_id]
	if str(entry.get("bonus_mechanic", "")).is_empty():
		return false
	for copy in entry.get("copies", []):
		if int(copy.get("star", 1)) == 3 and int(copy.get("forge", 0)) >= 3:
			return true
	return false


func reroll_unit_mechanic(card_id: String) -> bool:
	if not can_reroll_unit_mechanic(card_id):
		message.emit(GameLocalization.text("只有满级三星兵种才能重铸专属机制"))
		return false
	var gem_cost := get_unit_mechanic_reroll_cost(card_id)
	if gems < gem_cost:
		message.emit(GameLocalization.text("专属机制重铸需要 %d 宝石") % gem_cost)
		return false
	var previous_id := str(inventory[card_id].get("bonus_mechanic", ""))
	var eligible := _eligible_unit_mechanics(card_id, previous_id)
	if eligible.is_empty():
		message.emit(GameLocalization.text("没有可替换的专属机制"))
		return false
	var selected: Dictionary = eligible[rng.randi_range(0, eligible.size() - 1)]
	gems -= gem_cost
	_set_unit_bonus_mechanic(card_id, selected)
	var entry: Dictionary = inventory[card_id]
	entry["mechanic_rerolls"] = int(entry.get("mechanic_rerolls", 0)) + 1
	inventory[card_id] = entry
	var result_text := GameLocalization.text("专属机制重铸：%s 获得【%s】（消耗 %d 宝石）") % [content.meta_cards[card_id].get("name", card_id), selected.get("name", GameLocalization.text("额外机制")), gem_cost]
	message.emit(result_text)
	forge_resolved.emit(card_id, true, result_text)
	changed.emit()
	return true


func get_forge_cost(card_id: String, copy_index := -1) -> Dictionary:
	if not inventory.has(card_id):
		return {"gold": 0, "gems": 0, "chance": 0.0}
	var card: Dictionary = content.meta_cards.get(card_id, {})
	var entry: Dictionary = inventory[card_id]
	if str(card.get("type", "")) == "unit":
		var copies: Array = entry.get("copies", [])
		if copy_index < 0:
			copy_index = _best_unit_copy_index(copies)
			if copy_index < 0 and can_reroll_unit_mechanic(card_id):
				for index in copies.size():
					if int(copies[index].get("star", 1)) == 3 and int(copies[index].get("forge", 0)) >= 3:
						copy_index = index
						break
		if copy_index < 0 or copy_index >= copies.size():
			return {"gold": 0, "gems": 0, "chance": 0.0}
		var copy: Dictionary = copies[copy_index]
		var star := int(copy.get("star", 1))
		var forge_level := int(copy.get("forge", 0))
		if star == 3 and forge_level >= 3 and can_reroll_unit_mechanic(card_id):
			return {"gold": 0, "gems": get_unit_mechanic_reroll_cost(card_id), "chance": 1.0, "mechanic_reroll": true}
		return {
			"gold": _discount_gold_cost(roundi(float(card.get("price", 0)) * 0.18) + 100 * star * (forge_level + 1)),
			"gems": maxi(0, star - 1) + (1 if forge_level >= 1 else 0),
			"chance": clampf(0.94 - forge_level * 0.12 - (star - 1) * 0.04 + float(battle.run_state.get("forge_success_bonus", 0.0)), 0.48, 1.0)
		}
	var level := int(entry.get("level", 1))
	return {
		"gold": _discount_gold_cost(100 * level + roundi(float(card.get("price", 0)) * 0.2)),
		"gems": 1 if level >= 3 else 0,
		"chance": clampf(1.05 - level * 0.12 + float(battle.run_state.get("forge_success_bonus", 0.0)), 0.35, 1.0)
	}


func _add_inventory(card_id: String, count: int, minimum_level: int) -> Dictionary:
	var card: Dictionary = content.meta_cards.get(card_id, {})
	if str(card.get("type", "")) == "unit" or bool(card.get("mergeable", false)):
		var entry: Dictionary = inventory.get(card_id, {"count": 0, "copies": []})
		var copies: Array = entry.get("copies", [])
		var acquired_star := clampi(minimum_level, 1, 3)
		for _copy in count:
			copies.append({"star": acquired_star, "forge": 0})
		entry["copies"] = copies
		entry["count"] = copies.size()
		inventory[card_id] = entry
		var merge_result := _merge_unit_copies(card_id)
		merge_result["acquired_star"] = acquired_star
		return merge_result
	var entry: Dictionary = inventory.get(card_id, {"count": 0, "level": 1})
	entry["count"] = int(entry.get("count", 0)) + count
	entry["level"] = maxi(int(entry.get("level", 1)), minimum_level)
	inventory[card_id] = entry
	return {"star": 0, "merged": false}


func _merge_unit_copies(card_id: String) -> Dictionary:
	var entry: Dictionary = inventory[card_id]
	var copies: Array = entry.get("copies", [])
	var highest_star := 1
	var merged := false
	for star in [1, 2]:
		while true:
			var matching_indices: Array[int] = []
			for index in copies.size():
				if int(copies[index].get("star", 1)) == star:
					matching_indices.append(index)
			if matching_indices.size() < 2:
				break
			copies.remove_at(matching_indices[1])
			copies.remove_at(matching_indices[0])
			copies.append({"star": star + 1, "forge": 0})
			highest_star = star + 1
			merged = true
	entry["copies"] = copies
	entry["count"] = copies.size()
	inventory[card_id] = entry
	if str(content.meta_cards.get(card_id, {}).get("type", "")) == "unit":
		_sync_unit_forge_bonus(card_id)
	if not merged:
		for copy in copies:
			highest_star = maxi(highest_star, int(copy.get("star", 1)))
	return {"star": highest_star, "merged": merged}


func _get_star_effect_total(card_id: String) -> float:
	if not inventory.has(card_id) or not content.meta_cards.has(card_id):
		return 0.0
	var values: Array = content.meta_cards[card_id].get("star_effect", {}).get("values", [])
	var total := 0.0
	for copy in inventory[card_id].get("copies", []):
		var star := clampi(int(copy.get("star", 1)), 1, 3)
		if star < values.size():
			total += float(values[star])
	return total


func _apply_star_effect_delta(card: Dictionary, delta: float) -> void:
	if is_zero_approx(delta):
		return
	var star_effect: Dictionary = card.get("star_effect", {})
	battle.apply_card({
		"name": card.get("name", GameLocalization.text("合星强化")),
		"effects": [{"stat": str(star_effect.get("stat", "")), "op": "add", "value": delta}]
	})


func _sync_unit_forge_bonus(card_id: String) -> void:
	if not inventory.has(card_id) or not content.meta_cards.has(card_id):
		return
	var highest_forge := 0
	for copy in inventory[card_id].get("copies", []):
		highest_forge = maxi(highest_forge, int(copy.get("forge", 0)))
	battle.set_run_unit_forge_level(str(content.meta_cards[card_id].get("content_id", "")), highest_forge)
