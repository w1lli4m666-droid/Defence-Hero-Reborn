extends SceneTree

const BattleControllerScript = preload("res://scripts/combat/battle_controller.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var battle: BattleController = BattleControllerScript.new()
	root.add_child(battle)
	await process_frame
	battle.enemy_spawn_timer = 999999.0
	battle.boss_spawn_timer = 999999.0
	battle.barracks_wave_remaining = 999999.0
	battle._mobile_runtime = true

	var lightweight := {
		"id": "stress_unit", "kind": "soldier", "name": "Stress Unit",
		"hp": 100000000.0, "damage": 0.0, "range": 60.0, "interval": 1.0,
		"speed": 0.0, "score": 0, "population": 0, "can_move": false
	}
	for index in 240:
		var ally := battle._spawn_definition(lightweight, 0, Vector2(260.0 + float(index % 80) * 8.0, 390.0))
		ally.set_process(false)
		var enemy := battle._spawn_definition(lightweight, 1, Vector2(900.0 + float(index % 80) * 8.0, 390.0))
		enemy.set_process(false)
	battle._rebuild_spatial_index()

	var query_started := Time.get_ticks_usec()
	for index in 4000:
		var source: Combatant = battle.allies[index % battle.allies.size()]
		if not _assert(battle.find_target(source) != null, "spatial target lookup must find an enemy"):
			return
	var query_usec := Time.get_ticks_usec() - query_started

	var clustered := battle.get_units_in_range(1, 1160.0, 260.0)
	if not _assert(clustered.size() >= 60, "range query must return the complete clustered target set"):
		return
	var aoe_attacker: Combatant = battle.allies[0]
	aoe_attacker.traits.append("area_damage")
	aoe_attacker.trait_values["area_radius"] = 260.0
	aoe_attacker.trait_values["area_damage_ratio"] = 0.5
	var aoe_started := Time.get_ticks_usec()
	for index in 80:
		battle.on_combatant_attack(aoe_attacker, clustered[index % clustered.size()], 10.0)
	var aoe_usec := Time.get_ticks_usec() - aoe_started

	for index in 220:
		battle.spawn_projectile("arrow", Vector2(500, 360), Vector2(900, 360))
	for index in 180:
		battle.spawn_effect("hit_normal", Vector2(700 + index % 20, 360))
	if not _assert(battle._active_projectile_visuals <= battle._projectile_visual_limit(), "projectile visuals must stay inside the adaptive budget"):
		return
	if not _assert(battle._active_effect_visuals <= battle._effect_visual_limit(), "ordinary effects must stay inside the adaptive budget"):
		return

	var animator = battle.hero._art
	animator.play("attack", true, false)
	animator.play("stand", true, true)
	var sprite_count_after_warmup := animator.get_child_count()
	for index in 80:
		animator.play("attack", true, false)
		animator.play("stand", true, true)
	var sprite_count_after := animator.get_child_count()
	if not _assert(sprite_count_after == sprite_count_after_warmup, "animation switching must reuse sprite nodes instead of growing without bound"):
		return

	print("PERFORMANCE_STRESS_OK units=", battle.get_active_combatant_count(), " query_ms=", snappedf(float(query_usec) / 1000.0, 0.01), " aoe_ms=", snappedf(float(aoe_usec) / 1000.0, 0.01), " projectiles=", battle._active_projectile_visuals, " effects=", battle._active_effect_visuals)
	quit(0)


func _assert(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error("PERFORMANCE_STRESS_FAILED: " + message)
	quit(1)
	return false
