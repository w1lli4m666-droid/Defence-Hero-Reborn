class_name Combatant
extends Node2D

const GameLocalization = preload("res://scripts/i18n/game_localization.gd")

signal died(unit: Combatant, killer)

var battle
var network_entity_id := 0
var network_animation_serial := 0
var network_applied_animation_serial := -1
var source_definition: Dictionary = {}
var content_id := ""
var team := 0
var kind := "soldier"
var display_name := GameLocalization.text("单位")
var max_hp := 100.0
var hp := 100.0
var base_damage := 10.0
var armor := 0.0
var magic_resistance := 0.0
var spell_power := 0.0
var damage_type := "physical"
var attack_range := 55.0
var attack_interval := 1.0
var move_speed := 40.0
var score_reward := 10
var star_level := 1
var bonus_mechanic_id := ""
var bonus_mechanic_name := ""
var spawn_protection_remaining := 0.0
var can_move := true
var population := 0
var traits: Array[String] = []
var trait_values: Dictionary = {}
var animation_map: Dictionary = {}
var projectile_id := ""
var attack_sound := ""
var hit_effect := "hit_normal"
var summoned := false
var lifetime_remaining := -1.0
var manual_control := false
var move_target_x := 0.0
var has_move_order := false
var attack_cooldown := 0.0
var attack_animation_time := 0.0
var attack_release_remaining := 0.0
var shield := 0.0
var max_shield := 0.0
var bleed_dps := 0.0
var bleed_time := 0.0
var bleed_max_hp_ratio := 0.0
var bleed_tick_accumulator := 0.0
var invulnerable_remaining := 0.0
var stun_time := 0.0
var move_slow_time := 0.0
var move_slow_multiplier := 1.0
var attack_slow_time := 0.0
var attack_slow_multiplier := 1.0
var rune_marks := 0
var hero_participation_teams: Dictionary = {}
var revived_once := false
var dead := false
var travel_since_attack := 0.0
var summon_timer := 0.0
var regeneration_timer := 1.0
var stealth_active := false
var first_contact_ready := true
var grievous_wounds_remaining := 0.0
var grievous_wounds_ratio := 0.0

var _label: Label
var _art: OriginalSpriteAnimator
var _pending_attack_target: Combatant
var _cached_target: Combatant
var _target_refresh_remaining := 0.0
var _lod_check_remaining := 0.0
var _grievous_icon_texture: Texture2D


func setup(definition: Dictionary, battle_ref, team_id: int, spawn_position: Vector2) -> void:
	battle = battle_ref
	source_definition = definition.duplicate(true)
	content_id = str(definition.get("id", definition.get("kind", "unit")))
	team = team_id
	kind = str(definition.get("kind", "soldier"))
	display_name = str(definition.get("name", GameLocalization.text("单位")))
	max_hp = float(definition.get("hp", 100.0))
	base_damage = float(definition.get("damage", 10.0))
	armor = float(definition.get("armor", 0.0))
	magic_resistance = float(definition.get("magic_resistance", 0.0))
	spell_power = float(definition.get("spell_power", 0.0))
	damage_type = str(definition.get("damage_type", "physical"))
	attack_range = float(definition.get("range", 55.0))
	attack_interval = float(definition.get("interval", 1.0))
	move_speed = float(definition.get("speed", 40.0))
	score_reward = int(definition.get("score", 10))
	star_level = clampi(int(definition.get("star", 1)), 1, 3)
	bonus_mechanic_id = str(definition.get("bonus_mechanic_id", ""))
	bonus_mechanic_name = str(definition.get("bonus_mechanic_name", ""))
	spawn_protection_remaining = maxf(0.0, float(definition.get("spawn_protection", 0.0)))
	can_move = bool(definition.get("can_move", true))
	population = int(definition.get("population", 0))
	traits.clear()
	for trait_id in definition.get("traits", []):
		traits.append(str(trait_id))
	trait_values = definition.get("trait_values", {}).duplicate(true)
	animation_map = definition.get("animation_map", {}).duplicate(true)
	projectile_id = str(definition.get("projectile", ""))
	attack_sound = str(definition.get("attack_sound", ""))
	hit_effect = str(definition.get("hit_effect", "hit_normal"))
	summoned = bool(definition.get("summoned", false))
	lifetime_remaining = float(definition.get("lifetime", -1.0))
	summon_timer = float(trait_value("summon_interval", 18.0))
	stealth_active = has_trait("stealth")
	manual_control = bool(definition.get("manual_control", false))
	position = spawn_position
	_target_refresh_remaining = float(get_instance_id() % 17) * 0.006
	_lod_check_remaining = float(get_instance_id() % 11) * 0.03
	var grievous_icon_path := "res://assets_local/original/assets/eff/buff_effect.png"
	if ResourceLoader.exists(grievous_icon_path):
		_grievous_icon_texture = load(grievous_icon_path) as Texture2D

	max_shield = float(definition.get("shield", 0.0))
	shield = max_shield
	if (team == 0 or battle.network_mode) and kind not in ["castle", "tower", "barracks"]:
		var team_state: Dictionary = battle.get_team_run_state(team)
		var hp_mult: float = battle.get_hp_multiplier(self)
		if kind != "hero":
			max_hp *= hp_mult
			max_hp += float(team_state.get("unit_flat_hp_bonus", 0.0))
			armor += float(team_state.get("unit_armor_bonus", 0.0))
			magic_resistance += float(team_state.get("unit_magic_resistance_bonus", 0.0))
			add_shield(float(team_state.get("spawn_shield", 0.0)))
		else:
			max_hp = (max_hp + float(team_state.get("hero_flat_hp_bonus", 0.0))) * hp_mult
	hp = max_hp

	_label = Label.new()
	_label.text = display_name
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector2(-55, -50)
	_label.size = Vector2(110, 22)
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", Color("f5f0dc"))
	add_child(_label)

	var sprite_path := str(definition.get("sprite", ""))
	var sprite_data_path := str(definition.get("sprite_data", ""))
	if not sprite_path.is_empty() and not sprite_data_path.is_empty():
		var animator := OriginalSpriteAnimator.new()
		var visual_scale := float(definition.get("visual_scale", 1.0))
		if animator.setup(sprite_path, sprite_data_path, visual_scale, str(definition.get("idle_animation", "stand"))):
			_art = animator
			_art.set_hidden_parts(definition.get("hidden_parts", []))
			_art.set_flipped_parts_x(definition.get("flipped_parts_x", []))
			_art.set_flipped_parts_y(definition.get("flipped_parts_y", []))
			_art.set_part_offset_overrides(definition.get("part_offset_overrides", {}))
			_art.set_animation_part_offset_overrides(definition.get("animation_part_offset_overrides", {}))
			add_child(_art)
			_art.position = Vector2(float(definition.get("visual_offset_x", 0.0)), float(definition.get("visual_offset_y", 0.0)))
			_art.set_facing_right(team == 0)
			if kind == "castle":
				_label.position.y = -205
			elif kind == "tower":
				_label.position.y = -194
			elif kind == "barracks":
				_label.position.y = -116
			elif kind == "boss":
				_label.position.y = -225
			elif kind == "hero":
				_label.position.y = -125
			else:
				_label.position.y = -84
		else:
			animator.queue_free()
	if stealth_active:
		modulate.a = 0.48
	queue_redraw()


func _process(delta: float) -> void:
	if dead:
		return

	spawn_protection_remaining = maxf(0.0, spawn_protection_remaining - delta)
	invulnerable_remaining = maxf(0.0, invulnerable_remaining - delta)
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	_target_refresh_remaining -= delta
	_lod_check_remaining -= delta
	if _lod_check_remaining <= 0.0:
		_lod_check_remaining = 0.35
		if _label != null:
			_label.visible = battle.should_show_unit_label(self)
	if grievous_wounds_remaining > 0.0:
		grievous_wounds_remaining = maxf(0.0, grievous_wounds_remaining - delta)
		if grievous_wounds_remaining <= 0.0:
			grievous_wounds_ratio = 0.0
			queue_redraw()
	if lifetime_remaining > 0.0:
		lifetime_remaining -= delta
		if lifetime_remaining <= 0.0:
			_die(null)
			return
	if move_slow_time > 0.0:
		move_slow_time = maxf(0.0, move_slow_time - delta)
		if move_slow_time <= 0.0:
			move_slow_multiplier = 1.0
	if attack_slow_time > 0.0:
		attack_slow_time = maxf(0.0, attack_slow_time - delta)
		if attack_slow_time <= 0.0:
			attack_slow_multiplier = 1.0
	if has_trait("regeneration"):
		regeneration_timer -= delta
		if regeneration_timer <= 0.0:
			regeneration_timer = 1.0
			heal(float(trait_value("regeneration_per_second", max_hp * 0.025)))
	if has_trait("summon_water") or has_trait("periodic_summon"):
		summon_timer -= delta
		if summon_timer <= 0.0:
			summon_timer = float(trait_value("summon_interval", 18.0))
			_play_animation("summon", true, false)
			attack_animation_time = minf(0.8, float(trait_value("summon_animation_time", 0.55)))
			for _cast in battle.get_special_cast_count(self):
				battle.summon_from_unit(self, str(trait_value("summon_id", "manaelemental")))
	if bleed_time > 0.0:
		var active_bleed_delta := minf(delta, bleed_time)
		bleed_time = maxf(0.0, bleed_time - delta)
		bleed_tick_accumulator += active_bleed_delta
		if bleed_tick_accumulator >= 0.20 or bleed_time <= 0.0:
			take_damage((bleed_dps + max_hp * bleed_max_hp_ratio) * bleed_tick_accumulator, null)
			bleed_tick_accumulator = 0.0
			if dead:
				return
		if bleed_time <= 0.0:
			bleed_dps = 0.0
			bleed_max_hp_ratio = 0.0
	if stun_time > 0.0:
		stun_time = maxf(0.0, stun_time - delta)
		_pending_attack_target = null
		attack_release_remaining = 0.0
		_play_animation("stand")
		return
	if attack_release_remaining > 0.0:
		attack_release_remaining = maxf(0.0, attack_release_remaining - delta)
		if attack_release_remaining <= 0.0:
			_release_pending_attack()
	if attack_animation_time > 0.0:
		attack_animation_time = maxf(0.0, attack_animation_time - delta)
		return

	if manual_control and has_move_order:
		var difference := move_target_x - position.x
		if absf(difference) <= 5.0:
			position.x = move_target_x
			has_move_order = false
			_play_animation("stand")
		else:
			_face_direction(signf(difference))
			var requested_step := signf(difference) * minf(absf(difference), _effective_move_speed() * delta)
			var allowed_x: float = battle.limit_manual_move(self, position.x + requested_step)
			var allowed_step: float = allowed_x - position.x
			if absf(allowed_step) <= 0.01:
				has_move_order = false
				_play_animation("stand")
			else:
				_move_horizontal(allowed_step)
				_play_animation("walk")
		if has_move_order:
			return

	if has_trait("heal_ally") and attack_cooldown <= 0.0:
		var injured_ally: Combatant = battle.find_injured_ally(self, attack_range)
		if injured_ally != null:
			_face_direction(signf(injured_ally.position.x - position.x))
			attack_animation_time = minf(0.65, maxf(0.3, attack_interval * 0.55))
			_play_animation("attack", true, false, attack_animation_time)
			attack_cooldown = float(trait_value("heal_interval", attack_interval))
			for _cast in battle.get_special_cast_count(self):
				if not is_instance_valid(injured_ally) or injured_ally.dead:
					break
				injured_ally.heal(float(trait_value("heal_amount", 32.0)) * battle.get_unit_heal_multiplier(self))
				battle.spawn_effect("heal", injured_ally.position + Vector2(0, -32), injured_ally)
			battle.play_combat_sound("heal", injured_ally.position)
			return

	var target: Combatant = _cached_target
	if _target_refresh_remaining <= 0.0 or target == null or not is_instance_valid(target) or target.dead or not target.is_targetable_by(self):
		target = battle.find_target(self)
		_cached_target = target
		_target_refresh_remaining = battle.get_target_refresh_interval()
	if target == null:
		_play_animation("stand")
		return

	var distance: float = battle.get_combat_distance(self, target)
	if has_trait("first_contact_charge") and first_contact_ready and distance <= float(trait_value("charge_trigger_range", 175.0)) and distance > attack_range:
		var charge_direction := signf(target.position.x - position.x)
		_face_direction(charge_direction)
		var charge_step := minf(distance - attack_range, _effective_move_speed() * float(trait_value("charge_speed_multiplier", 3.2)) * delta)
		_move_horizontal(charge_direction * charge_step)
		_play_animation("dash")
		return
	if distance <= attack_range:
		if attack_cooldown <= 0.0:
			_attack(target)
		else:
			_play_animation("stand")
	elif can_move and not manual_control:
		var direction := 1.0 if team == 0 else -1.0
		_face_direction(direction)
		_move_horizontal(direction * _effective_move_speed() * delta)
		_play_animation("walk")
	else:
		_play_animation("stand")


func _attack(target: Combatant) -> void:
	_face_direction(signf(target.position.x - position.x))
	var speed_mult: float = battle.get_attack_speed_multiplier(self)
	var effective_attack_rate := maxf(0.2, speed_mult * attack_slow_multiplier)
	var base_animation_time := minf(0.65, maxf(0.28, attack_interval * 0.55))
	attack_animation_time = clampf(base_animation_time / effective_attack_rate, 0.08, 1.0)
	attack_release_remaining = clampf(attack_animation_time * 0.46, 0.03, 0.28)
	_play_animation("attack", true, false, attack_animation_time)
	_pending_attack_target = target
	if stealth_active:
		stealth_active = false
		modulate.a = 1.0
	attack_cooldown = attack_interval / effective_attack_rate


func _release_pending_attack() -> void:
	var target := _pending_attack_target
	_pending_attack_target = null
	if target == null or not is_instance_valid(target) or target.dead or dead:
		return
	var damage: float = battle.get_damage(self)
	var team_state: Dictionary = battle.get_team_run_state(team)
	var critical_chance := float(team_state.get("crit_chance", 0.0)) if team == 0 or battle.network_mode else 0.0
	critical_chance += float(trait_value("critical_chance", 0.0))
	if battle.rng.randf() < critical_chance:
		damage *= float(trait_value("critical_multiplier", 2.0))
	if has_trait("charge") and travel_since_attack >= float(trait_value("charge_distance", 100.0)):
		damage *= float(trait_value("charge_multiplier", 1.8))
		target.apply_stun(float(trait_value("charge_stun", 0.65)) * battle.get_control_duration_multiplier(self))
		if not target.has_trait("knockback_resist"):
			var knockback_direction := 1.0 if team == 0 else -1.0
			target.position.x = clampf(target.position.x + knockback_direction * float(trait_value("charge_knockback", 55.0)), 110.0, battle.WORLD_WIDTH - 110.0)
	if has_trait("first_contact_charge") and first_contact_ready:
		first_contact_ready = false
		damage *= float(trait_value("first_contact_multiplier", 1.55))
		target.apply_stun(float(trait_value("first_contact_stun", 1.0)) * battle.get_control_duration_multiplier(self))
		battle.spawn_effect("charge_hit", target.position + Vector2(0, -24))
		battle.play_combat_sound("spear", position)
	travel_since_attack = 0.0
	if has_trait("self_destruct"):
		battle.trigger_self_destruct(self, damage * float(trait_value("self_destruct_multiplier", 1.8)), float(trait_value("area_radius", 105.0)))
		return
	var target_health_before := maxf(0.0, target.hp) + target.shield
	target.take_damage(damage, self)
	var actual_damage := maxf(0.0, target_health_before - (maxf(0.0, target.hp) + target.shield))
	battle.spawn_attack_feedback(self, target)
	battle.on_combatant_attack(self, target, damage, actual_damage)
	battle.try_double_cast_special_attack(self, target, damage)
	if dead or not is_instance_valid(target) or target.dead:
		return

	if team == 0 or battle.network_mode:
		var bleed_value := float(team_state.get("bleed_dps", 0.0))
		var bleed_ratio := float(team_state.get("bleed_max_hp_ratio", 0.0))
		if bleed_value > 0.0 or bleed_ratio > 0.0:
			target.apply_bleed(bleed_value, 3.0, bleed_ratio)

		var mark_power := int(team_state.get("rune_mark", 0))
		if mark_power > 0:
			target.rune_marks += 1
			if target.rune_marks >= 3:
				target.rune_marks = 0
				battle.trigger_rune_explosion(target, damage * (0.55 + 0.15 * mark_power), self)

		battle.on_friendly_attack(self, target, damage)


func take_damage(amount: float, killer, damage_type_override: String = "") -> void:
	if dead or amount <= 0.0 or spawn_protection_remaining > 0.0 or invulnerable_remaining > 0.0:
		return
	if killer is Combatant and is_instance_valid(killer) and killer.kind == "hero" and killer.team != team:
		hero_participation_teams[killer.team] = true
	if killer is Combatant and is_instance_valid(killer) and killer.team != team:
		var wound_ratio := float(battle.get_team_run_state(killer.team).get("grievous_wounds_ratio", 0.0)) if killer.team == 0 or battle.network_mode else 0.60
		if wound_ratio > 0.0:
			apply_grievous_wounds(wound_ratio, 4.0)
	var adjusted_amount := amount * float(battle.get_damage_taken_multiplier(self))
	if killer is Combatant and is_instance_valid(killer) and battle.is_ranged_attacker(killer):
		adjusted_amount *= 1.0 - battle.get_ranged_damage_reduction(team)
	var incoming_type := damage_type_override
	if incoming_type.is_empty() and killer is Combatant and is_instance_valid(killer):
		incoming_type = killer.damage_type
	if incoming_type == "physical":
		adjusted_amount *= 100.0 / (100.0 + maxf(0.0, armor + battle.get_tower_aura_defense_bonus(self)))
	elif incoming_type == "magic":
		adjusted_amount *= 100.0 / (100.0 + maxf(0.0, magic_resistance + battle.get_tower_aura_defense_bonus(self)))
	if has_trait("armored"):
		adjusted_amount *= maxf(0.25, 1.0 - float(trait_value("damage_reduction", 0.28)))
	elif has_trait("guard"):
		adjusted_amount *= maxf(0.4, 1.0 - float(trait_value("damage_reduction", 0.12)))
	var remaining := adjusted_amount
	if shield > 0.0:
		var absorbed := minf(shield, remaining)
		shield -= absorbed
		remaining -= absorbed
	hp -= remaining
	if killer is Combatant and is_instance_valid(killer) and not killer.dead:
		var reflect_ratio := float(battle.get_melee_reflect_ratio(self))
		if reflect_ratio > 0.0 and absf(killer.position.x - position.x) <= 90.0:
			battle.spawn_effect("reflection", position + Vector2(0, -28), self)
			killer.take_damage(adjusted_amount * reflect_ratio, null)
	queue_redraw()
	if hp <= 0.0:
		_die(killer)


func heal(amount: float) -> void:
	if dead:
		return
	if grievous_wounds_remaining > 0.0:
		amount *= maxf(0.0, 1.0 - grievous_wounds_ratio)
	hp = minf(max_hp, hp + amount)
	queue_redraw()


func apply_grievous_wounds(reduction_ratio: float, duration: float) -> void:
	grievous_wounds_ratio = maxf(grievous_wounds_ratio, clampf(reduction_ratio, 0.0, 0.95))
	grievous_wounds_remaining = maxf(grievous_wounds_remaining, duration)
	queue_redraw()


func add_shield(amount: float) -> void:
	if amount <= 0.0:
		return
	shield += amount
	max_shield += amount
	queue_redraw()


func apply_bleed(dps: float, duration: float, max_hp_ratio: float = 0.0) -> void:
	if has_trait("status_immune"):
		return
	if battle.roll_status_immunity(self):
		return
	bleed_dps = maxf(bleed_dps, dps)
	bleed_max_hp_ratio = maxf(bleed_max_hp_ratio, max_hp_ratio)
	bleed_time = maxf(bleed_time, duration)


func apply_stun(duration: float) -> void:
	if has_trait("stun_immune") or has_trait("status_immune"):
		return
	if battle.roll_status_immunity(self):
		return
	stun_time = maxf(stun_time, duration)
	var effect_height := 112.0 if kind == "hero" or kind == "boss" else 70.0
	battle.spawn_effect("stun", position + Vector2(0, -effect_height), self, stun_time)
	queue_redraw()


func apply_slow(move_multiplier: float, attack_multiplier: float, duration: float) -> void:
	if has_trait("slow_immune") or has_trait("status_immune"):
		return
	if battle.roll_status_immunity(self):
		return
	move_slow_multiplier = minf(move_slow_multiplier, clampf(move_multiplier, 0.15, 1.0))
	attack_slow_multiplier = minf(attack_slow_multiplier, clampf(attack_multiplier, 0.15, 1.0))
	move_slow_time = maxf(move_slow_time, duration)
	attack_slow_time = maxf(attack_slow_time, duration)
	queue_redraw()


func has_trait(trait_id: String) -> bool:
	return trait_id in traits


func trait_value(key: String, fallback):
	return trait_values.get(key, fallback)


func is_flying() -> bool:
	return has_trait("flying")


func is_targetable_by(attacker: Combatant) -> bool:
	if stealth_active and absf(attacker.position.x - position.x) > float(trait_value("stealth_reveal_range", 65.0)):
		return false
	if is_flying() and attacker.kind != "castle" and attacker.attack_range < float(trait_value("flying_melee_threshold", 100.0)):
		return false
	return true


func issue_move_order(target_x: float) -> void:
	if dead or not manual_control:
		return
	move_target_x = target_x
	has_move_order = true


func play_skill_animation(animation_name: String, duration: float = 0.9) -> bool:
	if dead or _art == null or animation_name.is_empty():
		return false
	if not _art.play(animation_name, true, false, duration):
		return false
	network_animation_serial += 1
	_pending_attack_target = null
	attack_release_remaining = 0.0
	attack_animation_time = maxf(attack_animation_time, duration)
	return true


func _effective_move_speed() -> float:
	return move_speed * move_slow_multiplier


func _move_horizontal(amount: float) -> void:
	# Enemy castle reinforcements enter from behind the right-side castle, so
	# they need enough world-edge room to walk forward instead of snapping
	# through the castle on their first process frame.
	var right_limit: float = battle.WORLD_WIDTH - 20.0 if team == 1 else battle.WORLD_WIDTH - 105.0
	position.x = clampf(position.x + amount, 105.0, right_limit)
	travel_since_attack += absf(amount)


func _play_animation(name: String, restart := false, loop := true, target_duration: float = -1.0) -> void:
	if _art != null:
		if _art.play(str(animation_map.get(name, name)), restart, loop, target_duration) and restart:
			network_animation_serial += 1


func get_network_animation_state() -> Array:
	if _art == null:
		return ["", network_animation_serial, team == 0, true, 0.6]
	return [_art._animation_name, network_animation_serial, _art._faces_right, _art._loop, _art.get_effective_duration()]


func apply_network_animation(animation_name: String, animation_serial: int, facing_right: bool, loop: bool, target_duration: float = -1.0) -> void:
	if _art == null:
		return
	_art.set_facing_right(facing_right)
	var restart := animation_serial != network_applied_animation_serial
	var duration_changed := target_duration > 0.0 and absf(_art.get_effective_duration() - target_duration) > 0.001
	if restart or _art._animation_name != animation_name or _art._loop != loop or duration_changed:
		_art.play(animation_name, restart, loop, target_duration)
	network_applied_animation_serial = animation_serial


func _face_direction(direction: float) -> void:
	if _art != null and kind != "castle" and not is_zero_approx(direction):
		_art.set_facing_right(direction > 0.0)


func _die(killer) -> void:
	if dead:
		return
	dead = true
	died.emit(self, killer)
	queue_free()


func _draw() -> void:
	if invulnerable_remaining > 0.0:
		draw_arc(Vector2(0, -32), 46.0 if kind == "castle" else 31.0, 0.0, TAU, 48, Color(1.0, 0.86, 0.32, 0.95), 5.0)
	if grievous_wounds_remaining > 0.0:
		var wound_y := -174.0 if kind in ["castle", "tower"] else -104.0 if kind == "boss" else -70.0
		var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.009) * 0.08
		var icon_size := 25.0 * pulse
		if _grievous_icon_texture != null:
			draw_texture_rect_region(_grievous_icon_texture, Rect2(-icon_size * 0.5, wound_y - icon_size * 0.5, icon_size, icon_size), Rect2(209.0, 19.0, 40.0, 40.0))
		else:
			draw_circle(Vector2(0.0, wound_y), 8.0, Color(0.18, 0.02, 0.03, 0.9))
		draw_line(Vector2(-9.0, wound_y + 9.0), Vector2(9.0, wound_y - 9.0), Color(0.20, 0.02, 0.03, 0.96), 4.0)
		draw_line(Vector2(-8.0, wound_y + 8.0), Vector2(8.0, wound_y - 8.0), Color("f7c3c8"), 1.5)
	var body_color := _body_color()
	if kind == "castle" and _art == null:
		draw_rect(Rect2(-35, -34, 70, 68), body_color)
		draw_rect(Rect2(-28, -48, 16, 18), body_color.lightened(0.12))
		draw_rect(Rect2(12, -48, 16, 18), body_color.lightened(0.12))
	elif _art == null:
		draw_circle(Vector2.ZERO, 20.0 if kind != "hero" else 27.0, body_color)
		draw_circle(Vector2(0, -8), 7.0, body_color.lightened(0.22))
		if kind == "archer" or kind == "enemy_archer":
			draw_arc(Vector2(11, 0), 14.0, -1.4, 1.4, 16, Color("d8b36a"), 3.0)
		elif kind != "hero":
			draw_line(Vector2(9, -5), Vector2(25, -22), Color("d9d9d9"), 4.0)

	var bar_width := 58.0 if kind not in ["castle", "tower", "barracks"] else 84.0
	var bar_y := -38.0 if kind not in ["castle", "tower", "barracks"] else -62.0
	if _art != null:
		if kind == "castle":
			bar_y = -180.0
		elif kind == "tower":
			bar_y = -150.0
		elif kind == "barracks":
			bar_y = -94.0
		elif kind == "boss":
			bar_y = -200.0
		elif kind == "hero":
			bar_y = -100.0
		else:
			bar_y = -56.0
	draw_rect(Rect2(-bar_width * 0.5, bar_y, bar_width, 6), Color("2a2020"))
	var ratio := clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
	draw_rect(Rect2(-bar_width * 0.5, bar_y, bar_width * ratio, 6), Color("62d06e") if team == 0 else Color("e45d5d"))
	if max_shield > 0.0 and kind != "castle":
		var shield_ratio := clampf(shield / maxf(1.0, max_shield), 0.0, 1.0)
		draw_rect(Rect2(-bar_width * 0.5, bar_y - 8.0, bar_width, 5), Color(0.13, 0.16, 0.20, 0.92))
		draw_rect(Rect2(-bar_width * 0.5, bar_y - 8.0, bar_width * shield_ratio, 5), Color(0.96, 0.98, 1.0, 0.98))
	if rune_marks > 0:
		for index in rune_marks:
			draw_circle(Vector2(-10 + index * 10, 28), 3.0, Color("b987ff"))
	if move_slow_time > 0.0 or attack_slow_time > 0.0:
		draw_arc(Vector2.ZERO, 29.0, 0.0, TAU, 22, Color("78c9ff"), 3.0)


func _body_color() -> Color:
	if kind == "hero":
		return Color("d7a83c")
	if kind == "castle":
		return Color("54739b") if team == 0 else Color("8f4c4c")
	if kind == "tower":
		return Color("728ba8") if team == 0 else Color("925959")
	if kind == "barracks":
		return Color("4f86bd") if team == 0 else Color("b34f54")
	if kind == "archer":
		return Color("4da86f")
	if kind == "enemy_archer":
		return Color("9c4f86")
	if kind == "elite":
		return Color("bd4c35")
	return Color("4f80bd") if team == 0 else Color("a65a5a")
