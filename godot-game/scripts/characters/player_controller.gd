class_name PlayerController
extends CharacterBody2D

signal jumped()
signal landed()
signal hurt_triggered()

@export var move_speed: float = 175.0
@export var ground_accel: float = 1400.0
@export var air_accel: float = 950.0
@export var jump_velocity: float = -325.0
@export var rise_gravity: float = 780.0
@export var fall_gravity: float = 1280.0
@export var max_fall_speed: float = 390.0
@export var jump_cut_multiplier: float = 0.52
@export var apex_threshold: float = 48.0
@export var apex_hang_multiplier: float = 0.55

const COYOTE_TICKS := 6
const BUFFER_TICKS := 7
const NEVER_TICK := -1000000

var auto_run_mode: bool = false
var auto_run_speed: float = 0.0
var controls_locked: bool = false
var allow_jump: bool = true
var invulnerable_time: float = 0.0

var _tick: int = 0
var _last_ground_tick: int = NEVER_TICK
var _last_jump_press_tick: int = NEVER_TICK
var _was_on_floor: bool = false
var _hurt_anim_timer: float = 0.0
var _scale_tween: Tween

var _virtual_left: bool = false
var _virtual_right: bool = false
var _virtual_jump_held: bool = false
var _virtual_jump_just_pressed: bool = false
var _virtual_jump_just_released: bool = false

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var dust_particles: CPUParticles2D = $DustParticles
var _base_sprite_scale: Vector2 = Vector2(0.5, 0.5)


func _ready() -> void:
	add_to_group("player")
	floor_stop_on_slope = true
	floor_snap_length = 4.0
	if sprite:
		_base_sprite_scale = sprite.scale
	if not GameState.player_gender_changed.is_connected(_on_gender_changed):
		GameState.player_gender_changed.connect(_on_gender_changed)
	_apply_gender_sprites(GameState.player_gender)


func _on_gender_changed(new_gender: String) -> void:
	_apply_gender_sprites(new_gender)


func _apply_gender_sprites(gender: String) -> void:
	if not sprite:
		return
	var prev_anim: StringName = sprite.animation if sprite.sprite_frames != null else &"idle"
	sprite.sprite_frames = SpriteFactory.build_player_frames(gender)
	if sprite.sprite_frames:
		if sprite.sprite_frames.has_animation(prev_anim):
			sprite.play(prev_anim)
		elif sprite.sprite_frames.has_animation(&"idle"):
			sprite.play(&"idle")


func set_virtual_left(pressed: bool) -> void:
	_virtual_left = pressed


func set_virtual_right(pressed: bool) -> void:
	_virtual_right = pressed


func set_virtual_jump(pressed: bool) -> void:
	if pressed and not _virtual_jump_held:
		_virtual_jump_just_pressed = true
	elif not pressed and _virtual_jump_held:
		_virtual_jump_just_released = true
	_virtual_jump_held = pressed


func reset_virtual_inputs() -> void:
	_virtual_left = false
	_virtual_right = false
	_virtual_jump_held = false
	_virtual_jump_just_pressed = false
	_virtual_jump_just_released = false


func play_hurt(knockback: Vector2 = Vector2(-95.0, -140.0), duration: float = 0.45) -> void:
	if invulnerable_time > 0.0:
		return
	invulnerable_time = 1.15
	_hurt_anim_timer = duration
	if not auto_run_mode:
		velocity = knockback
	hurt_triggered.emit()
	_flash_hurt()


func _flash_hurt() -> void:
	if not sprite:
		return
	var tw := create_tween()
	tw.tween_property(sprite, "modulate", Color(1.0, 0.35, 0.45, 1.0), 0.08)
	tw.tween_property(sprite, "modulate", Color.WHITE, 0.14)
	tw.tween_property(sprite, "modulate", Color(1.0, 0.45, 0.55, 0.65), 0.12)
	tw.tween_property(sprite, "modulate", Color.WHITE, 0.16)


func _squash(target: Vector2) -> void:
	if not sprite:
		return
	if _scale_tween and _scale_tween.is_valid():
		_scale_tween.kill()
	sprite.scale = Vector2(target.x * _base_sprite_scale.x, target.y * _base_sprite_scale.y)
	_scale_tween = create_tween()
	_scale_tween.tween_property(sprite, "scale", _base_sprite_scale, 0.16) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _physics_process(delta: float) -> void:
	_tick += 1
	if invulnerable_time > 0.0:
		invulnerable_time = maxf(0.0, invulnerable_time - delta)
	if _hurt_anim_timer > 0.0:
		_hurt_anim_timer = maxf(0.0, _hurt_anim_timer - delta)

	var on_floor_now := is_on_floor()
	if on_floor_now and velocity.y >= 0.0:
		_last_ground_tick = _tick

	var jump_just_pressed := Input.is_action_just_pressed(&"jump") or _virtual_jump_just_pressed
	var jump_just_released := Input.is_action_just_released(&"jump") or _virtual_jump_just_released
	var jump_held := Input.is_action_pressed(&"jump") or _virtual_jump_held
	_virtual_jump_just_pressed = false
	_virtual_jump_just_released = false

	if auto_run_mode:
		velocity.x = auto_run_speed
		if not is_on_floor():
			velocity.y = minf(velocity.y + fall_gravity * delta, max_fall_speed)
		else:
			velocity.y = 0.0
		move_and_slide()
		if sprite:
			sprite.flip_h = false
		_update_animation()
		return

	if controls_locked or GameState.active_quiz_open or GameState.active_dialogue_open:
		reset_virtual_inputs()
		velocity.x = move_toward(velocity.x, 0.0, ground_accel * delta)
		if not is_on_floor():
			velocity.y = minf(velocity.y + fall_gravity * delta, max_fall_speed)
		move_and_slide()
		_update_animation()
		return

	if allow_jump and jump_just_pressed:
		_last_jump_press_tick = _tick

	var can_coyote := (_tick - _last_ground_tick) <= COYOTE_TICKS
	var has_buffered := (_tick - _last_jump_press_tick) <= BUFFER_TICKS
	if allow_jump and can_coyote and has_buffered:
		velocity.y = jump_velocity
		_last_ground_tick = NEVER_TICK
		_last_jump_press_tick = NEVER_TICK
		if not jump_held:
			velocity.y *= jump_cut_multiplier
		_squash(Vector2(0.84, 1.18))
		if dust_particles:
			dust_particles.restart()
			dust_particles.emitting = true
		AudioManager.play_sfx("jump", 0.06)
		jumped.emit()
	elif jump_just_released and velocity.y < 0.0:
		velocity.y *= jump_cut_multiplier

	var g := fall_gravity if velocity.y > 0.0 else rise_gravity
	if jump_held and absf(velocity.y) < apex_threshold:
		g *= apex_hang_multiplier
	velocity.y = minf(velocity.y + g * delta, max_fall_speed)

	var axis := Input.get_axis(&"move_left", &"move_right")
	if _virtual_left and not _virtual_right:
		axis = -1.0
	elif _virtual_right and not _virtual_left:
		axis = 1.0

	var accel := ground_accel if is_on_floor() else air_accel
	if absf(axis) > 0.05:
		velocity.x = move_toward(velocity.x, axis * move_speed, accel * delta)
		if sprite:
			sprite.flip_h = axis < 0.0
	else:
		velocity.x = move_toward(velocity.x, 0.0, accel * 1.15 * delta)

	move_and_slide()

	var landed_now := is_on_floor() and not _was_on_floor
	if landed_now:
		_squash(Vector2(1.16, 0.86))
		if dust_particles:
			dust_particles.restart()
			dust_particles.emitting = true
		AudioManager.play_sfx("land", 0.06)
		landed.emit()
	_was_on_floor = is_on_floor()
	_update_animation()


func _update_animation() -> void:
	if not sprite or not sprite.sprite_frames:
		return
	var target_anim := &"idle"
	if _hurt_anim_timer > 0.0 and sprite.sprite_frames.has_animation(&"hurt"):
		target_anim = &"hurt"
	elif auto_run_mode:
		target_anim = &"run"
	elif not is_on_floor():
		if velocity.y < 0.0 and sprite.sprite_frames.has_animation(&"jump"):
			target_anim = &"jump"
		elif sprite.sprite_frames.has_animation(&"fall"):
			target_anim = &"fall"
		else:
			target_anim = &"jump"
	elif absf(velocity.x) > 12.0:
		target_anim = &"run"
	else:
		target_anim = &"idle"

	if sprite.animation != target_anim and sprite.sprite_frames.has_animation(target_anim):
		sprite.play(target_anim)
