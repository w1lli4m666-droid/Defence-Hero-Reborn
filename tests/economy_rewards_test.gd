extends SceneTree

const BattleControllerScript = preload("res://scripts/combat/battle_controller.gd")
const MetaProgressionScript = preload("res://scripts/meta/meta_progression.gd")
const RewardManagerScript = preload("res://scripts/roguelike/reward_manager.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var battle: BattleController = BattleControllerScript.new()
	root.add_child(battle)
	await process_frame
	battle.enemy_spawn_timer = 9999.0
	var rewards: RewardManager = RewardManagerScript.new()
	root.add_child(rewards)
	rewards.setup(battle)
	var progression: MetaProgression = MetaProgressionScript.new()
	root.add_child(progression)
	progression.setup(battle)
	progression.set_reward_manager(rewards)
	progression.gold = 999999

	var reinforced := _find_reward_card(rewards, "reinforced_armor")
	var shield_card := _find_reward_card(rewards, "spawn_barrier")
	_assert(not reinforced.is_empty() and not shield_card.is_empty(), "reinforced armor and spawn barrier cards must exist")
	var existing_unit: Combatant = battle._spawn("militia", 0, Vector2(500, 390))
	var base_hp := existing_unit.max_hp
	var base_armor := existing_unit.armor
	var base_resistance := existing_unit.magic_resistance
	for _stage in 3:
		battle.apply_card(reinforced)
	_assert(absf(existing_unit.max_hp - base_hp * 1.66) < 0.2, "max reinforced armor must cumulatively add 66% unit health")
	_assert(absf(existing_unit.armor - base_armor - 35.0) < 0.01 and absf(existing_unit.magic_resistance - base_resistance - 35.0) < 0.01, "reinforced armor stages must cumulatively add 5/10/20 armor and resistance")
	var reinforced_new_unit: Combatant = battle._spawn("militia", 0, Vector2(540, 390))
	_assert(absf(reinforced_new_unit.max_hp - base_hp * 1.66) < 0.2 and reinforced_new_unit.armor >= base_armor + 35.0, "reinforced armor must also affect units summoned later")

	for expected_shield in [100.0, 300.0, 600.0]:
		battle.apply_card(shield_card)
		var shielded: Combatant = battle._spawn("archer", 0, Vector2(600 + expected_shield, 390))
		_assert(absf(shielded.shield - expected_shield) < 0.01 and absf(shielded.max_shield - expected_shield) < 0.01, "spawn barrier must use staged final shield values 100/300/600")

	var power_before := float(battle.run_state["unit_damage_mult"])
	for _purchase in 2:
		_offer(progression, "item_power_buff")
		_assert(progression.buy_card("item_power_buff"), "power potions must support repeated purchases")
	_assert(int(progression.inventory["item_power_buff"]["count"]) == 2 and absf(float(battle.run_state["unit_damage_mult"]) - power_before - 0.20) < 0.001, "every purchased power potion must stack its full effect")

	_assert(progression.content.meta_cards.has("item_market_discount"), "shop and black market must contain the discount card")
	_offer(progression, "item_market_discount")
	_assert(progression.buy_card("item_market_discount"), "the first discount card must be purchasable")
	_assert(absf(progression.get_market_gold_discount() - 0.15) < 0.001 and progression.get_shop_refresh_cost() == 85 and progression.get_black_refresh_cost() == 128, "one-star discount must reduce all market gold costs by 15%")
	for _purchase in 3:
		_offer(progression, "item_market_discount")
		_assert(progression.buy_card("item_market_discount"), "discount cards must merge through three stars")
	_assert(int(progression.inventory["item_market_discount"]["copies"][0]["star"]) == 3 and absf(progression.get_market_gold_discount() - 0.50) < 0.001, "four one-star discount cards must merge into a 50% three-star discount")
	_assert(progression._offer_price(progression.content.meta_cards["item_power_buff"], 1, false) == 260, "three-star discount must halve shop prices")
	_assert(progression._offer_price(progression.content.meta_cards["item_power_buff"], 1, true) == 325, "three-star discount must halve black-market prices")
	rewards.owned["reinforced_armor"] = 1
	_assert(int(progression.get_run_forge_cost("reinforced_armor")["gold"]) == 160, "three-star discount must halve roguelike forge gold costs")
	progression._add_inventory("item_power_buff", 1, 1)
	_assert(int(progression.get_forge_cost("item_power_buff")["gold"]) == 102, "three-star discount must halve inventory-card forge gold costs")

	var corpse_wagon: Combatant = battle._spawn("corpsewagon", 0, Vector2(800, 390))
	var corpse_primary := _tough_enemy(battle, Vector2(900, 390))
	var corpse_edge := _tough_enemy(battle, Vector2(1035, 390))
	var corpse_edge_hp := corpse_edge.hp
	battle.run_state["area_radius_mult"] = 1.18
	battle.on_combatant_attack(corpse_wagon, corpse_primary, 100.0)
	_assert(corpse_edge.hp < corpse_edge_hp, "blast expansion must enlarge Corpse Wagon splash radius")
	var rune_center := _tough_enemy(battle, Vector2(1300, 390))
	var rune_edge := _tough_enemy(battle, Vector2(1405, 390))
	var rune_edge_hp := rune_edge.hp
	var messages: Array[String] = []
	battle.battle_message.connect(func(text: String): messages.append(text))
	battle.trigger_rune_explosion(rune_center, 100.0, corpse_wagon)
	_assert(rune_edge.hp < rune_edge_hp, "blast expansion must enlarge rune-mark explosion radius")
	_assert(not messages.has("符文印记爆裂！"), "rune explosions must not show the removed text prompt")
	_assert(FileAccess.file_exists("res://assets_local/original/assets/eff/explosion.png") and FileAccess.file_exists("res://assets_local/original/assets/eff/explosion.sprite.json"), "rune explosions must use the original APK explosion animation")

	print("ECONOMY_REWARDS_TEST_OK discount=15/30/50 potions=stack armor=staged shield=100/300/600 blast=rune+corpsewagon")
	quit(0)


func _offer(progression: MetaProgression, card_id: String) -> void:
	if card_id not in progression.shop_ids:
		progression.shop_ids.append(card_id)
	progression.shop_offer_stars[card_id] = 1


func _find_reward_card(manager: RewardManager, card_id: String) -> Dictionary:
	for card_value in manager.cards:
		if str(card_value.get("id", "")) == card_id:
			return card_value
	return {}


func _tough_enemy(battle: BattleController, position: Vector2) -> Combatant:
	var definition: Dictionary = battle.definitions["enemy"].duplicate(true)
	definition["hp"] = 99999.0
	return battle._spawn_definition(definition, 1, position)


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	push_error("ECONOMY_REWARDS_TEST_FAILED: " + message)
	quit(1)
