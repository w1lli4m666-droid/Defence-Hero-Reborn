extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var main_scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main_scene)
	await process_frame
	main_scene._start_single_player()
	await process_frame
	var hero_selection_layer: CanvasLayer
	for child in main_scene.get_children():
		if child is CanvasLayer and child.layer == 100:
			hero_selection_layer = child
			break
	_assert(hero_selection_layer != null, "Single player must open the hero-selection screen from the home menu")
	main_scene._choose_hero("dark_paladin", hero_selection_layer)
	await process_frame
	for unit_id in ["poisonshade", "banshee", "necromancer", "protector", "priest", "wizard", "rifleman", "mortar", "daredevil", "gryphonrider"]:
		main_scene.battle.add_run_unit_card(unit_id)
	main_scene.battle.unlock_skill("unholy_hammer")
	main_scene.battle._emit_stats()
	await process_frame
	var hammer_skill_button := main_scene.skill_buttons.get("unholy_hammer") as Button
	_assert(hammer_skill_button != null and hammer_skill_button.icon != null, "已解锁主动技能按钮必须显示原版技能卡图")

	var unit_scroll: ScrollContainer = main_scene.unit_scroll
	_assert(unit_scroll != null, "Bottom unit roster should use a horizontal ScrollContainer")
	_assert(unit_scroll.size.x >= 1230.0, "Bottom unit roster should span nearly the full 1280-pixel game window")
	_assert(unit_scroll.get_h_scroll_bar().modulate.a <= 0.01, "Bottom roster scrollbar should be hidden")
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = Vector2(300, 30)
	main_scene._on_unit_scroll_gui_input(press)
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(200, 30)
	main_scene._on_unit_scroll_gui_input(motion)
	_assert(unit_scroll.scroll_horizontal >= 95, "Mouse drag should move the bottom unit roster horizontally")

	for card_index in mini(30, main_scene.rewards.cards.size()):
		var owned_card: Dictionary = main_scene.rewards.cards[card_index]
		main_scene.rewards.owned[str(owned_card.get("id", ""))] = 1
	main_scene._rebuild_buff_buttons()
	await process_frame
	_assert(main_scene.buff_buttons.size() >= 16, "Owned roguelike buffs should appear as a second icon row below unit cards")
	_assert(main_scene.buff_scroll.size.x >= 1230.0, "Buff row should also span nearly the full game window")
	var sorted_buff_buttons: Array = main_scene.buff_buttons.values()
	sorted_buff_buttons.sort_custom(func(a: Button, b: Button): return a.global_position.x < b.global_position.x)
	for button_index in range(1, sorted_buff_buttons.size()):
		var previous: Button = sorted_buff_buttons[button_index - 1]
		var current: Button = sorted_buff_buttons[button_index]
		_assert(previous.get_global_rect().end.x <= current.get_global_rect().position.x + 0.1, "Adjacent buff cards must not overlap")
	for buff_button: Button in sorted_buff_buttons:
		_assert(buff_button.get_global_rect().size.x >= 62.0 and buff_button.icon != null, "The full visible buff image must be part of the clickable button")
	_assert(main_scene.buff_scroll.get_h_scroll_bar().modulate.a <= 0.01, "Buff icon row scrollbar should stay hidden")
	var touch_press := InputEventScreenTouch.new()
	touch_press.pressed = true
	touch_press.position = Vector2(320, 25)
	main_scene._on_buff_scroll_gui_input(touch_press)
	var touch_drag := InputEventScreenDrag.new()
	touch_drag.position = Vector2(100, 25)
	main_scene._on_buff_scroll_gui_input(touch_drag)
	_assert(main_scene.buff_scroll.scroll_horizontal >= 180, "Buff icon row should support touch or mouse horizontal dragging")
	var touch_release := InputEventScreenTouch.new()
	touch_release.pressed = false
	touch_release.position = Vector2(100, 25)
	main_scene._on_buff_scroll_gui_input(touch_release)
	await process_frame
	var first_buff_button := main_scene.buff_buttons.values()[0] as Button
	first_buff_button.pressed.emit()
	_assert(main_scene.buff_detail_panel.visible and not main_scene.buff_detail_label.text.is_empty(), "Clicking or tapping a buff icon should show its level and description")
	var first_detail_text: String = main_scene.buff_detail_label.text
	first_buff_button.pressed.emit()
	_assert(not main_scene.buff_detail_panel.visible, "Clicking the same buff a second time should hide its description")
	first_buff_button.pressed.emit()
	var second_buff_button := main_scene.buff_buttons.values()[1] as Button
	second_buff_button.pressed.emit()
	_assert(main_scene.buff_detail_panel.visible and main_scene.buff_detail_label.text != first_detail_text, "Clicking another buff should replace the previous description")
	var outside_press := InputEventMouseButton.new()
	outside_press.button_index = MOUSE_BUTTON_LEFT
	outside_press.pressed = true
	outside_press.position = Vector2(1000, 300)
	main_scene._input(outside_press)
	_assert(not main_scene.buff_detail_panel.visible, "Clicking outside the buff row should hide its description")
	_assert(main_scene.market_button != null and main_scene.market_button.position.x > 1100.0 and main_scene.market_button.text.is_empty() and main_scene.market_button.icon.resource_path.ends_with("shopico_buy.png"), "The shop icon should appear to the left of the top-right gear")
	for unit_button_value in main_scene.unit_buttons.values():
		var unit_button := unit_button_value as Button
		_assert(unit_button.custom_minimum_size.y >= 80.0 and unit_button.has_meta("name_label") and unit_button.has_meta("star_label") and unit_button.has_meta("cost_label"), "Bottom unit cards should use the taller three-line mobile layout")
	var mobilization_card: Dictionary
	for card_value in main_scene.rewards.cards:
		if str(card_value.get("id", "")) == "grand_mobilization":
			mobilization_card = card_value
			break
	main_scene.battle.apply_card(mobilization_card)
	main_scene.battle.mobilization_remaining = 15.0
	main_scene.battle._emit_stats()
	_assert(main_scene.mobilization_holder.visible and main_scene.mobilization_progress.value > 49.0 and main_scene.mobilization_progress.value < 51.0, "Summon icon should appear to the right of gems and fill clockwise through the 30-second cooldown")
	_assert(main_scene.mobilization_holder.size.x <= 30.1 and main_scene.mobilization_progress.texture_progress.resource_path.ends_with("castleupgrade_icon_human_volunteer.png"), "Mobilization must use the original support icon at a smaller gold-counter-like size")

	var dead_hero: Combatant = main_scene.battle.hero
	dead_hero.take_damage(999999.0, null)
	main_scene.battle._emit_stats()
	await process_frame
	_assert(main_scene.hero_respawn_holder.visible and main_scene.hero_respawn_progress.value <= 0.1, "Hero respawn icon should appear immediately to the right of gems after death")
	_assert(not main_scene.mobilization_holder.get_global_rect().intersects(main_scene.hero_respawn_holder.get_global_rect()), "Mobilization and hero respawn cooldown icons must never overlap")
	main_scene.battle.hero_respawn_remaining = 15.0
	main_scene.battle._emit_stats()
	_assert(main_scene.hero_respawn_progress.value > 49.0 and main_scene.hero_respawn_progress.value < 51.0, "Hero respawn icon should fill clockwise with elapsed cooldown")
	main_scene.battle.hero_respawn_remaining = 0.01
	main_scene.battle._process(0.02)
	main_scene.battle._emit_stats()
	_assert(not main_scene.hero_respawn_holder.visible, "Hero respawn icon should hide automatically after revival")

	main_scene._open_settings()
	_assert(paused and main_scene.settings_backdrop.visible, "Gear settings popup should pause the game")
	var battle_settings_close := main_scene.settings_backdrop.find_child("SettingsCloseButton", true, false) as Button
	_assert(battle_settings_close != null and battle_settings_close.text.is_empty() and battle_settings_close.icon.resource_path.ends_with("skillup_cancel.png"), "Battle settings should use the original APK close artwork")
	main_scene.bgm_volume_slider.value = 40.0
	main_scene.sfx_volume_slider.value = 55.0
	_assert(absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("BGM")) - linear_to_db(0.4)) < 0.1, "BGM slider should update the BGM audio bus")
	_assert(absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX")) - linear_to_db(0.55)) < 0.1, "SFX slider should update the sound-effect audio bus")
	main_scene._close_settings()
	_assert(not paused and not main_scene.settings_backdrop.visible, "Closing settings should resume the game")

	main_scene.meta_overlay.open("shop")
	await process_frame
	var market_close := main_scene.meta_overlay.find_child("MarketCloseButton", true, false) as Button
	_assert(market_close != null and market_close.text.is_empty() and market_close.icon.resource_path.ends_with("skillup_cancel.png"), "Market should use the original APK close artwork")
	var content_box: VBoxContainer = main_scene.meta_overlay.content_box
	var shop_scroll: ScrollContainer = content_box.get_parent()
	var shop_grid: GridContainer = content_box.get_child(0)
	_assert(shop_grid.get_child_count() == 8, "Shop should render two rows of four products")
	var tabs: HBoxContainer = main_scene.meta_overlay.tab_buttons
	_assert(tabs.get_child_count() == 3 and tabs.get_children().all(func(button): return button is Button and not button.text.is_empty() and button.custom_minimum_size.y >= 60.0), "Market tabs should show icon-and-text labels with a larger touch height")
	var market_refresh_button: Button = main_scene.meta_overlay.market_refresh_button
	_assert(market_refresh_button.text.is_empty() and market_refresh_button.icon.resource_path.ends_with("ui_refresh.svg") and market_refresh_button.custom_minimum_size.y == 60.0, "Market refresh should be an icon-only SVG aligned to the tab height")
	_assert(main_scene.meta_overlay.refresh_cost_label.text == str(main_scene.meta_progression.get_shop_refresh_cost()) and main_scene.meta_overlay.refresh_cost_label.get_parent().get_child(0) is TextureRect, "Shop and black-market refresh should show a gold icon and the current cost to the left")
	_assert(absf(market_refresh_button.global_position.y - (tabs.get_child(0) as Button).global_position.y) < 1.0, "Market refresh should share the same vertical row as the tabs")
	var shop_content_count := content_box.get_child_count()
	main_scene.meta_overlay._show_purchase_toast({}, "Merged into ★★")
	_assert(main_scene.meta_overlay.purchase_toast.visible and content_box.get_child_count() == shop_content_count, "Purchase and star-merge messages should float without occupying card layout space")
	await create_timer(1.05, true, false, true).timeout
	_assert(not main_scene.meta_overlay.purchase_toast.visible, "Purchase and star-merge messages should disappear after one second")
	for tile_value in shop_grid.get_children():
		var tile := tile_value as PanelContainer
		_assert(tile.find_child("CardClickTarget", false, false) is Button and tile.find_children("*", "Button", true, false).size() == 1, "Clicking anywhere on a shop card should purchase it without a separate bottom button")

	for reward_id in ["reinforced_armor", "martial_drill", "battle_rhythm", "ranger_doctrine", "rune_weapon", "death_echo", "spawn_barrier", "field_supply"]:
		main_scene.rewards.owned[reward_id] = 1
	var ranger_card: Dictionary
	for card_value in main_scene.rewards.cards:
		if str(card_value.get("id", "")) == "ranger_doctrine":
			ranger_card = card_value
			break
	_assert(not ranger_card.is_empty() and str(ranger_card.get("name", "")) == "弓手奥义", "The former doctrine reward should be renamed Archer Mastery")
	_assert(str(ranger_card.get("art", "")) == "res://assets_local/original/assets/card/cardimg_elfarcher.png", "Archer Mastery should use the original archer card image")
	var ranger_panel: Control = main_scene.overlay._make_card_panel(0, ranger_card, false, "强化")
	main_scene.add_child(ranger_panel)
	var ranger_art := ranger_panel.find_child("RewardArt", true, false) as TextureRect
	_assert(ranger_art != null and ranger_art.texture != null, "Archer Mastery reward panel must visibly render a card image")
	var refresh_button := ranger_panel.find_child("RefreshButton0", true, false) as Button
	_assert(refresh_button != null and refresh_button.text.is_empty() and refresh_button.icon != null and refresh_button.custom_minimum_size.x >= 58.0, "Each reward card should have one icon-only SVG refresh button directly below it")
	_assert(ranger_panel.find_children("*", "Button", true, false).all(func(button): return button.text not in ["重选", "重随", "选择这张卡"]), "Reward cards should not contain separate reselect or choose buttons")
	ranger_panel.queue_free()
	main_scene.meta_overlay.open("forge")
	await process_frame
	_assert(not main_scene.meta_overlay.market_refresh_button.visible, "Forge should hide the shop and black-market refresh icon")
	var forge_grid: GridContainer = main_scene.meta_overlay.content_box.get_child(0)
	_assert(forge_grid.get_child_count() >= 8, "Forge should render at least two rows from obtained cards")
	for forge_tile_value in forge_grid.get_children():
		var forge_tile := forge_tile_value as PanelContainer
		_assert(forge_tile.find_child("CardClickTarget", false, false) is Button and forge_tile.find_children("*", "Button", true, false).size() == 1, "Clicking anywhere on a forge card should upgrade it without a separate bottom button")
	var forge_touch := InputEventScreenTouch.new()
	forge_touch.pressed = true
	forge_touch.position = Vector2(500, 420)
	main_scene.meta_overlay._on_card_scroll_gui_input(forge_touch)
	var forge_drag := InputEventScreenDrag.new()
	forge_drag.position = Vector2(500, 120)
	main_scene.meta_overlay._on_card_scroll_gui_input(forge_drag)
	_assert(shop_scroll.scroll_vertical > 0, "Forge inventory should support vertical touch dragging when many cards are owned")
	main_scene.meta_overlay.close()
	for close_name in ["MultiplayerCloseButton", "LeaveLobbyButton", "SettingsCloseButton"]:
		var original_close := main_scene.home_menu.find_child(close_name, true, false) as Button
		_assert(original_close != null and original_close.text.is_empty() and original_close.icon.resource_path.ends_with("skillup_cancel.png"), "Home and multiplayer close actions should use the original APK close artwork: " + close_name)
	main_scene.lan_lobby.room_state = main_scene.lan_lobby._empty_room_state()
	var network_config: Dictionary = main_scene.lan_lobby.build_match_config()
	main_scene._on_network_match_requested(network_config, "slot1")
	_assert(not main_scene.market_button.disabled, "multiplayer players must be able to open shop, black market and forge")
	main_scene._open_settings()
	_assert(not paused and main_scene.settings_backdrop.visible, "multiplayer settings must not pause the battle")
	main_scene._close_settings()
	main_scene.meta_overlay.open("shop")
	_assert(not paused and main_scene.meta_overlay.visible, "multiplayer market pages must not pause the battle")
	main_scene.meta_overlay.close()
	main_scene.overlay._show_offer(main_scene.rewards.cards.slice(0, 3), [false, false, false], ["A", "B", "C"])
	_assert(not paused and main_scene.overlay.backdrop.visible, "multiplayer war-merit rewards must not pause the battle")
	main_scene.overlay._close_offer({})
	main_scene.meta_progression.total_gold_earned = 1234
	main_scene.meta_progression.total_gems_earned = 7
	main_scene.rewards.owned["martial_drill"] = 2
	main_scene.battle.network_team_kills[0] = 19
	main_scene.battle.network_team_hero_deaths[0] = 3
	main_scene.battle.network_team_highest_hero_kill_streak[0] = 12
	main_scene.battle._finish_battle("Alliance wins", 0)
	await create_timer(0.9, true, false, true).timeout
	_assert(main_scene.result_overlay.visible and main_scene.result_overlay.title_label.text == "胜利", "destroying the enemy castle must open the animated victory result panel")
	_assert(main_scene.result_overlay.stats_row.get_child_count() == 5 and main_scene.result_overlay.unit_row.get_child_count() >= 3 and main_scene.result_overlay.buff_row.get_child_count() >= 1, "results must show kills, earned gold, earned gems, highest hero-assisted kill streak and hero deaths plus run cards")
	for index in 10:
		main_scene.result_overlay._add_card_tile(main_scene.result_overlay.unit_row, {"name": "Scroll %d" % index, "level": 1})
	await process_frame
	var result_touch := InputEventScreenTouch.new()
	result_touch.pressed = true
	result_touch.position = Vector2(800, 60)
	main_scene.result_overlay._on_card_scroll_gui_input(result_touch, main_scene.result_overlay.unit_scroll)
	var result_drag := InputEventScreenDrag.new()
	result_drag.position = Vector2(100, 60)
	main_scene.result_overlay._on_card_scroll_gui_input(result_drag, main_scene.result_overlay.unit_scroll)
	_assert(main_scene.result_overlay.unit_scroll.scroll_horizontal > 0, "Result unit and buff rows should support reliable horizontal touch dragging")
	main_scene._return_from_result()
	_assert(not paused and not main_scene.network_sync.active and main_scene.home_menu.visible and main_scene.home_menu.lobby_page.get_meta("panel", main_scene.home_menu.lobby_page).visible, "multiplayer result confirmation must return to the connected lobby without pausing")

	print("UI_LAYOUT_TEST_OK roster_drag=mouse scrollbar=hidden shop_second_row=visible forge_content=contained multiplayer=no_pause result=lobby")
	quit(0)


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	push_error("UI_LAYOUT_TEST_FAILED: " + message)
	quit(1)
