extends SceneTree

const OriginalSpriteAnimatorScript = preload("res://scripts/visual/original_sprite_animator.gd")


func _initialize() -> void:
	call_deferred("_render_preview")


func _render_preview() -> void:
	var preview_viewport := SubViewport.new()
	preview_viewport.size = Vector2i(640, 720)
	preview_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(preview_viewport)
	var background := ColorRect.new()
	background.color = Color("252525")
	background.size = Vector2(640, 720)
	preview_viewport.add_child(background)
	var animator: OriginalSpriteAnimator = OriginalSpriteAnimatorScript.new()
	var ready := animator.setup(
		"res://assets_local/original/assets/hero/holyarcher.png",
		"res://assets_local/original/assets/hero/holyarcher.sprite.json",
		4.0,
		"stand"
	)
	if not ready:
		push_error("HOLY_ARCHER_IDLE_PREVIEW_SETUP_FAILED")
		quit(1)
		return
	animator.set_flipped_parts_y(["parts101"])
	animator.set_part_offset_overrides({"parts23": {"x": 0, "y": -6}})
	animator.set_animation_part_offset_overrides({"stand": {
		"parts22@179,4,26,68": {"rotation": -32},
		"parts23@180,75,46,52": {"x": -21.22, "y": 4.22, "rotation": -23}
	}})
	animator.set_facing_right(true)
	animator.position = Vector2(320, 310)
	preview_viewport.add_child(animator)
	await process_frame
	await process_frame
	await process_frame
	var preview := preview_viewport.get_texture().get_image()
	var error := preview.save_png("res://artifacts/holy-archer-idle-corrected.png")
	if error != OK:
		push_error("HOLY_ARCHER_IDLE_PREVIEW_SAVE_FAILED error=" + str(error))
		quit(1)
		return
	print("HOLY_ARCHER_IDLE_PREVIEW_OK")
	quit(0)
