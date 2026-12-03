class_name SpriteFactory
extends RefCounted


static func _add_strip(
	frames: SpriteFrames,
	anim_name: StringName,
	texture_path: String,
	frame_w: int,
	frame_h: int,
	fps: float,
	loop: bool
) -> void:
	if not ResourceLoader.exists(texture_path):
		push_warning("SpriteFactory: texture missing: %s" % texture_path)
		return
	var tex := load(texture_path) as Texture2D
	if tex == null:
		return
	var count := maxi(1, int(tex.get_width() / frame_w))
	if not frames.has_animation(anim_name):
		frames.add_animation(anim_name)
	frames.set_animation_speed(anim_name, fps)
	frames.set_animation_loop(anim_name, loop)
	for i in count:
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(i * frame_w, 0, frame_w, frame_h)
		frames.add_frame(anim_name, atlas)


static func build_player_frames(gender: String = "male") -> SpriteFrames:
	var sf := SpriteFrames.new()
	if sf.has_animation(&"default"):
		sf.remove_animation(&"default")
	var g := "female" if gender == "female" else "male"
	var idle_p := "res://assets/sprites/player_%s_idle.png" % g
	var run_p := "res://assets/sprites/player_%s_run.png" % g
	var jump_p := "res://assets/sprites/player_%s_jump.png" % g
	var fall_p := "res://assets/sprites/player_%s_fall.png" % g
	var hurt_p := "res://assets/sprites/player_%s_hurt.png" % g
	if not ResourceLoader.exists(run_p):
		idle_p = "res://assets/sprites/player_idle.png"
		run_p = "res://assets/sprites/player_run.png"
		jump_p = "res://assets/sprites/player_jump.png"
		fall_p = "res://assets/sprites/player_fall.png"
		hurt_p = "res://assets/sprites/player_hurt.png"
	_add_strip(sf, &"idle", idle_p, 128, 128, 6.0, true)
	_add_strip(sf, &"run", run_p, 128, 128, 14.0, true)
	_add_strip(sf, &"jump", jump_p, 128, 128, 10.0, false)
	_add_strip(sf, &"fall", fall_p, 128, 128, 6.0, true)
	_add_strip(sf, &"hurt", hurt_p, 128, 128, 8.0, true)
	return sf


static func build_hound_frames() -> SpriteFrames:
	var sf := SpriteFrames.new()
	if sf.has_animation(&"default"):
		sf.remove_animation(&"default")
	_add_strip(sf, &"run", "res://assets/sprites/hound_run.png", 96, 64, 11.0, true)
	_add_strip(sf, &"lunge", "res://assets/sprites/hound_lunge.png", 96, 64, 10.0, false)
	return sf


static func build_boss_frames() -> SpriteFrames:
	var sf := SpriteFrames.new()
	if sf.has_animation(&"default"):
		sf.remove_animation(&"default")
	_add_strip(sf, &"idle", "res://assets/sprites/boss_idle.png", 240, 240, 4.0, true)
	_add_strip(sf, &"charge", "res://assets/sprites/boss_charge.png", 240, 240, 6.0, true)
	_add_strip(sf, &"slam", "res://assets/sprites/boss_slam.png", 240, 240, 6.0, false)
	_add_strip(sf, &"damaged", "res://assets/sprites/boss_damaged.png", 240, 240, 6.0, true)
	return sf
