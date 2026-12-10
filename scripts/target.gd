extends Control
## The thing you click. Art: assets/target.tres (SpriteFrames: "idle", "hit") or assets/target.png.
## Sounds: assets/sfx/hit*.ogg

signal clicked(local_pos: Vector2)

const SIZE := Vector2(280, 280)

var placeholder_color := Color("d9738c")
var _art: Node2D = null
var _tween: Tween
var _audio: AudioStreamPlayer
var _sounds: Array[AudioStream] = []


func _ready() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	pivot_offset = SIZE / 2.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	_art = Art.make_node("target", SIZE.x)
	if _art != null:
		_art.position = SIZE / 2.0
		add_child(_art)
		if _art is AnimatedSprite2D:
			(_art as AnimatedSprite2D).animation_finished.connect(_on_anim_finished)

	_audio = AudioStreamPlayer.new()
	add_child(_audio)
	_sounds = Art.sounds("hit")


func _draw() -> void:
	if _art != null:
		return
	var c := SIZE / 2.0
	var r := SIZE.x * 0.45
	draw_circle(c, r, placeholder_color)
	draw_arc(c, r, 0.0, TAU, 64, placeholder_color.darkened(0.4), 4.0, true)
	draw_circle(c, r * 0.35, placeholder_color.lightened(0.25))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			clicked.emit(mb.position)
			accept_event()


## strength 1.0 = player click (full squash + sound), lower = actor hits.
func play_hit(strength: float = 1.0) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	scale = Vector2.ONE
	var s := 0.12 * strength
	_tween = create_tween()
	_tween.tween_property(self, "scale", Vector2(1.0 + s, 1.0 - s), 0.05)
	_tween.tween_property(self, "scale", Vector2.ONE, 0.3) \
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

	var anim := _art as AnimatedSprite2D
	if anim != null and anim.sprite_frames.has_animation("hit"):
		anim.play("hit")
		anim.frame = 0

	if strength >= 1.0 and not _sounds.is_empty():
		_audio.stream = _sounds.pick_random()
		_audio.pitch_scale = randf_range(0.92, 1.08)
		_audio.play()


func _on_anim_finished() -> void:
	var anim := _art as AnimatedSprite2D
	if anim.sprite_frames.has_animation("idle"):
		anim.play("idle")
