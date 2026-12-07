class_name DataUndergroundLevel
extends Node2D

signal area_completed()

const PLAYER_SCENE := preload("res://scenes/characters/player.tscn")
const LEVIATHAN_SCRIPT := preload("res://scripts/boss/data_leviathan.gd")

const FLOOR_Y := 304.0
const WORLD_WIDTH := 3980.0
const STAGE3_CHASM_FALL_Y := 402.0
const QUIZ_TIMER_SECS := 20.0
const LASER_SCENE := preload("res://scripts/hazards/laser_hazard.gd")

var camera: CameraRig
var hud: HudController
var dialogue_ui: DialogueUI
var quiz_ui: QuizUI

var _player: PlayerController

# ============================================================================
# STAGE 1: THE RUNAWAY DATA TRAIN (x = 0..1120 — Quiz 4)
# ============================================================================
var _train_node: Node2D
var _train_headlight: Polygon2D
var _train_sparks: CPUParticles2D
var _train_active: bool = false
var _train_stopped: bool = false
var _train_speed: float = 148.0
var _train_rumble_timer: float = 0.0
var _train_alarm_timer: float = 1.6
var _moving_crates: Array[Dictionary] = []
var _falling_debris_triggered: Array[bool] = [false, false]
var _track_switch_lamp: ColorRect
var _term4_sparks: CPUParticles2D
var _q4_intro_played: bool = false
var _corridor_gate_body: StaticBody2D
var _corridor_gate_back: Sprite2D
var _corridor_gate_front: Sprite2D

# ============================================================================
# STAGE 2: EMERGENCY ELEVATOR DESCENT (x = 1160..1505 — Quiz 5 — UNCHANGED!)
# ============================================================================
var _elevator_group: Node2D
var _shaft_well: ColorRect
var _shaft_scroll_slices: Array[Node2D] = []
var _shaft_rail_slices: Array[Sprite2D] = []
var _elevator_beacon_glow: ColorRect
var _elevator_floor_label: Label
var _elevator_debris: CPUParticles2D
var _elevator_sparks: CPUParticles2D
var _elevator_wind: CPUParticles2D
var _elev_door_left: Sprite2D
var _elev_door_right: Sprite2D
var _shaft_mask_left: ColorRect
var _shaft_mask_right: ColorRect
var _right_shroud: ColorRect
var _shaft_below_cover: ColorRect
var _shaft_floor_tiles: Array[Sprite2D] = []
var _elevator_exit_bridge: Node2D
var _elevator_entry_lock: StaticBody2D
var _elevator_gate_body: StaticBody2D
var _elevator_gate_back: Sprite2D
var _elevator_gate_front: Sprite2D
var _elevator_started: bool = false
var _elevator_descent_done: bool = false
var _elevator_stabilized: bool = false
var _elevator_drop_segments: int = 0
var _elevator_speed: float = 0.0

# ============================================================================
# STAGE 3: THE DATA LEVIATHAN SERVER HALL (x = 1520..2940 — Quiz 6)
# ============================================================================
var _leviathan: Node2D
var _leviathan_hall_entered: bool = false
var _q6_dialogue_played: bool = false
var _server_rack_leds: Array[ColorRect] = []
var _hall_collapsing_plats: Array[Dictionary] = []
var _stage3_slabs: Array[Dictionary] = []
var _stage3_hover_plats: Array[Dictionary] = []
var _stage3_cables: Array[Dictionary] = []
var _stage3_crates: Array[Dictionary] = []
var _stage3_lasers: Array[Node2D] = []
var _facility_tint: ColorRect
var _vault_body: StaticBody2D
var _vault_left_leaf: Sprite2D
var _vault_right_leaf: Sprite2D
var _vault_glow_portal: ColorRect
var _exit_trigger: Area2D
var _fade_layer: CanvasLayer
var _death_fade_rect: ColorRect
var _train_alert_layer: CanvasLayer
var _train_alert_banner: PanelContainer
var _train_alert_label: Label
var _train_alert_timer: float = 0.0
var _train_left_edge: PanelContainer
var _train_left_edge_label: Label
var _train_left_glow: ColorRect

# Shared State
var _gate_locked_tex: Texture2D
var _gate_open_back_tex: Texture2D
var _gate_open_front_tex: Texture2D
var _terminals: Dictionary = {}
var _solved: Dictionary = {"under_q04": false, "under_q05": false, "under_q06": false}
var _active_question: String = ""
var _objective_arrow: Polygon2D
var _active_target_pos: Vector2 = Vector2(965.0, FLOOR_Y - 72.0)
var _handling_death: bool = false
var _transitioning: bool = false
var _anim_t: float = 0.0


func setup(p_cam: CameraRig, p_hud: HudController, p_dialogue: DialogueUI, p_quiz: QuizUI) -> void:
	camera = p_cam
	hud = p_hud
	dialogue_ui = p_dialogue
	quiz_ui = p_quiz


func _ready() -> void:
	GameState.reset_lives()
	_gate_locked_tex = load("res://assets/sprites/struct_security_gate_locked.png") as Texture2D
	_gate_open_back_tex = load("res://assets/sprites/struct_security_gate_open_back.png") as Texture2D
	_gate_open_front_tex = load("res://assets/sprites/struct_security_gate_open_front.png") as Texture2D
	if _gate_open_back_tex == null:
		_gate_open_back_tex = load("res://assets/sprites/struct_security_gate_open.png") as Texture2D

	_build_environment()
	_build_runaway_train_stage()
	_build_server_elevator()
	_build_data_leviathan_hall()
	_spawn_player()
	_build_objective_arrow()

	if is_instance_valid(_leviathan):
		_leviathan.set("track_target", _player)

	if camera:
		camera.lock_to_fixed_position = false
		camera.follow_target = _player
		camera.follow_offset = Vector2(46.0, -56.0)
		camera.zoom = Vector2(2.0, 2.0)
		camera.limit_left = 0
		camera.limit_right = int(WORLD_WIDTH)
		camera.limit_top = -16
		camera.limit_bottom = 368

	if hud:
		hud.touch_left_changed.connect(_on_touch_left)
		hud.touch_right_changed.connect(_on_touch_right)
		hud.touch_jump_changed.connect(_on_touch_jump)
		hud.set_chase_meter_visible(false)
		hud.set_gameplay_controls_allowed(true)
		hud.set_objective("LARI DARI KERETA SERVER MENUJU RUANG KONTROL REL!")

	if quiz_ui:
		quiz_ui.answer_correct.connect(_on_quiz_correct)
		quiz_ui.answer_wrong.connect(_on_quiz_wrong)
		quiz_ui.quiz_timed_out.connect(_on_quiz_timeout)

	GameState.set_area("data_underground", "Data Underground")
	AudioManager.play_bgm("data_underground", 0.9)
	call_deferred("_play_intro_dialogue")


func _exit_tree() -> void:
	if hud:
		if hud.touch_left_changed.is_connected(_on_touch_left):
			hud.touch_left_changed.disconnect(_on_touch_left)
		if hud.touch_right_changed.is_connected(_on_touch_right):
			hud.touch_right_changed.disconnect(_on_touch_right)
		if hud.touch_jump_changed.is_connected(_on_touch_jump):
			hud.touch_jump_changed.disconnect(_on_touch_jump)
	if quiz_ui:
		if quiz_ui.answer_correct.is_connected(_on_quiz_correct):
			quiz_ui.answer_correct.disconnect(_on_quiz_correct)
		if quiz_ui.answer_wrong.is_connected(_on_quiz_wrong):
			quiz_ui.answer_wrong.disconnect(_on_quiz_wrong)
		if quiz_ui.quiz_timed_out.is_connected(_on_quiz_timeout):
			quiz_ui.quiz_timed_out.disconnect(_on_quiz_timeout)


func _on_touch_left(p: bool) -> void:
	if is_instance_valid(_player):
		_player.set_virtual_left(p)


func _on_touch_right(p: bool) -> void:
	if is_instance_valid(_player):
		_player.set_virtual_right(p)


func _on_touch_jump(p: bool) -> void:
	if is_instance_valid(_player):
		_player.set_virtual_jump(p)


func _play_intro_dialogue() -> void:
	AudioManager.play_sfx("alarm", 0.0)
	if camera:
		camera.add_trauma(0.45)
	if dialogue_ui:
		dialogue_ui.start_dialogue([
			{
				"speaker": "professor",
				"mood": "shocked",
				"text": "Hati-hati, {player_name}! Jalur kereta pengangkut server rusak dan kereta melaju tanpa kendali tepat di belakangmu! Lari ke ruang kontrol rel di ujung jalur!",
			},
			{
				"speaker": "player",
				"mood": "determined",
				"text": "Siap, Profesor Aria! Aku akan melewati rintangan ini dan menghentikan keretanya!",
			},
		])
		await dialogue_ui.dialogue_finished
	if is_inside_tree():
		_train_active = true
		_trigger_train_incoming_alert()
		if hud:
			hud.set_gameplay_controls_allowed(true)


func _build_environment() -> void:
	var bg_tex := load("res://assets/environments/underground_bg.png") as Texture2D
	for i in range(-1, 8):
		var sp := Sprite2D.new()
		sp.texture = bg_tex
		sp.centered = false
		sp.flip_h = (posmod(i, 2) == 1)
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.position = Vector2(i * 640.0, 0.0)
		sp.modulate = Color(0.48, 0.52, 0.64, 1.0)
		sp.z_index = -25
		add_child(sp)

	var lower_fill := ColorRect.new()
	lower_fill.position = Vector2(-320.0, FLOOR_Y + 32.0)
	lower_fill.size = Vector2(WORLD_WIDTH + 640.0, 320.0)
	lower_fill.color = Color(0.05, 0.07, 0.11, 1.0)
	lower_fill.z_index = -6
	add_child(lower_fill)

	# Helper closure via solid deck ranges (Stage 1+2 solid -128..1860; Stage 3 decks separated by electrified pits!)
	var tile_tex := load("res://assets/tiles/underground_tileset.png") as Texture2D
	var deck_spans: Array[Array] = [
		[-128.0, 1860.0],
		[2100.0, 2340.0],
		[2700.0, 3000.0],
		[3240.0, WORLD_WIDTH + 64.0],
	]
	for span: Array in deck_spans:
		var x_start := float(span[0])
		var x_end := float(span[1])
		var span_w := x_end - x_start
		var tiles_count := int(ceil(span_w / 32.0))
		for i in tiles_count:
			var tile_x := x_start + i * 32.0
			var seg_w := minf(32.0, x_end - tile_x)
			var sp := Sprite2D.new()
			sp.texture = tile_tex
			sp.region_enabled = true
			sp.region_rect = Rect2((1 if (posmod(i, 5) == 0) else 0) * 32, 0, seg_w, 32)
			sp.centered = false
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.position = Vector2(tile_x, FLOOR_Y)
			sp.z_index = -5
			add_child(sp)
			if tile_x < 1530.0:
				_shaft_floor_tiles.append(sp)

			var sub := Sprite2D.new()
			sub.texture = tile_tex
			sub.region_enabled = true
			sub.region_rect = Rect2(64, 0, seg_w, 32)
			sub.centered = false
			sub.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sub.position = Vector2(0.0, 32.0)
			sp.add_child(sub)

		_add_solid_rect(Vector2((x_start + x_end) * 0.5, FLOOR_Y + 24.0), Vector2(span_w, 48.0))
		# Crisp cyan walkable surface edge on Stage 3 decks so safe footing pops against electrified pits
		if x_start >= 2000.0:
			var deck_lip := ColorRect.new()
			deck_lip.position = Vector2(x_start, FLOOR_Y)
			deck_lip.size = Vector2(span_w, 2.5)
			deck_lip.color = Color(0.32, 0.98, 1.0, 0.90)
			deck_lip.z_index = -3
			add_child(deck_lip)

	_add_solid_rect(Vector2(-16.0, 180.0), Vector2(32.0, 420.0))
	_add_solid_rect(Vector2(WORLD_WIDTH + 16.0, 180.0), Vector2(32.0, 420.0))

	# Overhead maintenance catwalks above the subway rail tracks in Stage 1
	_add_platform(Vector2(255.0, FLOOR_Y - 48.0), 3, tile_tex)
	_add_platform(Vector2(505.0, FLOOR_Y - 52.0), 3, tile_tex)
	_add_platform(Vector2(735.0, FLOOR_Y - 48.0), 3, tile_tex)

	_facility_tint = ColorRect.new()
	_facility_tint.position = Vector2(-320.0, -120.0)
	_facility_tint.size = Vector2(WORLD_WIDTH + 640.0, 560.0)
	_facility_tint.color = Color(0.18, 0.05, 0.04, 0.14)
	_facility_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_facility_tint.z_index = 14
	add_child(_facility_tint)

	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 30
	add_child(_fade_layer)

	_death_fade_rect = ColorRect.new()
	_death_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_death_fade_rect.color = Color(0.02, 0.03, 0.06, 0.0)
	_death_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_layer.add_child(_death_fade_rect)

	_build_train_alert_ui()


func _build_train_alert_ui() -> void:
	_train_alert_layer = CanvasLayer.new()
	_train_alert_layer.layer = 16
	add_child(_train_alert_layer)

	var alert_root := Control.new()
	alert_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	alert_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_train_alert_layer.add_child(alert_root)

	# Subtle pulsing crimson left-edge glow while train is approaching from left
	_train_left_glow = ColorRect.new()
	_train_left_glow.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	_train_left_glow.offset_right = 34
	_train_left_glow.color = Color(1.0, 0.14, 0.24, 0.0)
	_train_left_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	alert_root.add_child(_train_left_glow)

	# Clean minimalist top banner announcing incoming train
	var top_center := CenterContainer.new()
	top_center.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_center.offset_top = 112 if GameState.is_touch_device else 74
	top_center.offset_bottom = top_center.offset_top + 48
	top_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	alert_root.add_child(top_center)

	_train_alert_banner = PanelContainer.new()
	_train_alert_banner.visible = false
	_train_alert_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b_sb := StyleBoxFlat.new()
	b_sb.bg_color = Color(0.16, 0.03, 0.06, 0.90)
	b_sb.border_color = Color(1.0, 0.22, 0.32, 0.95)
	b_sb.set_border_width_all(2)
	b_sb.set_corner_radius_all(8)
	b_sb.content_margin_left = 18
	b_sb.content_margin_right = 18
	b_sb.content_margin_top = 7
	b_sb.content_margin_bottom = 7
	_train_alert_banner.add_theme_stylebox_override("panel", b_sb)
	top_center.add_child(_train_alert_banner)

	_train_alert_label = Label.new()
	_train_alert_label.text = "⚠  AWAS! KERETA DATA DATANG DARI KIRI"
	_train_alert_label.add_theme_font_size_override("font_size", 19 if GameState.is_touch_device else 15)
	_train_alert_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.88))
	_train_alert_banner.add_child(_train_alert_label)

	# Compact left-edge proximity indicator while train is behind player
	_train_left_edge = PanelContainer.new()
	_train_left_edge.visible = false
	_train_left_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_train_left_edge.anchor_left = 0.0
	_train_left_edge.anchor_top = 0.44
	_train_left_edge.anchor_right = 0.0
	_train_left_edge.anchor_bottom = 0.44
	_train_left_edge.offset_left = 18
	_train_left_edge.offset_top = -22
	_train_left_edge.offset_right = 188
	_train_left_edge.offset_bottom = 22
	var e_sb := StyleBoxFlat.new()
	e_sb.bg_color = Color(0.16, 0.03, 0.06, 0.86)
	e_sb.border_color = Color(1.0, 0.22, 0.32, 0.92)
	e_sb.set_border_width_all(2)
	e_sb.set_corner_radius_all(8)
	e_sb.content_margin_left = 12
	e_sb.content_margin_right = 12
	e_sb.content_margin_top = 6
	e_sb.content_margin_bottom = 6
	_train_left_edge.add_theme_stylebox_override("panel", e_sb)
	alert_root.add_child(_train_left_edge)

	_train_left_edge_label = Label.new()
	_train_left_edge_label.text = "◀ ⚠ KERETA"
	_train_left_edge_label.add_theme_font_size_override("font_size", 16 if GameState.is_touch_device else 13)
	_train_left_edge_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.50))
	_train_left_edge.add_child(_train_left_edge_label)


func _trigger_train_incoming_alert() -> void:
	_train_alert_timer = 2.8
	if is_instance_valid(_train_alert_banner):
		_train_alert_banner.visible = true
		_train_alert_banner.modulate.a = 1.0
	AudioManager.play_sfx("alarm", -0.04)


func _add_solid_rect(center: Vector2, sz: Vector2) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = sz
	col.shape = sh
	col.position = center
	body.add_child(col)
	add_child(body)
	return body


func _add_platform(left_pos: Vector2, tiles_wide: int, tile_tex: Texture2D) -> void:
	for i in tiles_wide:
		var sp := Sprite2D.new()
		sp.texture = tile_tex
		sp.region_enabled = true
		sp.region_rect = Rect2(96, 0, 32, 16)
		sp.centered = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.position = left_pos + Vector2(i * 32.0, 0.0)
		sp.z_index = -3
		add_child(sp)
	var total_w := tiles_wide * 32.0
	# Crisp cyan walkable surface edge on overhead safety catwalks
	var plat_lip := ColorRect.new()
	plat_lip.position = left_pos + Vector2(0.0, 0.0)
	plat_lip.size = Vector2(total_w, 2.5)
	plat_lip.color = Color(0.35, 0.98, 1.0, 0.95)
	plat_lip.z_index = -2
	add_child(plat_lip)

	var body := StaticBody2D.new()
	body.collision_layer = 2
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(total_w, 10.0)
	col.shape = sh
	col.one_way_collision = true
	col.position = left_pos + Vector2(total_w * 0.5, 5.0)
	body.add_child(col)
	add_child(body)


# ============================================================================
# STAGE 1: THE RUNAWAY DATA TRAIN (x = 0..1120 — Quiz 4 MCP!)
# ============================================================================
func _build_runaway_train_stage() -> void:
	# Twin steel railway tracks + wooden/metal ties along the underground subway floor
	var rail_top := ColorRect.new()
	rail_top.position = Vector2(-120.0, FLOOR_Y - 4.0)
	rail_top.size = Vector2(1180.0, 4.0)
	rail_top.color = Color(0.52, 0.62, 0.74, 0.95)
	rail_top.z_index = -4
	add_child(rail_top)

	for tx in range(-96, 1040, 28):
		var tie := ColorRect.new()
		tie.position = Vector2(tx, FLOOR_Y - 2.0)
		tie.size = Vector2(12.0, 4.0)
		tie.color = Color(0.24, 0.28, 0.36, 0.95)
		tie.z_index = -4
		add_child(tie)

	# Heavy emergency steel track bumper stop at x = 895 using industrial gate pillar sprite
	var bumper_tex := load("res://assets/sprites/prop_laser_gate.png") as Texture2D
	if bumper_tex:
		var bumper_sp := Sprite2D.new()
		bumper_sp.texture = bumper_tex
		bumper_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bumper_sp.flip_h = true
		bumper_sp.scale = Vector2(0.62, 0.62)
		bumper_sp.position = Vector2(895.0, FLOOR_Y - 29.0)
		bumper_sp.z_index = 1
		add_child(bumper_sp)

	# Track Switch Signal Lamp mounted cleanly atop the bumper pillar (red -> cyan when Q4 diverts train!)
	_track_switch_lamp = ColorRect.new()
	_track_switch_lamp.position = Vector2(891.0, FLOOR_Y - 62.0)
	_track_switch_lamp.size = Vector2(8.0, 5.0)
	_track_switch_lamp.color = Color(1.0, 0.2, 0.3, 1.0)
	_track_switch_lamp.z_index = 2
	add_child(_track_switch_lamp)

	# Moving & stationary server cargo hurdles along the railway track!
	_spawn_track_cargo_obstacle(Vector2(290.0, FLOOR_Y), 38.0, 28.0, 0.0, 0.0)
	_spawn_track_cargo_obstacle(Vector2(475.0, FLOOR_Y), 44.0, 30.0, 48.0, 1.8)
	_spawn_track_cargo_obstacle(Vector2(695.0, FLOOR_Y), 44.0, 32.0, 52.0, 2.1)

	# THE RUNAWAY DATA TRAIN (Double-deck armored locomotive + coupled freight car chasing from left!)
	_train_node = Node2D.new()
	_train_node.name = "RunawayDataTrain"
	_train_node.position = Vector2(-260.0, FLOOR_Y)
	_train_node.z_index = 5
	add_child(_train_node)

	var car_sp := Sprite2D.new()
	car_sp.texture = load("res://assets/sprites/data_train_car.png") as Texture2D
	car_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	car_sp.position = Vector2(-232.0, -60.0)
	_train_node.add_child(car_sp)

	var loco_sp := Sprite2D.new()
	loco_sp.texture = load("res://assets/sprites/data_train_loco.png") as Texture2D
	loco_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	loco_sp.position = Vector2(0.0, -64.0)
	_train_node.add_child(loco_sp)

	# Blazing crimson-amber locomotive headlight cone sweeping ahead across the track!
	_train_headlight = Polygon2D.new()
	_train_headlight.polygon = PackedVector2Array([
		Vector2(112.0, -46.0),
		Vector2(295.0, -96.0),
		Vector2(295.0, 2.0),
		Vector2(112.0, -28.0),
	])
	_train_headlight.color = Color(1.0, 0.34, 0.22, 0.24)
	_train_headlight.z_index = 4
	_train_node.add_child(_train_headlight)

	# Wheel-rail electric friction sparks shooting behind the runaway train!
	_train_sparks = CPUParticles2D.new()
	_train_sparks.position = Vector2(82.0, -6.0)
	_train_sparks.emitting = true
	_train_sparks.amount = 16
	_train_sparks.lifetime = 0.45
	_train_sparks.direction = Vector2(-1.0, -0.45)
	_train_sparks.spread = 32.0
	_train_sparks.gravity = Vector2(0, 260)
	_train_sparks.initial_velocity_min = 65.0
	_train_sparks.initial_velocity_max = 165.0
	_train_sparks.scale_amount_min = 2.0
	_train_sparks.scale_amount_max = 3.8
	_train_sparks.color = Color(1.0, 0.72, 0.2, 0.95)
	_train_sparks.z_index = 6
	_train_node.add_child(_train_sparks)

	# Front bumper hurtbox on the Runaway Data Train
	var train_area := Area2D.new()
	train_area.collision_layer = 4
	train_area.collision_mask = 1
	var t_col := CollisionShape2D.new()
	var t_sh := RectangleShape2D.new()
	t_sh.size = Vector2(180.0, 96.0)
	t_col.shape = t_sh
	t_col.position = Vector2(22.0, -48.0)
	train_area.add_child(t_col)
	_train_node.add_child(train_area)
	train_area.body_entered.connect(_on_train_hit_player)

	# Rail Control Room Terminal (Quiz 4 — MCP!)
	_spawn_terminal("under_q04", Vector2(965.0, FLOOR_Y))
	_term4_sparks = CPUParticles2D.new()
	_term4_sparks.position = Vector2(965.0, FLOOR_Y - 36.0)
	_term4_sparks.emitting = false
	_term4_sparks.one_shot = true
	_term4_sparks.explosiveness = 0.85
	_term4_sparks.amount = 12
	_term4_sparks.lifetime = 0.48
	_term4_sparks.spread = 160.0
	_term4_sparks.gravity = Vector2(0, 260)
	_term4_sparks.initial_velocity_min = 45.0
	_term4_sparks.initial_velocity_max = 120.0
	_term4_sparks.color = Color(1.0, 0.25, 0.35, 1.0)
	_term4_sparks.z_index = 8
	add_child(_term4_sparks)

	# 2.5D Security Gate leading into Stage 2 Elevator
	var gate := _spawn_security_gate(Vector2(1075.0, FLOOR_Y))
	_corridor_gate_body = gate["body"] as StaticBody2D
	_corridor_gate_back = gate["back"] as Sprite2D
	_corridor_gate_front = gate["front"] as Sprite2D


func _spawn_track_cargo_obstacle(pos: Vector2, w: float, h: float, move_range: float, speed: float) -> void:
	var holder := Node2D.new()
	holder.position = pos
	holder.z_index = 2
	add_child(holder)

	var crate_tex := load("res://assets/sprites/prop_cargo_crate.png") as Texture2D
	if crate_tex:
		var sp := Sprite2D.new()
		sp.texture = crate_tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.position = Vector2(0.0, -h * 0.5)
		sp.scale = Vector2(w / 48.0, h / 36.0)
		sp.modulate = Color(1.06, 0.88, 0.86, 1.0)
		holder.add_child(sp)

	# Organic overloaded red-orange electric sparks signal live hazard naturally without flat bars
	var sparks := CPUParticles2D.new()
	sparks.position = Vector2(0.0, -h * 0.58)
	sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	sparks.emission_rect_extents = Vector2(w * 0.42, h * 0.32)
	sparks.emitting = true
	sparks.amount = 10
	sparks.lifetime = 0.36
	sparks.direction = Vector2(0.0, -1.0)
	sparks.spread = 120.0
	sparks.gravity = Vector2(0.0, 160.0)
	sparks.initial_velocity_min = 24.0
	sparks.initial_velocity_max = 68.0
	sparks.scale_amount_min = 1.6
	sparks.scale_amount_max = 2.8
	sparks.color = Color(1.0, 0.28, 0.30, 0.96)
	holder.add_child(sparks)

	var area := Area2D.new()
	area.collision_layer = 4
	area.collision_mask = 1
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(w - 8.0, h - 4.0)
	col.shape = sh
	col.position = Vector2(0.0, -h * 0.5)
	area.add_child(col)
	holder.add_child(area)
	area.body_entered.connect(_on_track_obstacle_hit)

	_moving_crates.append({
		"node": holder,
		"origin_x": pos.x,
		"range": move_range,
		"speed": speed,
		"col": col,
	})


func _on_track_obstacle_hit(body: Node2D) -> void:
	if not body.is_in_group("player") or bool(_solved.get("under_q04", false)) or GameState.active_quiz_open or _handling_death:
		return
	if _player.invulnerable_time > 0.0:
		return
	AudioManager.play_sfx("boss_slam", 0.1)
	if camera:
		camera.add_trauma(0.4)
	_player.play_hurt(Vector2(-75.0, -145.0), 0.38)
	_apply_underground_damage()


func _on_train_hit_player(body: Node2D) -> void:
	if not body.is_in_group("player") or not _train_active or _train_stopped or GameState.active_quiz_open or _handling_death:
		return
	AudioManager.play_sfx("capture", -0.04)
	if camera:
		camera.add_trauma(0.9)
	_player.play_hurt(Vector2(140.0, -165.0), 0.55)
	# Getting hit by the runaway train reduces all 3 HP directly!
	GameState.lose_life(maxi(1, GameState.lives))
	_handle_underground_death_respawn()


# ============================================================================
# STAGE 2: EMERGENCY ELEVATOR DESCENT (x = 1315 — Quiz 5 — PRESERVED UNCHANGED!)
# ============================================================================
func _build_server_elevator() -> void:
	var elev_x := 1315.0
	_elevator_group = Node2D.new()
	_elevator_group.name = "ServerElevator"
	_elevator_group.position = Vector2(elev_x, FLOOR_Y)
	_elevator_group.z_index = -1
	add_child(_elevator_group)

	# Deep pixel-art underground elevator shaft well — starts BEHIND walkable floor (z=-15) so road before lift stays 100% visible!
	_shaft_well = ColorRect.new()
	_shaft_well.position = Vector2(-210.0, -380.0)
	_shaft_well.size = Vector2(420.0, 760.0)
	_shaft_well.color = Color(0.04, 0.06, 0.10, 1.0)
	_shaft_well.z_index = -15
	_elevator_group.add_child(_shaft_well)

	var bg_tex := load("res://assets/environments/underground_bg.png") as Texture2D
	var girder_tex := load("res://assets/tiles/underground_tileset.png") as Texture2D
	var conduit_tex := load("res://assets/sprites/prop_conduit.png") as Texture2D

	# Scrolling industrial shaft wall panels (z=-14 behind floor pre-ride, switches to z=-4 when descending!)
	if bg_tex:
		for si in 3:
			var slice := Node2D.new()
			slice.position = Vector2(0.0, -360.0 + si * 360.0)
			slice.z_index = -14
			_elevator_group.add_child(slice)
			_shaft_scroll_slices.append(slice)

			var bg_sp := Sprite2D.new()
			bg_sp.texture = bg_tex
			bg_sp.region_enabled = true
			bg_sp.region_rect = Rect2(110, 0, 420, 360)
			bg_sp.centered = false
			bg_sp.flip_h = (si % 2 == 1)
			bg_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			bg_sp.position = Vector2(-210.0, 0.0)
			bg_sp.modulate = Color(0.55, 0.64, 0.80, 0.92)
			slice.add_child(bg_sp)

			if conduit_tex:
				for cx: float in [-164.0, 164.0]:
					var cond := Sprite2D.new()
					cond.texture = conduit_tex
					cond.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
					cond.position = Vector2(cx, 180.0)
					cond.scale = Vector2(0.9, 1.4)
					cond.modulate = Color(0.7, 0.82, 0.95, 0.85)
					slice.add_child(cond)

	# Vertical steel X-braced elevator guide-rail columns flanking left & right shaft exterior
	if girder_tex:
		for gx: float in [-188.0, 156.0]:
			for gy_idx in 24:
				var g_rail := Sprite2D.new()
				g_rail.texture = girder_tex
				g_rail.region_enabled = true
				g_rail.region_rect = Rect2(64, 0, 32, 32)
				g_rail.centered = false
				g_rail.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				g_rail.position = Vector2(gx, -384.0 + gy_idx * 32.0)
				g_rail.modulate = Color(0.82, 0.90, 1.0, 0.95)
				g_rail.z_index = -13
				_elevator_group.add_child(g_rail)
				_shaft_rail_slices.append(g_rail)

	# Below-cabin shaft depth shadow (behind floor pre-ride, activates when falling!)
	_shaft_below_cover = ColorRect.new()
	_shaft_below_cover.position = Vector2(-210.0, 18.0)
	_shaft_below_cover.size = Vector2(420.0, 340.0)
	_shaft_below_cover.color = Color(0.03, 0.05, 0.09, 0.0)
	_shaft_below_cover.z_index = -14
	_elevator_group.add_child(_shaft_below_cover)

	# Upward rushing air/wind streaks outside the elevator cage during free-fall!
	_elevator_wind = CPUParticles2D.new()
	_elevator_wind.position = Vector2(0.0, 40.0)
	_elevator_wind.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_elevator_wind.emission_rect_extents = Vector2(185.0, 12.0)
	_elevator_wind.emitting = false
	_elevator_wind.amount = 18
	_elevator_wind.lifetime = 0.72
	_elevator_wind.direction = Vector2(0.0, -1.0)
	_elevator_wind.spread = 4.0
	_elevator_wind.gravity = Vector2.ZERO
	_elevator_wind.initial_velocity_min = 380.0
	_elevator_wind.initial_velocity_max = 540.0
	_elevator_wind.scale_amount_min = 1.8
	_elevator_wind.scale_amount_max = 3.2
	_elevator_wind.color = Color(0.55, 0.85, 1.0, 0.45)
	_elevator_wind.z_index = -2
	_elevator_group.add_child(_elevator_wind)

	# Centered upper steel hoist cables extending cleanly from oversized cabin top hook
	for cx: float in [-5.0, 2.0]:
		var cable := ColorRect.new()
		cable.position = Vector2(cx, -420.0)
		cable.size = Vector2(3.0, 240.0)
		cable.color = Color(0.28, 0.35, 0.46, 1.0)
		cable.z_index = -1
		_elevator_group.add_child(cable)

	# OVERSIZED crisp pixel-art heavy freight elevator cabin: gray interior floor aligned EXACTLY on FLOOR_Y (above yellow hazard trim!)
	var elev_sp := Sprite2D.new()
	elev_sp.texture = load("res://assets/sprites/struct_elevator.png") as Texture2D
	elev_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	elev_sp.position = Vector2(0.0, -81.0)
	elev_sp.scale = Vector2(1.48, 1.24)
	elev_sp.z_index = 0
	_elevator_group.add_child(elev_sp)

	_elevator_beacon_glow = ColorRect.new()
	_elevator_beacon_glow.position = Vector2(-6.0, -133.0)
	_elevator_beacon_glow.size = Vector2(12.0, 9.0)
	_elevator_beacon_glow.color = Color(1.0, 0.62, 0.12, 0.0)
	_elevator_beacon_glow.z_index = 1
	_elevator_group.add_child(_elevator_beacon_glow)

	var led_bg := ColorRect.new()
	led_bg.position = Vector2(-58.0, -114.0)
	led_bg.size = Vector2(116.0, 14.0)
	led_bg.color = Color(0.03, 0.06, 0.12, 0.88)
	led_bg.z_index = 2
	_elevator_group.add_child(led_bg)

	_elevator_floor_label = Label.new()
	_elevator_floor_label.text = "LIFT SERVER  B1"
	_elevator_floor_label.position = Vector2(-58.0, -114.0)
	_elevator_floor_label.size = Vector2(116.0, 14.0)
	_elevator_floor_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_elevator_floor_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_elevator_floor_label.add_theme_font_size_override("font_size", 8)
	_elevator_floor_label.add_theme_color_override("font_color", Color(0.0, 0.94, 0.78))
	_elevator_floor_label.z_index = 3
	_elevator_group.add_child(_elevator_floor_label)

	_elevator_sparks = CPUParticles2D.new()
	_elevator_sparks.position = Vector2(-68.0, -114.0)
	_elevator_sparks.emitting = false
	_elevator_sparks.amount = 10
	_elevator_sparks.lifetime = 0.55
	_elevator_sparks.direction = Vector2(0.4, 1.0)
	_elevator_sparks.spread = 55.0
	_elevator_sparks.gravity = Vector2(0, 320)
	_elevator_sparks.initial_velocity_min = 45.0
	_elevator_sparks.initial_velocity_max = 125.0
	_elevator_sparks.color = Color(1.0, 0.78, 0.2, 0.95)
	_elevator_sparks.z_index = 3
	_elevator_group.add_child(_elevator_sparks)

	_elevator_debris = CPUParticles2D.new()
	_elevator_debris.position = Vector2(0.0, -124.0)
	_elevator_debris.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_elevator_debris.emission_rect_extents = Vector2(88.0, 4.0)
	_elevator_debris.emitting = false
	_elevator_debris.amount = 10
	_elevator_debris.lifetime = 1.05
	_elevator_debris.direction = Vector2(0, 1)
	_elevator_debris.gravity = Vector2(0, 260)
	_elevator_debris.scale_amount_min = 2.0
	_elevator_debris.scale_amount_max = 3.5
	_elevator_debris.color = Color(0.42, 0.5, 0.62, 0.9)
	_elevator_debris.z_index = 3
	_elevator_group.add_child(_elevator_debris)

	# Sliding cyberpunk steel elevator doors aligned flush with oversized cabin jambs & gray deck!
	_elev_door_left = Sprite2D.new()
	_elev_door_left.texture = load("res://assets/sprites/elevator_door_left.png") as Texture2D
	_elev_door_left.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_elev_door_left.position = Vector2(-132.0, -51.0)
	_elev_door_left.scale = Vector2(0.92, 1.54)
	_elev_door_left.modulate.a = 0.0
	_elev_door_left.z_index = 9
	_elevator_group.add_child(_elev_door_left)

	_elev_door_right = Sprite2D.new()
	_elev_door_right.texture = load("res://assets/sprites/elevator_door_right.png") as Texture2D
	_elev_door_right.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_elev_door_right.position = Vector2(102.0, -51.0)
	_elev_door_right.scale = Vector2(0.92, 1.54)
	_elev_door_right.z_index = 9
	_elevator_group.add_child(_elev_door_right)

	# Textured steel bulkhead covering Stage 3 BEFORE lift arrives (placed outside shaft exterior at +165 so shaft walls show cleanly when falling!)
	_right_shroud = ColorRect.new()
	_right_shroud.position = Vector2(elev_x + 126.0, -180.0)
	_right_shroud.size = Vector2(2750.0, FLOOR_Y + 460.0)
	_right_shroud.color = Color(0.06, 0.09, 0.14, 1.0)
	_right_shroud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right_shroud.z_index = 11
	add_child(_right_shroud)
	if girder_tex:
		for gy in range(0, 440, 32):
			var g_sp := Sprite2D.new()
			g_sp.texture = girder_tex
			g_sp.region_enabled = true
			g_sp.region_rect = Rect2(64, 0, 32, 32)
			g_sp.centered = false
			g_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			g_sp.position = Vector2(4.0, 120.0 + gy)
			g_sp.modulate = Color(0.75, 0.82, 0.95, 0.85)
			_right_shroud.add_child(g_sp)

	_shaft_mask_left = ColorRect.new()
	_shaft_mask_left.position = Vector2(-200.0, -180.0)
	_shaft_mask_left.size = Vector2(elev_x - 210.0 + 200.0, FLOOR_Y + 460.0)
	_shaft_mask_left.color = Color(0.06, 0.08, 0.13, 1.0)
	_shaft_mask_left.modulate.a = 0.0
	_shaft_mask_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shaft_mask_left.z_index = 12
	add_child(_shaft_mask_left)
	if girder_tex:
		for gy in range(0, 440, 32):
			var l_sp := Sprite2D.new()
			l_sp.texture = girder_tex
			l_sp.region_enabled = true
			l_sp.region_rect = Rect2(64, 0, 32, 32)
			l_sp.centered = false
			l_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			l_sp.position = Vector2(elev_x + 200.0 - 210.0 - 34.0, 120.0 + gy)
			_shaft_mask_left.add_child(l_sp)

	_shaft_mask_right = ColorRect.new()
	_shaft_mask_right.position = Vector2(elev_x + 190.0, -180.0)
	_shaft_mask_right.size = Vector2(2750.0, FLOOR_Y + 460.0)
	_shaft_mask_right.color = Color(0.06, 0.08, 0.13, 1.0)
	_shaft_mask_right.modulate.a = 0.0
	_shaft_mask_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shaft_mask_right.z_index = 12
	add_child(_shaft_mask_right)

	var elev_entry := Area2D.new()
	elev_entry.collision_layer = 8
	elev_entry.collision_mask = 1
	var ec := CollisionShape2D.new()
	var es := RectangleShape2D.new()
	es.size = Vector2(148.0, 140.0)
	ec.shape = es
	ec.position = Vector2(elev_x + 4.0, FLOOR_Y - 70.0)
	elev_entry.add_child(ec)
	add_child(elev_entry)
	elev_entry.body_entered.connect(_on_elevator_entered)

	_spawn_terminal("under_q05", Vector2(elev_x + 56.0, FLOOR_Y))
	_set_terminal_ready_visual("under_q05", false)

	# Solid Floor B4 steel exit walkway linking elevator cabin threshold seamlessly onto Stage 3 floor once unlocked!
	_elevator_exit_bridge = Node2D.new()
	_elevator_exit_bridge.position = Vector2(elev_x + 116.0, FLOOR_Y)
	_elevator_exit_bridge.z_index = 2
	_elevator_exit_bridge.modulate.a = 0.0
	add_child(_elevator_exit_bridge)
	if girder_tex:
		for bx_idx in 4:
			var top_sp := Sprite2D.new()
			top_sp.texture = girder_tex
			top_sp.region_enabled = true
			top_sp.region_rect = Rect2(0, 0, 32, 32)
			top_sp.centered = false
			top_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			top_sp.position = Vector2(bx_idx * 32.0, 0.0)
			_elevator_exit_bridge.add_child(top_sp)
			var sub_sp := Sprite2D.new()
			sub_sp.texture = girder_tex
			sub_sp.region_enabled = true
			sub_sp.region_rect = Rect2(64, 0, 32, 32)
			sub_sp.centered = false
			sub_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sub_sp.position = Vector2(bx_idx * 32.0, 32.0)
			_elevator_exit_bridge.add_child(sub_sp)

	var gate := _spawn_security_gate(Vector2(1505.0, FLOOR_Y))
	_elevator_gate_body = gate["body"] as StaticBody2D
	_elevator_gate_back = gate["back"] as Sprite2D
	_elevator_gate_front = gate["front"] as Sprite2D
	# Align gate blocker well INSIDE right jamb (world x ~ 1383) so player NEVER overlaps or hides inside _elev_door_right!
	_elevator_gate_body.position.x = -122.0
	_elevator_gate_back.visible = false
	_elevator_gate_front.visible = false


# ============================================================================
# STAGE 3: THE DATA LEVIATHAN GRAND SERVER GAUNTLET (x = 1520..3980 — Quiz 6!)
# ============================================================================
func _build_data_leviathan_hall() -> void:
	var terminal_x := 3440.0
	var door_x := 3745.0

	# 6 Towering Datacenter Server Racks lining the grand chamber!
	var rack_tex := load("res://assets/sprites/server_rack_tall.png") as Texture2D
	var rack_xs: Array[float] = [1665.0, 2220.0, 2780.0, 3290.0, 3570.0, 3670.0]
	for rx: float in rack_xs:
		var sp := Sprite2D.new()
		sp.texture = rack_tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.position = Vector2(rx, FLOOR_Y - 98.0)
		sp.z_index = -10
		add_child(sp)

		var status_strip := ColorRect.new()
		status_strip.position = Vector2(rx - 22.0, FLOOR_Y - 186.0)
		status_strip.size = Vector2(44.0, 6.0)
		status_strip.color = Color(1.0, 0.22, 0.34, 0.9)
		status_strip.z_index = -9
		add_child(status_strip)
		_server_rack_leds.append(status_strip)

	# --- OBSTACLES ALONG THE LONG CORRIDOR TO TERMINAL (x = 1860..3240) ---
	# Pit 1 (1860..2100): 2 permanently collapsing cracked bridge slabs!
	_spawn_stage3_collapsing_slab(Vector2(1892.0, FLOOR_Y), 84.0)
	_spawn_stage3_collapsing_slab(Vector2(2002.0, FLOOR_Y), 80.0)

	# Deck B (2100..2340): Elevated hover platform + timed laser + sparking electric floor cable!
	_spawn_hall_collapsing_platform(Vector2(2155.0, FLOOR_Y - 52.0), 86.0)
	_spawn_stage3_laser(Vector2(2175.0, FLOOR_Y), 0.2, false)
	_spawn_stage3_electric_cable(Vector2(2260.0, FLOOR_Y), 0.6)

	# Pit 2 (2340..2700): Oscillating hover maintenance platform + permanent cracked slab!
	_spawn_stage3_hover_platform(Vector2(2440.0, FLOOR_Y - 6.0), 88.0, 48.0, 1.55)
	_spawn_stage3_collapsing_slab(Vector2(2576.0, FLOOR_Y), 86.0)

	# Deck C (2700..3000): Overhead laser gates + patrolling cargo crate + sparking electric floor conduit!
	_spawn_stage3_laser(Vector2(2775.0, FLOOR_Y), 1.1, false)
	_spawn_stage3_cargo_obstacle(Vector2(2860.0, FLOOR_Y), 44.0, 32.0, 44.0, 1.9)
	_spawn_stage3_laser(Vector2(2945.0, FLOOR_Y), 2.2, false)

	# Pit 3 (3000..3240): Cracked slab + hovering platform leading into Final Boss Chamber!
	_spawn_stage3_collapsing_slab(Vector2(3028.0, FLOOR_Y), 82.0)
	_spawn_stage3_hover_platform(Vector2(3162.0, FLOOR_Y - 6.0), 84.0, 34.0, 1.75)

	# Deck D (Boss Chamber around x = 3440): Elevated collapsing dodge platforms flanking terminal!
	for px: float in [3295.0, 3555.0]:
		_spawn_hall_collapsing_platform(Vector2(px, FLOOR_Y - 48.0), 86.0)

	# THE COLOSSAL ANIMATED DATA LEVIATHAN (awakens ahead in Stage 3 & stalks toward Terminal!)
	_leviathan = Node2D.new()
	_leviathan.name = "DataLeviathan"
	_leviathan.set_script(LEVIATHAN_SCRIPT)
	_leviathan.position = Vector2(2145.0, FLOOR_Y - 128.0)
	_leviathan.set("camera", camera)
	add_child(_leviathan)
	_leviathan.connect("player_hit", _on_leviathan_hit_player)
	_leviathan.connect("floor_slam_impact", _on_leviathan_floor_slam)

	# Main Terminal at the FAR END of the Data Leviathan Gauntlet (Quiz 6!)
	_spawn_terminal("under_q06", Vector2(terminal_x, FLOOR_Y))

	# Entry sensor to trigger intense Boss Music + Camera Zoom-In onto Data Leviathan!
	var hall_entry := Area2D.new()
	hall_entry.collision_layer = 8
	hall_entry.collision_mask = 1
	var h_col := CollisionShape2D.new()
	var h_sh := RectangleShape2D.new()
	h_sh.size = Vector2(76.0, 140.0)
	h_col.shape = h_sh
	h_col.position = Vector2(1610.0, FLOOR_Y - 70.0)
	hall_entry.add_child(h_col)
	add_child(hall_entry)
	hall_entry.body_entered.connect(_on_leviathan_hall_entered)

	# Giant Armored Vault Blast Door to System Core (clean transparent silhouette, ZERO gray box!)
	var vault_holder := Node2D.new()
	vault_holder.position = Vector2(door_x, FLOOR_Y)
	add_child(vault_holder)

	_vault_glow_portal = ColorRect.new()
	_vault_glow_portal.position = Vector2(-46.0, -104.0)
	_vault_glow_portal.size = Vector2(92.0, 102.0)
	_vault_glow_portal.color = Color(0.0, 0.85, 0.75, 0.0)
	_vault_glow_portal.z_index = 1
	vault_holder.add_child(_vault_glow_portal)

	_vault_left_leaf = Sprite2D.new()
	_vault_left_leaf.texture = load("res://assets/sprites/struct_vault_left.png") as Texture2D
	_vault_left_leaf.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_vault_left_leaf.position = Vector2(-33.0, -66.0)
	_vault_left_leaf.z_index = 2
	vault_holder.add_child(_vault_left_leaf)

	_vault_right_leaf = Sprite2D.new()
	_vault_right_leaf.texture = load("res://assets/sprites/struct_vault_right.png") as Texture2D
	_vault_right_leaf.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_vault_right_leaf.position = Vector2(33.0, -66.0)
	_vault_right_leaf.z_index = 9
	vault_holder.add_child(_vault_right_leaf)

	_vault_body = _add_solid_rect(Vector2(door_x, FLOOR_Y - 64.0), Vector2(46.0, 128.0))

	_exit_trigger = Area2D.new()
	_exit_trigger.collision_layer = 8
	_exit_trigger.collision_mask = 1
	var ex_col := CollisionShape2D.new()
	var ex_sh := RectangleShape2D.new()
	ex_sh.size = Vector2(90.0, 120.0)
	ex_col.shape = ex_sh
	ex_col.position = Vector2(door_x + 92.0, FLOOR_Y - 60.0)
	_exit_trigger.add_child(ex_col)
	add_child(_exit_trigger)
	_exit_trigger.body_entered.connect(_on_exit_entered)


func _spawn_stage3_collapsing_slab(top_left: Vector2, width: float) -> void:
	var holder := Node2D.new()
	holder.position = top_left
	holder.z_index = -2
	add_child(holder)

	var vis := Node2D.new()
	holder.add_child(vis)

	var slab_tex := load("res://assets/sprites/bridge_slab_cracked.png") as Texture2D
	if slab_tex:
		var sp := Sprite2D.new()
		sp.texture = slab_tex
		sp.centered = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.scale = Vector2(width / 96.0, 1.0)
		sp.position = Vector2(0.0, -2.0)
		vis.add_child(sp)

	# Subtle crumbling dust trickle under cracked slab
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
	vis.add_child(trickle)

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

	_stage3_slabs.append({
		"vis": vis,
		"col": col,
		"left_x": top_left.x,
		"width": width,
		"state": "solid",
		"timer": 0.0,
	})


func _spawn_stage3_hover_platform(center_pos: Vector2, width: float, move_range: float, speed: float) -> void:
	var plat := AnimatableBody2D.new()
	plat.collision_layer = 2
	plat.sync_to_physics = true
	plat.position = center_pos
	plat.z_index = -1
	add_child(plat)

	var plat_tex := load("res://assets/sprites/bridge_hover_platform.png") as Texture2D
	if plat_tex:
		var sp := Sprite2D.new()
		sp.texture = plat_tex
		sp.centered = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.scale = Vector2(width / 96.0, 1.0)
		sp.position = Vector2(-width * 0.5, -1.0)
		plat.add_child(sp)

	var top_lip := ColorRect.new()
	top_lip.position = Vector2(-width * 0.5, -1.0)
	top_lip.size = Vector2(width, 2.5)
	top_lip.color = Color(0.35, 0.98, 1.0, 0.96)
	plat.add_child(top_lip)
	for tx: float in [-width * 0.3, width * 0.3]:
		var thruster := ColorRect.new()
		thruster.position = Vector2(tx - 6.0, 13.0)
		thruster.size = Vector2(12.0, 4.0)
		thruster.color = Color(0.18, 0.94, 1.0, 0.62)
		plat.add_child(thruster)

	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(width, 14.0)
	col.shape = sh
	col.position = Vector2(0.0, 7.0)
	plat.add_child(col)

	_stage3_hover_plats.append({
		"node": plat,
		"origin_x": center_pos.x,
		"range": move_range,
		"speed": speed,
	})


func _spawn_stage3_electric_cable(floor_pos: Vector2, phase: float) -> void:
	var holder := Node2D.new()
	holder.position = floor_pos
	holder.z_index = 4
	add_child(holder)

	var warn_strip := ColorRect.new()
	warn_strip.position = Vector2(-20.0, -5.0)
	warn_strip.size = Vector2(40.0, 5.0)
	warn_strip.color = Color(1.0, 0.18, 0.30, 0.38)
	holder.add_child(warn_strip)

	var bolt := Line2D.new()
	bolt.width = 7.0
	bolt.default_color = Color(1.0, 0.18, 0.30, 0.0)
	bolt.points = PackedVector2Array([Vector2(0.0, -64.0), Vector2(-9.0, -40.0), Vector2(9.0, -18.0), Vector2(0.0, -2.0)])
	holder.add_child(bolt)

	var core := Line2D.new()
	core.width = 2.5
	core.default_color = Color(1.0, 0.92, 0.85, 0.0)
	core.points = bolt.points
	holder.add_child(core)

	var sparks := CPUParticles2D.new()
	sparks.position = Vector2(0.0, -10.0)
	sparks.emitting = false
	sparks.amount = 20
	sparks.lifetime = 0.4
	sparks.direction = Vector2(0.0, -1.0)
	sparks.spread = 80.0
	sparks.gravity = Vector2(0.0, 300.0)
	sparks.initial_velocity_min = 40.0
	sparks.initial_velocity_max = 120.0
	sparks.scale_amount_min = 2.0
	sparks.scale_amount_max = 3.5
	sparks.color = Color(1.0, 0.28, 0.34, 1.0)
	holder.add_child(sparks)

	var area := Area2D.new()
	area.collision_layer = 4
	area.collision_mask = 1
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(26.0, 52.0)
	col.shape = sh
	col.position = Vector2(0.0, -26.0)
	col.disabled = true
	area.add_child(col)
	holder.add_child(area)
	area.body_entered.connect(func(b: Node2D) -> void:
		if not b.is_in_group("player") or bool(_solved.get("under_q06", false)) or GameState.active_quiz_open or _handling_death:
			return
		if _player.invulnerable_time > 0.0:
			return
		AudioManager.play_sfx("laser_fire", 0.06)
		if camera:
			camera.add_trauma(0.45)
		_player.play_hurt(Vector2(-85.0, -145.0), 0.42)
		_apply_underground_damage()
	)

	_stage3_cables.append({
		"phase": phase,
		"warn": warn_strip,
		"bolt": bolt,
		"core": core,
		"sparks": sparks,
		"col": col,
	})


func _spawn_stage3_laser(pos: Vector2, phase: float, horizontal: bool) -> void:
	var laser := Node2D.new()
	laser.set_script(LASER_SCENE)
	laser.position = pos
	laser.set("laser_type", 0 if horizontal else 1)
	laser.set("beam_length", 88.0)
	laser.set("phase_offset", phase)
	laser.set("warning_duration", 1.05)
	laser.set("active_duration", 1.0)
	laser.set("recovery_duration", 1.45)
	laser.z_index = 4
	add_child(laser)
	laser.connect("player_hit", func(_l: Node2D) -> void:
		if bool(_solved.get("under_q06", false)) or GameState.active_quiz_open or _handling_death or _player.invulnerable_time > 0.0:
			return
		AudioManager.play_sfx("laser_fire", 0.05)
		if camera:
			camera.add_trauma(0.45)
		_player.play_hurt(Vector2(-85.0, -140.0), 0.42)
		_apply_underground_damage()
	)
	_stage3_lasers.append(laser)


func _spawn_stage3_cargo_obstacle(pos: Vector2, w: float, h: float, move_range: float, speed: float) -> void:
	var holder := Node2D.new()
	holder.position = pos
	holder.z_index = 2
	add_child(holder)

	var crate_tex := load("res://assets/sprites/prop_cargo_crate.png") as Texture2D
	if crate_tex:
		var sp := Sprite2D.new()
		sp.texture = crate_tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.position = Vector2(0.0, -h * 0.5)
		sp.scale = Vector2(w / 48.0, h / 36.0)
		sp.modulate = Color(1.06, 0.88, 0.86, 1.0)
		holder.add_child(sp)

	# Organic overloaded red-orange electric sparks signal live hazard naturally without flat bars
	var sparks := CPUParticles2D.new()
	sparks.position = Vector2(0.0, -h * 0.58)
	sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	sparks.emission_rect_extents = Vector2(w * 0.42, h * 0.32)
	sparks.emitting = true
	sparks.amount = 10
	sparks.lifetime = 0.36
	sparks.direction = Vector2(0.0, -1.0)
	sparks.spread = 120.0
	sparks.gravity = Vector2(0.0, 160.0)
	sparks.initial_velocity_min = 24.0
	sparks.initial_velocity_max = 68.0
	sparks.scale_amount_min = 1.6
	sparks.scale_amount_max = 2.8
	sparks.color = Color(1.0, 0.28, 0.30, 0.96)
	holder.add_child(sparks)

	var area := Area2D.new()
	area.collision_layer = 4
	area.collision_mask = 1
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(w - 8.0, h - 4.0)
	col.shape = sh
	col.position = Vector2(0.0, -h * 0.5)
	area.add_child(col)
	holder.add_child(area)
	area.body_entered.connect(func(b: Node2D) -> void:
		if not b.is_in_group("player") or bool(_solved.get("under_q06", false)) or GameState.active_quiz_open or _handling_death:
			return
		if _player.invulnerable_time > 0.0:
			return
		AudioManager.play_sfx("boss_slam", 0.1)
		if camera:
			camera.add_trauma(0.4)
		_player.play_hurt(Vector2(-75.0, -145.0), 0.38)
		_apply_underground_damage()
	)

	_stage3_crates.append({
		"node": holder,
		"origin_x": pos.x,
		"range": move_range,
		"speed": speed,
		"col": col,
	})


func _spawn_hall_collapsing_platform(top_left: Vector2, width: float) -> void:
	var holder := Node2D.new()
	holder.position = top_left
	holder.z_index = -2
	add_child(holder)

	var vis := Node2D.new()
	holder.add_child(vis)

	var plat_tex := load("res://assets/sprites/bridge_slab_cracked.png") as Texture2D
	if plat_tex:
		var sp := Sprite2D.new()
		sp.texture = plat_tex
		sp.centered = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.scale = Vector2(width / 96.0, 0.78)
		sp.position = Vector2(0.0, -2.0)
		vis.add_child(sp)

	# Subtle crumbling dust trickle naturally distinguishes collapsing platform from solid hover platform
	var trickle := CPUParticles2D.new()
	trickle.position = Vector2(width * 0.5, 16.0)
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
	vis.add_child(trickle)

	var body := StaticBody2D.new()
	body.collision_layer = 2
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(width, 10.0)
	col.shape = sh
	col.one_way_collision = true
	col.position = Vector2(width * 0.5, 5.0)
	body.add_child(col)
	holder.add_child(body)

	_hall_collapsing_plats.append({
		"center_x": top_left.x + width * 0.5,
		"vis": vis,
		"col": col,
		"state": "solid",
		"timer": 0.0,
	})


func _on_leviathan_hall_entered(body: Node2D) -> void:
	if _leviathan_hall_entered or not body.is_in_group("player"):
		return
	_leviathan_hall_entered = true
	AudioManager.play_bgm("leviathan_boss", 0.35)
	AudioManager.play_sfx("alarm", -0.05)
	AudioManager.play_sfx("boss_slam", -0.04)
	if hud:
		hud.set_gameplay_controls_allowed(false)
		hud.set_objective("AWAS! DATA LEVIATHAN BANGKIT — TEROBOS KE TERMINAL DI UJUNG KANAN!")
	_player.controls_locked = true
	_player.reset_virtual_inputs()

	if camera and is_instance_valid(_leviathan):
		camera.add_trauma(0.78)
		camera.tween_focus(_leviathan.global_position + Vector2(0.0, -12.0), Vector2(2.38, 2.38), 0.72)

	await get_tree().create_timer(1.15).timeout
	if not is_inside_tree():
		return

	if camera:
		camera.return_to_follow(Vector2(1.88, 1.88), 0.65)
	if is_instance_valid(_leviathan):
		_leviathan.set("is_active", true)
	_player.controls_locked = false
	if hud:
		hud.set_gameplay_controls_allowed(true)


func _on_leviathan_floor_slam(slam_world_x: float) -> void:
	# Nearby hall platforms tremble & briefly collapse when the monster slams the floor!
	for entry: Dictionary in _hall_collapsing_plats:
		if str(entry["state"]) == "solid" and absf(float(entry["center_x"]) - slam_world_x) < 165.0:
			entry["state"] = "shaking"
			entry["timer"] = 0.65


func _on_leviathan_hit_player(_attack_name: String) -> void:
	if GameState.active_quiz_open or bool(_solved.get("under_q06", false)) or _handling_death:
		return
	if _player.invulnerable_time > 0.0:
		return
	AudioManager.play_sfx("capture", 0.06)
	if camera:
		camera.add_trauma(0.55)
	var lev_x := _leviathan.global_position.x if is_instance_valid(_leviathan) else 2145.0
	var kb_dir := -1.0 if _player.global_position.x < lev_x else 1.0
	_player.play_hurt(Vector2(kb_dir * 85.0, -145.0), 0.45)
	_apply_underground_damage()


# ============================================================================
# SHARED PROPS, PLAYER & UPDATE LOOP
# ============================================================================
func _spawn_terminal(question_id: String, pos: Vector2) -> void:
	var holder := Node2D.new()
	holder.position = pos
	holder.z_index = 1
	add_child(holder)

	var err_tex := load("res://assets/sprites/prop_terminal_error.png") as Texture2D
	var term_tex := err_tex if err_tex else (load("res://assets/sprites/prop_terminal.png") as Texture2D)
	if term_tex:
		var sp := Sprite2D.new()
		sp.name = "Sprite"
		sp.texture = term_tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.position = Vector2(0.0, -46.0)
		holder.add_child(sp)

	var area := Area2D.new()
	area.collision_layer = 8
	area.collision_mask = 1
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(46.0, 72.0)
	col.shape = sh
	col.position = Vector2(0.0, -36.0)
	area.add_child(col)
	holder.add_child(area)

	area.body_entered.connect(_on_terminal_touched.bind(question_id))
	_terminals[question_id] = holder


func _set_terminal_ready_visual(_question_id: String, _ready: bool) -> void:
	pass


func _spawn_security_gate(pos: Vector2) -> Dictionary:
	var holder := Node2D.new()
	holder.position = pos
	add_child(holder)

	var back_sp := Sprite2D.new()
	back_sp.texture = _gate_locked_tex
	back_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	back_sp.position = Vector2(0.0, -68.0)
	back_sp.z_index = 2
	holder.add_child(back_sp)

	var front_sp := Sprite2D.new()
	front_sp.texture = _gate_open_front_tex
	front_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	front_sp.position = Vector2(0.0, -68.0)
	front_sp.z_index = 9
	front_sp.visible = false
	holder.add_child(front_sp)

	var body := _add_solid_rect(Vector2(pos.x, pos.y - 68.0), Vector2(24.0, 136.0))
	return {"holder": holder, "back": back_sp, "front": front_sp, "body": body}


func _spawn_player() -> void:
	_player = PLAYER_SCENE.instantiate() as PlayerController
	_player.position = Vector2(88.0, FLOOR_Y)
	_player.auto_run_mode = false
	_player.allow_jump = true
	_player.z_index = 6
	add_child(_player)


func _build_objective_arrow() -> void:
	_objective_arrow = Polygon2D.new()
	_objective_arrow.polygon = PackedVector2Array([
		Vector2(-7, -9), Vector2(7, -9), Vector2(0, 2)
	])
	_objective_arrow.color = Color(0.18, 1.0, 0.62, 0.96)
	_objective_arrow.z_index = 18
	add_child(_objective_arrow)
	_active_target_pos = Vector2(965.0, FLOOR_Y - 72.0)


func _process(delta: float) -> void:
	_anim_t += delta
	if _objective_arrow and _objective_arrow.visible:
		_objective_arrow.position = _active_target_pos + Vector2(0.0, sin(_anim_t * 6.0) * 4.5)

	# --- STAGE 1: RUNAWAY DATA TRAIN PURSUIT & MOVING TRACK CARGO ---
	var stage1_running: bool = _train_active and (not _train_stopped) and (not GameState.active_quiz_open) and (not GameState.active_dialogue_open) and (not _handling_death)
	if stage1_running and is_instance_valid(_train_node):
		if _train_node.position.x < 730.0:
			_train_node.position.x += _train_speed * delta
		_train_node.position.y = FLOOR_Y + roundf(sin(_anim_t * 36.0) * 1.2)
		_train_rumble_timer -= delta
		if _train_rumble_timer <= 0.0:
			_train_rumble_timer = 0.55
			if camera:
				camera.add_trauma(0.16)
		_train_alarm_timer -= delta
		if _train_alarm_timer <= 0.0:
			_train_alarm_timer = 2.4
			AudioManager.play_sfx("alarm", -0.15)

		# Update clean train incoming alert banner & left-edge proximity indicator
		if _train_alert_timer > 0.0:
			_train_alert_timer = maxf(0.0, _train_alert_timer - delta)
			if is_instance_valid(_train_alert_banner):
				_train_alert_banner.visible = _train_alert_timer > 0.0
				var fade_a := clampf(_train_alert_timer / 0.45, 0.0, 1.0)
				_train_alert_banner.modulate.a = fade_a * (0.72 + 0.28 * absf(sin(_anim_t * 10.0)))
		if is_instance_valid(_player) and is_instance_valid(_train_left_edge):
			var train_front_x := _train_node.position.x + 112.0
			var dist_px := _player.global_position.x - train_front_x
			var show_edge := dist_px > 24.0 and _player.global_position.x < 1050.0
			_train_left_edge.visible = show_edge
			if show_edge:
				var dist_m := maxi(1, roundi(dist_px / 24.0))
				_train_left_edge_label.text = "◀ ⚠ KERETA  %dm" % dist_m
				var urgency := clampf(1.0 - (dist_px / 360.0), 0.15, 1.0)
				var pulse := 0.55 + 0.45 * absf(sin(_anim_t * (6.0 + urgency * 10.0)))
				_train_left_edge.modulate.a = pulse
				if is_instance_valid(_train_left_glow):
					_train_left_glow.color.a = (0.08 + 0.24 * urgency) * pulse
			elif is_instance_valid(_train_left_glow):
				_train_left_glow.color.a = 0.0
	else:
		if is_instance_valid(_train_alert_banner) and (_train_stopped or GameState.active_quiz_open or GameState.active_dialogue_open):
			_train_alert_banner.visible = false
		if is_instance_valid(_train_left_edge):
			_train_left_edge.visible = false
		if is_instance_valid(_train_left_glow):
			_train_left_glow.color.a = 0.0

		# Trigger 2 overhead falling server crates as player sprints down the subway track!
		if is_instance_valid(_player):
			if not _falling_debris_triggered[0] and _player.global_position.x > 315.0:
				_falling_debris_triggered[0] = true
				call_deferred("_spawn_elevator_falling_crate", 405.0)
			if not _falling_debris_triggered[1] and _player.global_position.x > 610.0:
				_falling_debris_triggered[1] = true
				call_deferred("_spawn_elevator_falling_crate", 690.0)

	# Moving track server crates
	var stage1_obstacles_active: bool = (not bool(_solved.get("under_q04", false))) and (not GameState.active_quiz_open)
	for mc: Dictionary in _moving_crates:
		var node := mc["node"] as Node2D
		var col := mc["col"] as CollisionShape2D
		col.disabled = not stage1_obstacles_active
		if stage1_obstacles_active and float(mc["range"]) > 0.0:
			node.position.x = float(mc["origin_x"]) + sin(_anim_t * float(mc["speed"])) * float(mc["range"])

	# --- STAGE 2: REAL SCROLLING UNDERGROUND ELEVATOR SHAFT ANIMATION ---
	if _elevator_started and not _elevator_stabilized:
		var blink := 0.35 + 0.65 * absf(sin(_anim_t * 9.0))
		_elevator_beacon_glow.color = Color(1.0, 0.5, 0.1, blink)
		for slice in _shaft_scroll_slices:
			slice.position.y -= _elevator_speed * delta
			if slice.position.y < -360.0:
				slice.position.y += 1080.0
		for rail_sp in _shaft_rail_slices:
			rail_sp.position.y -= _elevator_speed * 1.15 * delta
			if rail_sp.position.y < -384.0:
				rail_sp.position.y += 768.0
		if is_instance_valid(_player) and not _player.controls_locked:
			_player.position.x = clampf(_player.position.x, 1236.0, 1364.0)

	# --- STAGE 3: DATA LEVIATHAN CORRIDOR HAZARDS, STALKING BOSS & FALLING PIT CHECK ---
	var stage3_paused := GameState.active_quiz_open or GameState.active_dialogue_open or _handling_death or bool(_solved.get("under_q06", false))

	if _leviathan_hall_entered and is_instance_valid(_leviathan) and not bool(_leviathan.get("is_defeated")) and is_instance_valid(_player):
		if not stage3_paused:
			var desired_lx := clampf(_player.global_position.x + 175.0, 2145.0, 3440.0)
			_leviathan.position.x = lerpf(_leviathan.position.x, desired_lx, clampf(delta * 1.45, 0.0, 1.0))

	if not stage3_paused:
		for entry: Dictionary in _stage3_slabs:
			var st := str(entry["state"])
			var vis := entry["vis"] as Node2D
			var col := entry["col"] as CollisionShape2D
			if st == "solid" and is_instance_valid(_player) and _player.is_on_floor():
				var lx := float(entry.get("left_x", 0.0))
				var sw := float(entry.get("width", 80.0))
				if absf(_player.global_position.y - FLOOR_Y) <= 6.0 and _player.global_position.x >= lx + 4.0 and _player.global_position.x <= lx + sw - 4.0:
					entry["state"] = "shaking"
					entry["timer"] = 0.72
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
					var drop_tw := create_tween().set_parallel(true)
					drop_tw.tween_property(vis, "position:y", 145.0, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
					drop_tw.tween_property(vis, "rotation", 0.22, 0.42)
					drop_tw.tween_property(vis, "modulate:a", 0.0, 0.38)

		for hp: Dictionary in _stage3_hover_plats:
			var node := hp["node"] as AnimatableBody2D
			node.position.x = float(hp["origin_x"]) + sin(_anim_t * float(hp["speed"])) * float(hp["range"])

	for c: Dictionary in _stage3_cables:
		var warn := c["warn"] as ColorRect
		var bolt := c["bolt"] as Line2D
		var core := c["core"] as Line2D
		var sparks := c["sparks"] as CPUParticles2D
		var col := c["col"] as CollisionShape2D
		if stage3_paused:
			warn.color.a = 0.0
			bolt.default_color.a = 0.0
			core.default_color.a = 0.0
			sparks.emitting = false
			col.disabled = true
			continue
		var t_cyc := fposmod(_anim_t + float(c["phase"]), 2.6)
		if t_cyc < 1.05:
			warn.color.a = 0.36
			bolt.default_color.a = 0.0
			core.default_color.a = 0.0
			sparks.emitting = false
			col.disabled = true
		elif t_cyc < 1.75:
			warn.color.a = 0.55 + 0.45 * absf(sin(_anim_t * 18.0))
			bolt.default_color.a = 0.22 * absf(sin(_anim_t * 28.0))
			core.default_color.a = 0.0
			sparks.emitting = false
			col.disabled = true
		else:
			warn.color.a = 0.95
			bolt.default_color.a = 0.88
			core.default_color.a = 1.0
			sparks.emitting = true
			col.disabled = false
			var jx1 := sin(_anim_t * 79.0 + float(c["phase"])) * 10.0
			var jx2 := cos(_anim_t * 95.0) * 11.0
			bolt.points = PackedVector2Array([Vector2(0.0, -64.0), Vector2(jx1, -42.0), Vector2(-jx2, -20.0), Vector2(jx1 * 0.5, -2.0)])
			core.points = bolt.points

	for mc: Dictionary in _stage3_crates:
		var node := mc["node"] as Node2D
		var col := mc["col"] as CollisionShape2D
		col.disabled = stage3_paused
		if not stage3_paused and float(mc["range"]) > 0.0:
			node.position.x = float(mc["origin_x"]) + sin(_anim_t * float(mc["speed"])) * float(mc["range"])

	for ls: Node2D in _stage3_lasers:
		if is_instance_valid(ls):
			ls.set("disabled", bool(_solved.get("under_q06", false)))
			ls.set("paused_for_quiz", GameState.active_quiz_open or GameState.active_dialogue_open or _handling_death)

	if not stage3_paused and is_instance_valid(_player) and _player.global_position.y > STAGE3_CHASM_FALL_Y:
		GameState.lose_life(maxi(1, GameState.lives))
		_handle_underground_death_respawn()

	if not GameState.active_quiz_open and not GameState.active_dialogue_open:
		for entry: Dictionary in _hall_collapsing_plats:
			var st := str(entry["state"])
			var vis := entry["vis"] as Node2D
			var col := entry["col"] as CollisionShape2D
			if st == "shaking":
				entry["timer"] = float(entry["timer"]) - delta
				vis.position.x = sin(_anim_t * 54.0) * 2.5
				if float(entry["timer"]) <= 0.0:
					entry["state"] = "fallen"
					entry["timer"] = 2.6
					col.disabled = true
					vis.position.x = 0.0
					var d_tw := create_tween().set_parallel(true)
					d_tw.tween_property(vis, "position:y", 65.0, 0.35)
					d_tw.tween_property(vis, "modulate:a", 0.0, 0.35)
			elif st == "fallen":
				entry["timer"] = float(entry["timer"]) - delta
				if float(entry["timer"]) <= 0.0:
					entry["state"] = "solid"
					col.disabled = false
					vis.position = Vector2.ZERO
					vis.modulate.a = 1.0


func _apply_underground_damage() -> void:
	if _handling_death:
		return
	if GameState.lose_life(1):
		call_deferred("_handle_underground_death_respawn")


func _handle_underground_death_respawn() -> void:
	if _handling_death:
		return
	Engine.time_scale = 1.0
	_handling_death = true
	_player.controls_locked = true
	_player.reset_virtual_inputs()
	AudioManager.play_sfx("capture", -0.05)
	if camera:
		camera.add_trauma(0.75)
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
	for entry: Dictionary in _stage3_slabs:
		entry["state"] = "solid"
		entry["timer"] = 0.0
		var col := entry["col"] as CollisionShape2D
		var vis := entry["vis"] as Node2D
		if is_instance_valid(col):
			col.disabled = false
		if is_instance_valid(vis):
			vis.position = Vector2.ZERO
			vis.rotation = 0.0
			vis.modulate.a = 1.0

	if not bool(_solved.get("under_q04", false)):
		_player.position = Vector2(88.0, FLOOR_Y)
		_train_node.position = Vector2(-260.0, FLOOR_Y)
		_falling_debris_triggered = [false, false]
		_trigger_train_incoming_alert()
	elif not bool(_solved.get("under_q05", false)):
		_player.position = Vector2(1295.0, FLOOR_Y)
	else:
		_player.position = Vector2(1600.0, FLOOR_Y)
		if is_instance_valid(_leviathan):
			_leviathan.position.x = 2145.0
			_leviathan.call("clear_attacks")
	_player.velocity = Vector2.ZERO
	_player.invulnerable_time = 1.25

	if is_instance_valid(_death_fade_rect):
		var fade_in := create_tween()
		fade_in.set_ignore_time_scale(true)
		fade_in.tween_property(_death_fade_rect, "color:a", 0.0, 0.42)
		await fade_in.finished
		if not is_inside_tree():
			return

	_player.controls_locked = false
	_handling_death = false
	if hud:
		hud.set_gameplay_controls_allowed(true)


# ============================================================================
# STAGE 2 ELEVATOR SEQUENCE (PRESERVED 100% UNCHANGED!)
# ============================================================================
func _on_elevator_entered(body: Node2D) -> void:
	if _elevator_started or not body.is_in_group("player"):
		return
	_elevator_started = true
	_player.controls_locked = true
	_player.reset_virtual_inputs()

	AudioManager.play_sfx("boss_slam", 0.0)
	_elevator_entry_lock = _add_solid_rect(Vector2(1214.0, FLOOR_Y - 120.0), Vector2(36.0, 260.0))
	if is_instance_valid(_player):
		_player.position.x = clampf(_player.position.x, 1242.0, 1362.0)
	if camera:
		camera.limit_left = 1095
	# Now reveal deep plunging shaft layers & hide approach floor under/around lift!
	if is_instance_valid(_shaft_well):
		_shaft_well.z_index = -5
	for sl in _shaft_scroll_slices:
		if is_instance_valid(sl):
			sl.z_index = -4
	for rs in _shaft_rail_slices:
		if is_instance_valid(rs):
			rs.z_index = -3
	for tile_sp: Sprite2D in _shaft_floor_tiles:
		if is_instance_valid(tile_sp):
			tile_sp.visible = false
	var close_tw := create_tween().set_parallel(true)
	close_tw.tween_property(_elev_door_left, "modulate:a", 1.0, 0.22)
	close_tw.tween_property(_elev_door_left, "position:x", -104.0, 0.26)
	close_tw.tween_property(_shaft_mask_left, "modulate:a", 1.0, 0.35)
	close_tw.tween_property(_shaft_mask_right, "modulate:a", 1.0, 0.35)
	close_tw.tween_property(_right_shroud, "position:x", 1505.0, 0.28)
	if is_instance_valid(_shaft_below_cover):
		_shaft_below_cover.z_index = -4
		close_tw.tween_property(_shaft_below_cover, "color:a", 0.92, 0.3)

	# Frame the BIG elevator dead-center while clearly revealing the rushing exterior shaft on BOTH sides!
	if camera:
		camera.add_trauma(0.65)
		camera.tween_focus(Vector2(1315.0, FLOOR_Y - 76.0), Vector2(1.58, 1.58), 0.6)

	_elevator_speed = 380.0
	_elevator_sparks.emitting = true
	_elevator_debris.emitting = true
	_elevator_wind.emitting = true
	AudioManager.play_sfx("alarm", 0.0)
	if _elevator_floor_label:
		_elevator_floor_label.text = "TERJUN BEBAS  B1"
		_elevator_floor_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.25))
	if hud:
		hud.set_gameplay_controls_allowed(false)
		hud.set_objective("PINTU LIFT TERTUTUP — LIFT TERJUN BEBAS!")
	_objective_arrow.visible = false
	call_deferred("_run_elevator_descent_sequence")


func _run_elevator_descent_sequence() -> void:
	await get_tree().create_timer(0.55).timeout
	if not is_inside_tree() or _transitioning:
		return

	if dialogue_ui:
		dialogue_ui.start_dialogue([
			{
				"speaker": "professor",
				"mood": "shocked",
				"text": "Gawat, {player_name}! Pintu lift terkunci dan kabelnya putus — lift sedang terjun bebas! Hindari kontainer yang jatuh sampai rem darurat aktif!",
			},
			{
				"speaker": "player",
				"mood": "determined",
				"text": "Mengerti, Profesor Aria! Aku akan menghindarinya sampai panel kendali lift menyala!",
			},
		])
		await dialogue_ui.dialogue_finished
	if not is_inside_tree() or _transitioning:
		return
	_player.controls_locked = false
	if hud:
		hud.set_gameplay_controls_allowed(true)
		hud.set_objective("LIFT TERJUN BEBAS! HINDARI KONTAINER JATUH!")

	var drop_offsets: Array[float] = [-54.0, 36.0]
	var floor_labels: Array[String] = ["TURUN DARURAT B2", "TURUN DARURAT B3"]
	for i in drop_offsets.size():
		if _elevator_floor_label:
			_elevator_floor_label.text = floor_labels[i]
		await get_tree().create_timer(0.85).timeout
		if not is_inside_tree() or _transitioning:
			return
		var drop_x: float = _elevator_group.position.x + drop_offsets[i]
		await _spawn_elevator_falling_crate(drop_x)
		if not is_inside_tree() or _transitioning:
			return

	await get_tree().create_timer(0.6).timeout
	if not is_inside_tree() or _transitioning:
		return

	_elevator_descent_done = true
	_elevator_speed = 36.0
	AudioManager.play_sfx("boss_slam", 0.04)
	if camera:
		camera.add_trauma(0.55)
		camera.tween_zoom(Vector2(1.88, 1.88), 0.55)
	if _elevator_floor_label:
		_elevator_floor_label.text = "LANTAI B4 - REM AKTIF"
		_elevator_floor_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.2))
	_set_terminal_ready_visual("under_q05", true)
	_active_target_pos = Vector2(1371.0, FLOOR_Y - 72.0)
	_objective_arrow.visible = true

	if dialogue_ui:
		dialogue_ui.start_dialogue([
			{
				"speaker": "professor",
				"mood": "worried",
				"text": "Rem darurat menahan lift di Lantai B4! Cepat sentuh panel kendali lift di sisi kanan untuk menstabilkannya dan membuka gerbang keluar!",
			},
		])
		await dialogue_ui.dialogue_finished
	if not is_inside_tree():
		return
	if hud:
		hud.set_gameplay_controls_allowed(true)
		hud.set_objective("STABILKAN LIFT SERVER MELALUI PANEL KENDALI DI KANAN")


func _spawn_elevator_falling_crate(world_x: float) -> void:
	AudioManager.play_sfx("laser_warn", 0.08)
	var warn := ColorRect.new()
	warn.position = Vector2(world_x - 22.0, FLOOR_Y - 12.0)
	warn.size = Vector2(44.0, 10.0)
	warn.color = Color(1.0, 0.55, 0.12, 0.78)
	warn.z_index = 4
	add_child(warn)

	var guide := ColorRect.new()
	guide.position = Vector2(world_x - 20.0, FLOOR_Y - 150.0)
	guide.size = Vector2(40.0, 140.0)
	guide.color = Color(1.0, 0.35, 0.15, 0.16)
	guide.z_index = 3
	add_child(guide)

	await get_tree().create_timer(0.95).timeout
	if not is_inside_tree():
		return
	warn.queue_free()
	guide.queue_free()

	var crate := Node2D.new()
	crate.position = Vector2(world_x, FLOOR_Y - 155.0)
	crate.z_index = 7
	add_child(crate)

	var crate_tex := load("res://assets/sprites/prop_cargo_crate.png") as Texture2D
	if crate_tex:
		var sp := Sprite2D.new()
		sp.texture = crate_tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.scale = Vector2(38.0 / 48.0, 32.0 / 36.0)
		sp.modulate = Color(1.06, 0.88, 0.86, 1.0)
		crate.add_child(sp)

	var fall_sparks := CPUParticles2D.new()
	fall_sparks.emitting = true
	fall_sparks.amount = 10
	fall_sparks.lifetime = 0.35
	fall_sparks.direction = Vector2(0.0, -1.0)
	fall_sparks.spread = 55.0
	fall_sparks.gravity = Vector2(0.0, 80.0)
	fall_sparks.initial_velocity_min = 18.0
	fall_sparks.initial_velocity_max = 55.0
	fall_sparks.scale_amount_min = 1.6
	fall_sparks.scale_amount_max = 2.8
	fall_sparks.color = Color(1.0, 0.32, 0.28, 0.95)
	crate.add_child(fall_sparks)

	var area := Area2D.new()
	area.collision_layer = 4
	area.collision_mask = 1
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(32.0, 32.0)
	col.shape = sh
	area.add_child(col)
	crate.add_child(area)
	area.body_entered.connect(func(b: Node2D) -> void:
		if b.is_in_group("player") and not GameState.active_quiz_open and not _handling_death and _player.invulnerable_time <= 0.0:
			AudioManager.play_sfx("capture", 0.05)
			if camera:
				camera.add_trauma(0.45)
			_player.play_hurt(Vector2(0.0, -120.0), 0.45)
			_apply_underground_damage()
	)

	var drop_tw := create_tween()
	drop_tw.tween_property(crate, "position:y", FLOOR_Y - 18.0, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await drop_tw.finished
	if not is_inside_tree():
		return
	AudioManager.play_sfx("boss_slam", 0.08)
	if camera:
		camera.add_trauma(0.35)
	var fade_tw := create_tween()
	fade_tw.tween_property(crate, "modulate:a", 0.0, 0.35)
	await fade_tw.finished
	if is_instance_valid(crate):
		crate.queue_free()


# ============================================================================
# TERMINAL INTERACTIONS & QUIZ HANDLERS (Q4, Q5, Q6)
# ============================================================================
func _on_terminal_touched(body: Node2D, question_id: String) -> void:
	if not body.is_in_group("player") or bool(_solved.get(question_id, false)):
		return
	if question_id == "under_q05" and not _elevator_descent_done:
		return
	if GameState.active_quiz_open or GameState.active_dialogue_open or _transitioning:
		return

	_active_question = question_id
	_player.reset_virtual_inputs()
	if hud:
		hud.set_gameplay_controls_allowed(false)

	# Stage 1 MCP Context Dialogue before Quiz 4!
	if question_id == "under_q04" and not _q4_intro_played:
		_q4_intro_played = true
		if dialogue_ui:
			dialogue_ui.start_dialogue([
				{
					"speaker": "professor",
					"mood": "determined",
					"text": "Bagus, {player_name}! Kita sampai di ruang kontrol rel. Kita bisa menghubungkan AI langsung ke sistem pengendali kereta menggunakan MCP!",
				},
			])
			await dialogue_ui.dialogue_finished
		if not is_inside_tree():
			return

	# Stage 3 Exact Professor Aria Dialogue before Quiz 6!
	if question_id == "under_q06":
		if is_instance_valid(_leviathan):
			_leviathan.call("clear_attacks")
		if not _q6_dialogue_played:
			_q6_dialogue_played = true
			if dialogue_ui:
				dialogue_ui.start_dialogue([
					{
						"speaker": "professor",
						"mood": "worried",
						"text": "AI tidak bisa memahami sistem ini kalau kita belum memberikan informasi yang cukup. Berikan konteks proyek agar kita bisa menemukan sumber kerusakannya!",
					},
				])
				await dialogue_ui.dialogue_finished
			if not is_inside_tree():
				return

	if quiz_ui:
		quiz_ui.open_quiz(question_id, QUIZ_TIMER_SECS, false)


func _on_quiz_wrong(question_id: String, _selected: String) -> void:
	if not _solved.has(question_id):
		return
	AudioManager.play_sfx("alarm", 0.05)
	if camera:
		camera.add_trauma(0.45)

	match question_id:
		"under_q04":
			if is_instance_valid(_term4_sparks):
				_term4_sparks.restart()
				_term4_sparks.emitting = true
		"under_q05":
			_elevator_drop_segments = mini(_elevator_drop_segments + 1, 3)
			var tw := create_tween()
			tw.tween_property(_elevator_group, "position:y", FLOOR_Y + 7.0, 0.14)
			tw.tween_property(_elevator_group, "position:y", FLOOR_Y, 0.24)
		"under_q06":
			if is_instance_valid(_leviathan):
				_leviathan.call("trigger_unstable_surge")


func _on_quiz_correct(question_id: String, _consequence_key: String) -> void:
	if not _solved.has(question_id):
		return
	_solved[question_id] = true
	_active_question = ""

	if _terminals.has(question_id):
		var term := _terminals[question_id] as Node2D
		var sp := term.get_node_or_null("Sprite") as Sprite2D
		if sp:
			sp.texture = load("res://assets/sprites/prop_terminal.png") as Texture2D

	AudioManager.play_sfx("power_up", 0.0)
	AudioManager.play_sfx("door_open", 0.0)

	match question_id:
		"under_q04":
			call_deferred("_run_train_diversion_climax")

		"under_q05":
			# STAGE 2 ELEVATOR STABILIZE & REVEAL STAGE 3 (UNCHANGED!)
			_elevator_stabilized = true
			_elevator_speed = 0.0
			_elevator_sparks.emitting = false
			_elevator_debris.emitting = false
			_elevator_wind.emitting = false
			_elevator_beacon_glow.color = Color(0.0, 0.96, 0.82, 0.18)
			if _elevator_floor_label:
				_elevator_floor_label.text = "LANTAI B4 - STABIL"
				_elevator_floor_label.add_theme_color_override("font_color", Color(0.0, 0.96, 0.82))
			if is_instance_valid(_elevator_gate_body):
				_elevator_gate_body.queue_free()
			var reveal_tw := create_tween().set_parallel(true)
			reveal_tw.tween_property(_elev_door_right, "position:x", 116.0, 0.5).set_trans(Tween.TRANS_QUAD)
			reveal_tw.tween_property(_elev_door_right, "modulate:a", 0.0, 0.48)
			# Keep _shaft_mask_left SOLID permanently because lift fell 4 floors down (upper train corridor is sealed above!)
			reveal_tw.tween_property(_shaft_mask_right, "modulate:a", 0.0, 0.55)
			reveal_tw.tween_property(_right_shroud, "modulate:a", 0.0, 0.65)
			if is_instance_valid(_shaft_below_cover):
				reveal_tw.tween_property(_shaft_below_cover, "color:a", 0.0, 0.45)
			if is_instance_valid(_elevator_exit_bridge):
				reveal_tw.tween_property(_elevator_exit_bridge, "modulate:a", 1.0, 0.4)
			for tile_sp: Sprite2D in _shaft_floor_tiles:
				if is_instance_valid(tile_sp) and tile_sp.position.x >= 1430.0:
					tile_sp.visible = true
			if camera:
				camera.lock_to_fixed_position = false
				camera.tween_zoom(Vector2(2.0, 2.0), 0.65)
			_active_target_pos = Vector2(3440.0, FLOOR_Y - 72.0)
			if hud:
				hud.set_gameplay_controls_allowed(true)
				hud.set_objective("KELUAR LIFT & MASUK RUANGAN SERVER BESAR DI KANAN")

		"under_q06":
			call_deferred("_run_leviathan_defeat_climax")


# STAGE 1 CLIMAX: Train diverted onto emergency siding track & crashes cleanly to a spark-filled stop!
func _run_train_diversion_climax() -> void:
	_train_active = false
	_train_stopped = true
	_player.controls_locked = true
	if hud:
		hud.set_objective("JALUR KERETA DIALIHKAN KE REL DARURAT!")
	if is_instance_valid(_track_switch_lamp):
		_track_switch_lamp.color = Color(0.0, 0.96, 0.82, 1.0)

	# Zoom out slightly to frame the runaway train slamming into the emergency bumper!
	if camera:
		camera.tween_zoom(Vector2(1.82, 1.82), 0.5)

	var target_crash_x := 765.0
	if _train_node.position.x < 460.0:
		_train_node.position.x = 460.0

	var rush_tw := create_tween().set_parallel(true)
	rush_tw.tween_property(_train_node, "position:x", target_crash_x, 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await rush_tw.finished
	if not is_inside_tree():
		return

	# IMPACT & SPARK BURST!
	AudioManager.play_sfx("boss_slam", -0.05)
	AudioManager.play_sfx("capture", -0.08)
	if camera:
		camera.add_trauma(0.88)
	var jolt_tw := create_tween()
	jolt_tw.tween_property(_train_node, "rotation", -0.07, 0.12)
	jolt_tw.tween_property(_train_node, "rotation", 0.02, 0.14)
	jolt_tw.tween_property(_train_node, "rotation", 0.0, 0.16)
	_train_sparks.amount = 48
	_train_headlight.color = Color(0.0, 0.94, 0.78, 0.15)
	await jolt_tw.finished
	if not is_inside_tree():
		return
	_train_sparks.emitting = false

	# Open 2.5D Security Gate to Stage 2 Elevator!
	if is_instance_valid(_corridor_gate_body):
		_corridor_gate_body.queue_free()
	if is_instance_valid(_corridor_gate_back) and _gate_open_back_tex:
		_corridor_gate_back.texture = _gate_open_back_tex
	if is_instance_valid(_corridor_gate_front):
		_corridor_gate_front.visible = true

	if camera:
		camera.tween_zoom(Vector2(2.0, 2.0), 0.55)
	_player.controls_locked = false
	_active_target_pos = Vector2(1315.0, FLOOR_Y - 165.0)
	if hud:
		hud.set_gameplay_controls_allowed(true)
		hud.set_objective("KERETA BERHENTI! MASUK KE LIFT SERVER DI KANAN")


# STAGE 3 CLIMAX: Server racks restore cyan -> Data Leviathan dissolves into particles -> Giant System Core Vault opens!
func _run_leviathan_defeat_climax() -> void:
	_player.controls_locked = true
	if hud:
		hud.set_gameplay_controls_allowed(false)
		hud.set_objective("KONTEKS PROYEK DITERIMA — DATA LEVIATHAN HANCUR!")

	# Server racks switch from corrupted red to clean emerald-cyan!
	for led: ColorRect in _server_rack_leds:
		led.color = Color(0.0, 0.96, 0.82, 0.95)
	var tint_tw := create_tween()
	tint_tw.tween_property(_facility_tint, "color", Color(0.0, 0.45, 0.42, 0.05), 0.8)

	# 1) Zoom IN smoothly on Data Leviathan at its current position as it dissolves into digital particles!
	if camera and is_instance_valid(_leviathan):
		camera.tween_focus(_leviathan.global_position + Vector2(0.0, -8.0), Vector2(2.18, 2.18), 0.55)
	if is_instance_valid(_leviathan):
		await _leviathan.call("dissolve_into_particles")
	if not is_inside_tree():
		return

	# 2) Camera sweeps smoothly to reveal the Giant Vault Door at the back of the hall opening!
	if camera:
		camera.tween_focus(Vector2(3720.0, FLOOR_Y - 78.0), Vector2(1.94, 1.94), 0.85)
	await get_tree().create_timer(0.65).timeout
	if not is_inside_tree():
		return

	AudioManager.play_sfx("door_open", 0.0)
	if camera:
		camera.add_trauma(0.55)
	if is_instance_valid(_vault_body):
		_vault_body.queue_free()
	var open_tw := create_tween().set_parallel(true)
	open_tw.tween_property(_vault_left_leaf, "position:x", -90.0, 0.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	open_tw.tween_property(_vault_right_leaf, "position:x", 90.0, 0.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	open_tw.tween_property(_vault_glow_portal, "color", Color(0.0, 0.88, 0.78, 0.55), 0.95)
	await open_tw.finished
	if not is_inside_tree():
		return

	# 3) Return camera to player so they can walk cleanly through the open giant door to System Core!
	if camera:
		camera.return_to_follow(Vector2(2.0, 2.0), 0.6)
	_player.controls_locked = false
	_active_target_pos = Vector2(3830.0, FLOOR_Y - 72.0)
	if hud:
		hud.set_gameplay_controls_allowed(true)
		hud.set_objective("DATA LEVIATHAN LENYAP! MASUK KE SYSTEM CORE DI KANAN")


func _on_quiz_timeout(question_id: String) -> void:
	if not _solved.has(question_id) or bool(_solved.get(question_id, false)):
		return
	# Waktu habis -> pertanyaan gugur (+0 poin) dan langsung lanjut ke tahap berikutnya
	_on_quiz_correct(question_id, "timeout_forfeit")


func _on_exit_entered(body: Node2D) -> void:
	if _transitioning or not body.is_in_group("player") or not bool(_solved.get("under_q06", false)):
		return
	_transitioning = true
	_player.controls_locked = true
	GameState.mark_area_completed("data_underground")
	if hud:
		hud.set_gameplay_controls_allowed(false)
		hud.set_objective("MEMASUKI SYSTEM CORE")

	if dialogue_ui:
		dialogue_ui.start_dialogue([
			{
				"speaker": "professor",
				"mood": "worried",
				"text": "Data Leviathan berhasil dimusnahkan, {player_name}! Pintu menuju System Core terbuka — bersiaplah menghadapi inti sumber kerusakannya!",
			},
			{
				"speaker": "player",
				"mood": "determined",
				"text": "Aku masuk ke System Core sekarang, Profesor Aria. Mari kita akhiri gangguan ini!",
			},
		])
		await dialogue_ui.dialogue_finished
	if not is_inside_tree():
		return
	area_completed.emit()
