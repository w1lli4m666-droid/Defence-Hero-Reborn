extends SceneTree

const BattleControllerScript = preload("res://scripts/combat/battle_controller.gd")
const LanLobbyScript = preload("res://scripts/network/lan_lobby.gd")
const NetworkBattleSyncScript = preload("res://scripts/network/network_battle_sync.gd")
const RewardManagerScript = preload("res://scripts/roguelike/reward_manager.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var lobby = LanLobbyScript.new()
	root.add_child(lobby)
	await process_frame
	lobby.room_state = lobby._empty_room_state()
	lobby.room_state["slots"]["1"] = lobby._make_player(1, "Host", "alliance", "holy_archer", true)
	lobby.room_state["slots"]["2"] = lobby._make_player(2, "Client", "undead", "dark_paladin", true)
	var config: Dictionary = lobby.build_match_config()
	_assert(lobby._ipv4_broadcast_address("192.168.2.3") == "192.168.2.255", "desktop discovery must use directed LAN broadcasts")

	var host_battle = BattleControllerScript.new()
	root.add_child(host_battle)
	await process_frame
	host_battle.configure_network_match(config, "slot1", true)
	await process_frame
	_assert(host_battle.left_castle.max_hp == host_battle.right_castle.max_hp and host_battle.left_castle.max_shield == host_battle.right_castle.max_shield, "network castles must be mirrored")
	_assert(host_battle.left_towers.all(func(tower): return tower.projectile_id == "mortar_shell") and host_battle.right_towers.all(func(tower): return tower.projectile_id == "mortar_shell"), "both network tower sets must use mirrored mortar attacks")
	_assert(host_battle.network_heroes[0].position.x < host_battle.network_heroes[1].position.x, "slot 1 hero must start left and slot 2 hero must start right")
	_assert(host_battle.request_network_spawn(0, "militia", 1), "slot 1 must summon from its selected hero roster")
	_assert(host_battle.request_network_spawn(1, "skeleton", 1), "slot 2 must summon from its selected hero roster")
	var right_unit = host_battle.enemies.filter(func(unit): return unit.content_id == "skeleton").back()
	_assert(right_unit.position.x > host_battle.WORLD_WIDTH * 0.5 and right_unit._art.scale.x > 0.0, "slot 2 unit must spawn on the right and face left")
	right_unit._play_animation("attack", true, false)
	var right_hero = host_battle.network_heroes[1]
	_assert(host_battle.command_network_hero_move(1, right_hero.position.x - 180.0), "slot 2 hero must accept a right-to-left movement order")
	_assert(right_hero.move_target_x < right_hero.position.x, "slot 2 movement target must remain mirrored")

	var host_sync = NetworkBattleSyncScript.new()
	root.add_child(host_sync)
	host_sync.setup(host_battle, lobby)
	host_sync.active = true
	host_sync.is_authority = true
	host_sync.match_config = config
	var full_state: Array = host_sync._collect_full_state()
	var resources: Dictionary = host_sync._collect_resources()
	_assert(full_state.size() >= 12, "host snapshot must include structures, both heroes and summoned units")
	var right_descriptor: Dictionary = full_state.filter(func(entry): return int(entry.get("id", 0)) == right_unit.network_entity_id).front()
	_assert(not str(right_descriptor.get("animation", "")).is_empty() and int(right_descriptor.get("animation_serial", 0)) > 0, "host snapshots must carry attack animation state")

	var replica_battle = BattleControllerScript.new()
	root.add_child(replica_battle)
	await process_frame
	replica_battle.configure_network_match(config, "slot2", false)
	var replica_sync = NetworkBattleSyncScript.new()
	root.add_child(replica_sync)
	replica_sync.setup(replica_battle, lobby)
	replica_sync.active = true
	replica_sync.is_authority = false
	replica_sync.local_role = "slot2"
	replica_sync.local_team = 1
	replica_sync.match_config = config
	replica_sync._receive_full_state(full_state, resources)
	await process_frame
	_assert(replica_sync._replica_entities.size() == full_state.size(), "client must reconstruct every authoritative entity")
	_assert(replica_battle.hero != null and replica_battle.hero.team == 1, "slot 2 client must control the right-side hero")
	_assert(replica_battle.world_camera.position.x > replica_battle.WORLD_WIDTH * 0.5, "slot 2 camera must begin on the right side")
	var replica_right = replica_sync._replica_entities[right_unit.network_entity_id]
	_assert(replica_right._art._animation_name == str(right_descriptor.get("animation", "")), "slot 2 replicas must display the synchronized attack animation")
	var previous_x: float = replica_right.position.x
	right_unit.position.x -= 48.0
	replica_sync._receive_entity_state(host_sync._collect_entity_state())
	_assert(absf(replica_right.position.x - previous_x) < 0.01, "network snapshots must not teleport replica units")
	replica_sync._process_replica_interpolation(0.05)
	_assert(replica_right.position.x < previous_x and replica_right.position.x > right_unit.position.x, "replica units must interpolate smoothly toward authoritative positions")
	_assert(host_battle.apply_network_card(1, {"name": "Test buff", "effects": [{"stat": "unit_damage_mult", "op": "add", "value": 0.25}]}), "slot 2 reward cards must be accepted by the authority")
	_assert(absf(float(host_battle.get_team_run_state(1)["unit_damage_mult"]) - 1.25) < 0.001, "slot 2 reward buffs must affect its own team state")
	var right_unit_base_armor: float = right_unit.armor
	for _stage in 3:
		_assert(host_battle.apply_network_card(1, {"name": "Reinforced Armor", "effects": [{"stat": "reinforced_armor_stage_bonus", "value": 1}]}), "slot 2 must receive staged reinforced armor")
	_assert(absf(right_unit.armor - right_unit_base_armor - 35.0) < 0.01, "network reinforced armor must cumulatively add 35 armor and magic resistance at max stage")
	for _stage in 3:
		_assert(host_battle.apply_network_card(1, {"name": "Spawn Barrier", "effects": [{"stat": "spawn_shield_stage_bonus", "value": 1}]}), "slot 2 must receive staged spawn barrier")
	_assert(host_battle.request_network_spawn(1, "skeleton", 1), "slot 2 must summon a shield test unit")
	var shielded_right_unit = host_battle.enemies.filter(func(unit): return unit.content_id == "skeleton").back()
	_assert(absf(shielded_right_unit.shield - 600.0) < 0.01 and absf(shielded_right_unit.max_shield - 600.0) < 0.01, "network spawn barrier must give newly summoned slot 2 units a synchronized 600-point shield")
	_assert(host_battle.add_network_unit_card(1, "banshee") and "banshee" in host_battle.network_team_rosters[1], "slot 2 shop purchases must extend its authoritative roster")
	var reward_result: Array = []
	host_battle.network_reward_earned.connect(func(team_id: int, score: int, gold: int, gems: int): reward_result.assign([team_id, score, gold, gems]))
	var milestone_events: Array = []
	host_battle.kill_milestone_reached.connect(func(team_id: int, threshold: int, reward: Dictionary): milestone_events.append([team_id, threshold, reward]))
	var victim_definition: Dictionary = host_battle.definitions["militia"].duplicate(true)
	victim_definition["score"] = 20
	victim_definition["hp"] = 999.0
	var victim = host_battle._spawn_definition(victim_definition, 0, Vector2(1200, 390))
	victim.take_damage(1.0, right_hero)
	host_battle.network_team_current_hero_kill_streak[1] = 99
	host_battle.network_team_highest_hero_kill_streak[1] = 99
	host_battle._award_network_kill(victim, right_unit)
	_assert(reward_result.size() == 4 and int(reward_result[0]) == 1 and int(reward_result[1]) > 0 and int(reward_result[2]) > 0, "slot 2 kills must award war merit and gold")
	_assert(milestone_events.size() == 1 and int(milestone_events[0][1]) == 100 and int(host_battle.network_team_highest_hero_kill_streak[1]) == 100, "multiplayer 100-kill milestone must be based on hero-assisted streak for the scoring team")
	var structure_rewards: Array[int] = []
	host_battle.network_reward_earned.connect(func(_team_id: int, _score: int, gold: int, _gems: int):
		if gold in [100, 1000]:
			structure_rewards.append(gold)
	)
	var left_tower = host_battle.left_towers[0]
	left_tower.take_damage(999999999.0, right_unit)
	_assert(1000 in structure_rewards, "destroying an opposing multiplayer tower must award 1000 gold")
	var left_barracks = host_battle.left_barracks
	left_barracks.take_damage(999999999.0, right_unit)
	_assert(100 in structure_rewards and host_battle.left_barracks == null and host_battle.left_barracks_restore_remaining > 59.0, "destroying an opposing barracks must award 100 gold and start its 60-second rebuild")
	host_battle.left_barracks_restore_remaining = 0.01
	host_battle._update_barracks(0.02)
	_assert(host_battle.left_barracks != null and host_battle.left_barracks.spawn_protection_remaining > 1.9, "multiplayer barracks must rebuild with two-second protection")
	var mobilization_card: Dictionary
	var replica_rewards = RewardManagerScript.new()
	root.add_child(replica_rewards)
	replica_rewards.setup(replica_battle)
	for card_value in replica_rewards.cards:
		if str(card_value.get("id", "")) == "grand_mobilization":
			mobilization_card = card_value
			break
	_assert(not mobilization_card.is_empty(), "multiplayer reward pools must include Grand Mobilization")
	for eligible_card in replica_rewards._eligible_cards(0, []):
		_assert(str(eligible_card.get("hero_id", "")) != "holy_archer", "a slot 2 Dark Paladin must never receive Holy Archer active skills such as Arrow Rain")
	var team1_population_before := host_battle.get_network_population(1)
	_assert(host_battle.apply_network_card(1, mobilization_card), "slot 2 must be able to acquire Grand Mobilization")
	host_battle.network_team_mobilization_remaining[1] = 0.01
	host_battle._process_network_authority(0.02)
	_assert(int(host_battle.network_team_mobilization_stage[1]) == 1 and host_battle.get_network_population(1) >= team1_population_before + 2, "multiplayer Grand Mobilization must summon one melee and one ranged unit at stage one")
	var left_hero = host_battle.network_heroes[0]
	var right_hero_for_respawn = host_battle.network_heroes[1]
	left_hero.take_damage(999999999.0, right_hero_for_respawn)
	right_hero_for_respawn.take_damage(999999999.0, right_unit)
	_assert(float(host_battle.network_team_hero_respawn_remaining[0]) > 29.0 and float(host_battle.network_team_hero_respawn_remaining[1]) > 29.0, "both multiplayer heroes must begin a 30-second respawn cooldown")
	_assert(int(host_battle.network_team_current_hero_kill_streak[1]) == 0 and int(host_battle.network_team_highest_hero_kill_streak[1]) == 101, "multiplayer hero death must reset only the current assisted streak and retain its peak")
	host_battle.network_team_hero_respawn_remaining[0] = 0.01
	host_battle.network_team_hero_respawn_remaining[1] = 0.01
	host_battle._process_network_authority(0.02)
	_assert(host_battle.network_heroes.has(0) and host_battle.network_heroes.has(1), "both multiplayer heroes must respawn authoritatively")
	var replica_results: Array[Dictionary] = []
	replica_battle.battle_finished.connect(func(result: Dictionary): replica_results.append(result))
	host_battle.right_castle.take_damage(999999999.0, host_battle.network_heroes[0])
	var result_resources := host_sync._collect_resources()
	replica_sync._receive_full_state(host_sync._collect_full_state(), result_resources)
	_assert(host_battle._battle_over and replica_battle._battle_over and replica_results.size() == 1 and int(replica_results[0].get("winner_team", -1)) == 0, "castle destruction results must synchronize to the other player's result screen")
	_assert(int(replica_results[0].get("hero_deaths", -1)) == 1, "multiplayer result statistics must synchronize the local hero death count")
	_assert(int(replica_results[0].get("highest_kill_streak", -1)) == 101, "multiplayer result statistics must synchronize the local highest hero-assisted kill streak")

	print("NETWORK_BATTLE_TEST_OK animation=interpolated respawn=both heroes rewards=team_scoped structures=paid mobilization=network hero_cards=filtered result=synchronized")
	quit(0)


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	push_error("NETWORK_BATTLE_TEST_FAILED: " + message)
	quit(1)
