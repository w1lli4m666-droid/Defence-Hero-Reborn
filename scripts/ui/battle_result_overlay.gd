class_name BattleResultOverlay
extends CanvasLayer

const GameLocalization = preload("res://scripts/i18n/game_localization.gd")

signal confirmed

var backdrop: ColorRect
var result_panel: PanelContainer
var title_label: Label
var stats_row: HBoxContainer
var unit_row: HBoxContainer
var buff_row: HBoxContainer
var unit_scroll: ScrollContainer
var buff_scroll: ScrollContainer
var confirm_button: Button
var result_audio: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 260
	_build_ui()
	hide()


func _build_ui() -> void:
	backdrop = ColorRect.new()
	backdrop.name = "BattleResultBackdrop"
	backdrop.color = Color(0.01, 0.012, 0.018, 0.94)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)
	var hall := TextureRect.new()
	hall.texture = load("res://assets_local/original/assets/title/title_bg_2.png")
	hall.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hall.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hall.stretch_mode = TextureRect.STRETCH_SCALE
	hall.modulate = Color(0.42, 0.42, 0.46, 0.72)
	hall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(hall)

	result_panel = PanelContainer.new()
	result_panel.name = "BattleResultPanel"
	result_panel.position = Vector2(115, 28)
	result_panel.size = Vector2(1050, 662)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.025, 0.055, 0.052, 0.97)
	panel_style.border_color = Color("d3aa4f")
	panel_style.set_border_width_all(3)
	panel_style.set_corner_radius_all(14)
	panel_style.shadow_color = Color(0, 0, 0, 0.8)
	panel_style.shadow_size = 16
	result_panel.add_theme_stylebox_override("panel", panel_style)
	backdrop.add_child(result_panel)

	var frame := TextureRect.new()
	frame.texture = load("res://assets_local/original/assets/wm/worldmap_stagepopup.png")
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_SCALE
	frame.modulate = Color(1, 1, 1, 0.62)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result_panel.add_child(frame)

	var content := VBoxContainer.new()
	content.name = "BattleResultContent"
	content.position = Vector2(34, 20)
	content.size = Vector2(982, 620)
	content.add_theme_constant_override("separation", 9)
	result_panel.add_child(content)
	title_label = Label.new()
	title_label.name = "BattleResultTitle"
	title_label.text = GameLocalization.text("胜利")
	title_label.custom_minimum_size.y = 58
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 42)
	title_label.add_theme_color_override("font_color", Color("ffe087"))
	title_label.add_theme_color_override("font_outline_color", Color("351d08"))
	title_label.add_theme_constant_override("outline_size", 8)
	content.add_child(title_label)

	stats_row = HBoxContainer.new()
	stats_row.name = "BattleResultStats"
	stats_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stats_row.custom_minimum_size.y = 80
	stats_row.add_theme_constant_override("separation", 16)
	content.add_child(stats_row)
	content.add_child(_section_title(GameLocalization.text("本局兵种")))
	unit_scroll = _card_scroll("BattleResultUnits")
	unit_row = unit_scroll.get_child(0)
	content.add_child(unit_scroll)
	content.add_child(_section_title(GameLocalization.text("肉鸽增益")))
	buff_scroll = _card_scroll("BattleResultBuffs")
	buff_row = buff_scroll.get_child(0)
	content.add_child(buff_scroll)
	confirm_button = Button.new()
	confirm_button.name = "BattleResultConfirm"
	confirm_button.text = GameLocalization.text("确认")
	confirm_button.custom_minimum_size = Vector2(260, 48)
	confirm_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	confirm_button.add_theme_font_size_override("font_size", 23)
	confirm_button.pressed.connect(func(): confirmed.emit())
	content.add_child(confirm_button)
	result_audio = AudioStreamPlayer.new()
	result_audio.name = "BattleResultAudio"
	result_audio.bus = "SFX"
	result_audio.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(result_audio)


func show_result(data: Dictionary) -> void:
	show()
	var victory := bool(data.get("victory", false))
	title_label.text = GameLocalization.text("胜利") if victory else GameLocalization.text("失败")
	title_label.add_theme_color_override("font_color", Color("ffe087") if victory else Color("e58484"))
	_clear_children(stats_row)
	_clear_children(unit_row)
	_clear_children(buff_row)
	var stats := [
		["res://assets_local/original/assets/achieve/07.Killer.png", GameLocalization.text("击杀数"), int(data.get("kills", 0))],
		["res://assets_local/original/assets/ui/result_gold.png", GameLocalization.text("累计金币"), int(data.get("gold", 0))],
		["res://assets_local/original/assets/card/cardicon_gem_blue.png", GameLocalization.text("累计宝石"), int(data.get("gems", 0))],
		["res://assets_local/original/assets/achieve/07.Killer.png", GameLocalization.text("最高连杀"), int(data.get("highest_kill_streak", 0))],
		[str(data.get("hero_icon", "res://assets_local/original/assets/card/cardimg_largepotion.png")), GameLocalization.text("英雄阵亡"), int(data.get("hero_deaths", 0))]
	]
	var number_labels: Array[Label] = []
	for stat in stats:
		number_labels.append(_add_stat_counter(str(stat[0]), str(stat[1])))
	for unit_value in data.get("units", []):
		_add_card_tile(unit_row, unit_value)
	for buff_value in data.get("buffs", []):
		_add_card_tile(buff_row, buff_value)
	if data.get("buffs", []).is_empty():
		_add_empty_label(buff_row, GameLocalization.text("本局未获得肉鸽增益"))
	backdrop.modulate.a = 0.0
	result_panel.pivot_offset = result_panel.size * 0.5
	result_panel.scale = Vector2(0.82, 0.82)
	confirm_button.disabled = true
	var count_sound := "res://assets_local/original/assets/sound/Result_count.wav"
	if ResourceLoader.exists(count_sound):
		result_audio.stream = load(count_sound)
		result_audio.play()
	var reveal := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	reveal.tween_property(backdrop, "modulate:a", 1.0, 0.28)
	reveal.parallel().tween_property(result_panel, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for index in number_labels.size():
		var number_label := number_labels[index]
		var target_value := float(stats[index][2])
		var counter := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		counter.tween_interval(0.18 + index * 0.10)
		counter.tween_method(func(value: float): number_label.text = str(roundi(value)), 0.0, target_value, 0.55)
	await get_tree().create_timer(0.85, true, false, true).timeout
	confirm_button.disabled = false
	_play_result_sounds(victory, str(data.get("faction", "alliance")))


func _play_result_sounds(victory: bool, faction: String) -> void:
	var path := "res://assets_local/original/assets/sound/defeat_field.wav"
	if victory:
		path = "res://assets_local/original/assets/sound/Win_field-undead.wav" if faction == "undead" else "res://assets_local/original/assets/sound/Win_field-alliance.wav"
	if ResourceLoader.exists(path):
		result_audio.stream = load(path)
		result_audio.play()


func _add_stat_counter(icon_path: String, caption: String) -> Label:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(180, 72)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.025, 0.03, 0.82)
	style.border_color = Color(0.55, 0.44, 0.22, 0.85)
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	panel.add_theme_stylebox_override("panel", style)
	stats_row.add_child(panel)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(44, 44)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists(icon_path):
		icon.texture = load(icon_path)
	row.add_child(icon)
	var box := VBoxContainer.new()
	row.add_child(box)
	var caption_label := Label.new()
	caption_label.text = caption
	caption_label.add_theme_font_size_override("font_size", 15)
	caption_label.add_theme_color_override("font_color", Color("cfbf91"))
	box.add_child(caption_label)
	var value_label := Label.new()
	value_label.text = "0"
	value_label.add_theme_font_size_override("font_size", 27)
	value_label.add_theme_color_override("font_color", Color("fff2c2"))
	box.add_child(value_label)
	return value_label


func _section_title(text_value: String) -> Label:
	var label := Label.new()
	label.text = text_value
	label.custom_minimum_size.y = 25
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", Color("e7c76f"))
	return label


func _card_scroll(node_name: String) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.name = node_name
	scroll.custom_minimum_size = Vector2(970, 126)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 6
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	scroll.add_child(row)
	var bar := scroll.get_h_scroll_bar()
	bar.modulate.a = 0.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.custom_minimum_size.y = 0.0
	scroll.set_meta("dragging", false)
	scroll.set_meta("drag_consumed", false)
	scroll.set_meta("drag_start_x", 0.0)
	scroll.set_meta("drag_start_scroll", 0)
	scroll.gui_input.connect(_on_card_scroll_gui_input.bind(scroll))
	return scroll


func _on_card_scroll_gui_input(event: InputEvent, scroll: ScrollContainer) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_begin_card_drag(scroll, event.position.x)
		else:
			_end_card_drag(scroll)
	elif event is InputEventMouseMotion and bool(scroll.get_meta("dragging", false)):
		_update_card_drag(scroll, event.position.x)
	elif event is InputEventScreenTouch:
		if event.pressed:
			_begin_card_drag(scroll, event.position.x)
		else:
			_end_card_drag(scroll)
	elif event is InputEventScreenDrag and bool(scroll.get_meta("dragging", false)):
		_update_card_drag(scroll, event.position.x)


func _begin_card_drag(scroll: ScrollContainer, pointer_x: float) -> void:
	scroll.set_meta("dragging", true)
	scroll.set_meta("drag_consumed", false)
	scroll.set_meta("drag_start_x", pointer_x)
	scroll.set_meta("drag_start_scroll", scroll.scroll_horizontal)


func _update_card_drag(scroll: ScrollContainer, pointer_x: float) -> void:
	var distance := pointer_x - float(scroll.get_meta("drag_start_x", pointer_x))
	if absf(distance) < 6.0:
		return
	scroll.set_meta("drag_consumed", true)
	scroll.scroll_horizontal = maxi(0, int(scroll.get_meta("drag_start_scroll", 0)) - roundi(distance))
	scroll.accept_event()


func _end_card_drag(scroll: ScrollContainer) -> void:
	scroll.set_meta("dragging", false)
	if bool(scroll.get_meta("drag_consumed", false)):
		scroll.accept_event()
		call_deferred("_reset_card_drag", scroll)


func _reset_card_drag(scroll: ScrollContainer) -> void:
	if is_instance_valid(scroll):
		scroll.set_meta("drag_consumed", false)


func _add_card_tile(parent: HBoxContainer, descriptor: Dictionary) -> void:
	var tile := PanelContainer.new()
	tile.custom_minimum_size = Vector2(104, 116)
	tile.tooltip_text = str(descriptor.get("description", descriptor.get("name", "")))
	tile.mouse_filter = Control.MOUSE_FILTER_PASS
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.055, 0.06, 0.94)
	style.border_color = Color("b6934d")
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	tile.add_theme_stylebox_override("panel", style)
	parent.add_child(tile)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(box)
	var art := TextureRect.new()
	art.custom_minimum_size = Vector2(92, 78)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art_path := str(descriptor.get("art", ""))
	if ResourceLoader.exists(art_path):
		art.texture = load(art_path)
	box.add_child(art)
	var label := Label.new()
	var level := int(descriptor.get("level", 1))
	label.text = "%s%s" % [str(descriptor.get("name", GameLocalization.text("卡牌"))), " ×%d" % level if level > 1 else ""]
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_font_size_override("font_size", 13)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(label)


func _add_empty_label(parent: HBoxContainer, text_value: String) -> void:
	var label := Label.new()
	label.text = text_value
	label.custom_minimum_size = Vector2(400, 110)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color("978e78"))
	parent.add_child(label)


func _clear_children(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
