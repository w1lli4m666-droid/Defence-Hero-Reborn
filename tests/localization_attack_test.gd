extends SceneTree

const BattleControllerScript = preload("res://scripts/combat/battle_controller.gd")
const RewardManagerScript = preload("res://scripts/roguelike/reward_manager.gd")
const MetaProgressionScript = preload("res://scripts/meta/meta_progression.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	TranslationServer.set_locale("en")
	var battle: BattleController = BattleControllerScript.new()
	root.add_child(battle)
	await process_frame

	_assert(str(battle.content.heroes["holy_archer"].get("name", "")) == "Holy Archer", "The elf hero must be named Holy Archer in English.")
	_assert(_dictionary_entries_are_english(battle.content.heroes), "Every hero name must be localized.")
	_assert(_dictionary_entries_are_english(battle.content.units), "Every unit name must be localized.")
	_assert(_dictionary_entries_are_english(battle.content.skills), "Every skill name and description must be localized.")
	_assert(_dictionary_entries_are_english(battle.content.meta_cards), "Every shop and black-market card must be localized.")

	var rewards: RewardManager = RewardManagerScript.new()
	root.add_child(rewards)
	rewards.setup(battle)
	for card in rewards.cards:
		_assert(not _contains_cjk(str(card.get("name", ""))), "Roguelike card name is not localized: " + str(card.get("id", "")))
		_assert(not _contains_cjk(str(card.get("description", ""))), "Roguelike card description is not localized: " + str(card.get("id", "")))
	var water_cards: Array = rewards.cards.filter(func(card): return str(card.get("id", "")) == "water_elemental_tower")
	_assert(water_cards.size() == 1 and str(water_cards[0].get("rarity", "")) == "epic" and int(water_cards[0].get("max_stacks", 0)) == 5, "Water Elemental must be a five-stage epic card.")
	var wound_cards: Array = rewards.cards.filter(func(card): return str(card.get("id", "")) == "grievous_wounds")
	_assert(wound_cards.size() == 1 and str(wound_cards[0].get("rarity", "")) == "rare" and int(wound_cards[0].get("max_stacks", 0)) == 3, "Grievous Wounds must be a three-stage rare card.")

	var progression: MetaProgression = MetaProgressionScript.new()
	root.add_child(progression)
	progression.setup(battle)
	for mechanic in progression.forge_mechanics:
		_assert(not _contains_cjk(str(mechanic.get("name", ""))), "Forge mechanic name is not localized: " + str(mechanic.get("id", "")))
		_assert(not _contains_cjk(str(mechanic.get("description", ""))), "Forge mechanic description is not localized: " + str(mechanic.get("id", "")))

	for id in ["arrow", "tower_bolt", "rifle_tracer", "holy_arrow", "mana_arrow", "snapshot_arrow", "fireball", "dragon_breath", "banshee_wave", "necromancer_bolt", "blue_flame", "ice_bolt"]:
		_assert(str(battle.content.get_projectile(id).get("delivery", "")) == "direct", id + " must travel directly to its target.")
	for id in ["mortar_shell", "gryphon_axe", "water_orb", "treant_seed", "acid", "corpse_bomb"]:
		_assert(str(battle.content.get_projectile(id).get("delivery", "")) == "lob", id + " must use a thrown arc.")
	_assert(str(battle.content.get_projectile("bone_spike").get("delivery", "")) == "ground_burst", "Bone spikes must erupt from the ground.")
	var spike = battle.spawn_projectile("bone_spike", Vector2(100.0, 250.0), Vector2(300.0, 360.0))
	_assert(spike != null and not spike.projectile_mode, "Bone spikes must not enter projectile motion.")
	_assert(spike != null and absf(spike.position.x - 300.0) < 0.1 and absf(spike.position.y - 387.0) < 0.1, "Bone spikes must appear at ground level beneath the target.")

	var vamp_card: Dictionary = rewards.cards.filter(func(card): return str(card.get("id", "")) == "vampiric_aura_card")[0]
	var armor_card: Dictionary = rewards.cards.filter(func(card): return str(card.get("id", "")) == "dark_armor_card")[0]
	battle.select_hero("dark_paladin")
	for stage in 3:
		battle.apply_card(vamp_card)
		var expected_ratio: float = [0.20, 0.30, 0.50][stage]
		_assert(absf(float(battle.run_state.get("hero_aura_max_hp_ratio", 0.0)) - expected_ratio) < 0.001, "Vampiric Aura stage ratio is incorrect.")
		battle.apply_card(armor_card)
		var expected_multiplier: float = [0.70, 0.40, 0.10][stage]
		_assert(absf(battle.get_damage_taken_multiplier(battle.hero) - expected_multiplier) < 0.001, "Dark Armor damage reduction is incorrect.")

	var aura_target = battle._spawn("zombie", 0, battle.hero.position + Vector2(40.0, 0.0))
	battle.hero.hp = battle.hero.max_hp * 0.25
	aura_target.hp = aura_target.max_hp * 0.25
	var hero_before: float = battle.hero.hp
	var target_before: float = aura_target.hp
	battle._apply_hero_aura()
	_assert(absf(battle.hero.hp - minf(battle.hero.max_hp, hero_before + battle.hero.max_hp * 0.50)) < 0.1, "Vampiric Aura must heal the hero from its own maximum health.")
	_assert(absf(aura_target.hp - minf(aura_target.max_hp, target_before + aura_target.max_hp * 0.50)) < 0.1, "Vampiric Aura must heal nearby units from their own maximum health.")

	var water_card: Dictionary = water_cards[0]
	var expected_tower_steal := [0.05, 0.10, 0.15, 0.20, 0.30]
	for stage in 5:
		battle.apply_card(water_card)
		_assert(absf(float(battle.run_state.get("tower_life_steal_ratio", 0.0)) - expected_tower_steal[stage]) < 0.001, "Water Elemental tower life steal stage is incorrect.")
	var player_tower = battle.left_towers[0]
	var enemy_target = battle._spawn("skeleton", 1, player_tower.position + Vector2(50.0, 0.0))
	player_tower.hp = player_tower.max_hp - 100.0
	player_tower.shield = 250.0
	var tower_hp_before: float = player_tower.hp
	var tower_shield_before: float = player_tower.shield
	battle.on_combatant_attack(player_tower, enemy_target, 100.0, 100.0)
	_assert(absf(player_tower.hp - tower_hp_before - 30.0) < 0.1, "A max-stage Water Elemental tower must heal for 30% of actual damage.")
	_assert(absf(player_tower.shield - tower_shield_before) < 0.1, "Tower life steal must never restore shields.")
	_assert(absf(battle.get_tower_attack_life_steal(battle.right_towers[0]) - 0.30) < 0.001, "The single-player enemy must start with max-stage Water Elemental tower life steal.")

	var wound_card: Dictionary = wound_cards[0]
	var expected_wound_ratios := [0.30, 0.40, 0.60]
	for stage in 3:
		battle.apply_card(wound_card)
		_assert(absf(float(battle.run_state.get("grievous_wounds_ratio", 0.0)) - expected_wound_ratios[stage]) < 0.001, "Grievous Wounds stage reduction is incorrect.")
	var wound_attacker = battle._spawn("militia", 0, Vector2(1000.0, 390.0))
	var wound_target = battle._spawn("skeleton", 1, Vector2(1040.0, 390.0))
	wound_target.take_damage(10.0, wound_attacker)
	_assert(absf(wound_target.grievous_wounds_ratio - 0.60) < 0.001 and wound_target.grievous_wounds_remaining > 3.9, "Damage from allied units must apply max-stage Grievous Wounds.")
	wound_target.hp = wound_target.max_hp - 100.0
	wound_target.shield = 40.0
	var wounded_shield_before: float = wound_target.shield
	wound_target.heal(100.0)
	_assert(absf(wound_target.hp - (wound_target.max_hp - 60.0)) < 0.1, "Grievous Wounds must reduce all health restoration by 60%.")
	_assert(absf(wound_target.shield - wounded_shield_before) < 0.1, "Grievous Wounds must not alter shields.")
	var enemy_wound_attacker = battle._spawn("skeleton", 1, Vector2(900.0, 390.0))
	var player_wound_target = battle._spawn("militia", 0, Vector2(940.0, 390.0))
	player_wound_target.take_damage(10.0, enemy_wound_attacker)
	_assert(absf(player_wound_target.grievous_wounds_ratio - 0.60) < 0.001, "Single-player enemies must start with max-stage Grievous Wounds.")

	print("LOCALIZATION_ATTACK_TEST_OK heroes=%d units=%d cards=%d" % [battle.content.heroes.size(), battle.content.units.size(), rewards.cards.size()])
	quit(0)


func _dictionary_entries_are_english(entries: Dictionary) -> bool:
	for id in entries:
		var entry: Dictionary = entries[id]
		if _contains_cjk(str(entry.get("name", ""))) or _contains_cjk(str(entry.get("description", ""))):
			return false
	return true


func _contains_cjk(value: String) -> bool:
	for index in value.length():
		var code := value.unicode_at(index)
		if code >= 0x3400 and code <= 0x9fff:
			return true
	return false


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	push_error(message)
	quit(1)
