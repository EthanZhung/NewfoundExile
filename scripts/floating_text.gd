extends Node2D

func show_message(message: String, tint: Color, font_size: int) -> void:
	var label := Label.new()
	label.text = message
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", 3)
	label.add_theme_color_override("font_outline_color", Color("#18202c"))
	label.modulate = tint
	label.material = CanvasItemMaterial.new()
	(label.material as CanvasItemMaterial).light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	add_child(label)
	label.size = label.get_combined_minimum_size()
	label.position = Vector2(-label.size.x / 2, -label.size.y)
	z_index = 30
	# Tween-driven (idle frames), so skip physics interpolation to avoid 60 Hz stepping
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "position:y", position.y - 27.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 0.0, 0.45).set_delay(0.45)
	tween.chain().tween_callback(queue_free)
