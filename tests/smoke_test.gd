extends SceneTree

const BattleControllerScript = preload("res://scripts/combat/battle_controller.gd")
const RewardManagerScript = preload("res://scripts/roguelike/reward_manager.gd")
const RewardOverlayScript = preload("res://scripts/ui/reward_overlay.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var battle: BattleController = BattleControllerScript.new()
	root.add_child(battle)
	await process_frame

	var rewards: RewardManager = RewardManagerScript.new()
	root.add_child(rewards)
	rewards.setup(battle)

	_assert(rewards.cards.size() == 58, "应加载 38 张通用卡和 20 张英雄技能卡")
	var gem_card := rewards.cards.filter(func(card): return str(card.get("id", "")) == "gem_hunter")
	_assert(gem_card.size() == 1 and str(gem_card[0].get("rarity", "")) == "legendary" and int(gem_card[0].get("max_stacks", 0)) == 3, "宝石猎手应为三阶段传说奖励")
	for card in rewards._eligible_cards(0, []):
		_assert(str(card.get("hero_id", "")) != "holy_archer", "黑暗圣骑士的奖励池不能出现精灵弓手技能")
	battle.select_hero("holy_archer")
	var holy_cards := rewards._eligible_cards(0, [])
	var hero_multishot := holy_cards.filter(func(card): return str(card.get("id", "")) == "multi_arrow_card")
	_assert(hero_multishot.size() == 1 and str(hero_multishot[0].get("name", "")) == "多重射击" and str(hero_multishot[0].get("rarity", "")) == "common", "精灵英雄专属白卡必须命名为多重射击")
	for card in rewards._eligible_cards(0, []):
		_assert(str(card.get("hero_id", "")) != "dark_paladin", "精灵弓手的奖励池不能出现黑暗圣骑士技能")
	battle.select_hero("dark_paladin")
	rewards.add_score(100)
	await process_frame
	_assert(rewards.active_offer, "达到 100 战功后应打开奖励")
	_assert(rewards.current_cards.size() == 3, "奖励必须包含三个槽位")

	var old_card_id := str(rewards.current_cards[0].get("id", ""))
	rewards.reroll_slot(0)
	_assert(bool(rewards.rerolled[0]), "第一个槽位应记录已重随")
	_assert(not bool(rewards.rerolled[1]) and not bool(rewards.rerolled[2]), "重随一个槽位不应消耗其他槽位次数")
	_assert(str(rewards.current_cards[0].get("id", "")) != old_card_id, "重随后不能返回刚被替换的卡")
	var rerolled_ids: Array = rewards.current_cards.map(func(card): return str(card.get("id", "")))
	_assert(rerolled_ids.all(func(card_id): return rerolled_ids.count(card_id) == 1), "重随后的卡牌也不得与另外两个槽位重复")

	var selected_id := str(rewards.current_cards[0].get("id", ""))
	rewards.choose_card(0)
	_assert(rewards.reward_index == 1, "选择奖励后节点序号应增加")
	_assert(rewards.get_owned_level(selected_id) == 1, "所选卡牌应记录为一级")
	_assert(rewards.next_threshold == 235, "第二个累计战功节点应为 235")
	_assert(not rewards.active_offer, "战功未达到下一节点时奖励应关闭")

	var overlay: RewardOverlay = RewardOverlayScript.new()
	root.add_child(overlay)
	overlay.setup(rewards)
	rewards.score = 235
	rewards.active_offer = true
	rewards._build_offer()
	var offered_ids: Array = rewards.current_cards.map(func(card): return str(card.get("id", "")))
	_assert(offered_ids.size() == 3 and offered_ids.duplicate().all(func(card_id): return offered_ids.count(card_id) == 1), "同一次肉鸽三选一不得出现重复卡牌")
	_assert(paused, "奖励界面打开后应暂停战斗")
	_assert(overlay.backdrop.visible, "奖励遮罩应可见")
	_assert(overlay.cards_row.get_child_count() == 3, "三选一界面应显示三个可点击卡片槽位")
	for slot in 3:
		var slot_control: Control = overlay.cards_row.get_child(slot)
		var refresh_button := slot_control.find_child("RefreshButton%d" % slot, true, false) as Button
		var select_button := slot_control.find_child("SelectableCardButton%d" % slot, true, false) as Button
		_assert(refresh_button != null and refresh_button.text.is_empty() and refresh_button.icon != null and refresh_button.custom_minimum_size.x >= 58.0, "每张卡正下方都应只显示放大的 SVG 刷新图标")
		_assert(select_button != null and select_button.action_mode == BaseButton.ACTION_MODE_BUTTON_PRESS, "奖励卡必须使用支持 Android 触摸的原生按下按钮")
		_assert(slot_control.find_children("*", "Button", true, false).all(func(button): return button.text not in ["重选", "重随", "选择这张卡"]), "奖励界面必须移除重选和选择这张卡按钮")
	var first_select_button := overlay.cards_row.get_child(0).find_child("SelectableCardButton0", true, false) as Button
	first_select_button.pressed.emit()
	_assert(not paused, "选择奖励后应恢复战斗")
	_assert(not overlay.backdrop.visible, "选择奖励后应隐藏奖励遮罩")

	print("SMOKE_TEST_OK cards=58 threshold=235 reroll=independent pause_resume=ok selected=", selected_id)
	quit(0)


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	push_error("SMOKE_TEST_FAILED: " + message)
	quit(1)
