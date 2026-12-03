class_name CameraRig
extends Camera2D

@export var decay: float = 1.6
@export var max_offset: Vector2 = Vector2(10.0, 7.0)
@export var max_roll: float = 0.04
@export var follow_smooth: float = 8.0

var trauma: float = 0.0
var _shake_time: float = 0.0
var _hit_stop_id: int = 0
var follow_target: Node2D = null
var follow_offset: Vector2 = Vector2(56.0, -32.0)
var lock_to_fixed_position: bool = false
var fixed_position: Vector2 = Vector2.ZERO
var _zoom_tween: Tween
var _focus_tween: Tween


func _ready() -> void:
	Engine.time_scale = 1.0
	process_callback = Camera2D.CAMERA2D_PROCESS_IDLE
	ignore_rotation = false
	zoom = Vector2(2.0, 2.0)
	position_smoothing_enabled = false


func tween_zoom(target_zoom: Vector2, duration: float = 0.65) -> void:
	if _zoom_tween and _zoom_tween.is_valid():
		_zoom_tween.kill()
	_zoom_tween = create_tween()
	_zoom_tween.tween_property(self, "zoom", target_zoom, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func tween_focus(target_pos: Vector2, target_zoom: Vector2, duration: float = 0.7) -> void:
	if not lock_to_fixed_position:
		var start_pos := global_position
		if is_inside_tree():
			var sc := get_screen_center_position()
			if sc != Vector2.ZERO:
				start_pos = sc
		if start_pos == Vector2.ZERO and is_instance_valid(follow_target):
			start_pos = follow_target.global_position + follow_offset
		fixed_position = start_pos
		global_position = start_pos
	lock_to_fixed_position = true
	if _focus_tween and _focus_tween.is_valid():
		_focus_tween.kill()
	if _zoom_tween and _zoom_tween.is_valid():
		_zoom_tween.kill()
	_focus_tween = create_tween().set_parallel(true)
	_focus_tween.tween_property(self, "fixed_position", target_pos, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_focus_tween.tween_property(self, "zoom", target_zoom, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func return_to_follow(target_zoom: Vector2 = Vector2(2.0, 2.0), duration: float = 0.6) -> void:
	if _focus_tween and _focus_tween.is_valid():
		_focus_tween.kill()
	lock_to_fixed_position = false
	tween_zoom(target_zoom, duration)


func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


func trigger_hit_stop(duration: float = 0.06, _slow_scale: float = 0.08) -> void:
	# Keep Engine.time_scale at 1.0 so WebGL timers and tweens never stall or desync on hit.
	_hit_stop_id += 1
	Engine.time_scale = 1.0
	if trauma < 0.35:
		add_trauma(clampf(duration * 3.5, 0.15, 0.4))


func _process(delta: float) -> void:
	if lock_to_fixed_position:
		global_position = fixed_position
	elif is_instance_valid(follow_target):
		var desired := follow_target.global_position + follow_offset
		global_position = global_position.lerp(desired, clampf(follow_smooth * delta, 0.0, 1.0))

	if trauma <= 0.0:
		if offset != Vector2.ZERO or rotation != 0.0:
			offset = Vector2.ZERO
			rotation = 0.0
		return

	var real_dt := delta / maxf(Engine.time_scale, 0.0001)
	trauma = maxf(trauma - decay * real_dt, 0.0)
	var shake := trauma * trauma * GameState.shake_strength
	_shake_time += real_dt * 32.0
	offset = Vector2(
		max_offset.x * shake * sin(_shake_time * 1.7),
		max_offset.y * shake * sin(_shake_time * 2.3)
	)
	rotation = max_roll * shake * sin(_shake_time * 1.1)
	if trauma <= 0.0:
		offset = Vector2.ZERO
		rotation = 0.0
