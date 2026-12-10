extends Node2D
## One visual unit of a generator. Orbits the target and plays a strike on its interval.
## Art: assets/actor_<gen id>.tres (SpriteFrames: "idle", "strike") or assets/actor_<gen id>.png.
## Art should face RIGHT (+x); the node is rotated to face the target.

signal struck

const ART_SIZE := 72.0
const STRIKE_DISTANCE := 34.0

var gen_id := ""
var tint := Color.WHITE
var interval := 1.0
var home := Vector2.ZERO

var _toward := Vector2.RIGHT
var _t := 0.0
var _busy := false
var _art: Node2D = null


func setup(id: String, color: Color, strike_interval: float, home_pos: Vector2) -> void:
	gen_id = id
	tint = color
	interval = strike_interval
	home = home_pos
	position = home
	_toward = (-home).normalized()
	rotation = _toward.angle()
	_t = randf() * interval


func _ready() -> void:
	_art = Art.make_node("actor_" + gen_id, ART_SIZE)
	if _art != null:
		add_child(_art)
		if _art is AnimatedSprite2D:
			(_art as AnimatedSprite2D).animation_finished.connect(_on_anim_finished)
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	if _t >= interval and not _busy:
		_t = fmod(_t, interval)
		_strike()


func _strike() -> void:
	_busy = true
	var anim := _art as AnimatedSprite2D
	if anim != null and anim.sprite_frames.has_animation("strike"):
		anim.play("strike")
		anim.frame = 0
	var tw := create_tween()
	tw.tween_property(self, "position", home + _toward * STRIKE_DISTANCE, 0.08) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(struck.emit)
	tw.tween_property(self, "position", home, 0.22) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void: _busy = false)


func _on_anim_finished() -> void:
	var anim := _art as AnimatedSprite2D
	if anim.sprite_frames.has_animation("idle"):
		anim.play("idle")


func _draw() -> void:
	if _art != null:
		return
	# Placeholder: rounded body with a tip pointing at the target (+x).
	draw_rect(Rect2(-26, -10, 38, 20), tint, true)
	draw_circle(Vector2(-26, 0), 10.0, tint)
	draw_circle(Vector2(14, 0), 12.0, tint.lightened(0.2))
	draw_circle(Vector2(14, 0), 12.0, tint.darkened(0.35), false, 2.0, true)
