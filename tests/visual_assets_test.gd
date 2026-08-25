extends SceneTree

const BattleControllerScript = preload("res://scripts/combat/battle_controller.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var battle: BattleController = BattleControllerScript.new()
	root.add_child(battle)
	await process_frame
	battle.enemy_spawn_timer = 9999.0

	_assert(battle.left_castle.content_id == "castle_undead", "dark paladin should start with the original undead castle")
	_assert(battle.right_castle.content_id == "castle_human", "dark paladin opponent should use the original human castle")
	_assert(battle.left_castle._art != null and battle.right_castle._art != null, "both castles should have parsed original sprite art")
	_assert(battle.left_barracks._art != null and battle.right_barracks._art != null, "both barracks crystals should use the original capture-object art")
	_assert(battle.left_towers.size() == 2 and battle.right_towers.size() == 2, "both factions should render two original-APK defense towers")
	_assert(battle.left_towers.all(func(tower): return tower._art != null) and battle.right_towers.all(func(tower): return tower._art != null), "every defense tower must render parsed original sprite art")
	for definition_id in battle.definitions:
		var definition: Dictionary = battle.definitions[definition_id]
		if str(definition.get("kind", "")) in ["castle", "tower", "barracks"] or float(definition.get("damage", 0.0)) <= 0.0 or str(definition.get("sprite_data", "")).is_empty():
			continue
		_assert(_definition_has_attack_animation(definition), "every damaging unit must map to an original attack animation: " + str(definition_id))
	_assert(battle.left_castle._art.position.y >= 38.0 and battle.right_castle._art.position.y >= 38.0, "castle artwork should be lowered until it visibly touches the ground")
	_assert(battle.hero._art._hidden_parts.has("parts30"), "dark paladin front orb parts should be hidden")

	var ally: Combatant = battle._spawn("militia", 0, Vector2(420, 390))
	var cavalry: Combatant = battle._spawn("daredevil", 0, Vector2(470, 390))
	var enemy: Combatant = battle._spawn_definition(battle.definitions["enemy"], 1, Vector2(680, 390))
	var elite: Combatant = battle._spawn_definition(battle.definitions["elite"], 1, Vector2(760, 390))
	var boss: Combatant = battle._spawn_definition(battle.definitions["boss_quaker"], 1, Vector2(900, 390))
	_assert(enemy._art != null and elite._art != null and boss._art != null, "enemy, elite and boss should all use original sprite art")
	_assert(ally._art.scale.x < 0.0, "right-facing allied atlas should be flipped")
	_assert(str(battle.definitions["daredevil"].get("card_art", "")) == "res://assets_local/original/assets/card/cardimg_templeknight.png", "Alliance cavalry shop card should use the original temple-knight cavalry image")
	for spear_part in ["parts04", "parts06", "parts12", "parts14"]:
		_assert(cavalry._art._flipped_parts_x.has(spear_part), "Alliance cavalry spear part should be reversed: " + spear_part)
	cavalry._art.play("attack", true, false)
	var attack_spear_index := -1
	for part_index in cavalry._art._parts.size():
		if str(cavalry._art._parts[part_index].get("name", "")) == "parts12":
			attack_spear_index = part_index
			break
	_assert(attack_spear_index >= 0 and cavalry._art._part_sprites[attack_spear_index].scale.x < 0.0, "Alliance cavalry attack spear must point toward its target")
	_assert(enemy._art.scale.x > 0.0, "left-facing enemy atlas should keep its source orientation")
	ally._face_direction(-1.0)
	_assert(ally._art.scale.x > 0.0, "a unit walking backward should turn to face left")

	_assert(battle.content.projectile_profiles.size() >= 19, "projectile profiles should load from combat_effects.json, including the tower bolt")
	_assert(battle.content.effect_profiles.size() >= 12, "impact and status effects should load from combat_effects.json")
	_assert(ResourceLoader.exists(str(battle.definitions["archer"].get("card_art", ""))), "elf archer battle card image should resolve")
	var holy_arrow_profile := battle.content.get_projectile("holy_arrow")
	_assert(not bool(holy_arrow_profile.get("source_faces_right", true)), "holy archer source arrow faces left and must flip while travelling right")
	_assert(float(holy_arrow_profile.get("visual_scale", 0.0)) >= 1.0 and float(holy_arrow_profile.get("min_duration", 0.0)) >= 0.3, "holy archer arrow should remain large and visible long enough")
	var tower_bolt_profile := battle.content.get_projectile("tower_bolt")
	_assert(str(tower_bolt_profile.get("impact_effect", "")) == "tower_attack_hit", "tower bolt must combine the original APK arrow flight with the original tower-attack impact")
	for card_file in ["res://data/cards.json", "res://data/hero_rogue_cards.json", "res://data/meta_cards.json"]:
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(card_file))
		_assert(parsed is Dictionary, "card data should parse: " + card_file)
		for card_value in parsed.get("cards", []):
			var card: Dictionary = card_value
			var art_path := str(card.get("art", ""))
			_assert(not art_path.is_empty() and ResourceLoader.exists(art_path), "shop, black market and forge cards need original APK art: " + str(card.get("id", "")))
	for projectile_id in ["arrow", "tower_bolt", "rifle_tracer", "holy_arrow", "mana_arrow", "snapshot_arrow", "fireball", "mortar_shell", "gryphon_axe", "water_orb", "dragon_breath", "treant_seed", "acid", "banshee_wave", "corpse_bomb", "necromancer_bolt", "bone_spike", "blue_flame", "ice_bolt"]:
		var profile := battle.content.get_projectile(projectile_id)
		_assert(not profile.is_empty(), "missing projectile profile: " + projectile_id)
		_assert(ResourceLoader.exists(str(profile.get("sprite", ""))), "missing projectile texture: " + projectile_id)
		_assert(FileAccess.file_exists(str(profile.get("sprite_data", ""))), "missing projectile animation metadata: " + projectile_id)

	var archer: Combatant = battle._spawn("archer", 0, Vector2(500, 390))
	battle.spawn_attack_feedback(archer, enemy)
	var projectile_found := false
	for child in battle.get_children():
		if child is CombatVisualEffect and child.projectile_mode:
			projectile_found = true
			break
	_assert(projectile_found, "ranged attack should spawn a travelling projectile node")
	var tower_bolts_before := battle.get_children().filter(func(child): return child is CombatVisualEffect and child.projectile_mode and str(child.profile.get("id", "")) == "tower_bolt").size()
	var left_tower: Combatant = battle.left_towers[0]
	var tower_target_definition: Dictionary = battle.definitions["enemy"].duplicate(true)
	tower_target_definition["hp"] = 9999.0
	var tower_target := battle._spawn_definition(tower_target_definition, 1, left_tower.position + Vector2(110, 0))
	left_tower._attack(tower_target)
	left_tower._process(0.3)
	var tower_bolts := battle.get_children().filter(func(child): return child is CombatVisualEffect and child.projectile_mode and str(child.profile.get("id", "")) == "tower_bolt")
	_assert(tower_bolts.size() == tower_bolts_before + 1, "allied defense tower must visibly fire a travelling tower bolt")
	var allied_tower_bolt: CombatVisualEffect = tower_bolts.back()
	_assert(allied_tower_bolt.start_position.y <= left_tower.position.y - 61.0, "tower projectile must launch from the tower body instead of the road surface")
	var right_tower_target := battle._spawn("militia", 0, battle.right_towers[0].position + Vector2(-110, 0))
	var right_tower: Combatant = battle.right_towers[0]
	var camera_x_before_enemy_tower := battle.world_camera.position.x
	battle.world_camera.position.x = right_tower.position.x
	var mortar_shells_before := battle.get_children().filter(func(child): return child is CombatVisualEffect and child.projectile_mode and str(child.profile.get("id", "")) == "mortar_shell").size()
	right_tower._attack(right_tower_target)
	right_tower._process(0.3)
	var mortar_shells := battle.get_children().filter(func(child): return child is CombatVisualEffect and child.projectile_mode and str(child.profile.get("id", "")) == "mortar_shell")
	_assert(mortar_shells.size() == mortar_shells_before + 1, "enemy defense tower must visibly fire a travelling mortar shell")
	battle.world_camera.position.x = camera_x_before_enemy_tower
	var enemy_tower_shell: CombatVisualEffect = mortar_shells.back()
	var ally_bolt_art := allied_tower_bolt.get_child(0) as OriginalSpriteAnimator
	_assert(ally_bolt_art.scale.x < 0.0 and enemy_tower_shell.arc_height >= 120.0, "allied bolt must face its target and the enemy mortar shell must follow a visible high arc")
	var tower_hits_before := battle.get_children().filter(func(child): return child is CombatVisualEffect and str(child.profile.get("id", "")) == "tower_attack_hit").size()
	allied_tower_bolt._process(allied_tower_bolt.duration + 0.01)
	var tower_hits_after := battle.get_children().filter(func(child): return child is CombatVisualEffect and str(child.profile.get("id", "")) == "tower_attack_hit").size()
	_assert(tower_hits_after == tower_hits_before + 1, "tower bolt impact must play the original APK towerattack effect")
	_assert(battle.spawn_effect("heal", ally.position, ally) != null, "heal effect should spawn")
	_assert(battle.spawn_effect("slow", enemy.position, enemy) != null, "slow effect should spawn")
	var stun_count_before := battle.get_children().filter(func(child): return child is CombatVisualEffect and str(child.profile.get("id", "")) == "stun").size()
	enemy.apply_stun(1.25)
	var stun_effects := battle.get_children().filter(func(child): return child is CombatVisualEffect and str(child.profile.get("id", "")) == "stun")
	_assert(stun_effects.size() == stun_count_before + 1 and float(stun_effects.back().duration) >= 1.24, "stun should display the original APK star-ring effect for the status duration")
	var melee_hit: CombatVisualEffect = battle.spawn_effect("hit_normal", enemy.position)
	var hit_animator: OriginalSpriteAnimator = melee_hit.get_child(0)
	var hit_material := hit_animator._part_sprites[0].material as CanvasItemMaterial
	_assert(hit_material != null and hit_material.blend_mode == CanvasItemMaterial.BLEND_MODE_ADD, "black-backed original hit effects must use additive blending")

	var boss_count_before := _count_bosses(battle)
	battle.boss_spawn_timer = 0.01
	battle._process(0.02)
	_assert(battle.boss_wave == 1 and _count_bosses(battle) == boss_count_before + 1, "boss timer should spawn an original boss unit")

	_assert(battle.select_hero("holy_archer"), "hero switch should succeed")
	_assert(battle.left_castle.content_id == "castle_human" and battle.right_castle.content_id == "castle_undead", "castle factions should swap with the selected hero")
	_assert(battle.hero.projectile_id == "holy_arrow", "holy archer normal attacks should use original arrows")
	for active_skill_id in ["side_step", "mana_arrow", "holy_rain", "tree_of_life", "snapshot"]:
		var active_skill := battle.get_skill_definition(active_skill_id)
		_assert(ResourceLoader.exists(str(active_skill.get("icon", ""))), "active skill must expose its original card art: " + active_skill_id)
	_assert(battle.unlock_skill("holy_rain"), "holy rain should unlock from its roguelike card")
	var holy_rain_count_before := battle.get_children().filter(func(child): return child is CombatVisualEffect and str(child.profile.get("id", "")) == "holy_rain").size()
	_assert(battle.request_hero_skill("holy_rain"), "holy rain should cast when an enemy target exists")
	_assert(battle.hero._art._animation_name == "skil3_holyrain", "holy rain must use the original APK hero casting animation")
	_assert(battle.get_children().filter(func(child): return child is CombatVisualEffect and str(child.profile.get("id", "")) == "holy_rain").size() == holy_rain_count_before, "holy rain must wait for the hero's release frame instead of appearing before the cast")
	await create_timer(battle._hero_skill_release_delay(battle.get_skill_definition("holy_rain")) + 0.05).timeout
	var holy_rain_effects: Array = battle.get_children().filter(func(child): return child is CombatVisualEffect and str(child.profile.get("id", "")) == "holy_rain")
	_assert(holy_rain_effects.size() == holy_rain_count_before + 1, "holy rain must display its original APK falling-arrow effect at the release frame")
	var holy_rain_effect: CombatVisualEffect = holy_rain_effects.back()
	_assert(float(holy_rain_effect.profile.get("drop_distance", 0.0)) >= 90.0 and holy_rain_effect.position.y < holy_rain_effect.target_position.y, "holy rain must visibly descend from above toward the target area")
	_assert(battle.hero._art._flipped_parts_y.has("parts101"), "holy archer's embedded drawn arrow should be reversed away from herself")
	var lower_bow_offset: Dictionary = battle.hero._art._part_offset_overrides.get("parts23", {})
	_assert(float(lower_bow_offset.get("y", 0.0)) <= -6.0, "holy archer lower bow limb should be rejoined to the grip with the APK-frame offset correction")
	var stand_bow_offsets: Dictionary = battle.hero._art._animation_part_offset_overrides.get("stand", {})
	var stand_upper_bow_offset: Dictionary = stand_bow_offsets.get("parts22@179,4,26,68", {})
	var stand_lower_bow_offset: Dictionary = stand_bow_offsets.get("parts23@180,75,46,52", {})
	_assert(is_equal_approx(float(stand_upper_bow_offset.get("rotation", 0.0)), -32.0) and is_equal_approx(float(stand_lower_bow_offset.get("rotation", 0.0)), -23.0), "holy archer's relaxed bow must cancel individual part rotations before the complete screenshot assembly is mirrored")
	battle.hero._art.play("stand", true, true)
	var upper_bow_index := -1
	var lower_bow_index := -1
	for bow_part_index in battle.hero._art._parts.size():
		var bow_part: Dictionary = battle.hero._art._parts[bow_part_index]
		var bow_part_name := str(bow_part.get("name", ""))
		var bow_frames: Array = bow_part.get("frames", [])
		var bow_region: Dictionary = bow_frames[0].get("region", {}) if not bow_frames.is_empty() else {}
		if bow_part_name == "parts22" and int(bow_region.get("x", 0)) == 179: upper_bow_index = bow_part_index
		if bow_part_name == "parts23" and int(bow_region.get("x", 0)) == 180: lower_bow_index = bow_part_index
	var upper_bow_sprite: Sprite2D = battle.hero._art._part_sprites[upper_bow_index]
	var lower_bow_sprite: Sprite2D = battle.hero._art._part_sprites[lower_bow_index]
	var visible_bow_center_delta := (lower_bow_sprite.position + lower_bow_sprite.offset) - (upper_bow_sprite.position + upper_bow_sprite.offset)
	_assert(upper_bow_index >= 0 and lower_bow_index >= 0 and visible_bow_center_delta.distance_to(Vector2(11.0, 63.0)) <= 0.05 and is_zero_approx(upper_bow_sprite.rotation_degrees) and is_zero_approx(lower_bow_sprite.rotation_degrees) and battle.hero._art.scale.x < 0.0, "holy archer idle bow must use the screenshot's visible two-texture layout and mirror it once as a whole at the idle-bow position")
	var holy_count_before := battle.get_children().filter(func(child): return child is CombatVisualEffect and str(child.profile.get("id", "")) == "holy_arrow").size()
	battle.hero._attack(enemy)
	_assert(battle.hero._art._animation_name == "attack" and battle.hero.attack_release_remaining > 0.0, "holy archer must visibly draw her bow before releasing")
	var holy_count_during_windup := battle.get_children().filter(func(child): return child is CombatVisualEffect and str(child.profile.get("id", "")) == "holy_arrow").size()
	_assert(holy_count_during_windup == holy_count_before, "holy arrow must not leave the bow before the attack release frame")
	battle.hero._process(0.3)
	var holy_projectile: CombatVisualEffect
	for child in battle.get_children():
		if child is CombatVisualEffect and str(child.profile.get("id", "")) == "holy_arrow":
			holy_projectile = child
	_assert(battle.get_children().filter(func(child): return child is CombatVisualEffect and str(child.profile.get("id", "")) == "holy_arrow").size() == holy_count_before + 1, "holy archer should release exactly one arrow after drawing the bow")
	_assert(holy_projectile != null and holy_projectile.duration >= 0.36, "holy arrow should be spawned and remain visible")
	var holy_arrow_art := holy_projectile.get_child(0) as OriginalSpriteAnimator
	_assert(holy_arrow_art.scale.x < 0.0 and holy_arrow_art._part_sprites.any(func(part): return part.visible and part.modulate.a > 0.0), "right-travelling holy arrow must visibly point right")
	var shadowmoon: Combatant = battle._spawn_definition(battle.definitions["boss_shadowmoon"], 1, Vector2(1040, 390))
	var additive_shadow_parts := shadowmoon._art._part_sprites.filter(func(part): return part.material is CanvasItemMaterial)
	_assert(not additive_shadow_parts.is_empty(), "Shadowmoon flame parts with black atlas backgrounds must use additive blending")
	var nergal_hidden: Array = battle.definitions["boss_nergal"].get("hidden_parts", [])
	for root_shadow_part in ["parts236", "parts237", "parts238", "parts239", "parts240", "parts241", "parts242", "parts243", "parts244"]:
		_assert(nergal_hidden.has(root_shadow_part), "Nergal black ground-strip layer must stay hidden: " + root_shadow_part)
	var nergal: Combatant = battle._spawn_definition(battle.definitions["boss_nergal"], 1, Vector2(1120, 390))
	for part_index in nergal._art._parts.size():
		var nergal_part: Dictionary = nergal._art._parts[part_index]
		var nergal_sprite: Sprite2D = nergal._art._part_sprites[part_index]
		if int(nergal_part.get("origin_y", 0)) == 1:
			var additive_material := nergal_sprite.material as CanvasItemMaterial
			_assert(additive_material != null and additive_material.blend_mode == CanvasItemMaterial.BLEND_MODE_ADD, "Nergal black-backed flame layers must use additive blending")
		if str(nergal_part.get("name", "")) in nergal_hidden:
			_assert(not nergal_sprite.visible, "Nergal's opaque black root strip must be hidden at runtime")
	_assert(ally._label.position.y <= -84.0 and ally._label.get_rect().end.y < -56.0, "unit names must sit above the green health bar without overlap")
	for bgm_name in ["Title.ogg", "Worldmap.ogg", "Battle.ogg", "Survival.ogg", "Darkpaladin.ogg", "Holyarcher.ogg", "Bonus.ogg", "boss.ogg"]:
		_assert(ResourceLoader.exists("res://assets_local/original/assets/sound/" + bgm_name), "missing original APK BGM: " + bgm_name)

	print("VISUAL_ASSETS_TEST_OK facing enemy_art boss castles projectiles effects sounds")
	battle.queue_free()
	await process_frame
	quit(0)


func _count_bosses(battle: BattleController) -> int:
	var count := 0
	for unit in battle.enemies:
		if is_instance_valid(unit) and not unit.dead and unit.kind == "boss":
			count += 1
	return count


func _definition_has_attack_animation(definition: Dictionary) -> bool:
	var sprite_data_path := str(definition.get("sprite_data", ""))
	if not FileAccess.file_exists(sprite_data_path):
		return false
	var sprite_data = JSON.parse_string(FileAccess.get_file_as_string(sprite_data_path))
	if not sprite_data is Dictionary:
		return false
	var animation_map: Dictionary = definition.get("animation_map", {})
	var mapped_attack := str(animation_map.get("attack", "attack"))
	for animation_value in sprite_data.get("animations", []):
		if str(animation_value.get("name", "")) == mapped_attack:
			return true
	return false


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	push_error("VISUAL_ASSETS_TEST_FAILED: " + message)
	quit(1)
