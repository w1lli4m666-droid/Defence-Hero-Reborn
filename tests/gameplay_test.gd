extends SceneTree

const BattleControllerScript = preload("res://scripts/combat/battle_controller.gd")
const MetaProgressionScript = preload("res://scripts/meta/meta_progression.gd")
const RewardManagerScript = preload("res://scripts/roguelike/reward_manager.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var battle: BattleController = BattleControllerScript.new()
	root.add_child(battle)
	await process_frame
	_assert(absf(battle.supply - 1000.0) < 0.1 and absf(battle.supply_cap - 1000.0) < 0.1, "开局补给与补给上限都应为 1000")
	_assert(absf(battle.world_camera.zoom.x - battle.CAMERA_ZOOM_DEFAULT) < 0.001 and absf(battle._screen_to_world_x(640.0) - battle.world_camera.position.x) < 0.01, "镜头应按当前原作近景倍率放大，并保持屏幕点击到世界坐标的换算准确")
	_assert(float(battle.definitions["castle_human"]["visual_scale"]) >= 0.88 and float(battle.definitions["castle_undead"]["visual_scale"]) >= 1.08, "双方城堡必须按原作贴图比例明显放大")
	_assert(float(battle.definitions["boss_quaker"]["visual_scale"]) >= 0.70 and float(battle.definitions["boss_guardian"]["visual_scale"]) >= 0.66, "Boss 视觉体积必须接近原作的大型单位比例")
	_assert(absf(float(battle.definitions["militia"]["hp"]) - 260.0) < 0.1 and absf(float(battle.definitions["militia"]["damage"]) - 36.0) < 0.1, "民兵一星生命和攻击必须来自原版 APK unitdata.dat")
	_assert(absf(float(battle.definitions["golddragon"]["hp"]) - 3500.0) < 0.1 and absf(float(battle.definitions["golddragon"]["damage"]) - 120.0) < 0.1, "黄金龙一星生命和攻击必须来自原版 APK unitdata.dat")
	var common_base: Dictionary = battle.definitions["militia"]
	var common_three_star := battle._make_starred_unit_definition(common_base, 3)
	var legendary_base: Dictionary = battle.definitions["golddragon"]
	var legendary_three_star := battle._make_starred_unit_definition(legendary_base, 3)
	for stat_id in ["hp", "damage", "armor", "magic_resistance", "spell_power"]:
		_assert(float(common_three_star.get(stat_id, 0.0)) >= float(common_base.get(stat_id, 0.0)), "三星白色兵种五项战斗属性均不得低于一星：" + stat_id)
		_assert(float(legendary_three_star.get(stat_id, 0.0)) >= float(legendary_base.get(stat_id, 0.0)), "三星橙色兵种五项战斗属性均不得低于一星：" + stat_id)
	_assert(battle.get_star_stat_multiplier("legendary", 3) > battle.get_star_stat_multiplier("epic", 3) and battle.get_star_stat_multiplier("epic", 3) > battle.get_star_stat_multiplier("rare", 3) and battle.get_star_stat_multiplier("rare", 3) > battle.get_star_stat_multiplier("common", 3), "升星属性增幅必须随白、蓝、紫、橙稀有度递增")
	_assert(absf(battle.get_enemy_wave_stat_multiplier(10) - 1.0) < 0.001 and absf(battle.get_enemy_wave_stat_multiplier(11) - 1.2) < 0.001 and absf(battle.get_enemy_wave_stat_multiplier(21) - 1.4) < 0.001, "敌军应在第 11、21 波及以后每十波叠加 20% 全属性")
	_assert(battle.get_unit_spawn_cost("zombie", 2) == battle.get_unit_spawn_cost("zombie", 1) * 2, "二星兵种补给消耗必须是一星的 2 倍")
	_assert(battle.get_unit_spawn_cost("zombie", 3) == battle.get_unit_spawn_cost("zombie", 1) * 5, "三星兵种补给消耗必须是一星的 5 倍")
	_assert(absf(battle.right_castle.max_hp - battle.ENEMY_CASTLE_MAX_HP) < 0.1, "敌方城堡应使用当前设定的一千万生命")
	_assert(absf(battle.right_castle.shield - 50000.0) < 0.1, "削弱后的敌方城堡应有 5 万防御墙护盾")
	_assert(absf(float(battle.right_castle.trait_values["damage_reduction"]) - 0.10) < 0.001, "敌方城堡第一波应有 10% 减伤")
	var enemy_castle_damaged_hp := battle.right_castle.max_hp - 20000.0
	battle.right_castle.hp = enemy_castle_damaged_hp
	battle._apply_castle_healing_domain()
	_assert(absf(battle.right_castle.hp - enemy_castle_damaged_hp - 500.0) < 0.1, "敌方城堡第一波每秒应恢复 500 生命")
	battle.enemy_wave = 1
	_assert(absf(battle.get_ranged_damage_reduction(1) - 0.50) < 0.001, "单人第一波敌军应只有一阶段举盾")
	battle.enemy_wave = 2
	_assert(absf(battle.get_ranged_damage_reduction(1) - 0.70) < 0.001, "单人第二波敌军应升级为二阶段举盾")
	battle.enemy_wave = 3
	_assert(absf(battle.get_ranged_damage_reduction(1) - 0.90) < 0.001, "单人第三波起敌军应拥有满级举盾")
	battle.enemy_wave = 8
	battle._update_enemy_castle_wave_scaling()
	_assert(absf(float(battle.right_castle.trait_values["damage_reduction"]) - 0.45) < 0.001, "敌方城堡第八波减伤应为 45%")
	_assert(absf(battle._get_enemy_healing_per_second() - 4000.0) < 0.1, "城堡和领域回血应随波数递增")
	battle.enemy_wave = 20
	battle._update_enemy_castle_wave_scaling()
	_assert(absf(float(battle.right_castle.trait_values["damage_reduction"]) - 0.60) < 0.001 and absf(battle._get_enemy_healing_per_second() - 5000.0) < 0.1, "敌方城堡减伤和回血必须分别封顶 60% 与每秒 5000")
	battle.enemy_wave = 1
	battle._update_enemy_castle_wave_scaling()
	_assert(battle.enemy_spawn_timer >= 4.9, "第一波敌军不应在开局瞬间大量出现")
	_assert(battle.boss_spawn_timer >= 34.0 and battle.boss_spawn_timer <= 35.1, "第一波 Boss 应在缩短后的约 35 秒抵达")
	var castle_spawn_count_before := battle.enemies.size()
	battle.enemy_spawn_timer = 0.01
	battle._process(0.02)
	_assert(battle.enemies.size() == castle_spawn_count_before + 2, "敌方城堡每次常规出兵必须生成两名敌军")
	var protected_castle_units: Array = battle.enemies.filter(func(unit): return unit.kind not in ["castle", "tower", "barracks"] and unit.position.x > battle.right_castle.position.x)
	_assert(protected_castle_units.size() >= 2 and protected_castle_units.all(func(unit): return unit.spawn_protection_remaining > 1.4), "敌方城堡出兵必须在城堡后方出生并获得短暂保护")
	(protected_castle_units[0] as Combatant)._process(0.1)
	_assert(protected_castle_units[0].position.x > battle.right_castle.position.x, "敌方单位从城堡后方登场后必须自然走出，不能在首帧穿过城堡")
	battle.enemy_spawn_timer = 9999.0
	_assert(is_instance_valid(battle.left_barracks) and is_instance_valid(battle.right_barracks), "双方必须各有一座兵营水晶")
	_assert(absf(battle.left_barracks.max_hp - 500.0) < 0.1 and absf(battle.right_barracks.max_hp - 500.0) < 0.1, "兵营水晶默认生命值必须为 500")
	_assert(battle.left_towers.size() == 2 and battle.right_towers.size() == 2, "双方必须各有两座防御塔")
	var test_tower: Combatant = battle.left_towers[0]
	_assert(absf(test_tower.max_hp - 3000.0) < 0.1 and absf(test_tower.base_damage - 190.0) < 0.1 and absf(test_tower.attack_interval - 2.0) < 0.01, "防御塔必须为 3000 生命、190 物理攻击且每两秒攻击一次")
	var max_reward_archer_range := float(battle.definitions["archer"]["range"]) * (1.0 + 0.12 * 4.0)
	_assert(absf(max_reward_archer_range - 259.0) < 0.1 and absf(test_tower.attack_range - 275.0) < 0.1 and test_tower.attack_range > max_reward_archer_range and absf(battle.TOWER_AURA_RADIUS - test_tower.attack_range) < 0.1, "防御塔射程必须略高于满级远程校准弓箭手，且领域范围与攻击范围相同")
	var enemy_max_tower: Combatant = battle.right_towers[0]
	_assert(absf(enemy_max_tower.max_hp - battle.right_castle.max_hp) < 0.1 and absf(enemy_max_tower.shield - battle.right_castle.shield) < 0.1 and absf(enemy_max_tower.armor - battle.right_castle.armor) < 0.1 and absf(enemy_max_tower.magic_resistance - battle.right_castle.magic_resistance) < 0.1, "敌方防御塔生命、护盾和双抗必须与敌方城堡相同")
	_assert(absf(float(enemy_max_tower.trait_values["regeneration_per_second"]) - battle._get_enemy_healing_per_second()) < 0.1 and absf(float(enemy_max_tower.trait_values["damage_reduction"]) - battle._get_enemy_castle_damage_reduction()) < 0.001, "敌方防御塔回血与减伤必须和城堡采用同一波次规则")
	_assert(enemy_max_tower.projectile_id == "mortar_shell" and enemy_max_tower.has_trait("area_damage") and absf(float(enemy_max_tower.trait_values["area_radius"]) - 110.0) < 0.1, "敌方防御塔必须使用炮弹并造成范围伤害")
	var tower_splash_primary := battle._spawn("militia", 0, enemy_max_tower.position + Vector2(-80, 0))
	var tower_splash_secondary := battle._spawn("archer", 0, tower_splash_primary.position + Vector2(-45, 0))
	var splash_secondary_hp := tower_splash_secondary.hp
	battle.on_combatant_attack(enemy_max_tower, tower_splash_primary, enemy_max_tower.base_damage)
	_assert(tower_splash_secondary.hp < splash_secondary_hp, "敌方防御塔炮击必须伤害主要目标附近的其他我方单位")
	var enemy_aura_unit := battle._spawn("skeleton", 1, enemy_max_tower.position + Vector2(-30, 0))
	_assert(absf(battle.get_tower_aura_defense_bonus(enemy_aura_unit) - 35.0) < 0.1 and absf(battle.get_tower_aura_power_bonus(enemy_aura_unit) - 70.0) < 0.1 and absf(battle.get_tower_aura_life_steal(enemy_aura_unit) - 0.35) < 0.001, "敌方塔下单位必须默认享有满级恢复、防御、攻击法强与吸血领域")
	var militia_after_tower_hit := float(battle.definitions["militia"]["hp"]) - battle.TOWER_ATTACK_DAMAGE * 100.0 / (100.0 + float(battle.definitions["militia"]["armor"]))
	var archer_after_tower_hit := float(battle.definitions["archer"]["hp"]) - battle.TOWER_ATTACK_DAMAGE * 100.0 / (100.0 + float(battle.definitions["archer"]["armor"]))
	_assert(militia_after_tower_hit > 0.0 and militia_after_tower_hit < float(battle.definitions["militia"]["hp"]) * 0.35, "190 点塔伤应让一星民兵残血")
	_assert(archer_after_tower_hit <= 0.0, "190 点塔伤应直接击败一星弓箭手")
	var ally_count_before_wave := battle.allies.size()
	var enemy_count_before_wave := battle.enemies.size()
	_assert(battle._spawn_barracks_wave(0) == 6 and battle._spawn_barracks_wave(1) == 6, "存活兵营每 15 秒必须各生成 3 近战与 3 远程兵")
	_assert(battle.allies.size() == ally_count_before_wave + 6 and battle.enemies.size() == enemy_count_before_wave + 6, "兵营波次必须真正加入双方战场")
	var enemy_barracks_units: Array = battle.enemies.filter(func(unit): return unit.kind not in ["castle", "tower", "barracks"] and absf(unit.position.x - battle.right_barracks.position.x) < 120.0 and unit.spawn_protection_remaining > 1.4)
	_assert(enemy_barracks_units.size() >= 6, "敌方兵营自动兵仍须从兵营附近出生并获得短暂保护")
	var destroyed_barracks := battle.right_barracks
	destroyed_barracks._die(null)
	await process_frame
	_assert(battle.right_barracks == null, "敌方兵营被摧毁后引用必须清空")
	_assert(battle.right_barracks_restore_remaining > 59.0, "兵营被摧毁后必须开始 60 秒恢复")
	_assert(battle._spawn_barracks_wave(1) == 0, "兵营被摧毁后必须停止自动出兵")
	battle._update_barracks(60.1)
	_assert(is_instance_valid(battle.right_barracks) and absf(battle.right_barracks.max_hp - 500.0) < 0.1, "兵营应在一分钟后满血恢复")
	_assert(battle.right_barracks.spawn_protection_remaining > 1.9, "兵营重生后必须获得两秒保护")
	var restored_barracks_hp := battle.right_barracks.hp
	battle.right_barracks.take_damage(100.0, null)
	_assert(absf(battle.right_barracks.hp - restored_barracks_hp) < 0.1, "兵营重生保护期间不得受到伤害")
	battle.right_barracks._process(2.1)
	battle.right_barracks.take_damage(100.0, null)
	_assert(battle.right_barracks.hp < restored_barracks_hp, "兵营两秒保护结束后应恢复正常受伤")
	var first_wave_enemy: Combatant = battle._spawn_enemy()
	_assert(battle.enemy_wave == 1 and not first_wave_enemy.display_name.contains("★"), "第一波生成再多普通敌军也必须保持一星，不能把单个敌人误算成一波")
	for _roll in 100:
		_assert(battle._roll_enemy_star(1) == 1, "第一波敌军绝不能随机出二星或三星")
	var first_wave_boss: Combatant = battle._spawn_boss()
	_assert(first_wave_boss.position.x > battle.right_castle.position.x and first_wave_boss.spawn_protection_remaining > 1.9, "Boss 必须从城堡后方登场并获得两秒保护")
	first_wave_boss._die(null)
	await process_frame
	_assert(battle.enemy_wave == 2, "只有击败本波 Boss 后才应进入下一波")
	_assert(battle.get_boss_count_for_wave(1, "mid") == 0 and battle.get_boss_count_for_wave(1, "end") == 1, "第一波必须只在波尾出现一只 Boss")
	_assert(battle.get_boss_count_for_wave(2, "mid") == 1 and battle.get_boss_count_for_wave(2, "end") == 1, "第二波中途与结尾必须各出现一只 Boss")
	_assert(battle.get_boss_count_for_wave(3, "mid") == 1 and battle.get_boss_count_for_wave(3, "end") == 2, "第三波必须中途一只、波尾两只 Boss")
	_assert(battle.get_boss_count_for_wave(4, "mid") == 2 and battle.get_boss_count_for_wave(4, "end") == 2, "第四波必须中途与波尾各两只 Boss")
	_assert(battle.get_boss_count_for_wave(5, "mid") == 2 and battle.get_boss_count_for_wave(5, "end") == 3, "第五波必须中途两只、波尾三只 Boss")
	battle.enemy_wave = 3
	var mid_boss := battle._spawn_boss("mid")
	_assert(battle.active_bosses_in_wave == 1, "第三波中场必须生成一只 Boss")
	mid_boss._die(null)
	await process_frame
	_assert(battle.enemy_wave == 3 and battle.boss_phase == "end" and battle.boss_spawn_timer > 0.0 and battle.boss_spawn_timer <= battle.BOSS_END_WAVE_INTERVAL, "中场 Boss 全灭后不得提前推进波数，应等待波尾 Boss")
	var end_boss_count_before := battle.enemies.filter(func(unit): return unit.kind == "boss").size()
	var first_end_boss := battle._spawn_boss("end")
	var end_bosses: Array = battle.enemies.filter(func(unit): return unit.kind == "boss").slice(end_boss_count_before)
	_assert(end_bosses.size() == 2 and battle.active_bosses_in_wave == 2, "第三波波尾必须同时生成两只 Boss")
	first_end_boss._die(null)
	_assert(battle.enemy_wave == 3 and battle.active_bosses_in_wave == 1, "同一阶段仍有 Boss 存活时不得提前推进波数")
	(end_bosses[1] as Combatant)._die(null)
	await process_frame
	_assert(battle.enemy_wave == 4 and battle.boss_phase == "mid", "波尾全部 Boss 被击败后才能进入下一波中场阶段")
	var forced_three_star_boss := battle._build_boss_definition("boss_quaker", 21, 0, 3)
	_assert(int(forced_three_star_boss.get("star", 1)) == 3 and not str(forced_three_star_boss.get("bonus_mechanic_id", "")).is_empty(), "三星 Boss 必须随机获得一个额外专属机制")
	_assert("self_destruct" not in forced_three_star_boss.get("traits", []), "Boss 随机机制不得抽到首次接敌自爆")
	battle.enemy_wave = 1
	battle._update_enemy_castle_wave_scaling()

	_assert(battle.hero != null and battle.hero.manual_control, "英雄必须启用手动道路移动")
	_assert(battle.get_hero_skill_ids().is_empty(), "每局开始英雄应默认没有主动技能")
	_assert(battle.unlock_skill("unholy_hammer"), "肉鸽卡应能解锁英雄主动技能")
	var initial_x := battle.hero.position.x
	_assert(battle.command_hero_move(500.0), "Hero movement command should be accepted")
	_assert(battle.move_ripple_remaining > 0.0, "Road click should start a short movement ripple")
	battle._process(battle.MOVE_RIPPLE_DURATION + 0.01)
	_assert(battle.move_ripple_remaining <= 0.0, "Movement ripple should disappear quickly")
	_assert(battle.command_hero_move(500.0), "道路点击应下达英雄移动命令")
	battle.hero._process(0.5)
	_assert(battle.hero.position.x > initial_x, "英雄应向右前进")
	var forward_x := battle.hero.position.x
	battle.command_hero_move(125.0)
	battle.hero._process(0.5)
	_assert(battle.hero.position.x < forward_x, "英雄应能向左后退")
	var blocker_definition: Dictionary = battle.definitions["enemy"].duplicate(true)
	blocker_definition["hp"] = 9999.0
	var blocker: Combatant = battle._spawn_definition(blocker_definition, 1, Vector2(battle.hero.position.x + 100.0, 390))
	battle.command_hero_move(blocker.position.x + 260.0)
	battle.hero._process(1.5)
	battle.hero._process(1.5)
	_assert(battle.hero.position.x <= blocker.position.x - 57.0, "英雄不能穿过敌方单位")
	_assert(not battle.hero.has_move_order, "被敌人阻挡后英雄应结束移动并恢复战斗")
	blocker._die(null)
	await process_frame
	var skill_target: Combatant = battle._spawn_definition(battle.definitions["enemy"], 1, Vector2(battle.hero.position.x + 100.0, 390))
	var unholy_hammer_definition := battle.get_skill_definition("unholy_hammer")
	_assert(ResourceLoader.exists(str(unholy_hammer_definition.get("icon", ""))), "主动技能配置必须提供可加载的原版卡图")
	var hammer_effects_before := battle.get_children().filter(func(child): return child is CombatVisualEffect and str(child.profile.get("id", "")) == "unholy_hammer").size()
	_assert(battle.request_hero_skill("unholy_hammer"), "邪恶之锤应由技能配置驱动并可施放")
	_assert(battle.hero._art._animation_name == "skill1_standard", "邪恶之锤必须播放黑暗圣骑士原版技能动作")
	_assert(battle.get_children().filter(func(child): return child is CombatVisualEffect and str(child.profile.get("id", "")) == "unholy_hammer").size() == hammer_effects_before, "邪恶之锤特效不得早于英雄释放关键帧")
	_assert(skill_target.stun_time > 0.0, "邪恶之锤应施加眩晕状态")
	_assert(float(battle.skill_cooldowns["unholy_hammer"]) > 0.0, "技能施放后应进入配置的冷却时间")
	await create_timer(battle._hero_skill_release_delay(unholy_hammer_definition) + 0.05).timeout
	_assert(battle.get_children().filter(func(child): return child is CombatVisualEffect and str(child.profile.get("id", "")) == "unholy_hammer").size() == hammer_effects_before + 1, "邪恶之锤必须在释放关键帧显示原版锤击特效")
	_assert(battle.unlock_skill("unholy_rage"), "肉鸽卡应能解锁亡灵爆发")
	_assert(battle.request_hero_skill("unholy_rage"), "亡灵狂怒应可施放")
	_assert(battle.hero._art._animation_name == "skill3_unholy rage", "亡灵爆发必须播放黑暗圣骑士原版技能动作")
	_assert(battle.unholy_rage_remaining > 0.0, "亡灵狂怒应建立限时增益状态")
	_assert(battle.get_unit_roster() == ["zombie", "bugfiend", "skeleton"], "黑暗圣骑士初始阵容应包含原作远程毒液甲虫和近战骷髅战士")
	_assert(str(battle.definitions["skeleton"].get("name", "")) == "骷髅战士" and str(battle.definitions["skeleton"].get("kind", "")) == "soldier" and str(battle.definitions["skeleton"].get("projectile", "")).is_empty(), "原作 skeleton 应为持刀近战骷髅战士而非骷髅弓手")
	_assert(str(battle.definitions["bugfiend"].get("kind", "")) == "archer" and not str(battle.definitions["bugfiend"].get("projectile", "")).is_empty(), "黑暗圣骑士初始远程单位应为毒液甲虫")

	battle.supply = 99999.0
	for _index in battle.get_population_cap():
		_assert(battle.request_spawn("militia"), "人口未满时应允许召唤")
	_assert(battle.population_current == battle.get_population_cap(), "人口计数应达到上限")
	_assert(not battle.request_spawn("archer"), "人口满时必须拒绝召唤")

	var old_hero := battle.hero
	battle.current_hero_kill_streak = 3
	battle.highest_hero_kill_streak = 3
	old_hero.take_damage(999999.0, null)
	await process_frame
	_assert(battle.hero == null, "英雄阵亡后引用应清空")
	_assert(absf(battle.hero_respawn_remaining - 30.0) < 0.2, "英雄默认复活时间应为 30 秒")
	_assert(battle.current_hero_kill_streak == 0 and battle.highest_hero_kill_streak == 3, "英雄阵亡必须清空当前连杀但保留本局最高连杀")
	battle.hero_respawn_remaining = 0.01
	battle._process(0.02)
	_assert(battle.hero != null and is_instance_valid(battle.hero), "倒计时结束后英雄应重生")

	var progression: MetaProgression = MetaProgressionScript.new()
	root.add_child(progression)
	progression.setup(battle)
	var run_rewards: RewardManager = RewardManagerScript.new()
	root.add_child(run_rewards)
	run_rewards.setup(battle)
	var tower_aegis := _find_reward_card(run_rewards, "tower_aegis")
	var tower_fortification := _find_reward_card(run_rewards, "tower_fortification")
	var tower_guard_aura := _find_reward_card(run_rewards, "tower_guard_aura")
	var tower_assault_aura := _find_reward_card(run_rewards, "tower_assault_aura")
	var tower_for_rewards: Combatant = battle.left_towers[0]
	var tower_hp_before := tower_for_rewards.max_hp
	battle.apply_card(tower_aegis)
	battle.apply_card(tower_fortification)
	_assert(absf(tower_for_rewards.shield - 1000.0) < 0.1 and absf(tower_for_rewards.max_shield - 1000.0) < 0.1 and absf(float(tower_for_rewards.trait_values["regeneration_per_second"]) - 50.0) < 0.1, "塔盾再生一级必须给予 1000 白色护盾与每秒 50 回复")
	_assert(absf(tower_for_rewards.max_hp - tower_hp_before - 1000.0) < 0.1 and absf(tower_for_rewards.armor - 20.0) < 0.1 and absf(tower_for_rewards.magic_resistance - 20.0) < 0.1, "防御塔加固一级必须给予 1000 生命上限与 20 双抗")
	battle.apply_card(tower_guard_aura)
	battle.apply_card(tower_assault_aura)
	var aura_fighter := battle._spawn("militia", 0, tower_for_rewards.position + Vector2(30, 0))
	var aura_target := battle._spawn_definition(battle.definitions["enemy"], 1, tower_for_rewards.position + Vector2(90, 0))
	_assert(absf(battle.get_tower_aura_defense_bonus(aura_fighter) - 10.0) < 0.1 and absf(battle.get_tower_aura_power_bonus(aura_fighter) - 10.0) < 0.1, "一级守塔与攻塔领域必须动态提供 10 双抗和 10 攻击/法强")
	aura_fighter.hp -= 40.0
	var aura_hp_before := aura_fighter.hp
	battle._apply_tower_guard_aura()
	_assert(absf(aura_fighter.hp - aura_hp_before - 10.0) < 0.1, "一级守塔领域必须每秒恢复 10 生命")
	aura_fighter.hp -= 40.0
	aura_hp_before = aura_fighter.hp
	battle.on_combatant_attack(aura_fighter, aura_target, 100.0)
	_assert(absf(aura_fighter.hp - aura_hp_before - 5.0) < 0.1, "领域吸血必须对物理攻击生效")
	var aura_caster := battle._spawn("wizard", 0, tower_for_rewards.position + Vector2(45, 0))
	aura_caster.hp -= 40.0
	var caster_hp_before := aura_caster.hp
	battle.on_combatant_attack(aura_caster, aura_target, 100.0)
	_assert(absf(aura_caster.hp - caster_hp_before - 5.0) < 0.1, "领域吸血必须同样对法术攻击生效")
	# Keep the older reward-isolation assertions below independent from tower auras.
	battle.tower_guard_stage = 0
	battle.tower_assault_stage = 0
	battle.tower_aura_heal_per_second = 0.0
	battle.tower_aura_defense_bonus = 0.0
	battle.tower_aura_power_bonus = 0.0
	battle.tower_aura_life_steal = 0.0
	run_rewards.owned["reinforced_armor"] = 1
	progression.set_reward_manager(run_rewards)
	var base_gold_definition: Dictionary = battle.definitions["enemy"].duplicate(true)
	base_gold_definition["score"] = 20
	base_gold_definition["star"] = 1
	var base_gold_enemy: Combatant = battle._spawn_definition(base_gold_definition, 1, Vector2(760, 390))
	var base_gold_amount := battle._calculate_kill_gold(base_gold_enemy)
	var gold_before_first_kill := progression.gold
	battle.current_hero_kill_streak = 99
	battle.highest_hero_kill_streak = 99
	battle.claimed_kill_milestones.clear()
	var milestone_events: Array = []
	battle.kill_milestone_reached.connect(func(team_id: int, threshold: int, reward: Dictionary): milestone_events.append([team_id, threshold, reward]))
	base_gold_enemy._die(battle.hero)
	await process_frame
	_assert(progression.gold > gold_before_first_kill, "游戏开局未获得金币卡时，击杀普通敌军也必须奖励金币")
	_assert(milestone_events.size() == 1 and int(milestone_events[0][1]) == 100 and int(milestone_events[0][2]["gems"]) == 1, "达到 100 英雄参与连杀里程碑必须发放额外战功、金币与宝石")
	_assert(battle.highest_hero_kill_streak == 100 and battle.current_hero_kill_streak == 100, "英雄直接击杀必须计入当前连杀并更新本局峰值")
	var uninvolved_enemy: Combatant = battle._spawn_definition(base_gold_definition, 1, Vector2(770, 390))
	var allied_finisher: Combatant = battle._spawn("militia", 0, Vector2(720, 390))
	uninvolved_enemy._die(allied_finisher)
	await process_frame
	_assert(battle.current_hero_kill_streak == 100, "英雄未参与的兵种击杀不得计入英雄连杀")
	var assisted_enemy: Combatant = battle._spawn_definition(base_gold_definition.merged({"hp": 999.0}, true), 1, Vector2(775, 390))
	assisted_enemy.take_damage(1.0, battle.hero)
	assisted_enemy._die(allied_finisher)
	await process_frame
	_assert(battle.current_hero_kill_streak == 101, "英雄造成过伤害后由兵种完成击杀，应作为英雄参与击杀计入连杀")
	for claimed_threshold in [200, 300, 400, 500]:
		battle.claimed_kill_milestones[claimed_threshold] = true
	milestone_events.clear()
	battle._check_kill_milestones(0, 700)
	_assert(milestone_events.size() == 2 and int(milestone_events[0][1]) == 600 and int(milestone_events[1][1]) == 700 and int(milestone_events[1][2]["gems"]) > int(milestone_events[0][2]["gems"]), "600、700 以及更高的每 100 英雄连杀必须继续提供递增奖励")
	var two_star_gold_unit: Combatant = battle._spawn_definition(base_gold_definition.merged({"star": 2}, true), 1, Vector2(780, 390))
	var three_star_gold_unit: Combatant = battle._spawn_definition(base_gold_definition.merged({"star": 3}, true), 1, Vector2(800, 390))
	var boss_gold_unit: Combatant = battle._spawn_definition(battle.definitions["boss_guardian"], 1, Vector2(820, 390))
	_assert(battle._calculate_kill_gold(two_star_gold_unit) > base_gold_amount and battle._calculate_kill_gold(three_star_gold_unit) > battle._calculate_kill_gold(two_star_gold_unit), "敌军星数越高，击杀金币必须越多")
	_assert(battle._calculate_kill_gold(boss_gold_unit) > battle._calculate_kill_gold(three_star_gold_unit), "Boss 必须提供显著更多金币")
	for staged_card_id in ["supply_mobilization", "castle_defense_wall", "castle_healing_domain", "kill_gold_bounty"]:
		var staged_card := _find_reward_card(run_rewards, staged_card_id)
		_assert(not staged_card.is_empty() and int(staged_card.get("max_stacks", 0)) == 5, "新增经济和城堡肉鸽卡必须为五阶段：" + staged_card_id)
		for _stage in 5:
			battle.apply_card(staged_card)
	_assert(absf(battle.supply_rate - 18.0) < 0.01, "补给动员前四阶段 +1.5、第五阶段 +4")
	_assert(battle.castle_wall_stage == 5 and is_instance_valid(battle.left_castle_wall) and absf(battle.left_castle_wall.max_hp - battle.CASTLE_WALL_BASE_HP - 1600.0) < 0.01, "城堡防御墙五阶段应累计提高 1600 耐久")
	_assert(absf(float(battle.run_state["castle_heal_max_hp_ratio"]) - 0.03) < 0.0001, "回血领域第五阶段应累计提供每秒 3% 最大生命值回复")
	_assert(absf(float(battle.run_state["kill_gold_ratio"]) - 0.73) < 0.01, "金币奖励应按敌人级别和五阶段倍率结算")
	var archer_mastery := _find_reward_card(run_rewards, "ranger_doctrine")
	var ranger_mastery := _find_reward_card(run_rewards, "ranger_mastery")
	_assert(str(archer_mastery.get("name", "")) == "弓手奥义" and str(archer_mastery.get("art", "")).ends_with("cardimg_elfarcher.png"), "弓手奥义应使用原版弓手图片")
	_assert(str(ranger_mastery.get("name", "")) == "游侠奥义" and str(ranger_mastery.get("art", "")).ends_with("cardimg_assassin.png"), "游侠奥义应作为独立近战强化并使用游侠图片")
	var mastery_archer: Combatant = battle._spawn("archer", 0, Vector2(390, 390))
	var mastery_melee: Combatant = battle._spawn("zombie", 0, Vector2(410, 390))
	battle.unholy_rage_remaining = 0.0
	var archer_damage_before := battle.get_damage(mastery_archer)
	var melee_damage_before := battle.get_damage(mastery_melee)
	battle.apply_card(archer_mastery)
	_assert(battle.get_damage(mastery_archer) > archer_damage_before * 1.24 and absf(battle.get_damage(mastery_melee) - melee_damage_before) < 0.01, "弓手奥义只能提高远程物理攻击")
	battle.apply_card(ranger_mastery)
	_assert(battle.get_damage(mastery_melee) > melee_damage_before * 1.24, "游侠奥义必须提高所有近战攻击")
	var hero_training := _find_reward_card(run_rewards, "hero_training")
	var hero_damage_start := float(battle.run_state["hero_damage_mult"])
	battle.apply_card(hero_training)
	_assert(absf(float(battle.run_state["hero_damage_mult"]) - hero_damage_start - 0.50) < 0.001, "英雄磨炼一级应提高 50% 英雄伤害")
	battle.apply_card(hero_training)
	_assert(absf(float(battle.run_state["hero_damage_mult"]) - hero_damage_start - 1.00) < 0.001, "英雄磨炼二级应再提高 50% 英雄伤害")
	battle.apply_card(hero_training)
	_assert(absf(float(battle.run_state["hero_damage_mult"]) - hero_damage_start - 2.00) < 0.001, "英雄磨炼满级应额外提高 100% 英雄伤害")
	var hero_multishot := _find_reward_card(run_rewards, "multi_arrow_card")
	_assert(str(hero_multishot.get("name", "")) == "多重射击" and str(hero_multishot.get("hero_id", "")) == "holy_archer" and str(hero_multishot.get("rarity", "")) == "common", "白色多重射击必须仅属于精灵英雄")
	battle.apply_card(hero_multishot)
	_assert(absf(float(battle.run_state["hero_multishot_chance"]) - 0.08) < 0.001, "多重射击一级触发率应为 8%")
	battle.apply_card(hero_multishot)
	_assert(absf(float(battle.run_state["hero_multishot_chance"]) - 0.14) < 0.001, "多重射击二级触发率应为 14%")
	battle.apply_card(hero_multishot)
	_assert(absf(float(battle.run_state["hero_multishot_chance"]) - 0.22) < 0.001, "多重射击满级触发率应为 22%")
	var multi_arrow := _find_reward_card(run_rewards, "split_arrow")
	_assert(str(multi_arrow.get("name", "")) == "多重箭" and str(multi_arrow.get("rarity", "")) == "legendary" and int(multi_arrow.get("max_stacks", 0)) == 3, "多重箭应为三等级橙色品质")
	battle.apply_card(multi_arrow)
	_assert(int(battle.run_state["split_shot"]) == 1, "多重箭一级应增加一个攻击目标")
	battle.apply_card(multi_arrow)
	_assert(int(battle.run_state["split_shot"]) == 2, "多重箭二级应累计增加两个攻击目标")
	battle.apply_card(multi_arrow)
	_assert(int(battle.run_state["split_shot"]) == 4, "多重箭满级应额外增加两个目标，累计四个额外目标")
	var multi_archer: Combatant = battle._spawn("archer", 0, Vector2(900, 390))
	var multi_primary: Combatant = battle._spawn_definition(base_gold_definition, 1, Vector2(1000, 390))
	var multi_secondaries: Array[Combatant] = []
	var multi_hp_before: Array[float] = []
	for offset in [30.0, 60.0, 90.0, 120.0]:
		var secondary: Combatant = battle._spawn_definition(base_gold_definition, 1, Vector2(1000.0 + offset, 390))
		multi_secondaries.append(secondary)
		multi_hp_before.append(secondary.hp)
	battle.on_friendly_attack(multi_archer, multi_primary, 10.0)
	for target_index in multi_secondaries.size():
		_assert(multi_secondaries[target_index].hp < multi_hp_before[target_index], "满级多重箭必须命中四个额外物理远程目标")
	var progression_gold_before := progression.gold
	battle.gold_earned.emit(17)
	_assert(progression.gold == progression_gold_before + 17, "击杀金币应进入本局商店货币")
	var emergency_supply := _find_reward_card(run_rewards, "emergency_supply")
	var supply_before := battle.supply
	var castle_max_before := battle.left_castle.max_hp
	var castle_hp_before := battle.left_castle.hp
	battle.apply_card(emergency_supply)
	_assert(int(emergency_supply.get("max_stacks", 0)) == 5, "紧急补给应为五阶段成长卡")
	_assert(absf(battle.supply - supply_before) < 0.1 and absf(battle.supply_cap - 1050.0) < 0.1, "紧急补给一阶不再立即补给，而是直接将补给上限提高 50")
	_assert(absf(battle.left_castle.max_hp - castle_max_before - 1000.0) < 0.1 and absf(battle.left_castle.hp - castle_hp_before - 1000.0) < 0.1, "紧急补给应同时增加 1000 城堡生命上限和当前生命")
	for _stage in 4:
		battle.apply_card(emergency_supply)
	_assert(battle.emergency_supply_stage == 5 and absf(battle.supply_cap - 1650.0) < 0.1, "补给工程满阶应从第一阶开始突破初始上限并将上限提高到 1650")
	_assert(absf(battle.left_castle.max_hp - castle_max_before - 9500.0) < 0.1, "五阶段应累计增加 9500 城堡生命上限，末阶增量最高")
	battle.supply = 1200.0
	battle._process(0.01)
	_assert(battle.supply > 999.0, "补给工程提升上限后不得再硬性截断为 999")
	var old_cap := battle.get_population_cap()
	progression.gold = 99999
	_assert(progression.get_shop_cards().size() == 8, "商店每局应随机展示 8 张卡")
	_assert(progression.get_black_market_cards().size() == 3, "黑市初始应随机提供三张卡")
	_assert(progression.content.meta_cards.has("unit_golddragon") and progression.content.meta_cards.has("unit_steamer"), "高级联盟兵种应注册为商店商品")
	_assert(str(progression.content.meta_cards["unit_daredevil"].get("art", "")).ends_with("cardimg_templeknight.png"), "联盟骑兵商品必须使用 APK 中正确的骑兵卡图")
	_assert(progression.get_shop_cards().any(func(card): return str(card.get("type", "")) == "unit" and progression._rarity_rank(str(card.get("rarity", "common"))) >= 1), "商店每次刷新至少应保底一个稀有兵种")
	_assert(progression._card_rarity(progression.content.meta_cards["unit_golddragon"]) == "legendary", "黄金龙应进入橙色兵种池")
	_assert(not progression.content.meta_cards.has("unit_manaelemental"), "水元素不应作为可购买的独立召唤栏卡牌")
	var hp_potion_card: Dictionary = progression.content.meta_cards["item_large_potion"]
	var immunity_card: Dictionary = progression.content.meta_cards["item_immunity"]
	_assert(bool(hp_potion_card.get("mergeable", false)) and bool(immunity_card.get("mergeable", false)), "回血与状态免疫药剂必须支持一至三星合成")
	var potion_test_unit: Combatant = battle._spawn("zombie", 0, Vector2(430, 390))
	var potion_test_hp := potion_test_unit.max_hp
	for _copy in 4:
		if "item_large_potion" not in progression.shop_ids:
			progression.shop_ids.append("item_large_potion")
		progression.shop_offer_stars["item_large_potion"] = 1
		_assert(progression.buy_card("item_large_potion"), "回血药剂应可重复购买并自动合星")
	_assert(int(progression.inventory["item_large_potion"]["copies"][0].get("star", 0)) == 3, "四张一星回血药剂应连锁合成为一张三星")
	_assert(absf(float(battle.run_state["unit_flat_hp_bonus"]) - 500.0) < 0.1 and absf(potion_test_unit.max_hp - potion_test_hp - 500.0) < 0.1, "三星回血药剂应永久增加现有兵种 500 生命上限")
	var new_potion_unit: Combatant = battle._spawn("zombie", 0, Vector2(450, 390))
	_assert(new_potion_unit.max_hp >= float(battle.definitions["zombie"].get("hp", 0.0)) + 499.0, "回血药剂也必须作用于之后召唤的兵种")
	for _copy in 2:
		if "item_immunity" not in progression.shop_ids:
			progression.shop_ids.append("item_immunity")
		progression.shop_offer_stars["item_immunity"] = 1
		_assert(progression.buy_card("item_immunity"), "状态免疫药剂应可重复购买并自动合星")
	_assert(int(progression.inventory["item_immunity"]["copies"][0].get("star", 0)) == 2 and absf(float(battle.run_state["status_immunity_chance"]) - 0.25) < 0.001, "二星状态免疫药剂应提供 25% 状态免疫概率")
	battle.run_state["status_immunity_chance"] = 1.0
	new_potion_unit.apply_stun(3.0)
	new_potion_unit.apply_slow(0.5, 0.5, 3.0)
	new_potion_unit.apply_bleed(20.0, 3.0)
	_assert(new_potion_unit.stun_time <= 0.0 and new_potion_unit.move_slow_time <= 0.0 and new_potion_unit.bleed_time <= 0.0, "状态免疫触发时应拦截眩晕、减速和中毒")
	battle.run_state["status_immunity_chance"] = 0.25
	var forge_chance_before := float(progression.get_run_forge_cost("reinforced_armor")["chance"])
	for _copy in 4:
		if "item_enchant_booster" not in progression.shop_ids:
			progression.shop_ids.append("item_enchant_booster")
		progression.shop_offer_stars["item_enchant_booster"] = 1
		_assert(progression.buy_card("item_enchant_booster"), "锻造增幅器应可重复购买并自动合星")
	_assert(int(progression.inventory["item_enchant_booster"]["copies"][0].get("star", 0)) == 3 and absf(float(battle.run_state["forge_success_bonus"]) - 0.12) < 0.001, "三星锻造增幅器应永久增加 12% 锻造成功率")
	_assert(float(progression.get_run_forge_cost("reinforced_armor")["chance"]) > forge_chance_before, "锻造增幅器必须实际提高肉鸽卡锻造成功率")
	var double_cast_card: Dictionary = progression.content.meta_cards["item_skill_reset"]
	_assert(str(double_cast_card.get("name", "")) == "双重施法" and bool(double_cast_card.get("mergeable", false)), "技能重置书应改为可合星的双重施法")
	for _copy in 4:
		if "item_skill_reset" not in progression.shop_ids:
			progression.shop_ids.append("item_skill_reset")
		progression.shop_offer_stars["item_skill_reset"] = 1
		_assert(progression.buy_card("item_skill_reset"), "双重施法应可重复购买并自动合星")
	_assert(int(progression.inventory["item_skill_reset"]["copies"][0].get("star", 0)) == 3 and absf(float(battle.run_state["double_cast_chance"]) - 0.30) < 0.001, "三星双重施法应提供 30% 双重施法概率")
	battle.run_state["double_cast_chance"] = 1.0
	var double_summoner: Combatant = battle._spawn("necromancer", 0, Vector2(480, 390))
	double_summoner.summon_timer = 0.0
	var ally_count_before_double_summon := battle.allies.size()
	double_summoner._process(0.01)
	_assert(battle.allies.size() == ally_count_before_double_summon + 2, "兵种召唤类特殊技能触发双重施法时应生成两个召唤物")
	battle.skill_cooldowns["unholy_hammer"] = 0.0
	var double_skill_target_definition: Dictionary = battle.definitions["enemy"].duplicate(true)
	double_skill_target_definition["hp"] = 99999.0
	var double_skill_target: Combatant = battle._spawn_definition(double_skill_target_definition, 1, Vector2(battle.hero.position.x + 90.0, 390))
	var double_skill_hp_before := double_skill_target.hp
	_assert(battle.request_hero_skill("unholy_hammer"), "英雄主动技能应支持双重施法")
	var target_physical_multiplier := 100.0 / (100.0 + double_skill_target.armor)
	_assert(double_skill_hp_before - double_skill_target.hp > battle.get_damage(battle.hero) * 3.5 * target_physical_multiplier, "英雄主动技能触发双重施法时应连续生效两次")
	battle.run_state["double_cast_chance"] = 0.30
	var shop_star_rolls: Dictionary = {}
	var black_star_rolls: Dictionary = {}
	progression.rng.seed = 20260820
	for _roll in 2000:
		shop_star_rolls[progression._roll_offer_star(false)] = true
		black_star_rolls[progression._roll_offer_star(true)] = true
	_assert(shop_star_rolls.has(2) and shop_star_rolls.has(3), "商店抽取池应有小概率出现二星和三星兵种")
	_assert(black_star_rolls.has(2) and black_star_rolls.has(3), "黑市抽取池应有较高概率出现二星和三星兵种")
	var wave15_chances := battle.get_enemy_star_chances(15)
	var wave16_chances := battle.get_enemy_star_chances(16)
	var wave21_chances := battle.get_enemy_star_chances(21)
	var wave50_chances := battle.get_enemy_star_chances(50)
	_assert(float(wave15_chances["two_star"]) == 0.0 and float(wave15_chances["three_star"]) == 0.0, "15 波及以前敌方普通兵种只能为一星")
	_assert(float(wave16_chances["two_star"]) > 0.0 and float(wave16_chances["three_star"]) == 0.0, "15 波以后应开始出现二星敌军")
	_assert(float(wave21_chances["two_star"]) > 0.0 and float(wave21_chances["three_star"]) > 0.0, "20 波以后应同时有概率出现二星和三星敌军")
	_assert(float(wave50_chances["two_star"]) > float(wave21_chances["two_star"]) and float(wave50_chances["three_star"]) > float(wave21_chances["three_star"]), "敌军高星概率必须随波数继续提高")
	var early_enemy_pool := battle._enemy_unit_pool_for_wave(1)
	var black_market_enemy_pool := battle._enemy_unit_pool_for_wave(12)
	var late_enemy_pool := battle._enemy_unit_pool_for_wave(20)
	_assert(early_enemy_pool.has("militia") and early_enemy_pool.has("zombie") and early_enemy_pool.has("bugfiend"), "敌军早期兵种池应同时包含联盟与黑暗圣骑士的基础单位")
	for black_unit_id in ["prisonknight", "meatgolem", "skeletonmage", "gargoyle"]:
		_assert(black_market_enemy_pool.has(black_unit_id), "12 波后敌军池应包含黑市兵种：" + black_unit_id)
	_assert(late_enemy_pool.has("golddragon") and late_enemy_pool.has("necromancer") and late_enemy_pool.has("mortar"), "后期敌军池应覆盖双方高级兵种")
	_assert(not late_enemy_pool.has("manaelemental") and not late_enemy_pool.has("meatbomb"), "技能专属临时召唤物不能作为普通敌军直接刷新")
	if "item_population" not in progression.shop_ids:
		progression.shop_ids.append("item_population")
	_assert(progression.buy_card("item_population"), "商店应允许购买扩编卡")
	_assert(battle.get_population_cap() == old_cap + 5, "扩编卡应使人口上限增加 5")
	_assert(progression.get_run_forge_cards().any(func(card): return str(card.get("id", "")) == "reinforced_armor"), "锻造页应读取本局肉鸽已获得卡牌")
	var forge_level_before := int(run_rewards.owned["reinforced_armor"])
	_assert(progression.forge_run_card("reinforced_armor"), "本局肉鸽卡应可执行锻造")
	_assert(int(run_rewards.owned["reinforced_armor"]) >= forge_level_before, "本局卡牌锻造失败也不得降级")
	_assert(progression.get_shop_refresh_cost() == 100, "商店首次刷新费用应为 100")
	progression.gold = 999999999
	for _refresh in 6:
		_assert(progression.refresh_shop(), "商店应支持无限付费刷新")
		_assert(progression.get_shop_cards().any(func(card): return str(card.get("type", "")) == "unit" and progression._rarity_rank(str(card.get("rarity", "common"))) >= 1), "商店每一页都必须保底稀有兵种")
	_assert(progression.shop_refreshes_used == 6 and progression.get_shop_refresh_cost() == 700, "商店无限刷新费用应持续递增")
	_assert(progression.get_black_refresh_cost() == 150, "黑市首次刷新费用应为 150")
	for _refresh in 6:
		_assert(progression.refresh_black_market(), "黑市应支持无限付费刷新")
		_assert(progression.get_black_market_cards().any(func(card): return str(card.get("type", "")) == "unit" and progression._rarity_rank(str(card.get("rarity", "common"))) >= 1), "黑市每一页都必须保底稀有兵种")
	_assert(progression.black_refreshes_used == 6 and progression.get_black_refresh_cost() == 1050, "黑市无限刷新费用应持续递增")
	_assert(progression.get_black_market_cards().size() == 3, "黑市初始应提供三件货物")
	progression.shop_ids = ["unit_golddragon", "item_small_potion"]
	progression.shop_offer_stars = {"unit_golddragon": 3, "item_small_potion": 1}
	_assert(progression.buy_card("unit_golddragon"), "商店应允许直接购买刷出的三星高级兵种")
	_assert(int(progression.inventory["unit_golddragon"]["copies"][0].get("star", 0)) == 3, "三星商品应以三星成品进入库存")
	progression._add_inventory("unit_zombie", 2, 1)
	var zombie_entry: Dictionary = progression.inventory["unit_zombie"]
	_assert(zombie_entry.get("copies", []).size() == 1 and int(zombie_entry["copies"][0].get("star", 0)) == 2, "两张一星单位牌应自动合成二星")
	zombie_entry["copies"][0]["forge"] = 2
	progression.inventory["unit_zombie"] = zombie_entry
	progression._sync_unit_forge_bonus("unit_zombie")
	_assert(int(battle.unit_forge_levels.get("zombie", 0)) == 2, "二星单位最多可以保留两次强化")
	progression._add_inventory("unit_zombie", 2, 1)
	zombie_entry = progression.inventory["unit_zombie"]
	_assert(zombie_entry.get("copies", []).size() == 1 and int(zombie_entry["copies"][0].get("star", 0)) == 3, "两张二星单位牌应自动合成三星")
	_assert(int(zombie_entry["copies"][0].get("forge", -1)) == 0, "无论素材是否强化，合星后的单位牌强化必须归零")
	_assert(int(battle.unit_forge_levels.get("zombie", -1)) == 0, "合星归零应立即同步到场上和后续召唤单位")
	progression._add_inventory("unit_bugfiend", 1, 10)
	var bug_native_traits: Array = battle.definitions["bugfiend"].get("traits", []).duplicate()
	_assert(progression._grant_random_unit_mechanic("unit_bugfiend"), "满级单位应随机获得一种额外机制")
	var bug_bonus_id := str(progression.inventory["unit_bugfiend"].get("bonus_mechanic", ""))
	var selected_mechanic: Dictionary = {}
	for mechanic_value in progression.forge_mechanics:
		if str(mechanic_value.get("id", "")) == bug_bonus_id:
			selected_mechanic = mechanic_value
			break
	_assert(not selected_mechanic.is_empty(), "满级觉醒结果必须来自可配置机制池")
	for awakened_trait in selected_mechanic.get("traits", []):
		_assert(not bug_native_traits.has(str(awakened_trait)), "额外机制不得与单位原生专属机制重复")
	_assert(not progression._grant_random_unit_mechanic("unit_bugfiend"), "每张满级单位牌只能觉醒一次")
	var bug_entry: Dictionary = progression.inventory["unit_bugfiend"]
	bug_entry["copies"] = [{"star": 3, "forge": 3}]
	progression.inventory["unit_bugfiend"] = bug_entry
	progression.gems = 20
	_assert(progression.can_reroll_unit_mechanic("unit_bugfiend") and progression.get_unit_mechanic_reroll_cost("unit_bugfiend") == 2, "满锻三星兵种第一次机制重铸应花费 2 宝石")
	var previous_mechanic := str(progression.inventory["unit_bugfiend"].get("bonus_mechanic", ""))
	_assert(progression.reroll_unit_mechanic("unit_bugfiend"), "满锻三星兵种应可重铸专属机制")
	_assert(str(progression.inventory["unit_bugfiend"].get("bonus_mechanic", "")) != previous_mechanic and progression.gems == 18, "新机制必须不同于上一个机制且正确扣除 2 宝石")
	_assert(progression.get_unit_mechanic_reroll_cost("unit_bugfiend") == 3 and progression.reroll_unit_mechanic("unit_bugfiend"), "第二次机制重铸应花费 3 宝石")
	_assert(progression.get_unit_mechanic_reroll_cost("unit_bugfiend") == 5 and progression.reroll_unit_mechanic("unit_bugfiend"), "第三次机制重铸应花费 5 宝石")
	_assert(progression.get_unit_mechanic_reroll_cost("unit_bugfiend") == 5, "第三次以后每次机制重铸都应固定花费 5 宝石")
	_assert(battle.select_hero("holy_archer"), "应能选择并生成原版精灵弓手英雄")
	_assert(battle.selected_hero_id == "holy_archer", "英雄选择状态应切换到精灵弓手")
	_assert(battle.get_unit_roster() == ["militia", "archer", "slasher"], "精灵弓手初始只应携带三个低等级兵种")
	_assert(battle.get_hero_skill_ids().is_empty(), "切换英雄后仍应以无技能状态开局")
	_assert(battle.unlock_skill("mana_arrow"), "精灵弓手应能通过肉鸽卡解锁魔力箭")
	_assert(not progression.content.meta_cards.has("skill_unholy_hammer"), "已经删除的邪恶之锤商店卡不得重新出现")
	progression.refresh_shop(true)
	progression.refresh_black_market(true)
	for offer in progression.get_shop_cards() + progression.get_black_market_cards():
		_assert(progression._card_matches_selected_hero(offer), "刷新后的商店与黑市必须过滤其他英雄技能")
	var gem_card := _find_reward_card(run_rewards, "gem_hunter")
	for _stage in 3:
		battle.apply_card(gem_card)
	_assert(battle.gem_drop_stage == 3 and float(battle.run_state["gem_double_chance"]) > 0.0, "宝石猎手满阶应开启双宝石概率")
	var gems_before := progression.gems
	var guaranteed_boss: Combatant = battle._spawn_definition(battle.definitions["boss_quaker"], 1, Vector2(2200, 390))
	battle.run_state["gem_double_chance"] = 0.0
	battle._roll_gem_drop(guaranteed_boss)
	_assert(progression.gems == gems_before + 1, "Boss 在宝石猎手生效时必须至少掉落一颗宝石")
	progression.black_refreshes_used = 0
	progression.black_market_ids = ["black_deathsoul"]
	_assert(progression.buy_card("black_deathsoul", true), "黑市特殊兵种应可购买")
	_assert(battle.get_unit_roster().has("deathsoul"), "购买黑市兵种后应立即加入底部召唤栏")
	_assert(progression.black_refreshes_used == 1 and progression.get_black_market_cards().size() == 3, "黑市售罄后应免费刷新并消耗一次刷新额度")
	_assert(str(progression.last_purchase_card.get("id", "")) == "black_deathsoul", "黑市购买后界面应保留获得卡牌的图片和名称")

	var mobilization_battle: BattleController = BattleControllerScript.new()
	root.add_child(mobilization_battle)
	await process_frame
	mobilization_battle.population_cap_base = 100
	var mobilization_rewards: RewardManager = RewardManagerScript.new()
	root.add_child(mobilization_rewards)
	mobilization_rewards.setup(mobilization_battle)
	var mobilization_card := _find_reward_card(mobilization_rewards, "grand_mobilization")
	_assert(str(mobilization_card.get("name", "")) == "全员动员" and str(mobilization_card.get("rarity", "")) == "legendary" and int(mobilization_card.get("max_stacks", 0)) == 3, "全员动员应为三阶段橙色品质")
	mobilization_battle.apply_card(mobilization_card)
	_assert(mobilization_battle.mobilization_stage == 1 and absf(float(mobilization_battle.run_state["attack_speed_mult"]) - 1.18) < 0.001, "全员动员一阶应使全军攻速提高 18%")
	var population_before_mobilization := mobilization_battle.population_current
	mobilization_battle.mobilization_remaining = 0.01
	mobilization_battle._process(0.02)
	_assert(mobilization_battle.population_current == population_before_mobilization + 2, "全员动员一阶每 30 秒应免费召唤一个近战和一个物理远程单位")
	mobilization_battle.apply_card(mobilization_card)
	_assert(mobilization_battle.mobilization_stage == 2 and absf(float(mobilization_battle.run_state["attack_speed_mult"]) - 1.20) < 0.001, "全员动员二阶应将总攻速增益提高至 20%")
	population_before_mobilization = mobilization_battle.population_current
	mobilization_battle._trigger_mobilization()
	_assert(mobilization_battle.population_current == population_before_mobilization + 6, "全员动员二阶应分别召唤三个近战和三个物理远程单位")
	mobilization_battle.apply_card(mobilization_card)
	population_before_mobilization = mobilization_battle.population_current
	mobilization_battle._trigger_mobilization()
	_assert(mobilization_battle.mobilization_stage == 3 and mobilization_battle.population_current == population_before_mobilization + 10, "全员动员满阶应分别召唤五个近战和五个远程，并保留二星三星稀有抽取池")
	battle.right_castle.shield = 0.0
	battle.right_castle.hp = 1.0
	battle.right_castle.take_damage(1000.0, battle.hero)
	_assert(battle._battle_over, "敌方城堡生命归零后必须立即结束游戏并判定胜利")
	_assert(not battle.hero.is_processing(), "城堡被摧毁后所有存活单位都应停止战斗")

	print("GAMEPLAY_TEST_OK movement=forward/back camera_world=2400 hero_select=2 skill_pool=10+10 population=", battle.population_current, "/", battle.get_population_cap(), " respawn=30")
	quit(0)


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	push_error("GAMEPLAY_TEST_FAILED: " + message)
	quit(1)


func _find_reward_card(manager: RewardManager, card_id: String) -> Dictionary:
	for card_value in manager.cards:
		if str(card_value.get("id", "")) == card_id:
			return card_value
	return {}
