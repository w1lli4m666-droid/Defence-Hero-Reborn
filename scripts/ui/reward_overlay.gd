class_name RewardOverlay
extends CanvasLayer

const GameLocalization = preload("res://scripts/i18n/game_localization.gd")

const RARITY_COLORS := {
	"common": Color("aeb5bd"),
	"rare": Color("4e9be8"),
	"epic": Color("ad65dc"),
	"legendary": Color("f39a3c"),
	"evolution": Color("e9b949")
}
var RARITY_NAMES := {
	"common": GameLocalization.text("普通"),
	"rare": GameLocalization.text("稀有"),
	"epic": GameLocalization.text("史诗"),
	"legendary": GameLocalization.text("传说"),
	"evolution": GameLocalization.text("进化")
}
const FALLBACK_CARD_ART := "res://assets_local/original/assets/card/cardimg_bag.png"

var manager: RewardManager
var backdrop: ColorRect
var cards_row: HBoxContainer
var reward_title: Label
var hint_label: Label
var selection_locked := false
var pause_gameplay := true


func setup(manager_ref: RewardManager) -> void:
	manager = manager_ref
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	manager.offer_opened.connect(_show_offer)
	manager.offer_updated.connect(_refresh_offer)
	manager.offer_closed.connect(_close_offer)


func _build_ui() -> void:
	backdrop = ColorRect.new()
	backdrop.color = Color(0.025, 0.035, 0.06, 0.94)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.add_child(center)

	var root_panel := PanelContainer.new()
	root_panel.custom_minimum_size = Vector2(1080, 570)
	center.add_child(root_panel)

	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 16)
	root_panel.add_child(root_box)

	reward_title = Label.new()
	reward_title.text = GameLocalization.text("战功节点达成：选择一项奖励")
	reward_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reward_title.add_theme_font_size_override("font_size", 30)
	reward_title.add_theme_color_override("font_color", Color("f1d88a"))
	root_box.add_child(reward_title)

	var subtitle := Label.new()
	subtitle.text = GameLocalization.text("点击卡片任意位置即可选择；每个位置可独立刷新一次")
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 16)
	root_box.add_child(subtitle)

	cards_row = HBoxContainer.new()
	cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cards_row.add_theme_constant_override("separation", 18)
	cards_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_box.add_child(cards_row)

	hint_label = Label.new()
	hint_label.text = GameLocalization.text("战斗已暂停")
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.add_theme_color_override("font_color", Color("9fb3c8"))
	root_box.add_child(hint_label)

	backdrop.hide()


func _show_offer(cards: Array, rerolled: Array, roles: Array) -> void:
	selection_locked = false
	backdrop.show()
	_refresh_offer(cards, rerolled, roles)
	if pause_gameplay:
		get_tree().paused = true


func _refresh_offer(cards: Array, rerolled: Array, roles: Array) -> void:
	for child in cards_row.get_children():
		cards_row.remove_child(child)
		child.queue_free()
	for slot in 3:
		cards_row.add_child(_make_card_panel(slot, cards[slot], bool(rerolled[slot]), str(roles[slot])))


func _make_card_panel(slot: int, card: Dictionary, was_rerolled: bool, role_name: String) -> Control:
	var slot_box := VBoxContainer.new()
	slot_box.name = "RewardSlot%d" % slot
	slot_box.add_theme_constant_override("separation", 4)
	slot_box.custom_minimum_size = Vector2(320, 440)

	var panel := PanelContainer.new()
	panel.name = "SelectableCard%d" % slot
	panel.custom_minimum_size = Vector2(320, 382)
	panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot_box.add_child(panel)
	var style := StyleBoxFlat.new()
	var rarity := str(card.get("rarity", "common"))
	style.bg_color = Color("172036")
	style.border_color = RARITY_COLORS.get(rarity, Color.WHITE)
	style.set_border_width_all(4)
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 16
	style.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", style)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)

	var role := Label.new()
	role.text = role_name
	role.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	role.add_theme_font_size_override("font_size", 17)
	role.add_theme_color_override("font_color", Color("aab9cc"))
	role.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(role)

	var title := Label.new()
	title.text = str(card.get("name", GameLocalization.text("未知奖励")))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", RARITY_COLORS.get(rarity, Color.WHITE))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(title)

	var rarity_label := Label.new()
	rarity_label.text = GameLocalization.text("%s · 当前等级 %d/%d") % [RARITY_NAMES.get(rarity, rarity), manager.get_owned_level(str(card.get("id", ""))), int(card.get("max_stacks", 1))]
	rarity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rarity_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(rarity_label)

	var art_path := str(card.get("art", ""))
	if art_path.is_empty() or not ResourceLoader.exists(art_path):
		art_path = FALLBACK_CARD_ART
	var art := TextureRect.new()
	art.name = "RewardArt"
	art.texture = load(art_path)
	art.custom_minimum_size = Vector2(0, 105)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(art)

	var description := Label.new()
	description.text = str(card.get("description", ""))
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	description.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	description.size_flags_vertical = Control.SIZE_EXPAND_FILL
	description.add_theme_font_size_override("font_size", 18)
	description.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(description)

	var tags := Label.new()
	tags.text = GameLocalization.text("标签：") + " / ".join(card.get("tags", []))
	tags.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tags.add_theme_color_override("font_color", Color("8fa1b6"))
	tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(tags)

	# A native Button handles Android multi-touch more reliably than waiting for
	# a ScreenTouch release on the containing Panel. Trigger on press so a lost
	# release event cannot leave the paused reward modal stuck on screen.
	var select_button := Button.new()
	select_button.name = "SelectableCardButton%d" % slot
	select_button.text = ""
	select_button.flat = true
	select_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	select_button.mouse_filter = Control.MOUSE_FILTER_STOP
	select_button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	select_button.pressed.connect(_choose_slot.bind(slot))
	panel.add_child(select_button)

	var reroll_button := Button.new()
	reroll_button.name = "RefreshButton%d" % slot
	reroll_button.text = ""
	reroll_button.tooltip_text = GameLocalization.text("本位置已经刷新过") if was_rerolled else GameLocalization.text("刷新本位置的奖励卡牌")
	reroll_button.icon = load("res://assets_local/ui_refresh.svg")
	reroll_button.add_theme_constant_override("icon_max_width", 48)
	reroll_button.expand_icon = true
	reroll_button.custom_minimum_size = Vector2(58, 58)
	reroll_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	reroll_button.disabled = was_rerolled
	reroll_button.pressed.connect(manager.reroll_slot.bind(slot))
	slot_box.add_child(reroll_button)
	return slot_box


func _on_card_gui_input(event: InputEvent, slot: int) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_choose_slot(slot)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch and not event.pressed:
		_choose_slot(slot)
		get_viewport().set_input_as_handled()


func _choose_slot(slot: int) -> void:
	if selection_locked or manager == null or not manager.active_offer:
		return
	selection_locked = true
	if not manager.choose_card(slot):
		selection_locked = false


func _close_offer(_card: Dictionary) -> void:
	backdrop.hide()
	if pause_gameplay:
		get_tree().paused = false
