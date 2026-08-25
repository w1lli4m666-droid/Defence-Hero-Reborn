extends SceneTree

const BattleControllerScript = preload("res://scripts/combat/battle_controller.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var battle: BattleController = BattleControllerScript.new()
	root.add_child(battle)
	await process_frame
	battle.enemy_spawn_timer = 9999.0

	_assert(battle.definitions["slasher"].get("traits", []).has("area_damage"), "slasher should use its original area attack role")
	_assert(battle.definitions["rifleman"].get("traits", []).has("slow_attack"), "dwarf hunter should slow enemies")
	_assert(battle.definitions["iceelemental"].get("traits", []).has("self_destruct"), "ice elemental should self destruct")
	_assert(battle.definitions["bugfiend"].get("traits", []).has("poison_attack"), "bugfiend should use sticky poison")
	_assert(battle.definitions["banshee"].get("traits", []).has("area_damage"), "banshee should use ranged area damage")
	_assert(battle.definitions["beetlemage"].get("traits", []).has("heal_ally"), "undead mage should heal allies")
	_assert(battle.definitions["necromancer"].get("traits", []).has("periodic_summon"), "necromancer should summon skeletons")

	var slasher: Combatant = battle._spawn("slasher", 0, Vector2(500, 390))
	var splash_primary := _spawn_tough_enemy(battle, Vector2(540, 390))
	var splash_secondary := _spawn_tough_enemy(battle, Vector2(570, 390))
	var secondary_hp := splash_secondary.hp
	slasher._attack(splash_primary)
	_assert(absf(splash_secondary.hp - secondary_hp) < 0.01 and slasher.attack_release_remaining > 0.0, "attack damage must wait for the visible wind-up release frame")
	_assert(slasher.attack_animation_time > 0.0 and slasher._art._animation_name == "attack", "unit attack should keep its original wind-up animation visible")
	slasher._process(0.1)
	_assert(slasher._art._animation_name == "attack", "attack animation should not be replaced by stand on the next frame")
	slasher._process(0.2)
	_assert(splash_secondary.hp < secondary_hp, "area attack should damage a nearby secondary target after the release frame")

	battle.run_state["attack_speed_mult"] = 2.0
	slasher.attack_animation_time = 0.0
	slasher.attack_cooldown = 0.0
	slasher._attack(splash_primary)
	_assert(absf(slasher.attack_cooldown - slasher.attack_interval / 2.0) < 0.001, "global attack speed must shorten the real attack cooldown")
	_assert(absf(slasher._art.get_effective_duration() - slasher.attack_animation_time) < 0.001 and slasher.attack_animation_time < 0.3, "every unit attack animation must accelerate with its effective attack speed")
	battle.run_state["attack_speed_mult"] = 1.0
	battle.run_state["hero_attack_speed_mult"] = 6.0
	battle.hero.attack_animation_time = 0.0
	battle.hero.attack_cooldown = 0.0
	battle.hero._attack(splash_primary)
	_assert(absf(battle.hero.attack_cooldown - battle.hero.attack_interval / 6.0) < 0.001, "max Quick Hammer must deliver the full 500% dark-paladin attack-speed bonus")
	_assert(battle.hero.attack_animation_time <= 0.081 and absf(battle.hero._art.get_effective_duration() - battle.hero.attack_animation_time) < 0.001, "max Quick Hammer must visibly compress the complete hammer attack animation")
	battle.run_state["hero_attack_speed_mult"] = 1.0
	battle.run_state["strong_shot_chance"] = 1.0
	var enemy_tower: Combatant = battle.right_towers[0]
	var enemy_tower_x := enemy_tower.position.x
	battle.on_friendly_attack(battle.hero, enemy_tower, battle.hero.base_damage)
	_assert(is_equal_approx(enemy_tower.position.x, enemy_tower_x) and enemy_tower.stun_time <= 0.0, "Power Shot must not knock back or stun towers and other structures")
	battle.run_state["strong_shot_chance"] = 0.0

	var priest: Combatant = battle._spawn("priest", 0, Vector2(680, 390))
	var wounded: Combatant = battle._spawn("militia", 0, Vector2(710, 390))
	wounded.take_damage(70.0, null)
	var wounded_hp := wounded.hp
	priest.attack_cooldown = 0.0
	priest._process(0.01)
	_assert(wounded.hp > wounded_hp, "priest should heal an injured ally in range")
	battle.run_state["unit_heal_mult"] = 2.0
	wounded.hp = 1.0
	wounded_hp = wounded.hp
	priest.attack_cooldown = 0.0
	priest.attack_animation_time = 0.0
	priest._process(0.01)
	var expected_heal := minf(float(priest.trait_value("heal_amount", 32.0)) * 2.0, wounded.max_hp - wounded_hp)
	_assert(wounded.hp - wounded_hp >= expected_heal - 0.1, "healing mastery should multiply unit healing")

	var rifleman: Combatant = battle._spawn("rifleman", 0, Vector2(820, 390))
	var slowed := _spawn_tough_enemy(battle, Vector2(900, 390))
	rifleman._attack(slowed)
	_release_attack(rifleman)
	_assert(slowed.move_slow_time > 0.0 and slowed.move_slow_multiplier < 1.0, "dwarf hunter hit should apply movement slow")
	_assert(slowed.attack_slow_time > 0.0 and slowed.attack_slow_multiplier < 1.0, "dwarf hunter hit should apply attack slow")
	battle.run_state["control_duration_mult"] = 1.5
	var controlled := _spawn_tough_enemy(battle, Vector2(900, 390))
	rifleman._attack(controlled)
	_release_attack(rifleman)
	_assert(controlled.move_slow_time >= float(rifleman.trait_value("slow_duration", 2.5)) * 1.49, "control card should extend allied slow duration")

	var assassin: Combatant = battle._spawn("assassin", 0, Vector2(1150, 390))
	var melee_enemy := _spawn_tough_enemy(battle, Vector2(950, 390))
	_assert(not assassin.is_targetable_by(melee_enemy), "distant assassin should be hidden while stealthed")
	melee_enemy.position.x = 1100
	_assert(assassin.is_targetable_by(melee_enemy), "stealth should reveal at close range")
	var assassin_target := _spawn_tough_enemy(battle, Vector2(1185, 390))
	assassin._attack(assassin_target)
	_release_attack(assassin)
	_assert(not assassin.stealth_active, "assassin should reveal after attacking")

	var gryphon: Combatant = battle._spawn("gryphonrider", 0, Vector2(1320, 390))
	var ground_enemy := _spawn_tough_enemy(battle, Vector2(1260, 390))
	_assert(not gryphon.is_targetable_by(ground_enemy), "melee enemies should not target flying units")
	var ranged_definition: Dictionary = battle.definitions["enemy_archer"].duplicate(true)
	var ranged_enemy: Combatant = battle._spawn_definition(ranged_definition, 1, Vector2(1260, 390))
	_assert(gryphon.is_targetable_by(ranged_enemy), "ranged enemies should target flying units")

	var cavalry: Combatant = battle._spawn("daredevil", 0, Vector2(1450, 390))
	var charge_target := _spawn_tough_enemy(battle, Vector2(1500, 390))
	cavalry.travel_since_attack = 100.0
	var charge_hp := charge_target.hp
	cavalry._attack(charge_target)
	_release_attack(cavalry)
	_assert(charge_hp - charge_target.hp > cavalry.base_damage, "charged first hit should deal bonus damage")
	_assert(charge_target.stun_time > 0.0, "charge should stun its target")

	var ghoul_definition: Dictionary = battle.definitions["enemy"].duplicate(true)
	ghoul_definition["hp"] = 600.0
	var ghoul: Combatant = battle._spawn_definition(ghoul_definition, 1, Vector2(1580, 390))
	var ghoul_target: Combatant = battle._spawn("militia", 0, Vector2(1535, 390))
	var ghoul_target_hp := ghoul_target.hp
	ghoul._attack(ghoul_target)
	_release_attack(ghoul)
	_assert(ghoul_target_hp - ghoul_target.hp > ghoul.base_damage, "ghoul first contact charge should deal bonus damage")
	_assert(ghoul_target.stun_time > 0.0 and not ghoul.first_contact_ready, "ghoul first contact should stun once and consume its charge")

	var bugfiend: Combatant = battle._spawn("bugfiend", 0, Vector2(1580, 390))
	var poisoned := _spawn_tough_enemy(battle, Vector2(1640, 390))
	bugfiend._attack(poisoned)
	_release_attack(bugfiend)
	_assert(poisoned.bleed_time > 0.0 and poisoned.move_slow_multiplier < 1.0, "bugfiend poison should deal damage over time and slow")
	battle.run_state["unit_poison_mult"] = 1.5
	var stronger_poison := _spawn_tough_enemy(battle, Vector2(1640, 390))
	bugfiend._attack(stronger_poison)
	_release_attack(bugfiend)
	_assert(stronger_poison.bleed_dps >= float(bugfiend.trait_value("poison_dps", 8.0)) * 1.49, "poison card should multiply poison damage")
	bugfiend.traits.append("area_damage")
	bugfiend.trait_values["area_radius"] = 100.0
	var poison_spike_primary := _spawn_tough_enemy(battle, Vector2(1640, 390))
	var poison_spike_secondary := _spawn_tough_enemy(battle, Vector2(1690, 390))
	bugfiend._attack(poison_spike_primary)
	_release_attack(bugfiend)
	_assert(poison_spike_secondary.bleed_time > 0.0 and poison_spike_secondary.move_slow_time > 0.0, "poison plus area spike should apply poison and slow to every splash target")

	var banshee: Combatant = battle._spawn("banshee", 0, Vector2(1700, 390))
	var banshee_primary := _spawn_tough_enemy(battle, Vector2(1760, 390))
	var banshee_secondary := _spawn_tough_enemy(battle, Vector2(1790, 390))
	var banshee_secondary_hp := banshee_secondary.hp
	banshee._attack(banshee_primary)
	_release_attack(banshee)
	_assert(banshee_secondary.hp < banshee_secondary_hp, "banshee projectile should damage enemies in an area")

	var undead_mage: Combatant = battle._spawn("beetlemage", 0, Vector2(1840, 390))
	var wounded_undead: Combatant = battle._spawn("zombie", 0, Vector2(1870, 390))
	wounded_undead.take_damage(60.0, null)
	var undead_hp := wounded_undead.hp
	undead_mage._process(0.01)
	_assert(wounded_undead.hp > undead_hp, "undead mage should heal a wounded undead ally")

	var necromancer: Combatant = battle._spawn("necromancer", 0, Vector2(1940, 390))
	var before_summon := battle.allies.size()
	necromancer.summon_timer = 0.01
	necromancer.traits.append("poison_attack")
	necromancer._process(0.02)
	_assert(battle.allies.size() == before_summon + 1 and battle.allies.back().content_id == "skeleton", "necromancer should summon a temporary skeleton")
	_assert(battle.allies.back().has_trait("poison_attack"), "summoned skeleton should inherit compatible on-hit awakening traits")

	var prison_knight: Combatant = battle._spawn("prisonknight", 0, Vector2(2000, 390))
	prison_knight.apply_stun(2.0)
	_assert(prison_knight.stun_time <= 0.0 and prison_knight.has_trait("damage_reflect"), "black market prison knight should resist stun and reflect melee damage")

	var watergenie: Combatant = battle._spawn("watergenie", 0, Vector2(1650, 390))
	battle.run_state["summon_power_mult"] = 1.5
	var ally_count := battle.allies.size()
	watergenie.summon_timer = 0.01
	watergenie._process(0.02)
	_assert(battle.allies.size() == ally_count + 1, "water summoner should create a water elemental")
	var summoned: Combatant = battle.allies.back()
	_assert(summoned.summoned and summoned.population == 0 and summoned.lifetime_remaining > 0.0, "summoned elemental should be temporary and population free")
	var base_elemental_hp := float(battle.definitions["manaelemental"].get("hp", 100.0)) * float(watergenie.trait_value("summon_hp_ratio", 0.58))
	_assert(summoned.max_hp >= base_elemental_hp * 1.49, "summoning mastery should increase summoned unit health")

	var treant: Combatant = battle._spawn("treant", 0, Vector2(1800, 390))
	treant.take_damage(40.0, null)
	var treant_hp := treant.hp
	treant.regeneration_timer = 0.01
	treant._process(0.02)
	_assert(treant.hp > treant_hp, "treant should regenerate health")

	var steamer: Combatant = battle._spawn("steamer", 0, Vector2(1920, 390))
	var steamer_hp := steamer.hp
	steamer.take_damage(100.0, null)
	_assert(steamer_hp - steamer.hp < 100.0, "steamer armor should reduce incoming damage")

	var ice: Combatant = battle._spawn("iceelemental", 0, Vector2(2050, 390))
	var ice_target := _spawn_tough_enemy(battle, Vector2(2100, 390))
	var ice_splash := _spawn_tough_enemy(battle, Vector2(2160, 390))
	var ice_target_hp := ice_target.hp
	var ice_splash_hp := ice_splash.hp
	ice._attack(ice_target)
	_release_attack(ice)
	_assert(ice.dead, "ice elemental should die when it detonates")
	_assert(ice_target.hp < ice_target_hp and ice_splash.hp < ice_splash_hp, "ice detonation should damage all enemies in its radius")
	_assert(ice_target.move_slow_time > 0.0, "ice detonation should slow survivors")

	print("UNIT_TRAITS_TEST_OK undead_poison banshee_area undead_heal necro_summon black_market_specials attack_animation ghoul_first_contact")
	battle.queue_free()
	await process_frame
	quit(0)


func _spawn_tough_enemy(battle: BattleController, spawn_position: Vector2) -> Combatant:
	var definition: Dictionary = battle.definitions["enemy"].duplicate(true)
	definition["hp"] = 600.0
	definition["score"] = 0
	return battle._spawn_definition(definition, 1, spawn_position)


func _release_attack(unit: Combatant) -> void:
	unit._process(maxf(0.3, unit.attack_release_remaining + 0.01))


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	push_error("UNIT_TRAITS_TEST_FAILED: " + message)
	quit(1)
