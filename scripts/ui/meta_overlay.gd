class_name MetaOverlay
extends CanvasLayer

const GameLocalization = preload("res://scripts/i18n/game_localization.gd")

const OriginalSpriteAnimatorScript = preload("res://scripts/visual/original_sprite_animator.gd")

signal opened(tab: String)
signal closed

var progression: MetaProgression
var backdrop: ColorRect
var background_art: TextureRect
var title_label: Label
var gold_label: Label
var gem_label: Label
var population_label: Label
var content_box: VBoxContainer
var card_scroll: ScrollContainer
var tab_buttons: HBoxContainer
var market_refresh_button: Button
var refresh_balance_spacer: Control
var refresh_controls: HBoxContainer
var refresh_cost_label: Label
var purchase_toast: PanelContainer
var purchase_toast_label: Label
var purchase_toast_tween: Tween
var current_tab := "shop"
var forge_animation_overlay: ColorRect
var forge_hammer_animator: OriginalSpriteAnimator
var forge_glow_animator: OriginalSpriteAnimator
var forge_result_label: Label
var forge_result_shade: ColorRect
var forge_audio: AudioStreamPlayer
var forge_animation_playing := false
var pause_gameplay := true
var _card_drag_pressed := false
var _card_drag_consumed := false
var _card_drag_start_y := 0.0
var _card_drag_start_scroll := 0


func setup(progression_ref: MetaProgression) -> void:
	progression = progression_ref
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	progression.changed.connect(_refresh)
	progression.forge_resolved.connect(_play_forge_result)
	progression.purchase_completed.connect(_show_purchase_toast)
	visible = false


func open(tab := "shop") -> void:
	current_tab = tab
	visible = true
	if pause_gameplay:
		get_tree().paused = true
	_refresh()
	opened.emit(current_tab)


func close() -> void:
	visible = false
	if pause_gameplay:
		get_tree().paused = false
	closed.emit()


func _build_ui() -> void:
	backdrop = ColorRect.new()
	backdrop.color = Color("090b0f")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	background_art = TextureRect.new()
	background_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background_art.stretch_mode = TextureRect.STRETCH_SCALE
	background_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(background_art)

	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.012, 0.018, 0.46)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(shade)

	var panel := PanelContainer.new()
	panel.position = Vector2(20, 8)
	panel.size = Vector2(1240, 704)
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.035, 0.028, 0.02, 0.84), Color("a68045"), 3))
	backdrop.add_child(panel)
	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 9)
	panel.add_child(root_box)

	var header := HBoxContainer.new()
	root_box.add_child(header)
	title_label = Label.new()
	title_label.text = ""
	title_label.custom_minimum_size = Vector2(420, 45)
	header.add_child(title_label)
	var currencies := HBoxContainer.new()
	currencies.custom_minimum_size = Vector2(575, 45)
	currencies.alignment = BoxContainer.ALIGNMENT_END
	currencies.add_theme_constant_override("separation", 22)
	header.add_child(currencies)
	gold_label = _add_icon_counter(currencies, "res://assets_local/original/assets/card/cardicon_gold.png", GameLocalization.text("金币"))
	gem_label = _add_icon_counter(currencies, "res://assets_local/original/assets/card/cardicon_gem_blue.png", GameLocalization.text("宝石"))
	population_label = _add_icon_counter(currencies, "res://assets_local/original/assets/ui/battleui_maxunit.png", GameLocalization.text("人口上限"))
	var close_button := Button.new()
	close_button.name = "MarketCloseButton"
	close_button.text = ""
	close_button.tooltip_text = GameLocalization.text("返回战场")
	close_button.custom_minimum_size = Vector2(60, 54)
	close_button.icon = load("res://assets_local/original/assets/wm/skillup_cancel.png")
	close_button.expand_icon = true
	close_button.add_theme_constant_override("icon_max_width", 48)
	close_button.flat = true
	close_button.pressed.connect(close)
	header.add_child(close_button)

	var tab_row := HBoxContainer.new()
	tab_row.name = "MarketTabRow"
	root_box.add_child(tab_row)
	refresh_balance_spacer = Control.new()
	refresh_balance_spacer.custom_minimum_size.x = 142.0
	tab_row.add_child(refresh_balance_spacer)
	var tab_center := CenterContainer.new()
	tab_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_row.add_child(tab_center)
	tab_buttons = HBoxContainer.new()
	tab_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	tab_buttons.add_theme_constant_override("separation", 12)
	tab_center.add_child(tab_buttons)
	for tab_data in [
		["shop", GameLocalization.text("商店"), "res://assets_local/original/assets/wm/shopico_buy.png"],
		["black", GameLocalization.text("黑市"), "res://assets_local/original/assets/wm/shopico_blackmarket.png"],
		["forge", GameLocalization.text("锻造"), "res://assets_local/original/assets/wm/enchantico_unitcard.png"]
	]:
		var button := Button.new()
		button.text = tab_data[1]
		button.tooltip_text = tab_data[1]
		button.custom_minimum_size = Vector2(190, 60)
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 38)
		button.add_theme_font_size_override("font_size", 19)
		if ResourceLoader.exists(tab_data[2]):
			button.icon = load(tab_data[2])
		button.pressed.connect(_switch_tab.bind(tab_data[0]))
		tab_buttons.add_child(button)
	refresh_controls = HBoxContainer.new()
	refresh_controls.custom_minimum_size.x = 142.0
	refresh_controls.alignment = BoxContainer.ALIGNMENT_END
	refresh_controls.add_theme_constant_override("separation", 4)
	tab_row.add_child(refresh_controls)
	var refresh_cost := HBoxContainer.new()
	refresh_cost.alignment = BoxContainer.ALIGNMENT_END
	refresh_cost.add_theme_constant_override("separation", 4)
	refresh_cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	refresh_controls.add_child(refresh_cost)
	var refresh_gold_icon := TextureRect.new()
	refresh_gold_icon.texture = load("res://assets_local/original/assets/card/cardicon_gold.png")
	refresh_gold_icon.custom_minimum_size = Vector2(28, 28)
	refresh_gold_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	refresh_gold_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	refresh_gold_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	refresh_cost.add_child(refresh_gold_icon)
	refresh_cost_label = Label.new()
	refresh_cost_label.text = "0"
	refresh_cost_label.custom_minimum_size.x = 42.0
	refresh_cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	refresh_cost_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	refresh_cost_label.add_theme_font_size_override("font_size", 18)
	refresh_cost_label.add_theme_color_override("font_color", Color("ffe09a"))
	refresh_cost_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	refresh_cost.add_child(refresh_cost_label)
	market_refresh_button = Button.new()
	market_refresh_button.name = "MarketRefreshButton"
	market_refresh_button.text = ""
	market_refresh_button.custom_minimum_size = Vector2(60, 60)
	market_refresh_button.icon = load("res://assets_local/ui_refresh.svg")
	market_refresh_button.expand_icon = true
	market_refresh_button.add_theme_constant_override("icon_max_width", 52)
	market_refresh_button.flat = true
	market_refresh_button.pressed.connect(_refresh_current_market)
	refresh_controls.add_child(market_refresh_button)

	card_scroll = ScrollContainer.new()
	card_scroll.name = "MarketCardScroll"
	card_scroll.custom_minimum_size = Vector2(1200, 564)
	card_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	card_scroll.scroll_deadzone = 6
	card_scroll.gui_input.connect(_on_card_scroll_gui_input)
	root_box.add_child(card_scroll)
	content_box = VBoxContainer.new()
	content_box.custom_minimum_size = Vector2(1185, 0)
	content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_box.add_theme_constant_override("separation", 10)
	card_scroll.add_child(content_box)
	_build_purchase_toast()
	_build_forge_animation_overlay()


func _build_purchase_toast() -> void:
	purchase_toast = PanelContainer.new()
	purchase_toast.name = "PurchaseToast"
	purchase_toast.position = Vector2(340, 78)
	purchase_toast.size = Vector2(600, 62)
	purchase_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	purchase_toast.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.055, 0.025, 0.97), Color("e0b15d"), 2))
	backdrop.add_child(purchase_toast)
	purchase_toast_label = Label.new()
	purchase_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	purchase_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	purchase_toast_label.add_theme_font_size_override("font_size", 20)
	purchase_toast_label.add_theme_color_override("font_color", Color("ffe09a"))
	purchase_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	purchase_toast.add_child(purchase_toast_label)
	purchase_toast.hide()


func _show_purchase_toast(_card: Dictionary, text_value: String) -> void:
	if purchase_toast_tween != null and purchase_toast_tween.is_valid():
		purchase_toast_tween.kill()
	purchase_toast_label.text = text_value
	purchase_toast.modulate.a = 1.0
	purchase_toast.show()
	purchase_toast_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	purchase_toast_tween.tween_interval(0.75)
	purchase_toast_tween.tween_property(purchase_toast, "modulate:a", 0.0, 0.25)
	purchase_toast_tween.tween_callback(purchase_toast.hide)


func _build_forge_animation_overlay() -> void:
	forge_animation_overlay = ColorRect.new()
	forge_animation_overlay.name = "ForgeAnimationOverlay"
	forge_animation_overlay.color = Color(0.005, 0.006, 0.008, 0.90)
	forge_animation_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	forge_animation_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	forge_animation_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	backdrop.add_child(forge_animation_overlay)
	var forge_background := TextureRect.new()
	forge_background.texture = load("res://assets_local/original/assets/wm/inchant_bg.png")
	forge_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	forge_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	forge_background.stretch_mode = TextureRect.STRETCH_SCALE
	forge_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	forge_animation_overlay.add_child(forge_background)
	forge_result_shade = ColorRect.new()
	forge_result_shade.color = Color(1.0, 0.72, 0.18, 0.0)
	forge_result_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	forge_result_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	forge_animation_overlay.add_child(forge_result_shade)
	forge_glow_animator = OriginalSpriteAnimatorScript.new()
	forge_glow_animator.position = Vector2(640, 445)
	forge_glow_animator.setup(
		"res://assets_local/original/assets/wm/enchant_0.png",
		"res://assets_local/original/assets/wm/enchant_0.sprite.json",
		1.15,
		"stand",
		true
	)
	forge_animation_overlay.add_child(forge_glow_animator)
	forge_hammer_animator = OriginalSpriteAnimatorScript.new()
	forge_hammer_animator.position = Vector2(640, 515)
	forge_hammer_animator.setup(
		"res://assets_local/original/assets/wm/enchant_hammer.png",
		"res://assets_local/original/assets/wm/enchant_hammer.sprite.json",
		1.05,
		"ready"
	)
	forge_animation_overlay.add_child(forge_hammer_animator)
	forge_result_label = Label.new()
	forge_result_label.name = "ForgeResultLabel"
	forge_result_label.position = Vector2(230, 92)
	forge_result_label.size = Vector2(820, 90)
	forge_result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	forge_result_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	forge_result_label.add_theme_font_size_override("font_size", 34)
	forge_result_label.add_theme_color_override("font_outline_color", Color.BLACK)
	forge_result_label.add_theme_constant_override("outline_size", 8)
	forge_animation_overlay.add_child(forge_result_label)
	forge_audio = AudioStreamPlayer.new()
	forge_audio.name = "ForgeAudio"
	forge_audio.bus = "SFX"
	forge_audio.process_mode = Node.PROCESS_MODE_ALWAYS
	forge_animation_overlay.add_child(forge_audio)
	forge_animation_overlay.hide()


func _play_forge_result(_card_id: String, success: bool, result_text: String) -> void:
	if forge_animation_playing:
		return
	forge_animation_playing = true
	forge_animation_overlay.show()
	forge_result_label.text = ""
	forge_result_label.modulate.a = 0.0
	forge_result_shade.color = Color(1.0, 0.72, 0.18, 0.0)
	forge_hammer_animator.modulate = Color.WHITE
	forge_glow_animator.modulate = Color.WHITE
	forge_glow_animator.play("stand", true, false)
	forge_hammer_animator.play("stand", true, false)
	_play_forge_sound("res://assets_local/original/assets/sound/Hammer.wav")
	await get_tree().create_timer(1.05, true).timeout
	forge_result_label.text = result_text
	forge_result_label.add_theme_color_override("font_color", Color("ffe07a") if success else Color("ff7777"))
	forge_hammer_animator.modulate = Color.WHITE if success else Color(0.62, 0.38, 0.38)
	forge_glow_animator.modulate = Color.WHITE if success else Color(0.9, 0.18, 0.12)
	_play_forge_sound("res://assets_local/original/assets/sound/Enchant_A.wav" if success else "res://assets_local/original/assets/sound/Enchant_B.wav")
	var result_tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	result_tween.tween_property(forge_result_shade, "color:a", 0.28 if success else 0.38, 0.12)
	result_tween.parallel().tween_property(forge_result_label, "modulate:a", 1.0, 0.18)
	result_tween.tween_property(forge_result_shade, "color:a", 0.0, 0.55)
	await get_tree().create_timer(1.85, true).timeout
	forge_animation_overlay.hide()
	forge_animation_playing = false
	_refresh()


func _play_forge_sound(path: String) -> void:
	if not ResourceLoader.exists(path):
		return
	forge_audio.stream = load(path)
	forge_audio.play()


func _switch_tab(tab: String) -> void:
	current_tab = tab
	_refresh()


func _refresh() -> void:
	if content_box == null:
		return
	gold_label.text = str(progression.gold)
	gem_label.text = str(progression.gems)
	population_label.text = str(progression.battle.get_population_cap())
	for child in content_box.get_children():
		child.queue_free()
	_update_background()
	_update_market_refresh_button()
	if current_tab == "shop":
		title_label.text = ""
		var shop_grid := _make_grid()
		content_box.add_child(shop_grid)
		for card in progression.get_shop_cards():
			_add_shop_tile(shop_grid, card, false)
	elif current_tab == "black":
		title_label.text = ""
		var black_grid := _make_grid()
		content_box.add_child(black_grid)
		for card in progression.get_black_market_cards():
			_add_shop_tile(black_grid, card, true)
	else:
		title_label.text = ""
		var run_cards := progression.get_run_forge_cards()
		if run_cards.is_empty():
			_add_text(GameLocalization.text("本局尚未获得可锻造的肉鸽卡牌。达到战功节点并选择奖励后再来。"))
		else:
			var forge_grid := _make_grid()
			content_box.add_child(forge_grid)
			for card in run_cards:
				_add_forge_tile(forge_grid, card)


func _update_background() -> void:
	var path := "res://assets_local/original/assets/wm/shopbg00.png"
	if current_tab == "black":
		path = "res://assets_local/original/assets/wm/shopbg01.png"
	elif current_tab == "forge":
		path = "res://assets_local/original/assets/wm/inchant_bg.png"
	if ResourceLoader.exists(path):
		background_art.texture = load(path)


func _update_market_refresh_button() -> void:
	var refresh_visible := current_tab in ["shop", "black"]
	refresh_controls.visible = refresh_visible
	refresh_balance_spacer.visible = refresh_visible
	market_refresh_button.visible = refresh_visible
	if not refresh_visible:
		return
	var cost := progression.get_black_refresh_cost() if current_tab == "black" else progression.get_shop_refresh_cost()
	refresh_cost_label.text = str(cost)
	market_refresh_button.tooltip_text = "%s · %s %d" % [GameLocalization.text("刷新"), GameLocalization.text("金币"), cost]


func _refresh_current_market() -> void:
	if current_tab == "black":
		progression.refresh_black_market()
	elif current_tab == "shop":
		progression.refresh_shop()


func _make_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	return grid


func _add_purchase_banner() -> void:
	var banner := PanelContainer.new()
	banner.custom_minimum_size = Vector2(0, 62)
	banner.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.055, 0.025, 0.96), Color("e0b15d"), 2))
	content_box.add_child(banner)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	banner.add_child(row)
	var art_path := str(progression.last_purchase_card.get("art", ""))
	if ResourceLoader.exists(art_path):
		var art := TextureRect.new()
		art.texture = load(art_path)
		art.custom_minimum_size = Vector2(54, 54)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(art)
	var text_label := Label.new()
	text_label.text = progression.last_purchase_text
	text_label.add_theme_font_size_override("font_size", 19)
	text_label.add_theme_color_override("font_color", Color("ffe09a"))
	row.add_child(text_label)


func _add_shop_tile(parent: GridContainer, card: Dictionary, black_market: bool) -> void:
	var tile := PanelContainer.new()
	tile.custom_minimum_size = Vector2(282, 184)
	tile.mouse_filter = Control.MOUSE_FILTER_PASS
	var rarity := str(card.get("rarity", "common"))
	var rarity_colors := {
		"common": Color("a89a82"),
		"rare": Color("4da6e8"),
		"epic": Color("ad68ef"),
		"legendary": Color("f39a3c")
	}
	var border: Color = rarity_colors.get(rarity, Color("bd9150"))
	tile.add_theme_stylebox_override("panel", _panel_style(Color(0.035, 0.028, 0.025, 0.92), border, 2))
	parent.add_child(tile)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(box)
	var art := TextureRect.new()
	art.custom_minimum_size = Vector2(0, 50)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art_path := str(card.get("art", ""))
	if ResourceLoader.exists(art_path):
		art.texture = load(art_path)
	box.add_child(art)
	var name_label := Label.new()
	var offer_star := int(card.get("offer_star", 1)) if str(card.get("type", "")) == "unit" or bool(card.get("mergeable", false)) else 0
	name_label.text = "[%s] %s%s" % [str(card.get("rarity_name", GameLocalization.text("普通"))), str(card.get("name", GameLocalization.text("未知卡牌"))), " " + "★".repeat(offer_star) if offer_star > 0 else ""]
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 18)
	name_label.add_theme_color_override("font_color", border.lightened(0.2))
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(name_label)
	var description := Label.new()
	description.text = str(card.get("description", ""))
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	description.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	description.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	description.add_theme_font_size_override("font_size", 14)
	description.custom_minimum_size.y = 30
	description.max_lines_visible = 2
	description.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	description.clip_text = true
	description.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(description)
	var price := int(card.get("offer_price", card.get("black_market_price", card.get("price", 0))))
	box.add_child(_make_cost_row("res://assets_local/original/assets/card/cardicon_gold.png", str(price)))
	_add_card_click_target(tile, func():
		if not _card_drag_consumed:
			progression.buy_card(str(card.get("id", "")), black_market)
	)


func _add_forge_tile(parent: GridContainer, card: Dictionary) -> void:
	var card_id := str(card.get("id", ""))
	var copy_index := int(card.get("inventory_copy_index", -1))
	var level := int(card.get("current_level", 1))
	var max_level := int(card.get("max_level", card.get("max_stacks", 1)))
	var cost := progression.get_run_forge_cost(card_id, copy_index)
	var tile := PanelContainer.new()
	tile.custom_minimum_size = Vector2(282, 202)
	tile.mouse_filter = Control.MOUSE_FILTER_PASS
	tile.add_theme_stylebox_override("panel", _panel_style(Color(0.04, 0.025, 0.018, 0.92), Color("d68d3d"), 2))
	parent.add_child(tile)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(box)
	var art := TextureRect.new()
	art.custom_minimum_size = Vector2(0, 54)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var art_path := str(card.get("art", ""))
	if ResourceLoader.exists(art_path):
		art.texture = load(art_path)
	box.add_child(art)
	var label := Label.new()
	var star := int(card.get("star", 0))
	label.text = GameLocalization.text("%s%s　强化 %d/%d") % [card.get("name", card_id), "　" + "★".repeat(star) if star > 0 else "", level, max_level]
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", Color("ffd188"))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(label)
	var chance := Label.new()
	var bonus_name := str(card.get("bonus_mechanic", ""))
	var mechanic_reroll := bool(cost.get("mechanic_reroll", false))
	if mechanic_reroll:
		chance.text = GameLocalization.text("当前机制：【%s】\n第 %d 次重铸，必定获得不同机制") % [bonus_name, int(card.get("mechanic_rerolls", 0)) + 1]
	else:
		chance.text = GameLocalization.text("成功率 %d%%\n%s") % [roundi(float(cost["chance"]) * 100.0), GameLocalization.text("觉醒：") + bonus_name if not bonus_name.is_empty() else GameLocalization.text("满级单位随机觉醒一种不重复机制")]
	chance.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chance.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chance.custom_minimum_size.y = 46
	chance.max_lines_visible = 2
	chance.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	chance.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(chance)
	var cost_text := ""
	if mechanic_reroll:
		cost_text = "%s %d" % [GameLocalization.text("宝石"), int(cost["gems"])]
		tile.tooltip_text = GameLocalization.text("消耗 %d 宝石，随机获得一个与当前不同的专属机制") % int(cost["gems"])
	else:
		cost_text = "%s %d　%s %d" % [GameLocalization.text("金币"), cost["gold"], GameLocalization.text("宝石"), cost["gems"]]
		tile.tooltip_text = GameLocalization.text("锻造：消耗 %d 金币和 %d 宝石") % [cost["gold"], cost["gems"]]
	var cost_label := Label.new()
	cost_label.text = cost_text
	cost_label.custom_minimum_size.y = 30
	cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cost_label.add_theme_font_size_override("font_size", 15)
	cost_label.add_theme_color_override("font_color", Color("f6d28a") if level < max_level or mechanic_reroll else Color("887f70"))
	cost_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(cost_label)
	_add_card_click_target(tile, func():
		if not _card_drag_consumed and (level < max_level or mechanic_reroll):
			progression.forge_run_card(card_id, copy_index)
	)


func _make_cost_row(icon_path: String, value_text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.custom_minimum_size.y = 30
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(icon_path):
		var icon := TextureRect.new()
		icon.texture = load(icon_path)
		icon.custom_minimum_size = Vector2(24, 24)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
	var value := Label.new()
	value.text = value_text
	value.add_theme_font_size_override("font_size", 17)
	value.add_theme_color_override("font_color", Color("ffe09a"))
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(value)
	return row


func _add_card_click_target(tile: PanelContainer, callback: Callable) -> void:
	var click_target := Button.new()
	click_target.name = "CardClickTarget"
	click_target.text = ""
	click_target.flat = true
	click_target.focus_mode = Control.FOCUS_NONE
	click_target.mouse_filter = Control.MOUSE_FILTER_PASS
	click_target.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	click_target.pressed.connect(callback)
	tile.add_child(click_target)


func _on_card_scroll_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_begin_card_drag(event.position.y)
		else:
			_end_card_drag()
	elif event is InputEventMouseMotion and _card_drag_pressed:
		_update_card_drag(event.position.y)
	elif event is InputEventScreenTouch:
		if event.pressed:
			_begin_card_drag(event.position.y)
		else:
			_end_card_drag()
	elif event is InputEventScreenDrag and _card_drag_pressed:
		_update_card_drag(event.position.y)


func _begin_card_drag(pointer_y: float) -> void:
	_card_drag_pressed = true
	_card_drag_consumed = false
	_card_drag_start_y = pointer_y
	_card_drag_start_scroll = card_scroll.scroll_vertical


func _update_card_drag(pointer_y: float) -> void:
	var distance := pointer_y - _card_drag_start_y
	if absf(distance) < 6.0:
		return
	_card_drag_consumed = true
	card_scroll.scroll_vertical = roundi(_card_drag_start_scroll - distance)
	card_scroll.accept_event()


func _end_card_drag() -> void:
	_card_drag_pressed = false
	if _card_drag_consumed:
		card_scroll.accept_event()
		call_deferred("_reset_card_drag_consumed")


func _reset_card_drag_consumed() -> void:
	_card_drag_consumed = false


func _panel_style(background: Color, border: Color, width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(7)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


func _add_icon_counter(parent: HBoxContainer, icon_path: String, tooltip: String) -> Label:
	var group := HBoxContainer.new()
	group.tooltip_text = tooltip
	group.add_theme_constant_override("separation", 5)
	parent.add_child(group)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(34, 34)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(icon_path):
		icon.texture = load(icon_path)
	group.add_child(icon)
	var value := Label.new()
	value.custom_minimum_size = Vector2(66, 34)
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value.add_theme_font_size_override("font_size", 19)
	value.add_theme_color_override("font_color", Color("fff0ba"))
	group.add_child(value)
	return value


func _add_text(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 20)
	label.custom_minimum_size.y = 80
	content_box.add_child(label)
