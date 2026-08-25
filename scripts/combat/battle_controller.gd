class_name BattleController
extends Node2D

const GameLocalization = preload("res://scripts/i18n/game_localization.gd")

signal score_earned(amount: int)
signal gold_earned(amount: int)
signal gems_earned(amount: int)
signal stats_changed(snapshot: Dictionary)
signal battle_message(text: String)
signal boss_started
signal boss_ended
signal network_command_requested(command: String, payload: Dictionary)
signal network_visual_event(event_type: String, payload: Dictionary)
signal network_reward_earned(team_id: int, score: int, gold: int, gems: int)
signal battle_finished(result: Dictionary)
signal kill_milestone_reached(team_id: int, threshold: int, reward: Dictionary)

const CombatantScript = preload("res://scripts/combat/combatant.gd")
const ContentDatabaseScript = preload("res://scripts/data/content_database.gd")
const CombatVisualEffectScript = preload("res://scripts/visual/combat_visual_effect.gd")
const WORLD_WIDTH := 2400.0
const VIEW_WIDTH := 1280.0
const CAMERA_ZOOM_DEFAULT := 1.42
const CAMERA_ZOOM_MIN := 1.0
const CAMERA_ZOOM_MAX := 2.25
const CAMERA_ZOOM_STEP := 0.12
const ROAD_TOP := 270.0
const ROAD_BOTTOM := 565.0
const MOVE_RIPPLE_DURATION := 0.42
const SPATIAL_BUCKET_SIZE := 160.0
const SPATIAL_REBUILD_INTERVAL := 0.10
const MOBILE_PROJECTILE_LIMIT := 96
const MOBILE_EFFECT_LIMIT := 72
const DESKTOP_PROJECTILE_LIMIT := 180
const DESKTOP_EFFECT_LIMIT := 140
const ENEMY_CASTLE_MAX_HP := 10000000.0
const ENEMY_CASTLE_WALL_SHIELD := 50000.0
const ENEMY_CASTLE_BASE_DAMAGE_REDUCTION := 0.10
const ENEMY_CASTLE_DAMAGE_REDUCTION_PER_WAVE := 0.05
const ENEMY_CASTLE_MAX_DAMAGE_REDUCTION := 0.60
const ENEMY_CASTLE_HEAL_PER_WAVE := 500.0
const ENEMY_CASTLE_MAX_HEAL_PER_SECOND := 5000.0
const BARRACKS_MAX_HP := 500.0
const BARRACKS_WAVE_INTERVAL := 15.0
const BARRACKS_RESTORE_SECONDS := 60.0
const CASTLE_WALL_RESTORE_SECONDS := 30.0
const CASTLE_WALL_BASE_HP := 2400.0
const TOWER_MAX_HP := 3000.0
const TOWER_ATTACK_DAMAGE := 190.0
const TOWER_ATTACK_INTERVAL := 2.0
const TOWER_ATTACK_RANGE := 275.0
const ENEMY_TOWER_SPLASH_RADIUS := 110.0
const ENEMY_TOWER_SPLASH_DAMAGE_RATIO := 0.65
const ENEMY_CASTLE_SPAWN_MULTIPLIER := 2
const FIRST_BOSS_WAVE_INTERVAL := 35.0
const BOSS_MID_WAVE_INTERVAL := 18.0
const BOSS_END_WAVE_INTERVAL := 22.0
const BOSS_MECHANICS_PATH := "res://data/forge_mechanics.json"
const KILL_MILESTONE_INTERVAL := 100
const KILL_MILESTONE_REWARDS := {
	100: {"score": 500, "gold": 1000, "gems": 1},
	200: {"score": 1200, "gold": 2500, "gems": 2},
	300: {"score": 3000, "gold": 6000, "gems": 4},
	400: {"score": 5000, "gold": 10000, "gems": 6},
	500: {"score": 8000, "gold": 16000, "gems": 10}
}
const TOWER_AURA_RADIUS := TOWER_ATTACK_RANGE
const ENEMY_TOWER_MAX_HP_BONUS := 3500.0
const ENEMY_TOWER_MAX_SHIELD := 6000.0
const ENEMY_TOWER_REGENERATION := 350.0
const ENEMY_TOWER_ARMOR_RESISTANCE := 80.0
const ENEMY_TOWER_AURA_HEAL := 35.0
const ENEMY_TOWER_AURA_DEFENSE := 35.0
const ENEMY_TOWER_AURA_POWER := 70.0
const ENEMY_TOWER_AURA_LIFE_STEAL := 0.35

var rng := RandomNumberGenerator.new()
var allies: Array[Combatant] = []
var enemies: Array[Combatant] = []
var left_castle: Combatant
var right_castle: Combatant
var left_barracks: Combatant
var right_barracks: Combatant
var left_castle_wall: Combatant
var right_castle_wall: Combatant
var left_towers: Array[Combatant] = []
var right_towers: Array[Combatant] = []
var hero: Combatant
var content: ContentDatabase

var supply := 1000.0
var supply_cap := 1000.0
var supply_rate := 8.0
var elapsed := 0.0
var enemy_spawn_timer := 5.0
var barracks_wave_remaining := BARRACKS_WAVE_INTERVAL
var left_barracks_restore_remaining := 0.0
var right_barracks_restore_remaining := 0.0
var left_castle_wall_restore_remaining := 0.0
var right_castle_wall_restore_remaining := 0.0
var boss_spawn_timer := FIRST_BOSS_WAVE_INTERVAL
var enemy_wave := 1
var boss_wave := 0
var active_bosses_in_wave := 0
var boss_phase := "end"
var kills := 0
var claimed_kill_milestones: Dictionary = {}
var population_current := 0
var population_cap_base := 20
var population_cap_bonus := 0
var population_reward_stage := 0
var supply_reward_stage := 0
var emergency_supply_stage := 0
var hero_training_stage := 0
var hero_vitality_stage := 0
var multi_shot_stage := 0
var hero_multishot_stage := 0
var castle_wall_stage := 0
var healing_domain_stage := 0
var kill_gold_stage := 0
var gem_drop_stage := 0
var mobilization_stage := 0
var tower_aegis_stage := 0
var tower_fortification_stage := 0
var tower_shield_bonus := 0.0
var tower_regeneration_per_second := 0.0
var tower_max_hp_bonus := 0.0
var tower_armor_bonus := 0.0
var tower_magic_resistance_bonus := 0.0
var tower_guard_stage := 0
var tower_assault_stage := 0
var tower_aura_heal_per_second := 0.0
var tower_aura_defense_bonus := 0.0
var tower_aura_power_bonus := 0.0
var tower_aura_life_steal := 0.0
var mobilization_remaining := 30.0
var mobilization_interval := 30.0
var hero_respawn_remaining := 0.0
var hero_respawn_seconds := 30.0
var hero_move_marker_x := -1.0
var move_ripple_position := Vector2.ZERO
var move_ripple_remaining := 0.0
var selected_hero_id := "dark_paladin"
var hero_available_skill_ids: Array[String] = []
var hero_skill_ids: Array[String] = []
var hero_unit_roster: Array[String] = []
var unit_forge_levels: Dictionary = {}
var skill_cooldowns: Dictionary = {}
var hero_skill_stages: Dictionary = {}
var unholy_rage_remaining := 0.0
var _aura_timer := 1.0
var _castle_aura_timer := 1.0
var world_camera: Camera2D
var camera_zoom := CAMERA_ZOOM_DEFAULT
var _touch_points: Dictionary = {}
var _pinch_last_distance := 0.0
var _pointer_down := false
var _pointer_started_on_road := false
var _pointer_dragged := false
var _pointer_travel := 0.0
var _stats_timer := 0.0
var _battle_over := false
var battle_winning_team := -1
var hero_deaths := 0
var current_hero_kill_streak := 0
var highest_hero_kill_streak := 0
var _has_original_background := false
var _sound_last_played: Dictionary = {}
var _spatial_buckets: Dictionary = {0: {}, 1: {}}
var _spatial_rebuild_remaining := 0.0
var _spatial_index_ready := false
var _active_projectile_visuals := 0
var _active_effect_visuals := 0
var _active_sound_players := 0
var _mobile_runtime := false
var _hero_double_cast_replay := false
var _boss_mechanics: Array[Dictionary] = []
var network_mode := false
var network_authority := false
var network_replica := false
var network_local_team := 0
var network_match_config: Dictionary = {}
var network_heroes: Dictionary = {}
var network_team_rosters: Dictionary = {0: [], 1: []}
var network_team_supply: Dictionary = {0: 1000.0, 1: 1000.0}
var network_team_supply_cap: Dictionary = {0: 1000.0, 1: 1000.0}
var network_team_supply_rate: Dictionary = {0: 8.0, 1: 8.0}
var network_team_population_bonus: Dictionary = {0: 0, 1: 0}
var network_team_kills: Dictionary = {0: 0, 1: 0}
var network_team_claimed_kill_milestones: Dictionary = {0: {}, 1: {}}
var network_team_hero_deaths: Dictionary = {0: 0, 1: 0}
var network_team_current_hero_kill_streak: Dictionary = {0: 0, 1: 0}
var network_team_highest_hero_kill_streak: Dictionary = {0: 0, 1: 0}
var network_team_run_state: Dictionary = {}
var network_team_card_stages: Dictionary = {0: {}, 1: {}}
var network_team_forge_levels: Dictionary = {0: {}, 1: {}}
var network_team_hero_respawn_remaining: Dictionary = {0: 0.0, 1: 0.0}
var network_team_mobilization_stage: Dictionary = {0: 0, 1: 0}
var network_team_mobilization_remaining: Dictionary = {0: 30.0, 1: 30.0}
var network_next_entity_id := 1

var run_state := {
	"unit_damage_mult": 1.0,
	"unit_hp_mult": 1.0,
	"unit_flat_hp_bonus": 0.0,
	"unit_armor_bonus": 0.0,
	"unit_magic_resistance_bonus": 0.0,
	"hero_damage_mult": 1.0,
	"hero_hp_mult": 1.0,
	"hero_flat_hp_bonus": 0.0,
	"ranged_damage_mult": 1.0,
	"melee_damage_mult": 1.0,
	"ranged_range_mult": 1.0,
	"unit_heal_mult": 1.0,
	"area_radius_mult": 1.0,
	"unit_poison_mult": 1.0,
	"summon_power_mult": 1.0,
	"control_duration_mult": 1.0,
	"attack_speed_mult": 1.0,
	"spawn_cost_mult": 1.0,
	"score_mult": 1.0,
	"crit_chance": 0.0,
	"bleed_dps": 0.0,
	"bleed_max_hp_ratio": 0.0,
	"split_shot": 0,
	"hero_multishot_chance": 0.0,
	"rune_mark": 0,
	"death_echo": 0.0,
	"field_supply": 0.0,
	"field_supply_ratio": 0.0,
	"spawn_shield": 0.0,
	"immortal_chance": 0.0,
	"hero_aura_heal": 0.0,
	"hero_aura_max_hp_ratio": 0.0,
	"hero_aura_stage": 0,
	"hero_damage_reduction": 0.0,
	"tower_life_steal_stage": 0,
	"tower_life_steal_ratio": 0.0,
	"grievous_wounds_stage": 0,
	"grievous_wounds_ratio": 0.0,
	"melee_reflect": 0.0,
	"hero_attack_speed_mult": 1.0,
	"strong_shot_chance": 0.0,
	"area_attack_chance": 0.0,
	"hero_range_bonus": 0.0,
	"castle_heal_per_second": 0.0,
	"castle_heal_max_hp_ratio": 0.0,
	"ranged_damage_reduction": 0.0,
	"kill_gold_ratio": 0.0,
	"gem_drop_chance": 0.0,
	"gem_double_chance": 0.0,
	"status_immunity_chance": 0.0,
	"forge_success_bonus": 0.0,
	"double_cast_chance": 0.0,
	"market_gold_discount": 0.0
}

var definitions := {
	"castle": {"id": "castle", "kind": "castle", "name": GameLocalization.text("城堡"), "hp": 1200.0, "damage": 0.0, "range": 0.0, "interval": 10.0, "speed": 0.0, "score": 0, "population": 0, "can_move": false},
	"enemy": {"kind": "enemy", "name": GameLocalization.text("敌军"), "hp": 105.0, "damage": 13.0, "range": 46.0, "interval": 1.15, "speed": 32.0, "score": 10},
	"enemy_archer": {"kind": "enemy_archer", "name": GameLocalization.text("敌弓手"), "hp": 78.0, "damage": 12.0, "range": 160.0, "interval": 1.35, "speed": 27.0, "score": 12},
	"elite": {"kind": "elite", "name": GameLocalization.text("精英"), "hp": 310.0, "damage": 25.0, "range": 55.0, "interval": 1.0, "speed": 26.0, "score": 45}
}


func _ready() -> void:
	rng.randomize()
	_mobile_runtime = OS.has_feature("mobile") or OS.get_name() == "Android"
	content = ContentDatabaseScript.new()
	content.load_all()
	_load_boss_mechanics()
	_configure_builtin_combatants()
	population_cap_base = int(content.meta_settings.get("population_cap", 20))
	for unit_id in content.units:
		definitions[unit_id] = _prepare_combat_stats(content.get_unit(unit_id))
	_configure_hero(selected_hero_id)
	_setup_camera()
	_setup_original_background()
	left_castle = _spawn_definition(_castle_definition(0), 0, Vector2(92, 390))
	right_castle = _spawn_definition(_castle_definition(1), 1, Vector2(WORLD_WIDTH - 92.0, 390))
	_fortify_enemy_castle()
	_spawn_lane_structures()
	hero = _spawn("hero", 0, Vector2(190, 390))
	queue_redraw()


func configure_network_match(config: Dictionary, local_role: String, is_authority: bool) -> void:
	network_mode = true
	network_authority = is_authority
	network_replica = not is_authority
	network_local_team = 1 if local_role == "slot2" else 0
	network_match_config = config.duplicate(true)
	network_next_entity_id = 1
	_battle_over = false
	battle_winning_team = -1
	hero_deaths = 0
	current_hero_kill_streak = 0
	highest_hero_kill_streak = 0
	elapsed = 0.0
	enemy_spawn_timer = 999999.0
	boss_spawn_timer = 999999.0
	barracks_wave_remaining = BARRACKS_WAVE_INTERVAL
	left_barracks_restore_remaining = 0.0
	right_barracks_restore_remaining = 0.0
	_clear_network_world()
	var slots: Dictionary = config.get("slots", {})
	var slot1: Dictionary = slots.get("1", {})
	var slot2: Dictionary = slots.get("2", {})
	var hero0_id := str(slot1.get("hero_id", "dark_paladin"))
	var hero1_id := str(slot2.get("hero_id", "dark_paladin"))
	network_team_rosters[0] = content.get_hero(hero0_id).get("unit_roster", []).duplicate()
	network_team_rosters[1] = content.get_hero(hero1_id).get("unit_roster", []).duplicate()
	var rules: Dictionary = config.get("rules", {})
	var initial_supply := float(rules.get("initial_supply", 1000.0))
	var initial_cap := float(rules.get("initial_supply_cap", 1000.0))
	network_team_supply = {0: initial_supply, 1: initial_supply}
	network_team_supply_cap = {0: initial_cap, 1: initial_cap}
	network_team_supply_rate = {0: supply_rate, 1: supply_rate}
	network_team_population_bonus = {0: 0, 1: 0}
	network_team_kills = {0: 0, 1: 0}
	network_team_claimed_kill_milestones = {0: {}, 1: {}}
	network_team_hero_deaths = {0: 0, 1: 0}
	network_team_current_hero_kill_streak = {0: 0, 1: 0}
	network_team_highest_hero_kill_streak = {0: 0, 1: 0}
	network_team_run_state = {0: run_state.duplicate(true), 1: run_state.duplicate(true)}
	network_team_card_stages = {0: {}, 1: {}}
	network_team_forge_levels = {0: {}, 1: {}}
	network_team_hero_respawn_remaining = {0: 0.0, 1: 0.0}
	network_team_mobilization_stage = {0: 0, 1: 0}
	network_team_mobilization_remaining = {0: mobilization_interval, 1: mobilization_interval}
	population_cap_base = int(rules.get("initial_population_limit", 25))
	population_cap_bonus = 0
	var local_hero_id := hero1_id if network_local_team == 1 else hero0_id
	_configure_hero(local_hero_id)
	hero_skill_ids.clear()
	hero_skill_stages.clear()
	skill_cooldowns.clear()
	if is_authority:
		left_castle = _spawn_definition(_castle_definition(0), 0, Vector2(92, 390))
		right_castle = _spawn_definition(_castle_definition(1), 1, Vector2(WORLD_WIDTH - 92.0, 390))
		_spawn_lane_structures()
		var hero0_definition := content.get_hero(hero0_id)
		hero0_definition["manual_control"] = true
		hero0_definition["visual_scale"] = 1.15
		var hero1_definition := content.get_hero(hero1_id)
		hero1_definition["manual_control"] = true
		hero1_definition["visual_scale"] = 1.15
		network_heroes[0] = _spawn_definition(hero0_definition, 0, Vector2(190, 390))
		network_heroes[1] = _spawn_definition(hero1_definition, 1, Vector2(WORLD_WIDTH - 190.0, 390))
		hero = network_heroes.get(network_local_team)
	else:
		left_castle = null
		right_castle = null
		left_barracks = null
		right_barracks = null
	_apply_network_local_resources()
	if world_camera != null:
		var visible_half_width := VIEW_WIDTH / camera_zoom * 0.5
		world_camera.position.x = WORLD_WIDTH - visible_half_width if network_local_team == 1 else visible_half_width
	_emit_stats()
	queue_redraw()


func _clear_network_world() -> void:
	for unit in allies + enemies:
		if is_instance_valid(unit):
			unit.queue_free()
	allies.clear()
	enemies.clear()
	left_towers.clear()
	right_towers.clear()
	network_heroes.clear()
	left_castle = null
	right_castle = null
	left_barracks = null
	right_barracks = null
	hero = null
	population_current = 0


func _apply_network_local_resources() -> void:
	if not network_mode:
		return
	supply = float(network_team_supply.get(network_local_team, 0.0))
	supply_cap = float(network_team_supply_cap.get(network_local_team, 1000.0))
	supply_rate = float(network_team_supply_rate.get(network_local_team, 8.0))
	population_cap_bonus = int(network_team_population_bonus.get(network_local_team, 0))
	kills = int(network_team_kills.get(network_local_team, 0))
	hero_deaths = int(network_team_hero_deaths.get(network_local_team, 0))
	current_hero_kill_streak = int(network_team_current_hero_kill_streak.get(network_local_team, 0))
	highest_hero_kill_streak = int(network_team_highest_hero_kill_streak.get(network_local_team, 0))
	hero_respawn_remaining = float(network_team_hero_respawn_remaining.get(network_local_team, 0.0))
	mobilization_stage = int(network_team_mobilization_stage.get(network_local_team, 0))
	mobilization_remaining = float(network_team_mobilization_remaining.get(network_local_team, mobilization_interval))
	population_current = get_network_population(network_local_team)
	hero_unit_roster.clear()
	for unit_id in network_team_rosters.get(network_local_team, []):
		hero_unit_roster.append(str(unit_id))
	var local_state: Dictionary = network_team_run_state.get(network_local_team, {})
	for unlocked_id in local_state.get("unlocked_skills", []):
		var skill_id := str(unlocked_id)
		if skill_id not in hero_skill_ids:
			hero_skill_ids.append(skill_id)
			skill_cooldowns[skill_id] = 0.0
		hero_skill_stages[skill_id] = int(local_state.get("skill_stage_%s" % skill_id, 1))


func get_network_population(team_id: int) -> int:
	var units: Array[Combatant] = allies if team_id == 0 else enemies
	var total := 0
	for unit in units:
		if is_instance_valid(unit) and not unit.dead:
			total += unit.population
	return total


func request_network_spawn(team_id: int, unit_id: String, star_level: int = 1) -> bool:
	if not network_mode or not network_authority or team_id not in [0, 1]:
		return false
	if unit_id not in network_team_rosters.get(team_id, []) or not definitions.has(unit_id):
		return false
	star_level = clampi(star_level, 1, 3)
	var cost := get_unit_spawn_cost(unit_id, star_level, team_id)
	if float(network_team_supply.get(team_id, 0.0)) < cost:
		return false
	var definition: Dictionary = _make_starred_unit_definition(definitions[unit_id], star_level)
	if get_network_population(team_id) + int(definition.get("population", 1)) > get_network_population_cap(team_id):
		return false
	network_team_supply[team_id] = float(network_team_supply[team_id]) - cost
	var direction := 1.0 if team_id == 0 else -1.0
	var origin_x := 130.0 if team_id == 0 else WORLD_WIDTH - 130.0
	definition["spawn_protection"] = 1.0
	_spawn_definition(definition, team_id, Vector2(origin_x + direction * rng.randf_range(0.0, 12.0), 390 + rng.randf_range(-16.0, 16.0)))
	_apply_network_local_resources()
	return true


func command_network_hero_move(team_id: int, target_x: float) -> bool:
	var network_hero: Combatant = network_heroes.get(team_id)
	if network_hero == null or not is_instance_valid(network_hero) or network_hero.dead:
		return false
	var clamped_x := clampf(target_x, 120.0, WORLD_WIDTH - 120.0)
	network_hero.issue_move_order(clamped_x)
	if team_id == network_local_team:
		hero_move_marker_x = clamped_x
		move_ripple_position = Vector2(clamped_x, 448.0)
		move_ripple_remaining = MOVE_RIPPLE_DURATION
		queue_redraw()
	return true


func get_network_population_cap(team_id: int) -> int:
	return population_cap_base + int(network_team_population_bonus.get(team_id, 0))


func _process(delta: float) -> void:
	if move_ripple_remaining > 0.0:
		move_ripple_remaining = maxf(0.0, move_ripple_remaining - delta)
		queue_redraw()
	if network_replica:
		return
	_update_spatial_index(delta)
	if network_mode:
		_process_network_authority(delta)
		return
	if _battle_over:
		return
	elapsed += delta
	for skill_id in skill_cooldowns.keys():
		skill_cooldowns[skill_id] = maxf(0.0, float(skill_cooldowns[skill_id]) - delta)
	unholy_rage_remaining = maxf(0.0, unholy_rage_remaining - delta)
	_aura_timer -= delta
	if _aura_timer <= 0.0:
		_aura_timer = 1.0
		_apply_hero_aura()
	_castle_aura_timer -= delta
	if _castle_aura_timer <= 0.0:
		_castle_aura_timer = 1.0
		_apply_castle_healing_domain()
		_apply_tower_guard_aura()
	if hero_respawn_remaining > 0.0:
		hero_respawn_remaining = maxf(0.0, hero_respawn_remaining - delta)
		if hero_respawn_remaining <= 0.0:
			hero = _spawn("hero", 0, Vector2(190, 390))
			battle_message.emit(GameLocalization.text("英雄已经重返战场"))
	if mobilization_stage > 0:
		mobilization_remaining -= delta
		while mobilization_remaining <= 0.0:
			mobilization_remaining += mobilization_interval
			_trigger_mobilization()
	supply = minf(supply_cap, supply + supply_rate * delta)
	_update_barracks(delta)
	_update_castle_walls(delta)
	enemy_spawn_timer -= delta
	if enemy_spawn_timer <= 0.0:
		for _spawn_index in ENEMY_CASTLE_SPAWN_MULTIPLIER:
			_spawn_enemy()
		var base_interval := 3.7 if elapsed < 45.0 else 2.7 if elapsed < 105.0 else 1.9
		var pressure := clampf((elapsed - 105.0) / 300.0, 0.0, 0.38)
		enemy_spawn_timer = rng.randf_range(base_interval * 0.86, base_interval * 1.14) * (1.0 - pressure)
	if active_bosses_in_wave <= 0:
		boss_spawn_timer -= delta
		if boss_spawn_timer <= 0.0:
			_spawn_boss(boss_phase)

	_stats_timer -= delta
	if _stats_timer <= 0.0:
		_stats_timer = 0.12
		_emit_stats()


func _process_network_authority(delta: float) -> void:
	if not network_authority or _battle_over:
		return
	elapsed += delta
	_aura_timer -= delta
	if _aura_timer <= 0.0:
		_aura_timer = 1.0
		_apply_network_hero_aura(0)
		_apply_network_hero_aura(1)
	for team_id in [0, 1]:
		network_team_supply[team_id] = minf(
			float(network_team_supply_cap.get(team_id, 1000.0)),
			float(network_team_supply.get(team_id, 1000.0)) + float(network_team_supply_rate.get(team_id, 8.0)) * delta
		)
		var respawn_remaining := float(network_team_hero_respawn_remaining.get(team_id, 0.0))
		if respawn_remaining > 0.0:
			respawn_remaining = maxf(0.0, respawn_remaining - delta)
			network_team_hero_respawn_remaining[team_id] = respawn_remaining
			if respawn_remaining <= 0.0:
				_respawn_network_hero(team_id)
		var team_mobilization_stage := int(network_team_mobilization_stage.get(team_id, 0))
		if team_mobilization_stage > 0:
			var team_mobilization_remaining := float(network_team_mobilization_remaining.get(team_id, mobilization_interval)) - delta
			while team_mobilization_remaining <= 0.0:
				team_mobilization_remaining += mobilization_interval
				_trigger_network_mobilization(team_id)
			network_team_mobilization_remaining[team_id] = team_mobilization_remaining
	_update_barracks(delta)
	_update_castle_walls(delta)
	_stats_timer -= delta
	if _stats_timer <= 0.0:
		_stats_timer = 0.12
		_apply_network_local_resources()
		_emit_stats()


func _respawn_network_hero(team_id: int) -> Combatant:
	if not network_authority or team_id not in [0, 1] or network_heroes.has(team_id):
		return null
	var hero_id := get_team_hero_id(team_id)
	var definition := content.get_hero(hero_id)
	definition["manual_control"] = true
	definition["visual_scale"] = 1.15
	definition["spawn_protection"] = 2.0
	var spawn_x := 190.0 if team_id == 0 else WORLD_WIDTH - 190.0
	var revived_hero := _spawn_definition(definition, team_id, Vector2(spawn_x, 390))
	network_heroes[team_id] = revived_hero
	if team_id == network_local_team:
		hero = revived_hero
	battle_message.emit(GameLocalization.text("%s英雄已复活") % (GameLocalization.text("联盟") if team_id == 0 else GameLocalization.text("亡灵")))
	return revived_hero


func _trigger_network_mobilization(team_id: int) -> int:
	var stage := int(network_team_mobilization_stage.get(team_id, 0))
	if stage <= 0 or _battle_over:
		return 0
	var summon_count: int = int([0, 1, 3, 5][mini(stage, 3)])
	var basic_melee: Array[String] = ["militia", "slasher", "zombie", "skeleton"]
	var basic_ranged: Array[String] = ["archer", "bugfiend"]
	var rare_melee: Array[String] = ["protector", "daredevil", "assassin", "treant", "ghoul", "deathsoul", "prisonknight", "gargoyle"]
	var rare_ranged: Array[String] = ["rifleman", "mortar", "gryphonrider", "corpsewagon", "golddragon"]
	var direction := 1.0 if team_id == 0 else -1.0
	var origin_x := 135.0 if team_id == 0 else WORLD_WIDTH - 135.0
	var spawned := 0
	for category in 2:
		for _index in summon_count:
			var pool: Array[String] = basic_melee if category == 0 else basic_ranged
			var star_level := 1
			if stage >= 3:
				if rng.randf() < 0.32:
					pool = rare_melee if category == 0 else rare_ranged
				var star_roll := rng.randf()
				star_level = 3 if star_roll < 0.05 else 2 if star_roll < 0.24 else 1
			var unit_id := str(pool[rng.randi_range(0, pool.size() - 1)])
			var definition: Dictionary = definitions.get(unit_id, {}).duplicate(true)
			if definition.is_empty() or get_network_population(team_id) + int(definition.get("population", 1)) > get_network_population_cap(team_id):
				continue
			definition = _make_starred_unit_definition(definition, star_level)
			definition["spawn_protection"] = 1.0
			_spawn_definition(definition, team_id, Vector2(origin_x + direction * rng.randf_range(0.0, 18.0), 390 + rng.randf_range(-20.0, 20.0)))
			spawned += 1
	return spawned


func get_unit_spawn_cost(kind: String, star_level: int = 1, team_id: int = -1) -> int:
	if not definitions.has(kind):
		return 0
	var base_cost := float(definitions[kind].get("supply_cost", 20.0))
	var star_cost_multiplier := float({1: 1.0, 2: 2.0, 3: 5.0}.get(clampi(star_level, 1, 3), 1.0))
	var state := get_team_run_state(network_local_team if team_id < 0 and network_mode else maxi(0, team_id))
	return ceili(base_cost * float(state["spawn_cost_mult"]) * star_cost_multiplier)


func request_spawn(kind: String, star_level: int = 1) -> bool:
	if kind == "soldier":
		kind = "militia"
	if not definitions.has(kind):
		battle_message.emit(GameLocalization.text("尚未配置该兵种：") + kind)
		return false
	star_level = clampi(star_level, 1, 3)
	var definition: Dictionary = definitions[kind]
	var cost := get_unit_spawn_cost(kind, star_level)
	if supply < cost or _battle_over:
		battle_message.emit(GameLocalization.text("补给不足，需要 %d") % cost)
		return false
	var required_population := int(definition.get("population", 1))
	if population_current + required_population > get_population_cap():
		battle_message.emit(GameLocalization.text("人口已达上限，可通过扩编卡提高上限"))
		return false
	supply -= cost
	_spawn_definition(_make_starred_unit_definition(definition, star_level), 0, Vector2(130 + rng.randf_range(-8.0, 8.0), 390 + rng.randf_range(-16.0, 16.0)))
	return true


func _make_starred_unit_definition(source: Dictionary, star_level: int) -> Dictionary:
	var definition := _prepare_combat_stats(source)
	star_level = clampi(star_level, 1, 3)
	definition["star"] = star_level
	var multiplier := get_star_stat_multiplier(str(definition.get("rarity", "common")), star_level)
	_apply_core_stat_multiplier(definition, multiplier)
	if star_level > 1:
		definition["name"] = "%s %s" % [str(definition.get("name", GameLocalization.text("兵种"))), "★".repeat(star_level)]
	return definition


func get_star_stat_multiplier(rarity: String, star_level: int) -> float:
	var table := {
		"common": [1.0, 1.15, 1.35],
		"rare": [1.0, 1.20, 1.50],
		"epic": [1.0, 1.30, 1.75],
		"legendary": [1.0, 1.40, 2.00]
	}
	var values: Array = table.get(rarity.to_lower(), table["common"])
	return float(values[clampi(star_level, 1, 3) - 1])


func get_enemy_wave_stat_multiplier(wave: int) -> float:
	# Waves 1-10 use base stats. Each later ten-wave bracket adds another 20%.
	return 1.0 + floori(maxi(0, wave - 1) / 10.0) * 0.20


func _apply_core_stat_multiplier(definition: Dictionary, multiplier: float) -> void:
	for stat_id in ["hp", "damage", "armor", "magic_resistance", "spell_power"]:
		definition[stat_id] = float(definition.get(stat_id, 0.0)) * multiplier


func _prepare_combat_stats(source: Dictionary) -> Dictionary:
	var definition := source.duplicate(true)
	var kind_id := str(definition.get("kind", "soldier"))
	var content_id := str(definition.get("id", ""))
	var unit_traits: Array = definition.get("traits", [])
	if not definition.has("rarity"):
		var supply_cost := int(definition.get("supply_cost", 0))
		definition["rarity"] = "legendary" if supply_cost >= 72 else "epic" if supply_cost >= 50 else "rare" if supply_cost >= 34 else "common"
	if not definition.has("armor"):
		var base_armor := 4.0
		if kind_id == "protector" or "armored" in unit_traits:
			base_armor = 28.0
		elif kind_id in ["soldier", "enemy", "elite", "boss"]:
			base_armor = 10.0
		elif kind_id in ["archer", "enemy_archer"]:
			base_armor = 6.0
		definition["armor"] = base_armor
	if not definition.has("magic_resistance"):
		var base_resistance := 7.0
		if kind_id in ["wizard", "priest"]:
			base_resistance = 18.0
		elif kind_id == "protector" or "armored" in unit_traits:
			base_resistance = 12.0
		elif kind_id in ["archer", "enemy_archer"]:
			base_resistance = 8.0
		definition["magic_resistance"] = base_resistance
	if not definition.has("damage_type"):
		var magic_unit_ids := ["banshee", "manaelemental", "iceelemental"]
		definition["damage_type"] = "magic" if kind_id in ["wizard", "priest"] or content_id in magic_unit_ids else "physical"
	if not definition.has("spell_power"):
		definition["spell_power"] = 25.0 if kind_id == "wizard" else 18.0 if kind_id == "priest" else 20.0 if str(definition.get("damage_type", "")) == "magic" else 0.0
	return definition


func _trigger_mobilization() -> int:
	if mobilization_stage <= 0 or _battle_over:
		return 0
	var summon_count: int = int([0, 1, 3, 5][mobilization_stage])
	var basic_melee: Array[String] = ["militia", "slasher", "zombie", "skeleton"]
	var basic_ranged: Array[String] = ["archer", "bugfiend"]
	var rare_melee: Array[String] = ["protector", "daredevil", "assassin", "treant", "ghoul", "deathsoul", "prisonknight", "gargoyle"]
	var rare_ranged: Array[String] = ["rifleman", "mortar", "gryphonrider", "corpsewagon", "golddragon"]
	var spawned := 0
	for category in 2:
		for _index in summon_count:
			var pool: Array[String] = basic_melee if category == 0 else basic_ranged
			var star_level := 1
			if mobilization_stage >= 3:
				var rare_roll := rng.randf()
				if rare_roll < 0.32:
					pool = rare_melee if category == 0 else rare_ranged
				var star_roll := rng.randf()
				star_level = 3 if star_roll < 0.05 else 2 if star_roll < 0.24 else 1
			var unit_id := str(pool[rng.randi_range(0, pool.size() - 1)])
			var definition: Dictionary = definitions.get(unit_id, {})
			var required_population := int(definition.get("population", 1))
			if definition.is_empty() or population_current + required_population > get_population_cap():
				continue
			_spawn_definition(_make_starred_unit_definition(definition, star_level), 0, Vector2(135 + rng.randf_range(-12.0, 12.0), 390 + rng.randf_range(-20.0, 20.0)))
			spawned += 1
	if spawned > 0:
		battle_message.emit(GameLocalization.text("全员动员：自动召唤 %d 个单位") % spawned)
	else:
		battle_message.emit(GameLocalization.text("全员动员：人口已满，本轮未能召唤"))
	return spawned


func _spawn_enemy() -> Combatant:
	_update_enemy_castle_wave_scaling()
	var enemy_pool := _enemy_unit_pool_for_wave(enemy_wave)
	var kind := str(enemy_pool[rng.randi_range(0, enemy_pool.size() - 1)])
	var definition: Dictionary = _prepare_combat_stats(definitions[kind])
	var scale := 1.0 + elapsed / 300.0
	var enemy_star := _roll_enemy_star(enemy_wave)
	definition = _make_starred_unit_definition(definition, enemy_star)
	_apply_core_stat_multiplier(definition, get_enemy_wave_stat_multiplier(enemy_wave))
	definition["hp"] = float(definition["hp"]) * scale
	definition["damage"] = float(definition["damage"]) * 0.78 * (1.0 + elapsed / 420.0)
	var star_score_multiplier := 1.0 if enemy_star == 1 else 1.60 if enemy_star == 2 else 3.0
	definition["score"] = roundi(maxf(10.0, float(definition.get("supply_cost", 20)) * 0.72) * sqrt(scale) * star_score_multiplier)
	definition["spawn_protection"] = 1.5
	return _spawn_definition(definition, 1, Vector2(WORLD_WIDTH - 48.0 + rng.randf_range(-8.0, 18.0), 390 + rng.randf_range(-20.0, 20.0)))


func _enemy_unit_pool_for_wave(wave: int) -> Array[String]:
	var pool: Array[String] = ["militia", "archer", "slasher", "zombie", "bugfiend", "skeleton"]
	if wave >= 5:
		pool.append_array(["protector", "priest", "wizard", "rifleman", "ghoul", "poisonshade", "banshee", "beetlemage", "deathsoul"])
	if wave >= 10:
		pool.append_array(["mortar", "daredevil", "gryphonrider", "watergenie", "steamer", "assassin", "treant", "necromancer", "corpsewagon", "flameshade", "iceelemental"])
	if wave >= 12:
		# Original black-market roster.
		pool.append_array(["prisonknight", "meatgolem", "skeletonmage", "gargoyle"])
	if wave >= 18:
		pool.append("golddragon")
	return pool


func get_enemy_star_chances(wave: int) -> Dictionary:
	if wave <= 15:
		return {"two_star": 0.0, "three_star": 0.0}
	if wave <= 20:
		return {"two_star": 0.08 + (wave - 16) * 0.03, "three_star": 0.0}
	return {
		"two_star": minf(0.55, 0.22 + (wave - 21) * 0.012),
		"three_star": minf(0.30, 0.03 + (wave - 21) * 0.008)
	}


func _roll_enemy_star(wave: int) -> int:
	var chances := get_enemy_star_chances(wave)
	var roll := rng.randf()
	var three_star := float(chances.get("three_star", 0.0))
	if roll < three_star:
		return 3
	if roll < three_star + float(chances.get("two_star", 0.0)):
		return 2
	return 1


func get_boss_count_for_wave(wave: int, phase := "end") -> int:
	wave = maxi(1, wave)
	if phase == "mid":
		return 0 if wave <= 1 else floori(float(wave) / 2.0)
	return ceili(float(wave) / 2.0)


func get_boss_star_chances(wave: int) -> Dictionary:
	# Keep boss stars consistent with the enemy-star rule already shown to players:
	# two-star from wave 16 and three-star from wave 21.
	return get_enemy_star_chances(wave)


func _roll_boss_star(wave: int) -> int:
	var chances := get_boss_star_chances(wave)
	var roll := rng.randf()
	var three_star := float(chances.get("three_star", 0.0))
	if roll < three_star:
		return 3
	if roll < three_star + float(chances.get("two_star", 0.0)):
		return 2
	return 1


func _load_boss_mechanics() -> void:
	_boss_mechanics.clear()
	if not FileAccess.file_exists(BOSS_MECHANICS_PATH):
		return
	var file := FileAccess.open(BOSS_MECHANICS_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		return
	for raw_mechanic in parsed.get("mechanics", []):
		if raw_mechanic is Dictionary:
			_boss_mechanics.append(GameLocalization.localize_entry(raw_mechanic, "forge_mechanics"))


func _apply_random_boss_mechanic(definition: Dictionary) -> void:
	var original_traits: Array[String] = []
	for trait_id in definition.get("traits", []):
		original_traits.append(str(trait_id))
	var eligible: Array[Dictionary] = []
	for mechanic in _boss_mechanics:
		var mechanic_traits: Array = mechanic.get("traits", [])
		# A self-destruct roll would erase a boss at first contact instead of
		# creating an interesting full-star encounter.
		if "self_destruct" in mechanic_traits:
			continue
		var duplicates_existing_trait := false
		for trait_id in mechanic_traits:
			if str(trait_id) in original_traits:
				duplicates_existing_trait = true
				break
		if not duplicates_existing_trait:
			eligible.append(mechanic)
	if eligible.is_empty():
		return
	var selected: Dictionary = eligible[rng.randi_range(0, eligible.size() - 1)]
	var combined_traits: Array = definition.get("traits", []).duplicate()
	for trait_id in selected.get("traits", []):
		if str(trait_id) not in combined_traits:
			combined_traits.append(str(trait_id))
	definition["traits"] = combined_traits
	var combined_values: Dictionary = definition.get("trait_values", {}).duplicate(true)
	combined_values.merge(selected.get("trait_values", {}), true)
	definition["trait_values"] = combined_values
	if selected.has("projectile"):
		definition["projectile"] = str(selected["projectile"])
	definition["bonus_mechanic_id"] = str(selected.get("id", ""))
	definition["bonus_mechanic_name"] = str(selected.get("name", GameLocalization.text("专属机制")))
	definition["name"] = "%s【%s】" % [str(definition.get("name", "Boss")), str(definition["bonus_mechanic_name"])]


func _build_boss_definition(boss_id: String, wave: int, boss_index: int, forced_star: int = 0) -> Dictionary:
	var definition: Dictionary = _prepare_combat_stats(definitions[boss_id])
	definition["rarity"] = "legendary"
	var boss_star := clampi(forced_star, 1, 3) if forced_star > 0 else _roll_boss_star(wave)
	definition = _make_starred_unit_definition(definition, boss_star)
	_apply_core_stat_multiplier(definition, get_enemy_wave_stat_multiplier(wave))
	var scale_multiplier := 1.0 + (wave - 1) * 0.32
	definition["hp"] = float(definition["hp"]) * scale_multiplier
	definition["damage"] = float(definition["damage"]) * (1.0 + (wave - 1) * 0.18)
	var star_score_multiplier := 1.0 if boss_star == 1 else 1.6 if boss_star == 2 else 3.0
	definition["score"] = roundi(float(definition["score"]) * sqrt(scale_multiplier) * star_score_multiplier)
	definition["boss_wave_number"] = wave
	definition["boss_index_in_wave"] = boss_index
	if boss_star == 3:
		_apply_random_boss_mechanic(definition)
	definition["name"] = GameLocalization.text("%s · 第%d波") % [str(definition.get("name", "Boss")), wave]
	return definition


func _spawn_boss(phase := "") -> Combatant:
	if phase.is_empty():
		phase = boss_phase
	boss_phase = phase
	boss_wave += 1
	var boss_ids := ["boss_quaker", "boss_guardian", "boss_nergal", "boss_treantlord", "boss_shadowmoon", "boss_bloodvortex"]
	var count := get_boss_count_for_wave(enemy_wave, boss_phase)
	active_bosses_in_wave = count
	var first_boss: Combatant = null
	var spawned_names: Array[String] = []
	var available_boss_ids := boss_ids.duplicate()
	for boss_index in count:
		if available_boss_ids.is_empty():
			available_boss_ids = boss_ids.duplicate()
		var boss_id := str(available_boss_ids.pop_at(rng.randi_range(0, available_boss_ids.size() - 1)))
		var definition := _build_boss_definition(boss_id, enemy_wave, boss_index)
		definition["spawn_protection"] = 2.0
		var spawn_position := Vector2(WORLD_WIDTH - 48.0 + boss_index * 16.0, 382.0 + (boss_index % 3 - 1) * 20.0)
		var boss := _spawn_definition(definition, 1, spawn_position)
		if first_boss == null:
			first_boss = boss
		spawned_names.append(str(definition["name"]))
	battle_message.emit(GameLocalization.text("第%d波%s Boss 来袭（%d只）：%s") % [enemy_wave, GameLocalization.text("中场") if boss_phase == "mid" else GameLocalization.text("波尾"), count, "、".join(spawned_names)])
	if first_boss != null:
		play_combat_sound("boss_roar", first_boss.position)
	boss_started.emit()
	return first_boss


func _spawn(kind: String, team_id: int, spawn_position: Vector2) -> Combatant:
	return _spawn_definition(definitions[kind], team_id, spawn_position)


func _spawn_definition(definition: Dictionary, team_id: int, spawn_position: Vector2) -> Combatant:
	var combat_definition := _prepare_combat_stats(definition)
	var unit: Combatant = CombatantScript.new()
	add_child(unit)
	unit.setup(combat_definition, self, team_id, spawn_position)
	if network_mode and network_authority:
		unit.network_entity_id = network_next_entity_id
		network_next_entity_id += 1
	var team_state := get_team_run_state(team_id)
	if (team_id == 0 or network_mode) and unit.kind == "hero":
		unit.attack_range += float(team_state.get("hero_range_bonus", 0.0))
	if (team_id == 0 or network_mode) and is_ranged_attacker(unit):
		unit.attack_range *= float(team_state.get("ranged_range_mult", 1.0))
	unit.died.connect(_on_combatant_died)
	if team_id == 0:
		allies.append(unit)
		population_current += unit.population
	else:
		enemies.append(unit)
	_register_unit_in_spatial_index(unit)
	if unit.spawn_protection_remaining > 0.0:
		spawn_effect("barrier", unit.position + Vector2(0, -42), unit, unit.spawn_protection_remaining)
	return unit


func command_hero_move(target_x: float) -> bool:
	if hero == null or not is_instance_valid(hero) or hero.dead or _battle_over:
		if hero_respawn_remaining > 0.0:
			battle_message.emit(GameLocalization.text("英雄将在 %.1f 秒后复活") % hero_respawn_remaining)
		return false
	hero_move_marker_x = clampf(target_x, 120.0, WORLD_WIDTH - 120.0)
	move_ripple_position = Vector2(hero_move_marker_x, 448.0)
	move_ripple_remaining = MOVE_RIPPLE_DURATION
	hero.issue_move_order(hero_move_marker_x)
	queue_redraw()
	return true


func select_hero(hero_id: String) -> bool:
	if not content.heroes.has(hero_id):
		return false
	if hero != null and is_instance_valid(hero):
		allies.erase(hero)
		if hero.died.is_connected(_on_combatant_died):
			hero.died.disconnect(_on_combatant_died)
		hero.queue_free()
	hero = null
	hero_respawn_remaining = 0.0
	hero_move_marker_x = -1.0
	move_ripple_remaining = 0.0
	hero_skill_ids.clear()
	hero_skill_stages.clear()
	skill_cooldowns.clear()
	_configure_hero(hero_id)
	_replace_castles_for_selected_hero()
	_replace_lane_structures_for_selected_hero()
	hero = _spawn("hero", 0, Vector2(190, 390))
	battle_message.emit(GameLocalization.text("已选择英雄：") + str(definitions["hero"].get("name", hero_id)))
	_emit_stats()
	return true


func _configure_hero(hero_id: String) -> void:
	selected_hero_id = hero_id
	var definition := content.get_hero(hero_id)
	definition["manual_control"] = true
	definition["visual_scale"] = 1.15
	definitions["hero"] = definition
	hero_respawn_seconds = float(definition.get("respawn_seconds", 30.0))
	hero_available_skill_ids.clear()
	for skill_id in definition.get("skills", []):
		hero_available_skill_ids.append(str(skill_id))
	hero_unit_roster.clear()
	for unit_id in definition.get("unit_roster", []):
		hero_unit_roster.append(str(unit_id))


func _configure_builtin_combatants() -> void:
	definitions["enemy"] = {
		"id": "enemy_ghoul", "kind": "enemy", "name": GameLocalization.text("食尸鬼"), "hp": 105.0, "damage": 13.0,
		"range": 46.0, "interval": 1.15, "speed": 32.0, "score": 10,
		"sprite": "res://assets_local/original/assets/unit/ghoul.png",
		"sprite_data": "res://assets_local/original/assets/unit/ghoul.sprite.json",
		"attack_sound": "sword", "traits": ["first_contact_charge"],
		"trait_values": {"charge_trigger_range": 175.0, "charge_speed_multiplier": 3.4, "first_contact_multiplier": 1.55, "first_contact_stun": 1.0},
		"animation_map": {"dash": "dash"}
	}
	definitions["enemy_archer"] = {
		"id": "enemy_skeleton_archer", "kind": "enemy_archer", "name": GameLocalization.text("骷髅弓手"), "hp": 78.0, "damage": 12.0,
		"range": 160.0, "interval": 1.35, "speed": 27.0, "score": 12,
		"sprite": "res://assets_local/original/assets/unit/skeleton.png",
		"sprite_data": "res://assets_local/original/assets/unit/skeleton.sprite.json",
		"projectile": "arrow"
	}
	definitions["elite"] = {
		"id": "enemy_meatgolem", "kind": "elite", "name": GameLocalization.text("血肉魔像"), "hp": 310.0, "damage": 25.0,
		"range": 55.0, "interval": 1.0, "speed": 26.0, "score": 45, "visual_scale": 0.9,
		"sprite": "res://assets_local/original/assets/unit/meatgolem.png",
		"sprite_data": "res://assets_local/original/assets/unit/meatgolem.sprite.json",
		"attack_sound": "sword", "traits": ["armored"], "trait_values": {"damage_reduction": 0.12}
	}
	definitions["boss_quaker"] = {
		"id": "boss_quaker", "kind": "boss", "name": GameLocalization.text("震地兽王"), "hp": 2200.0, "damage": 68.0,
		"range": 82.0, "interval": 1.45, "speed": 19.0, "score": 500, "visual_scale": 0.70,
		"sprite": "res://assets_local/original/assets/boss/bossquaker.png",
		"sprite_data": "res://assets_local/original/assets/boss/bossquaker.sprite.json",
		"attack_sound": "boss_attack", "animation_map": {"attack": "attack1"},
		"traits": ["armored", "knockback_resist"], "trait_values": {"damage_reduction": 0.18}
	}
	definitions["boss_guardian"] = _make_boss_definition("boss_guardian", GameLocalization.text("远古守卫"), "bossguardian", 2600.0, 61.0, 0.66, {})
	definitions["boss_nergal"] = _make_boss_definition("boss_nergal", GameLocalization.text("冥界之王"), "bossnergal", 2350.0, 74.0, 0.68, {})
	# The source atlas contains an opaque-black ground-shadow strip which the
	# original renderer blended specially. Hide those root strips in Godot.
	definitions["boss_nergal"]["hidden_parts"] = ["parts236", "parts237", "parts238", "parts239", "parts240", "parts241", "parts242", "parts243", "parts244"]
	definitions["boss_treantlord"] = _make_boss_definition("boss_treantlord", GameLocalization.text("树人领主"), "bosstreantlord", 2850.0, 58.0, 0.70, {"attack": "skill1"})
	definitions["boss_shadowmoon"] = _make_boss_definition("boss_shadowmoon", GameLocalization.text("暗月女王"), "bossshadowmoon", 2100.0, 78.0, 0.66, {})
	definitions["boss_bloodvortex"] = _make_boss_definition("boss_bloodvortex", GameLocalization.text("鲜血漩涡"), "bossbloodvortex", 2500.0, 70.0, 0.70, {})
	definitions["castle_human"] = {
		"id": "castle_human", "kind": "castle", "name": GameLocalization.text("联盟城堡"), "hp": 1200.0, "damage": 0.0,
		"range": 0.0, "interval": 10.0, "speed": 0.0, "score": 0, "population": 0, "can_move": false,
		"sprite": "res://assets_local/original/assets/obj/humantower2.png",
		"sprite_data": "res://assets_local/original/assets/obj/humantower2.sprite.json",
		"idle_animation": "stand1_0", "animation_map": {"stand": "stand1_0"}, "visual_scale": 0.88,
		"visual_offset_y": 38.0
	}
	definitions["castle_undead"] = {
		"id": "castle_undead", "kind": "castle", "name": GameLocalization.text("亡灵城堡"), "hp": 1200.0, "damage": 0.0,
		"range": 0.0, "interval": 10.0, "speed": 0.0, "score": 0, "population": 0, "can_move": false,
		"sprite": "res://assets_local/original/assets/obj/undeadtower2.png",
		"sprite_data": "res://assets_local/original/assets/obj/undeadtower2.sprite.json",
		"idle_animation": "stand1_0", "animation_map": {"stand": "stand1_0"}, "visual_scale": 1.08,
		"visual_offset_y": 42.0
	}
	definitions["tower_human"] = {
		"id": "tower_human", "kind": "tower", "name": GameLocalization.text("联盟防御塔"), "hp": TOWER_MAX_HP,
		"damage": TOWER_ATTACK_DAMAGE, "damage_type": "physical", "armor": 0.0, "magic_resistance": 0.0,
		"range": TOWER_ATTACK_RANGE, "interval": TOWER_ATTACK_INTERVAL, "speed": 0.0, "score": 0,
		"population": 0, "can_move": false, "projectile": "tower_bolt", "attack_sound": "bow",
		"sprite": "res://assets_local/original/assets/obj/mana_totem.png",
		"sprite_data": "res://assets_local/original/assets/obj/mana_totem.sprite.json",
		"idle_animation": "stand2_m", "animation_map": {"stand": "stand2_m", "attack": "stand2_m"},
		"visual_scale": 1.80, "visual_offset_y": 28.0
	}
	definitions["tower_undead"] = {
		"id": "tower_undead", "kind": "tower", "name": GameLocalization.text("亡灵防御塔"), "hp": TOWER_MAX_HP,
		"damage": TOWER_ATTACK_DAMAGE, "damage_type": "physical", "armor": 0.0, "magic_resistance": 0.0,
		"range": TOWER_ATTACK_RANGE, "interval": TOWER_ATTACK_INTERVAL, "speed": 0.0, "score": 0,
		"population": 0, "can_move": false, "projectile": "tower_bolt", "attack_sound": "bow",
		"sprite": "res://assets_local/original/assets/obj/blightborn.png",
		"sprite_data": "res://assets_local/original/assets/obj/blightborn.sprite.json",
		"idle_animation": "stand", "animation_map": {"stand": "stand", "attack": "stand"},
		"visual_scale": 0.78, "visual_offset_y": 30.0
	}


func _make_boss_definition(id: String, name: String, asset_name: String, hp_value: float, damage_value: float, visual_scale: float, animations: Dictionary) -> Dictionary:
	return {
		"id": id, "kind": "boss", "name": name, "hp": hp_value, "damage": damage_value,
		"range": 82.0, "interval": 1.5, "speed": 19.0, "score": 500, "visual_scale": visual_scale,
		"sprite": "res://assets_local/original/assets/boss/%s.png" % asset_name,
		"sprite_data": "res://assets_local/original/assets/boss/%s.sprite.json" % asset_name,
		"attack_sound": "boss_attack", "animation_map": animations,
		"traits": ["armored", "knockback_resist"], "trait_values": {"damage_reduction": 0.18}
	}


func _castle_definition(team_id: int) -> Dictionary:
	var use_undead := _team_uses_undead(team_id)
	var definition: Dictionary = definitions["castle_undead" if use_undead else "castle_human"].duplicate(true)
	if network_mode:
		var profile: Dictionary = network_match_config.get("rules", {}).get("mirrored_structures", {}).get("castle", {})
		definition["hp"] = float(profile.get("hp", ENEMY_CASTLE_MAX_HP))
		definition["shield"] = float(profile.get("shield", ENEMY_CASTLE_WALL_SHIELD))
		definition["armor"] = float(profile.get("armor", 0.0))
		definition["magic_resistance"] = float(profile.get("magic_resistance", 0.0))
		definition["traits"] = ["armored", "knockback_resist", "stun_immune"]
		definition["trait_values"] = {}
		return definition
	if team_id == 1:
		definition["hp"] = ENEMY_CASTLE_MAX_HP
		definition["armor"] = ENEMY_TOWER_ARMOR_RESISTANCE * 2.0
		definition["magic_resistance"] = ENEMY_TOWER_ARMOR_RESISTANCE * 2.0
		definition["name"] = str(definition.get("name", GameLocalization.text("敌方城堡")))
		definition["traits"] = ["armored", "knockback_resist", "stun_immune"]
		definition["trait_values"] = {"damage_reduction": _get_enemy_castle_damage_reduction()}
	return definition


func _team_uses_undead(team_id: int) -> bool:
	if network_mode:
		return team_id == 1
	var player_is_undead := str(definitions.get("hero", {}).get("faction", "undead")) == "undead"
	return player_is_undead if team_id == 0 else not player_is_undead


func _tower_definition(team_id: int) -> Dictionary:
	var definition: Dictionary = definitions["tower_undead" if _team_uses_undead(team_id) else "tower_human"].duplicate(true)
	definition["name"] = GameLocalization.text("我方防御塔") if team_id == 0 else GameLocalization.text("敌方防御塔")
	if network_mode:
		var profile: Dictionary = network_match_config.get("rules", {}).get("mirrored_structures", {}).get("tower", {})
		definition["hp"] = float(profile.get("hp", ENEMY_CASTLE_MAX_HP))
		definition["shield"] = float(profile.get("shield", ENEMY_CASTLE_WALL_SHIELD))
		definition["armor"] = float(profile.get("armor", 0.0))
		definition["magic_resistance"] = float(profile.get("magic_resistance", 0.0))
		definition["damage"] = float(profile.get("damage", TOWER_ATTACK_DAMAGE))
		definition["range"] = float(profile.get("range", TOWER_ATTACK_RANGE))
		definition["interval"] = float(profile.get("interval", TOWER_ATTACK_INTERVAL))
		definition["projectile"] = str(profile.get("projectile", "mortar_shell"))
		definition["attack_sound"] = "mortar"
		definition["hit_effect"] = "explosion"
		definition["traits"] = ["armored", "knockback_resist", "stun_immune", "area_damage"]
		definition["trait_values"] = {
			"area_radius": float(profile.get("splash_radius", ENEMY_TOWER_SPLASH_RADIUS)),
			"area_damage_ratio": float(profile.get("splash_ratio", ENEMY_TOWER_SPLASH_DAMAGE_RATIO))
		}
		return definition
	if team_id == 0:
		definition["hp"] = TOWER_MAX_HP + tower_max_hp_bonus
		definition["armor"] = tower_armor_bonus
		definition["magic_resistance"] = tower_magic_resistance_bonus
		definition["shield"] = tower_shield_bonus
		if tower_regeneration_per_second > 0.0:
			definition["traits"] = ["regeneration"]
			definition["trait_values"] = {"regeneration_per_second": tower_regeneration_per_second}
	else:
		# Enemy towers use the same defensive package as the enemy castle, while
		# retaining their own attack cadence and range.
		definition["hp"] = right_castle.max_hp if is_instance_valid(right_castle) else ENEMY_CASTLE_MAX_HP
		definition["armor"] = right_castle.armor if is_instance_valid(right_castle) else 0.0
		definition["magic_resistance"] = right_castle.magic_resistance if is_instance_valid(right_castle) else 0.0
		definition["shield"] = right_castle.max_shield if is_instance_valid(right_castle) else ENEMY_CASTLE_WALL_SHIELD
		definition["projectile"] = "mortar_shell"
		definition["attack_sound"] = "mortar"
		definition["hit_effect"] = "explosion"
		definition["traits"] = ["armored", "knockback_resist", "stun_immune", "regeneration", "area_damage"]
		definition["trait_values"] = {
			"damage_reduction": _get_enemy_castle_damage_reduction(),
			"regeneration_per_second": _get_enemy_healing_per_second(),
			"area_radius": ENEMY_TOWER_SPLASH_RADIUS,
			"area_damage_ratio": ENEMY_TOWER_SPLASH_DAMAGE_RATIO
		}
	return definition


func _barracks_definition(team_id: int) -> Dictionary:
	var definition := {
		"id": "barracks_player" if team_id == 0 else "barracks_enemy",
		"kind": "barracks", "name": GameLocalization.text("我方兵营水晶") if team_id == 0 else GameLocalization.text("敌方兵营水晶"),
		"hp": BARRACKS_MAX_HP, "damage": 0.0, "armor": 0.0, "magic_resistance": 0.0,
		"range": 0.0, "interval": 10.0, "speed": 0.0, "score": 0, "population": 0, "can_move": false,
		"sprite": "res://assets_local/original/assets/obj/capture_objact.png",
		"sprite_data": "res://assets_local/original/assets/obj/capture_objact.sprite.json",
		"idle_animation": "stand2_b" if team_id == 0 else "stand1_r",
		"animation_map": {"stand": "stand2_b" if team_id == 0 else "stand1_r"},
		"visual_scale": 0.60, "visual_offset_y": 34.0
	}
	if network_mode:
		var profile: Dictionary = network_match_config.get("rules", {}).get("mirrored_structures", {}).get("barracks", {})
		definition["hp"] = float(profile.get("hp", BARRACKS_MAX_HP))
		definition["shield"] = float(profile.get("shield", 0.0))
		definition["armor"] = float(profile.get("armor", 0.0))
		definition["magic_resistance"] = float(profile.get("magic_resistance", 0.0))
	return definition


func _spawn_lane_structures() -> void:
	left_barracks = _spawn_definition(_barracks_definition(0), 0, Vector2(330, 410))
	right_barracks = _spawn_definition(_barracks_definition(1), 1, Vector2(WORLD_WIDTH - 330.0, 410))
	left_towers.clear()
	right_towers.clear()
	for tower_x in [560.0, 900.0]:
		left_towers.append(_spawn_definition(_tower_definition(0), 0, Vector2(tower_x, 410)))
	for tower_x in [WORLD_WIDTH - 560.0, WORLD_WIDTH - 900.0]:
		right_towers.append(_spawn_definition(_tower_definition(1), 1, Vector2(tower_x, 410)))
	if castle_wall_stage > 0:
		left_castle_wall = _spawn_castle_wall(0)


func _replace_lane_structures_for_selected_hero() -> void:
	for structure in [left_barracks, right_barracks, left_castle_wall, right_castle_wall] + left_towers + right_towers:
		if is_instance_valid(structure):
			allies.erase(structure)
			enemies.erase(structure)
			if structure.died.is_connected(_on_combatant_died):
				structure.died.disconnect(_on_combatant_died)
			structure.queue_free()
	left_barracks_restore_remaining = 0.0
	right_barracks_restore_remaining = 0.0
	left_castle_wall = null
	right_castle_wall = null
	_spawn_lane_structures()

func _castle_wall_stage_for_team(team_id: int) -> int:
	if network_mode:
		var stages: Dictionary = network_team_card_stages.get(team_id, {})
		return mini(5, int(stages.get("castle_wall_stage_bonus", 0)))
	return mini(5, castle_wall_stage)


func _castle_wall_max_hp(stage: int) -> float:
	var capped_stage := clampi(stage, 0, 5)
	var regular_upgrades := mini(maxi(capped_stage - 1, 0), 3)
	var final_upgrade := 1200.0 if capped_stage >= 5 else 0.0
	return CASTLE_WALL_BASE_HP + float(regular_upgrades) * 500.0 + final_upgrade


func _castle_wall_definition(team_id: int, stage_override: int = -1) -> Dictionary:
	var wall_stage := _castle_wall_stage_for_team(team_id) if stage_override < 0 else mini(5, stage_override)
	return {
		"id": "castle_wall_%d" % team_id, "kind": "wall", "name": GameLocalization.text("城堡防御墙"),
		"hp": _castle_wall_max_hp(wall_stage),
		"damage": 0.0, "armor": 40.0, "magic_resistance": 40.0, "range": 0.0,
		"interval": 10.0, "speed": 0.0, "score": 0, "population": 0, "can_move": false,
		"sprite": "res://assets_local/original/assets/obj/Manabarrier.png",
		"sprite_data": "res://assets_local/original/assets/obj/Manabarrier.sprite.json",
		"visual_scale": 0.86, "visual_offset_y": 34.0,
		"traits": ["knockback_resist", "stun_immune"], "trait_values": {}
	}
func _spawn_castle_wall(team_id: int, stage_override: int = -1) -> Combatant:
	var x := 245.0 if team_id == 0 else WORLD_WIDTH - 245.0
	return _spawn_definition(_castle_wall_definition(team_id, stage_override), team_id, Vector2(x, 410))


func _update_castle_walls(delta: float) -> void:
	if left_castle_wall == null and left_castle_wall_restore_remaining > 0.0:
		left_castle_wall_restore_remaining = maxf(0.0, left_castle_wall_restore_remaining - delta)
		if left_castle_wall_restore_remaining <= 0.0:
			left_castle_wall = _spawn_castle_wall(0)
	if right_castle_wall == null and right_castle_wall_restore_remaining > 0.0:
		right_castle_wall_restore_remaining = maxf(0.0, right_castle_wall_restore_remaining - delta)
		if right_castle_wall_restore_remaining <= 0.0:
			right_castle_wall = _spawn_castle_wall(1)


func _update_barracks(delta: float) -> void:
	barracks_wave_remaining -= delta
	while barracks_wave_remaining <= 0.0:
		barracks_wave_remaining += BARRACKS_WAVE_INTERVAL
		_spawn_barracks_wave(0)
		_spawn_barracks_wave(1)
	if left_barracks == null and left_barracks_restore_remaining > 0.0:
		left_barracks_restore_remaining = maxf(0.0, left_barracks_restore_remaining - delta)
		if left_barracks_restore_remaining <= 0.0:
			var left_definition := _barracks_definition(0)
			left_definition["spawn_protection"] = 2.0
			left_barracks = _spawn_definition(left_definition, 0, Vector2(330, 410))
			battle_message.emit(GameLocalization.text("我方兵营水晶已恢复"))
	if right_barracks == null and right_barracks_restore_remaining > 0.0:
		right_barracks_restore_remaining = maxf(0.0, right_barracks_restore_remaining - delta)
		if right_barracks_restore_remaining <= 0.0:
			var right_definition := _barracks_definition(1)
			right_definition["spawn_protection"] = 2.0
			right_barracks = _spawn_definition(right_definition, 1, Vector2(WORLD_WIDTH - 330.0, 410))
			battle_message.emit(GameLocalization.text("敌方兵营水晶已恢复"))


func _spawn_barracks_wave(team_id: int) -> int:
	var barracks := left_barracks if team_id == 0 else right_barracks
	if barracks == null or not is_instance_valid(barracks) or barracks.dead:
		return 0
	var melee_id := "militia" if team_id == 0 else "zombie"
	var ranged_id := "archer" if team_id == 0 else "bugfiend"
	var direction := 1.0 if team_id == 0 else -1.0
	var spawned := 0
	for category in 2:
		var unit_id := melee_id if category == 0 else ranged_id
		for unit_index in 3:
			var definition := _make_starred_unit_definition(definitions[unit_id], 1)
			definition["population"] = 0
			definition["name"] = str(definition.get("name", unit_id))
			var offset_x := direction * (42.0 + float(category * 3 + unit_index) * 10.0)
			var offset_y := -34.0 + float(category * 3 + unit_index) * 14.0
			var spawn_position := barracks.position + Vector2(offset_x, offset_y)
			if team_id == 1 or network_mode:
				definition["spawn_protection"] = 1.5
			_spawn_definition(definition, team_id, spawn_position)
			spawned += 1
	return spawned


func _fortify_enemy_castle() -> void:
	if right_castle == null or not is_instance_valid(right_castle) or right_castle.dead:
		return
	right_castle.hp = right_castle.max_hp
	right_castle.shield = maxf(right_castle.shield, ENEMY_CASTLE_WALL_SHIELD)
	right_castle.max_shield = maxf(right_castle.max_shield, ENEMY_CASTLE_WALL_SHIELD)
	_update_enemy_castle_wave_scaling()
	spawn_effect("barrier", right_castle.position + Vector2(-45, -80), right_castle)


func _get_enemy_castle_wave() -> int:
	return maxi(1, enemy_wave)


func _get_enemy_castle_damage_reduction() -> float:
	return minf(
		ENEMY_CASTLE_MAX_DAMAGE_REDUCTION,
		ENEMY_CASTLE_BASE_DAMAGE_REDUCTION + float(_get_enemy_castle_wave() - 1) * ENEMY_CASTLE_DAMAGE_REDUCTION_PER_WAVE
	)


func _get_enemy_healing_per_second() -> float:
	return minf(ENEMY_CASTLE_MAX_HEAL_PER_SECOND, ENEMY_CASTLE_HEAL_PER_WAVE * float(_get_enemy_castle_wave()))


func _update_enemy_castle_wave_scaling() -> void:
	if right_castle == null or not is_instance_valid(right_castle) or right_castle.dead:
		return
	right_castle.trait_values["damage_reduction"] = _get_enemy_castle_damage_reduction()
	right_castle.queue_redraw()
	for tower in right_towers:
		if not is_instance_valid(tower) or tower.dead:
			continue
		tower.trait_values["damage_reduction"] = _get_enemy_castle_damage_reduction()
		tower.trait_values["regeneration_per_second"] = _get_enemy_healing_per_second()
		tower.queue_redraw()


func _replace_castles_for_selected_hero() -> void:
	if left_castle == null or right_castle == null:
		return
	var left_ratio := left_castle.hp / maxf(1.0, left_castle.max_hp)
	var right_ratio := right_castle.hp / maxf(1.0, right_castle.max_hp)
	for old_castle in [left_castle, right_castle]:
		allies.erase(old_castle)
		enemies.erase(old_castle)
		if old_castle.died.is_connected(_on_combatant_died):
			old_castle.died.disconnect(_on_combatant_died)
		old_castle.queue_free()
	left_castle = _spawn_definition(_castle_definition(0), 0, Vector2(92, 390))
	right_castle = _spawn_definition(_castle_definition(1), 1, Vector2(WORLD_WIDTH - 92.0, 390))
	left_castle.hp *= left_ratio
	right_castle.hp *= right_ratio
	_fortify_enemy_castle()


func unlock_skill(skill_id: String) -> bool:
	if skill_id not in hero_available_skill_ids and skill_id != "strong_wall":
		return false
	var definition := content.get_skill(skill_id)
	if str(definition.get("kind", "active")) != "active":
		return false
	if skill_id not in hero_skill_ids:
		hero_skill_ids.append(skill_id)
		skill_cooldowns[skill_id] = 0.0
		battle_message.emit(GameLocalization.text("解锁主动技能：") + str(definition.get("name", skill_id)))
		_emit_stats()
	return true


func get_population_cap() -> int:
	if network_mode:
		return get_network_population_cap(network_local_team)
	return population_cap_base + population_cap_bonus


func get_team_run_state(team_id: int) -> Dictionary:
	if network_mode and network_team_run_state.has(team_id):
		return network_team_run_state[team_id]
	return run_state


func get_team_hero_id(team_id: int) -> String:
	if not network_mode:
		return selected_hero_id
	var slot_key := "1" if team_id == 0 else "2"
	return str(network_match_config.get("slots", {}).get(slot_key, {}).get("hero_id", "dark_paladin"))


func get_local_hero_id() -> String:
	return get_team_hero_id(network_local_team) if network_mode else selected_hero_id


func get_hero_skill_ids() -> Array[String]:
	return hero_skill_ids.duplicate()


func get_unit_roster() -> Array[String]:
	return hero_unit_roster.duplicate()


func add_run_unit_card(unit_id: String) -> bool:
	if not definitions.has(unit_id):
		return false
	if network_mode:
		if network_replica:
			if unit_id not in hero_unit_roster:
				hero_unit_roster.append(unit_id)
			network_command_requested.emit("add_unit_card", {"unit_id": unit_id})
			_emit_stats()
			return true
		return add_network_unit_card(network_local_team, unit_id)
	if unit_id not in hero_unit_roster:
		hero_unit_roster.append(unit_id)
		battle_message.emit(GameLocalization.text("新兵种已加入召唤栏：%s") % str(definitions[unit_id].get("name", unit_id)))
		_emit_stats()
	return true


func add_network_unit_card(team_id: int, unit_id: String) -> bool:
	if not network_mode or not network_authority or team_id not in [0, 1] or not definitions.has(unit_id):
		return false
	var roster: Array = network_team_rosters.get(team_id, [])
	if unit_id not in roster:
		roster.append(unit_id)
		network_team_rosters[team_id] = roster
	_apply_network_local_resources()
	_emit_stats()
	return true


func set_run_unit_forge_level(unit_id: String, forge_level: int) -> void:
	if network_mode:
		if network_replica:
			network_command_requested.emit("forge_level", {"unit_id": unit_id, "level": forge_level})
			return
		set_network_unit_forge_level(network_local_team, unit_id, forge_level)
		return
	var old_level := int(unit_forge_levels.get(unit_id, 0))
	forge_level = clampi(forge_level, 0, 3)
	if old_level == forge_level:
		return
	unit_forge_levels[unit_id] = forge_level
	var hp_ratio := (1.0 + forge_level * 0.12) / (1.0 + old_level * 0.12)
	for ally in allies:
		if is_instance_valid(ally) and not ally.dead and ally.content_id == unit_id:
			ally.max_hp *= hp_ratio
			ally.hp = minf(ally.max_hp, ally.hp * hp_ratio)
			ally.queue_redraw()
	_emit_stats()


func set_network_unit_forge_level(team_id: int, unit_id: String, forge_level: int) -> bool:
	if not network_mode or not network_authority or team_id not in [0, 1] or not definitions.has(unit_id):
		return false
	forge_level = clampi(forge_level, 0, 3)
	var levels: Dictionary = network_team_forge_levels.get(team_id, {})
	var old_level := int(levels.get(unit_id, 0))
	levels[unit_id] = forge_level
	network_team_forge_levels[team_id] = levels
	if old_level != forge_level:
		var growth_ratio := (1.0 + forge_level * 0.12) / (1.0 + old_level * 0.12)
		var team_units: Array[Combatant] = allies if team_id == 0 else enemies
		for unit in team_units:
			if is_instance_valid(unit) and not unit.dead and unit.content_id == unit_id:
				unit.max_hp *= growth_ratio
				unit.hp = minf(unit.max_hp, unit.hp * growth_ratio)
	return true


func get_team_forge_level(team_id: int, unit_id: String) -> int:
	if network_mode:
		return int(network_team_forge_levels.get(team_id, {}).get(unit_id, 0))
	return int(unit_forge_levels.get(unit_id, 0))


func get_unit_definition(unit_id: String) -> Dictionary:
	return definitions.get(unit_id, {}).duplicate(true)


func get_skill_definition(skill_id: String) -> Dictionary:
	return _get_runtime_skill(skill_id)


func _get_runtime_skill(skill_id: String) -> Dictionary:
	var skill := content.get_skill(skill_id).duplicate(true)
	var stage := maxi(1, int(hero_skill_stages.get(skill_id, 1)))
	match skill_id:
		"unholy_hammer":
			skill["cooldown"] = [10.0, 10.0, 7.0, 3.0][mini(stage, 3)]
			skill["radius"] = 800.0
		"life_barrier":
			skill["cooldown"] = [10.0, 10.0, 7.0, 3.0][mini(stage, 3)]
			skill["shield"] = [500.0, 500.0, 1000.0, 3000.0][mini(stage, 3)]
		"strong_wall":
			skill["cooldown"] = [15.0, 15.0, 10.0, 8.0][mini(stage, 3)]
			skill["duration"] = [2.0, 2.0, 3.0, 4.0][mini(stage, 3)]
	return skill


func _begin_hero_skill_cast(skill: Dictionary) -> void:
	if hero == null or not is_instance_valid(hero) or hero.dead:
		return
	hero.play_skill_animation(
		str(skill.get("cast_animation", "attack")),
		float(skill.get("cast_duration", 0.9))
	)
	play_combat_sound(str(skill.get("cast_sound", "skill_use")), hero.position)


func _hero_skill_release_delay(skill: Dictionary) -> float:
	return maxf(0.05, float(skill.get("effect_delay", float(skill.get("cast_duration", 0.9)) * 0.62)))


func _schedule_cast_effect(skill: Dictionary, effect_id: String, world_position: Vector2, follow_target: Combatant = null, duration_override: float = -1.0) -> void:
	var timer := get_tree().create_timer(_hero_skill_release_delay(skill), false)
	var release_position := world_position
	timer.timeout.connect(func() -> void:
		if _battle_over:
			return
		var valid_follow: Combatant = follow_target if follow_target != null and is_instance_valid(follow_target) and not follow_target.dead else null
		spawn_effect(effect_id, release_position, valid_follow, duration_override)
	, CONNECT_ONE_SHOT)


func _schedule_cast_projectile(skill: Dictionary, projectile_id: String, from_position: Vector2, to_position: Vector2, extra_delay: float = 0.0) -> void:
	var timer := get_tree().create_timer(_hero_skill_release_delay(skill) + maxf(0.0, extra_delay), false)
	timer.timeout.connect(func() -> void:
		if not _battle_over:
			spawn_projectile(projectile_id, from_position, to_position)
	, CONNECT_ONE_SHOT)


func _schedule_cast_sound(skill: Dictionary, sound_id: String, world_position: Vector2) -> void:
	var timer := get_tree().create_timer(_hero_skill_release_delay(skill), false)
	timer.timeout.connect(func() -> void:
		if not _battle_over:
			play_combat_sound(sound_id, world_position)
	, CONNECT_ONE_SHOT)


func request_hero_skill(skill_id: String) -> bool:
	if skill_id not in hero_skill_ids or not skill_cooldowns.has(skill_id):
		return false
	if hero == null or not is_instance_valid(hero) or hero.dead:
		battle_message.emit(GameLocalization.text("英雄阵亡时不能施放技能"))
		return false
	if float(skill_cooldowns[skill_id]) > 0.0:
		battle_message.emit(GameLocalization.text("技能尚在冷却：%.1f 秒") % float(skill_cooldowns[skill_id]))
		return false
	var skill := _get_runtime_skill(skill_id)
	var mechanic := str(skill.get("mechanic", ""))
	if mechanic == "area_stun":
		var targets: Array[Combatant] = []
		var radius := float(skill.get("radius", 800.0))
		for enemy in get_units_in_range(1, hero.position.x, radius):
			if enemy.kind not in ["castle", "tower", "barracks", "wall"]:
				targets.append(enemy)
		if targets.is_empty():
			battle_message.emit(GameLocalization.text("邪恶之锤范围内没有敌人"))
			return false
		_begin_hero_skill_cast(skill)
		for target in targets:
			target.take_damage(get_damage(hero) * 1.8, hero)
			_schedule_cast_effect(skill, "unholy_hammer", target.position + Vector2(0, -36))
			if is_instance_valid(target) and not target.dead:
				target.apply_stun(float(skill.get("duration", 2.0)))
		_schedule_cast_sound(skill, "hammer", hero.position)
	elif mechanic == "area_fear":
		var affected := 0
		var radius := float(skill.get("radius", 125.0))
		for enemy in get_units_in_range(1, hero.position.x, radius):
			if affected == 0:
				_begin_hero_skill_cast(skill)
			enemy.take_damage(get_damage(hero) * 1.25, hero)
			if is_instance_valid(enemy) and not enemy.dead:
				enemy.position.x = minf(WORLD_WIDTH - 120.0, enemy.position.x + 65.0)
				enemy.apply_stun(float(skill.get("duration", 2.5)) * 0.5)
			affected += 1
		if affected == 0:
			battle_message.emit(GameLocalization.text("恐惧旋风范围内没有敌人"))
			return false
		_schedule_cast_effect(skill, "fear_whirlwind", hero.position + Vector2(0, -24), hero)
	elif mechanic == "faction_buff":
		_begin_hero_skill_cast(skill)
		unholy_rage_remaining = float(skill.get("duration", 8.0))
		_schedule_cast_effect(skill, "unholy_rage", hero.position + Vector2(0, -38), hero)
	elif mechanic == "castle_invulnerability":
		_begin_hero_skill_cast(skill)
		left_castle.invulnerable_remaining = maxf(left_castle.invulnerable_remaining, float(skill.get("duration", 2.0)))
		left_castle.queue_redraw()
		_schedule_cast_effect(skill, "barrier", left_castle.position + Vector2(48, -82), left_castle)
	elif mechanic == "mass_teleport":
		_begin_hero_skill_cast(skill)
		var radius := float(skill.get("radius", 220.0))
		for ally in allies:
			if is_instance_valid(ally) and ally != left_castle and absf(ally.position.x - hero.position.x) <= radius:
				_schedule_cast_effect(skill, "teleport", ally.position + Vector2(0, -30))
				ally.position.x = 150.0 + rng.randf_range(0.0, 55.0)
				_schedule_cast_effect(skill, "teleport", ally.position + Vector2(0, -30))
		hero.position.x = 190.0
	elif mechanic == "hero_barrier":
		_begin_hero_skill_cast(skill)
		hero.add_shield(float(skill.get("shield", 320.0)))
		hero.queue_redraw()
		_schedule_cast_effect(skill, "shield", hero.position + Vector2(0, -42), hero)
	elif mechanic == "backstep_invulnerable":
		_begin_hero_skill_cast(skill)
		_schedule_cast_effect(skill, "teleport", hero.position + Vector2(0, -30))
		hero.position.x = maxf(120.0, hero.position.x - float(skill.get("distance", 110.0)))
		hero.add_shield(float(skill.get("shield", 120.0)))
		hero.queue_redraw()
		_schedule_cast_effect(skill, "shield", hero.position + Vector2(0, -42), hero)
	elif mechanic == "piercing_projectile":
		var hit_count := 0
		for enemy in get_units_in_range(1, hero.position.x + 260.0, 260.0):
			if enemy.position.x >= hero.position.x:
				if hit_count == 0:
					_begin_hero_skill_cast(skill)
					_schedule_cast_effect(skill, "mana_charge", hero.position + Vector2(0, -48), hero)
				enemy.take_damage(get_damage(hero) * float(skill.get("damage_multiplier", 1.8)), hero)
				_schedule_cast_projectile(skill, "mana_arrow", hero.position + Vector2(0, -60), enemy.position + Vector2(0, -28))
				hit_count += 1
		if hit_count == 0:
			battle_message.emit(GameLocalization.text("魔力箭前方没有敌人"))
			return false
	elif mechanic == "area_damage":
		var target := find_target(hero)
		if target == null:
			battle_message.emit(GameLocalization.text("箭雨没有可选目标"))
			return false
		_begin_hero_skill_cast(skill)
		var target_x := target.position.x
		_schedule_cast_effect(skill, "holy_rain", Vector2(target_x, 350.0))
		_schedule_cast_sound(skill, "holy_rain", Vector2(target_x, 390.0))
		for enemy in get_units_in_range(1, target_x, float(skill.get("radius", 150.0))):
			enemy.take_damage(get_damage(hero) * float(skill.get("damage_multiplier", 1.5)), hero)
	elif mechanic == "area_heal":
		_begin_hero_skill_cast(skill)
		_schedule_cast_effect(skill, "healing_domain", hero.position + Vector2(0, -18), hero)
		for ally in allies:
			if is_instance_valid(ally) and not ally.dead and absf(ally.position.x - hero.position.x) <= float(skill.get("radius", 170.0)):
				ally.heal(float(skill.get("heal", 180.0)))
				_schedule_cast_effect(skill, "heal", ally.position + Vector2(0, -30), ally)
		_schedule_cast_sound(skill, "heal", hero.position)
	elif mechanic == "rapid_shot":
		var target := find_target(hero)
		if target == null:
			battle_message.emit(GameLocalization.text("连续射击没有可选目标"))
			return false
		_begin_hero_skill_cast(skill)
		for _shot in int(skill.get("shots", 5)):
			if not is_instance_valid(target) or target.dead:
				break
			target.take_damage(get_damage(hero) * float(skill.get("damage_multiplier", 0.65)), hero)
			_schedule_cast_projectile(skill, "snapshot_arrow", hero.position + Vector2(0, -60), target.position + Vector2(rng.randf_range(-8.0, 8.0), -28), _shot * 0.09)
	else:
		battle_message.emit(GameLocalization.text("该技能机制尚未实现：") + mechanic)
		return false
	if not _hero_double_cast_replay and get_special_cast_count(hero) > 1:
		_hero_double_cast_replay = true
		request_hero_skill(skill_id)
		_hero_double_cast_replay = false
	skill_cooldowns[skill_id] = float(skill.get("cooldown", 10.0))
	battle_message.emit(GameLocalization.text("施放：") + str(skill.get("name", skill_id)))
	_emit_stats()
	return true


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var direction := 1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
		_set_camera_zoom(camera_zoom + direction * CAMERA_ZOOM_STEP, event.position)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMagnifyGesture:
		_set_camera_zoom(camera_zoom * event.factor, event.position)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_touch_points[event.index] = event.position
		else:
			_touch_points.erase(event.index)
		if _touch_points.size() < 2:
			_pinch_last_distance = 0.0
		return
	if event is InputEventScreenDrag:
		_touch_points[event.index] = event.position
		if _touch_points.size() >= 2:
			var points := _touch_points.values()
			var distance := Vector2(points[0]).distance_to(Vector2(points[1]))
			var center := (Vector2(points[0]) + Vector2(points[1])) * 0.5
			if _pinch_last_distance > 0.0:
				_set_camera_zoom(camera_zoom * distance / _pinch_last_distance, center)
			_pinch_last_distance = distance
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pointer_down = true
			_pointer_started_on_road = event.position.y >= ROAD_TOP and event.position.y <= ROAD_BOTTOM
			_pointer_dragged = false
			_pointer_travel = 0.0
		elif _pointer_down:
			if _pointer_started_on_road and not _pointer_dragged:
				var target_x := _screen_to_world_x(event.position.x)
				if network_mode:
					hero_move_marker_x = clampf(target_x, 120.0, WORLD_WIDTH - 120.0)
					move_ripple_position = Vector2(hero_move_marker_x, 448.0)
					move_ripple_remaining = MOVE_RIPPLE_DURATION
					queue_redraw()
					network_command_requested.emit("move", {"x": target_x})
				else:
					command_hero_move(target_x)
			_pointer_down = false
			_pointer_started_on_road = false
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _pointer_down and _pointer_started_on_road:
		_pointer_travel += event.relative.length()
		if _pointer_travel >= 7.0:
			_pointer_dragged = true
		if _pointer_dragged:
			var visible_half_width := VIEW_WIDTH / camera_zoom * 0.5
			world_camera.position.x = clampf(world_camera.position.x - event.relative.x / camera_zoom, visible_half_width, WORLD_WIDTH - visible_half_width)
		get_viewport().set_input_as_handled()


func _screen_to_world_x(screen_x: float) -> float:
	var visible_half_width := VIEW_WIDTH / camera_zoom * 0.5
	return world_camera.position.x - visible_half_width + screen_x / camera_zoom


func _set_camera_zoom(new_zoom: float, focus_screen: Vector2) -> void:
	if world_camera == null:
		return
	var before_x := _screen_to_world_x(focus_screen.x)
	camera_zoom = clampf(new_zoom, CAMERA_ZOOM_MIN, CAMERA_ZOOM_MAX)
	world_camera.zoom = Vector2(camera_zoom, camera_zoom)
	var visible_half_width := VIEW_WIDTH / camera_zoom * 0.5
	var desired_x := before_x - focus_screen.x / camera_zoom + visible_half_width
	world_camera.position.x = clampf(desired_x, visible_half_width, WORLD_WIDTH - visible_half_width)


func find_target(unit: Combatant) -> Combatant:
	if not _spatial_index_ready:
		_rebuild_spatial_index()
	var target_team := 1 - unit.team
	var buckets: Dictionary = _spatial_buckets.get(target_team, {})
	var best: Combatant
	var best_distance := INF
	var origin_bucket := floori(unit.position.x / SPATIAL_BUCKET_SIZE)
	var max_bucket_offset := ceili(WORLD_WIDTH / SPATIAL_BUCKET_SIZE) + 1
	for bucket_offset in max_bucket_offset:
		var bucket_indices: Array = [origin_bucket] if bucket_offset == 0 else [origin_bucket - bucket_offset, origin_bucket + bucket_offset]
		for bucket_index in bucket_indices:
			for candidate_value in buckets.get(bucket_index, []):
				if not is_instance_valid(candidate_value):
					continue
				var candidate := candidate_value as Combatant
				if candidate == null or candidate.dead or not candidate.is_targetable_by(unit):
					continue
				var distance := absf(candidate.position.x - unit.position.x)
				if distance < best_distance:
					best_distance = distance
					best = candidate
		if best != null and float(bucket_offset - 1) * SPATIAL_BUCKET_SIZE > best_distance:
			break
	return best


func _update_spatial_index(delta: float) -> void:
	_spatial_rebuild_remaining -= delta
	if _spatial_rebuild_remaining <= 0.0 or not _spatial_index_ready:
		_spatial_rebuild_remaining = SPATIAL_REBUILD_INTERVAL
		_rebuild_spatial_index()


func _rebuild_spatial_index() -> void:
	var rebuilt := {0: {}, 1: {}}
	for team_id in [0, 1]:
		var units: Array[Combatant] = allies if team_id == 0 else enemies
		var team_buckets: Dictionary = rebuilt[team_id]
		for unit in units:
			if not is_instance_valid(unit) or unit.dead:
				continue
			var bucket_index := floori(unit.position.x / SPATIAL_BUCKET_SIZE)
			if not team_buckets.has(bucket_index):
				team_buckets[bucket_index] = []
			team_buckets[bucket_index].append(unit)
	_spatial_buckets = rebuilt
	_spatial_index_ready = true


func _register_unit_in_spatial_index(unit: Combatant) -> void:
	# Keep newly spawned units queryable immediately without rebuilding every
	# bucket during large wave spawns. Moving units are reconciled by the
	# periodic rebuild.
	if not _spatial_index_ready or not is_instance_valid(unit) or unit.dead:
		return
	var buckets: Dictionary = _spatial_buckets.get(unit.team, {})
	var bucket_index := floori(unit.position.x / SPATIAL_BUCKET_SIZE)
	if not buckets.has(bucket_index):
		buckets[bucket_index] = []
	buckets[bucket_index].append(unit)


func get_units_in_range(team_id: int, center_x: float, radius: float, excluded: Combatant = null) -> Array[Combatant]:
	if not _spatial_index_ready:
		_rebuild_spatial_index()
	var result: Array[Combatant] = []
	var buckets: Dictionary = _spatial_buckets.get(team_id, {})
	var first_bucket := floori((center_x - radius) / SPATIAL_BUCKET_SIZE) - 1
	var last_bucket := floori((center_x + radius) / SPATIAL_BUCKET_SIZE) + 1
	for bucket_index in range(first_bucket, last_bucket + 1):
		for candidate_value in buckets.get(bucket_index, []):
			if not is_instance_valid(candidate_value):
				continue
			var candidate := candidate_value as Combatant
			if candidate == null or candidate.dead or candidate == excluded:
				continue
			if absf(candidate.position.x - center_x) <= radius:
				result.append(candidate)
	return result


func get_active_combatant_count() -> int:
	return allies.size() + enemies.size()


func get_target_refresh_interval() -> float:
	var count := get_active_combatant_count()
	if _mobile_runtime:
		return 0.22 if count >= 300 else 0.15 if count >= 160 else 0.10
	return 0.14 if count >= 400 else 0.09


func get_unit_animation_step() -> float:
	var count := get_active_combatant_count()
	if _mobile_runtime:
		return 0.05 if count >= 300 else 0.033 if count >= 160 else 0.016
	return 0.033 if count >= 450 else 0.016


func is_world_x_visible(world_x: float, margin: float = 120.0) -> bool:
	if world_camera == null:
		return true
	var visible_half_width := VIEW_WIDTH / camera_zoom * 0.5
	return absf(world_x - world_camera.position.x) <= visible_half_width + margin


func should_show_unit_label(unit: Combatant) -> bool:
	if unit == null or unit.kind in ["hero", "boss", "castle", "tower", "barracks", "wall"]:
		return true
	var threshold := 110 if _mobile_runtime else 240
	return get_active_combatant_count() < threshold and is_world_x_visible(unit.position.x, 80.0)


func limit_manual_move(unit: Combatant, proposed_x: float) -> float:
	if unit == null or not is_instance_valid(unit) or is_equal_approx(proposed_x, unit.position.x):
		return proposed_x
	var blockers: Array[Combatant] = enemies if unit.team == 0 else allies
	var direction := signf(proposed_x - unit.position.x)
	var allowed_x := proposed_x
	var unit_radius := _collision_radius(unit)
	for blocker in blockers:
		if not is_instance_valid(blocker) or blocker.dead:
			continue
		var minimum_gap := unit_radius + _collision_radius(blocker)
		if direction > 0.0 and blocker.position.x >= unit.position.x:
			allowed_x = minf(allowed_x, blocker.position.x - minimum_gap)
		elif direction < 0.0 and blocker.position.x <= unit.position.x:
			allowed_x = maxf(allowed_x, blocker.position.x + minimum_gap)
	if direction > 0.0:
		return maxf(unit.position.x, allowed_x)
	return minf(unit.position.x, allowed_x)


func _collision_radius(unit: Combatant) -> float:
	if unit.kind == "castle":
		return 82.0
	if unit.kind == "tower":
		return 42.0
	if unit.kind == "barracks":
		return 48.0
	if unit.kind == "wall":
		return 46.0
	if unit.kind == "boss":
		return 58.0
	if unit.kind == "hero":
		return 34.0
	return 24.0


func get_combat_distance(attacker: Combatant, target: Combatant) -> float:
	return maxf(0.0, absf(target.position.x - attacker.position.x) - _collision_radius(attacker) - _collision_radius(target))


func find_injured_ally(unit: Combatant, search_range: float) -> Combatant:
	var best: Combatant
	var lowest_ratio := 1.0
	for candidate in get_units_in_range(unit.team, unit.position.x, search_range, unit):
		var ratio := candidate.hp / maxf(1.0, candidate.max_hp)
		if ratio < lowest_ratio:
			lowest_ratio = ratio
			best = candidate
	return best


func get_damage(unit: Combatant) -> float:
	var multiplier := 1.0
	var team_state := get_team_run_state(unit.team)
	if unit.team == 0 or network_mode:
		if unit.kind == "hero":
			multiplier *= float(team_state["hero_damage_mult"])
		elif unit.kind not in ["castle", "tower", "barracks"]:
			multiplier *= float(team_state["unit_damage_mult"])
			multiplier *= 1.0 + get_team_forge_level(unit.team, unit.content_id) * 0.12
		if _is_physical_ranged(unit):
			multiplier *= float(team_state["ranged_damage_mult"])
		elif _is_melee_attacker(unit):
			multiplier *= float(team_state["melee_damage_mult"])
	var aura_power := get_tower_aura_power_bonus(unit)
	var rage_bonus := 0.0
	if unit.team == 0 and unit.kind not in ["hero", "castle", "tower", "barracks", "wall"] and unholy_rage_remaining > 0.0 and _team_uses_undead(unit.team):
		rage_bonus = float(content.get_skill("unholy_rage").get("damage_bonus", 300.0))
	var result := unit.base_damage * multiplier
	if unit.damage_type == "magic":
		result *= 1.0 + maxf(0.0, unit.spell_power + aura_power + rage_bonus) / 100.0
	else:
		result += aura_power + rage_bonus
	if unit.has_trait("pack_bonus"):
		var nearby_pack := 0
		var pack_radius := float(unit.trait_value("pack_radius", 130.0))
		for candidate in get_units_in_range(unit.team, unit.position.x, pack_radius, unit):
			if candidate.content_id == unit.content_id:
				nearby_pack += 1
		result *= 1.0 + minf(float(unit.trait_value("pack_max_bonus", 0.4)), nearby_pack * float(unit.trait_value("pack_bonus_each", 0.08)))
	return result


func _is_physical_ranged(unit: Combatant) -> bool:
	if unit.kind == "hero":
		return get_team_hero_id(unit.team) == "holy_archer"
	return unit.kind == "archer" and unit.content_id != "banshee"


func is_ranged_attacker(unit: Combatant) -> bool:
	if unit == null:
		return false
	return not unit.projectile_id.is_empty() or unit.kind in ["archer", "wizard", "priest", "tower"] or (unit.kind == "hero" and get_team_hero_id(unit.team) == "holy_archer")


func get_ranged_damage_reduction(team_id: int) -> float:
	if not network_mode and team_id == 1:
		# Single-player enemy "Raise Shield" ramps with the boss wave so the
		# opening wave remains approachable: 50%, 70%, then the full 90%.
		return [0.0, 0.50, 0.70, 0.90][clampi(enemy_wave, 1, 3)]
	return clampf(float(get_team_run_state(team_id).get("ranged_damage_reduction", 0.0)), 0.0, 0.90)


func _is_melee_attacker(unit: Combatant) -> bool:
	if unit.kind == "hero":
		return get_team_hero_id(unit.team) == "dark_paladin"
	return unit.kind not in ["castle", "tower", "barracks", "wizard", "priest", "archer"] and unit.projectile_id.is_empty()


func get_special_cast_count(caster: Combatant) -> int:
	if caster == null or (caster.team != 0 and not network_mode):
		return 1
	if rng.randf() < float(get_team_run_state(caster.team).get("double_cast_chance", 0.0)):
		battle_message.emit(GameLocalization.text("双重施法：%s") % caster.display_name)
		return 2
	return 1


func try_double_cast_special_attack(attacker: Combatant, target: Combatant, damage: float) -> bool:
	if attacker == null or attacker.team != 0 or not is_instance_valid(target) or target.dead:
		return false
	var special_traits := ["area_damage", "slow_attack", "poison_attack", "life_steal", "charge", "first_contact_charge"]
	if not special_traits.any(func(trait_id): return attacker.has_trait(trait_id)):
		return false
	if get_special_cast_count(attacker) < 2:
		return false
	target.take_damage(damage, attacker)
	if is_instance_valid(target) and not target.dead:
		spawn_attack_feedback(attacker, target)
		on_combatant_attack(attacker, target, damage)
	return true


func get_hp_multiplier(unit: Combatant) -> float:
	var team_state := get_team_run_state(unit.team)
	if unit.kind == "hero":
		return float(team_state["hero_hp_mult"])
	return float(team_state["unit_hp_mult"]) * (1.0 + get_team_forge_level(unit.team, unit.content_id) * 0.12)


func get_attack_speed_multiplier(unit: Combatant) -> float:
	if (unit.team != 0 and not network_mode) or unit.kind in ["castle", "tower", "barracks"]:
		return 1.0
	var team_state := get_team_run_state(unit.team)
	var multiplier := float(team_state["attack_speed_mult"])
	if unit.kind == "hero":
		multiplier *= float(team_state.get("hero_attack_speed_mult", 1.0))
	return multiplier


func get_unit_heal_multiplier(unit: Combatant) -> float:
	return float(get_team_run_state(unit.team).get("unit_heal_mult", 1.0)) if unit.team == 0 or network_mode else 1.0


func get_control_duration_multiplier(unit: Combatant) -> float:
	return float(get_team_run_state(unit.team).get("control_duration_mult", 1.0)) if unit.team == 0 or network_mode else 1.0


func roll_status_immunity(unit: Combatant) -> bool:
	if unit == null or (unit.team != 0 and not network_mode) or unit.kind == "castle":
		return false
	return rng.randf() < float(get_team_run_state(unit.team).get("status_immunity_chance", 0.0))


func roster_has_any_trait(required_traits: Array) -> bool:
	for unit_id in hero_unit_roster:
		var definition: Dictionary = definitions.get(unit_id, {})
		for trait_id in required_traits:
			if definition.get("traits", []).has(str(trait_id)):
				return true
	return false


func roster_has_any_kind(required_kinds: Array) -> bool:
	for unit_id in hero_unit_roster:
		if str(definitions.get(unit_id, {}).get("kind", "")) in required_kinds:
			return true
	return false


func get_damage_taken_multiplier(unit: Combatant) -> float:
	if (unit.team == 0 or network_mode) and unit.kind == "hero":
		return maxf(0.1, 1.0 - float(get_team_run_state(unit.team).get("hero_damage_reduction", 0.0)))
	return 1.0


func _is_inside_team_tower_aura(unit: Combatant) -> bool:
	if unit == null or unit.team not in [0, 1] or unit.kind in ["castle", "tower", "barracks"]:
		return false
	var towers: Array[Combatant] = left_towers if unit.team == 0 else right_towers
	for tower in towers:
		if is_instance_valid(tower) and not tower.dead and absf(unit.position.x - tower.position.x) <= TOWER_AURA_RADIUS:
			return true
	return false


func get_tower_aura_defense_bonus(unit: Combatant) -> float:
	if not _is_inside_team_tower_aura(unit):
		return 0.0
	return tower_aura_defense_bonus if unit.team == 0 and tower_guard_stage > 0 else ENEMY_TOWER_AURA_DEFENSE if unit.team == 1 else 0.0


func get_tower_aura_power_bonus(unit: Combatant) -> float:
	if not _is_inside_team_tower_aura(unit):
		return 0.0
	return tower_aura_power_bonus if unit.team == 0 and tower_assault_stage > 0 else ENEMY_TOWER_AURA_POWER if unit.team == 1 else 0.0


func get_tower_aura_life_steal(unit: Combatant) -> float:
	if not _is_inside_team_tower_aura(unit):
		return 0.0
	return tower_aura_life_steal if unit.team == 0 and tower_assault_stage > 0 else ENEMY_TOWER_AURA_LIFE_STEAL if unit.team == 1 else 0.0


func get_tower_attack_life_steal(unit: Combatant) -> float:
	if unit == null or unit.kind != "tower":
		return 0.0
	if network_mode:
		return float(get_team_run_state(unit.team).get("tower_life_steal_ratio", 0.0))
	if unit.team == 0:
		return float(run_state.get("tower_life_steal_ratio", 0.0))
	# The single-player enemy starts with the five-stage Water Elemental buff.
	return 0.30


func get_melee_reflect_ratio(unit: Combatant) -> float:
	if unit.has_trait("damage_reflect"):
		return minf(0.75, float(unit.trait_value("reflect_ratio", 0.2)))
	if unit.team == 0 and unit.kind == "hero":
		return minf(0.75, float(run_state.get("melee_reflect", 0.0)))
	return 0.0


func on_friendly_attack(attacker: Combatant, primary: Combatant, damage: float) -> void:
	if attacker.kind == "hero":
		if is_instance_valid(primary) and not primary.dead and primary.kind not in ["castle", "tower", "barracks", "wall"] and rng.randf() < float(run_state.get("strong_shot_chance", 0.0)):
			primary.position.x = minf(WORLD_WIDTH - 120.0, primary.position.x + 55.0)
			primary.apply_stun(0.8)
		if rng.randf() < float(run_state.get("area_attack_chance", 0.0)):
			spawn_effect("explosion", primary.position + Vector2(0, -24))
			for enemy in get_units_in_range(1, primary.position.x, 90.0, primary):
				enemy.take_damage(damage * 0.55, attacker)
		_try_holy_archer_multishot(attacker, primary, damage)
	if not _is_physical_ranged(attacker) or int(run_state["split_shot"]) <= 0:
		return
	var candidates: Array[Combatant] = get_units_in_range(1, primary.position.x, 260.0, primary)
	candidates.sort_custom(func(a: Combatant, b: Combatant): return absf(a.position.x - primary.position.x) < absf(b.position.x - primary.position.x))
	var extra_targets := mini(int(run_state["split_shot"]), candidates.size())
	for target_index in extra_targets:
		var secondary := candidates[target_index]
		if not attacker.projectile_id.is_empty():
			var source_height := 58.0 if attacker.kind == "hero" else 30.0
			spawn_projectile(attacker.projectile_id, attacker.position + Vector2(0, -source_height), secondary.position + Vector2(0, -27))
		secondary.take_damage(damage, attacker)
		if is_instance_valid(secondary) and not secondary.dead:
			on_combatant_attack(attacker, secondary, damage)


func _try_holy_archer_multishot(attacker: Combatant, primary: Combatant, damage: float) -> void:
	if selected_hero_id != "holy_archer" or attacker != hero:
		return
	var trigger_chance := float(run_state.get("hero_multishot_chance", 0.0))
	if trigger_chance <= 0.0 or rng.randf() >= trigger_chance:
		return
	var arrow_count := rng.randi_range(3, 5)
	play_combat_sound("bow", attacker.position)
	var candidates: Array[Combatant] = get_units_in_range(1, attacker.position.x, attacker.attack_range + 35.0)
	for _arrow_index in arrow_count:
		if candidates.is_empty():
			return
		var target: Combatant = candidates[rng.randi_range(0, candidates.size() - 1)]
		if target == null or not is_instance_valid(target) or target.dead:
			continue
		var source_height := 58.0
		if not attacker.projectile_id.is_empty():
			spawn_projectile(attacker.projectile_id, attacker.position + Vector2(0, -source_height), target.position + Vector2(0, -27))
		target.take_damage(damage, attacker)
		if is_instance_valid(target) and not target.dead:
			on_combatant_attack(attacker, target, damage)


func on_combatant_attack(attacker: Combatant, primary: Combatant, damage: float, actual_primary_damage: float = -1.0) -> void:
	if not is_instance_valid(primary):
		return
	var impacted: Array[Combatant] = [primary]
	var total_damage := actual_primary_damage if actual_primary_damage >= 0.0 else damage
	if attacker.has_trait("area_damage"):
		var radius := float(attacker.trait_value("area_radius", 92.0))
		radius *= get_area_radius_multiplier(attacker.team)
		var ratio := float(attacker.trait_value("area_damage_ratio", 0.5))
		for candidate in get_units_in_range(1 - attacker.team, primary.position.x, radius, primary):
			var splash_damage := damage * ratio
			var health_before: float = maxf(0.0, candidate.hp) + candidate.shield
			candidate.take_damage(splash_damage, attacker)
			var health_after: float = maxf(0.0, candidate.hp) + candidate.shield
			total_damage += maxf(0.0, health_before - health_after)
			impacted.append(candidate)
		if attacker.projectile_id.is_empty():
			spawn_effect("explosion", primary.position + Vector2(0, -24))
	for victim in impacted:
		_apply_on_hit_traits(attacker, victim)
	if attacker.has_trait("slow_attack"):
		play_combat_sound("ice_magic" if attacker.content_id == "iceelemental" else "spear", primary.position)
	var life_steal_ratio := get_tower_aura_life_steal(attacker)
	life_steal_ratio += get_tower_attack_life_steal(attacker)
	if attacker.has_trait("life_steal"):
		life_steal_ratio += float(attacker.trait_value("life_steal_ratio", 0.28))
	if life_steal_ratio > 0.0:
		# Lifesteal applies to physical attacks and spell attacks alike.
		attacker.heal(total_damage * life_steal_ratio)
		spawn_effect("heal", attacker.position + Vector2(0, -25), attacker)


func _apply_on_hit_traits(attacker: Combatant, victim: Combatant) -> void:
	if not is_instance_valid(victim) or victim.dead:
		return
	if attacker.has_trait("slow_attack"):
		var control_mult := get_control_duration_multiplier(attacker)
		victim.apply_slow(
			float(attacker.trait_value("slow_move_multiplier", 0.62)),
			float(attacker.trait_value("slow_attack_multiplier", 0.78)),
			float(attacker.trait_value("slow_duration", 2.5)) * control_mult
		)
		spawn_effect("slow", victim.position + Vector2(0, -18), victim)
	if attacker.has_trait("poison_attack"):
		var poison_duration := float(attacker.trait_value("poison_duration", 4.0)) * get_control_duration_multiplier(attacker)
		var poison_damage := float(attacker.trait_value("poison_dps", 8.0))
		if attacker.team == 0:
			poison_damage *= float(run_state.get("unit_poison_mult", 1.0))
		victim.apply_bleed(poison_damage, poison_duration)
		victim.apply_slow(float(attacker.trait_value("poison_move_multiplier", 0.72)), 1.0, poison_duration)
		spawn_effect("poison", victim.position + Vector2(0, -20), victim)


func spawn_attack_feedback(attacker: Combatant, target: Combatant) -> void:
	if not is_instance_valid(attacker) or not is_instance_valid(target):
		return
	var source_height := 62.0 if attacker.kind == "tower" else 58.0 if attacker.kind == "hero" or attacker.kind == "boss" else 30.0
	var target_height := 52.0 if target.kind == "hero" or target.kind == "boss" else 27.0
	var from_position := attacker.position + Vector2(0, -source_height)
	var to_position := target.position + Vector2(0, -target_height)
	if not attacker.projectile_id.is_empty():
		var projectile_profile := content.get_projectile(attacker.projectile_id)
		if not projectile_profile.is_empty():
			spawn_projectile(attacker.projectile_id, from_position, to_position)
			var launch_sound := attacker.attack_sound
			if launch_sound.is_empty():
				launch_sound = str(projectile_profile.get("launch_sound", ""))
			if not launch_sound.is_empty():
				play_combat_sound(launch_sound, attacker.position)
			return
	spawn_effect(attacker.hit_effect, to_position)
	play_combat_sound(attacker.attack_sound if not attacker.attack_sound.is_empty() else "sword", attacker.position)


func spawn_projectile(projectile_id: String, from_position: Vector2, to_position: Vector2) -> CombatVisualEffect:
	var projectile_profile := content.get_projectile(projectile_id)
	if projectile_profile.is_empty():
		return null
	if network_mode and network_authority:
		network_visual_event.emit("projectile", {"id": projectile_id, "from": from_position, "to": to_position})
	if not _is_visual_segment_visible(from_position.x, to_position.x) or _active_projectile_visuals >= _projectile_visual_limit():
		return null
	var projectile: CombatVisualEffect = CombatVisualEffectScript.new()
	_active_projectile_visuals += 1
	projectile.tree_exited.connect(_on_projectile_visual_exited)
	add_child(projectile)
	if str(projectile_profile.get("delivery", "projectile")) == "ground_burst":
		projectile.setup_ground_burst(self, projectile_profile, from_position, to_position)
	else:
		projectile.setup_projectile(self, projectile_profile, from_position, to_position)
	return projectile


func spawn_effect(effect_id: String, world_position: Vector2, follow_target: Combatant = null, duration_override: float = -1.0) -> CombatVisualEffect:
	var effect_profile := content.get_effect(effect_id)
	if effect_profile.is_empty():
		return null
	if network_mode and network_authority:
		network_visual_event.emit("effect", {
			"id": effect_id,
			"position": world_position,
			"follow_id": follow_target.network_entity_id if follow_target != null and is_instance_valid(follow_target) else 0,
			"duration": duration_override
		})
	var essential := effect_id in ["holy_rain", "fear_whirlwind", "unholy_rage", "barrier", "teleport", "shield"]
	var effect_limit := _effect_visual_limit() + (20 if essential else 0)
	if not is_world_x_visible(world_position.x, 180.0) or _active_effect_visuals >= effect_limit:
		return null
	if duration_override > 0.0:
		effect_profile["duration"] = duration_override
	var effect: CombatVisualEffect = CombatVisualEffectScript.new()
	_active_effect_visuals += 1
	effect.tree_exited.connect(_on_effect_visual_exited)
	add_child(effect)
	effect.setup_burst(self, effect_profile, world_position, follow_target)
	return effect


func _projectile_visual_limit() -> int:
	var base_limit := MOBILE_PROJECTILE_LIMIT if _mobile_runtime else DESKTOP_PROJECTILE_LIMIT
	var count := get_active_combatant_count()
	return roundi(base_limit * 0.60) if count >= 320 else roundi(base_limit * 0.80) if count >= 180 else base_limit


func _effect_visual_limit() -> int:
	var base_limit := MOBILE_EFFECT_LIMIT if _mobile_runtime else DESKTOP_EFFECT_LIMIT
	var count := get_active_combatant_count()
	return roundi(base_limit * 0.55) if count >= 320 else roundi(base_limit * 0.78) if count >= 180 else base_limit


func _is_visual_segment_visible(from_x: float, to_x: float) -> bool:
	if world_camera == null:
		return true
	var visible_half_width := VIEW_WIDTH / camera_zoom * 0.5 + 180.0
	var left_edge := world_camera.position.x - visible_half_width
	var right_edge := world_camera.position.x + visible_half_width
	return maxf(from_x, to_x) >= left_edge and minf(from_x, to_x) <= right_edge


func _on_projectile_visual_exited() -> void:
	_active_projectile_visuals = maxi(0, _active_projectile_visuals - 1)


func _on_effect_visual_exited() -> void:
	_active_effect_visuals = maxi(0, _active_effect_visuals - 1)


func play_combat_sound(sound_id: String, _world_position := Vector2.ZERO) -> void:
	if sound_id.is_empty():
		return
	var last_played := float(_sound_last_played.get(sound_id, -1000.0))
	if elapsed - last_played < 0.07:
		return
	var sound_path := content.get_sound(sound_id)
	if sound_path.is_empty() or not ResourceLoader.exists(sound_path):
		return
	_sound_last_played[sound_id] = elapsed
	if network_mode and network_authority:
		network_visual_event.emit("sound", {"id": sound_id, "position": _world_position})
	if (_world_position != Vector2.ZERO and not is_world_x_visible(_world_position.x, 220.0)) or _active_sound_players >= (10 if _mobile_runtime else 18):
		return
	var player := AudioStreamPlayer.new()
	_active_sound_players += 1
	player.stream = load(sound_path)
	player.volume_db = -8.0
	if AudioServer.get_bus_index("SFX") >= 0:
		player.bus = "SFX"
	add_child(player)
	player.finished.connect(func() -> void:
		_active_sound_players = maxi(0, _active_sound_players - 1)
		player.queue_free()
	)
	player.play()


func summon_from_unit(summoner: Combatant, summon_id: String) -> Combatant:
	if not is_instance_valid(summoner) or summoner.dead or not definitions.has(summon_id):
		return null
	var definition: Dictionary = definitions[summon_id].duplicate(true)
	definition["name"] = GameLocalization.text("%s召唤物") % str(definition.get("name", summon_id))
	definition["hp"] = float(definition.get("hp", 100.0)) * float(summoner.trait_value("summon_hp_ratio", 0.58))
	definition["damage"] = float(definition.get("damage", 10.0)) * float(summoner.trait_value("summon_damage_ratio", 0.62))
	if summoner.team == 0:
		var summon_power := float(run_state.get("summon_power_mult", 1.0))
		definition["hp"] = float(definition["hp"]) * summon_power
		definition["damage"] = float(definition["damage"]) * summon_power
	definition["population"] = 0
	definition["supply_cost"] = 0
	definition["summoned"] = true
	definition["lifetime"] = float(summoner.trait_value("summon_lifetime", 24.0))
	var summon_traits: Array = definition.get("traits", []).duplicate()
	summon_traits.erase("summon_water")
	summon_traits.erase("periodic_summon")
	for inherited_trait in ["poison_attack", "slow_attack", "area_damage", "life_steal", "critical"]:
		if summoner.has_trait(inherited_trait) and not summon_traits.has(inherited_trait):
			summon_traits.append(inherited_trait)
	definition["traits"] = summon_traits
	var summon_values: Dictionary = definition.get("trait_values", {}).duplicate(true)
	for value_key in summoner.trait_values:
		summon_values[value_key] = summoner.trait_values[value_key]
	definition["trait_values"] = summon_values
	var offset := -24.0 if summoner.team == 0 else 24.0
	var summoned_unit := _spawn_definition(definition, summoner.team, summoner.position + Vector2(offset, 8.0))
	spawn_effect(str(summoner.trait_value("summon_effect", "water_hit")), summoned_unit.position + Vector2(0, -22))
	play_combat_sound("summon", summoner.position)
	return summoned_unit


func trigger_self_destruct(unit: Combatant, damage: float, radius: float) -> void:
	if not is_instance_valid(unit) or unit.dead:
		return
	var center_x := unit.position.x
	radius *= get_area_radius_multiplier(unit.team)
	spawn_effect("ice_hit", unit.position + Vector2(0, -25))
	play_combat_sound("explosion", unit.position)
	for candidate in get_units_in_range(1 - unit.team, center_x, radius):
		candidate.take_damage(damage, unit)
		if unit.has_trait("poison_attack") and is_instance_valid(candidate) and not candidate.dead:
			var poison_damage := float(unit.trait_value("poison_dps", 10.0)) * (float(run_state.get("unit_poison_mult", 1.0)) if unit.team == 0 else 1.0)
			candidate.apply_bleed(poison_damage, float(unit.trait_value("poison_duration", 5.0)) * get_control_duration_multiplier(unit))
			spawn_effect("poison", candidate.position + Vector2(0, -20), candidate)
		if unit.has_trait("slow_attack") and is_instance_valid(candidate) and not candidate.dead:
			candidate.apply_slow(
				float(unit.trait_value("slow_move_multiplier", 0.5)),
				float(unit.trait_value("slow_attack_multiplier", 0.7)),
				float(unit.trait_value("slow_duration", 3.0)) * get_control_duration_multiplier(unit)
			)
	unit.take_damage(unit.max_hp * 10.0, null)


func _apply_hero_aura() -> void:
	var amount := float(run_state.get("hero_aura_heal", 0.0))
	var max_hp_ratio := float(run_state.get("hero_aura_max_hp_ratio", 0.0))
	if (amount <= 0.0 and max_hp_ratio <= 0.0) or hero == null or not is_instance_valid(hero) or hero.dead:
		return
	spawn_effect("healing_domain", hero.position + Vector2(0, -18), hero)
	for ally in get_units_in_range(0, hero.position.x, 150.0):
		ally.heal(amount + ally.max_hp * max_hp_ratio)


func _apply_network_hero_aura(team_id: int) -> void:
	var team_hero: Combatant = network_heroes.get(team_id)
	if team_hero == null or not is_instance_valid(team_hero) or team_hero.dead:
		return
	var state := get_team_run_state(team_id)
	var amount := float(state.get("hero_aura_heal", 0.0))
	var max_hp_ratio := float(state.get("hero_aura_max_hp_ratio", 0.0))
	if amount <= 0.0 and max_hp_ratio <= 0.0:
		return
	spawn_effect("healing_domain", team_hero.position + Vector2(0, -18), team_hero)
	for ally in get_units_in_range(team_id, team_hero.position.x, 150.0):
		ally.heal(amount + ally.max_hp * max_hp_ratio)


func _apply_castle_healing_domain() -> void:
	var amount := float(run_state.get("castle_heal_per_second", 0.0))
	var max_hp_ratio := float(run_state.get("castle_heal_max_hp_ratio", 0.0))
	if (amount > 0.0 or max_hp_ratio > 0.0) and left_castle != null and is_instance_valid(left_castle) and not left_castle.dead:
		left_castle.heal(amount * 0.5 + left_castle.max_hp * max_hp_ratio)
		for ally in get_units_in_range(0, left_castle.position.x, 285.0, left_castle):
			ally.heal(amount + ally.max_hp * max_hp_ratio)
		spawn_effect("healing_domain", left_castle.position + Vector2(72, -35), left_castle)
	if right_castle != null and is_instance_valid(right_castle) and not right_castle.dead:
		var enemy_healing := _get_enemy_healing_per_second()
		right_castle.heal(enemy_healing)
		for enemy in get_units_in_range(1, right_castle.position.x, 285.0, right_castle):
			enemy.heal(enemy_healing)
		if right_castle.content_id == "castle_undead":
			spawn_effect("blight_healing", right_castle.position + Vector2(-65, -28), right_castle)
		else:
			spawn_effect("castle_repair", right_castle.position + Vector2(-45, -105), right_castle)


func _apply_tower_guard_aura() -> void:
	if tower_guard_stage > 0 and tower_aura_heal_per_second > 0.0:
		for ally in allies:
			if is_instance_valid(ally) and not ally.dead and _is_inside_team_tower_aura(ally):
				ally.heal(tower_aura_heal_per_second)
		for tower in left_towers:
			if is_instance_valid(tower) and not tower.dead:
				spawn_effect("healing_domain", tower.position + Vector2(0, -18), tower)
	for enemy in enemies:
		if is_instance_valid(enemy) and not enemy.dead and _is_inside_team_tower_aura(enemy):
			enemy.heal(ENEMY_TOWER_AURA_HEAL)


func get_area_radius_multiplier(team_id: int) -> float:
	if network_mode:
		return float(get_team_run_state(team_id).get("area_radius_mult", 1.0))
	return float(run_state.get("area_radius_mult", 1.0)) if team_id == 0 else 1.0


func trigger_rune_explosion(center: Combatant, damage: float, source: Combatant = null) -> void:
	if not is_instance_valid(center):
		return
	var center_x := center.position.x
	var source_team := source.team if is_instance_valid(source) else 0
	var radius := 95.0 * get_area_radius_multiplier(source_team)
	spawn_effect("explosion", center.position + Vector2(0, -24))
	play_combat_sound("explosion", center.position)
	for enemy in get_units_in_range(1 - source_team, center_x, radius):
		enemy.take_damage(damage, source if is_instance_valid(source) else hero)


func apply_card(card: Dictionary) -> void:
	if network_mode:
		if network_replica:
			network_command_requested.emit("apply_card", {"card": card.duplicate(true)})
		else:
			apply_network_card(network_local_team, card)
		return
	for effect in card.get("effects", []):
		var stat := str(effect.get("stat", ""))
		var operation := str(effect.get("op", "add"))
		if stat == "unlock_skill_stage":
			var staged_skill_id := str(effect.get("skill_id", ""))
			hero_skill_stages[staged_skill_id] = mini(3, int(hero_skill_stages.get(staged_skill_id, 0)) + 1)
			unlock_skill(staged_skill_id)
			continue
		if stat == "unlock_skill":
			unlock_skill(str(effect.get("skill_id", "")))
			continue
		var value := float(effect.get("value", 0.0))
		if stat == "heal_castle":
			left_castle.heal(value)
			continue
		if stat == "castle_max_hp":
			_increase_player_castle_max_hp(value)
			continue
		if stat == "hero_training_stage_bonus":
			hero_training_stage = mini(3, hero_training_stage + 1)
			var hero_damage_bonuses := [0.0, 0.50, 0.50, 1.00]
			var hero_damage_bonus: float = hero_damage_bonuses[hero_training_stage]
			run_state["hero_damage_mult"] = float(run_state["hero_damage_mult"]) + hero_damage_bonus
			battle_message.emit(GameLocalization.text("英雄磨炼 %d/3：英雄伤害 +%d%%") % [hero_training_stage, roundi(hero_damage_bonus * 100.0)])
			continue
		if stat == "hero_vitality_stage_bonus":
			hero_vitality_stage = mini(3, hero_vitality_stage + 1)
			var flat_bonuses := [0.0, 1000.0, 1500.0, 3000.0]
			var ratio_bonuses := [0.0, 0.25, 0.30, 0.50]
			var flat_bonus: float = flat_bonuses[hero_vitality_stage]
			var ratio_bonus: float = ratio_bonuses[hero_vitality_stage]
			run_state["hero_flat_hp_bonus"] = float(run_state.get("hero_flat_hp_bonus", 0.0)) + flat_bonus
			run_state["hero_hp_mult"] = float(run_state["hero_hp_mult"]) * (1.0 + ratio_bonus)
			if is_instance_valid(hero):
				var old_max := hero.max_hp
				hero.max_hp = (hero.max_hp + flat_bonus) * (1.0 + ratio_bonus)
				hero.hp += hero.max_hp - old_max
				hero.queue_redraw()
			continue
		if stat == "quick_hammer_stage_bonus":
			var stage := mini(3, int(run_state.get("quick_hammer_stage", 0)) + 1)
			run_state["quick_hammer_stage"] = stage
			run_state["hero_attack_speed_mult"] = [1.0, 2.0, 4.0, 6.0][stage]
			continue
		if stat == "archery_training_stage_bonus":
			var stage := mini(3, int(run_state.get("archery_training_stage", 0)) + 1)
			run_state["archery_training_stage"] = stage
			run_state["hero_damage_mult"] = [1.0, 1.30, 1.60, 2.00][stage]
			continue
		if stat == "strong_shot_stage_bonus":
			var stage := mini(3, int(run_state.get("strong_shot_stage", 0)) + 1)
			run_state["strong_shot_stage"] = stage
			run_state["strong_shot_chance"] = [0.0, 0.20, 0.40, 0.60][stage]
			continue
		if stat == "explosive_arrow_stage_bonus":
			var stage := mini(3, int(run_state.get("explosive_arrow_stage", 0)) + 1)
			run_state["explosive_arrow_stage"] = stage
			run_state["area_attack_chance"] = [0.0, 0.30, 0.40, 0.60][stage]
			continue
		if stat == "eagle_eye_stage_bonus":
			var old_stage := int(run_state.get("eagle_eye_stage", 0))
			var stage := mini(3, old_stage + 1)
			var targets := [0.0, 50.0, 100.0, 150.0]
			var delta_range: float = targets[stage] - targets[old_stage]
			run_state["eagle_eye_stage"] = stage
			run_state["hero_range_bonus"] = float(run_state["hero_range_bonus"]) + delta_range
			if is_instance_valid(hero):
				hero.attack_range += delta_range
			continue
		if stat == "ranged_damage_reduction_stage_bonus":
			var stage := mini(3, int(run_state.get("ranged_damage_reduction_stage", 0)) + 1)
			run_state["ranged_damage_reduction_stage"] = stage
			run_state["ranged_damage_reduction"] = [0.0, 0.50, 0.70, 0.90][stage]
			continue
		if stat == "hero_aura_max_hp_ratio_stage_bonus":
			var old_aura_stage := int(run_state.get("hero_aura_stage", 0))
			var new_aura_stage := mini(3, old_aura_stage + 1)
			var aura_ratios := [0.0, 0.20, 0.30, 0.50]
			run_state["hero_aura_stage"] = new_aura_stage
			run_state["hero_aura_max_hp_ratio"] = aura_ratios[new_aura_stage]
			battle_message.emit(GameLocalization.text("吸血光环 %d/3：每秒恢复最大生命值 %d%%") % [new_aura_stage, roundi(float(run_state["hero_aura_max_hp_ratio"]) * 100.0)])
			continue
		if stat == "tower_life_steal_stage_bonus":
			var old_tower_steal_stage := int(run_state.get("tower_life_steal_stage", 0))
			var new_tower_steal_stage := mini(5, old_tower_steal_stage + 1)
			var tower_steal_ratios := [0.0, 0.05, 0.10, 0.15, 0.20, 0.30]
			run_state["tower_life_steal_stage"] = new_tower_steal_stage
			run_state["tower_life_steal_ratio"] = tower_steal_ratios[new_tower_steal_stage]
			battle_message.emit(GameLocalization.text("水元素 %d/5：防御塔获得 %d%% 伤害吸血") % [new_tower_steal_stage, roundi(float(run_state["tower_life_steal_ratio"]) * 100.0)])
			continue
		if stat == "grievous_wounds_stage_bonus":
			var old_wound_stage := int(run_state.get("grievous_wounds_stage", 0))
			var new_wound_stage := mini(3, old_wound_stage + 1)
			var wound_ratios := [0.0, 0.30, 0.40, 0.60]
			run_state["grievous_wounds_stage"] = new_wound_stage
			run_state["grievous_wounds_ratio"] = wound_ratios[new_wound_stage]
			battle_message.emit(GameLocalization.text("重伤 %d/3：敌方生命恢复与吸血降低 %d%%") % [new_wound_stage, roundi(float(run_state["grievous_wounds_ratio"]) * 100.0)])
			continue
		if stat == "reinforced_armor_stage_bonus":
			var old_armor_stage := int(run_state.get("reinforced_armor_stage", 0))
			var new_armor_stage := mini(3, old_armor_stage + 1)
			var hp_bonuses := [0.0, 0.18, 0.18, 0.30]
			var defense_bonuses := [0.0, 5.0, 10.0, 20.0]
			var hp_bonus: float = hp_bonuses[new_armor_stage]
			var defense_bonus: float = defense_bonuses[new_armor_stage]
			var old_hp_multiplier := float(run_state["unit_hp_mult"])
			run_state["unit_hp_mult"] = old_hp_multiplier + hp_bonus
			run_state["unit_armor_bonus"] = float(run_state["unit_armor_bonus"]) + defense_bonus
			run_state["unit_magic_resistance_bonus"] = float(run_state["unit_magic_resistance_bonus"]) + defense_bonus
			run_state["reinforced_armor_stage"] = new_armor_stage
			_apply_hp_growth("unit_hp_mult", float(run_state["unit_hp_mult"]) / maxf(0.01, old_hp_multiplier))
			_apply_flat_unit_defense_delta(defense_bonus)
			battle_message.emit(GameLocalization.text("加固护甲 %d/3：生命 +%d%%，护甲与魔抗 +%d") % [new_armor_stage, roundi(hp_bonus * 100.0), roundi(defense_bonus)])
			continue
		if stat == "spawn_shield_stage_bonus":
			var old_shield_stage := int(run_state.get("spawn_barrier_stage", 0))
			var new_shield_stage := mini(3, old_shield_stage + 1)
			var shield_targets := [0.0, 100.0, 300.0, 600.0]
			run_state["spawn_shield"] = float(run_state["spawn_shield"]) + shield_targets[new_shield_stage] - shield_targets[old_shield_stage]
			run_state["spawn_barrier_stage"] = new_shield_stage
			battle_message.emit(GameLocalization.text("整装护盾 %d/3：新召唤单位获得 %d 护盾") % [new_shield_stage, roundi(shield_targets[new_shield_stage])])
			continue
		if stat == "multi_shot_stage_bonus":
			multi_shot_stage = mini(3, multi_shot_stage + 1)
			var extra_target_counts := [0, 1, 2, 4]
			run_state["split_shot"] = extra_target_counts[multi_shot_stage]
			battle_message.emit(GameLocalization.text("多重箭 %d/3：额外攻击目标 +%d") % [multi_shot_stage, int(run_state["split_shot"])])
			continue
		if stat == "hero_multishot_stage_bonus":
			hero_multishot_stage = mini(3, hero_multishot_stage + 1)
			var multishot_chances := [0.0, 0.08, 0.14, 0.22]
			run_state["hero_multishot_chance"] = multishot_chances[hero_multishot_stage]
			battle_message.emit(GameLocalization.text("多重射击 %d/3：触发率 %d%%，触发时额外射出 3—5 支箭") % [hero_multishot_stage, roundi(float(run_state["hero_multishot_chance"]) * 100.0)])
			continue
		if stat == "emergency_supply_stage_bonus":
			emergency_supply_stage = mini(5, emergency_supply_stage + 1)
			var supply_cap_bonuses := [0.0, 50.0, 50.0, 100.0, 150.0, 300.0]
			var castle_hp_bonuses := [0.0, 1000.0, 1000.0, 1500.0, 2000.0, 4000.0]
			var cap_bonus: float = supply_cap_bonuses[emergency_supply_stage]
			var hp_bonus: float = castle_hp_bonuses[emergency_supply_stage]
			supply_cap += cap_bonus
			_increase_player_castle_max_hp(hp_bonus)
			battle_message.emit(GameLocalization.text("补给工程 %d/5：补给上限 +%d，城堡生命上限 +%d") % [emergency_supply_stage, roundi(cap_bonus), roundi(hp_bonus)])
			continue
		if stat == "grant_supply":
			supply += value
			continue
		if stat == "population_cap":
			population_cap_bonus += roundi(value)
			continue
		if stat == "population_stage_bonus":
			population_reward_stage += 1
			var stage_bonus := roundi(float(effect.get("final_value", value))) if population_reward_stage >= 5 else roundi(value)
			population_cap_bonus += stage_bonus
			battle_message.emit(GameLocalization.text("军团扩编 %d/5：人口上限 +%d") % [population_reward_stage, stage_bonus])
			continue
		if stat == "supply_rate_stage_bonus":
			supply_reward_stage += 1
			var supply_bonus := float(effect.get("final_value", value)) if supply_reward_stage >= 5 else value
			supply_rate += supply_bonus
			battle_message.emit(GameLocalization.text("补给动员 %d/5：每秒补给 +%.1f") % [supply_reward_stage, supply_bonus])
			continue
		if stat == "castle_wall_stage_bonus":
			castle_wall_stage = mini(5, castle_wall_stage + 1)
			var wall_bonus := float(effect.get("final_value", value)) if castle_wall_stage >= 5 else value
			if left_castle_wall == null or not is_instance_valid(left_castle_wall):
				left_castle_wall_restore_remaining = 0.0
				left_castle_wall = _spawn_castle_wall(0)
			else:
				left_castle_wall.max_hp += wall_bonus
				left_castle_wall.hp += wall_bonus
				left_castle_wall.queue_redraw()
			spawn_effect("barrier", left_castle_wall.position + Vector2(0, -55), left_castle_wall)
			battle_message.emit(GameLocalization.text("城堡防御墙 %d/5：耐久 +%d") % [castle_wall_stage, roundi(wall_bonus)])
			continue
		if stat == "healing_domain_stage_bonus":
			healing_domain_stage += 1
			var healing_bonus := float(effect.get("final_value", value)) if healing_domain_stage >= 5 else value
			run_state["castle_heal_max_hp_ratio"] = float(run_state["castle_heal_max_hp_ratio"]) + healing_bonus
			battle_message.emit(GameLocalization.text("回血领域 %d/5：领域治疗 +%.1f/秒") % [healing_domain_stage, healing_bonus])
			continue
		if stat == "kill_gold_stage_bonus":
			kill_gold_stage += 1
			var gold_ratio_bonus := float(effect.get("final_value", value)) if kill_gold_stage >= 5 else value
			run_state["kill_gold_ratio"] = float(run_state["kill_gold_ratio"]) + gold_ratio_bonus
			battle_message.emit(GameLocalization.text("掠夺军令 %d/5：击杀金币倍率 +%d%%") % [kill_gold_stage, roundi(gold_ratio_bonus * 100.0)])
			continue
		if stat == "gem_drop_stage_bonus":
			gem_drop_stage = mini(3, gem_drop_stage + 1)
			var chances := [0.0, 0.0025, 0.005, 0.012]
			run_state["gem_drop_chance"] = chances[gem_drop_stage]
			run_state["gem_double_chance"] = 0.18 if gem_drop_stage >= 3 else 0.0
			battle_message.emit(GameLocalization.text("宝石猎手 %d/3：敌军开始低概率掉落宝石") % gem_drop_stage)
			continue
		if stat == "mobilization_stage_bonus":
			var old_stage := mobilization_stage
			mobilization_stage = mini(3, mobilization_stage + 1)
			var attack_speed_targets := [0.0, 0.18, 0.20, 0.20]
			var old_bonus: float = attack_speed_targets[old_stage]
			var new_bonus: float = attack_speed_targets[mobilization_stage]
			run_state["attack_speed_mult"] = float(run_state["attack_speed_mult"]) + new_bonus - old_bonus
			if old_stage == 0:
				mobilization_remaining = mobilization_interval
			var summon_counts := [0, 1, 3, 5]
			battle_message.emit(GameLocalization.text("全员动员 %d/3：每 30 秒自动召唤近战与远程单位各 %d 个，全军攻速 +%d%%") % [mobilization_stage, summon_counts[mobilization_stage], roundi(new_bonus * 100.0)])
			continue
		if stat == "tower_aegis_stage_bonus":
			tower_aegis_stage = mini(3, tower_aegis_stage + 1)
			var shield_bonuses := [0.0, 1000.0, 2000.0, 3000.0]
			var regeneration_bonuses := [0.0, 50.0, 100.0, 200.0]
			var shield_bonus: float = shield_bonuses[tower_aegis_stage]
			var regeneration_bonus: float = regeneration_bonuses[tower_aegis_stage]
			tower_shield_bonus += shield_bonus
			tower_regeneration_per_second += regeneration_bonus
			for tower in left_towers:
				if is_instance_valid(tower) and not tower.dead:
					tower.add_shield(shield_bonus)
					if not tower.has_trait("regeneration"):
						tower.traits.append("regeneration")
					tower.trait_values["regeneration_per_second"] = tower_regeneration_per_second
			battle_message.emit(GameLocalization.text("塔盾再生 %d/3：防御塔护盾 +%d，每秒回血 +%d") % [tower_aegis_stage, roundi(shield_bonus), roundi(regeneration_bonus)])
			continue
		if stat == "tower_fortification_stage_bonus":
			tower_fortification_stage = mini(3, tower_fortification_stage + 1)
			var hp_bonuses := [0.0, 1000.0, 2000.0, 4000.0]
			var defense_bonuses := [0.0, 20.0, 40.0, 100.0]
			var hp_bonus: float = hp_bonuses[tower_fortification_stage]
			var defense_bonus: float = defense_bonuses[tower_fortification_stage]
			tower_max_hp_bonus += hp_bonus
			tower_armor_bonus += defense_bonus
			tower_magic_resistance_bonus += defense_bonus
			for tower in left_towers:
				if is_instance_valid(tower) and not tower.dead:
					tower.max_hp += hp_bonus
					tower.hp += hp_bonus
					tower.armor += defense_bonus
					tower.magic_resistance += defense_bonus
					tower.queue_redraw()
			battle_message.emit(GameLocalization.text("防御塔加固 %d/3：生命上限 +%d，双抗 +%d") % [tower_fortification_stage, roundi(hp_bonus), roundi(defense_bonus)])
			continue
		if stat == "tower_guard_aura_stage_bonus":
			tower_guard_stage = mini(3, tower_guard_stage + 1)
			var heal_bonuses := [0.0, 10.0, 20.0, 40.0]
			var guard_bonuses := [0.0, 10.0, 20.0, 40.0]
			tower_aura_heal_per_second += heal_bonuses[tower_guard_stage]
			tower_aura_defense_bonus += guard_bonuses[tower_guard_stage]
			battle_message.emit(GameLocalization.text("守塔领域 %d/3：领域内每秒回血 +%d，双抗 +%d") % [tower_guard_stage, roundi(heal_bonuses[tower_guard_stage]), roundi(guard_bonuses[tower_guard_stage])])
			continue
		if stat == "tower_assault_aura_stage_bonus":
			tower_assault_stage = mini(3, tower_assault_stage + 1)
			var power_bonuses := [0.0, 10.0, 20.0, 40.0]
			var steal_bonuses := [0.0, 0.05, 0.10, 0.20]
			tower_aura_power_bonus += power_bonuses[tower_assault_stage]
			tower_aura_life_steal += steal_bonuses[tower_assault_stage]
			battle_message.emit(GameLocalization.text("攻塔领域 %d/3：领域内攻击/法强 +%d，全伤害吸血 +%d%%") % [tower_assault_stage, roundi(power_bonuses[tower_assault_stage]), roundi(steal_bonuses[tower_assault_stage] * 100.0)])
			continue
		if stat == "supply_rate":
			supply_rate += value
			continue
		if not run_state.has(stat):
			continue
		var old_value = run_state[stat]
		if operation == "mul":
			run_state[stat] = float(old_value) * value
		else:
			run_state[stat] = float(old_value) + value

		if stat == "unit_hp_mult" or stat == "hero_hp_mult":
			var growth_ratio := float(run_state[stat]) / maxf(0.01, float(old_value))
			_apply_hp_growth(stat, growth_ratio)
		if stat == "hero_range_bonus" and hero != null and is_instance_valid(hero):
			hero.attack_range += value
		if stat == "ranged_range_mult":
			var range_growth := float(run_state[stat]) / maxf(0.01, float(old_value))
			for ally in allies:
				if is_instance_valid(ally) and not ally.dead and is_ranged_attacker(ally):
					ally.attack_range *= range_growth
		if stat == "unit_flat_hp_bonus":
			_apply_flat_unit_hp_delta(float(run_state[stat]) - float(old_value))

	run_state["spawn_cost_mult"] = maxf(0.45, float(run_state["spawn_cost_mult"]))
	run_state["crit_chance"] = minf(0.65, float(run_state["crit_chance"]))
	run_state["status_immunity_chance"] = clampf(float(run_state["status_immunity_chance"]), 0.0, 0.85)
	run_state["forge_success_bonus"] = clampf(float(run_state["forge_success_bonus"]), 0.0, 0.50)
	run_state["double_cast_chance"] = clampf(float(run_state["double_cast_chance"]), 0.0, 0.60)
	run_state["market_gold_discount"] = clampf(float(run_state["market_gold_discount"]), 0.0, 0.50)
	battle_message.emit(GameLocalization.text("获得：%s") % str(card.get("name", GameLocalization.text("奖励"))))
	_emit_stats()


func apply_network_card(team_id: int, card: Dictionary) -> bool:
	if not network_mode or not network_authority or team_id not in [0, 1]:
		return false
	var state: Dictionary = network_team_run_state.get(team_id, run_state.duplicate(true))
	var stages: Dictionary = network_team_card_stages.get(team_id, {})
	var team_units: Array[Combatant] = allies if team_id == 0 else enemies
	var team_castle: Combatant = left_castle if team_id == 0 else right_castle
	var team_towers: Array[Combatant] = left_towers if team_id == 0 else right_towers
	for effect_value in card.get("effects", []):
		var effect: Dictionary = effect_value
		var stat := str(effect.get("stat", ""))
		var operation := str(effect.get("op", "add"))
		var value := float(effect.get("value", 0.0))
		if stat == "unlock_skill_stage":
			var staged_skill_id := str(effect.get("skill_id", ""))
			state["skill_stage_%s" % staged_skill_id] = mini(3, int(state.get("skill_stage_%s" % staged_skill_id, 0)) + 1)
			var unlocked: Array = state.get("unlocked_skills", []).duplicate()
			if staged_skill_id not in unlocked:
				unlocked.append(staged_skill_id)
			state["unlocked_skills"] = unlocked
			continue
		if stat == "unlock_skill":
			var unlocked_skill_id := str(effect.get("skill_id", ""))
			var unlocked: Array = state.get("unlocked_skills", []).duplicate()
			if unlocked_skill_id not in unlocked:
				unlocked.append(unlocked_skill_id)
			state["unlocked_skills"] = unlocked
			continue
		if stat == "grant_supply":
			network_team_supply[team_id] = minf(float(network_team_supply_cap[team_id]), float(network_team_supply[team_id]) + value)
			continue
		if stat == "population_cap":
			network_team_population_bonus[team_id] = int(network_team_population_bonus.get(team_id, 0)) + roundi(value)
			continue
		if stat == "supply_rate":
			network_team_supply_rate[team_id] = float(network_team_supply_rate.get(team_id, 8.0)) + value
			continue
		if stat == "heal_castle" and is_instance_valid(team_castle):
			team_castle.heal(value)
			continue
		if stat == "castle_max_hp" and is_instance_valid(team_castle):
			team_castle.max_hp += value
			team_castle.hp += value
			continue
		var stage := int(stages.get(stat, 0)) + 1
		if stat.ends_with("_stage_bonus"):
			stages[stat] = stage
		match stat:
			"hero_vitality_stage_bonus":
				var vitality_stage := mini(stage, 3)
				var flat_bonus: float = [0.0, 1000.0, 1500.0, 3000.0][vitality_stage]
				var ratio_bonus: float = [0.0, 0.25, 0.30, 0.50][vitality_stage]
				state["hero_flat_hp_bonus"] = float(state.get("hero_flat_hp_bonus", 0.0)) + flat_bonus
				state["hero_hp_mult"] = float(state["hero_hp_mult"]) * (1.0 + ratio_bonus)
				for unit in team_units:
					if is_instance_valid(unit) and not unit.dead and unit.kind == "hero":
						var old_max := unit.max_hp
						unit.max_hp = (unit.max_hp + flat_bonus) * (1.0 + ratio_bonus)
						unit.hp += unit.max_hp - old_max
				continue
			"quick_hammer_stage_bonus":
				state["hero_attack_speed_mult"] = [1.0, 2.0, 4.0, 6.0][mini(stage, 3)]
				continue
			"archery_training_stage_bonus":
				state["hero_damage_mult"] = [1.0, 1.30, 1.60, 2.00][mini(stage, 3)]
				continue
			"strong_shot_stage_bonus":
				state["strong_shot_chance"] = [0.0, 0.20, 0.40, 0.60][mini(stage, 3)]
				continue
			"explosive_arrow_stage_bonus":
				state["area_attack_chance"] = [0.0, 0.30, 0.40, 0.60][mini(stage, 3)]
				continue
			"eagle_eye_stage_bonus":
				var new_range: float = [0.0, 50.0, 100.0, 150.0][mini(stage, 3)]
				var old_range := float(state.get("hero_range_bonus", 0.0))
				state["hero_range_bonus"] = new_range
				var team_hero: Combatant = network_heroes.get(team_id)
				if is_instance_valid(team_hero):
					team_hero.attack_range += new_range - old_range
				continue
			"ranged_damage_reduction_stage_bonus":
				state["ranged_damage_reduction"] = [0.0, 0.50, 0.70, 0.90][mini(stage, 3)]
				continue
			"hero_aura_max_hp_ratio_stage_bonus":
				var aura_stage := mini(stage, 3)
				state["hero_aura_stage"] = aura_stage
				state["hero_aura_max_hp_ratio"] = [0.0, 0.20, 0.30, 0.50][aura_stage]
			"tower_life_steal_stage_bonus":
				var tower_steal_stage := mini(5, int(state.get("tower_life_steal_stage", 0)) + 1)
				state["tower_life_steal_stage"] = tower_steal_stage
				state["tower_life_steal_ratio"] = [0.0, 0.05, 0.10, 0.15, 0.20, 0.30][tower_steal_stage]
			"grievous_wounds_stage_bonus":
				var wound_stage := mini(3, int(state.get("grievous_wounds_stage", 0)) + 1)
				state["grievous_wounds_stage"] = wound_stage
				state["grievous_wounds_ratio"] = [0.0, 0.30, 0.40, 0.60][wound_stage]
				continue
			"reinforced_armor_stage_bonus":
				var armor_stage := mini(stage, 3)
				var hp_bonus: float = [0.0, 0.18, 0.18, 0.30][armor_stage]
				var defense_bonus: float = [0.0, 5.0, 10.0, 20.0][armor_stage]
				var previous_hp_multiplier := float(state["unit_hp_mult"])
				state["unit_hp_mult"] = previous_hp_multiplier + hp_bonus
				state["unit_armor_bonus"] = float(state["unit_armor_bonus"]) + defense_bonus
				state["unit_magic_resistance_bonus"] = float(state["unit_magic_resistance_bonus"]) + defense_bonus
				for unit in team_units:
					if not is_instance_valid(unit) or unit.dead or unit.kind in ["hero", "castle", "tower", "barracks"]:
						continue
					var previous_max := unit.max_hp
					unit.max_hp *= float(state["unit_hp_mult"]) / maxf(0.01, previous_hp_multiplier)
					unit.hp += unit.max_hp - previous_max
					unit.armor += defense_bonus
					unit.magic_resistance += defense_bonus
					unit.queue_redraw()
				continue
			"spawn_shield_stage_bonus":
				var shield_stage := mini(stage, 3)
				var previous_shield_stage := mini(shield_stage - 1, 3)
				var shield_targets := [0.0, 100.0, 300.0, 600.0]
				state["spawn_shield"] = float(state["spawn_shield"]) + shield_targets[shield_stage] - shield_targets[previous_shield_stage]
				continue
			"hero_training_stage_bonus":
				state["hero_damage_mult"] = float(state["hero_damage_mult"]) + ([0.0, 0.50, 0.50, 1.00][mini(stage, 3)])
				continue
			"multi_shot_stage_bonus":
				state["split_shot"] = [0, 1, 2, 4][mini(stage, 3)]
				continue
			"hero_multishot_stage_bonus":
				state["hero_multishot_chance"] = [0.0, 0.08, 0.14, 0.22][mini(stage, 3)]
				continue
			"emergency_supply_stage_bonus":
				var cap_bonus: float = [0.0, 50.0, 50.0, 100.0, 150.0, 300.0][mini(stage, 5)]
				var hp_bonus: float = [0.0, 1000.0, 1000.0, 1500.0, 2000.0, 4000.0][mini(stage, 5)]
				network_team_supply_cap[team_id] = float(network_team_supply_cap[team_id]) + cap_bonus
				if is_instance_valid(team_castle):
					team_castle.max_hp += hp_bonus
					team_castle.hp += hp_bonus
				continue
			"population_stage_bonus":
				var population_bonus := roundi(float(effect.get("final_value", value))) if stage >= 5 else roundi(value)
				network_team_population_bonus[team_id] = int(network_team_population_bonus.get(team_id, 0)) + population_bonus
				continue
			"supply_rate_stage_bonus":
				var rate_bonus := float(effect.get("final_value", value)) if stage >= 5 else value
				network_team_supply_rate[team_id] = float(network_team_supply_rate.get(team_id, 8.0)) + rate_bonus
				continue
			"castle_wall_stage_bonus":
				var team_wall: Combatant = left_castle_wall if team_id == 0 else right_castle_wall
				if not is_instance_valid(team_wall):
					team_wall = _spawn_castle_wall(team_id, stage)
					if team_id == 0: left_castle_wall = team_wall
					else: right_castle_wall = team_wall
				else:
					var wall_bonus := float(effect.get("final_value", value)) if stage >= 5 else value
					team_wall.max_hp += wall_bonus
					team_wall.hp += wall_bonus
				continue
			"healing_domain_stage_bonus":
				state["castle_heal_max_hp_ratio"] = float(state.get("castle_heal_max_hp_ratio", 0.0)) + (float(effect.get("final_value", value)) if stage >= 5 else value)
				continue
			"kill_gold_stage_bonus":
				state["kill_gold_ratio"] = float(state.get("kill_gold_ratio", 0.0)) + (float(effect.get("final_value", value)) if stage >= 5 else value)
				continue
			"gem_drop_stage_bonus":
				state["gem_drop_chance"] = [0.0, 0.0025, 0.005, 0.012][mini(stage, 3)]
				state["gem_double_chance"] = 0.18 if stage >= 3 else 0.0
				continue
			"mobilization_stage_bonus":
				var old_mobilization_stage := int(network_team_mobilization_stage.get(team_id, 0))
				var new_mobilization_stage := mini(3, old_mobilization_stage + 1)
				var attack_speed_targets := [0.0, 0.18, 0.20, 0.20]
				state["attack_speed_mult"] = float(state["attack_speed_mult"]) + float(attack_speed_targets[new_mobilization_stage]) - float(attack_speed_targets[old_mobilization_stage])
				network_team_mobilization_stage[team_id] = new_mobilization_stage
				if old_mobilization_stage == 0:
					network_team_mobilization_remaining[team_id] = mobilization_interval
				continue
			"tower_aegis_stage_bonus":
				var shield_bonus: float = float([0.0, 1000.0, 2000.0, 3000.0][mini(stage, 3)])
				var regeneration_bonus: float = float([0.0, 50.0, 100.0, 200.0][mini(stage, 3)])
				for tower in team_towers:
					if is_instance_valid(tower) and not tower.dead:
						tower.add_shield(shield_bonus)
						if not tower.has_trait("regeneration"):
							tower.traits.append("regeneration")
						tower.trait_values["regeneration_per_second"] = float(tower.trait_values.get("regeneration_per_second", 0.0)) + regeneration_bonus
				continue
			"tower_fortification_stage_bonus":
				var tower_hp_bonus: float = float([0.0, 1000.0, 2000.0, 4000.0][mini(stage, 3)])
				var defense_bonus: float = float([0.0, 20.0, 40.0, 100.0][mini(stage, 3)])
				for tower in team_towers:
					if is_instance_valid(tower) and not tower.dead:
						tower.max_hp += tower_hp_bonus
						tower.hp += tower_hp_bonus
						tower.armor += defense_bonus
						tower.magic_resistance += defense_bonus
				continue
		if not state.has(stat):
			continue
		var old_value = state[stat]
		state[stat] = float(old_value) * value if operation == "mul" else float(old_value) + value
		if stat in ["unit_hp_mult", "hero_hp_mult"]:
			var growth_ratio := float(state[stat]) / maxf(0.01, float(old_value))
			for unit in team_units:
				if not is_instance_valid(unit) or unit.dead or unit.kind in ["castle", "tower", "barracks"]:
					continue
				if (stat == "hero_hp_mult") != (unit.kind == "hero"):
					continue
				var previous_max := unit.max_hp
				unit.max_hp *= growth_ratio
				unit.hp += unit.max_hp - previous_max
		if stat == "hero_range_bonus":
			var team_hero: Combatant = network_heroes.get(team_id)
			if is_instance_valid(team_hero):
				team_hero.attack_range += value
		if stat == "ranged_range_mult":
			var range_growth := float(state[stat]) / maxf(0.01, float(old_value))
			for unit in team_units:
				if is_instance_valid(unit) and not unit.dead and is_ranged_attacker(unit):
					unit.attack_range *= range_growth
		if stat == "unit_flat_hp_bonus":
			var hp_delta := float(state[stat]) - float(old_value)
			for unit in team_units:
				if is_instance_valid(unit) and not unit.dead and unit.kind not in ["hero", "castle", "tower", "barracks"]:
					unit.max_hp += hp_delta
					unit.hp += maxf(0.0, hp_delta)
	state["spawn_cost_mult"] = maxf(0.45, float(state["spawn_cost_mult"]))
	state["crit_chance"] = minf(0.65, float(state["crit_chance"]))
	state["status_immunity_chance"] = clampf(float(state["status_immunity_chance"]), 0.0, 0.85)
	state["double_cast_chance"] = clampf(float(state["double_cast_chance"]), 0.0, 0.60)
	state["market_gold_discount"] = clampf(float(state["market_gold_discount"]), 0.0, 0.50)
	network_team_run_state[team_id] = state
	network_team_card_stages[team_id] = stages
	_apply_network_local_resources()
	_emit_stats()
	return true


func _increase_player_castle_max_hp(amount: float) -> void:
	if amount <= 0.0 or left_castle == null or not is_instance_valid(left_castle) or left_castle.dead:
		return
	left_castle.max_hp += amount
	left_castle.hp += amount
	left_castle.queue_redraw()


func _apply_hp_growth(stat: String, growth_ratio: float) -> void:
	for unit in allies:
		if not is_instance_valid(unit) or unit.dead or unit.kind in ["castle", "tower", "barracks"]:
			continue
		if (stat == "hero_hp_mult") != (unit.kind == "hero"):
			continue
		var previous_max := unit.max_hp
		unit.max_hp *= growth_ratio
		unit.hp += unit.max_hp - previous_max
		unit.queue_redraw()


func _apply_flat_unit_defense_delta(delta: float) -> void:
	for unit in allies:
		if not is_instance_valid(unit) or unit.dead or unit.kind in ["hero", "castle", "tower", "barracks"]:
			continue
		unit.armor += delta
		unit.magic_resistance += delta
		unit.queue_redraw()


func _apply_flat_unit_hp_delta(delta: float) -> void:
	for unit in allies:
		if not is_instance_valid(unit) or unit.dead or unit.kind == "castle" or unit.kind == "hero":
			continue
		unit.max_hp = maxf(1.0, unit.max_hp + delta)
		unit.hp = clampf(unit.hp + maxf(0.0, delta), 1.0, unit.max_hp)
		unit.queue_redraw()


func _on_combatant_died(unit: Combatant, _killer) -> void:
	allies.erase(unit)
	enemies.erase(unit)
	if unit.team == 0:
		population_current = maxi(0, population_current - unit.population)
	if unit == left_castle_wall:
		left_castle_wall = null
		left_castle_wall_restore_remaining = CASTLE_WALL_RESTORE_SECONDS
		return
	if unit == right_castle_wall:
		right_castle_wall = null
		right_castle_wall_restore_remaining = CASTLE_WALL_RESTORE_SECONDS
		return
	if unit.summoned:
		return
	if unit == left_castle:
		_finish_battle(GameLocalization.text("城堡失守，游戏结束"), 1)
		return
	if unit == right_castle:
		_finish_battle(GameLocalization.text("敌方城堡被摧毁，胜利！"), 0)
		return
	if unit == hero:
		if network_mode:
			network_team_hero_deaths[unit.team] = int(network_team_hero_deaths.get(unit.team, 0)) + 1
			network_team_current_hero_kill_streak[unit.team] = 0
		else:
			hero_deaths += 1
			current_hero_kill_streak = 0
		hero = null
		hero_move_marker_x = -1.0
		move_ripple_remaining = 0.0
		if network_mode:
			network_heroes.erase(unit.team)
			_start_network_hero_respawn(unit.team)
			_award_network_kill(unit, _killer)
			battle_message.emit(GameLocalization.text("英雄阵亡"))
			queue_redraw()
			return
		hero_respawn_remaining = hero_respawn_seconds
		battle_message.emit(GameLocalization.text("英雄阵亡，将在 %.0f 秒后复活") % hero_respawn_seconds)
		queue_redraw()
		return

	if unit == left_barracks or unit == right_barracks:
		if unit == left_barracks:
			left_barracks = null
			left_barracks_restore_remaining = BARRACKS_RESTORE_SECONDS
		else:
			right_barracks = null
			right_barracks_restore_remaining = BARRACKS_RESTORE_SECONDS
		if network_mode:
			_award_network_structure(unit, _killer, 100)
		battle_message.emit(GameLocalization.text("兵营水晶被摧毁，将在 60 秒后恢复"))
		return
	if unit in left_towers or unit in right_towers:
		left_towers.erase(unit)
		right_towers.erase(unit)
		if network_mode:
			_award_network_structure(unit, _killer, 1000)
		battle_message.emit(GameLocalization.text("防御塔已被永久摧毁"))
		return
	if network_mode:
		if unit.kind == "hero":
			network_team_hero_deaths[unit.team] = int(network_team_hero_deaths.get(unit.team, 0)) + 1
			network_team_current_hero_kill_streak[unit.team] = 0
			network_heroes.erase(unit.team)
			_start_network_hero_respawn(unit.team)
			if unit == hero:
				hero = null
		_award_network_kill(unit, _killer)
		return

	if unit.team == 1:
		kills += 1
		var hero_participated := _record_hero_kill_participation(unit, 0, _killer)
		var awarded := maxi(1, roundi(unit.score_reward * float(run_state["score_mult"])))
		score_earned.emit(awarded)
		gold_earned.emit(_calculate_kill_gold(unit))
		_roll_gem_drop(unit)
		if hero_participated:
			_check_kill_milestones(0, current_hero_kill_streak)
		var heal_every_five := float(run_state["field_supply"])
		var heal_every_five_ratio := float(run_state.get("field_supply_ratio", 0.0))
		if (heal_every_five > 0.0 or heal_every_five_ratio > 0.0) and kills % 5 == 0 and is_instance_valid(left_castle):
			left_castle.heal(heal_every_five + left_castle.max_hp * heal_every_five_ratio)
		if unit.kind == "boss":
			active_bosses_in_wave = maxi(0, active_bosses_in_wave - 1)
			if active_bosses_in_wave == 0:
				_on_boss_group_defeated()
	else:
		var echo_ratio := float(run_state["death_echo"])
		if echo_ratio > 0.0:
			for enemy in get_units_in_range(1, unit.position.x, 90.0):
				enemy.take_damage(unit.max_hp * echo_ratio, unit)
		var revive_chance := float(run_state["immortal_chance"])
		if unit.kind != "hero" and not unit.revived_once and rng.randf() < revive_chance and population_current + unit.population <= get_population_cap():
			var definition := content.get_unit(unit.content_id)
			var revived := _spawn_definition(definition, 0, unit.position)
			revived.revived_once = true
			revived.hp *= 0.5


func _award_network_kill(unit: Combatant, killer) -> void:
	if unit == null or unit.kind in ["castle", "tower", "barracks"] or unit.score_reward <= 0:
		return
	var scoring_team: int = int(killer.team) if killer is Combatant and is_instance_valid(killer) else 1 - unit.team
	if scoring_team not in [0, 1] or scoring_team == unit.team:
		return
	var team_state := get_team_run_state(scoring_team)
	var awarded_score := maxi(1, roundi(unit.score_reward * float(team_state.get("score_mult", 1.0))))
	var star_multiplier: float = float({1: 1.0, 2: 1.65, 3: 2.8}.get(unit.star_level, 1.0))
	var boss_multiplier := 2.5 if unit.kind == "boss" else 1.0
	var awarded_gold := maxi(1, roundi(maxf(1.0, float(unit.score_reward)) * 0.32 * star_multiplier * boss_multiplier * (1.0 + float(team_state.get("kill_gold_ratio", 0.0)))))
	var awarded_gems := 1 if unit.kind == "boss" else 0
	if awarded_gems == 0 and rng.randf() < float(team_state.get("gem_drop_chance", 0.0)):
		awarded_gems = 2 if rng.randf() < float(team_state.get("gem_double_chance", 0.0)) else 1
	network_team_kills[scoring_team] = int(network_team_kills.get(scoring_team, 0)) + 1
	var hero_participated := _record_hero_kill_participation(unit, scoring_team, killer)
	network_reward_earned.emit(scoring_team, awarded_score, awarded_gold, awarded_gems)
	if hero_participated:
		_check_kill_milestones(scoring_team, int(network_team_current_hero_kill_streak.get(scoring_team, 0)))


func _on_boss_group_defeated() -> void:
	boss_ended.emit()
	if boss_phase == "mid":
		boss_phase = "end"
		boss_spawn_timer = BOSS_END_WAVE_INTERVAL
		battle_message.emit(GameLocalization.text("第%d波中场 Boss 已击败，波尾 Boss 将在 %.0f 秒后抵达") % [enemy_wave, BOSS_END_WAVE_INTERVAL])
		return
	enemy_wave += 1
	_update_enemy_castle_wave_scaling()
	boss_phase = "mid"
	boss_spawn_timer = BOSS_MID_WAVE_INTERVAL


func _check_kill_milestones(team_id: int, current_kills: int) -> void:
	var claimed: Dictionary = network_team_claimed_kill_milestones.get(team_id, {}) if network_mode else claimed_kill_milestones
	var highest_reached := floori(float(current_kills) / KILL_MILESTONE_INTERVAL) * KILL_MILESTONE_INTERVAL
	for threshold in range(KILL_MILESTONE_INTERVAL, highest_reached + 1, KILL_MILESTONE_INTERVAL):
		if claimed.has(threshold):
			continue
		claimed[threshold] = true
		var reward := _get_kill_milestone_reward(threshold)
		if network_mode:
			network_team_claimed_kill_milestones[team_id] = claimed
			network_reward_earned.emit(team_id, int(reward["score"]), int(reward["gold"]), int(reward["gems"]))
		else:
			claimed_kill_milestones = claimed
			score_earned.emit(int(reward["score"]))
			gold_earned.emit(int(reward["gold"]))
			gems_earned.emit(int(reward["gems"]))
		kill_milestone_reached.emit(team_id, threshold, reward)
		play_combat_sound("kill_streak", hero.position if is_instance_valid(hero) else Vector2(VIEW_WIDTH * 0.5, 360))


func _get_kill_milestone_reward(threshold: int) -> Dictionary:
	if KILL_MILESTONE_REWARDS.has(threshold):
		return KILL_MILESTONE_REWARDS[threshold].duplicate(true)
	var extra_tiers := maxi(1, floori(float(threshold) / KILL_MILESTONE_INTERVAL) - 5)
	return {
		"score": 8000 + extra_tiers * 3000,
		"gold": 16000 + extra_tiers * 6000,
		"gems": 10 + extra_tiers * 2
	}


func _record_hero_kill_participation(unit: Combatant, scoring_team: int, killer) -> bool:
	if unit == null:
		return false
	var hero_involved := unit.hero_participation_teams.has(scoring_team)
	if killer is Combatant and is_instance_valid(killer):
		hero_involved = hero_involved or (killer.kind == "hero" and killer.team == scoring_team)
	if not hero_involved:
		return false
	if network_mode:
		var current := int(network_team_current_hero_kill_streak.get(scoring_team, 0)) + 1
		network_team_current_hero_kill_streak[scoring_team] = current
		network_team_highest_hero_kill_streak[scoring_team] = maxi(current, int(network_team_highest_hero_kill_streak.get(scoring_team, 0)))
	else:
		current_hero_kill_streak += 1
		highest_hero_kill_streak = maxi(highest_hero_kill_streak, current_hero_kill_streak)
	return true


func _start_network_hero_respawn(team_id: int) -> void:
	if team_id not in [0, 1]:
		return
	var definition := content.get_hero(get_team_hero_id(team_id))
	network_team_hero_respawn_remaining[team_id] = float(definition.get("respawn_seconds", 30.0))


func _award_network_structure(unit: Combatant, killer, gold_reward: int) -> void:
	if unit == null or gold_reward <= 0:
		return
	var scoring_team: int = int(killer.team) if killer is Combatant and is_instance_valid(killer) else 1 - unit.team
	if scoring_team in [0, 1] and scoring_team != unit.team:
		network_reward_earned.emit(scoring_team, 0, gold_reward, 0)


func _calculate_kill_gold(unit: Combatant) -> int:
	if unit == null:
		return 1
	var level_value := maxf(1.0, float(unit.score_reward))
	var star_multiplier: float = float({1: 1.0, 2: 1.65, 3: 2.8}.get(unit.star_level, 1.0))
	var boss_multiplier := 2.5 if unit.kind == "boss" else 1.0
	var bounty_multiplier := 1.0 + float(run_state.get("kill_gold_ratio", 0.0))
	return maxi(1, roundi(level_value * 0.32 * star_multiplier * boss_multiplier * bounty_multiplier))


func _roll_gem_drop(unit: Combatant) -> int:
	if gem_drop_stage <= 0 or unit == null:
		return 0
	var amount := 0
	if unit.kind == "boss":
		amount = 1
	else:
		var threat_multiplier := clampf(sqrt(maxf(1.0, float(unit.score_reward)) / 10.0), 1.0, 4.0)
		if rng.randf() < float(run_state["gem_drop_chance"]) * threat_multiplier:
			amount = 1
	if amount > 0 and rng.randf() < float(run_state["gem_double_chance"]):
		amount += 1
	if amount > 0:
		gems_earned.emit(amount)
		battle_message.emit(GameLocalization.text("获得宝石 ×%d") % amount)
	return amount


func _finish_battle(result_message: String, winning_team := -1) -> void:
	if _battle_over:
		return
	_battle_over = true
	battle_winning_team = winning_team
	for combatant in allies + enemies:
		if is_instance_valid(combatant):
			combatant.set_process(false)
	battle_message.emit(result_message)
	_apply_network_local_resources()
	battle_finished.emit({
		"winner_team": battle_winning_team,
		"local_team": network_local_team if network_mode else 0,
		"network": network_mode,
		"kills": kills,
		"hero_deaths": hero_deaths,
		"highest_kill_streak": highest_hero_kill_streak
	})


func apply_network_result(winning_team: int) -> void:
	if _battle_over:
		return
	_finish_battle(GameLocalization.text("联盟获胜") if winning_team == 0 else GameLocalization.text("亡灵获胜"), winning_team)


func _emit_stats() -> void:
	var unit_costs := {}
	for unit_id in hero_unit_roster:
		if definitions.has(unit_id):
			unit_costs[unit_id] = ceili(float(definitions[unit_id].get("supply_cost", 20)) * float(run_state["spawn_cost_mult"]))
	stats_changed.emit({
		"supply": floori(supply),
		"supply_cap": floori(supply_cap),
		"kills": kills,
		"enemy_wave": _get_enemy_castle_wave(),
		"enemy_castle_damage_reduction": _get_enemy_castle_damage_reduction(),
		"enemy_healing_per_second": _get_enemy_healing_per_second(),
		"elapsed": elapsed,
		"castle_hp": maxf(0.0, left_castle.hp) if is_instance_valid(left_castle) else 0.0,
		"castle_max_hp": left_castle.max_hp if is_instance_valid(left_castle) else 0.0,
		"population": population_current,
		"population_cap": get_population_cap(),
		"hero_alive": hero != null and is_instance_valid(hero) and not hero.dead,
		"hero_respawn": hero_respawn_remaining,
		"hero_respawn_total": hero_respawn_seconds,
		"mobilization_stage": mobilization_stage,
		"mobilization_remaining": mobilization_remaining,
		"mobilization_total": mobilization_interval,
		"skill_cooldowns": skill_cooldowns.duplicate(),
		"unlocked_skills": hero_skill_ids.duplicate(),
		"selected_hero_id": selected_hero_id,
		"unit_roster": hero_unit_roster.duplicate(),
		"unit_costs": unit_costs,
		"unholy_rage": unholy_rage_remaining,
		"soldier_cost": ceili(float(definitions["militia"].get("supply_cost", 20)) * float(run_state["spawn_cost_mult"])),
		"archer_cost": ceili(float(definitions["archer"].get("supply_cost", 30)) * float(run_state["spawn_cost_mult"]))
	})


func _setup_original_background() -> void:
	var back_path := "res://assets_local/original/assets/battle/bg00_back.png"
	var ground_path := "res://assets_local/original/assets/battle/bg00_ground.png"
	if not ResourceLoader.exists(back_path) or not ResourceLoader.exists(ground_path):
		return
	_has_original_background = true
	var sky := ColorRect.new()
	sky.color = Color("061f18")
	sky.position = Vector2.ZERO
	sky.size = Vector2(WORLD_WIDTH, 720)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky.z_index = -30
	add_child(sky)
	var back_texture: Texture2D = load(back_path)
	var ground_texture: Texture2D = load(ground_path)
	const BACK_TILE_WIDTH := 600.0
	const GROUND_TILE_WIDTH := 406.0
	for tile in ceili(WORLD_WIDTH / BACK_TILE_WIDTH) + 1:
		var back := TextureRect.new()
		back.texture = back_texture
		back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		back.stretch_mode = TextureRect.STRETCH_SCALE
		back.position = Vector2(tile * BACK_TILE_WIDTH, 40)
		back.size = Vector2(BACK_TILE_WIDTH, 340)
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back.z_index = -20
		add_child(back)
	for tile in ceili(WORLD_WIDTH / GROUND_TILE_WIDTH) + 1:
		var ground := TextureRect.new()
		ground.texture = ground_texture
		ground.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ground.stretch_mode = TextureRect.STRETCH_SCALE
		ground.position = Vector2(tile * GROUND_TILE_WIDTH, 300)
		ground.size = Vector2(GROUND_TILE_WIDTH, 300)
		ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ground.z_index = -19
		add_child(ground)


func _setup_camera() -> void:
	world_camera = Camera2D.new()
	var visible_half_width := VIEW_WIDTH / camera_zoom * 0.5
	world_camera.position = Vector2(visible_half_width, 360)
	world_camera.zoom = Vector2(camera_zoom, camera_zoom)
	world_camera.limit_left = 0
	world_camera.limit_right = roundi(WORLD_WIDTH)
	world_camera.limit_top = 0
	world_camera.limit_bottom = 720
	add_child(world_camera)
	world_camera.make_current()


func _draw() -> void:
	if not _has_original_background:
		draw_rect(Rect2(0, 0, WORLD_WIDTH, 720), Color("172238"))
		draw_rect(Rect2(0, 300, WORLD_WIDTH, 245), Color("394f42"))
		draw_rect(Rect2(0, 350, WORLD_WIDTH, 100), Color("766347"))
		for x in range(0, roundi(WORLD_WIDTH), 80):
			draw_line(Vector2(x, 450), Vector2(x + 45, 350), Color("806d50"), 2.0)
	draw_line(Vector2(0, 545), Vector2(WORLD_WIDTH, 545), Color("9c865c"), 3.0)
	if move_ripple_remaining > 0.0:
		var progress := 1.0 - move_ripple_remaining / MOVE_RIPPLE_DURATION
		var fade := 1.0 - progress
		var outer_radius := lerpf(7.0, 34.0, progress)
		var inner_progress := clampf(progress * 1.35 - 0.18, 0.0, 1.0)
		var inner_radius := lerpf(5.0, 24.0, inner_progress)
		draw_arc(move_ripple_position, outer_radius, 0.0, TAU, 40, Color(0.96, 0.82, 0.32, fade * 0.92), 2.6)
		draw_arc(move_ripple_position, inner_radius, 0.0, TAU, 32, Color(1.0, 0.94, 0.58, fade * 0.62), 1.7)
