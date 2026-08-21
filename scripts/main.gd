extends Node2D

const GameLocalization = preload("res://scripts/i18n/game_localization.gd")

const BattleControllerScript = preload("res://scripts/combat/battle_controller.gd")
const RewardManagerScript = preload("res://scripts/roguelike/reward_manager.gd")
const RewardOverlayScript = preload("res://scripts/ui/reward_overlay.gd")
const MetaProgressionScript = preload("res://scripts/meta/meta_progression.gd")
const MetaOverlayScript = preload("res://scripts/ui/meta_overlay.gd")
const OriginalSpriteAnimatorScript = preload("res://scripts/visual/original_sprite_animator.gd")
const LanLobbyScript = preload("res://scripts/network/lan_lobby.gd")
const NetworkBattleSyncScript = preload("res://scripts/network/network_battle_sync.gd")
const HomeMenuScript = preload("res://scripts/ui/home_menu.gd")
const BattleResultOverlayScript = preload("res://scripts/ui/battle_result_overlay.gd")
const SETTINGS_PATH := "user://settings.cfg"

var battle: BattleController
var rewards: RewardManager
var overlay: RewardOverlay
var meta_progression: MetaProgression
var meta_overlay: MetaOverlay
var lan_lobby
var network_sync
var home_menu
var result_overlay
var hud_layer: CanvasLayer

var supply_label: Label
var population_label: Label
var kill_label: Label
var gold_label: Label
var gem_label: Label
var hero_respawn_holder: Control
var hero_respawn_progress: TextureProgressBar
var mobilization_holder: Control
var mobilization_progress: TextureProgressBar
var market_button: Button
var score_label: Label
var progress_bar: ProgressBar
var message_label: Label
var unit_controls: HBoxContainer
var unit_scroll: ScrollContainer
var unit_buttons: Dictionary = {}
var buff_controls: HBoxContainer
var buff_scroll: ScrollContainer
var buff_buttons: Dictionary = {}
var buff_detail_panel: PanelContainer
var buff_detail_label: Label
var settings_backdrop: ColorRect
var bgm_volume_slider: HSlider
var sfx_volume_slider: HSlider
var skill_bar: HBoxContainer
var skill_buttons: Dictionary = {}
var _message_tween: Tween
var bgm_player: AudioStreamPlayer
var _boss_music_active := false
var _current_bgm_path := ""
var _bgm_context := "title"
var _battle_playlist: Array[String] = []
var _battle_track_index := 0
var _unit_drag_pressed := false
var _unit_drag_consumed := false
var _unit_drag_start_mouse_x := 0.0
var _unit_drag_start_scroll := 0
var _buff_drag_pressed := false
var _buff_drag_consumed := false
var _buff_drag_start_mouse_x := 0.0
var _buff_drag_start_scroll := 0
var _respawn_icon_hero_id := ""
var _active_buff_id := ""
var ui_language := "en"
var saved_bgm_volume := 100.0
var saved_sfx_volume := 100.0
var network_match_config: Dictionary = {}
var network_local_role := "offline"


func _ready() -> void:
	_setup_bgm()
	_load_user_settings()
	battle = BattleControllerScript.new()
	battle.name = "BattleController"
	add_child(battle)

	rewards = RewardManagerScript.new()
	rewards.name = "RewardManager"
	add_child(rewards)
	rewards.setup(battle)

	_build_hud()
	overlay = RewardOverlayScript.new()
	overlay.name = "RewardOverlay"
	add_child(overlay)
	overlay.setup(rewards)
	meta_progression = MetaProgressionScript.new()
	meta_progression.name = "MetaProgression"
	add_child(meta_progression)
	meta_progression.setup(battle)
	meta_progression.set_reward_manager(rewards)
	meta_overlay = MetaOverlayScript.new()
	meta_overlay.name = "MetaOverlay"
	add_child(meta_overlay)
	meta_overlay.setup(meta_progression)

	battle.score_earned.connect(rewards.add_score)
	battle.stats_changed.connect(_on_stats_changed)
	battle.battle_message.connect(_show_message)
	battle.battle_finished.connect(_on_battle_finished)
	battle.kill_milestone_reached.connect(_on_kill_milestone_reached)
	rewards.progress_changed.connect(_on_progress_changed)
	meta_progression.message.connect(_show_message)
	battle.boss_started.connect(_on_boss_started)
	battle.boss_ended.connect(_on_boss_ended)
	rewards.offer_opened.connect(func(_cards, _rerolled, _roles): _play_bgm("res://assets_local/original/assets/sound/Bonus.ogg", "reward"))
	rewards.offer_closed.connect(func(_card): _restore_battle_bgm())
	rewards.offer_closed.connect(func(_card): _rebuild_buff_buttons())
	meta_progression.changed.connect(_rebuild_buff_buttons)
	meta_overlay.opened.connect(func(_tab): _play_bgm("res://assets_local/original/assets/sound/Worldmap.ogg", "menu"))
	meta_overlay.closed.connect(_restore_battle_bgm)
	lan_lobby = LanLobbyScript.new()
	lan_lobby.name = "LanLobby"
	add_child(lan_lobby)
	network_sync = NetworkBattleSyncScript.new()
	network_sync.name = "NetworkBattleSync"
	add_child(network_sync)
	network_sync.setup(battle, lan_lobby)
	network_sync.synchronization_message.connect(_show_message)
	home_menu = HomeMenuScript.new()
	home_menu.name = "HomeMenu"
	add_child(home_menu)
	home_menu.setup(lan_lobby, ui_language, saved_bgm_volume, saved_sfx_volume)
	home_menu.single_player_requested.connect(_start_single_player)
	home_menu.volume_changed.connect(_set_bus_volume)
	home_menu.language_changed.connect(_set_language)
	home_menu.exit_requested.connect(func(): get_tree().quit())
	home_menu.network_match_requested.connect(_on_network_match_requested)
	result_overlay = BattleResultOverlayScript.new()
	result_overlay.name = "BattleResultOverlay"
	add_child(result_overlay)
	result_overlay.confirmed.connect(_return_from_result)
	_on_progress_changed(rewards.score, rewards.next_threshold, rewards.reward_index)
	_play_bgm("res://assets_local/original/assets/sound/Title.ogg", "title")
	battle.hide()
	hud_layer.hide()
	get_tree().paused = true


func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.name = "HUD"
	add_child(hud_layer)
	var hud := hud_layer

	var top_bar := ColorRect.new()
	top_bar.color = Color(0.025, 0.04, 0.075, 0.92)
	top_bar.position = Vector2(0, 0)
	top_bar.size = Vector2(1280, 70)
	hud.add_child(top_bar)

	var counters := HBoxContainer.new()
	counters.position = Vector2(16, 11)
	counters.size = Vector2(700, 48)
	counters.add_theme_constant_override("separation", 12)
	top_bar.add_child(counters)
	supply_label = _add_hud_counter(counters, "res://assets_local/original/assets/card/cardicon_mana.png", GameLocalization.text("补给"), 76)
	population_label = _add_hud_counter(counters, "res://assets_local/original/assets/ui/battleui_maxunit.png", GameLocalization.text("人口"), 88)
	kill_label = _add_hud_counter(counters, "res://assets_local/original/assets/achieve/07.Killer.png", GameLocalization.text("击杀"), 58)
	gold_label = _add_hud_counter(counters, "res://assets_local/original/assets/card/cardicon_gold.png", GameLocalization.text("金币"), 70)
	gem_label = _add_hud_counter(counters, "res://assets_local/original/assets/card/cardicon_gem_blue.png", GameLocalization.text("宝石"), 54)
	_build_mobilization_indicator(counters)
	_build_hero_respawn_indicator(counters)

	score_label = Label.new()
	score_label.text = GameLocalization.text("战功")
	score_label.position = Vector2(748, 20)
	score_label.size = Vector2(54, 30)
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_label.add_theme_font_size_override("font_size", 17)
	score_label.add_theme_color_override("font_color", Color("f1d88a"))
	top_bar.add_child(score_label)

	progress_bar = ProgressBar.new()
	progress_bar.position = Vector2(806, 19)
	progress_bar.size = Vector2(320, 30)
	progress_bar.show_percentage = false
	top_bar.add_child(progress_bar)
	market_button = Button.new()
	market_button.name = "MarketButton"
	market_button.text = ""
	market_button.tooltip_text = GameLocalization.text("商店、黑市与锻造")
	market_button.position = Vector2(1144, 9)
	market_button.size = Vector2(52, 50)
	market_button.icon = load("res://assets_local/original/assets/wm/shopico_buy.png")
	market_button.add_theme_constant_override("icon_max_width", 42)
	market_button.expand_icon = true
	market_button.pressed.connect(func(): meta_overlay.open())
	top_bar.add_child(market_button)
	var settings_button := Button.new()
	settings_button.name = "SettingsButton"
	settings_button.text = "⚙"
	settings_button.tooltip_text = GameLocalization.text("设置")
	settings_button.position = Vector2(1206, 9)
	settings_button.size = Vector2(56, 50)
	settings_button.add_theme_font_size_override("font_size", 32)
	settings_button.pressed.connect(_open_settings)
	top_bar.add_child(settings_button)

	message_label = Label.new()
	message_label.position = Vector2(390, 80)
	message_label.size = Vector2(500, 38)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.add_theme_font_size_override("font_size", 21)
	message_label.add_theme_color_override("font_color", Color("ffe69a"))
	message_label.modulate.a = 0.0
	hud.add_child(message_label)

	var bottom_panel := PanelContainer.new()
	bottom_panel.position = Vector2(12, 542)
	bottom_panel.size = Vector2(1256, 166)
	hud.add_child(bottom_panel)
	var bottom_box := VBoxContainer.new()
	bottom_box.add_theme_constant_override("separation", 4)
	bottom_panel.add_child(bottom_box)

	unit_controls = HBoxContainer.new()
	unit_controls.alignment = BoxContainer.ALIGNMENT_CENTER
	unit_controls.add_theme_constant_override("separation", 8)
	unit_scroll = ScrollContainer.new()
	unit_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	unit_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	unit_scroll.custom_minimum_size = Vector2(1236, 88)
	unit_scroll.gui_input.connect(_on_unit_scroll_gui_input)
	bottom_box.add_child(unit_scroll)
	unit_scroll.add_child(unit_controls)
	var horizontal_bar := unit_scroll.get_h_scroll_bar()
	horizontal_bar.modulate.a = 0.0
	horizontal_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	horizontal_bar.custom_minimum_size.y = 0.0
	_rebuild_unit_buttons()

	buff_controls = HBoxContainer.new()
	buff_controls.alignment = BoxContainer.ALIGNMENT_BEGIN
	buff_controls.add_theme_constant_override("separation", 12)
	buff_scroll = ScrollContainer.new()
	buff_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	buff_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	buff_scroll.custom_minimum_size = Vector2(1236, 54)
	buff_scroll.gui_input.connect(_on_buff_scroll_gui_input)
	bottom_box.add_child(buff_scroll)
	buff_scroll.add_child(buff_controls)
	var buff_horizontal_bar := buff_scroll.get_h_scroll_bar()
	buff_horizontal_bar.modulate.a = 0.0
	buff_horizontal_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	buff_horizontal_bar.custom_minimum_size.y = 0.0
	_rebuild_buff_buttons()

	buff_detail_panel = PanelContainer.new()
	buff_detail_panel.position = Vector2(12, 452)
	buff_detail_panel.size = Vector2(1256, 44)
	buff_detail_panel.hide()
	hud.add_child(buff_detail_panel)
	buff_detail_label = Label.new()
	buff_detail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	buff_detail_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	buff_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	buff_detail_label.add_theme_font_size_override("font_size", 15)
	buff_detail_panel.add_child(buff_detail_label)

	skill_bar = HBoxContainer.new()
	skill_bar.position = Vector2(24, 500)
	skill_bar.size = Vector2(920, 42)
	skill_bar.add_theme_constant_override("separation", 8)
	hud.add_child(skill_bar)
	_build_settings_popup(hud)


func _build_mobilization_indicator(counters: HBoxContainer) -> void:
	mobilization_holder = Control.new()
	mobilization_holder.name = "MobilizationIndicator"
	mobilization_holder.custom_minimum_size = Vector2(30, 30)
	mobilization_holder.tooltip_text = GameLocalization.text("全员动员召唤冷却")
	counters.add_child(mobilization_holder)
	mobilization_progress = TextureProgressBar.new()
	mobilization_progress.name = "MobilizationProgress"
	mobilization_progress.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mobilization_progress.fill_mode = TextureProgressBar.FILL_CLOCKWISE
	mobilization_progress.min_value = 0.0
	mobilization_progress.max_value = 100.0
	mobilization_progress.value = 0.0
	mobilization_progress.tint_under = Color(0.12, 0.16, 0.14, 0.78)
	mobilization_progress.tint_progress = Color.WHITE
	mobilization_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var summon_icon_path := "res://assets_local/original/assets/ui/castleupgrade_icon_human_volunteer.png"
	if ResourceLoader.exists(summon_icon_path):
		var summon_icon: Texture2D = load(summon_icon_path)
		mobilization_progress.texture_under = summon_icon
		mobilization_progress.texture_progress = summon_icon
	mobilization_holder.add_child(mobilization_progress)
	mobilization_holder.hide()


func _build_hero_respawn_indicator(counters: HBoxContainer) -> void:
	hero_respawn_holder = Control.new()
	hero_respawn_holder.name = "HeroRespawnIndicator"
	hero_respawn_holder.custom_minimum_size = Vector2(48, 48)
	hero_respawn_holder.tooltip_text = GameLocalization.text("英雄复活冷却")
	counters.add_child(hero_respawn_holder)
	hero_respawn_progress = TextureProgressBar.new()
	hero_respawn_progress.name = "HeroRespawnProgress"
	hero_respawn_progress.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hero_respawn_progress.fill_mode = TextureProgressBar.FILL_CLOCKWISE
	hero_respawn_progress.min_value = 0.0
	hero_respawn_progress.max_value = 100.0
	hero_respawn_progress.value = 0.0
	hero_respawn_progress.tint_under = Color(0.18, 0.20, 0.24, 0.78)
	hero_respawn_progress.tint_progress = Color.WHITE
	hero_respawn_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_respawn_holder.add_child(hero_respawn_progress)
	hero_respawn_holder.hide()


func _hero_portrait_texture(hero_id: String) -> AtlasTexture:
	var path := "res://assets_local/original/assets/title/save_holyarcher.png" if hero_id == "holy_archer" else "res://assets_local/original/assets/title/save_darkpaladin.png"
	if not ResourceLoader.exists(path):
		return null
	var portrait := AtlasTexture.new()
	portrait.atlas = load(path)
	portrait.region = Rect2(0, 0, 82, 42)
	return portrait


func _update_hero_respawn_indicator(snapshot: Dictionary) -> void:
	var remaining := float(snapshot.get("hero_respawn", 0.0))
	if remaining <= 0.0 or bool(snapshot.get("hero_alive", true)):
		hero_respawn_holder.hide()
		return
	var hero_id := str(snapshot.get("selected_hero_id", "dark_paladin"))
	if hero_id != _respawn_icon_hero_id:
		_respawn_icon_hero_id = hero_id
		var portrait := _hero_portrait_texture(hero_id)
		hero_respawn_progress.texture_under = portrait
		hero_respawn_progress.texture_progress = portrait
	var total := maxf(0.1, float(snapshot.get("hero_respawn_total", 30.0)))
	hero_respawn_progress.value = clampf((total - remaining) / total * 100.0, 0.0, 100.0)
	hero_respawn_holder.tooltip_text = GameLocalization.text("英雄将在 %.1f 秒后复活") % remaining
	hero_respawn_holder.show()


func _update_mobilization_indicator(snapshot: Dictionary) -> void:
	var stage := int(snapshot.get("mobilization_stage", 0))
	if stage <= 0:
		mobilization_holder.hide()
		return
	var remaining := float(snapshot.get("mobilization_remaining", 30.0))
	var total := maxf(0.1, float(snapshot.get("mobilization_total", 30.0)))
	mobilization_progress.value = clampf((total - remaining) / total * 100.0, 0.0, 100.0)
	mobilization_holder.tooltip_text = GameLocalization.text("全员动员 %d/3：%.1f 秒后自动召唤") % [stage, remaining]
	mobilization_holder.show()


func _build_settings_popup(hud: CanvasLayer) -> void:
	settings_backdrop = ColorRect.new()
	settings_backdrop.name = "SettingsPopup"
	settings_backdrop.color = Color(0.01, 0.015, 0.025, 0.78)
	settings_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	settings_backdrop.process_mode = Node.PROCESS_MODE_ALWAYS
	hud.add_child(settings_backdrop)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_backdrop.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(500, 330)
	center.add_child(panel)
	var original_frame := TextureRect.new()
	original_frame.texture = load("res://assets_local/original/assets/wm/worldmap_popup.png")
	original_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	original_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	original_frame.stretch_mode = TextureRect.STRETCH_SCALE
	original_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(original_frame)
	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 18)
	panel.add_child(root_box)
	var header := HBoxContainer.new()
	root_box.add_child(header)
	var title := Label.new()
	title.text = GameLocalization.text("设置")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	header.add_child(title)
	var close_button := Button.new()
	close_button.name = "SettingsCloseButton"
	close_button.text = ""
	close_button.tooltip_text = GameLocalization.text("关闭")
	close_button.custom_minimum_size = Vector2(58, 54)
	close_button.icon = load("res://assets_local/original/assets/wm/skillup_cancel.png")
	close_button.expand_icon = true
	close_button.add_theme_constant_override("icon_max_width", 48)
	close_button.flat = true
	close_button.pressed.connect(_close_settings)
	header.add_child(close_button)
	bgm_volume_slider = _add_volume_setting(root_box, GameLocalization.text("BGM 音量"), "BGM")
	sfx_volume_slider = _add_volume_setting(root_box, GameLocalization.text("音效音量"), "SFX")
	bgm_volume_slider.set_value_no_signal(saved_bgm_volume)
	sfx_volume_slider.set_value_no_signal(saved_sfx_volume)
	var home_button := Button.new()
	home_button.name = "ReturnHomeButton"
	home_button.text = GameLocalization.text("返回首页（退出本局）")
	home_button.custom_minimum_size = Vector2(0, 52)
	home_button.add_theme_font_size_override("font_size", 20)
	home_button.pressed.connect(_return_to_home)
	root_box.add_child(home_button)
	settings_backdrop.hide()


func _add_volume_setting(parent: VBoxContainer, label_text: String, bus_name: String) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	parent.add_child(row)
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(112, 38)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 18)
	row.add_child(label)
	var slider := HSlider.new()
	slider.name = bus_name + "VolumeSlider"
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 1.0
	slider.value = 100.0
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(300, 38)
	slider.value_changed.connect(func(value: float): _set_bus_volume(bus_name, value))
	row.add_child(slider)
	return slider


func _set_bus_volume(bus_name: String, value: float) -> void:
	var bus_index := AudioServer.get_bus_index(bus_name)
	if bus_index < 0:
		return
	AudioServer.set_bus_mute(bus_index, value <= 0.0)
	AudioServer.set_bus_volume_db(bus_index, linear_to_db(maxf(0.001, value / 100.0)))
	if bus_name == "BGM":
		saved_bgm_volume = value
		if bgm_volume_slider != null:
			bgm_volume_slider.set_value_no_signal(value)
	else:
		saved_sfx_volume = value
		if sfx_volume_slider != null:
			sfx_volume_slider.set_value_no_signal(value)
	_save_user_settings()


func _load_user_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		ui_language = str(config.get_value("ui", "language", "en"))
		saved_bgm_volume = float(config.get_value("audio", "bgm", 100.0))
		saved_sfx_volume = float(config.get_value("audio", "sfx", 100.0))
	ui_language = ui_language if ui_language in ["en", "zh"] else "en"
	TranslationServer.set_locale(ui_language)
	_set_bus_volume("BGM", saved_bgm_volume)
	_set_bus_volume("SFX", saved_sfx_volume)


func _save_user_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("ui", "language", ui_language)
	config.set_value("audio", "bgm", saved_bgm_volume)
	config.set_value("audio", "sfx", saved_sfx_volume)
	config.save(SETTINGS_PATH)


func _set_language(new_locale: String) -> void:
	if new_locale not in ["en", "zh"]:
		return
	ui_language = new_locale
	_save_user_settings()
	get_tree().paused = false
	get_tree().reload_current_scene()


func _start_single_player() -> void:
	rewards.reset_run()
	meta_progression.reset_run()
	if home_menu != null:
		home_menu.hide()
	battle.show()
	hud_layer.show()
	overlay.pause_gameplay = true
	meta_overlay.pause_gameplay = true
	get_tree().paused = true
	_show_hero_selection()


func _on_network_match_requested(config: Dictionary, local_role: String) -> void:
	network_match_config = config.duplicate(true)
	network_local_role = local_role
	home_menu.hide()
	battle.show()
	hud_layer.show()
	get_tree().paused = false
	network_sync.begin_match(network_match_config, network_local_role)
	rewards.reset_run()
	meta_progression.reset_run()
	_rebuild_unit_buttons()
	overlay.pause_gameplay = false
	meta_overlay.pause_gameplay = false
	market_button.disabled = local_role == "spectator"
	market_button.tooltip_text = GameLocalization.text("商店、黑市与锻造")
	if local_role == "spectator":
		unit_scroll.hide()
		skill_bar.hide()
	var slot_text := GameLocalization.text("观战") if local_role == "spectator" else GameLocalization.text("1号位·联盟") if local_role == "slot1" else GameLocalization.text("2号位·亡灵")
	_show_message(GameLocalization.text("已进入联机对局：%s") % slot_text)
	_restore_battle_bgm()


func _request_unit_spawn(unit_id: String, star_level: int) -> void:
	if network_sync != null and network_sync.active:
		network_sync.request_spawn(unit_id, star_level)
	else:
		battle.request_spawn(unit_id, star_level)


func _open_settings() -> void:
	settings_backdrop.show()
	if network_sync == null or not network_sync.active:
		get_tree().paused = true


func _close_settings() -> void:
	settings_backdrop.hide()
	if network_sync == null or not network_sync.active:
		get_tree().paused = false


func _return_to_home() -> void:
	settings_backdrop.hide()
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_battle_finished(result: Dictionary) -> void:
	if result_overlay == null or result_overlay.visible:
		return
	settings_backdrop.hide()
	meta_overlay.visible = false
	if overlay != null and overlay.backdrop != null:
		overlay.backdrop.hide()
	rewards.active_offer = false
	hud_layer.hide()
	get_tree().paused = true
	result_overlay.show_result(_build_result_data(result))


func _on_kill_milestone_reached(team_id: int, threshold: int, reward: Dictionary) -> void:
	var local_team := battle.network_local_team if battle.network_mode else 0
	if team_id != local_team:
		return
	_show_message(GameLocalization.text("%d KILL！战功 +%d　金币 +%d　宝石 +%d") % [threshold, int(reward.get("score", 0)), int(reward.get("gold", 0)), int(reward.get("gems", 0))])


func _build_result_data(result: Dictionary) -> Dictionary:
	var local_team := int(result.get("local_team", battle.network_local_team if battle.network_mode else 0))
	var hero_id := battle.get_local_hero_id()
	var hero_definition: Dictionary = battle.content.get_hero(hero_id)
	var unit_cards: Array[Dictionary] = []
	for unit_id_value in battle.get_unit_roster():
		var unit_id := str(unit_id_value)
		var definition: Dictionary = battle.get_unit_definition(unit_id)
		unit_cards.append({
			"id": unit_id,
			"name": str(definition.get("name", unit_id)),
			"art": str(definition.get("card_art", "res://assets_local/original/assets/card/cardimg_%s.png" % unit_id)),
			"level": maxi(1, meta_progression.get_unit_star_for_content(unit_id)),
			"description": GameLocalization.text("本局已获得兵种")
		})
	var buff_cards: Array[Dictionary] = []
	var seen: Dictionary = {}
	for card_value in rewards.cards:
		var card: Dictionary = card_value
		var card_id := str(card.get("id", ""))
		var level := int(rewards.owned.get(card_id, 0))
		if level <= 0 or seen.has(card_id):
			continue
		seen[card_id] = true
		buff_cards.append({
			"id": card_id,
			"name": str(card.get("name", card_id)),
			"art": str(card.get("art", "")),
			"level": level,
			"description": str(card.get("description", ""))
		})
	return {
		"victory": int(result.get("winner_team", -1)) == local_team,
		"faction": str(hero_definition.get("faction", "alliance")),
		"kills": int(result.get("kills", battle.kills)),
		"gold": meta_progression.total_gold_earned,
		"gems": meta_progression.total_gems_earned,
		"highest_kill_streak": int(result.get("highest_kill_streak", battle.highest_hero_kill_streak)),
		"hero_deaths": int(result.get("hero_deaths", battle.hero_deaths)),
		"hero_icon": "res://assets_local/original/assets/title/save_holyarcher.png" if hero_id == "holy_archer" else "res://assets_local/original/assets/title/save_darkpaladin.png",
		"units": unit_cards,
		"buffs": buff_cards
	}


func _return_from_result() -> void:
	result_overlay.hide()
	get_tree().paused = false
	if network_sync != null and network_sync.active:
		network_sync.active = false
		battle.hide()
		hud_layer.hide()
		home_menu.show_lobby()
		return
	get_tree().reload_current_scene()

func _on_stats_changed(snapshot: Dictionary) -> void:
	var roster: Array = snapshot.get("unit_roster", [])
	if roster.size() != unit_buttons.size() or roster.any(func(unit_id): return not unit_buttons.has(str(unit_id))):
		_rebuild_unit_buttons()
	supply_label.text = "%d/%d" % [snapshot["supply"], snapshot.get("supply_cap", 999)]
	population_label.text = "%d/%d" % [snapshot["population"], snapshot["population_cap"]]
	kill_label.text = str(snapshot["kills"])
	gold_label.text = str(meta_progression.gold if meta_progression != null else 0)
	gem_label.text = str(meta_progression.gems if meta_progression != null else 0)
	_update_mobilization_indicator(snapshot)
	_update_hero_respawn_indicator(snapshot)
	var population_full := int(snapshot["population"]) >= int(snapshot["population_cap"])
	var unit_costs: Dictionary = snapshot.get("unit_costs", {})
	for unit_id in unit_buttons:
		var definition := battle.get_unit_definition(unit_id)
		var owned_star := maxi(1, meta_progression.get_unit_star_for_content(unit_id)) if meta_progression != null else 1
		var cost := battle.get_unit_spawn_cost(unit_id, owned_star)
		var button: Button = unit_buttons[unit_id]
		var name_label: Label = button.get_meta("name_label")
		var star_label: Label = button.get_meta("star_label")
		var cost_label: Label = button.get_meta("cost_label")
		name_label.text = str(definition.get("name", unit_id))
		var bonus_mechanic := meta_progression.get_unit_bonus_mechanic_for_content(unit_id) if meta_progression != null and owned_star >= 3 else ""
		star_label.text = "%s%s" % ["★".repeat(owned_star), "　" + bonus_mechanic if not bonus_mechanic.is_empty() else ""]
		star_label.add_theme_color_override("font_color", _unit_star_color(owned_star))
		cost_label.text = "%s %d" % [GameLocalization.text("补给"), cost]
		button.disabled = int(snapshot["supply"]) < cost or population_full
	_sync_skill_buttons(snapshot.get("unlocked_skills", []))
	for skill_id in skill_buttons:
		var definition := battle.get_skill_definition(skill_id)
		var cooldown := float(snapshot.get("skill_cooldowns", {}).get(skill_id, 0.0))
		var button: Button = skill_buttons[skill_id]
		button.text = "%s%s" % [definition.get("name", skill_id), " %.1f" % cooldown if cooldown > 0.0 else ""]
		button.disabled = not bool(snapshot["hero_alive"]) or cooldown > 0.0


func _rebuild_unit_buttons() -> void:
	if unit_controls == null:
		return
	for child in unit_controls.get_children():
		child.queue_free()
	unit_buttons.clear()
	var roster := battle.get_unit_roster()
	var button_width := 172.0 if roster.size() >= 4 else 240.0
	unit_controls.custom_minimum_size.x = roster.size() * (button_width + 8.0)
	for unit_id in roster:
		var definition := battle.get_unit_definition(unit_id)
		var button := Button.new()
		button.text = ""
		button.custom_minimum_size = Vector2(button_width, 80)
		button.mouse_filter = Control.MOUSE_FILTER_PASS
		var art_path := str(definition.get("card_art", "res://assets_local/original/assets/card/cardimg_%s.png" % unit_id))
		if ResourceLoader.exists(art_path):
			var art := TextureRect.new()
			art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			art.texture = load(art_path)
			art.position = Vector2(5, 6)
			art.size = Vector2(66, 68)
			art.mouse_filter = Control.MOUSE_FILTER_IGNORE
			button.add_child(art)
		var text_box := VBoxContainer.new()
		text_box.position = Vector2(74, 5)
		text_box.size = Vector2(button_width - 78, 70)
		text_box.add_theme_constant_override("separation", 0)
		text_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(text_box)
		var name_label := _make_unit_card_line(15, Color("f3ead5"))
		name_label.text = str(definition.get("name", unit_id))
		text_box.add_child(name_label)
		var star_label := _make_unit_card_line(14, _unit_star_color(1))
		star_label.text = "★"
		text_box.add_child(star_label)
		var cost_label := _make_unit_card_line(14, Color("9dd9ff"))
		cost_label.text = "%s %d" % [GameLocalization.text("补给"), battle.get_unit_spawn_cost(unit_id, 1)]
		text_box.add_child(cost_label)
		button.set_meta("name_label", name_label)
		button.set_meta("star_label", star_label)
		button.set_meta("cost_label", cost_label)
		button.pressed.connect(func():
			if not _unit_drag_consumed:
				var star := maxi(1, meta_progression.get_unit_star_for_content(unit_id)) if meta_progression != null else 1
				_request_unit_spawn(unit_id, star)
		)
		unit_controls.add_child(button)
		unit_buttons[unit_id] = button


func _make_unit_card_line(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.custom_minimum_size.y = 22.0
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _unit_star_color(star: int) -> Color:
	return Color("c0ae93") if star <= 1 else Color("e3e8ef") if star == 2 else Color("ffd45f")


func _on_unit_scroll_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_unit_drag_pressed = true
			_unit_drag_consumed = false
			_unit_drag_start_mouse_x = event.position.x
			_unit_drag_start_scroll = unit_scroll.scroll_horizontal
		else:
			_unit_drag_pressed = false
			if _unit_drag_consumed:
				get_viewport().set_input_as_handled()
				call_deferred("_reset_unit_drag_consumed")
	elif event is InputEventMouseMotion and _unit_drag_pressed:
		var distance: float = event.position.x - _unit_drag_start_mouse_x
		if absf(distance) >= 4.0:
			_unit_drag_consumed = true
			unit_scroll.scroll_horizontal = roundi(_unit_drag_start_scroll - distance)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch:
		if event.pressed:
			_unit_drag_pressed = true
			_unit_drag_consumed = false
			_unit_drag_start_mouse_x = event.position.x
			_unit_drag_start_scroll = unit_scroll.scroll_horizontal
		else:
			_unit_drag_pressed = false
			if _unit_drag_consumed:
				get_viewport().set_input_as_handled()
				call_deferred("_reset_unit_drag_consumed")
	elif event is InputEventScreenDrag and _unit_drag_pressed:
		var touch_distance: float = event.position.x - _unit_drag_start_mouse_x
		if absf(touch_distance) >= 4.0:
			_unit_drag_consumed = true
			unit_scroll.scroll_horizontal = roundi(_unit_drag_start_scroll - touch_distance)
			get_viewport().set_input_as_handled()


func _reset_unit_drag_consumed() -> void:
	_unit_drag_consumed = false


func _rebuild_buff_buttons() -> void:
	if buff_controls == null or rewards == null:
		return
	for child in buff_controls.get_children():
		buff_controls.remove_child(child)
		child.queue_free()
	buff_buttons.clear()
	var owned_cards: Array[Dictionary] = []
	for card_value in rewards.cards:
		var card: Dictionary = card_value
		if rewards.get_owned_level(str(card.get("id", ""))) > 0:
			owned_cards.append(card)
	buff_controls.custom_minimum_size.x = maxf(1236.0, owned_cards.size() * 74.0)
	for card in owned_cards:
		var card_id := str(card.get("id", ""))
		var level := rewards.get_owned_level(card_id)
		var button := Button.new()
		button.name = "Buff_" + card_id
		button.text = ""
		button.custom_minimum_size = Vector2(62, 48)
		button.tooltip_text = "%s %d/%d" % [str(card.get("name", card_id)), level, int(card.get("max_stacks", 1))]
		button.mouse_filter = Control.MOUSE_FILTER_PASS
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.clip_contents = true
		var art_path := str(card.get("art", RewardOverlay.FALLBACK_CARD_ART))
		if ResourceLoader.exists(art_path):
			button.icon = load(art_path)
			button.expand_icon = true
			button.add_theme_constant_override("icon_max_width", 58)
		var level_label := Label.new()
		level_label.text = str(level)
		level_label.position = Vector2(42, 29)
		level_label.size = Vector2(18, 16)
		level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		level_label.add_theme_font_size_override("font_size", 12)
		level_label.add_theme_color_override("font_color", Color("ffe69a"))
		level_label.add_theme_color_override("font_shadow_color", Color.BLACK)
		level_label.add_theme_constant_override("shadow_offset_x", 1)
		level_label.add_theme_constant_override("shadow_offset_y", 1)
		level_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(level_label)
		button.pressed.connect(func():
			if not _buff_drag_consumed:
				_show_buff_detail(card, level)
		)
		buff_controls.add_child(button)
		buff_buttons[card_id] = button


func _show_buff_detail(card: Dictionary, level: int) -> void:
	if buff_detail_panel == null:
		return
	var card_id := str(card.get("id", ""))
	if buff_detail_panel.visible and _active_buff_id == card_id:
		_hide_buff_detail()
		return
	_active_buff_id = card_id
	buff_detail_label.text = "%s　%d/%d　%s" % [str(card.get("name", GameLocalization.text("奖励"))), level, int(card.get("max_stacks", 1)), str(card.get("description", ""))]
	buff_detail_panel.show()


func _hide_buff_detail() -> void:
	_active_buff_id = ""
	if buff_detail_panel != null:
		buff_detail_panel.hide()


func _input(event: InputEvent) -> void:
	if buff_detail_panel == null or not buff_detail_panel.visible:
		return
	var pressed := false
	var pointer := Vector2.ZERO
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		pressed = true
		pointer = event.position
	elif event is InputEventScreenTouch and event.pressed:
		pressed = true
		pointer = event.position
	if not pressed:
		return
	if buff_scroll != null and buff_scroll.get_global_rect().has_point(pointer):
		return
	if buff_detail_panel.get_global_rect().has_point(pointer):
		return
	_hide_buff_detail()


func _on_buff_scroll_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_begin_buff_drag(event.position.x)
		else:
			_end_buff_drag()
	elif event is InputEventMouseMotion and _buff_drag_pressed:
		_update_buff_drag(event.position.x)
	elif event is InputEventScreenTouch:
		if event.pressed:
			_begin_buff_drag(event.position.x)
		else:
			_end_buff_drag()
	elif event is InputEventScreenDrag and _buff_drag_pressed:
		_update_buff_drag(event.position.x)


func _begin_buff_drag(pointer_x: float) -> void:
	_buff_drag_pressed = true
	_buff_drag_consumed = false
	_buff_drag_start_mouse_x = pointer_x
	_buff_drag_start_scroll = buff_scroll.scroll_horizontal


func _update_buff_drag(pointer_x: float) -> void:
	var distance := pointer_x - _buff_drag_start_mouse_x
	if absf(distance) < 4.0:
		return
	_buff_drag_consumed = true
	buff_scroll.scroll_horizontal = roundi(_buff_drag_start_scroll - distance)
	get_viewport().set_input_as_handled()


func _end_buff_drag() -> void:
	_buff_drag_pressed = false
	if _buff_drag_consumed:
		get_viewport().set_input_as_handled()
		call_deferred("_reset_buff_drag_consumed")


func _reset_buff_drag_consumed() -> void:
	_buff_drag_consumed = false


func _sync_skill_buttons(unlocked: Array) -> void:
	for skill_id_value in unlocked:
		var skill_id := str(skill_id_value)
		if skill_buttons.has(skill_id):
			continue
		var definition := battle.get_skill_definition(skill_id)
		var button := Button.new()
		button.text = str(definition.get("name", skill_id))
		button.custom_minimum_size = Vector2(190, 52)
		button.tooltip_text = str(definition.get("description", ""))
		var icon_path := str(definition.get("icon", ""))
		if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
			button.icon = load(icon_path)
			button.expand_icon = true
			button.add_theme_constant_override("icon_max_width", 42)
		button.pressed.connect(func(): battle.request_hero_skill(skill_id))
		skill_bar.add_child(button)
		skill_buttons[skill_id] = button


func _show_hero_selection() -> void:
	get_tree().paused = true
	var layer := CanvasLayer.new()
	layer.layer = 100
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.015, 0.025, 0.045, 1.0)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(backdrop)
	var hall_art_path := "res://assets_local/original/assets/wm/heroui_bg.png"
	if ResourceLoader.exists(hall_art_path):
		var hall_art := TextureRect.new()
		hall_art.texture = load(hall_art_path)
		hall_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hall_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hall_art.stretch_mode = TextureRect.STRETCH_SCALE
		hall_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		backdrop.add_child(hall_art)
		var shade := ColorRect.new()
		shade.color = Color(0.01, 0.015, 0.025, 0.42)
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		backdrop.add_child(shade)
	var title := Label.new()
	title.text = "CHOOSE YOUR HERO" if ui_language == "en" else GameLocalization.text("选择本局英雄")
	title.position = Vector2(390, 90)
	title.size = Vector2(500, 55)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color("f1d88a"))
	backdrop.add_child(title)
	var row := HBoxContainer.new()
	row.position = Vector2(260, 150)
	row.size = Vector2(760, 410)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 70)
	backdrop.add_child(row)
	_add_hero_choice(row, "dark_paladin", "Dark Paladin" if ui_language == "en" else GameLocalization.text("黑暗圣骑士"), layer)
	_add_hero_choice(row, "holy_archer", "Holy Archer" if ui_language == "en" else GameLocalization.text("神圣弓手"), layer)


func _add_hero_choice(parent: HBoxContainer, hero_id: String, hero_name: String, layer: CanvasLayer) -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(330, 390)
	panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	panel.tooltip_text = "Click to select %s" % hero_name if ui_language == "en" else GameLocalization.text("点击选择%s") % hero_name
	panel.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_choose_hero(hero_id, layer)
	)
	panel.mouse_entered.connect(func(): panel.self_modulate = Color(1.12, 1.12, 1.12))
	panel.mouse_exited.connect(func(): panel.self_modulate = Color.WHITE)
	parent.add_child(panel)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var name_label := Label.new()
	name_label.text = hero_name
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 27)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(name_label)
	var portrait_slot := Control.new()
	portrait_slot.custom_minimum_size = Vector2(300, 320)
	portrait_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(portrait_slot)
	var definition := battle.content.get_hero(hero_id)
	var portrait := OriginalSpriteAnimatorScript.new()
	portrait.position = Vector2(35, 295)
	if portrait.setup(
		str(definition.get("selection_sprite", definition.get("sprite", ""))),
		str(definition.get("selection_sprite_data", definition.get("sprite_data", ""))),
		float(definition.get("selection_visual_scale", 0.8)),
		"stand"
	):
		portrait_slot.add_child(portrait)
	else:
		portrait.queue_free()


func _choose_hero(hero_id: String, layer: CanvasLayer) -> void:
	battle.select_hero(hero_id)
	if meta_progression != null:
		# The first shelves are generated before the hero selection overlay opens.
		# Rebuild them now so the chosen hero never sees the other hero's skills.
		meta_progression.refresh_shop(true)
		meta_progression.refresh_black_market(true)
	for button in skill_buttons.values():
		button.queue_free()
	skill_buttons.clear()
	_rebuild_unit_buttons()
	layer.queue_free()
	get_tree().paused = false
	_restore_battle_bgm()


func _setup_bgm() -> void:
	_ensure_audio_bus("BGM")
	_ensure_audio_bus("SFX")
	bgm_player = AudioStreamPlayer.new()
	bgm_player.name = "OriginalBGM"
	bgm_player.process_mode = Node.PROCESS_MODE_ALWAYS
	bgm_player.bus = "BGM"
	bgm_player.volume_db = -15.0
	add_child(bgm_player)
	bgm_player.finished.connect(_on_bgm_finished)


func _ensure_audio_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)


func _play_bgm(path: String, context := "special") -> void:
	if path == _current_bgm_path and bgm_player.playing:
		_bgm_context = context
		return
	if not ResourceLoader.exists(path):
		return
	_current_bgm_path = path
	_bgm_context = context
	bgm_player.stop()
	bgm_player.stream = load(path)
	bgm_player.play()


func _restore_battle_bgm() -> void:
	if _boss_music_active:
		_play_bgm("res://assets_local/original/assets/sound/boss.ogg", "boss")
	else:
		_battle_playlist = [
			"res://assets_local/original/assets/sound/Holyarcher.ogg" if battle != null and battle.selected_hero_id == "holy_archer" else "res://assets_local/original/assets/sound/Darkpaladin.ogg",
			"res://assets_local/original/assets/sound/Battle.ogg",
			"res://assets_local/original/assets/sound/Survival.ogg"
		]
		if _current_bgm_path not in _battle_playlist:
			_battle_track_index = 0
		_play_bgm(_battle_playlist[_battle_track_index], "battle")


func _on_boss_started() -> void:
	_boss_music_active = true
	_play_bgm("res://assets_local/original/assets/sound/boss.ogg", "boss")


func _on_boss_ended() -> void:
	_boss_music_active = false
	_restore_battle_bgm()


func _on_bgm_finished() -> void:
	if _bgm_context == "battle" and not _battle_playlist.is_empty():
		_battle_track_index = (_battle_track_index + 1) % _battle_playlist.size()
		_play_bgm(_battle_playlist[_battle_track_index], "battle")
	elif bgm_player.stream != null:
		bgm_player.play()


func _on_progress_changed(current_score: int, next_score: int, reward_index: int) -> void:
	var previous_threshold := 0
	for index in reward_index:
		previous_threshold += 100 + 35 * index
	progress_bar.min_value = previous_threshold
	progress_bar.max_value = next_score
	progress_bar.value = current_score
	score_label.text = GameLocalization.text("战功")


func _add_hud_counter(parent: HBoxContainer, icon_path: String, tooltip: String, value_width: float) -> Label:
	var group := HBoxContainer.new()
	group.tooltip_text = tooltip
	group.add_theme_constant_override("separation", 3)
	parent.add_child(group)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(38, 38)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(icon_path):
		icon.texture = load(icon_path)
	group.add_child(icon)
	var value := Label.new()
	value.custom_minimum_size = Vector2(value_width, 38)
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value.add_theme_font_size_override("font_size", 17)
	value.add_theme_color_override("font_color", Color("fff0ba"))
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	group.add_child(value)
	return value


func _show_message(text: String) -> void:
	message_label.text = text
	if _message_tween != null and _message_tween.is_valid():
		_message_tween.kill()
	message_label.modulate.a = 1.0
	_message_tween = create_tween()
	_message_tween.tween_interval(1.2)
	_message_tween.tween_property(message_label, "modulate:a", 0.0, 0.65)
