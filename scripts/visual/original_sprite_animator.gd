class_name OriginalSpriteAnimator
extends Node2D

static var _metadata_cache: Dictionary = {}

var _texture: Texture2D
var _animations: Dictionary = {}
var _part_sprites: Array[Sprite2D] = []
var _parts: Array = []
var _animation_name := ""
var _elapsed := 0.0
var _duration := 0.6
var _playback_rate := 1.0
var _loop := true
var _visual_scale := 1.0
var _faces_right := false
var _hidden_parts: Dictionary = {}
var _flipped_parts_x: Dictionary = {}
var _flipped_parts_y: Dictionary = {}
var _part_offset_overrides: Dictionary = {}
var _animation_part_offset_overrides: Dictionary = {}
var _additive_material: CanvasItemMaterial
var _all_additive := false
var _visual_update_accumulator := 0.0
var _visibility_check_remaining := 0.0
var _visually_active := true


func setup(texture_path: String, metadata_path: String, visual_scale: float = 1.0, initial_animation: String = "stand", additive_blend: bool = false) -> bool:
	if not ResourceLoader.exists(texture_path) or not FileAccess.file_exists(metadata_path):
		return false
	_texture = load(texture_path)
	var parsed = _metadata_cache.get(metadata_path)
	if parsed == null:
		parsed = JSON.parse_string(FileAccess.get_file_as_string(metadata_path))
		if parsed is Dictionary:
			_metadata_cache[metadata_path] = parsed
	if parsed is not Dictionary or not parsed.has("animations"):
		return false
	for animation in parsed["animations"]:
		_animations[str(animation.get("name", ""))] = animation
	_visual_scale = visual_scale
	if additive_blend:
		_all_additive = true
		_ensure_additive_material()
	_apply_facing_scale()
	if play(initial_animation, true):
		return true
	for fallback in ["stand", "stand1", "stand1_0"]:
		if play(fallback, true):
			return true
	if not _animations.is_empty():
		return play(str(_animations.keys()[0]), true)
	return false


func set_facing_right(value: bool) -> void:
	_faces_right = value
	_apply_facing_scale()


func set_hidden_parts(part_names: Array) -> void:
	_hidden_parts.clear()
	for part_name in part_names:
		_hidden_parts[str(part_name)] = true
	_update_parts()


func set_flipped_parts_y(part_names: Array) -> void:
	_flipped_parts_y.clear()
	for part_name in part_names:
		_flipped_parts_y[str(part_name)] = true
	_update_parts()


func set_flipped_parts_x(part_names: Array) -> void:
	_flipped_parts_x.clear()
	for part_name in part_names:
		_flipped_parts_x[str(part_name)] = true
	_update_parts()


func set_part_offset_overrides(overrides: Dictionary) -> void:
	_part_offset_overrides = overrides.duplicate(true)
	_update_parts()


func set_animation_part_offset_overrides(overrides: Dictionary) -> void:
	_animation_part_offset_overrides = overrides.duplicate(true)
	_update_parts()


func _resolved_part_override(overrides: Dictionary, part_name: String, region: Dictionary) -> Dictionary:
	var resolved: Dictionary = overrides.get(part_name, {}).duplicate(true)
	var region_key := "%s@%d,%d,%d,%d" % [
		part_name,
		int(region.get("x", 0)),
		int(region.get("y", 0)),
		int(region.get("width", 0)),
		int(region.get("height", 0))
	]
	var region_override: Dictionary = overrides.get(region_key, {})
	for key in region_override:
		resolved[key] = region_override[key]
	return resolved


func _ensure_additive_material() -> void:
	if _additive_material == null:
		_additive_material = CanvasItemMaterial.new()
		_additive_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD


func _apply_facing_scale() -> void:
	# Original combat atlases face left. Flip them only when the unit faces right.
	scale = Vector2(-_visual_scale if _faces_right else _visual_scale, _visual_scale)


func play(animation_name: String, restart := false, loop := true, target_duration: float = -1.0) -> bool:
	if not _animations.has(animation_name):
		return false
	if animation_name == _animation_name and not restart:
		_loop = loop
		_playback_rate = _duration / maxf(0.05, target_duration) if target_duration > 0.0 else 1.0
		return true
	_animation_name = animation_name
	_elapsed = 0.0
	_loop = loop
	var animation: Dictionary = _animations[animation_name]
	_duration = maxf(0.05, float(animation.get("speed_scale", 0.6)))
	_playback_rate = _duration / maxf(0.05, target_duration) if target_duration > 0.0 else 1.0
	_parts = animation.get("parts", [])
	_rebuild_parts()
	_update_parts()
	return true


func _process(delta: float) -> void:
	if _animation_name.is_empty():
		return
	_elapsed += delta * _playback_rate
	if _loop:
		_elapsed = fmod(_elapsed, _duration)
	else:
		_elapsed = minf(_elapsed, _duration)
	_visibility_check_remaining -= delta
	if _visibility_check_remaining <= 0.0:
		_visibility_check_remaining = 0.20
		var parent_node := get_parent()
		if parent_node is Combatant and parent_node.battle != null:
			_visually_active = parent_node.battle.is_world_x_visible(parent_node.position.x, 180.0)
		else:
			_visually_active = true
	if not _visually_active:
		return
	_visual_update_accumulator += delta
	var update_step := 0.0
	var animation_parent := get_parent()
	if animation_parent is Combatant and animation_parent.battle != null:
		update_step = animation_parent.battle.get_unit_animation_step()
	if update_step > 0.0 and _visual_update_accumulator < update_step:
		return
	_visual_update_accumulator = 0.0
	_update_parts()


func get_effective_duration() -> float:
	return _duration / maxf(0.01, _playback_rate)


func _rebuild_parts() -> void:
	while _part_sprites.size() < _parts.size():
		var sprite := Sprite2D.new()
		sprite.texture = _texture
		sprite.region_enabled = true
		sprite.centered = true
		add_child(sprite)
		_part_sprites.append(sprite)
	for index in _part_sprites.size():
		_part_sprites[index].visible = index < _parts.size()


func _update_parts() -> void:
	var time_ms := roundi(_elapsed * 1000.0)
	for index in mini(_parts.size(), _part_sprites.size()):
		var part: Dictionary = _parts[index]
		var frames: Array = part.get("frames", [])
		var sprite := _part_sprites[index]
		if _all_additive or int(part.get("origin_y", 0)) == 1:
			_ensure_additive_material()
			sprite.material = _additive_material
		else:
			sprite.material = null
		if _hidden_parts.has(str(part.get("name", ""))):
			sprite.visible = false
			continue
		if frames.is_empty():
			sprite.visible = false
			continue
		var frame: Dictionary = frames[0]
		for candidate in frames:
			if int(candidate.get("time_ms", 0)) <= time_ms:
				frame = candidate
			else:
				break
		var region: Dictionary = frame.get("region", {})
		var width := maxf(1.0, float(region.get("width", 1.0)))
		var height := maxf(1.0, float(region.get("height", 1.0)))
		sprite.region_rect = Rect2(float(region.get("x", 0.0)), float(region.get("y", 0.0)), width, height)
		var offset: Dictionary = frame.get("offset", {})
		# The two values historically labelled canvas_width/height by the
		# importer are actually fixed-point anchor coordinates (1000 == 1.0).
		var anchor_x := float(part.get("canvas_width", 500)) / 1000.0
		var anchor_y := float(part.get("canvas_height", 500)) / 1000.0
		sprite.offset = Vector2((0.5 - anchor_x) * width, (anchor_y - 0.5) * height)
		# Convert Cocos2d's upward-positive part coordinates to Godot without
		# flipping the atlas pixels themselves.
		sprite.position = Vector2(float(offset.get("x", 0.0)), -float(offset.get("y", 0.0)))
		var part_name := str(part.get("name", ""))
		var position_override := _resolved_part_override(_part_offset_overrides, part_name, region)
		sprite.position += Vector2(float(position_override.get("x", 0.0)), float(position_override.get("y", 0.0)))
		var animation_overrides: Dictionary = _animation_part_offset_overrides.get(_animation_name, {})
		var animation_position_override := _resolved_part_override(animation_overrides, part_name, region)
		sprite.position += Vector2(float(animation_position_override.get("x", 0.0)), float(animation_position_override.get("y", 0.0)))
		sprite.rotation_degrees = -float(frame.get("rotation", 0.0)) + float(position_override.get("rotation", 0.0)) + float(animation_position_override.get("rotation", 0.0))
		sprite.z_index = int(part.get("origin_x", index))
		var frame_scale: Dictionary = frame.get("scale", {})
		var part_scale_x := -1.0 if _flipped_parts_x.has(str(part.get("name", ""))) else 1.0
		var part_scale_y := -1.0 if _flipped_parts_y.has(str(part.get("name", ""))) else 1.0
		sprite.scale = Vector2(float(frame_scale.get("x", 1.0)) * part_scale_x, float(frame_scale.get("y", 1.0)) * part_scale_y)
		sprite.modulate.a = clampf(float(frame.get("alpha", 255)) / 255.0, 0.0, 1.0)
		sprite.visible = true
