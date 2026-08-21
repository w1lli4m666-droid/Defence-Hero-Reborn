extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	if scene.lan_lobby.create_room("Integration Room", "Host") != OK:
		_fail("host could not create room")
		return
	scene.lan_lobby.set_local_hero("holy_archer")
	scene.lan_lobby.set_local_ready(true)
	for _attempt in 600:
		if scene.lan_lobby.can_host_start():
			break
		await create_timer(0.05, true).timeout
	if not scene.lan_lobby.can_host_start():
		_fail("client did not join and become ready")
		return
	if not scene.lan_lobby.start_match():
		_fail("host start_match returned false")
		return
	for _attempt in 80:
		if scene.network_sync.active and scene.battle.network_mode:
			break
		await create_timer(0.05, true).timeout
	if not scene.network_sync.active or not scene.battle.network_authority:
		_fail("host did not enter authoritative battle")
		return
	var reward_sent := false
	var hero_death_started := false
	var respawn_accelerated := false
	var hero_death_elapsed := 0.0
	var respawn_snapshot_elapsed := 0.0
	var initial_roster_size := int(scene.battle.network_team_rosters[1].size())
	for _attempt in 240:
		if not reward_sent and scene.battle.enemies.any(func(unit): return unit.content_id == "skeleton" and unit.position.x > scene.battle.WORLD_WIDTH * 0.5):
			reward_sent = true
			scene.battle.network_reward_earned.emit(1, 120, 75, 1)
		if reward_sent and not hero_death_started and scene.battle.network_team_rosters[1].size() > initial_roster_size:
			hero_death_started = true
			var slot2_hero = scene.battle.network_heroes.get(1)
			var slot1_hero = scene.battle.network_heroes.get(0)
			slot2_hero.take_damage(999999999.0, slot1_hero)
		if hero_death_started:
			hero_death_elapsed += 0.05
			if not respawn_accelerated and hero_death_elapsed >= 1.3:
				respawn_accelerated = true
				scene.battle.network_team_hero_respawn_remaining[1] = 0.35
		if respawn_accelerated and scene.battle.network_heroes.has(1):
			respawn_snapshot_elapsed += 0.05
			if respawn_snapshot_elapsed >= 1.1:
				print("LAN_HOST_INTEGRATION_OK reward=sent shop_command=received hero_respawn=authoritative snapshot=sent")
				quit(0)
				return
		await create_timer(0.05, true).timeout
	_fail("slot 2 summon, reward, shop, or hero respawn did not complete")


func _fail(message: String) -> void:
	push_error("LAN_HOST_INTEGRATION_FAILED: " + message)
	quit(1)
