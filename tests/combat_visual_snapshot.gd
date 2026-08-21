extends SceneTree

const BattleControllerScript = preload("res://scripts/combat/battle_controller.gd")


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	var battle: BattleController = BattleControllerScript.new()
	root.add_child(battle)
	await process_frame
	battle.enemy_spawn_timer = 9999.0
	battle.boss_spawn_timer = 9999.0
	battle.hero.process_mode = Node.PROCESS_MODE_DISABLED
	battle.left_castle.process_mode = Node.PROCESS_MODE_DISABLED
	battle.right_castle.process_mode = Node.PROCESS_MODE_DISABLED

	var militia := _freeze(battle._spawn("militia", 0, Vector2(340, 405)))
	var archer := _freeze(battle._spawn("archer", 0, Vector2(500, 405)))
	var wizard := _freeze(battle._spawn("wizard", 0, Vector2(660, 405)))
	var mortar := _freeze(battle._spawn("mortar", 0, Vector2(820, 405)))
	var enemy_a := _freeze(battle._spawn_definition(battle.definitions["enemy"], 1, Vector2(1050, 405)))
	var enemy_b := _freeze(battle._spawn_definition(battle.definitions["enemy_archer"], 1, Vector2(1160, 405)))
	for ally in [militia, archer, wizard, mortar]:
		ally._face_direction(1.0)
	for enemy in [enemy_a, enemy_b]:
		enemy._face_direction(-1.0)
	archer.projectile_id = "arrow"
	wizard.projectile_id = "fireball"
	mortar.projectile_id = "mortar_shell"
	battle.spawn_attack_feedback(archer, enemy_a)
	battle.spawn_attack_feedback(wizard, enemy_a)
	battle.spawn_attack_feedback(mortar, enemy_b)
	battle.spawn_effect("hit_normal", enemy_a.position + Vector2(0, -25))
	battle.spawn_effect("charge_hit", enemy_b.position + Vector2(0, -25))
	for child in battle.get_children():
		if child is CombatVisualEffect and child.projectile_mode:
			child._process(minf(0.18, child.duration * 0.5))
	await process_frame
	var left_image := root.get_viewport().get_texture().get_image()
	var error := left_image.save_png("res://tests/combat_visual_left.png")
	if error != OK:
		push_error("VISUAL_LEFT_FAILED error=" + str(error))
		quit(1)
		return

	var water := _freeze(battle._spawn("manaelemental", 0, Vector2(1480, 405)))
	var dragon := _freeze(battle._spawn("golddragon", 0, Vector2(1640, 395)))
	var boss := _freeze(battle._spawn_boss())
	boss.position = Vector2(1990, 395)
	water._face_direction(1.0)
	dragon._face_direction(1.0)
	boss._face_direction(-1.0)
	battle.world_camera.position.x = BattleController.WORLD_WIDTH - BattleController.VIEW_WIDTH / BattleController.CAMERA_ZOOM * 0.5
	battle.spawn_attack_feedback(water, boss)
	battle.spawn_attack_feedback(dragon, boss)
	for child in battle.get_children():
		if child is CombatVisualEffect and child.projectile_mode and child.elapsed <= 0.0:
			child._process(minf(0.16, child.duration * 0.5))
	await process_frame
	var right_image := root.get_viewport().get_texture().get_image()
	error = right_image.save_png("res://tests/combat_visual_right.png")
	if error != OK:
		push_error("VISUAL_RIGHT_FAILED error=" + str(error))
		quit(1)
		return
	print("COMBAT_VISUAL_SNAPSHOT_OK left+right")
	quit(0)


func _freeze(unit: Combatant) -> Combatant:
	unit.process_mode = Node.PROCESS_MODE_DISABLED
	return unit
