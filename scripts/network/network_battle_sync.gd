class_name NetworkBattleSync
extends Node

signal match_entered(role: String)
signal synchronization_message(text: String)

const STATE_INTERVAL := 0.10
const FULL_STATE_INTERVAL := 0.80

var battle
var lobby
var active := false
var local_role := "offline"
var local_team := 0
var is_authority := false
var match_config: Dictionary = {}
var _state_remaining := STATE_INTERVAL
var _full_state_remaining := 0.18
var _replica_entities: Dictionary = {}
var _replica_targets: Dictionary = {}
var _client_stats_remaining := 0.1


func setup(battle_ref, lobby_ref) -> void:
	battle = battle_ref
	lobby = lobby_ref
	name = "NetworkBattleSync"
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not battle.network_command_requested.is_connected(_on_local_battle_command):
		battle.network_command_requested.connect(_on_local_battle_command)
	if not battle.network_visual_event.is_connected(_on_network_visual_event):
		battle.network_visual_event.connect(_on_network_visual_event)
	if not battle.network_reward_earned.is_connected(_on_network_reward_earned):
		battle.network_reward_earned.connect(_on_network_reward_earned)
	if not battle.kill_milestone_reached.is_connected(_on_kill_milestone_reached):
		battle.kill_milestone_reached.connect(_on_kill_milestone_reached)


func begin_match(config: Dictionary, role: String) -> void:
	match_config = config.duplicate(true)
	local_role = role
	local_team = 1 if role == "slot2" else 0
	is_authority = multiplayer.is_server()
	active = true
	_state_remaining = STATE_INTERVAL
	_full_state_remaining = 0.18
	_replica_entities.clear()
	_replica_targets.clear()
	_client_stats_remaining = 0.1
	battle.configure_network_match(match_config, local_role, is_authority)
	match_entered.emit(local_role)
	synchronization_message.emit("Host-authoritative battle started." if is_authority else "Connected to the host battle.")


func request_spawn(unit_id: String, star_level: int = 1) -> bool:
	if not active or local_role == "spectator":
		return false
	return send_command("spawn", {"unit_id": unit_id, "star": clampi(star_level, 1, 3)})


func send_command(command: String, payload: Dictionary) -> bool:
	if not active or local_role == "spectator":
		return false
	if is_authority:
		return _execute_command(local_team, command, payload)
	_request_command.rpc_id(1, command, payload)
	return true


func _on_local_battle_command(command: String, payload: Dictionary) -> void:
	send_command(command, payload)


func _process(delta: float) -> void:
	if not active:
		return
	if not is_authority:
		_process_replica_interpolation(delta)
		return
	_state_remaining -= delta
	_full_state_remaining -= delta
	if _state_remaining <= 0.0:
		_state_remaining += _state_interval_for_load()
		_receive_entity_state.rpc(_collect_entity_state())
	if _full_state_remaining <= 0.0:
		_full_state_remaining += _full_state_interval_for_load()
		_receive_full_state.rpc(_collect_full_state(), _collect_resources())


func _state_interval_for_load() -> float:
	var count: int = battle.get_active_combatant_count()
	return 0.20 if count >= 320 else 0.15 if count >= 180 else STATE_INTERVAL


func _full_state_interval_for_load() -> float:
	var count: int = battle.get_active_combatant_count()
	return 1.80 if count >= 320 else 1.20 if count >= 180 else FULL_STATE_INTERVAL


@rpc("any_peer", "call_remote", "reliable")
func _request_command(command: String, payload: Dictionary) -> void:
	if not multiplayer.is_server() or not active:
		return
	var sender := multiplayer.get_remote_sender_id()
	var sender_team := _team_for_peer(sender)
	if sender_team < 0:
		return
	_execute_command(sender_team, command, payload)


func _execute_command(team_id: int, command: String, payload: Dictionary) -> bool:
	match command:
		"spawn":
			return battle.request_network_spawn(team_id, str(payload.get("unit_id", "")), int(payload.get("star", 1)))
		"move":
			return battle.command_network_hero_move(team_id, float(payload.get("x", 0.0)))
		"add_unit_card":
			return battle.add_network_unit_card(team_id, str(payload.get("unit_id", "")))
		"apply_card":
			return battle.apply_network_card(team_id, payload.get("card", {}).duplicate(true))
		"forge_level":
			return battle.set_network_unit_forge_level(team_id, str(payload.get("unit_id", "")), int(payload.get("level", 0)))
	return false


func _team_for_peer(peer_id: int) -> int:
	var slots: Dictionary = match_config.get("slots", {})
	if int(slots.get("1", {}).get("peer_id", 0)) == peer_id:
		return 0
	if int(slots.get("2", {}).get("peer_id", 0)) == peer_id:
		return 1
	return -1


func _collect_units() -> Array:
	var result: Array = []
	for unit in battle.allies + battle.enemies:
		if is_instance_valid(unit) and not unit.dead and unit.network_entity_id > 0:
			result.append(unit)
	return result


func _collect_full_state() -> Array:
	var state: Array = []
	for unit in _collect_units():
		var animation_state: Array = unit.get_network_animation_state()
		state.append({
			"id": unit.network_entity_id,
			"team": unit.team,
			"definition": unit.source_definition.duplicate(true),
			"x": unit.position.x,
			"y": unit.position.y,
			"hp": unit.hp,
			"shield": unit.shield,
			"max_shield": unit.max_shield,
			"protection": unit.spawn_protection_remaining,
			"animation": animation_state[0],
			"animation_serial": animation_state[1],
			"facing_right": animation_state[2],
			"animation_loop": animation_state[3],
			"animation_duration": animation_state[4]
		})
	return state


func _collect_entity_state() -> Array:
	var state: Array = []
	for unit in _collect_units():
		var animation_state: Array = unit.get_network_animation_state()
		state.append([
			unit.network_entity_id, unit.position.x, unit.position.y, unit.hp, unit.shield,
			unit.spawn_protection_remaining, animation_state[0], animation_state[1],
			animation_state[2], animation_state[3], animation_state[4]
		])
	return state


func _collect_resources() -> Dictionary:
	return {
		"supply_0": float(battle.network_team_supply.get(0, 0.0)),
		"supply_1": float(battle.network_team_supply.get(1, 0.0)),
		"cap_0": float(battle.network_team_supply_cap.get(0, 1000.0)),
		"cap_1": float(battle.network_team_supply_cap.get(1, 1000.0)),
		"rate_0": float(battle.network_team_supply_rate.get(0, 8.0)),
		"rate_1": float(battle.network_team_supply_rate.get(1, 8.0)),
		"population_bonus_0": int(battle.network_team_population_bonus.get(0, 0)),
		"population_bonus_1": int(battle.network_team_population_bonus.get(1, 0)),
		"kills_0": int(battle.network_team_kills.get(0, 0)),
		"kills_1": int(battle.network_team_kills.get(1, 0)),
		"hero_deaths_0": int(battle.network_team_hero_deaths.get(0, 0)),
		"hero_deaths_1": int(battle.network_team_hero_deaths.get(1, 0)),
		"current_hero_kill_streak_0": int(battle.network_team_current_hero_kill_streak.get(0, 0)),
		"current_hero_kill_streak_1": int(battle.network_team_current_hero_kill_streak.get(1, 0)),
		"highest_hero_kill_streak_0": int(battle.network_team_highest_hero_kill_streak.get(0, 0)),
		"highest_hero_kill_streak_1": int(battle.network_team_highest_hero_kill_streak.get(1, 0)),
		"roster_0": battle.network_team_rosters.get(0, []).duplicate(),
		"roster_1": battle.network_team_rosters.get(1, []).duplicate(),
		"run_state_0": battle.network_team_run_state.get(0, {}).duplicate(true),
		"run_state_1": battle.network_team_run_state.get(1, {}).duplicate(true),
		"forge_levels_0": battle.network_team_forge_levels.get(0, {}).duplicate(true),
		"forge_levels_1": battle.network_team_forge_levels.get(1, {}).duplicate(true),
		"hero_respawn_0": float(battle.network_team_hero_respawn_remaining.get(0, 0.0)),
		"hero_respawn_1": float(battle.network_team_hero_respawn_remaining.get(1, 0.0)),
		"mobilization_stage_0": int(battle.network_team_mobilization_stage.get(0, 0)),
		"mobilization_stage_1": int(battle.network_team_mobilization_stage.get(1, 0)),
		"mobilization_remaining_0": float(battle.network_team_mobilization_remaining.get(0, 30.0)),
		"mobilization_remaining_1": float(battle.network_team_mobilization_remaining.get(1, 30.0)),
		"battle_over": battle._battle_over,
		"winning_team": battle.battle_winning_team
	}


@rpc("authority", "call_remote", "reliable")
func _receive_full_state(entities: Array, resources: Dictionary) -> void:
	if is_authority or not active:
		return
	var received_ids: Dictionary = {}
	for descriptor_value in entities:
		var descriptor: Dictionary = descriptor_value
		var entity_id := int(descriptor.get("id", 0))
		if entity_id <= 0:
			continue
		received_ids[entity_id] = true
		var unit = _replica_entities.get(entity_id)
		if unit == null or not is_instance_valid(unit):
			unit = battle._spawn_definition(
				descriptor.get("definition", {}).duplicate(true),
				int(descriptor.get("team", 0)),
				Vector2(float(descriptor.get("x", 0.0)), float(descriptor.get("y", 390.0)))
			)
			unit.network_entity_id = entity_id
			unit.set_process(false)
			_replica_entities[entity_id] = unit
			_replica_targets[entity_id] = unit.position
			_register_replica_reference(unit)
		_apply_unit_state(unit, descriptor, unit.network_applied_animation_serial < 0)
	for entity_id in _replica_entities.keys():
		if received_ids.has(entity_id):
			continue
		var removed = _replica_entities[entity_id]
		_unregister_replica_reference(removed)
		if is_instance_valid(removed):
			removed.queue_free()
		_replica_entities.erase(entity_id)
		_replica_targets.erase(entity_id)
	battle.network_team_supply[0] = float(resources.get("supply_0", 0.0))
	battle.network_team_supply[1] = float(resources.get("supply_1", 0.0))
	battle.network_team_supply_cap[0] = float(resources.get("cap_0", 1000.0))
	battle.network_team_supply_cap[1] = float(resources.get("cap_1", 1000.0))
	battle.network_team_supply_rate[0] = float(resources.get("rate_0", 8.0))
	battle.network_team_supply_rate[1] = float(resources.get("rate_1", 8.0))
	battle.network_team_population_bonus[0] = int(resources.get("population_bonus_0", 0))
	battle.network_team_population_bonus[1] = int(resources.get("population_bonus_1", 0))
	battle.network_team_kills[0] = int(resources.get("kills_0", 0))
	battle.network_team_kills[1] = int(resources.get("kills_1", 0))
	battle.network_team_hero_deaths[0] = int(resources.get("hero_deaths_0", 0))
	battle.network_team_hero_deaths[1] = int(resources.get("hero_deaths_1", 0))
	battle.network_team_current_hero_kill_streak[0] = int(resources.get("current_hero_kill_streak_0", 0))
	battle.network_team_current_hero_kill_streak[1] = int(resources.get("current_hero_kill_streak_1", 0))
	battle.network_team_highest_hero_kill_streak[0] = int(resources.get("highest_hero_kill_streak_0", 0))
	battle.network_team_highest_hero_kill_streak[1] = int(resources.get("highest_hero_kill_streak_1", 0))
	battle.network_team_rosters[0] = resources.get("roster_0", []).duplicate()
	battle.network_team_rosters[1] = resources.get("roster_1", []).duplicate()
	battle.network_team_run_state[0] = resources.get("run_state_0", battle.run_state).duplicate(true)
	battle.network_team_run_state[1] = resources.get("run_state_1", battle.run_state).duplicate(true)
	battle.network_team_forge_levels[0] = resources.get("forge_levels_0", {}).duplicate(true)
	battle.network_team_forge_levels[1] = resources.get("forge_levels_1", {}).duplicate(true)
	battle.network_team_hero_respawn_remaining[0] = float(resources.get("hero_respawn_0", 0.0))
	battle.network_team_hero_respawn_remaining[1] = float(resources.get("hero_respawn_1", 0.0))
	battle.network_team_mobilization_stage[0] = int(resources.get("mobilization_stage_0", 0))
	battle.network_team_mobilization_stage[1] = int(resources.get("mobilization_stage_1", 0))
	battle.network_team_mobilization_remaining[0] = float(resources.get("mobilization_remaining_0", 30.0))
	battle.network_team_mobilization_remaining[1] = float(resources.get("mobilization_remaining_1", 30.0))
	battle._apply_network_local_resources()
	battle._emit_stats()
	if bool(resources.get("battle_over", false)):
		battle.apply_network_result(int(resources.get("winning_team", -1)))


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _receive_entity_state(entities: Array) -> void:
	if is_authority or not active:
		return
	for values_value in entities:
		var values: Array = values_value
		if values.size() < 10:
			continue
		var entity_id := int(values[0])
		var unit = _replica_entities.get(entity_id)
		if unit == null or not is_instance_valid(unit):
			continue
		_replica_targets[entity_id] = Vector2(float(values[1]), float(values[2]))
		unit.hp = float(values[3])
		unit.shield = float(values[4])
		unit.spawn_protection_remaining = float(values[5])
		var animation_duration := float(values[10]) if values.size() >= 11 else -1.0
		unit.apply_network_animation(str(values[6]), int(values[7]), bool(values[8]), bool(values[9]), animation_duration)
		unit.queue_redraw()


func _apply_unit_state(unit, descriptor: Dictionary, snap_position := false) -> void:
	var target_position := Vector2(float(descriptor.get("x", unit.position.x)), float(descriptor.get("y", unit.position.y)))
	_replica_targets[unit.network_entity_id] = target_position
	if snap_position:
		unit.position = target_position
	unit.hp = float(descriptor.get("hp", unit.hp))
	unit.shield = float(descriptor.get("shield", unit.shield))
	unit.max_shield = float(descriptor.get("max_shield", maxf(unit.max_shield, unit.shield)))
	unit.spawn_protection_remaining = float(descriptor.get("protection", unit.spawn_protection_remaining))
	unit.apply_network_animation(
		str(descriptor.get("animation", "stand")),
		int(descriptor.get("animation_serial", 0)),
		bool(descriptor.get("facing_right", unit.team == 0)),
		bool(descriptor.get("animation_loop", true)),
		float(descriptor.get("animation_duration", -1.0))
	)
	unit.queue_redraw()


func _process_replica_interpolation(delta: float) -> void:
	var blend := 1.0 - exp(-18.0 * delta)
	for entity_id in _replica_entities.keys():
		var unit = _replica_entities.get(entity_id)
		if unit == null or not is_instance_valid(unit) or not _replica_targets.has(entity_id):
			continue
		var target_position: Vector2 = _replica_targets[entity_id]
		if unit.position.distance_to(target_position) > 260.0:
			unit.position = target_position
		else:
			unit.position = unit.position.lerp(target_position, blend)
	if battle.hero_respawn_remaining > 0.0:
		battle.hero_respawn_remaining = maxf(0.0, battle.hero_respawn_remaining - delta)
	if battle.mobilization_stage > 0:
		battle.mobilization_remaining = maxf(0.0, battle.mobilization_remaining - delta)
	_client_stats_remaining -= delta
	if _client_stats_remaining <= 0.0:
		_client_stats_remaining += 0.1
		battle._emit_stats()


func _on_network_visual_event(event_type: String, payload: Dictionary) -> void:
	if active and is_authority:
		_receive_visual_event.rpc(event_type, payload)


@rpc("authority", "call_remote", "unreliable_ordered", 2)
func _receive_visual_event(event_type: String, payload: Dictionary) -> void:
	if is_authority or not active:
		return
	match event_type:
		"projectile":
			battle.spawn_projectile(str(payload.get("id", "")), payload.get("from", Vector2.ZERO), payload.get("to", Vector2.ZERO))
		"effect":
			var follow_target = _replica_entities.get(int(payload.get("follow_id", 0)))
			battle.spawn_effect(str(payload.get("id", "")), payload.get("position", Vector2.ZERO), follow_target, float(payload.get("duration", -1.0)))
		"sound":
			battle.play_combat_sound(str(payload.get("id", "")), payload.get("position", Vector2.ZERO))


func _on_network_reward_earned(team_id: int, score: int, gold: int, gems: int) -> void:
	if not active or not is_authority:
		return
	var peer_id := _peer_for_team(team_id)
	if peer_id <= 0:
		return
	if peer_id == multiplayer.get_unique_id():
		_deliver_local_reward(score, gold, gems)
	elif peer_id in multiplayer.get_peers():
		_receive_reward.rpc_id(peer_id, score, gold, gems)


func _peer_for_team(team_id: int) -> int:
	var slot_key := "1" if team_id == 0 else "2"
	return int(match_config.get("slots", {}).get(slot_key, {}).get("peer_id", 0))


@rpc("authority", "call_remote", "reliable")
func _receive_reward(score: int, gold: int, gems: int) -> void:
	if is_authority or not active:
		return
	_deliver_local_reward(score, gold, gems)


func _deliver_local_reward(score: int, gold: int, gems: int) -> void:
	if score > 0:
		battle.score_earned.emit(score)
	if gold > 0:
		battle.gold_earned.emit(gold)
	if gems > 0:
		battle.gems_earned.emit(gems)


func _on_kill_milestone_reached(team_id: int, threshold: int, reward: Dictionary) -> void:
	if not active or not is_authority:
		return
	var peer_id := _peer_for_team(team_id)
	if peer_id > 0 and peer_id != multiplayer.get_unique_id() and peer_id in multiplayer.get_peers():
		_receive_kill_milestone.rpc_id(peer_id, threshold, reward)


@rpc("authority", "call_remote", "reliable")
func _receive_kill_milestone(threshold: int, reward: Dictionary) -> void:
	if is_authority or not active:
		return
	battle.kill_milestone_reached.emit(local_team, threshold, reward)


func _register_replica_reference(unit) -> void:
	if unit.kind == "castle":
		if unit.team == 0:
			battle.left_castle = unit
		else:
			battle.right_castle = unit
	elif unit.kind == "barracks":
		if unit.team == 0:
			battle.left_barracks = unit
		else:
			battle.right_barracks = unit
	elif unit.kind == "tower":
		var towers: Array = battle.left_towers if unit.team == 0 else battle.right_towers
		if unit not in towers:
			towers.append(unit)
	elif unit.kind == "hero":
		battle.network_heroes[unit.team] = unit
		if unit.team == local_team:
			battle.hero = unit


func _unregister_replica_reference(unit) -> void:
	if unit == null:
		return
	battle.allies.erase(unit)
	battle.enemies.erase(unit)
	battle.left_towers.erase(unit)
	battle.right_towers.erase(unit)
	if battle.left_castle == unit:
		battle.left_castle = null
	if battle.right_castle == unit:
		battle.right_castle = null
	if battle.left_barracks == unit:
		battle.left_barracks = null
	if battle.right_barracks == unit:
		battle.right_barracks = null
	if battle.hero == unit:
		battle.hero = null
