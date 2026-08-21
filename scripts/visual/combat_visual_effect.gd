class_name CombatVisualEffect
extends Node2D

const OriginalSpriteAnimatorScript = preload("res://scripts/visual/original_sprite_animator.gd")

var battle
var profile: Dictionary = {}
var follow_target: Combatant
var follow_offset := Vector2.ZERO
var start_position := Vector2.ZERO
var target_position := Vector2.ZERO
var elapsed := 0.0
var duration := 0.5
var arc_height := 0.0
var projectile_mode := false
var drop_distance := 0.0
var drop_duration := 0.0


func setup_burst(battle_ref, effect_profile: Dictionary, world_position: Vector2, target: Combatant = null) -> bool:
	battle = battle_ref
	profile = effect_profile
	duration = float(profile.get("duration", 0.45))
	target_position = world_position
	drop_distance = float(profile.get("drop_distance", 0.0))
	drop_duration = maxf(0.05, float(profile.get("drop_duration", duration)))
	position = world_position + Vector2(0.0, -drop_distance)
	follow_target = target
	if follow_target != null and is_instance_valid(follow_target):
		follow_offset = world_position - follow_target.position
	z_index = int(profile.get("z_index", 30))
	return _setup_art()


func setup_projectile(battle_ref, projectile_profile: Dictionary, from_position: Vector2, to_position: Vector2) -> bool:
	battle = battle_ref
	profile = projectile_profile
	projectile_mode = true
	start_position = from_position
	target_position = to_position
	position = start_position
	var distance := start_position.distance_to(target_position)
	duration = maxf(float(profile.get("min_duration", 0.24)), distance / maxf(80.0, float(profile.get("speed", 520.0))))
	arc_height = float(profile.get("arc_height", 0.0))
	z_index = int(profile.get("z_index", 70))
	var ready := _setup_art()
	var animator := get_child(0) as OriginalSpriteAnimator if get_child_count() > 0 else null
	if animator != null:
		var travelling_right := target_position.x >= start_position.x
		# Unit atlases generally face left, but several original projectile
		# atlases (notably the archer arrows) were authored facing right.
		animator.set_facing_right(not travelling_right if bool(profile.get("source_faces_right", false)) else travelling_right)
	return ready


func setup_ground_burst(battle_ref, ground_profile: Dictionary, from_position: Vector2, to_position: Vector2) -> bool:
	battle = battle_ref
	profile = ground_profile
	projectile_mode = false
	start_position = from_position
	target_position = to_position + Vector2(0.0, float(profile.get("ground_offset_y", 0.0)))
	position = target_position
	duration = maxf(0.1, float(profile.get("duration", 0.65)))
	z_index = int(profile.get("z_index", 78))
	var ready := _setup_art()
	var animator := get_child(0) as OriginalSpriteAnimator if get_child_count() > 0 else null
	if animator != null:
		animator.set_facing_right(target_position.x >= start_position.x)
	return ready


func _setup_art() -> bool:
	var texture_path := str(profile.get("sprite", ""))
	var metadata_path := str(profile.get("sprite_data", ""))
	if not ResourceLoader.exists(texture_path) or not FileAccess.file_exists(metadata_path):
		queue_redraw()
		return false
	var animator := OriginalSpriteAnimatorScript.new()
	if not animator.setup(
		texture_path,
		metadata_path,
		float(profile.get("visual_scale", 1.0)),
		str(profile.get("animation", "stand")),
		bool(profile.get("additive", false))
	):
		animator.queue_free()
		queue_redraw()
		return false
	add_child(animator)
	return true


func _process(delta: float) -> void:
	elapsed += delta
	if projectile_mode:
		var ratio := clampf(elapsed / duration, 0.0, 1.0)
		position = start_position.lerp(target_position, ratio)
		position.y -= sin(ratio * PI) * arc_height
		if ratio >= 1.0:
			var impact_effect := str(profile.get("impact_effect", "hit_normal"))
			if not impact_effect.is_empty():
				battle.spawn_effect(impact_effect, target_position)
			var impact_sound := str(profile.get("impact_sound", ""))
			if not impact_sound.is_empty():
				battle.play_combat_sound(impact_sound, target_position)
			queue_free()
		return
	if follow_target != null and is_instance_valid(follow_target) and not follow_target.dead:
		position = follow_target.position + follow_offset
	elif drop_distance > 0.0:
		var drop_ratio := clampf(elapsed / drop_duration, 0.0, 1.0)
		position = target_position + Vector2(0.0, -drop_distance * (1.0 - ease(drop_ratio, -1.5)))
	if elapsed >= duration:
		queue_free()


func _draw() -> void:
	if get_child_count() == 0:
		draw_circle(Vector2.ZERO, 7.0, Color("f4d35e"))
