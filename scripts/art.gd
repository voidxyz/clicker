class_name Art
extends RefCounted
## Loads optional art/audio from res://assets/. Anything missing falls back to placeholders.
##
##   assets/<key>.tres         SpriteFrames (animations "idle" and "hit"/"strike")  <- preferred
##   assets/<key>.png|webp     static texture
##   assets/sfx/<prefix>*.ogg|wav|mp3   random pick per event
##
## Keys: "target", "actor_g1" ... "actor_g8", "background"

const DIR := "res://assets/"
const TEX_EXT: Array[String] = ["png", "webp", "jpg"]
const SFX_EXT: Array[String] = ["ogg", "wav", "mp3"]


static func frames(key: String) -> SpriteFrames:
	var p := DIR + key + ".tres"
	if ResourceLoader.exists(p):
		var r: Resource = load(p)
		if r is SpriteFrames:
			return r
	return null


static func texture(key: String) -> Texture2D:
	for ext in TEX_EXT:
		var p := "%s%s.%s" % [DIR, key, ext]
		if ResourceLoader.exists(p):
			var r: Resource = load(p)
			if r is Texture2D:
				return r
	return null


static func sounds(prefix: String) -> Array[AudioStream]:
	var out: Array[AudioStream] = []
	var dir := DIR + "sfx/"
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for f in ResourceLoader.list_directory(dir):
		if not f.begins_with(prefix) or not SFX_EXT.has(f.get_extension().to_lower()):
			continue
		var r: Resource = load(dir + f)
		if r is AudioStream:
			out.append(r)
	return out


## Builds a visual node for `key`: AnimatedSprite2D, Sprite2D, or null (use placeholder).
## Scales the art so its largest side equals `fit_px`.
static func make_node(key: String, fit_px: float) -> Node2D:
	var sf := frames(key)
	if sf != null:
		var a := AnimatedSprite2D.new()
		a.sprite_frames = sf
		if sf.has_animation("idle"):
			a.play("idle")
		var first := sf.get_frame_texture(a.animation, 0)
		if first != null:
			a.scale = Vector2.ONE * fit_px / maxf(first.get_width(), first.get_height())
		return a
	var tex := texture(key)
	if tex != null:
		var s := Sprite2D.new()
		s.texture = tex
		s.scale = Vector2.ONE * fit_px / maxf(tex.get_width(), tex.get_height())
		return s
	return null
