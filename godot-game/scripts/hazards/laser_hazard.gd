class_name LaserHazard
extends Node2D

signal player_hit(laser: LaserHazard)

enum LaserType { HORIZONTAL, FLOOR, ALTERNATING, MOVING }
enum LaserState { RECOVERY, WARNING, ACTIVE }

@export var laser_type: LaserType = LaserType.FLOOR
@export var beam_length: float = 78.0
@export var beam_thickness: float = 8.0
@export var warning_duration: float = 0.95
@export var active_duration: float = 1.25
@export var recovery_duration: float = 1.35
@export var phase_offset: float = 0.0
@export var move_range: float = 54.0
@export var move_speed: float = 1.35

var disabled: bool = false
var paused_for_quiz: bool = false

var _state: LaserState = LaserState.RECOVERY
var _state_timer: float = 0.0
var _origin_x: float = 0.0
var _move_t: float = 0.0
var _hit_cooldown: float = 0.0

var _area: Area2D
var _col_shape: CollisionShape2D
var _beam_outer: ColorRect
var _beam_core: ColorRect
var _aim_line: ColorRect
var _emitter_cap: ColorRect
var _emitter_trim: ColorRect
var _state_indicator: ColorRect


func _ready() -> void:
	_origin_x = position.x
	_build_nodes()
	_state_timer = fposmod(phase_offset, warning_duration + active_duration + recovery_duration)
	_set_state(LaserState.RECOVERY)


func _build_nodes() -> void:
	var is_horiz := (laser_type == LaserType.HORIZONTAL)
	var w := beam_length if is_horiz else beam_thickness
	var h := beam_thickness if is_horiz else beam_length

	_emitter_cap = ColorRect.new()
	_emitter_cap.color = Color(0.14, 0.12, 0.18, 1.0)
	_emitter_cap.size = Vector2(18.0, 12.0)
	_emitter_cap.position = Vector2(-9.0, -6.0) if not is_horiz else Vector2(-12.0, -6.0)
	add_child(_emitter_cap)

	# Permanent red hazard trim on emitter nozzle so players instantly spot laser emitters even while off
	_emitter_trim = ColorRect.new()
	_emitter_trim.color = Color(1.0, 0.18, 0.30, 0.92)
	_emitter_trim.size = Vector2(18.0, 3.0) if not is_horiz else Vector2(3.0, 12.0)
	_emitter_trim.position = Vector2(-9.0, -7.0) if not is_horiz else Vector2(3.0, -6.0)
	add_child(_emitter_trim)

	_state_indicator = ColorRect.new()
	_state_indicator.size = Vector2(8.0, 4.0)
	_state_indicator.position = Vector2(-4.0, -2.0)
	_state_indicator.color = Color(0.75, 0.18, 0.28)
	add_child(_state_indicator)

	# Faint red sightline shows laser path even during recovery
	_aim_line = ColorRect.new()
	var aim_w := w if is_horiz else 2.0
	var aim_h := 2.0 if is_horiz else h
	_aim_line.size = Vector2(aim_w, aim_h)
	_aim_line.position = Vector2(0.0, -1.0) if is_horiz else Vector2(-1.0, -h)
	_aim_line.color = Color(1.0, 0.22, 0.34, 0.16)
	add_child(_aim_line)

	_beam_outer = ColorRect.new()
	_beam_outer.size = Vector2(w, h)
	_beam_outer.position = Vector2(0.0, -h * 0.5) if is_horiz else Vector2(-w * 0.5, -h)
	_beam_outer.color = Color(1.0, 0.2, 0.33, 0.0)
	add_child(_beam_outer)

	_beam_core = ColorRect.new()
	var core_w := w if is_horiz else maxf(2.0, w * 0.45)
	var core_h := maxf(2.0, h * 0.45) if is_horiz else h
	_beam_core.size = Vector2(core_w, core_h)
	_beam_core.position = Vector2(0.0, -core_h * 0.5) if is_horiz else Vector2(-core_w * 0.5, -core_h)
	_beam_core.color = Color(1.0, 0.88, 0.92, 0.0)
	add_child(_beam_core)

	_area = Area2D.new()
	_area.collision_layer = 4
	_area.collision_mask = 1
	_area.monitoring = false
	_area.monitorable = false
	add_child(_area)

	_col_shape = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(maxf(4.0, w - 2.0), maxf(4.0, h - 2.0))
	_col_shape.shape = rect
	_col_shape.position = Vector2(w * 0.5, 0.0) if is_horiz else Vector2(0.0, -h * 0.5)
	_area.add_child(_col_shape)

	_area.body_entered.connect(_on_body_entered)


func set_disabled(is_off: bool) -> void:
	disabled = is_off
	if disabled:
		_area.set_deferred("monitoring", false)
		_beam_outer.color.a = 0.0
		_beam_core.color.a = 0.0
		if is_instance_valid(_aim_line):
			_aim_line.color.a = 0.0
		if is_instance_valid(_emitter_trim):
			_emitter_trim.color = Color(0.18, 0.96, 0.62, 0.85)
		_state_indicator.color = Color(0.18, 0.96, 0.62, 0.95)


func set_paused_for_quiz(paused: bool) -> void:
	paused_for_quiz = paused
	if paused:
		_area.set_deferred("monitoring", false)
		_beam_outer.color.a = 0.15
		_beam_core.color.a = 0.0


func _process(delta: float) -> void:
	if _hit_cooldown > 0.0:
		_hit_cooldown = maxf(0.0, _hit_cooldown - delta)
	if disabled or paused_for_quiz or GameState.active_quiz_open:
		if _area.monitoring:
			_area.set_deferred("monitoring", false)
		return

	if laser_type == LaserType.MOVING:
		_move_t += delta * move_speed
		position.x = _origin_x + sin(_move_t) * move_range

	_state_timer -= delta
	if _state_timer <= 0.0:
		match _state:
			LaserState.RECOVERY:
				_set_state(LaserState.WARNING)
			LaserState.WARNING:
				_set_state(LaserState.ACTIVE)
			LaserState.ACTIVE:
				_set_state(LaserState.RECOVERY)

	if _state == LaserState.WARNING:
		var pulse := 0.38 + 0.42 * absf(sin(Time.get_ticks_msec() * 0.024))
		_beam_outer.color = Color(1.0, 0.28, 0.24, pulse * 0.65)
		_beam_core.color = Color(1.0, 0.85, 0.55, pulse * 0.85)
		if is_instance_valid(_aim_line):
			_aim_line.color = Color(1.0, 0.24, 0.34, 0.55 + 0.4 * pulse)
	elif _state == LaserState.ACTIVE:
		var shimmer := 0.86 + 0.14 * sin(Time.get_ticks_msec() * 0.04)
		_beam_outer.color = Color(1.0, 0.14, 0.28, shimmer)
		_beam_core.color = Color(1.0, 0.92, 0.95, 0.98)
		if is_instance_valid(_aim_line):
			_aim_line.color.a = 0.0


func _set_state(next_state: LaserState) -> void:
	_state = next_state
	match _state:
		LaserState.RECOVERY:
			_state_timer = recovery_duration
			_area.set_deferred("monitoring", false)
			_beam_outer.color = Color(1.0, 0.18, 0.30, 0.0)
			_beam_core.color = Color(1.0, 0.9, 0.95, 0.0)
			if is_instance_valid(_aim_line):
				_aim_line.color = Color(1.0, 0.22, 0.34, 0.16)
			_state_indicator.color = Color(0.75, 0.18, 0.28)
		LaserState.WARNING:
			_state_timer = warning_duration
			_area.set_deferred("monitoring", false)
			_state_indicator.color = Color(1.0, 0.45, 0.18)
		LaserState.ACTIVE:
			_state_timer = active_duration
			_area.set_deferred("monitoring", true)
			_state_indicator.color = Color(1.0, 0.12, 0.28)


func _on_body_entered(body: Node2D) -> void:
	if disabled or paused_for_quiz or GameState.active_quiz_open or _hit_cooldown > 0.0:
		return
	if body.is_in_group("player"):
		_hit_cooldown = 0.85
		player_hit.emit(self)
