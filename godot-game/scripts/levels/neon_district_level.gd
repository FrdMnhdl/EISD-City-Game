class_name NeonDistrictLevel
extends Node2D

signal area_completed()

const PLAYER_SCENE := preload("res://scenes/characters/player.tscn")
const HOUND_SCENE := preload("res://scenes/characters/corrupted_hound.tscn")

const ACT1_QUIZ_ID := "neon_q01"
const ACT2_QUIZ_ID := "neon_q02"
const ACT3_QUIZ_ID := "neon_q03"
const CHASE_TIMER_SECONDS := 20.0
const EXPLORE_TIMER_SECONDS := 20.0

const GROUND_Y := 312.0
const BRIDGE_Y := 304.0
const PLAYER_CHASE_X := 205.0
const HOUND_SAFE_X := 26.0
const HOUND_CATCH_X := 178.0
const BRIDGE_WORLD_WIDTH := 2280.0
const CHASM_FALL_Y := 386.0

var camera: CameraRig
var hud: HudController
var dialogue_ui: DialogueUI
var quiz_ui: QuizUI

# Current Act: 1 = Hound Chase, 2 = Broken Bridge, 3 = Control Center Locked Door & Elevator
var _current_act: int = 1

# Shared Actors & Overlay
var _player: PlayerController
var _hound: CorruptedHound
var _power_flash: ColorRect
var _rain_particles: CPUParticles2D

# Act 1 (Street Chase + Collapsing Building Crushes Hound)
var _act1_root: Node2D
var _sky_sprites: Array[Sprite2D] = []
var _mid_sprites: Array[Sprite2D] = []
var _ground_strip: Node2D
var _street_props: Array[Node2D] = []
var _collapse_building: Node2D
var _rubble_pile: Node2D
var _collapse_debris: CPUParticles2D
var _collapse_dust: CPUParticles2D

var _scroll_sky: float = 0.0
var _scroll_mid: float = 0.0
var _scroll_ground: float = 0.0
var _scroll_speed: float = 185.0
var _chase_distance: float = 100.0
var _chase_active: bool = false
var _quiz1_running: bool = false
var _capture_in_progress: bool = false
var _wrong_penalty_offset: float = 0.0

# Act 2 & Act 3 Connected World (Broken Bridge -> Control Center Locked Door -> Elevator)
var _explore_root: Node2D
var _collapsing_slabs: Array[Dictionary] = []
var _electric_cables: Array[Dictionary] = []
var _moving_platform: AnimatableBody2D
var _moving_plat_origin_x: float = 702.0
var _moving_plat_range: float = 64.0
var _repair_bridge_segments: Array[Dictionary] = []
var _term2_node: Node2D
var _term2_sprite: Sprite2D
var _term2_sparks: CPUParticles2D
var _act2_solved: bool = false
var _act2_checkpoint_x: float = 76.0
var _handling_respawn: bool = false

# Act 3 (Control Center Entrance: Steel Door, Flashing Red Lights, Sparking Error Terminal, Elevator!)
var _act3_intro_played: bool = false
var _act3_solved: bool = false
var _control_beacons: Array[ColorRect] = []
var _control_alarm_tint: ColorRect
var _term3_node: Node2D
var _term3_sprite: Sprite2D
var _term3_error_label: Label
var _term3_sparks: CPUParticles2D
var _steel_door_body: StaticBody2D
var _steel_door_left: Sprite2D
var _steel_door_right: Sprite2D
var _shaft_floor_body: StaticBody2D
var _control_elevator: Node2D
var _control_elev_door: Control
var _control_elev_door_left: TextureRect
var _control_elev_door_right: TextureRect
var _control_elev_glow: ColorRect
var _alarm_beep_timer: float = 1.4
var _fade_layer: CanvasLayer
var _death_fade_rect: ColorRect

var _objective_arrow: Polygon2D
var _active_target_pos: Vector2 = Vector2.ZERO
var _anim_t: float = 0.0
var _transitioning: bool = false


func setup(p_cam: CameraRig, p_hud: HudController, p_dialogue: DialogueUI, p_quiz: QuizUI) -> void:
	camera = p_cam
	hud = p_hud
	dialogue_ui = p_dialogue
	quiz_ui = p_quiz


func _ready() -> void:
	GameState.reset_lives()
	_build_shared_overlays()
	_build_act1_chase_world()
	_spawn_act1_actors()

	if camera:
		camera.lock_to_fixed_position = true
		camera.fixed_position = Vector2(320.0, 180.0)
		camera.zoom = Vector2(2.0, 2.0)

	if hud:
		hud.touch_left_changed.connect(_on_touch_left)
		hud.touch_right_changed.connect(_on_touch_right)
		hud.touch_jump_changed.connect(_on_touch_jump)
		hud.set_gameplay_controls_allowed(false)
		hud.set_chase_meter_visible(true)
		hud.set_objective("LARI DARI CORRUPTED HOUND!")
		hud.update_chase_distance(_chase_distance)

	if quiz_ui:
		quiz_ui.answer_correct.connect(_on_quiz_correct)
		quiz_ui.answer_wrong.connect(_on_quiz_wrong)
		quiz_ui.quiz_timed_out.connect(_on_quiz_timeout)

	GameState.set_area("neon_district", "Neon District")
	AudioManager.play_bgm("neon_chase", 0.8)
	call_deferred("_begin_act1_chase")


func _exit_tree() -> void:
	if hud:
		if hud.touch_left_changed.is_connected(_on_touch_left):
			hud.touch_left_changed.disconnect(_on_touch_left)
		if hud.touch_right_changed.is_connected(_on_touch_right):
			hud.touch_right_changed.disconnect(_on_touch_right)
		if hud.touch_jump_changed.is_connected(_on_touch_jump):
			hud.touch_jump_changed.disconnect(_on_touch_jump)
		hud.set_chase_meter_visible(false)
	if quiz_ui:
		if quiz_ui.answer_correct.is_connected(_on_quiz_correct):
			quiz_ui.answer_correct.disconnect(_on_quiz_correct)
		if quiz_ui.answer_wrong.is_connected(_on_quiz_wrong):
			quiz_ui.answer_wrong.disconnect(_on_quiz_wrong)
		if quiz_ui.quiz_timed_out.is_connected(_on_quiz_timeout):
			quiz_ui.quiz_timed_out.disconnect(_on_quiz_timeout)


func _on_touch_left(p: bool) -> void:
	if is_instance_valid(_player) and _current_act >= 2:
		_player.set_virtual_left(p)


func _on_touch_right(p: bool) -> void:
	if is_instance_valid(_player) and _current_act >= 2:
		_player.set_virtual_right(p)


func _on_touch_jump(p: bool) -> void:
	if is_instance_valid(_player) and _current_act >= 2:
		_player.set_virtual_jump(p)


func _build_shared_overlays() -> void:
	_rain_particles = CPUParticles2D.new()
	_rain_particles.position = Vector2(360.0, -24.0)
	_rain_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_rain_particles.emission_rect_extents = Vector2(1400.0, 4.0)
	_rain_particles.amount = 45
	_rain_particles.lifetime = 0.85
	_rain_particles.direction = Vector2(-0.35, 1.0)
	_rain_particles.spread = 3.0
	_rain_particles.gravity = Vector2.ZERO
	_rain_particles.initial_velocity_min = 380.0
	_rain_particles.initial_velocity_max = 480.0
	_rain_particles.scale_amount_min = 1.2
	_rain_particles.scale_amount_max = 2.0
	_rain_particles.color = Color(0.35, 0.92, 0.85, 0.34)
	_rain_particles.z_index = 15
	add_child(_rain_particles)

	_power_flash = ColorRect.new()
	_power_flash.position = Vector2(-640.0, -180.0)
	_power_flash.size = Vector2(3600.0, 760.0)
	_power_flash.color = Color(0.0, 0.94, 0.78, 0.0)
	_power_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_power_flash.z_index = 19
	add_child(_power_flash)

	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 30
	add_child(_fade_layer)

	_death_fade_rect = ColorRect.new()
	_death_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_death_fade_rect.color = Color(0.02, 0.03, 0.06, 0.0)
	_death_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_layer.add_child(_death_fade_rect)


# ==============================================================================
# ACT 1: STREET CHASE WITH CORRUPTED HOUND -> QUIZ 1 -> BUILDING CRUSHES HOUND!
# ==============================================================================
func _build_act1_chase_world() -> void:
	_act1_root = Node2D.new()
	_act1_root.name = "Act1ChaseWorld"
	add_child(_act1_root)

	var sky_tex := load("res://assets/environments/neon_bg_sky.png") as Texture2D
	for i in range(-1, 4):
		var sp := Sprite2D.new()
		sp.texture = sky_tex
		sp.centered = false
		sp.flip_h = (posmod(i, 2) == 1)
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.position = Vector2(i * 640.0, 0.0)
		sp.modulate = Color(0.50, 0.54, 0.68, 1.0)
		sp.z_index = -30
		_act1_root.add_child(sp)
		_sky_sprites.append(sp)

	var mid_tex := load("res://assets/environments/neon_bg_mid.png") as Texture2D
	for i in range(-1, 4):
		var sp := Sprite2D.new()
		sp.texture = mid_tex
		sp.centered = false
		sp.flip_h = (posmod(i, 2) == 1)
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.position = Vector2(i * 640.0, 4.0)
		sp.modulate = Color(0.46, 0.50, 0.64, 0.88)
		sp.z_index = -20
		_act1_root.add_child(sp)
		_mid_sprites.append(sp)

	var lower_fill := ColorRect.new()
	lower_fill.position = Vector2(-640.0, 344.0)
	lower_fill.size = Vector2(2560.0, 360.0)
	lower_fill.color = Color(0.04, 0.06, 0.1, 1.0)
	lower_fill.z_index = -6
	_act1_root.add_child(lower_fill)

	var tile_tex := load("res://assets/tiles/neon_tileset.png") as Texture2D
	_ground_strip = Node2D.new()
	_ground_strip.z_index = -5
	_act1_root.add_child(_ground_strip)

	for i in range(-12, 48):
		var sp := Sprite2D.new()
		sp.texture = tile_tex
		sp.region_enabled = true
		var tile_col := 1 if (posmod(i, 6) == 0) else 0
		sp.region_rect = Rect2(tile_col * 32, 0, 32, 32)
		sp.centered = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.position = Vector2(i * 32.0, GROUND_Y)
		_ground_strip.add_child(sp)

		var sub := Sprite2D.new()
		sub.texture = tile_tex
		sub.region_enabled = true
		sub.region_rect = Rect2(64, 0, 32, 32)
		sub.centered = false
		sub.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sub.position = Vector2(0.0, 32.0)
		sp.add_child(sub)

	for i in 6:
		var post := Node2D.new()
		post.position = Vector2(i * 220.0 - 120.0, GROUND_Y)
		post.z_index = -3
		var pole := ColorRect.new()
		pole.position = Vector2(-2.0, -84.0)
		pole.size = Vector2(4.0, 84.0)
		pole.color = Color(0.14, 0.19, 0.28, 0.95)
		post.add_child(pole)
		var lamp_arm := ColorRect.new()
		lamp_arm.position = Vector2(-2.0, -84.0)
		lamp_arm.size = Vector2(18.0, 3.0)
		lamp_arm.color = Color(0.2, 0.27, 0.38, 0.95)
		post.add_child(lamp_arm)
		var glow := ColorRect.new()
		glow.position = Vector2(8.0, -81.0)
		glow.size = Vector2(8.0, 3.0)
		glow.color = Color(0.0, 0.94, 0.78, 0.9) if (i % 2 == 0) else Color(1.0, 0.2, 0.55, 0.85)
		post.add_child(glow)
		_act1_root.add_child(post)
		_street_props.append(post)

	_add_solid_rect(_act1_root, Vector2(320.0, GROUND_Y + 24.0), Vector2(1800.0, 48.0))

	# Collapsing Cyberpunk Building + Falling Concrete Rubble Pile (generated pixel-art!)
	_collapse_building = Node2D.new()
	_collapse_building.position = Vector2(96.0, GROUND_Y)
	_collapse_building.z_index = 8
	_collapse_building.visible = false
	_act1_root.add_child(_collapse_building)

	var b_sp := Sprite2D.new()
	b_sp.texture = load("res://assets/sprites/collapse_building.png") as Texture2D
	b_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b_sp.position = Vector2(0.0, -124.0)
	_collapse_building.add_child(b_sp)

	_rubble_pile = Node2D.new()
	_rubble_pile.position = Vector2(80.0, GROUND_Y)
	_rubble_pile.z_index = 9
	_rubble_pile.visible = false
	_act1_root.add_child(_rubble_pile)

	var r_sp := Sprite2D.new()
	r_sp.texture = load("res://assets/sprites/rubble_pile.png") as Texture2D
	r_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r_sp.position = Vector2(0.0, -40.0)
	_rubble_pile.add_child(r_sp)

	_collapse_debris = CPUParticles2D.new()
	_collapse_debris.position = Vector2(96.0, 20.0)
	_collapse_debris.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_collapse_debris.emission_rect_extents = Vector2(80.0, 12.0)
	_collapse_debris.emitting = false
	_collapse_debris.amount = 24
	_collapse_debris.lifetime = 1.15
	_collapse_debris.direction = Vector2(0.1, 1.0)
	_collapse_debris.spread = 32.0
	_collapse_debris.gravity = Vector2(0, 420)
	_collapse_debris.initial_velocity_min = 120.0
	_collapse_debris.initial_velocity_max = 260.0
	_collapse_debris.scale_amount_min = 3.0
	_collapse_debris.scale_amount_max = 6.5
	_collapse_debris.color = Color(0.45, 0.5, 0.6, 0.95)
	_collapse_debris.z_index = 11
	_act1_root.add_child(_collapse_debris)

	_collapse_dust = CPUParticles2D.new()
	_collapse_dust.position = Vector2(96.0, GROUND_Y - 12.0)
	_collapse_dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_collapse_dust.emission_rect_extents = Vector2(72.0, 8.0)
	_collapse_dust.emitting = false
	_collapse_dust.one_shot = true
	_collapse_dust.explosiveness = 0.85
	_collapse_dust.amount = 26
	_collapse_dust.lifetime = 1.3
	_collapse_dust.direction = Vector2(0, -1)
	_collapse_dust.spread = 85.0
	_collapse_dust.gravity = Vector2(0, 90)
	_collapse_dust.initial_velocity_min = 45.0
	_collapse_dust.initial_velocity_max = 155.0
	_collapse_dust.scale_amount_min = 4.0
	_collapse_dust.scale_amount_max = 8.5
	_collapse_dust.color = Color(0.75, 0.65, 0.58, 0.72)
	_collapse_dust.z_index = 12
	_act1_root.add_child(_collapse_dust)


func _spawn_act1_actors() -> void:
	_player = PLAYER_SCENE.instantiate() as PlayerController
	_player.position = Vector2(PLAYER_CHASE_X, GROUND_Y)
	_player.auto_run_mode = true
	_player.auto_run_speed = 0.0
	_player.allow_jump = false
	_player.z_index = 6
	add_child(_player)

	_hound = HOUND_SCENE.instantiate() as CorruptedHound
	_hound.position = Vector2(HOUND_SAFE_X, GROUND_Y)
	_hound.z_index = 7
	_act1_root.add_child(_hound)


func _begin_act1_chase() -> void:
	_current_act = 1
	_chase_distance = 100.0
	_wrong_penalty_offset = 0.0
	_chase_active = false
	_quiz1_running = false
	_capture_in_progress = false
	_scroll_speed = 185.0
	GameState.current_checkpoint = ACT1_QUIZ_ID

	_player.position = Vector2(PLAYER_CHASE_X, GROUND_Y)
	_player.auto_run_mode = true
	_player.controls_locked = false
	_hound.visible = true
	_hound.position = Vector2(HOUND_SAFE_X, GROUND_Y)
	_hound.play_run(1.05)

	if hud:
		hud.set_gameplay_controls_allowed(false)
		hud.set_chase_meter_visible(true)
		hud.set_objective("KABUR DARI CORRUPTED HOUND DI JALANAN KOTA!")
		hud.update_chase_distance(_chase_distance)

	await get_tree().create_timer(1.1).timeout
	if not is_inside_tree() or _transitioning:
		return

	_chase_active = true
	_quiz1_running = true
	if quiz_ui:
		quiz_ui.open_quiz(ACT1_QUIZ_ID, CHASE_TIMER_SECONDS, false)


func _run_act1_building_crush_sequence() -> void:
	_quiz1_running = false
	_chase_active = false
	if hud:
		hud.set_chase_meter_visible(false)
		hud.set_objective("BANGUNAN RUNTUH MENIMPA CORRUPTED HOUND!")

	# Dramatic Zoom-Out to capture the collapsing building crushing Corrupted Hound!
	if camera:
		camera.tween_focus(Vector2(290.0, 174.0), Vector2(1.82, 1.82), 0.55)
		camera.add_trauma(0.85)
	AudioManager.play_sfx("boss_slam", -0.05)
	_flash_screen(Color(1.0, 0.52, 0.16, 0.34))

	# Player sprints safely forward while collapsing building drops straight onto Corrupted Hound!
	var hound_x: float = clampf(_hound.position.x, 48.0, 145.0)
	_collapse_building.position = Vector2(hound_x, GROUND_Y - 190.0)
	_collapse_building.rotation = -0.14
	_collapse_building.visible = true
	_collapse_debris.position = Vector2(hound_x, 20.0)
	_collapse_debris.emitting = true
	_rubble_pile.position = Vector2(hound_x, GROUND_Y)
	_collapse_dust.position = Vector2(hound_x, GROUND_Y - 12.0)

	var surge_tw := create_tween().set_parallel(true)
	surge_tw.tween_property(_player, "position:x", PLAYER_CHASE_X + 125.0, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	surge_tw.tween_property(_collapse_building, "position:y", GROUND_Y + 85.0, 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	surge_tw.tween_property(_collapse_building, "rotation", 0.36, 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await surge_tw.finished
	if not is_inside_tree():
		return

	# IMPACT: Rubble buries Corrupted Hound permanently!
	AudioManager.play_sfx("boss_slam", 0.04)
	AudioManager.play_sfx("capture", -0.1)
	if camera:
		camera.add_trauma(0.9)
	_hound.visible = false
	_rubble_pile.visible = true
	_collapse_dust.restart()
	_collapse_dust.emitting = true
	_flash_screen(Color(1.0, 0.75, 0.45, 0.35))

	# Smoothly brake road to a stop & fade out dust
	var brake_tw := create_tween()
	brake_tw.tween_property(self, "_scroll_speed", 0.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await brake_tw.finished
	if not is_inside_tree():
		return
	_collapse_debris.emitting = false
	_player.auto_run_mode = false
	_player.controls_locked = true

	await get_tree().create_timer(0.45).timeout
	if not is_inside_tree():
		return

	# EXACT DIALOGUE REQUESTED FOR PROFESSOR ARIA AFTER QUIZ 1:
	if dialogue_ui:
		dialogue_ui.start_dialogue([
			{
				"speaker": "professor",
				"mood": "happy",
				"text": "Kamu berhasil lolos! Tapi gangguan sistem masih menyebar. Kita harus mencapai pusat kendali kota!",
			},
			{
				"speaker": "player",
				"mood": "determined",
				"text": "Baik, Profesor Aria! Aku lanjut menyeberangi jembatan kota sekarang!",
			},
		])
		await dialogue_ui.dialogue_finished
	if not is_inside_tree():
		return

	_enter_act2_and_act3_world()


# ==============================================================================
# ACT 2 (BROKEN BRIDGE -> QUIZ 2) & ACT 3 (CONTROL CENTER DOOR -> QUIZ 3 -> ELEVATOR)
# ==============================================================================
func _enter_act2_and_act3_world() -> void:
	_current_act = 2
	GameState.current_checkpoint = ACT2_QUIZ_ID
	GameState.reset_lives()

	# Cleanly swap Act 1 street runner into the continuous Act 2 + Act 3 platformer world!
	if is_instance_valid(_act1_root):
		_act1_root.queue_free()
		_act1_root = null
	_sky_sprites.clear()
	_mid_sprites.clear()
	_street_props.clear()

	_build_act2_and_act3_world()

	_player.position = Vector2(76.0, BRIDGE_Y)
	_player.velocity = Vector2.ZERO
	_player.auto_run_mode = false
	_player.allow_jump = true
	_player.controls_locked = false
	_player.reset_virtual_inputs()

	if camera:
		camera.lock_to_fixed_position = false
		camera.follow_target = _player
		camera.follow_offset = Vector2(54.0, -56.0)
		camera.limit_left = 0
		camera.limit_right = int(BRIDGE_WORLD_WIDTH)
		camera.limit_top = -20
		camera.limit_bottom = 372
		camera.tween_zoom(Vector2(2.0, 2.0), 0.55)

	AudioManager.play_bgm("neon_chase", 0.6)
	if hud:
		hud.set_gameplay_controls_allowed(true)
		hud.set_objective("LEWATI JEMBATAN RUSAK MENUJU TERMINAL PERBAIKAN")


func _build_act2_and_act3_world() -> void:
	_explore_root = Node2D.new()
	_explore_root.name = "Act2And3BridgeWorld"
	add_child(_explore_root)

	# Mirrored-seamless cyberpunk night skyline spanning full 2280px bridge + control center!
	var sky_tex := load("res://assets/environments/neon_bg_sky.png") as Texture2D
	var mid_tex := load("res://assets/environments/neon_bg_mid.png") as Texture2D
	for i in range(-1, 5):
		var s := Sprite2D.new()
		s.texture = sky_tex
		s.centered = false
		s.flip_h = (posmod(i, 2) == 1)
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.position = Vector2(i * 640.0, 0.0)
		s.modulate = Color(0.50, 0.54, 0.68, 1.0)
		s.z_index = -30
		_explore_root.add_child(s)

		var m := Sprite2D.new()
		m.texture = mid_tex
		m.centered = false
		m.flip_h = (posmod(i, 2) == 1)
		m.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		m.position = Vector2(i * 640.0, 24.0)
		m.modulate = Color(0.46, 0.50, 0.64, 0.88)
		m.z_index = -20
		_explore_root.add_child(m)

	# Dark city chasm below the suspended sky-bridge
	var abyss := ColorRect.new()
	abyss.position = Vector2(-320.0, BRIDGE_Y + 34.0)
	abyss.size = Vector2(BRIDGE_WORLD_WIDTH + 640.0, 260.0)
	abyss.color = Color(0.02, 0.03, 0.07, 0.86)
	abyss.z_index = -12
	_explore_root.add_child(abyss)

	# Outer world bounds
	_add_solid_rect(_explore_root, Vector2(-16.0, 180.0), Vector2(32.0, 440.0))
	_add_solid_rect(_explore_root, Vector2(BRIDGE_WORLD_WIDTH + 16.0, 180.0), Vector2(32.0, 440.0))

	# --- ACT 2: BROKEN SKY-BRIDGE (x = 0..1500) ---
	# 1) Starting Bridge Deck (x = 0..244)
	_build_bridge_deck(_explore_root, Vector2(0.0, BRIDGE_Y), 244.0, false)

	# 2) Collapsing Bridge Slab 1 (x = 286..370) over chasm!
	_spawn_collapsing_slab(Vector2(286.0, BRIDGE_Y), 84.0)

	# 3) Middle Pillar Bridge Deck (x = 412..582) with Sparking Electric Cable 1!
	_build_bridge_deck(_explore_root, Vector2(412.0, BRIDGE_Y), 170.0, false)
	_spawn_electric_cable(Vector2(498.0, BRIDGE_Y), 0.0)

	# 4) Moving Maintenance Platform gliding horizontally across broken gap (x = 638..766)!
	_spawn_moving_platform(Vector2(_moving_plat_origin_x, BRIDGE_Y - 6.0), 86.0)

	# 5) East Bridge Deck (x = 816..936) with Sparking Electric Cable 2!
	_build_bridge_deck(_explore_root, Vector2(816.0, BRIDGE_Y), 120.0, false)
	_spawn_electric_cable(Vector2(876.0, BRIDGE_Y), 1.35)

	# 6) Collapsing Bridge Slab 2 (x = 976..1056)
	_spawn_collapsing_slab(Vector2(976.0, BRIDGE_Y), 80.0)

	# 7) Terminal 2 Deck (x = 1096..1246)
	_build_bridge_deck(_explore_root, Vector2(1096.0, BRIDGE_Y), 150.0, false)
	_build_terminal_2(Vector2(1178.0, BRIDGE_Y))

	# 8) Massive Broken Holographic Energy Bridge Span (x = 1274..1548) — separated by 38px chasm gaps so player MUST jump!
	for i in 3:
		_spawn_repairable_bridge_segment(Vector2(1274.0 + i * 104.0, BRIDGE_Y), 66.0)

	# --- ACT 3: GEDUNG PUSAT KENDALI KOTA (x = 1584..2280, with open elevator shaft at x = 1978..2076) ---
	_build_bridge_deck(_explore_root, Vector2(1584.0, BRIDGE_Y), 394.0, true)
	_build_bridge_deck(_explore_root, Vector2(2076.0, BRIDGE_Y), 204.0, true)
	_shaft_floor_body = _add_solid_rect(_explore_root, Vector2(2027.0, BRIDGE_Y + 16.0), Vector2(98.0, 32.0))
	_build_act3_control_center(1584.0)

	# Objective Chevron Indicator
	_objective_arrow = Polygon2D.new()
	_objective_arrow.polygon = PackedVector2Array([
		Vector2(-7, -9), Vector2(7, -9), Vector2(0, 2)
	])
	_objective_arrow.color = Color(0.18, 1.0, 0.62, 0.96)
	_objective_arrow.z_index = 18
	_explore_root.add_child(_objective_arrow)
	_active_target_pos = Vector2(1178.0, BRIDGE_Y - 74.0)


func _build_bridge_deck(parent_node: Node2D, top_left: Vector2, width: float, is_control_plaza: bool) -> void:
	var holder := Node2D.new()
	holder.position = top_left
	holder.z_index = -3
	parent_node.add_child(holder)

	var tile_tex := load("res://assets/tiles/neon_tileset.png") as Texture2D
	var count := int(ceil(width / 32.0))
	for i in count:
		var seg_w := minf(32.0, width - i * 32.0)
		var sp := Sprite2D.new()
		sp.texture = tile_tex
		sp.region_enabled = true
		var tile_idx := 0 if (is_control_plaza or i % 3 != 1) else 1
		sp.region_rect = Rect2(tile_idx * 32, 0, seg_w, 32)
		sp.centered = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.position = Vector2(i * 32.0, 0.0)
		holder.add_child(sp)

		# Deep steel bridge girder column every 3 tiles
		if i % 3 == 0:
			var col_sp := Sprite2D.new()
			col_sp.texture = tile_tex
			col_sp.region_enabled = true
			col_sp.region_rect = Rect2(64, 0, 32, 32)
			col_sp.centered = false
			col_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			col_sp.position = Vector2(i * 32.0, 32.0)
			holder.add_child(col_sp)

	# Walkable top-edge cyan highlight for instant solid-ground readability
	var top_lip := ColorRect.new()
	top_lip.position = Vector2(0.0, 0.0)
	top_lip.size = Vector2(width, 2.5)
	top_lip.color = Color(0.32, 0.98, 1.0, 0.90)
	holder.add_child(top_lip)

	_add_solid_rect(parent_node, top_left + Vector2(width * 0.5, 16.0), Vector2(width, 32.0))


func _spawn_collapsing_slab(top_left: Vector2, width: float) -> void:
	var holder := Node2D.new()
	holder.position = top_left
	holder.z_index = -2
	_explore_root.add_child(holder)

	var visual := Node2D.new()
	holder.add_child(visual)

	var slab_tex := load("res://assets/sprites/bridge_slab_cracked.png") as Texture2D
	if slab_tex:
		var sp := Sprite2D.new()
		sp.texture = slab_tex
		sp.centered = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.scale = Vector2(width / 96.0, 1.0)
		sp.position = Vector2(0.0, -2.0)
		visual.add_child(sp)

	# Subtle crumbling pebble/dust trickle under crack signals fragile footing naturally
	var trickle := CPUParticles2D.new()
	trickle.position = Vector2(width * 0.5, 18.0)
	trickle.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	trickle.emission_rect_extents = Vector2(width * 0.22, 2.0)
	trickle.emitting = true
	trickle.amount = 4
	trickle.lifetime = 0.85
	trickle.direction = Vector2(0.0, 1.0)
	trickle.spread = 18.0
	trickle.gravity = Vector2(0.0, 160.0)
	trickle.initial_velocity_min = 6.0
	trickle.initial_velocity_max = 18.0
	trickle.scale_amount_min = 1.6
	trickle.scale_amount_max = 2.6
	trickle.color = Color(0.92, 0.72, 0.48, 0.65)
	visual.add_child(trickle)

	var dust := CPUParticles2D.new()
	dust.position = Vector2(width * 0.5, 16.0)
	dust.emitting = false
	dust.one_shot = true
	dust.explosiveness = 0.85
	dust.amount = 14
	dust.lifetime = 0.55
	dust.direction = Vector2(0, 1)
	dust.spread = 55.0
	dust.gravity = Vector2(0, 260)
	dust.initial_velocity_min = 24.0
	dust.initial_velocity_max = 75.0
	dust.scale_amount_min = 2.0
	dust.scale_amount_max = 3.5
	dust.color = Color(0.75, 0.62, 0.52, 0.85)
	holder.add_child(dust)

	var body := StaticBody2D.new()
	body.collision_layer = 2
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(width, 16.0)
	col.shape = sh
	col.position = Vector2(width * 0.5, 8.0)
	body.add_child(col)
	holder.add_child(body)

	var sensor := Area2D.new()
	sensor.collision_layer = 8
	sensor.collision_mask = 1
	var s_col := CollisionShape2D.new()
	var s_sh := RectangleShape2D.new()
	s_sh.size = Vector2(width - 6.0, 12.0)
	s_col.shape = s_sh
	s_col.position = Vector2(width * 0.5, -6.0)
	sensor.add_child(s_col)
	holder.add_child(sensor)

	var entry: Dictionary = {
		"holder": holder,
		"visual": visual,
		"dust": dust,
		"col": col,
		"left_x": top_left.x,
		"width": width,
		"state": "solid", # solid -> shaking -> fallen
		"timer": 0.0,
	}
	_collapsing_slabs.append(entry)


func _on_collapsing_slab_stepped(body: Node2D, idx: int) -> void:
	if not body.is_in_group("player") or _act2_solved or GameState.active_quiz_open:
		return
	var entry: Dictionary = _collapsing_slabs[idx]
	if str(entry["state"]) != "solid":
		return
	entry["state"] = "shaking"
	entry["timer"] = 0.78
	AudioManager.play_sfx("boss_slam", 0.14)


func _spawn_electric_cable(floor_pos: Vector2, phase: float) -> void:
	var holder := Node2D.new()
	holder.position = floor_pos
	holder.z_index = 4
	_explore_root.add_child(holder)

	# Severed overhead heavy industrial power conduits swaying above the deck
	var wire_a := Line2D.new()
	wire_a.width = 5.0
	wire_a.default_color = Color(0.12, 0.16, 0.24, 1.0)
	wire_a.points = PackedVector2Array([Vector2(-14.0, -148.0), Vector2(-5.0, -98.0), Vector2(2.0, -56.0)])
	holder.add_child(wire_a)

	var wire_b := Line2D.new()
	wire_b.width = 4.0
	wire_b.default_color = Color(0.18, 0.24, 0.34, 1.0)
	wire_b.points = PackedVector2Array([Vector2(14.0, -148.0), Vector2(7.0, -104.0), Vector2(-1.0, -60.0)])
	holder.add_child(wire_b)

	# Ground warning hazard pad + crimson-red electrical danger aura (distinct from cyan safe footing!)
	var warn_strip := ColorRect.new()
	warn_strip.position = Vector2(-22.0, -5.0)
	warn_strip.size = Vector2(44.0, 5.0)
	warn_strip.color = Color(1.0, 0.18, 0.30, 0.42)
	holder.add_child(warn_strip)

	var corona := ColorRect.new()
	corona.position = Vector2(-18.0, -58.0)
	corona.size = Vector2(36.0, 56.0)
	corona.color = Color(1.0, 0.16, 0.28, 0.0)
	holder.add_child(corona)

	var bolt_outer := Line2D.new()
	bolt_outer.width = 8.0
	bolt_outer.default_color = Color(1.0, 0.18, 0.30, 0.0)
	bolt_outer.points = PackedVector2Array([Vector2(2.0, -56.0), Vector2(-10.0, -38.0), Vector2(10.0, -20.0), Vector2(0.0, -2.0)])
	holder.add_child(bolt_outer)

	var bolt_core := Line2D.new()
	bolt_core.width = 3.0
	bolt_core.default_color = Color(1.0, 0.92, 0.85, 0.0)
	bolt_core.points = bolt_outer.points
	holder.add_child(bolt_core)

	var bolt_branch := Line2D.new()
	bolt_branch.width = 3.0
	bolt_branch.default_color = Color(1.0, 0.52, 0.16, 0.0)
	bolt_branch.points = PackedVector2Array([Vector2(-4.0, -40.0), Vector2(12.0, -26.0), Vector2(-8.0, -10.0), Vector2(6.0, -2.0)])
	holder.add_child(bolt_branch)

	var sparks := CPUParticles2D.new()
	sparks.position = Vector2(0.0, -10.0)
	sparks.emitting = false
	sparks.amount = 24
	sparks.lifetime = 0.42
	sparks.direction = Vector2(0.0, -1.0)
	sparks.spread = 85.0
	sparks.gravity = Vector2(0.0, 320.0)
	sparks.initial_velocity_min = 45.0
	sparks.initial_velocity_max = 135.0
	sparks.scale_amount_min = 2.0
	sparks.scale_amount_max = 3.8
	sparks.color = Color(1.0, 0.28, 0.34, 1.0)
	holder.add_child(sparks)

	var area := Area2D.new()
	area.collision_layer = 4
	area.collision_mask = 1
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(26.0, 50.0)
	col.shape = sh
	col.position = Vector2(0.0, -26.0)
	col.disabled = true
	area.add_child(col)
	holder.add_child(area)
	area.body_entered.connect(_on_electric_cable_hit)

	_electric_cables.append({
		"phase": phase,
		"warn": warn_strip,
		"corona": corona,
		"bolt": bolt_outer,
		"core": bolt_core,
		"branch": bolt_branch,
		"sparks": sparks,
		"col": col,
	})


func _on_electric_cable_hit(body: Node2D) -> void:
	if not body.is_in_group("player") or _act2_solved or GameState.active_quiz_open or _handling_respawn:
		return
	if _player.invulnerable_time > 0.0:
		return
	AudioManager.play_sfx("laser_fire", 0.08)
	if camera:
		camera.add_trauma(0.45)
	_player.play_hurt(Vector2(-90.0, -145.0), 0.42)
	_apply_player_damage()


func _spawn_moving_platform(center_pos: Vector2, width: float) -> void:
	_moving_platform = AnimatableBody2D.new()
	_moving_platform.collision_layer = 2
	_moving_platform.sync_to_physics = true
	_moving_platform.position = center_pos
	_moving_platform.z_index = -1
	_explore_root.add_child(_moving_platform)

	var plat_tex := load("res://assets/sprites/bridge_hover_platform.png") as Texture2D
	if plat_tex:
		var sp := Sprite2D.new()
		sp.texture = plat_tex
		sp.centered = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.scale = Vector2(width / 96.0, 1.0)
		sp.position = Vector2(-width * 0.5, -1.0)
		_moving_platform.add_child(sp)

	# Crisp cyan walkable surface lip + subtle hover thruster glow
	var top_lip := ColorRect.new()
	top_lip.position = Vector2(-width * 0.5, -1.0)
	top_lip.size = Vector2(width, 2.5)
	top_lip.color = Color(0.35, 0.98, 1.0, 0.96)
	_moving_platform.add_child(top_lip)
	for tx: float in [-width * 0.3, width * 0.3]:
		var thruster := ColorRect.new()
		thruster.position = Vector2(tx - 6.0, 13.0)
		thruster.size = Vector2(12.0, 4.0)
		thruster.color = Color(0.18, 0.94, 1.0, 0.62)
		_moving_platform.add_child(thruster)

	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(width, 14.0)
	col.shape = sh
	col.position = Vector2(0.0, 7.0)
	_moving_platform.add_child(col)


func _build_terminal_2(pos: Vector2) -> void:
	_term2_node = Node2D.new()
	_term2_node.position = pos
	_term2_node.z_index = 2
	_explore_root.add_child(_term2_node)

	var err_tex := load("res://assets/sprites/prop_terminal_error.png") as Texture2D
	_term2_sprite = Sprite2D.new()
	_term2_sprite.texture = err_tex if err_tex else (load("res://assets/sprites/prop_terminal.png") as Texture2D)
	_term2_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_term2_sprite.position = Vector2(0.0, -46.0)
	_term2_node.add_child(_term2_sprite)

	_term2_sparks = CPUParticles2D.new()
	_term2_sparks.position = Vector2(0.0, -36.0)
	_term2_sparks.emitting = false
	_term2_sparks.one_shot = true
	_term2_sparks.explosiveness = 0.85
	_term2_sparks.amount = 18
	_term2_sparks.lifetime = 0.45
	_term2_sparks.spread = 160.0
	_term2_sparks.gravity = Vector2(0, 260)
	_term2_sparks.initial_velocity_min = 40.0
	_term2_sparks.initial_velocity_max = 110.0
	_term2_sparks.color = Color(1.0, 0.25, 0.35, 1.0)
	_term2_node.add_child(_term2_sparks)

	var area := Area2D.new()
	area.collision_layer = 8
	area.collision_mask = 1
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(46.0, 72.0)
	col.shape = sh
	col.position = Vector2(0.0, -36.0)
	area.add_child(col)
	_term2_node.add_child(area)
	area.body_entered.connect(_on_term2_entered)


func _spawn_repairable_bridge_segment(top_left: Vector2, width: float) -> void:
	var holder := Node2D.new()
	holder.position = top_left
	holder.z_index = -1
	_explore_root.add_child(holder)

	var sp := Sprite2D.new()
	sp.texture = load("res://assets/sprites/bridge_holo_offline.png") as Texture2D
	sp.centered = false
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.scale = Vector2(width / 96.0, 1.0)
	sp.position = Vector2(0.0, -4.0)
	holder.add_child(sp)

	var body := StaticBody2D.new()
	body.collision_layer = 2
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(width, 16.0)
	col.shape = sh
	col.position = Vector2(width * 0.5, 8.0)
	col.disabled = true
	body.add_child(col)
	holder.add_child(body)

	_repair_bridge_segments.append({
		"sprite": sp,
		"col": col,
		"base_scale_x": width / 96.0,
	})


func _build_act3_control_center(plaza_start_x: float) -> void:
	var door_x := 2027.0

	# Interior Bunker Backing Wall + Detailed Pixel-Art Control Center Exterior Facade!
	var interior_wall := ColorRect.new()
	interior_wall.position = Vector2(1896.0, 0.0)
	interior_wall.size = Vector2(360.0, BRIDGE_Y)
	interior_wall.color = Color(0.04, 0.06, 0.1, 0.92)
	interior_wall.z_index = -11
	_explore_root.add_child(interior_wall)

	var facade_sp := Sprite2D.new()
	facade_sp.texture = load("res://assets/sprites/control_center_facade.png") as Texture2D
	facade_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	facade_sp.position = Vector2(door_x, BRIDGE_Y - 148.0)
	facade_sp.z_index = 3
	_explore_root.add_child(facade_sp)

	# Crimson Emergency Alarm Lighting Overlay over Control Center entrance
	_control_alarm_tint = ColorRect.new()
	_control_alarm_tint.position = Vector2(plaza_start_x, -60.0)
	_control_alarm_tint.size = Vector2(820.0, 420.0)
	_control_alarm_tint.color = Color(1.0, 0.12, 0.2, 0.08)
	_control_alarm_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_control_alarm_tint.z_index = 13
	_explore_root.add_child(_control_alarm_tint)

	# Two Flashing Red Security Beacons Flanking the Giant Steel Entrance Door!
	_control_beacons.clear()
	for bx: float in [door_x - 66.0, door_x + 52.0]:
		var lamp := ColorRect.new()
		lamp.position = Vector2(bx, BRIDGE_Y - 144.0)
		lamp.size = Vector2(14.0, 14.0)
		lamp.color = Color(1.0, 0.14, 0.24, 1.0)
		lamp.z_index = 10
		_explore_root.add_child(lamp)
		_control_beacons.append(lamp)

	# Sparking Error Terminal 3 next to the locked steel door!
	_term3_node = Node2D.new()
	_term3_node.position = Vector2(1855.0, BRIDGE_Y)
	_term3_node.z_index = 7
	_explore_root.add_child(_term3_node)

	var err_tex := load("res://assets/sprites/prop_terminal_error.png") as Texture2D
	_term3_sprite = Sprite2D.new()
	_term3_sprite.texture = err_tex if err_tex else (load("res://assets/sprites/prop_terminal.png") as Texture2D)
	_term3_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_term3_sprite.position = Vector2(0.0, -46.0)
	_term3_node.add_child(_term3_sprite)

	_term3_error_label = Label.new()
	_term3_error_label.text = "ERROR"
	_term3_error_label.position = Vector2(-24.0, -68.0)
	_term3_error_label.size = Vector2(48.0, 14.0)
	_term3_error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_term3_error_label.add_theme_font_size_override("font_size", 9)
	_term3_error_label.add_theme_color_override("font_color", Color(1.0, 0.28, 0.35))
	_term3_node.add_child(_term3_error_label)

	_term3_sparks = CPUParticles2D.new()
	_term3_sparks.position = Vector2(0.0, -34.0)
	_term3_sparks.emitting = true
	_term3_sparks.amount = 16
	_term3_sparks.lifetime = 0.5
	_term3_sparks.direction = Vector2(-0.5, -0.8)
	_term3_sparks.spread = 65.0
	_term3_sparks.gravity = Vector2(0, 290)
	_term3_sparks.initial_velocity_min = 35.0
	_term3_sparks.initial_velocity_max = 95.0
	_term3_sparks.color = Color(1.0, 0.72, 0.18, 0.95)
	_term3_node.add_child(_term3_sparks)

	var t3_area := Area2D.new()
	t3_area.collision_layer = 8
	t3_area.collision_mask = 1
	var t3_col := CollisionShape2D.new()
	var t3_sh := RectangleShape2D.new()
	t3_sh.size = Vector2(46.0, 72.0)
	t3_col.shape = t3_sh
	t3_col.position = Vector2(0.0, -36.0)
	t3_area.add_child(t3_col)
	_term3_node.add_child(t3_area)
	t3_area.body_entered.connect(_on_term3_entered)

	# Recessed Vertical Elevator Shaft + Steel Guide Rails behind the locked blast door!
	var shaft_back := ColorRect.new()
	shaft_back.position = Vector2(1978.0, -40.0)
	shaft_back.size = Vector2(98.0, BRIDGE_Y + 300.0)
	shaft_back.color = Color(0.03, 0.04, 0.08, 1.0)
	shaft_back.z_index = -4
	_explore_root.add_child(shaft_back)

	for rx: float in [1981.0, 2071.0]:
		var rail := ColorRect.new()
		rail.position = Vector2(rx, -40.0)
		rail.size = Vector2(4.0, BRIDGE_Y + 300.0)
		rail.color = Color(0.18, 0.24, 0.34, 0.95)
		rail.z_index = -3
		_explore_root.add_child(rail)

	# Access Elevator Cabin waiting directly behind the locked steel door!
	_control_elevator = Node2D.new()
	_control_elevator.position = Vector2(2027.0, BRIDGE_Y)
	_control_elevator.z_index = 1
	_explore_root.add_child(_control_elevator)

	_control_elev_glow = ColorRect.new()
	_control_elev_glow.position = Vector2(-46.0, -108.0)
	_control_elev_glow.size = Vector2(92.0, 106.0)
	_control_elev_glow.color = Color(0.0, 0.88, 0.78, 0.0)
	_control_elevator.add_child(_control_elev_glow)

	var elev_sp := Sprite2D.new()
	elev_sp.texture = load("res://assets/sprites/struct_elevator.png") as Texture2D
	elev_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	elev_sp.position = Vector2(0.0, -76.0)
	elev_sp.scale = Vector2(0.74, 0.78)
	_control_elevator.add_child(elev_sp)

	# Dual-leaf pixel-art metallic sliding elevator doors (z_as_relative=false z=5 -> closes cleanly IN FRONT of player z=4, behind bunker facade z=6!)
	_control_elev_door = Control.new()
	_control_elev_door.position = Vector2(-46.0, -108.0)
	_control_elev_door.size = Vector2(92.0, 108.0)
	_control_elev_door.clip_contents = true
	_control_elev_door.z_as_relative = false
	_control_elev_door.z_index = 5
	_control_elevator.add_child(_control_elev_door)

	_control_elev_door_left = TextureRect.new()
	_control_elev_door_left.texture = load("res://assets/sprites/elevator_door_left.png") as Texture2D
	_control_elev_door_left.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_control_elev_door_left.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_control_elev_door_left.position = Vector2(-46.0, 0.0)
	_control_elev_door_left.size = Vector2(46.0, 108.0)
	_control_elev_door.add_child(_control_elev_door_left)

	_control_elev_door_right = TextureRect.new()
	_control_elev_door_right.texture = load("res://assets/sprites/elevator_door_right.png") as Texture2D
	_control_elev_door_right.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_control_elev_door_right.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_control_elev_door_right.position = Vector2(92.0, 0.0)
	_control_elev_door_right.size = Vector2(46.0, 108.0)
	_control_elev_door.add_child(_control_elev_door_right)

	# Giant Dual-Leaf Armored Steel Blast Door (sits at z=3 behind facade z=6 so doors retract INTO bunker wall!)
	var door_holder := Node2D.new()
	door_holder.position = Vector2(door_x, BRIDGE_Y)
	_explore_root.add_child(door_holder)

	_steel_door_left = Sprite2D.new()
	_steel_door_left.texture = load("res://assets/sprites/struct_vault_left.png") as Texture2D
	_steel_door_left.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_steel_door_left.position = Vector2(-33.0, -66.0)
	_steel_door_left.z_index = 2
	door_holder.add_child(_steel_door_left)

	_steel_door_right = Sprite2D.new()
	_steel_door_right.texture = load("res://assets/sprites/struct_vault_right.png") as Texture2D
	_steel_door_right.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_steel_door_right.position = Vector2(33.0, -66.0)
	_steel_door_right.z_index = 2
	door_holder.add_child(_steel_door_right)

	_steel_door_body = _add_solid_rect(_explore_root, Vector2(door_x, BRIDGE_Y - 64.0), Vector2(46.0, 128.0))

	# Plaza intro trigger -> Professor Aria's exact line when arriving at locked Control Center door!
	var plaza_trigger := Area2D.new()
	plaza_trigger.collision_layer = 8
	plaza_trigger.collision_mask = 1
	var pt_col := CollisionShape2D.new()
	var pt_sh := RectangleShape2D.new()
	pt_sh.size = Vector2(80.0, 140.0)
	pt_col.shape = pt_sh
	pt_col.position = Vector2(1615.0, BRIDGE_Y - 70.0)
	plaza_trigger.add_child(pt_col)
	_explore_root.add_child(plaza_trigger)
	plaza_trigger.body_entered.connect(_on_act3_plaza_entered)


func _add_solid_rect(parent_node: Node2D, center: Vector2, sz: Vector2) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.collision_layer = 2
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = sz
	col.shape = sh
	col.position = center
	body.add_child(col)
	parent_node.add_child(body)
	return body


# ==============================================================================
# MAIN UPDATE LOOP
# ==============================================================================
func _process(delta: float) -> void:
	if _transitioning:
		return
	_anim_t += delta

	if _current_act == 1:
		_process_act1_chase(delta)
	else:
		_process_act2_and_act3(delta)


func _process_act1_chase(delta: float) -> void:
	_scroll_sky = fposmod(_scroll_sky + _scroll_speed * 0.22 * delta, 1280.0)
	_scroll_mid = fposmod(_scroll_mid + _scroll_speed * 0.55 * delta, 1280.0)
	_scroll_ground = fposmod(_scroll_ground + _scroll_speed * 1.0 * delta, 192.0)

	for i in _sky_sprites.size():
		_sky_sprites[i].position.x = roundf((i - 1) * 640.0 - _scroll_sky)
	for i in _mid_sprites.size():
		_mid_sprites[i].position.x = roundf((i - 1) * 640.0 - _scroll_mid)
	if is_instance_valid(_ground_strip):
		_ground_strip.position.x = roundf(-_scroll_ground)

	for p in _street_props:
		p.position.x -= _scroll_speed * delta
		if p.position.x < -360.0:
			p.position.x += 1320.0

	if _chase_active and _quiz1_running and not _capture_in_progress and quiz_ui:
		var time_ratio := clampf(quiz_ui.get_remaining_time() / CHASE_TIMER_SECONDS, 0.0, 1.0)
		var target_dist := clampf(time_ratio * 100.0 - _wrong_penalty_offset, 0.0, 100.0)
		_chase_distance = move_toward(_chase_distance, target_dist, delta * 55.0)
		_sync_hound_visual_position(delta)
		if hud:
			hud.update_chase_distance(_chase_distance)

		if _chase_distance <= 0.5 and quiz_ui.is_quiz_open():
			ScoreManager.record_timeout(ACT1_QUIZ_ID)
			quiz_ui.close_quiz()
			_trigger_act1_capture()


func _process_act2_and_act3(delta: float) -> void:
	if _objective_arrow and _objective_arrow.visible:
		_objective_arrow.position = _active_target_pos + Vector2(0.0, sin(_anim_t * 6.5) * 4.5)

	# Pause moving hazards while quiz/dialogue is open so player can focus completely on the quiz!
	var hazards_paused := GameState.active_quiz_open or GameState.active_dialogue_open or _handling_respawn

	# Track safe mid-bridge checkpoints as player progresses across Act 2
	if is_instance_valid(_player) and not _act2_solved:
		if _player.global_position.x > 820.0 and _player.is_on_floor():
			_act2_checkpoint_x = 842.0
		elif _player.global_position.x > 420.0 and _player.is_on_floor():
			_act2_checkpoint_x = 444.0

	# Moving maintenance platform glides smoothly back and forth
	if is_instance_valid(_moving_platform) and not hazards_paused:
		_moving_platform.position.x = _moving_plat_origin_x + sin(_anim_t * 1.45) * _moving_plat_range

	# Collapsing bridge slabs update (ONLY triggers when player's feet actually stand on top of the slab!)
	if not hazards_paused:
		for entry: Dictionary in _collapsing_slabs:
			var st := str(entry["state"])
			var vis := entry["visual"] as Node2D
			var col := entry["col"] as CollisionShape2D
			if st == "solid" and is_instance_valid(_player) and not _act2_solved and _player.is_on_floor():
				var lx := float(entry.get("left_x", 0.0))
				var sw := float(entry.get("width", 80.0))
				if absf(_player.global_position.y - BRIDGE_Y) <= 6.0 and _player.global_position.x >= lx + 4.0 and _player.global_position.x <= lx + sw - 4.0:
					entry["state"] = "shaking"
					entry["timer"] = 0.78
					AudioManager.play_sfx("boss_slam", 0.14)
					st = "shaking"
			if st == "shaking":
				entry["timer"] = float(entry["timer"]) - delta
				vis.position = Vector2(sin(_anim_t * 58.0) * 2.5, 0.0)
				vis.rotation = sin(_anim_t * 34.0) * 0.04
				if float(entry["timer"]) <= 0.0:
					entry["state"] = "fallen"
					col.disabled = true
					vis.position = Vector2.ZERO
					if entry.has("dust") and is_instance_valid(entry["dust"]):
						var d := entry["dust"] as CPUParticles2D
						d.restart()
						d.emitting = true
					var drop_tw := create_tween().set_parallel(true)
					drop_tw.tween_property(vis, "position:y", 145.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
					drop_tw.tween_property(vis, "rotation", 0.22, 0.45)
					drop_tw.tween_property(vis, "modulate:a", 0.0, 0.4)

	# Timed Electric Cables on Broken Bridge (intense animated multi-bolt arcs + sparks; disabled cleanly once Q2 is solved!)
	var cables_active: bool = (not _act2_solved) and (not hazards_paused)
	for c: Dictionary in _electric_cables:
		var warn := c["warn"] as ColorRect
		var corona := c["corona"] as ColorRect
		var bolt := c["bolt"] as Line2D
		var core := c["core"] as Line2D
		var branch := c["branch"] as Line2D
		var sparks := c["sparks"] as CPUParticles2D
		var col := c["col"] as CollisionShape2D
		if not cables_active:
			warn.color.a = 0.0
			corona.color.a = 0.0
			bolt.default_color.a = 0.0
			core.default_color.a = 0.0
			branch.default_color.a = 0.0
			sparks.emitting = false
			col.disabled = true
			continue
		var t_cyc := fposmod(_anim_t + float(c["phase"]), 2.8)
		if t_cyc < 1.15:
			warn.color.a = 0.36
			corona.color.a = 0.0
			bolt.default_color.a = 0.0
			core.default_color.a = 0.0
			branch.default_color.a = 0.0
			sparks.emitting = false
			col.disabled = true
		elif t_cyc < 1.9:
			warn.color.a = 0.55 + 0.45 * absf(sin(_anim_t * 18.0))
			corona.color.a = 0.1 + 0.08 * absf(sin(_anim_t * 24.0))
			bolt.default_color.a = 0.28 * absf(sin(_anim_t * 28.0))
			core.default_color.a = 0.0
			branch.default_color.a = 0.0
			sparks.emitting = false
			col.disabled = true
		else:
			warn.color.a = 0.95
			corona.color.a = 0.22 + 0.14 * absf(sin(_anim_t * 42.0))
			bolt.default_color.a = 0.85 + 0.15 * absf(sin(_anim_t * 40.0))
			core.default_color.a = 1.0
			branch.default_color.a = 0.8 + 0.2 * absf(cos(_anim_t * 36.0))
			sparks.emitting = true
			col.disabled = false
			var jx1 := sin(_anim_t * 73.0 + float(c["phase"])) * 10.0
			var jx2 := cos(_anim_t * 89.0 + float(c["phase"])) * 11.0
			var jx3 := sin(_anim_t * 101.0) * 8.0
			bolt.points = PackedVector2Array([Vector2(2.0, -56.0), Vector2(jx1, -38.0), Vector2(-jx2, -20.0), Vector2(jx3, -2.0)])
			core.points = bolt.points
			branch.points = PackedVector2Array([Vector2(-1.0, -52.0), Vector2(-jx2 * 0.9, -32.0), Vector2(jx1 * 0.9, -14.0), Vector2(-jx3, -2.0)])

	# Act 3 Flashing Red Security Beacons & Alarm Pulse before Q3 is solved!
	if not _act3_solved and not _control_beacons.is_empty():
		var blink := 0.25 + 0.75 * absf(sin(_anim_t * 7.0))
		for b: ColorRect in _control_beacons:
			b.color = Color(1.0, 0.14, 0.24, blink)
		if is_instance_valid(_control_alarm_tint):
			_control_alarm_tint.color.a = 0.04 + 0.08 * absf(sin(_anim_t * 5.0))
		if _current_act == 3 and not hazards_paused:
			_alarm_beep_timer -= delta
			if _alarm_beep_timer <= 0.0:
				_alarm_beep_timer = 2.6
				AudioManager.play_sfx("alarm", -0.18)

	# Chasm Fall Check -> Instant 3 HP Loss & Death Fade Respawn!
	if not hazards_paused and is_instance_valid(_player) and _player.global_position.y > CHASM_FALL_Y:
		_handle_bridge_fall()


func _apply_player_damage() -> void:
	var died := GameState.lose_life(1)
	if died:
		call_deferred("_handle_act2_death_respawn")


func _handle_bridge_fall() -> void:
	if _handling_respawn:
		return
	AudioManager.play_sfx("capture", -0.05)
	if camera:
		camera.add_trauma(0.75)
	# Falling off the bridge reduces all 3 HP directly -> immediate checkpoint respawn!
	GameState.lose_life(maxi(1, GameState.lives))
	call_deferred("_handle_act2_death_respawn")


func _restore_act2_collapsing_slabs() -> void:
	for entry: Dictionary in _collapsing_slabs:
		entry["state"] = "solid"
		entry["timer"] = 0.0
		var col := entry["col"] as CollisionShape2D
		var vis := entry["visual"] as Node2D
		if is_instance_valid(col):
			col.disabled = false
		if is_instance_valid(vis):
			vis.position = Vector2.ZERO
			vis.rotation = 0.0
			vis.modulate.a = 1.0


func _handle_act2_death_respawn() -> void:
	if _handling_respawn:
		return
	Engine.time_scale = 1.0
	_handling_respawn = true
	_player.controls_locked = true
	_player.reset_virtual_inputs()
	AudioManager.play_sfx("capture", -0.05)
	_flash_screen(Color(1.0, 0.1, 0.2, 0.55))
	if hud:
		hud.set_gameplay_controls_allowed(false)
		hud.set_objective("NYAWA HABIS! KEMBALI KE CHECKPOINT TERAKHIR...")

	if is_instance_valid(_death_fade_rect):
		var fade_out := create_tween()
		fade_out.set_ignore_time_scale(true)
		fade_out.tween_property(_death_fade_rect, "color:a", 1.0, 0.45)
		await fade_out.finished
		if not is_inside_tree():
			return
	else:
		await get_tree().create_timer(0.55, true, false, true).timeout
		if not is_inside_tree():
			return

	GameState.reset_lives()
	_restore_act2_collapsing_slabs()
	var respawn_x := 1610.0 if _act2_solved else 76.0
	_act2_checkpoint_x = respawn_x
	_player.position = Vector2(respawn_x, BRIDGE_Y - 12.0)
	_player.velocity = Vector2.ZERO
	_player.invulnerable_time = 1.2

	if is_instance_valid(_death_fade_rect):
		var fade_in := create_tween()
		fade_in.set_ignore_time_scale(true)
		fade_in.tween_property(_death_fade_rect, "color:a", 0.0, 0.42)
		await fade_in.finished
		if not is_inside_tree():
			return

	_player.controls_locked = false
	_handling_respawn = false
	if hud:
		hud.set_gameplay_controls_allowed(true)
		hud.set_objective("PERIKSA TERMINAL ERROR DI SAMPING PINTU PUSAT KENDALI" if _act2_solved else "LEWATI JEMBATAN RUSAK MENUJU TERMINAL PERBAIKAN")


func _sync_hound_visual_position(delta: float = 0.0) -> void:
	if not is_instance_valid(_hound):
		return
	var closeness := 1.0 - clampf(_chase_distance / 100.0, 0.0, 1.0)
	var desired_x := lerpf(HOUND_SAFE_X, HOUND_CATCH_X, closeness)
	if delta > 0.0:
		_hound.position.x = lerpf(_hound.position.x, desired_x, clampf(delta * 7.5, 0.0, 1.0))
	else:
		_hound.position.x = desired_x
	_hound.play_run(lerpf(0.95, 1.4, closeness))


# ==============================================================================
# QUIZ TRIGGERS & RESPONSES (Q1, Q2, Q3)
# ==============================================================================
func _on_term2_entered(body: Node2D) -> void:
	if not body.is_in_group("player") or _act2_solved or GameState.active_quiz_open or _transitioning:
		return
	_player.reset_virtual_inputs()
	if hud:
		hud.set_gameplay_controls_allowed(false)
	if quiz_ui:
		quiz_ui.open_quiz(ACT2_QUIZ_ID, EXPLORE_TIMER_SECONDS, false)


func _on_act3_plaza_entered(body: Node2D) -> void:
	if not body.is_in_group("player") or _act3_intro_played or _transitioning:
		return
	_act3_intro_played = true
	_current_act = 3
	GameState.current_checkpoint = ACT3_QUIZ_ID
	_active_target_pos = Vector2(1855.0, BRIDGE_Y - 76.0)
	AudioManager.play_sfx("alarm", 0.0)
	if hud:
		hud.set_gameplay_controls_allowed(false)
		hud.set_objective("PERIKSA TERMINAL ERROR DI SAMPING PINTU PUSAT KENDALI")
	if dialogue_ui:
		dialogue_ui.start_dialogue([
			{
				"speaker": "professor",
				"mood": "worried",
				"text": "Pintu akses terkunci! Sistem mengalami kegagalan. Kita harus mengetahui sumber error-nya sebelum bisa masuk!",
			},
			{
				"speaker": "player",
				"mood": "determined",
				"text": "Aku akan memeriksa terminal error di samping pintu baja itu sekarang!",
			},
		])
		await dialogue_ui.dialogue_finished
	if is_inside_tree() and hud:
		hud.set_gameplay_controls_allowed(true)


func _on_term3_entered(body: Node2D) -> void:
	if not body.is_in_group("player") or _act3_solved or GameState.active_quiz_open or _transitioning:
		return
	_player.reset_virtual_inputs()
	if hud:
		hud.set_gameplay_controls_allowed(false)
	if quiz_ui:
		quiz_ui.open_quiz(ACT3_QUIZ_ID, EXPLORE_TIMER_SECONDS, false)


func _on_quiz_wrong(question_id: String, _selected_option_id: String) -> void:
	if question_id == ACT1_QUIZ_ID and _current_act == 1:
		_wrong_penalty_offset += 18.0
		_chase_distance = maxf(0.0, _chase_distance - 18.0)
		_sync_hound_visual_position()
		_hound.play_lunge()
		AudioManager.play_sfx("alarm", 0.05)
		if camera:
			camera.add_trauma(0.38)
		if hud:
			hud.update_chase_distance(_chase_distance)
		await get_tree().create_timer(0.35).timeout
		if is_inside_tree() and _chase_active and not _capture_in_progress:
			_hound.play_run(1.25)
	elif question_id == ACT2_QUIZ_ID:
		AudioManager.play_sfx("alarm", 0.08)
		if camera:
			camera.add_trauma(0.35)
		if is_instance_valid(_term2_sparks):
			_term2_sparks.restart()
			_term2_sparks.emitting = true
	elif question_id == ACT3_QUIZ_ID:
		AudioManager.play_sfx("alarm", 0.08)
		if camera:
			camera.add_trauma(0.35)
		if is_instance_valid(_term3_sparks):
			_term3_sparks.restart()
			_term3_sparks.emitting = true


func _on_quiz_timeout(question_id: String) -> void:
	if question_id == ACT1_QUIZ_ID and _current_act == 1:
		call_deferred("_run_act1_building_crush_sequence")
	elif question_id == ACT2_QUIZ_ID and not _act2_solved:
		call_deferred("_run_act2_bridge_repair_sequence")
	elif question_id == ACT3_QUIZ_ID and not _act3_solved:
		call_deferred("_run_act3_control_door_and_elevator")


func _on_quiz_correct(question_id: String, _consequence_key: String) -> void:
	AudioManager.play_sfx("power_up", 0.02)
	if question_id == ACT1_QUIZ_ID and _current_act == 1:
		call_deferred("_run_act1_building_crush_sequence")
	elif question_id == ACT2_QUIZ_ID and not _act2_solved:
		call_deferred("_run_act2_bridge_repair_sequence")
	elif question_id == ACT3_QUIZ_ID and not _act3_solved:
		call_deferred("_run_act3_control_door_and_elevator")


func _run_act2_bridge_repair_sequence() -> void:
	_act2_solved = true
	if is_instance_valid(_term2_sprite):
		_term2_sprite.texture = load("res://assets/sprites/prop_terminal.png") as Texture2D
	if camera:
		camera.tween_zoom(Vector2(1.82, 1.82), 0.55)
	_flash_screen(Color(0.0, 0.94, 0.78, 0.26))

	# Sequentially activate the 3 holographic energy bridge segments!
	var active_tex := load("res://assets/sprites/bridge_holo_active.png") as Texture2D
	for seg: Dictionary in _repair_bridge_segments:
		var sp := seg["sprite"] as Sprite2D
		var col := seg["col"] as CollisionShape2D
		var sx := float(seg["base_scale_x"])
		col.disabled = false
		if active_tex:
			sp.texture = active_tex
		sp.scale = Vector2(sx, 0.35)
		var pop_tw := create_tween()
		pop_tw.tween_property(sp, "scale:y", 1.0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		AudioManager.play_sfx("door_open", 0.12)
		await get_tree().create_timer(0.24).timeout
		if not is_inside_tree():
			return

	if camera:
		camera.tween_zoom(Vector2(2.0, 2.0), 0.55)
	_active_target_pos = Vector2(1855.0, BRIDGE_Y - 76.0)
	if hud:
		hud.set_gameplay_controls_allowed(true)
		hud.set_objective("JEMBATAN AKTIF! MENUJU GEDUNG PUSAT KENDALI DI KANAN")


func _run_act3_control_door_and_elevator() -> void:
	_act3_solved = true
	_transitioning = true
	_player.controls_locked = true
	_player.reset_virtual_inputs()
	if _objective_arrow:
		_objective_arrow.visible = false
	if hud:
		hud.set_gameplay_controls_allowed(false)
		hud.set_objective("PINTU PUSAT KENDALI TERBUKA — MEMASUKI ELEVATOR...")

	# 1) Terminal fixed, swaps to cyan online sprite, sparks stop, beacons flip GREEN!
	if is_instance_valid(_term3_sparks):
		_term3_sparks.emitting = false
	if is_instance_valid(_term3_sprite):
		_term3_sprite.texture = load("res://assets/sprites/prop_terminal.png") as Texture2D
	if is_instance_valid(_term3_error_label):
		_term3_error_label.text = "OK"
		_term3_error_label.add_theme_color_override("font_color", Color(0.15, 1.0, 0.55))
	for b: ColorRect in _control_beacons:
		b.color = Color(0.15, 1.0, 0.55, 1.0)
	if is_instance_valid(_control_alarm_tint):
		var ct := create_tween()
		ct.tween_property(_control_alarm_tint, "color:a", 0.0, 0.45)

	# 2) Dramatic Zoom-In on the opening steel door + glowing elevator inside!
	AudioManager.play_sfx("door_open", 0.0)
	if camera:
		camera.tween_focus(Vector2(2027.0, 214.0), Vector2(2.24, 2.24), 0.8)
		camera.add_trauma(0.45)
	_flash_screen(Color(0.0, 0.96, 0.78, 0.25))

	if is_instance_valid(_steel_door_body):
		_steel_door_body.queue_free()

	var open_tw := create_tween().set_parallel(true)
	open_tw.tween_property(_steel_door_left, "position:x", -94.0, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	open_tw.tween_property(_steel_door_right, "position:x", 94.0, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	open_tw.tween_property(_control_elev_glow, "color:a", 0.45, 0.85)
	await open_tw.finished
	if not is_inside_tree():
		return

	# 3) Player runs smoothly INTO the center of the elevator cabin (z=4 inside cabin behind z=7 doors!)
	_player.z_index = 4
	_player.auto_run_mode = true
	var walk_tw := create_tween()
	walk_tw.tween_property(_player, "position:x", 2027.0, 0.88).set_trans(Tween.TRANS_SINE)
	await walk_tw.finished
	if not is_inside_tree():
		return
	_player.auto_run_mode = false
	_player.velocity = Vector2.ZERO

	# 4) Dual-leaf metallic elevator doors slide shut cleanly in front of player & cabin descends down open shaft!
	AudioManager.play_sfx("boss_slam", 0.06)
	var close_tw := create_tween().set_parallel(true)
	close_tw.tween_property(_control_elev_door_left, "position:x", 0.0, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	close_tw.tween_property(_control_elev_door_right, "position:x", 46.0, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await close_tw.finished
	if not is_inside_tree():
		return

	if is_instance_valid(_shaft_floor_body):
		_shaft_floor_body.queue_free()
	if camera:
		camera.add_trauma(0.35)
	var desc_tw := create_tween().set_parallel(true)
	desc_tw.tween_property(_control_elevator, "position:y", BRIDGE_Y + 195.0, 1.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	desc_tw.tween_property(_player, "position:y", BRIDGE_Y + 195.0, 1.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if is_instance_valid(_death_fade_rect):
		desc_tw.tween_property(_death_fade_rect, "color:a", 1.0, 0.95).set_delay(0.25)
	await desc_tw.finished
	if not is_inside_tree():
		return

	GameState.mark_area_completed("neon_district")
	area_completed.emit()


func _trigger_act1_capture() -> void:
	if _capture_in_progress:
		return
	_capture_in_progress = true
	_quiz1_running = false
	_chase_active = false
	_scroll_speed = 0.0
	_chase_distance = 0.0
	if hud:
		hud.update_chase_distance(0.0)
		hud.set_objective("TERTANGKAP! MENGULANG CHECKPOINT...")

	AudioManager.play_sfx("capture", 0.0)
	if camera:
		camera.add_trauma(0.75)
		camera.trigger_hit_stop(0.08, 0.08)

	_hound.play_lunge()
	var tw := create_tween()
	tw.tween_property(_hound, "position:x", _player.position.x - 14.0, 0.22)
	_player.play_hurt(Vector2.ZERO, 0.9)
	_flash_screen(Color(1.0, 0.15, 0.25, 0.45))

	await get_tree().create_timer(1.6).timeout
	if not is_inside_tree():
		return
	_begin_act1_chase()


func _flash_screen(col: Color) -> void:
	if not _power_flash or GameState.reduce_flashing:
		return
	_power_flash.color = col
	var tw := create_tween()
	tw.tween_property(_power_flash, "color:a", 0.0, 0.42)
