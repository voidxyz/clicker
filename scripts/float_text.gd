extends Label
## "+123" popup that floats up and fades.


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_font_size_override("font_size", 26)
	add_theme_color_override("font_outline_color", Color.BLACK)
	add_theme_constant_override("outline_size", 6)
	position.x += randf_range(-24.0, 24.0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "position:y", position.y - 90.0, 0.9) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 0.0, 0.7).set_delay(0.2)
	tw.chain().tween_callback(queue_free)
