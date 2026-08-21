class_name HomeMenu
extends CanvasLayer

const GameLocalization = preload("res://scripts/i18n/game_localization.gd")

signal single_player_requested
signal volume_changed(bus_name: String, value: float)
signal language_changed(locale: String)
signal exit_requested
signal network_match_requested(config: Dictionary, local_role: String)

const OriginalSpriteAnimatorScript = preload("res://scripts/visual/original_sprite_animator.gd")
const DEFAULT_ROOM_NAME := "Defence Hero Room"
const DEFAULT_HOST_NAME := "Player 1"
const DEFAULT_GUEST_NAME := "Player 2"

var lobby
var locale := "en"
var root_panel: Control
var subpage_backdrop: TextureRect
var title_hero_nodes: Array[Node2D] = []
var main_page: VBoxContainer
var multiplayer_page: VBoxContainer
var lobby_page: VBoxContainer
var settings_page: VBoxContainer
var room_list: VBoxContainer
var lobby_slots: VBoxContainer
var multiplayer_status: Label
var lobby_status: Label
var join_button: Button
var start_button: Button
var ready_button: Button
var hero_select: OptionButton
var bgm_slider: HSlider
var sfx_slider: HSlider
var language_select: OptionButton
var _selected_room: Dictionary = {}

var _text := {
	"en": {
		"single": "SINGLE PLAYER", "multi": "MULTIPLAYER", "settings": "SETTINGS", "exit": "EXIT GAME",
		"rooms": "MULTIPLAYER", "room_help": "LAN rooms · click to select, double-click to join",
		"no_rooms": "No rooms found on this network", "refresh": "Refresh", "create": "Create Room", "join": "Join Room", "back": "Back to Main Menu",
		"lobby": "MULTIPLAYER LOBBY",
		"slot1": "SLOT 1 · ALLIANCE", "slot2": "SLOT 2 · UNDEAD", "spectators": "Spectators",
		"hero": "Hero", "dark": "Dark Paladin", "archer": "Holy Archer", "ready": "Ready", "not_ready": "Cancel Ready",
		"start": "Start Match", "leave": "Leave Room", "waiting": "Waiting for player…",
		"bgm": "BGM Volume", "sfx": "SFX Volume", "language": "Language", "english": "English", "chinese": GameLocalization.text("中文")
	},
	"zh": {
		"single": GameLocalization.text("单人模式"), "multi": GameLocalization.text("多人模式"), "settings": GameLocalization.text("设置"), "exit": GameLocalization.text("退出游戏"),
		"rooms": GameLocalization.text("多人游戏"), "room_help": GameLocalization.text("同一网络内的在线房间（单击选择，双击进入）"),
		"no_rooms": GameLocalization.text("当前没有房间在线"), "refresh": GameLocalization.text("刷新"), "create": GameLocalization.text("创建房间"), "join": GameLocalization.text("加入房间"), "back": GameLocalization.text("返回主菜单"),
		"lobby": GameLocalization.text("多人游戏大厅"),
		"slot1": GameLocalization.text("1号位 · 联盟"), "slot2": GameLocalization.text("2号位 · 亡灵"), "spectators": GameLocalization.text("观战人数"),
		"hero": GameLocalization.text("英雄"), "dark": GameLocalization.text("黑暗骑士"), "archer": GameLocalization.text("神圣弓手"), "ready": GameLocalization.text("确认英雄"), "not_ready": GameLocalization.text("取消确认"),
		"start": GameLocalization.text("开始对局"), "leave": GameLocalization.text("离开房间"), "waiting": GameLocalization.text("等待玩家加入……"),
		"bgm": GameLocalization.text("BGM音量"), "sfx": GameLocalization.text("音效音量"), "language": GameLocalization.text("语言"), "english": "English", "chinese": GameLocalization.text("中文")
	}
}


func setup(lobby_ref, initial_locale: String, bgm_value: float, sfx_value: float) -> void:
	lobby = lobby_ref
	locale = initial_locale if initial_locale in ["en", "zh"] else "en"
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 200
	_build_ui()
	bgm_slider.set_value_no_signal(bgm_value)
	sfx_slider.set_value_no_signal(sfx_value)
	language_select.select(0 if locale == "en" else 1)
	lobby.rooms_changed.connect(_rebuild_room_list)
	lobby.lobby_changed.connect(_refresh_lobby)
	lobby.connection_message.connect(_set_network_status)
	lobby.match_started.connect(func(config: Dictionary, role: String): network_match_requested.emit(config, role))
	_show_page(main_page)


func show_home() -> void:
	visible = true
	_show_page(main_page)


func show_lobby() -> void:
	visible = true
	_show_page(lobby_page)
	_refresh_lobby(lobby.room_state)


func _build_ui() -> void:
	root_panel = Control.new()
	root_panel.name = "HomeMenuRoot"
	root_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root_panel)
	var backdrop := ColorRect.new()
	backdrop.color = Color("070a0d")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_panel.add_child(backdrop)
	var hall := TextureRect.new()
	hall.texture = load("res://assets_local/original/assets/title/title_bg_2.png")
	hall.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hall.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hall.stretch_mode = TextureRect.STRETCH_SCALE
	hall.modulate = Color(0.72, 0.72, 0.72, 1.0)
	hall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(hall)
	_add_title_hero(backdrop, "dark_paladin", Vector2(175, 630), 0.72, false)
	_add_title_hero(backdrop, "holy_archer", Vector2(1100, 630), 0.72, true)
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.012, 0.018, 0.24)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(shade)
	var logo := TextureRect.new()
	logo.texture = load("res://assets_local/original/assets/title/title_logo.png")
	logo.position = Vector2(390, 40)
	logo.size = Vector2(500, 180)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(logo)

	# Original APK hall used by hero/world-map screens. Sub-pages reveal this
	# layer while the main menu keeps the title-screen composition.
	subpage_backdrop = TextureRect.new()
	subpage_backdrop.name = "OriginalHallBackdrop"
	subpage_backdrop.texture = load("res://assets_local/original/assets/wm/heroui_bg.png")
	subpage_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	subpage_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	subpage_backdrop.stretch_mode = TextureRect.STRETCH_SCALE
	subpage_backdrop.modulate = Color(0.64, 0.64, 0.64, 1.0)
	subpage_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subpage_backdrop.visible = false
	root_panel.add_child(subpage_backdrop)
	var subpage_shade := ColorRect.new()
	subpage_shade.color = Color(0.01, 0.02, 0.018, 0.44)
	subpage_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	subpage_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subpage_backdrop.add_child(subpage_shade)

	main_page = VBoxContainer.new()
	main_page.name = "MainMenuPage"
	main_page.position = Vector2(435, 270)
	main_page.size = Vector2(410, 360)
	main_page.add_theme_constant_override("separation", 16)
	root_panel.add_child(main_page)
	_add_menu_button(main_page, "SinglePlayerButton", _tr("single"), _open_single_player, "res://assets_local/original/assets/title/mainicon_play.png")
	_add_menu_button(main_page, "MultiplayerButton", _tr("multi"), _open_multiplayer, "res://assets_local/original/assets/wm/heroui_icon_1.png")
	_add_menu_button(main_page, "HomeSettingsButton", _tr("settings"), _open_home_settings, "res://assets_local/original/assets/title/main_soundicon.png")
	_add_menu_button(main_page, "ExitGameButton", _tr("exit"), func(): exit_requested.emit(), "res://assets_local/original/assets/title/save_delete.png")

	_build_multiplayer_page()
	_build_lobby_page()
	_build_settings_page()


func _add_title_hero(parent: Control, hero_id: String, position_value: Vector2, scale_value: float, facing_right: bool) -> void:
	var prefix := "title_darkpaladin" if hero_id == "dark_paladin" else "title_holyarcher"
	var animator := OriginalSpriteAnimatorScript.new()
	animator.position = position_value
	if animator.setup(
		"res://assets_local/original/assets/title/%s.png" % prefix,
		"res://assets_local/original/assets/title/%s.sprite.json" % prefix,
		scale_value,
		"stand"
	):
		animator.set_facing_right(facing_right)
		parent.add_child(animator)
		title_hero_nodes.append(animator)
	else:
		animator.queue_free()


func _build_multiplayer_page() -> void:
	multiplayer_page = _make_page("MultiplayerBrowserPage", Vector2(170, 62), Vector2(940, 610))
	_add_page_title(multiplayer_page, _tr("rooms"))
	var help := Label.new()
	help.name = "RoomHelpLabel"
	help.text = _tr("room_help")
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.add_theme_font_size_override("font_size", 18)
	multiplayer_page.add_child(help)
	var room_panel := PanelContainer.new()
	room_panel.custom_minimum_size = Vector2(0, 300)
	room_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.02, 0.07, 0.06, 0.88), Color("d9ad4a"), 2))
	multiplayer_page.add_child(room_panel)
	room_list = VBoxContainer.new()
	room_list.name = "RoomList"
	room_list.add_theme_constant_override("separation", 5)
	room_panel.add_child(room_list)
	multiplayer_status = Label.new()
	multiplayer_status.name = "MultiplayerStatus"
	multiplayer_status.text = _tr("no_rooms")
	multiplayer_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	multiplayer_status.add_theme_font_size_override("font_size", 17)
	multiplayer_page.add_child(multiplayer_status)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	multiplayer_page.add_child(actions)
	var refresh := _wide_button("RefreshRoomsButton", _tr("refresh"), func(): lobby.refresh_rooms())
	actions.add_child(refresh)
	join_button = _wide_button("JoinRoomButton", _tr("join"), _join_selected_room)
	join_button.disabled = true
	actions.add_child(join_button)
	var create := _wide_button("CreateRoomButton", _tr("create"), _create_room)
	actions.add_child(create)
	_add_original_close_button(multiplayer_page, "MultiplayerCloseButton", _tr("back"), func(): _show_page(main_page))
	_rebuild_room_list([])


func _build_lobby_page() -> void:
	lobby_page = _make_page("LobbyPage", Vector2(210, 55), Vector2(860, 620))
	_add_page_title(lobby_page, _tr("lobby"))
	lobby_status = Label.new()
	lobby_status.name = "LobbyConnectionLabel"
	lobby_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lobby_status.add_theme_font_size_override("font_size", 18)
	lobby_page.add_child(lobby_status)
	lobby_slots = VBoxContainer.new()
	lobby_slots.name = "LobbySlots"
	lobby_slots.add_theme_constant_override("separation", 10)
	lobby_page.add_child(lobby_slots)
	var local_controls := HBoxContainer.new()
	local_controls.add_theme_constant_override("separation", 12)
	lobby_page.add_child(local_controls)
	var hero_label := Label.new()
	hero_label.text = _tr("hero")
	hero_label.custom_minimum_size = Vector2(100, 44)
	hero_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	local_controls.add_child(hero_label)
	hero_select = OptionButton.new()
	hero_select.name = "LobbyHeroSelect"
	hero_select.add_item(_tr("dark"), 0)
	hero_select.add_item(_tr("archer"), 1)
	_configure_touch_option_button(hero_select)
	hero_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_select.item_selected.connect(func(index: int): lobby.set_local_hero("dark_paladin" if index == 0 else "holy_archer"))
	local_controls.add_child(hero_select)
	ready_button = _wide_button("LobbyReadyButton", _tr("ready"), _toggle_ready)
	local_controls.add_child(ready_button)
	start_button = _wide_button("StartNetworkMatchButton", _tr("start"), func(): lobby.start_match())
	lobby_page.add_child(start_button)
	_add_original_close_button(lobby_page, "LeaveLobbyButton", _tr("leave"), _leave_room)


func _build_settings_page() -> void:
	settings_page = _make_page("HomeSettingsPage", Vector2(365, 145), Vector2(550, 470))
	_add_page_title(settings_page, _tr("settings"))
	bgm_slider = _add_volume_row(settings_page, "HomeBGMVolume", _tr("bgm"), "BGM")
	sfx_slider = _add_volume_row(settings_page, "HomeSFXVolume", _tr("sfx"), "SFX")
	var language_row := HBoxContainer.new()
	settings_page.add_child(language_row)
	var language_label := Label.new()
	language_label.text = _tr("language")
	language_label.custom_minimum_size = Vector2(170, 48)
	language_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	language_row.add_child(language_label)
	language_select = OptionButton.new()
	language_select.name = "LanguageSelect"
	language_select.add_item(_tr("english"), 0)
	language_select.add_item(_tr("chinese"), 1)
	_configure_touch_option_button(language_select)
	language_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	language_select.item_selected.connect(_on_language_selected)
	language_row.add_child(language_select)
	_add_menu_button(settings_page, "SettingsExitButton", _tr("exit"), func(): exit_requested.emit())
	_add_original_close_button(settings_page, "SettingsCloseButton", _tr("back"), func(): _show_page(main_page))


func _make_page(node_name: String, position_value: Vector2, size_value: Vector2) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.name = node_name + "Panel"
	panel.position = position_value
	panel.size = size_value
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.015, 0.12, 0.095, 0.94), Color("d9ad4a"), 3))
	root_panel.add_child(panel)
	var page := VBoxContainer.new()
	page.name = node_name
	page.add_theme_constant_override("separation", 12)
	panel.add_child(page)
	page.set_meta("panel", panel)
	return page


func _add_page_title(parent: VBoxContainer, text_value: String) -> void:
	var label := Label.new()
	label.text = text_value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 34)
	label.add_theme_color_override("font_color", Color("ffd46a"))
	parent.add_child(label)


func _add_original_close_button(page: VBoxContainer, node_name: String, tooltip: String, action: Callable) -> Button:
	var panel := page.get_meta("panel") as PanelContainer
	var overlay := Control.new()
	overlay.name = node_name + "Overlay"
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(overlay)
	var button := Button.new()
	button.name = node_name
	button.text = ""
	button.tooltip_text = tooltip
	button.position = Vector2(panel.size.x - 70.0, 10.0)
	button.size = Vector2(58, 56)
	button.icon = load("res://assets_local/original/assets/wm/skillup_cancel.png")
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 50)
	button.flat = true
	button.pressed.connect(action)
	overlay.add_child(button)
	return button


func _add_menu_button(parent: VBoxContainer, node_name: String, text_value: String, action: Callable, icon_path := "") -> Button:
	var button := _wide_button(node_name, text_value, action)
	button.custom_minimum_size.y = 62
	button.add_theme_font_size_override("font_size", 22)
	if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
		button.icon = load(icon_path)
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 46)
	parent.add_child(button)
	return button


func _wide_button(node_name: String, text_value: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text_value
	button.custom_minimum_size = Vector2(0, 48)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 18)
	button.add_theme_color_override("font_color", Color("f5e9c4"))
	button.add_theme_color_override("font_hover_color", Color("fff0a3"))
	button.add_theme_stylebox_override("normal", _panel_style(Color(0.025, 0.035, 0.034, 0.96), Color("756746"), 1))
	button.add_theme_stylebox_override("hover", _panel_style(Color(0.075, 0.065, 0.04, 0.98), Color("e3b853"), 2))
	button.add_theme_stylebox_override("pressed", _panel_style(Color(0.015, 0.02, 0.02, 0.98), Color("b48c39"), 2))
	button.pressed.connect(action)
	return button


func _add_volume_row(parent: VBoxContainer, node_name: String, label_text: String, bus_name: String) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(170, 48)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)
	var slider := HSlider.new()
	slider.name = node_name
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 1
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(value: float): volume_changed.emit(bus_name, value))
	row.add_child(slider)
	return slider


func _panel_style(background: Color, border: Color, width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(10)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	return style


func _show_page(page: Control) -> void:
	for candidate in [main_page, multiplayer_page, lobby_page, settings_page]:
		if candidate != null:
			(candidate.get_meta("panel", candidate) as CanvasItem).visible = candidate == page
	if subpage_backdrop != null:
		subpage_backdrop.visible = page != main_page
	for title_hero in title_hero_nodes:
		if is_instance_valid(title_hero):
			title_hero.visible = page == main_page
	if page == multiplayer_page:
		lobby.refresh_rooms()


func _open_single_player() -> void:
	visible = false
	single_player_requested.emit()


func _open_multiplayer() -> void:
	_show_page(multiplayer_page)


func _open_home_settings() -> void:
	_show_page(settings_page)


func _create_room() -> void:
	if lobby.create_room(DEFAULT_ROOM_NAME, DEFAULT_HOST_NAME) == OK:
		_show_page(lobby_page)


func _join_selected_room() -> void:
	var address := str(_selected_room.get("address", ""))
	if address.is_empty():
		return
	if lobby.join_room(address, DEFAULT_GUEST_NAME) == OK:
		_show_page(lobby_page)


func _leave_room() -> void:
	lobby.leave_lobby()
	_show_page(multiplayer_page)


func _toggle_ready() -> void:
	lobby.set_local_ready(not lobby.local_ready)


func _rebuild_room_list(rooms: Array) -> void:
	if room_list == null:
		return
	for child in room_list.get_children():
		child.queue_free()
	_selected_room.clear()
	join_button.disabled = true
	if rooms.is_empty():
		var empty := Label.new()
		empty.text = _tr("no_rooms")
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty.custom_minimum_size.y = 250
		empty.add_theme_color_override("font_color", Color("94a69f"))
		room_list.add_child(empty)
		return
	for room_value in rooms:
		var room: Dictionary = room_value
		var button := Button.new()
		button.text = "%s\n%s:%d　　%d/2　　%s %d" % [room.get("room_name", "LAN Room"), room.get("address", ""), int(room.get("port", 8910)), int(room.get("connected_players", 0)), _tr("spectators"), int(room.get("spectators", 0))]
		button.custom_minimum_size.y = 64
		button.pressed.connect(func():
			_selected_room = room
			join_button.disabled = false
		)
		button.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.double_click:
				_selected_room = room
				_join_selected_room()
		)
		room_list.add_child(button)


func _refresh_lobby(state: Dictionary) -> void:
	if state.is_empty() or lobby_slots == null:
		return
	for child in lobby_slots.get_children():
		child.queue_free()
	for slot_id in ["1", "2"]:
		var slot: Dictionary = state.get("slots", {}).get(slot_id, {})
		lobby_slots.add_child(_make_lobby_slot(slot_id, slot))
	var spectator_label := Label.new()
	spectator_label.text = "%s：%d" % [_tr("spectators"), state.get("spectators", []).size()]
	spectator_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lobby_slots.add_child(spectator_label)
	var local_is_player: bool = str(lobby.local_role) in ["slot1", "slot2"]
	hero_select.disabled = not local_is_player
	ready_button.disabled = not local_is_player
	ready_button.text = _tr("not_ready") if lobby.local_ready else _tr("ready")
	hero_select.select(1 if lobby.local_hero_id == "holy_archer" else 0)
	start_button.visible = lobby.is_hosting
	start_button.disabled = not lobby.can_host_start()


func _make_lobby_slot(slot_id: String, slot: Dictionary) -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, 112)
	var faction_color := Color("d5bc79") if slot_id == "1" else Color("a6b6d9")
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.018, 0.035, 0.035, 0.94), faction_color, 2))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)
	var castle_holder := Control.new()
	castle_holder.custom_minimum_size = Vector2(126, 88)
	castle_holder.clip_contents = true
	row.add_child(castle_holder)
	var castle_id := "humantower2" if slot_id == "1" else "undeadtower2"
	var castle := OriginalSpriteAnimatorScript.new()
	castle.position = Vector2(62, 82)
	if castle.setup(
		"res://assets_local/original/assets/obj/%s.png" % castle_id,
		"res://assets_local/original/assets/obj/%s.sprite.json" % castle_id,
		0.28,
		"stand1_0"
	):
		castle.set_facing_right(slot_id == "1")
		castle_holder.add_child(castle)
	else:
		castle.queue_free()
	var text_box := VBoxContainer.new()
	text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text_box)
	var faction := Label.new()
	faction.text = _tr("slot1") if slot_id == "1" else _tr("slot2")
	faction.add_theme_font_size_override("font_size", 21)
	faction.add_theme_color_override("font_color", faction_color)
	text_box.add_child(faction)
	var player := Label.new()
	player.text = str(slot.get("name", _tr("waiting")))
	player.add_theme_font_size_override("font_size", 18)
	text_box.add_child(player)
	var hero_id := str(slot.get("hero_id", "dark_paladin"))
	var hero_strip := TextureRect.new()
	hero_strip.texture = load("res://assets_local/original/assets/title/save_holyarcher.png" if hero_id == "holy_archer" else "res://assets_local/original/assets/title/save_darkpaladin.png")
	hero_strip.custom_minimum_size = Vector2(287, 42)
	hero_strip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero_strip.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hero_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(hero_strip)
	var ready := Label.new()
	ready.custom_minimum_size = Vector2(92, 70)
	ready.text = "✓ READY" if bool(slot.get("ready", false)) else "…"
	ready.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ready.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ready.add_theme_font_size_override("font_size", 18)
	ready.add_theme_color_override("font_color", Color("79dc9d") if bool(slot.get("ready", false)) else Color("a7aaa8"))
	row.add_child(ready)
	return panel


func _set_network_status(text_value: String) -> void:
	if multiplayer_status != null:
		multiplayer_status.text = text_value
	if lobby_status != null:
		lobby_status.text = text_value


func _on_language_selected(index: int) -> void:
	var selected_locale := "en" if index == 0 else "zh"
	if selected_locale == locale:
		return
	language_changed.emit(selected_locale)


func _configure_touch_option_button(button: OptionButton) -> void:
	button.custom_minimum_size.y = 64.0
	button.add_theme_font_size_override("font_size", 22)
	var popup := button.get_popup()
	popup.min_size = Vector2i(280, 132)
	popup.add_theme_font_size_override("font_size", 24)
	popup.add_theme_constant_override("v_separation", 18)
	popup.add_theme_constant_override("item_start_padding", 22)
	popup.add_theme_constant_override("item_end_padding", 22)


func _tr(key: String) -> String:
	return str(_text.get(locale, _text["en"]).get(key, key))
