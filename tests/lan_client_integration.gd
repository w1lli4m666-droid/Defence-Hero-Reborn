extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	if scene.lan_lobby.join_room("127.0.0.1", "Client") != OK:
		_fail("client could not begin connecting")
		return
	for _attempt in 120:
		if scene.lan_lobby.local_role == "slot2":
			break
		await create_timer(0.05, true).timeout
	if scene.lan_lobby.local_role != "slot2":
		_fail("client never received slot 2")
		return
	scene.lan_lobby.set_local_hero("dark_paladin")
	scene.lan_lobby.set_local_ready(true)
	for _attempt in 160:
		if scene.network_sync.active:
			break
		await create_timer(0.05, true).timeout
	if not scene.network_sync.active or scene.network_sync.local_role != "slot2":
		_fail("client did not leave lobby for battle")
		return
	for _attempt in 100:
		if scene.network_sync._replica_entities.size() >= 10 and scene.battle.hero != null:
			break
		await create_timer(0.05, true).timeout
	if scene.network_sync._replica_entities.size() < 10 or scene.battle.hero == null or scene.battle.hero.team != 1:
		_fail("authoritative world snapshot did not arrive")
		return
	if not scene.network_sync.request_spawn("skeleton", 1):
		_fail("slot 2 summon request was rejected locally")
		return
	var walk_visible := false
	for _attempt in 100:
		for unit in scene.network_sync._replica_entities.values():
			if is_instance_valid(unit) and unit.team == 1 and unit.content_id == "skeleton" and unit._art != null and unit._art._animation_name == str(unit.animation_map.get("walk", "walk")):
				walk_visible = true
				break
		if walk_visible:
			break
		await create_timer(0.05, true).timeout
	if not walk_visible:
		_fail("slot 2 walking animation was not synchronized")
		return
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = Vector2(620, 390)
	scene.battle._unhandled_input(press)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = Vector2(620, 390)
	scene.battle._unhandled_input(release)
	if scene.battle.move_ripple_remaining <= 0.0:
		_fail("slot 2 movement ripple did not appear")
		return
	scene.meta_overlay.open("shop")
	if paused:
		_fail("multiplayer shop paused the battle")
		return
	scene.meta_overlay.close()
	scene._open_settings()
	if paused:
		_fail("multiplayer settings paused the battle")
		return
	scene._close_settings()
	var purchased_unit_id := ""
	for offer in scene.meta_progression.get_shop_cards():
		if str(offer.get("type", "")) == "unit" and str(offer.get("content_id", "")) not in scene.battle.hero_unit_roster:
			if scene.meta_progression.buy_card(str(offer.get("id", ""))):
				purchased_unit_id = str(offer.get("content_id", ""))
				break
	if purchased_unit_id.is_empty():
		_fail("slot 2 could not buy a new unit card")
		return
	for _attempt in 160:
		if scene.rewards.score >= 120 and scene.meta_progression.gems >= 9 and purchased_unit_id in scene.battle.hero_unit_roster:
			break
		await create_timer(0.05, true).timeout
	if scene.rewards.score < 120 or scene.meta_progression.gems < 9 or purchased_unit_id not in scene.battle.hero_unit_roster:
		_fail("slot 2 war merit, currency, or purchased roster did not synchronize")
		return
	var respawn_icon_seen := false
	for _attempt in 80:
		if scene.hero_respawn_holder.visible and scene.battle.hero_respawn_remaining > 0.0:
			respawn_icon_seen = true
			break
		await create_timer(0.05, true).timeout
	if not respawn_icon_seen:
		_fail("slot 2 hero death cooldown icon was not synchronized")
		return
	for _attempt in 100:
		if scene.battle.hero != null and not scene.hero_respawn_holder.visible:
			break
		await create_timer(0.05, true).timeout
	if scene.battle.hero == null or scene.hero_respawn_holder.visible:
		_fail("slot 2 hero did not return after the synchronized cooldown")
		return
	print("LAN_CLIENT_INTEGRATION_OK animation=walk ripple=visible rewards=synchronized shop=enabled hero_icon=visible respawn=complete pause=false")
	await create_timer(0.4, true).timeout
	quit(0)


func _fail(message: String) -> void:
	push_error("LAN_CLIENT_INTEGRATION_FAILED: " + message)
	quit(1)
