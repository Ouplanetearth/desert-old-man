extends Node2D

var _follow: Node2D = null
var _offset: Vector2 = Vector2.ZERO

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D


func setup(tex: Texture2D, cols: int, fw: int, fh: int, flip: bool, fps: float, hdr_color: Color, follow_node: Node2D = null, offset: Vector2 = Vector2.ZERO) -> void:
	_follow = follow_node
	_offset = offset
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	sf.add_animation("play")
	sf.set_animation_speed("play", fps)
	sf.set_animation_loop("play", false)
	for i in range(cols):
		var a := AtlasTexture.new()
		a.atlas = tex
		a.region = Rect2(i * fw, 0, fw, fh)
		sf.add_frame("play", a)
	anim.sprite_frames = sf
	anim.flip_h = flip
	anim.modulate = hdr_color
	anim.play("play")
	if not anim.animation_finished.is_connected(queue_free):
		anim.animation_finished.connect(queue_free)


func _process(_delta: float) -> void:
	if _follow != null and is_instance_valid(_follow):
		global_position = _follow.global_position + _offset
