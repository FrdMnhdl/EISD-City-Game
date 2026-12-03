class_name CorruptedHound
extends Node2D

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var eye_glow: PointLight2D = get_node_or_null("EyeGlow") as PointLight2D

var _is_lunging: bool = false
var _bob_t: float = 0.0


func _ready() -> void:
	if sprite:
		if sprite.sprite_frames == null:
			sprite.sprite_frames = SpriteFactory.build_hound_frames()
		if sprite.sprite_frames and sprite.sprite_frames.has_animation(&"run"):
			sprite.play(&"run")


func _process(delta: float) -> void:
	_bob_t += delta * 14.0
	if sprite and not _is_lunging:
		sprite.position.y = -32.0 + roundf(sin(_bob_t) * 1.5)


func play_run(speed_scale: float = 1.0) -> void:
	_is_lunging = false
	if sprite and sprite.sprite_frames and sprite.sprite_frames.has_animation(&"run"):
		sprite.speed_scale = speed_scale
		if sprite.animation != &"run":
			sprite.play(&"run")


func play_lunge() -> void:
	_is_lunging = true
	if sprite and sprite.sprite_frames and sprite.sprite_frames.has_animation(&"lunge"):
		sprite.speed_scale = 1.15
		sprite.play(&"lunge")


func play_recoil() -> void:
	_is_lunging = false
	if sprite:
		var tw := create_tween()
		tw.tween_property(sprite, "modulate", Color(1.0, 0.35, 0.4, 1.0), 0.1)
		tw.tween_property(sprite, "modulate", Color.WHITE, 0.25)
		play_run(0.75)
