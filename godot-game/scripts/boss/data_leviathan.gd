class_name DataLeviathan
extends Node2D

signal player_hit(attack_name: String)
signal floor_slam_impact(world_x: float)

var camera: CameraRig = null
var track_target: Node2D = null
var is_active: bool = false
var is_defeated: bool = false
var is_attacking: bool = false

var _tex_idle: Texture2D
var _tex_attack: Texture2D
var _tex_hurt: Texture2D
var _tex_defeated: Texture2D
var _tex_vfx_pillar: Texture2D
var _tex_vfx_wave: Texture2D

var _body_sprite: Sprite2D
var _aura_particles: CPUParticles2D
var _dissolve_particles: CPUParticles2D
var _slam_burst_particles: CPUParticles2D
var _attack_layer: Node2D

var _t: float = 0.0
var _attack_timer: float = 1.6
var _attack_seq: int = 0
var _body_rest := Vector2(0.0, -8.0)


func _ready() -> void:
	_tex_idle = load("res://assets/sprites/leviathan_idle.png") as Texture2D
	_tex_attack = load("res://assets/sprites/leviathan_attack.png") as Texture2D
	_tex_hurt = load("res://assets/sprites/leviathan_hurt.png") as Texture2D
	_tex_defeated = load("res://assets/sprites/leviathan_defeated.png") as Texture2D
	_tex_vfx_pillar = load("res://assets/sprites/vfx_cyber_pillar.png") as Texture2D
	_tex_vfx_wave = load("res://assets/sprites/vfx_cyber_wave.png") as Texture2D
	_build_monster()


func _build_monster() -> void:
	_body_sprite = Sprite2D.new()
	_body_sprite.texture = _tex_idle
	_body_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_body_sprite.position = _body_rest
	_body_sprite.scale = Vector2(1.06, 1.06)
	_body_sprite.z_index = -3
	add_child(_body_sprite)

	# Corrupted floating data embers around monster
	_aura_particles = CPUParticles2D.new()
	_aura_particles.position = Vector2(0.0, -14.0)
	_aura_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_aura_particles.emission_rect_extents = Vector2(130.0, 95.0)
	_aura_particles.emitting = true
	_aura_particles.amount = 18
	_aura_particles.lifetime = 1.1
	_aura_particles.direction = Vector2(0.0, -1.0)
	_aura_particles.spread = 45.0
	_aura_particles.gravity = Vector2(0, -35)
	_aura_particles.initial_velocity_min = 25.0
	_aura_particles.initial_velocity_max = 85.0
	_aura_particles.scale_amount_min = 2.0
	_aura_particles.scale_amount_max = 4.5
	_aura_particles.color = Color(0.2, 0.92, 1.0, 0.72)
	_aura_particles.z_index = -1
	add_child(_aura_particles)

	# Victory dissolution digital particle burst!
	_dissolve_particles = CPUParticles2D.new()
	_dissolve_particles.position = Vector2(0.0, -14.0)
	_dissolve_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_dissolve_particles.emission_rect_extents = Vector2(130.0, 96.0)
	_dissolve_particles.emitting = false
	_dissolve_particles.amount = 42
	_dissolve_particles.lifetime = 1.35
	_dissolve_particles.direction = Vector2(0.0, -1.0)
	_dissolve_particles.spread = 50.0
	_dissolve_particles.gravity = Vector2(0, -120)
	_dissolve_particles.initial_velocity_min = 60.0
	_dissolve_particles.initial_velocity_max = 185.0
	_dissolve_particles.scale_amount_min = 2.5
	_dissolve_particles.scale_amount_max = 5.5
	_dissolve_particles.color = Color(0.0, 0.98, 0.84, 0.95)
	_dissolve_particles.z_index = 14
	add_child(_dissolve_particles)

	_slam_burst_particles = CPUParticles2D.new()
	_slam_burst_particles.one_shot = true
	_slam_burst_particles.explosiveness = 0.92
	_slam_burst_particles.emitting = false
	_slam_burst_particles.amount = 18
	_slam_burst_particles.lifetime = 0.45
	_slam_burst_particles.direction = Vector2(0, -1)
	_slam_burst_particles.spread = 85.0
	_slam_burst_particles.gravity = Vector2(0, 300)
	_slam_burst_particles.initial_velocity_min = 70.0
	_slam_burst_particles.initial_velocity_max = 175.0
	_slam_burst_particles.scale_amount_min = 2.5
	_slam_burst_particles.scale_amount_max = 5.0
	_slam_burst_particles.color = Color(0.0, 0.96, 0.86, 1.0)
	_slam_burst_particles.z_index = 11
	add_child(_slam_burst_particles)

	_attack_layer = Node2D.new()
	_attack_layer.name = "LeviathanAttacks"
	_attack_layer.z_index = 10
	add_child(_attack_layer)


func _set_state_texture(state_name: String) -> void:
	if not is_instance_valid(_body_sprite):
		return
	match state_name:
		"attack":
			if _tex_attack:
				_body_sprite.texture = _tex_attack
		"hurt":
			if _tex_hurt:
				_body_sprite.texture = _tex_hurt
		"defeated":
			if _tex_defeated:
				_body_sprite.texture = _tex_defeated
		_:
			if _tex_idle:
				_body_sprite.texture = _tex_idle


func clear_attacks() -> void:
	for c in _attack_layer.get_children():
		c.queue_free()
	is_attacking = false
	if is_instance_valid(_body_sprite):
		_body_sprite.rotation = 0.0
		_body_sprite.modulate = Color.WHITE
		_body_sprite.scale = Vector2(1.06, 1.06)
	if not is_defeated:
		_set_state_texture("idle")


func _process(delta: float) -> void:
	if is_defeated:
		return
	_t += delta
	var sway_x := sin(_t * 1.4) * 8.0
	var bob_y := sin(_t * 2.5) * 6.5
	if _body_sprite and not is_attacking:
		_body_sprite.position = _body_rest + Vector2(sway_x, bob_y)
		if is_instance_valid(track_target):
			_body_sprite.flip_h = track_target.global_position.x < global_position.x

	if is_active and not is_attacking and not GameState.active_quiz_open and not GameState.active_dialogue_open:
		_attack_timer -= delta
		if _attack_timer <= 0.0:
			_attack_timer = 2.35
			var mode := _attack_seq % 3
			_attack_seq += 1
			if mode == 0 and is_instance_valid(track_target):
				execute_cable_slam(track_target.global_position.x)
			elif mode == 1:
				execute_digital_wave()
			elif is_instance_valid(track_target):
				execute_cyber_barrage(track_target.global_position.x)


# ATTACK 1: TRUE GROUND HAND SLAM (Raises arms overhead -> visually lunges & SLAMS fist shock pillar straight onto target!)
func execute_cable_slam(target_world_x: float) -> void:
	if is_defeated or is_attacking:
		return
	is_attacking = true
	AudioManager.play_sfx("laser_warn", 0.04)

	var local_tx := clampf(target_world_x - global_position.x, -280.0, 280.0)
	if is_instance_valid(_body_sprite):
		_body_sprite.flip_h = local_tx < 0.0
	# Hands raised high ONLY means Ground Hand Slam!
	_set_state_texture("attack")

	var warn := ColorRect.new()
	warn.position = Vector2(local_tx - 32.0, 120.0)
	warn.size = Vector2(64.0, 10.0)
	warn.color = Color(1.0, 0.24, 0.35, 0.92)
	_attack_layer.add_child(warn)

	var guide := ColorRect.new()
	guide.position = Vector2(local_tx - 28.0, -40.0)
	guide.size = Vector2(56.0, 168.0)
	guide.color = Color(1.0, 0.2, 0.32, 0.18)
	_attack_layer.add_child(guide)

	var raise_tw := create_tween().set_parallel(true)
	raise_tw.tween_property(_body_sprite, "position", _body_rest + Vector2(local_tx * 0.25, -36.0), 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	raise_tw.tween_property(_body_sprite, "scale", Vector2(1.14, 1.14), 0.48)
	await get_tree().create_timer(0.98).timeout
	if not is_inside_tree() or not is_attacking:
		return

	warn.queue_free()
	guide.queue_free()

	# Smash downward directly toward target X!
	var slam_tw := create_tween().set_parallel(true)
	slam_tw.tween_property(_body_sprite, "position", _body_rest + Vector2(local_tx * 0.55, 34.0), 0.14).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	slam_tw.tween_property(_body_sprite, "scale", Vector2(1.22, 0.92), 0.14)
	slam_tw.tween_property(_body_sprite, "rotation", 0.14 if local_tx >= 0.0 else -0.14, 0.14)
	await slam_tw.finished
	if not is_inside_tree() or not is_attacking:
		return

	AudioManager.play_sfx("boss_slam", 0.0)
	if camera:
		camera.add_trauma(0.72)
	floor_slam_impact.emit(global_position.x + local_tx)

	# Electrified Cyberpunk Cable Impact Pillar (generated pixel-art sprite + burst sparks!)
	var impact_sp := Sprite2D.new()
	impact_sp.texture = _tex_vfx_pillar
	impact_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	impact_sp.position = Vector2(local_tx, 58.0)
	impact_sp.scale = Vector2(0.88, 0.96)
	impact_sp.z_index = 2
	_attack_layer.add_child(impact_sp)

	if is_instance_valid(_slam_burst_particles):
		_slam_burst_particles.position = Vector2(local_tx, 122.0)
		_slam_burst_particles.restart()
		_slam_burst_particles.emitting = true

	var hurt := _spawn_hurt_area(Vector2(local_tx, 96.0), Vector2(52.0, 56.0), "Cable Slam")
	var col_fade := create_tween().set_parallel(true)
	col_fade.tween_property(impact_sp, "scale", Vector2(1.06, 1.04), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	col_fade.tween_property(impact_sp, "modulate:a", 0.0, 0.34).set_delay(0.14)
	await get_tree().create_timer(0.28).timeout
	if is_instance_valid(hurt):
		hurt.queue_free()
	await get_tree().create_timer(0.22).timeout
	if is_instance_valid(impact_sp):
		impact_sp.queue_free()

	var rec := create_tween().set_parallel(true)
	rec.tween_property(_body_sprite, "position", _body_rest, 0.35)
	rec.tween_property(_body_sprite, "scale", Vector2(1.06, 1.06), 0.35)
	rec.tween_property(_body_sprite, "rotation", 0.0, 0.35)
	await rec.finished
	if not is_defeated:
		_set_state_texture("idle")
	is_attacking = false


# ATTACK 2: CHEST CORE DIGITAL WAVE (Does NOT raise arms! Leans forward & pulses core with ground track warning!)
func execute_digital_wave() -> void:
	if is_defeated or is_attacking:
		return
	is_attacking = true
	AudioManager.play_sfx("laser_warn", -0.05)
	_set_state_texture("idle")

	# Clear horizontal floor warning strips in RED so player immediately recognizes danger!
	var lane_l := ColorRect.new()
	lane_l.position = Vector2(-380.0, 124.0)
	lane_l.size = Vector2(340.0, 6.0)
	lane_l.color = Color(1.0, 0.18, 0.28, 0.72)
	_attack_layer.add_child(lane_l)

	var lane_r := ColorRect.new()
	lane_r.position = Vector2(40.0, 124.0)
	lane_r.size = Vector2(340.0, 6.0)
	lane_r.color = Color(1.0, 0.18, 0.28, 0.72)
	_attack_layer.add_child(lane_r)

	var glow_tw := create_tween().set_parallel(true)
	glow_tw.tween_property(_body_sprite, "modulate", Color(1.0, 0.45, 0.42, 1.0), 0.55)
	glow_tw.tween_property(_body_sprite, "position", _body_rest + Vector2(0.0, 14.0), 0.55)
	await get_tree().create_timer(0.82).timeout
	if not is_inside_tree() or not is_attacking:
		return

	if is_instance_valid(lane_l):
		lane_l.queue_free()
	if is_instance_valid(lane_r):
		lane_r.queue_free()

	AudioManager.play_sfx("laser_fire", 0.02)
	if camera:
		camera.add_trauma(0.55)

	var w_l := _make_wave_node(Vector2(-40.0, 130.0), -1.0)
	var w_r := _make_wave_node(Vector2(40.0, 130.0), 1.0)
	_attack_layer.add_child(w_l)
	_attack_layer.add_child(w_r)

	var move_tw := create_tween().set_parallel(true)
	move_tw.tween_property(w_l, "position:x", -420.0, 2.15)
	move_tw.tween_property(w_r, "position:x", 420.0, 2.15)
	move_tw.tween_property(_body_sprite, "modulate", Color.WHITE, 0.45)
	move_tw.tween_property(_body_sprite, "position", _body_rest, 0.45)
	await move_tw.finished

	if is_instance_valid(w_l):
		w_l.queue_free()
	if is_instance_valid(w_r):
		w_r.queue_free()
	is_attacking = false


# ATTACK 3: OVERHEAD DATA BOLT BARRAGE (Roars & drops 3 staggered vertical lightning strikes across arena!)
func execute_cyber_barrage(target_world_x: float) -> void:
	if is_defeated or is_attacking:
		return
	is_attacking = true
	AudioManager.play_sfx("alarm", 0.08)
	_set_state_texture("hurt") # Head thrown back roaring as overhead lightning charges!

	var base_tx := clampf(target_world_x - global_position.x, -210.0, 210.0)
	var offsets: Array[float] = [base_tx - 52.0, base_tx + 52.0]
	var warns: Array[ColorRect] = []
	for ox in offsets:
		var w := ColorRect.new()
		w.position = Vector2(ox - 16.0, -50.0)
		w.size = Vector2(32.0, 180.0)
		w.color = Color(1.0, 0.42, 0.24, 0.24)
		_attack_layer.add_child(w)
		warns.append(w)

	await get_tree().create_timer(0.95).timeout
	if not is_inside_tree() or not is_attacking:
		return

	for i in offsets.size():
		if not is_inside_tree() or not is_attacking:
			return
		var ox := offsets[i]
		if i < warns.size() and is_instance_valid(warns[i]):
			warns[i].queue_free()
		AudioManager.play_sfx("laser_fire", 0.08)
		if camera:
			camera.add_trauma(0.35)

		var bolt := Sprite2D.new()
		bolt.texture = _tex_vfx_pillar
		bolt.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bolt.flip_v = true
		bolt.position = Vector2(ox, 42.0)
		bolt.scale = Vector2(0.56, 1.18)
		bolt.modulate = Color(1.0, 0.48, 0.38, 0.96)
		_attack_layer.add_child(bolt)

		var hurt := _spawn_hurt_area(Vector2(ox, 88.0), Vector2(30.0, 84.0), "Data Bolt Barrage")
		var ft := create_tween()
		ft.tween_property(bolt, "modulate:a", 0.0, 0.24).set_delay(0.06)
		await get_tree().create_timer(0.22).timeout
		if is_instance_valid(hurt):
			hurt.queue_free()
		if is_instance_valid(bolt):
			bolt.queue_free()

	if not is_defeated:
		_set_state_texture("idle")
	is_attacking = false


func _make_wave_node(start_pos: Vector2, dir: float) -> Node2D:
	var n := Node2D.new()
	n.position = start_pos
	var wave_sp := Sprite2D.new()
	wave_sp.texture = _tex_vfx_wave
	wave_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	wave_sp.flip_h = (dir < 0.0)
	wave_sp.position = Vector2(0.0, -18.0)
	wave_sp.scale = Vector2(0.76, 0.72)
	n.add_child(wave_sp)

	var area := Area2D.new()
	area.collision_layer = 4
	area.collision_mask = 1
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(24.0, 22.0)
	col.shape = sh
	col.position = Vector2(0.0, -11.0)
	area.add_child(col)
	n.add_child(area)
	area.body_entered.connect(_on_attack_hit.bind("Digital Energy Wave"))
	return n


# WRONG QUIZ ANSWER REACTION: Monster recoils in HURT state & fires an angry surge across the hall!
func trigger_unstable_surge() -> void:
	if is_defeated:
		return
	AudioManager.play_sfx("alarm", 0.08)
	AudioManager.play_sfx("boss_slam", 0.02)
	if camera:
		camera.add_trauma(0.65)
	_set_state_texture("hurt")
	var rage := create_tween().set_parallel(true)
	rage.tween_property(_body_sprite, "modulate", Color(1.0, 0.35, 0.45, 1.0), 0.14)
	rage.tween_property(_body_sprite, "position", _body_rest + Vector2(0.0, -14.0), 0.14)
	await rage.finished
	if not is_inside_tree() or is_defeated:
		return

	var w_l := _make_wave_node(Vector2(-35.0, 130.0), -1.0)
	var w_r := _make_wave_node(Vector2(35.0, 130.0), 1.0)
	_attack_layer.add_child(w_l)
	_attack_layer.add_child(w_r)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(w_l, "position:x", -380.0, 0.95)
	tw.tween_property(w_r, "position:x", 380.0, 0.95)
	tw.tween_property(_body_sprite, "modulate", Color.WHITE, 0.4)
	tw.tween_property(_body_sprite, "position", _body_rest, 0.4)
	await tw.finished
	if is_instance_valid(w_l):
		w_l.queue_free()
	if is_instance_valid(w_r):
		w_r.queue_free()
	if not is_defeated and not is_attacking:
		_set_state_texture("idle")


# CLIMACTIC DEFEAT (Q6 CORRECT): Monster switches to DEFEATED state & dissolves into shimmering digital particles!
func dissolve_into_particles() -> void:
	is_defeated = true
	is_active = false
	clear_attacks()
	_set_state_texture("defeated")
	_aura_particles.emitting = false
	_dissolve_particles.emitting = true
	AudioManager.play_sfx("boss_hit", 0.0)
	if camera:
		camera.add_trauma(0.85)

	# Glitch flicker cyan -> dissolve upward into clean digital particles!
	for _k in 4:
		modulate = Color(0.2, 1.0, 0.9, 1.0)
		position.x += 6.0
		await get_tree().create_timer(0.08).timeout
		if not is_inside_tree():
			return
		modulate = Color(1.0, 0.4, 0.55, 0.85)
		position.x -= 6.0
		await get_tree().create_timer(0.08).timeout
		if not is_inside_tree():
			return

	var fade_tw := create_tween().set_parallel(true)
	fade_tw.tween_property(_body_sprite, "modulate", Color(0.0, 1.0, 0.88, 0.0), 1.15)
	fade_tw.tween_property(_body_sprite, "position:y", _body_rest.y - 24.0, 1.15)
	fade_tw.tween_property(_body_sprite, "scale", Vector2(1.24, 0.72), 1.15).set_trans(Tween.TRANS_QUAD)
	await fade_tw.finished
	if not is_inside_tree():
		return
	_dissolve_particles.emitting = false
	visible = false


func _spawn_hurt_area(local_center: Vector2, sz: Vector2, attack_name: String) -> Area2D:
	var area := Area2D.new()
	area.collision_layer = 4
	area.collision_mask = 1
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = sz
	col.shape = sh
	col.position = local_center
	area.add_child(col)
	_attack_layer.add_child(area)
	area.body_entered.connect(_on_attack_hit.bind(attack_name))
	return area


func _on_attack_hit(body: Node2D, attack_name: String) -> void:
	if GameState.active_quiz_open or is_defeated:
		return
	if body.is_in_group("player"):
		player_hit.emit(attack_name)
