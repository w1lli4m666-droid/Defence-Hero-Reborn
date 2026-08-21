extends SceneTree


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	var packed_scene: PackedScene = load("res://scenes/main.tscn")
	var scene: Node = packed_scene.instantiate()
	root.add_child(scene)
	# Home and modal screens pause gameplay; the capture harness keeps running.
	paused = false
	await process_frame
	await process_frame
	await process_frame
	var home_image := root.get_viewport().get_texture().get_image()
	var error := home_image.save_png("res://tests/home_snapshot.png")
	if error != OK:
		push_error("HOME_SNAPSHOT_FAILED error=" + str(error))
		quit(1)
		return
	scene.home_menu._show_page(scene.home_menu.multiplayer_page)
	await process_frame
	var multiplayer_image := root.get_viewport().get_texture().get_image()
	error = multiplayer_image.save_png("res://tests/multiplayer_snapshot.png")
	if error != OK:
		push_error("MULTIPLAYER_SNAPSHOT_FAILED error=" + str(error))
		quit(1)
		return
	var lobby_state: Dictionary = scene.lan_lobby._empty_room_state()
	lobby_state["slots"]["1"] = scene.lan_lobby._make_player(1, "Player 1", "alliance", "holy_archer", true)
	lobby_state["slots"]["2"] = scene.lan_lobby._make_player(2, "Player 2", "undead", "dark_paladin", false)
	lobby_state["spectators"] = [{"peer_id": 3, "name": "Viewer", "role": "spectator"}]
	scene.lan_lobby.room_state = lobby_state
	scene.lan_lobby.local_role = "slot1"
	scene.lan_lobby.local_hero_id = "holy_archer"
	scene.home_menu._show_page(scene.home_menu.lobby_page)
	scene.home_menu._refresh_lobby(lobby_state)
	await process_frame
	var lobby_image := root.get_viewport().get_texture().get_image()
	error = lobby_image.save_png("res://tests/lobby_snapshot.png")
	if error != OK:
		push_error("LOBBY_SNAPSHOT_FAILED error=" + str(error))
		quit(1)
		return
	scene.home_menu._show_page(scene.home_menu.main_page)
	scene._start_single_player()
	await process_frame
	var selection_image := root.get_viewport().get_texture().get_image()
	error = selection_image.save_png("res://tests/hero_selection_snapshot.png")
	if error != OK:
		push_error("SELECTION_SNAPSHOT_FAILED error=" + str(error))
		quit(1)
		return
	var selection_layer: CanvasLayer
	for child in scene.get_children():
		if child is CanvasLayer and child.layer == 100:
			selection_layer = child
			break
	if selection_layer != null:
		scene._choose_hero("dark_paladin", selection_layer)
	await process_frame
	var image := root.get_viewport().get_texture().get_image()
	error = image.save_png("res://tests/latest_snapshot.png")
	if error != OK:
		push_error("SNAPSHOT_FAILED error=" + str(error))
		quit(1)
		return
	var battle: BattleController = scene.get("battle")
	battle.select_hero("holy_archer")
	await process_frame
	await process_frame
	var holy_image := root.get_viewport().get_texture().get_image()
	error = holy_image.save_png("res://tests/holy_archer_snapshot.png")
	if error != OK:
		push_error("HOLY_SNAPSHOT_FAILED error=" + str(error))
		quit(1)
		return
	battle.world_camera.position.x = BattleController.WORLD_WIDTH - BattleController.VIEW_WIDTH / BattleController.CAMERA_ZOOM * 0.5
	await process_frame
	var right_image := root.get_viewport().get_texture().get_image()
	error = right_image.save_png("res://tests/map_right_snapshot.png")
	if error != OK:
		push_error("MAP_SNAPSHOT_FAILED error=" + str(error))
		quit(1)
		return
	scene.meta_overlay.open("forge")
	scene.meta_progression.forge_resolved.emit("unit_militia", true, "锻造成功：民兵获得强化")
	await create_timer(1.20, true).timeout
	var forge_image := root.get_viewport().get_texture().get_image()
	error = forge_image.save_png("res://tests/forge_result_snapshot.png")
	if error != OK:
		push_error("FORGE_SNAPSHOT_FAILED error=" + str(error))
		quit(1)
		return
	print("SNAPSHOT_OK size=", image.get_size(), " home+multiplayer+lobby+selection+dark+holy+map_right+forge")
	quit(0)
