class_name SystemCoreLevel
extends Node2D

signal area_completed()

const PLAYER_SCENE := preload("res://scenes/characters/player.tscn")
const BOSS_SCRIPT := preload("res://scripts/boss/system_guardian_boss.gd")
const LASER_SCENE := preload("res://scripts/hazards/laser_hazard.gd")

const CENTER_FLOOR_Y := 304.0
const SIDE_FLOOR_Y := 268.0
const ABYSS_DEATH_Y := 378.0
const QUESTIONS: Array[String] = ["core_q07", "core_q08", "core_q09"]
const HIDDEN_WAVES_PER_PHASE: Array[int] = [3, 4, 4]
const QUIZ_TIMER_SECS := 20.0

var camera: CameraRig
var hud: HudController
var dialogue_ui: DialogueUI
var quiz_ui: QuizUI

var _player: PlayerController
var _boss: Node2D

# Clean Boss HUD (NO attack-count text — pure Boss Title & Shield Bar!)
var _boss_bar_layer: CanvasLayer
var _boss_panel: PanelContainer
var _boss_hp_bar: ProgressBar
var _boss_hp_label: Label
var _flash_rect: ColorRect
var _death_fade_rect: ColorRect

# Dynamic Per-Phase Arena Containers (swaps indoor reactor -> outdoor storm sky-bridge -> shattered sky-void!)
var _env_container: Node2D
var _platforms_container: Node2D
var _approach_platform_root: Node2D
var _left_lockdown_wall: StaticBody2D
var _left_barrier_vis: Node2D
var _right_barrier_vis: Node2D
var _saw_blades: Array[Node2D] = []
var _boss_hover_decks: Array[Dictionary] = []
var _boss_rocket_flames: Array[Dictionary] = []
var _bg_scroll_layers: Array[Dictionary] = []
var _bridge_trigger: Area2D
var _approach_arrow: Polygon2D

var _objective_arrow: Polygon2D
var _console_node: Node2D
var _console_area: Area2D
var _console_sprite: Sprite2D
var _tex_term_error: Texture2D
var _tex_term_fixed: Texture2D
var _tex_core_bg: Texture2D
var _tex_neon_sky: Texture2D
var _tex_neon_mid: Texture2D
var _tex_core_tileset: Texture2D
var _tex_hover_plat: Texture2D
var _counter_beam: Line2D

var _approach_hover_plats: Array[Dictionary] = []
var _approach_crates: Array[Dictionary] = []
var _approach_conduits: Array[Dictionary] = []
var _preboss_checkpoint_reached: bool = false
var _preboss_beacon: Sprite2D

var _active_console_spots: Array[Vector2] = []
var _boss_wrong_options: Dictionary = {}
var _phase_index: int = 0
var _attack_index: int = 0
var _attacks_survived_in_phase: int = 0
var _required_waves: int = 3
var _attack_cooldown: float = 1.1
var _console_ready: bool = false
var _intro_triggered: bool = false
var _battle_active: bool = false
var _handling_fall: bool = false
var _death_queued: bool = false
var _transitioning: bool = false
var _pulse_t: float = 0.0
var _storm_flash_timer: float = 3.2
enum DeathRestartState { NONE, HOLD, FADE_OUT, FADE_IN }
var _death_restart_state: int = DeathRestartState.NONE
var _death_restart_elapsed: float = 0.0
var _death_restart_is_preboss: bool = false
var _death_restart_started_msec: int = 0
var _flash_active: bool = false
var _flash_elapsed: float = 0.0
var _flash_duration: float = 0.4
var _flash_base_color: Color = Color(1.0, 0.2, 0.3, 0.0)


func setup(p_cam: CameraRig, p_hud: HudController, p_dialogue: DialogueUI, p_quiz: QuizUI) -> void:
	camera = p_cam
	hud = p_hud
	dialogue_ui = p_dialogue
	quiz_ui = p_quiz


func _ready() -> void:
	Engine.time_scale = 1.0
	_tex_core_bg = load("res://assets/environments/core_bg_arena.png") as Texture2D
	_tex_neon_sky = load("res://assets/environments/neon_bg_sky.png") as Texture2D
	_tex_neon_mid = load("res://assets/environments/neon_bg_mid.png") as Texture2D
	_tex_core_tileset = load("res://assets/tiles/core_tileset.png") as Texture2D
	_tex_hover_plat = load("res://assets/sprites/bridge_hover_platform.png") as Texture2D
	GameState.reset_lives()
	_build_base_structure()
	_build_arena_stage(1, true)
	_spawn_actors()
	_build_boss_hud()

	if camera:
		camera.lock_to_fixed_position = false
		camera.follow_target = _player
		camera.follow_offset = Vector2(56.0, -52.0)
		camera.zoom = Vector2(2.0, 2.0)
		camera.limit_left = -1140
		camera.limit_right = 650
		camera.limit_top = -40
		camera.limit_bottom = 380

	if hud:
		hud.touch_left_changed.connect(_on_touch_left)
		hud.touch_right_changed.connect(_on_touch_right)
		hud.touch_jump_changed.connect(_on_touch_jump)
		hud.set_chase_meter_visible(false)
		hud.set_gameplay_controls_allowed(true)
		hud.set_objective("LEWATI KORIDOR REAKTOR MENUJU JEMBATAN INTI SYSTEM CORE!")

	if quiz_ui:
		quiz_ui.answer_correct.connect(_on_quiz_correct)
		quiz_ui.answer_wrong.connect(_on_quiz_wrong)
		quiz_ui.quiz_timed_out.connect(_on_quiz_timeout)

	GameState.set_area("system_core", "System Core")
	AudioManager.play_bgm("system_core", 0.9)


func _exit_tree() -> void:
	Engine.time_scale = 1.0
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


func _build_base_structure() -> void:
	_env_container = Node2D.new()
	_env_container.name = "ArenaEnv"
	add_child(_env_container)

	_platforms_container = Node2D.new()
	_platforms_container.name = "ArenaPlatforms"
	add_child(_platforms_container)

	# Outer approach walls (NO safety floor under abyss — falling off platforms is LETHAL!)
	_add_solid(self, Vector2(-1148.0, 180.0), Vector2(16.0, 420.0))
	_add_solid(self, Vector2(634.0, 180.0), Vector2(12.0, 420.0))

	# Pre-Boss Reactor Corridor Journey (x = -1140..18) with laser gates, chasm hover platforms & cargo hazards!
	_approach_platform_root = Node2D.new()
	add_child(_approach_platform_root)
	_build_industrial_platform(_approach_platform_root, Vector2(-1140.0, SIDE_FLOOR_Y), 340.0, false, Color(0.32, 0.36, 0.44, 1.0))
	_spawn_approach_hover_platform(Vector2(-720.0, SIDE_FLOOR_Y + 4.0), 88.0, 38.0, 1.8)
	_build_industrial_platform(_approach_platform_root, Vector2(-640.0, SIDE_FLOOR_Y), 280.0, false, Color(0.32, 0.36, 0.44, 1.0))
	_spawn_approach_hover_platform(Vector2(-285.0, SIDE_FLOOR_Y - 2.0), 86.0, 34.0, 2.1)
	_build_industrial_platform(_approach_platform_root, Vector2(-210.0, SIDE_FLOOR_Y), 228.0, false, Color(0.32, 0.36, 0.44, 1.0))
	_build_preboss_corridor_obstacles()

	_left_barrier_vis = _build_spinning_saw_barrier(8.0, true)
	_left_barrier_vis.visible = false
	_left_barrier_vis.z_index = 12
	add_child(_left_barrier_vis)

	_right_barrier_vis = _build_spinning_saw_barrier(632.0, false)
	_right_barrier_vis.visible = false
	_right_barrier_vis.z_index = 12
	add_child(_right_barrier_vis)

	_approach_arrow = Polygon2D.new()
	_approach_arrow.polygon = PackedVector2Array([
		Vector2(-3.5, -16), Vector2(3.5, -16), Vector2(3.5, -5),
		Vector2(9, -5), Vector2(0, 6), Vector2(-9, -5), Vector2(-3.5, -5),
	])
	_approach_arrow.color = Color(0.0, 0.94, 0.78, 0.95)
	_approach_arrow.position = Vector2(310.0, CENTER_FLOOR_Y - 62.0)
	_approach_arrow.z_index = 15
	add_child(_approach_arrow)

	_bridge_trigger = Area2D.new()
	_bridge_trigger.collision_layer = 8
	_bridge_trigger.collision_mask = 1
	var trig_col := CollisionShape2D.new()
	var trig_sh := RectangleShape2D.new()
	trig_sh.size = Vector2(180.0, 150.0)
	trig_col.shape = trig_sh
	trig_col.position = Vector2(310.0, CENTER_FLOOR_Y - 60.0)
	_bridge_trigger.add_child(trig_col)
	add_child(_bridge_trigger)
	_bridge_trigger.body_entered.connect(_on_bridge_entered)

	# Dynamic Override Console: Starts RED (prop_terminal_error), turns BLUE (prop_terminal) when answered! (NO blue ColorRect!)
	_tex_term_error = load("res://assets/sprites/prop_terminal_error.png") as Texture2D
	_tex_term_fixed = load("res://assets/sprites/prop_terminal.png") as Texture2D

	_console_node = Node2D.new()
	_console_node.position = Vector2(540.0, SIDE_FLOOR_Y)
	_console_node.visible = false
	_console_node.z_index = 4
	add_child(_console_node)

	_console_sprite = Sprite2D.new()
	_console_sprite.texture = _tex_term_error if _tex_term_error else _tex_term_fixed
	_console_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_console_sprite.position = Vector2(0.0, -46.0)
	_console_node.add_child(_console_sprite)

	_console_area = Area2D.new()
	_console_area.collision_layer = 8
	_console_area.collision_mask = 1
	var c_col := CollisionShape2D.new()
	var c_sh := RectangleShape2D.new()
	c_sh.size = Vector2(46.0, 64.0)
	c_col.shape = c_sh
	c_col.position = Vector2(0.0, -32.0)
	_console_area.add_child(c_col)
	_console_node.add_child(_console_area)
	_console_area.body_entered.connect(_on_console_entered)

	# Clean vertical downward-pointing Arrow ONLY above active terminal!
	_objective_arrow = Polygon2D.new()
	_objective_arrow.polygon = PackedVector2Array([
		Vector2(-3.5, -18), Vector2(3.5, -18), Vector2(3.5, -6),
		Vector2(10, -6), Vector2(0, 6), Vector2(-10, -6), Vector2(-3.5, -6),
	])
	_objective_arrow.color = Color(0.0, 0.96, 0.82, 0.98)
	_objective_arrow.visible = false
	_objective_arrow.z_index = 18
	add_child(_objective_arrow)

	_counter_beam = Line2D.new()
	_counter_beam.width = 10.0
	_counter_beam.default_color = Color(0.0, 0.98, 0.85, 0.0)
	_counter_beam.z_index = 15
	add_child(_counter_beam)


func _build_spinning_saw_barrier(x_pos: float, face_right: bool) -> Node2D:
	var holder := Node2D.new()
	holder.position = Vector2(x_pos, 0.0)

	# Heavy steel industrial rail post stacked vertically using prop_laser_gate.png
	var gate_tex := load("res://assets/sprites/prop_laser_gate.png") as Texture2D
	if gate_tex:
		for iy in range(4):
			var post := Sprite2D.new()
			post.texture = gate_tex
			post.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			post.flip_h = not face_right
			post.scale = Vector2(0.36, 0.96)
			post.position = Vector2(-4.0 if face_right else 4.0, 8.0 + float(iy) * 90.0)
			post.modulate = Color(0.82, 0.86, 0.94, 1.0)
			holder.add_child(post)

	# 5 Rotating metallic toothed sawblades along the arena edge!
	var blade_x := 6.0 if face_right else -6.0
	for sy: float in [24.0, 92.0, 160.0, 228.0, 296.0]:
		var saw := Node2D.new()
		saw.position = Vector2(blade_x, sy)
		holder.add_child(saw)

		# 12-tooth jagged steel saw disc
		var teeth := PackedVector2Array()
		var tooth_cnt := 12
		for k in tooth_cnt * 2:
			var ang := (float(k) / float(tooth_cnt * 2)) * TAU
			var rad := 13.5 if (k % 2 == 0) else 8.2
			teeth.append(Vector2(cos(ang) * rad, sin(ang) * rad))
		var disc := Polygon2D.new()
		disc.polygon = teeth
		disc.color = Color(0.76, 0.82, 0.90, 1.0)
		saw.add_child(disc)

		# Inner steel collar ring
		var inner_pts := PackedVector2Array()
		for k in 10:
			var ang := (float(k) / 10.0) * TAU
			inner_pts.append(Vector2(cos(ang) * 5.8, sin(ang) * 5.8))
		var inner_ring := Polygon2D.new()
		inner_ring.polygon = inner_pts
		inner_ring.color = Color(0.18, 0.22, 0.28, 1.0)
		saw.add_child(inner_ring)

		# Glowing red axle core
		var hub_pts := PackedVector2Array()
		for k in 8:
			var ang := (float(k) / 8.0) * TAU
			hub_pts.append(Vector2(cos(ang) * 2.8, sin(ang) * 2.8))
		var hub := Polygon2D.new()
		hub.polygon = hub_pts
		hub.color = Color(1.0, 0.24, 0.34, 1.0)
		saw.add_child(hub)

		_saw_blades.append(saw)

	return holder


# Rebuilds Environment + Flying Rocket Hover Decks for Stage 1 (Dark Reactor Climb), Stage 2 (Brooding Storm), Stage 3 (Bleak Abyss)!
func _build_arena_stage(stage: int, is_initial_walkin: bool = false) -> void:
	for child in _env_container.get_children():
		child.queue_free()
	for child in _platforms_container.get_children():
		child.queue_free()
	_boss_hover_decks.clear()
	_boss_rocket_flames.clear()
	_bg_scroll_layers.clear()

	# Deep abyssal backdrop across full ultrawide span
	var chasm := ColorRect.new()
	chasm.position = Vector2(-1300.0, -240.0)
	chasm.size = Vector2(3260.0, 880.0)
	chasm.z_index = -30
	_env_container.add_child(chasm)

	if stage == 1:
		# STAGE 1: ASCENDING CYBER REACTOR SHAFT — crisp cool steel-blue industrial climb!
		chasm.color = Color(0.04, 0.07, 0.12, 1.0)
		var bg_tex := _tex_core_bg
		for row in range(3):
			for idx in range(-2, 2):
				var bg := Sprite2D.new()
				bg.texture = bg_tex
				bg.centered = false
				bg.flip_h = (posmod(idx, 2) == 1)
				bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				bg.position = Vector2(float(idx) * 640.0, -360.0 + float(row) * 360.0)
				bg.modulate = Color(0.52, 0.64, 0.78, 1.0)
				bg.z_index = -26
				_env_container.add_child(bg)
				_bg_scroll_layers.append({"node": bg, "speed": 115.0, "wrap": 1080.0, "max_y": 720.0})

		# Fast-scrolling vertical reactor shaft ribs/beams give strong upward flight sensation!
		for rib_i in range(6):
			var rib_row := Node2D.new()
			rib_row.position = Vector2(0.0, -240.0 + float(rib_i) * 140.0)
			rib_row.z_index = -18
			_env_container.add_child(rib_row)
			for side_x: float in [48.0, 566.0]:
				var beam := ColorRect.new()
				beam.position = Vector2(side_x, 0.0)
				beam.size = Vector2(26.0, 12.0)
				beam.color = Color(0.18, 0.28, 0.40, 0.85)
				rib_row.add_child(beam)
				var lamp := ColorRect.new()
				lamp.position = Vector2(side_x + 6.0, 4.0)
				lamp.size = Vector2(14.0, 4.0)
				lamp.color = Color(0.16, 0.88, 0.96, 0.82)
				rib_row.add_child(lamp)
			var cross_strut := ColorRect.new()
			cross_strut.position = Vector2(74.0, 4.0)
			cross_strut.size = Vector2(492.0, 3.0)
			cross_strut.color = Color(0.12, 0.20, 0.30, 0.35)
			rib_row.add_child(cross_strut)
			_bg_scroll_layers.append({"node": rib_row, "speed": 245.0, "wrap": 840.0, "max_y": 600.0})

		# Rushing downward air/vapor speed-lines
		var wind1 := CPUParticles2D.new()
		wind1.position = Vector2(320.0, -30.0)
		wind1.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		wind1.emission_rect_extents = Vector2(320.0, 4.0)
		wind1.amount = 34
		wind1.lifetime = 0.85
		wind1.direction = Vector2(0.0, 1.0)
		wind1.spread = 2.0
		wind1.gravity = Vector2.ZERO
		wind1.initial_velocity_min = 380.0
		wind1.initial_velocity_max = 520.0
		wind1.scale_amount_min = 1.6
		wind1.scale_amount_max = 3.2
		wind1.color = Color(0.55, 0.82, 0.98, 0.34)
		wind1.z_index = -4
		_env_container.add_child(wind1)

		# Flying Rocket Hover Decks: Left (14..162) [gap] Center (194..446) [gap] Right (478..626)
		var left_x: float = 14.0
		var left_w: float = 166.0 if is_initial_walkin else 148.0
		_build_boss_hover_platform(_platforms_container, Vector2(left_x, SIDE_FLOOR_Y), left_w, false, 1)
		_build_boss_hover_platform(_platforms_container, Vector2(194.0, CENTER_FLOOR_Y), 252.0, true, 1)
		_build_boss_hover_platform(_platforms_container, Vector2(478.0, SIDE_FLOOR_Y), 148.0, false, 1)
		_active_console_spots = [
			Vector2(88.0, SIDE_FLOOR_Y),
			Vector2(552.0, SIDE_FLOOR_Y),
			Vector2(320.0, CENTER_FLOOR_Y),
		]

	elif stage == 2:
		# STAGE 2: BROODING VIOLET-INDIGO STORM SKY — clearly broken out of the reactor into dark storm clouds!
		chasm.color = Color(0.07, 0.04, 0.14, 1.0)
		var sky_tex := _tex_neon_sky
		for row in range(3):
			for i in range(-1, 3):
				var s := Sprite2D.new()
				s.texture = sky_tex
				s.centered = false
				s.flip_h = (posmod(i, 2) == 1)
				s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				s.position = Vector2(float(i) * 640.0, -360.0 + float(row) * 360.0)
				s.modulate = Color(0.46, 0.34, 0.66, 0.92)
				s.z_index = -26
				_env_container.add_child(s)
				_bg_scroll_layers.append({"node": s, "speed": 165.0, "wrap": 1080.0, "max_y": 720.0})

		# Fast-rushing layered storm cloud banks flying downward past the arena!
		for ci in range(7):
			var cloud := Polygon2D.new()
			var cx := 60.0 + float((ci * 137) % 520)
			var cw := 110.0 + float((ci * 53) % 120)
			cloud.position = Vector2(cx, -220.0 + float(ci) * 115.0)
			cloud.polygon = PackedVector2Array([
				Vector2(-cw * 0.5, 16.0), Vector2(-cw * 0.35, -8.0), Vector2(0.0, -18.0),
				Vector2(cw * 0.35, -6.0), Vector2(cw * 0.5, 16.0)
			])
			cloud.color = Color(0.24, 0.18, 0.38, 0.58) if (ci % 2 == 0) else Color(0.32, 0.24, 0.50, 0.44)
			cloud.z_index = -18
			_env_container.add_child(cloud)
			_bg_scroll_layers.append({"node": cloud, "speed": 290.0 + float(ci % 3) * 45.0, "wrap": 805.0, "max_y": 585.0})

		var storm_rain := CPUParticles2D.new()
		storm_rain.position = Vector2(320.0, -30.0)
		storm_rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		storm_rain.emission_rect_extents = Vector2(400.0, 4.0)
		storm_rain.amount = 56
		storm_rain.lifetime = 0.68
		storm_rain.direction = Vector2(-0.22, 1.0)
		storm_rain.spread = 3.0
		storm_rain.gravity = Vector2.ZERO
		storm_rain.initial_velocity_min = 520.0
		storm_rain.initial_velocity_max = 660.0
		storm_rain.scale_amount_min = 1.6
		storm_rain.scale_amount_max = 3.0
		storm_rain.color = Color(0.78, 0.72, 1.0, 0.42)
		storm_rain.z_index = 14
		_env_container.add_child(storm_rain)

		# 4 High-Altitude Rocket Hover Decks
		_build_boss_hover_platform(_platforms_container, Vector2(18.0, 264.0), 124.0, false, 2)
		_build_boss_hover_platform(_platforms_container, Vector2(186.0, 298.0), 112.0, true, 2)
		_build_boss_hover_platform(_platforms_container, Vector2(342.0, 298.0), 112.0, true, 2)
		_build_boss_hover_platform(_platforms_container, Vector2(498.0, 264.0), 124.0, false, 2)
		_active_console_spots = [
			Vector2(80.0, 264.0),
			Vector2(560.0, 264.0),
			Vector2(242.0, 298.0),
			Vector2(398.0, 298.0),
		]

	else:
		# STAGE 3: BLEAK BLOOD-ECLIPSE APOCALYPSE — darkest ominous crimson-black void, giant blood eclipse & raging ash!
		chasm.color = Color(0.045, 0.008, 0.018, 1.0)
		var sky_tex := _tex_neon_sky
		for row in range(3):
			for i in range(-1, 3):
				var s := Sprite2D.new()
				s.texture = sky_tex
				s.centered = false
				s.flip_h = (posmod(i, 2) == 1)
				s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				s.position = Vector2(float(i) * 640.0, -360.0 + float(row) * 360.0)
				s.modulate = Color(0.54, 0.12, 0.18, 0.78)
				s.z_index = -26
				_env_container.add_child(s)
				_bg_scroll_layers.append({"node": s, "speed": 240.0, "wrap": 1080.0, "max_y": 720.0})

		# Giant ominous Blood Eclipse hanging high in the dark apocalyptic sky!
		var eclipse_halo := Polygon2D.new()
		eclipse_halo.position = Vector2(320.0, 88.0)
		var h_pts := PackedVector2Array()
		for k in 28:
			var ang := (float(k) / 28.0) * TAU
			h_pts.append(Vector2(cos(ang) * 98.0, sin(ang) * 98.0))
		eclipse_halo.polygon = h_pts
		eclipse_halo.color = Color(0.95, 0.14, 0.22, 0.24)
		eclipse_halo.z_index = -25
		_env_container.add_child(eclipse_halo)

		var eclipse_ring := Polygon2D.new()
		eclipse_ring.position = Vector2(320.0, 88.0)
		var r_pts := PackedVector2Array()
		for k in 28:
			var ang := (float(k) / 28.0) * TAU
			r_pts.append(Vector2(cos(ang) * 74.0, sin(ang) * 74.0))
		eclipse_ring.polygon = r_pts
		eclipse_ring.color = Color(1.0, 0.20, 0.26, 0.68)
		eclipse_ring.z_index = -24
		_env_container.add_child(eclipse_ring)

		var eclipse_core := Polygon2D.new()
		eclipse_core.position = Vector2(320.0, 88.0)
		var c_pts := PackedVector2Array()
		for k in 28:
			var ang := (float(k) / 28.0) * TAU
			c_pts.append(Vector2(cos(ang) * 66.0, sin(ang) * 66.0))
		eclipse_core.polygon = c_pts
		eclipse_core.color = Color(0.04, 0.008, 0.016, 0.98)
		eclipse_core.z_index = -23
		_env_container.add_child(eclipse_core)

		# Fast-streaking dark smoke clouds flying downward
		for ci in range(7):
			var smoke := Polygon2D.new()
			var cx := 55.0 + float((ci * 149) % 530)
			var cw := 105.0 + float((ci * 61) % 115)
			smoke.position = Vector2(cx, -220.0 + float(ci) * 115.0)
			smoke.polygon = PackedVector2Array([
				Vector2(-cw * 0.5, 14.0), Vector2(-cw * 0.3, -10.0), Vector2(0.0, -18.0),
				Vector2(cw * 0.3, -8.0), Vector2(cw * 0.5, 14.0)
			])
			smoke.color = Color(0.24, 0.04, 0.08, 0.56) if (ci % 2 == 0) else Color(0.12, 0.02, 0.05, 0.64)
			smoke.z_index = -18
			_env_container.add_child(smoke)
			_bg_scroll_layers.append({"node": smoke, "speed": 360.0 + float(ci % 3) * 50.0, "wrap": 805.0, "max_y": 585.0})

		# Dark ominous ash & crimson embers streaking downward fast during final climb
		var ash := CPUParticles2D.new()
		ash.position = Vector2(320.0, -30.0)
		ash.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		ash.emission_rect_extents = Vector2(380.0, 6.0)
		ash.amount = 48
		ash.lifetime = 0.72
		ash.direction = Vector2(-0.10, 1.0)
		ash.spread = 6.0
		ash.gravity = Vector2.ZERO
		ash.initial_velocity_min = 480.0
		ash.initial_velocity_max = 660.0
		ash.scale_amount_min = 2.0
		ash.scale_amount_max = 4.2
		ash.color = Color(1.0, 0.24, 0.30, 0.62)
		ash.z_index = -2
		_env_container.add_child(ash)

		# 5 Shattered High-Altitude Rocket Hover Platforms
		_build_boss_hover_platform(_platforms_container, Vector2(20.0, 256.0), 104.0, false, 3)
		_build_boss_hover_platform(_platforms_container, Vector2(174.0, 292.0), 78.0, false, 3)
		_build_boss_hover_platform(_platforms_container, Vector2(280.0, 308.0), 80.0, true, 3)
		_build_boss_hover_platform(_platforms_container, Vector2(388.0, 292.0), 78.0, false, 3)
		_build_boss_hover_platform(_platforms_container, Vector2(516.0, 256.0), 104.0, false, 3)
		_active_console_spots = [
			Vector2(72.0, 256.0),
			Vector2(568.0, 256.0),
			Vector2(320.0, 308.0),
		]


func _build_boss_hover_platform(parent_node: Node2D, top_left: Vector2, width: float, is_central_hazard: bool, _stage: int) -> void:
	var holder := Node2D.new()
	holder.position = top_left
	holder.z_index = 1
	parent_node.add_child(holder)

	var vis := Node2D.new()
	holder.add_child(vis)

	# Clean metallic dark-slate hover platform (NO red stripe on the walking deck!)
	var tex := _tex_hover_plat if _tex_hover_plat else (load("res://assets/sprites/bridge_hover_platform.png") as Texture2D)
	if tex:
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.centered = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.scale = Vector2(width / 96.0, 0.92)
		sp.position = Vector2(0.0, -1.0)
		sp.modulate = Color(0.92, 0.96, 1.0, 1.0)
		vis.add_child(sp)
	else:
		var deck := ColorRect.new()
		deck.size = Vector2(width, 16.0)
		deck.color = Color(0.22, 0.28, 0.38, 1.0)
		vis.add_child(deck)

	# Animated rocket thruster flames underneath the flying deck!
	var nozzle_xs: Array[float] = [width * 0.24, width * 0.76]
	if width >= 180.0:
		nozzle_xs = [width * 0.18, width * 0.50, width * 0.82]

	for ni in nozzle_xs.size():
		var nx := nozzle_xs[ni]
		var thruster_pos := Vector2(nx, 24.0)

		# Outer fiery orange-red jet plume
		var outer_flame := Polygon2D.new()
		outer_flame.position = thruster_pos
		outer_flame.polygon = PackedVector2Array([
			Vector2(-7.5, 0.0), Vector2(7.5, 0.0), Vector2(4.0, 14.0), Vector2(0.0, 26.0), Vector2(-4.0, 14.0)
		])
		outer_flame.color = Color(1.0, 0.44, 0.10, 0.90)
		outer_flame.z_index = -1
		vis.add_child(outer_flame)

		# Bright white-yellow rocket core flame
		var core_flame := Polygon2D.new()
		core_flame.position = thruster_pos
		core_flame.polygon = PackedVector2Array([
			Vector2(-4.2, 0.0), Vector2(4.2, 0.0), Vector2(2.0, 9.0), Vector2(0.0, 16.5), Vector2(-2.0, 9.0)
		])
		core_flame.color = Color(1.0, 0.95, 0.65, 0.98)
		core_flame.z_index = 0
		vis.add_child(core_flame)

		_boss_rocket_flames.append({
			"outer": outer_flame,
			"core": core_flame,
			"phase": float(ni) * 1.3 + top_left.x * 0.02,
		})

		# Subtle downward rocket spark trail
		var exhaust := CPUParticles2D.new()
		exhaust.position = thruster_pos + Vector2(0.0, 6.0)
		exhaust.emitting = true
		exhaust.amount = 6
		exhaust.lifetime = 0.28
		exhaust.direction = Vector2(0.0, 1.0)
		exhaust.spread = 14.0
		exhaust.gravity = Vector2.ZERO
		exhaust.initial_velocity_min = 90.0
		exhaust.initial_velocity_max = 155.0
		exhaust.scale_amount_min = 1.6
		exhaust.scale_amount_max = 3.0
		exhaust.color = Color(1.0, 0.64, 0.22, 0.78)
		exhaust.z_index = -2
		vis.add_child(exhaust)

	_boss_hover_decks.append({
		"vis": vis,
		"phase": top_left.x * 0.015,
	})

	var body := StaticBody2D.new()
	body.collision_layer = 2
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(width, 16.0)
	col.shape = sh
	col.one_way_collision = not is_central_hazard
	col.position = top_left + Vector2(width * 0.5, 8.0)
	body.add_child(col)
	parent_node.add_child(body)


func _build_industrial_platform(parent_node: Node2D, top_left: Vector2, width: float, is_central_hazard: bool, _deck_color: Color, show_top_lip: bool = true) -> void:
	var holder := Node2D.new()
	holder.position = top_left
	holder.z_index = 1
	parent_node.add_child(holder)

	var tile_tex := _tex_core_tileset
	if tile_tex:
		var tile_cnt := int(ceil(width / 32.0))
		for i in tile_cnt:
			var seg_w := minf(32.0, width - float(i) * 32.0)
			var top_sp := Sprite2D.new()
			top_sp.texture = tile_tex
			top_sp.region_enabled = true
			var u := 32 if is_central_hazard else (96 if (i % 4 == 0) else 0)
			top_sp.region_rect = Rect2(u, 0, seg_w, 32)
			top_sp.centered = false
			top_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			top_sp.position = Vector2(float(i) * 32.0, 0.0)
			holder.add_child(top_sp)

			var sub_sp := Sprite2D.new()
			sub_sp.texture = tile_tex
			sub_sp.region_enabled = true
			sub_sp.region_rect = Rect2(64, 0, seg_w, 32)
			sub_sp.centered = false
			sub_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sub_sp.position = Vector2(float(i) * 32.0, 32.0)
			sub_sp.modulate = Color(0.85, 0.85, 0.9, 0.92)
			holder.add_child(sub_sp)
	else:
		var deck := ColorRect.new()
		deck.size = Vector2(width, 16.0)
		deck.color = _deck_color
		holder.add_child(deck)

	# Crisp walkable top-edge highlight on pre-boss corridor; disabled in final boss arena so attacks stay clean
	if show_top_lip:
		var top_lip := ColorRect.new()
		top_lip.position = Vector2(0.0, 0.0)
		top_lip.size = Vector2(width, 2.5)
		top_lip.color = Color(0.32, 0.98, 1.0, 0.92)
		holder.add_child(top_lip)

	var body := StaticBody2D.new()
	body.collision_layer = 2
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(width, 16.0)
	col.shape = sh
	col.one_way_collision = not is_central_hazard
	col.position = top_left + Vector2(width * 0.5, 8.0)
	body.add_child(col)
	parent_node.add_child(body)


func _add_solid(parent_node: Node2D, center: Vector2, sz: Vector2) -> StaticBody2D:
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


func _spawn_actors() -> void:
	_player = PLAYER_SCENE.instantiate() as PlayerController
	_player.position = Vector2(-1040.0, SIDE_FLOOR_Y)
	_player.auto_run_mode = false
	_player.allow_jump = true
	_player.controls_locked = false
	_player.z_index = 6
	add_child(_player)

	_boss = Node2D.new()
	_boss.name = "SystemGuardian"
	_boss.set_script(BOSS_SCRIPT)
	_boss.position = Vector2(320.0, 445.0)
	_boss.visible = false
	_boss.set("camera", camera)
	_boss.set("track_target", _player)
	add_child(_boss)
	_boss.connect("player_hit_by_attack", _on_player_hit_by_boss)
	_boss.connect("attack_finished", _on_boss_attack_finished)


func _build_boss_hud() -> void:
	_boss_bar_layer = CanvasLayer.new()
	_boss_bar_layer.layer = 12
	add_child(_boss_bar_layer)

	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash_rect.color = Color(1.0, 0.2, 0.3, 0.0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar_layer.add_child(_flash_rect)

	_death_fade_rect = ColorRect.new()
	_death_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_death_fade_rect.color = Color(0.02, 0.03, 0.06, 0.0)
	_death_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar_layer.add_child(_death_fade_rect)

	# Clean Boss Health Bar ONLY (NO attack-count text!)
	_boss_panel = PanelContainer.new()
	_boss_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_boss_panel.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.02, 0.04, 0.88)
	sb.border_color = Color(1.0, 0.35, 0.18, 0.88)
	sb.set_border_width_all(1)
	sb.border_width_left = 3
	sb.border_width_right = 3
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	_boss_panel.add_theme_stylebox_override("panel", sb)
	_boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar_layer.add_child(_boss_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	_boss_panel.add_child(vbox)

	_boss_hp_label = Label.new()
	_boss_hp_label.text = "SYSTEM GUARDIAN MK-I"
	_boss_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_hp_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.55))
	vbox.add_child(_boss_hp_label)

	_boss_hp_bar = ProgressBar.new()
	_boss_hp_bar.min_value = 0.0
	_boss_hp_bar.max_value = 3.0
	_boss_hp_bar.value = 3.0
	_boss_hp_bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.02, 0.03, 1.0)
	bg.set_corner_radius_all(3)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(1.0, 0.32, 0.16, 1.0)
	fill.set_corner_radius_all(3)
	_boss_hp_bar.add_theme_stylebox_override("background", bg)
	_boss_hp_bar.add_theme_stylebox_override("fill", fill)
	vbox.add_child(_boss_hp_bar)
	_apply_responsive_boss_hud()
	if not GameState.touch_device_changed.is_connected(_on_boss_hud_touch_changed):
		GameState.touch_device_changed.connect(_on_boss_hud_touch_changed)


func _on_boss_hud_touch_changed(_enabled: bool) -> void:
	_apply_responsive_boss_hud()


func _apply_responsive_boss_hud() -> void:
	if not is_instance_valid(_boss_panel):
		return
	var is_mobile := GameState.is_touch_device
	_boss_panel.offset_left = 424 if is_mobile else 300
	_boss_panel.offset_right = -424 if is_mobile else -300
	_boss_panel.offset_top = -76 if is_mobile else -54
	_boss_panel.offset_bottom = -14 if is_mobile else -12
	if is_instance_valid(_boss_hp_label):
		_boss_hp_label.add_theme_font_size_override("font_size", 17 if is_mobile else 13)
	if is_instance_valid(_boss_hp_bar):
		_boss_hp_bar.custom_minimum_size = Vector2(0, 15 if is_mobile else 9)


func _on_bridge_entered(body: Node2D) -> void:
	if _intro_triggered or not body.is_in_group("player"):
		return
	_intro_triggered = true
	_approach_arrow.visible = false
	_player.controls_locked = true
	_player.reset_virtual_inputs()
	if hud:
		hud.set_gameplay_controls_allowed(false)
		hud.set_objective("GETARAN HEBAT TERDETEKSI DI BAWAH JEMBATAN...")
	call_deferred("_run_boss_emergence_sequence")


func _run_boss_emergence_sequence() -> void:
	# 1) IMMEDIATELY switch BGM to intense Boss Battle theme right when the boss appears!
	AudioManager.play_bgm("boss_battle", 0.35)

	# Seal arena flanks, drop left approach corridor far below as rocket decks take off, & rebuild Stage 1!
	_left_lockdown_wall = _add_solid(self, Vector2(6.0, 180.0), Vector2(12.0, 420.0))
	_left_barrier_vis.visible = true
	_right_barrier_vis.visible = true
	if is_instance_valid(_approach_platform_root) and _approach_platform_root.visible:
		var drop_tw := _approach_platform_root.create_tween().set_parallel(true)
		drop_tw.tween_property(_approach_platform_root, "position:y", 420.0, 1.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		drop_tw.tween_property(_approach_platform_root, "modulate:a", 0.0, 0.9)
		drop_tw.finished.connect(_approach_platform_root.hide)
	_build_arena_stage(1, false)

	# 2) DRAMATIC CAMERA ZOOM-IN RIGHT ON THE RISING TITAN BOSS!
	# Lock camera strictly into Main Core Bridge arena when System Guardian awakens!
	if camera:
		camera.limit_left = 0
		camera.tween_focus(Vector2(320.0, 148.0), Vector2(2.55, 2.55), 1.65)
		camera.add_trauma(0.65)
	AudioManager.play_sfx("alarm", 0.0)

	if hud:
		hud.set_objective("SYSTEM GUARDIAN BANGKIT DARI INTI REAKTOR!")
	await _boss.call("emerge_from_abyss", 164.0)
	if not is_inside_tree():
		return

	await get_tree().create_timer(0.35).timeout
	if not is_inside_tree():
		return

	# 3) Expressive Pre-Battle Dialogue while camera holds dramatic framing
	if dialogue_ui:
		dialogue_ui.start_dialogue([
			{
				"speaker": "boss",
				"mood": "angry",
				"text": "PENYUSUP TERDETEKSI. PROTOKOL PENGAMANAN SYSTEM CORE DIAKTIFKAN.",
			},
			{
				"speaker": "professor",
				"mood": "shocked",
				"text": "{player_name}, itu System Guardian! Jangan sampai jatuh ke jurang di bawah jembatan — hindari serangannya hingga terminal override terbuka!",
			},
			{
				"speaker": "player",
				"mood": "determined",
				"text": "Baik, Profesor! Aku akan tetap berpijak dan menghancurkan ketiga lapisannya!",
			},
		])
		await dialogue_ui.dialogue_finished
	if not is_inside_tree():
		return

	# 4) Smooth Camera Zoom-Out back to full battle arena view!
	if camera:
		camera.tween_focus(Vector2(320.0, 180.0), Vector2(1.96, 1.96), 0.65)
	_boss_panel.visible = true
	_player.controls_locked = false
	_battle_active = true
	if hud:
		hud.set_gameplay_controls_allowed(true)
	_begin_phase(0)


func _begin_phase(idx: int) -> void:
	if idx >= QUESTIONS.size():
		return
	_phase_index = idx
	_attacks_survived_in_phase = 0
	_required_waves = HIDDEN_WAVES_PER_PHASE[idx] if idx < HIDDEN_WAVES_PER_PHASE.size() else 4
	_console_ready = false
	_console_node.visible = false
	_objective_arrow.visible = false
	_boss.call("set_overheated_visual", false)
	_attack_cooldown = 0.85

	var boss_titles: Array[String] = [
		"SYSTEM GUARDIAN MK-I",
		"OVERCLOCKED TITAN MK-II",
		"CORRUPTED APEX LEVIATHAN MK-III",
	]
	_boss_hp_label.text = boss_titles[idx] if idx < boss_titles.size() else "SYSTEM GUARDIAN"
	_boss_hp_bar.value = float(3 - idx)
	if hud:
		hud.set_objective("HINDARI SERANGAN & JANGAN JATUH KE JURANG!")


func _process(delta: float) -> void:
	var dt := clampf(delta, 0.0, 0.1)
	_pulse_t += dt

	# Deterministic screen-flash decay (never relies on Tween signals that can pause/stall)
	if _flash_active:
		_flash_elapsed += dt
		if is_instance_valid(_flash_rect):
			var frac := clampf(1.0 - (_flash_elapsed / _flash_duration), 0.0, 1.0)
			_flash_rect.color = Color(_flash_base_color.r, _flash_base_color.g, _flash_base_color.b, _flash_base_color.a * frac)
		if _flash_elapsed >= _flash_duration:
			_flash_active = false
			if is_instance_valid(_flash_rect):
				_flash_rect.color.a = 0.0

	# Deterministic, zero-await death/restart state machine (immune to Tween/timer/pause deadlocks!)
	if _death_restart_state != DeathRestartState.NONE:
		_step_death_restart(dt)
		return

	# Animate flying rocket hover platforms, rocket flames, scrolling flight sky, and spinning saw barriers!
	for d: Dictionary in _boss_hover_decks:
		if is_instance_valid(d["vis"]):
			(d["vis"] as Node2D).position.y = sin(_pulse_t * 4.2 + float(d["phase"])) * 1.6
	for fl: Dictionary in _boss_rocket_flames:
		var ph := float(fl["phase"])
		var flick := sin(_pulse_t * 34.0 + ph) * 0.22 + cos(_pulse_t * 21.0 + ph) * 0.12
		if is_instance_valid(fl["outer"]):
			(fl["outer"] as Polygon2D).scale = Vector2(0.92 + flick * 0.25, 0.88 + flick)
		if is_instance_valid(fl["core"]):
			(fl["core"] as Polygon2D).scale = Vector2(0.94 + flick * 0.2, 0.90 + flick * 0.95)
	if _intro_triggered:
		for bl: Dictionary in _bg_scroll_layers:
			if is_instance_valid(bl["node"]):
				var sp := bl["node"] as Node2D
				sp.position.y += float(bl["speed"]) * dt
				if sp.position.y >= float(bl["max_y"]):
					sp.position.y -= float(bl["wrap"])
	if is_instance_valid(_left_barrier_vis) and _left_barrier_vis.visible:
		for bi in _saw_blades.size():
			var sb := _saw_blades[bi]
			if is_instance_valid(sb):
				sb.rotation += dt * (8.5 if bi % 2 == 0 else -8.5)

	if _approach_arrow and _approach_arrow.visible:
		_approach_arrow.position.y = CENTER_FLOOR_Y - 62.0 + sin(_pulse_t * 6.5) * 4.5
	if _objective_arrow and _objective_arrow.visible and _console_node.visible:
		_objective_arrow.position = _console_node.position + Vector2(0.0, -78.0 + sin(_pulse_t * 7.0) * 5.0)

	# Pre-boss reactor corridor animated hazards & lethal chasm check!
	if not _intro_triggered and not _handling_fall:
		for hp: Dictionary in _approach_hover_plats:
			var p := hp["node"] as AnimatableBody2D
			p.position.x = float(hp["origin_x"]) + sin(_pulse_t * float(hp["speed"])) * float(hp["range"])
		for ac: Dictionary in _approach_crates:
			var cn := ac["node"] as Node2D
			cn.position.x = float(ac["origin_x"]) + sin(_pulse_t * float(ac["speed"])) * float(ac["range"])
		for cd: Dictionary in _approach_conduits:
			var t_cycle := fmod(_pulse_t + float(cd["phase"]), 2.2)
			var hot := t_cycle < 0.85
			var arcs := cd["arcs"] as CPUParticles2D
			var col := cd["col"] as CollisionShape2D
			arcs.emitting = hot
			col.disabled = not hot
		if is_instance_valid(_player) and _player.global_position.y > ABYSS_DEATH_Y:
			_handle_preboss_respawn("TERJATUH KE REAKTOR! MENGULANG DARI CHECKPOINT KORIDOR...")
			return

	# Outdoor storm lightning atmosphere in Phase 2 & 3!
	if _battle_active and _phase_index >= 1 and not GameState.reduce_flashing:
		_storm_flash_timer -= delta
		if _storm_flash_timer <= 0.0:
			_storm_flash_timer = randf_range(2.8, 5.2)
			var flash_col := Color(0.82, 0.70, 1.0, 0.24) if _phase_index == 1 else Color(1.0, 0.24, 0.30, 0.22)
			_flash_screen(flash_col, 0.26)
			_spawn_bg_lightning(_phase_index == 1)

	# LETHAL ABYSS CHECK: Falling off the platforms kills the player & restarts boss from Phase 1!
	if _battle_active and not _transitioning and not _handling_fall and not GameState.active_quiz_open:
		if is_instance_valid(_player) and _player.global_position.y > ABYSS_DEATH_Y:
			_handle_abyss_fall()
			return

	if _battle_active and not _transitioning and not _handling_fall and not GameState.active_quiz_open and not GameState.active_dialogue_open:
		if is_instance_valid(_boss) and not bool(_boss.get("is_defeated")) and not bool(_boss.get("is_attacking")):
			_attack_cooldown -= delta
			if _attack_cooldown <= 0.0:
				_trigger_next_continuous_attack()


func _spawn_bg_lightning(is_violet: bool) -> void:
	if not is_instance_valid(_env_container):
		return
	var bolt := Line2D.new()
	var sx := randf_range(75.0, 565.0)
	bolt.points = PackedVector2Array([
		Vector2(sx, -40.0),
		Vector2(sx + randf_range(-28.0, 28.0), 45.0),
		Vector2(sx + randf_range(-36.0, 36.0), 130.0),
		Vector2(sx + randf_range(-24.0, 24.0), 215.0),
		Vector2(sx + randf_range(-32.0, 32.0), 320.0),
	])
	bolt.width = 3.2
	bolt.default_color = Color(0.84, 0.72, 1.0, 0.92) if is_violet else Color(1.0, 0.36, 0.42, 0.90)
	bolt.z_index = -16
	_env_container.add_child(bolt)
	var tw := bolt.create_tween()
	tw.tween_property(bolt, "default_color:a", 0.0, 0.28)
	tw.finished.connect(bolt.queue_free)


func _handle_abyss_fall() -> void:
	_handle_boss_death_restart("TERJATUH KE JURANG! MENGULANG FASE %d BOS..." % (_phase_index + 1))


func _handle_boss_death_restart(reason_text: String) -> void:
	if _handling_fall or _death_restart_state != DeathRestartState.NONE:
		return
	if is_instance_valid(_approach_platform_root):
		_approach_platform_root.visible = false
	Engine.time_scale = 1.0
	if GameState.is_paused or get_tree().paused:
		GameState.set_paused(false)
	if quiz_ui and quiz_ui.is_quiz_open():
		quiz_ui.close_quiz()
	if dialogue_ui and GameState.active_dialogue_open:
		dialogue_ui.call("_finish_dialogue")
	# Keep level processing even if pause is toggled mid-death so restart can NEVER stall!
	process_mode = Node.PROCESS_MODE_ALWAYS
	_handling_fall = true
	_death_queued = false
	_battle_active = false
	_console_ready = false
	_console_node.visible = false
	_objective_arrow.visible = false
	_player.controls_locked = true
	_player.reset_virtual_inputs()
	if is_instance_valid(_boss):
		_boss.call("clear_active_attacks")

	AudioManager.play_sfx("capture", -0.05)
	if camera:
		camera.add_trauma(0.85)
		camera.tween_focus(Vector2(320.0, 210.0), Vector2(2.15, 2.15), 0.35)
	_flash_screen(Color(1.0, 0.12, 0.22, 0.65), 0.55)
	if hud:
		hud.set_gameplay_controls_allowed(false)
		hud.set_objective(reason_text)

	_death_restart_is_preboss = false
	_death_restart_state = DeathRestartState.HOLD
	_death_restart_elapsed = 0.0
	_death_restart_started_msec = Time.get_ticks_msec()


func _step_death_restart(dt: float) -> void:
	Engine.time_scale = 1.0
	if GameState.is_paused or get_tree().paused:
		GameState.set_paused(false)
	_death_restart_elapsed += dt
	var wall_ms := Time.get_ticks_msec() - _death_restart_started_msec

	if _death_restart_state == DeathRestartState.HOLD:
		if _death_restart_elapsed >= 0.60 or wall_ms >= 900:
			_death_restart_state = DeathRestartState.FADE_OUT
			_death_restart_elapsed = 0.0
	elif _death_restart_state == DeathRestartState.FADE_OUT:
		var dur := 0.32 if _death_restart_is_preboss else 0.36
		var a := clampf(_death_restart_elapsed / dur, 0.0, 1.0)
		if is_instance_valid(_death_fade_rect):
			_death_fade_rect.color.a = a
		if _death_restart_elapsed >= dur or wall_ms >= 1500:
			if is_instance_valid(_death_fade_rect):
				_death_fade_rect.color.a = 1.0
			if _death_restart_is_preboss:
				_apply_preboss_checkpoint_reset()
			else:
				_apply_boss_current_phase_reset()
			_death_restart_state = DeathRestartState.FADE_IN
			_death_restart_elapsed = 0.0
	elif _death_restart_state == DeathRestartState.FADE_IN:
		var dur := 0.32 if _death_restart_is_preboss else 0.36
		var a := clampf(1.0 - (_death_restart_elapsed / dur), 0.0, 1.0)
		if is_instance_valid(_death_fade_rect):
			_death_fade_rect.color.a = a
		if _death_restart_elapsed >= dur or wall_ms >= 2200:
			_finish_death_restart()


func _apply_boss_current_phase_reset() -> void:
	# RESTART ON THE EXACT PHASE WHERE PLAYER DIED (3 Fresh Lives + Current Stage Arena + Boss Form!)
	var current_stage := clampi(_phase_index + 1, 1, 3)
	GameState.reset_lives()
	if is_instance_valid(_approach_platform_root):
		_approach_platform_root.visible = false
	if is_instance_valid(_boss):
		_boss.call("reset_to_stage", current_stage)
	_build_arena_stage(current_stage, false)
	if is_instance_valid(_player):
		if current_stage == 2:
			_player.position = Vector2(242.0, 286.0)
		elif current_stage == 3:
			_player.position = Vector2(320.0, 296.0)
		else:
			_player.position = Vector2(320.0, CENTER_FLOOR_Y - 12.0)
		_player.velocity = Vector2.ZERO
		_player.invulnerable_time = 1.2
		_player.set("_hurt_anim_timer", 0.0)
	if camera:
		var z := 1.96 if current_stage == 1 else 1.92
		camera.tween_focus(Vector2(320.0, 180.0), Vector2(z, z), 0.40)


func _apply_preboss_checkpoint_reset() -> void:
	GameState.reset_lives()
	var resp_x := -175.0 if _preboss_checkpoint_reached else -1040.0
	if is_instance_valid(_player):
		_player.position = Vector2(resp_x, SIDE_FLOOR_Y - 12.0)
		_player.velocity = Vector2.ZERO
		_player.invulnerable_time = 1.0
		_player.set("_hurt_anim_timer", 0.0)


func _finish_death_restart() -> void:
	var was_preboss := _death_restart_is_preboss
	if is_instance_valid(_death_fade_rect):
		_death_fade_rect.color.a = 0.0
	_flash_active = false
	if is_instance_valid(_flash_rect):
		_flash_rect.color.a = 0.0
	_death_restart_state = DeathRestartState.NONE
	_death_restart_elapsed = 0.0
	_handling_fall = false
	_death_queued = false
	process_mode = Node.PROCESS_MODE_INHERIT
	if is_instance_valid(_player):
		_player.controls_locked = false
	if hud:
		hud.set_gameplay_controls_allowed(true)
	if not was_preboss:
		_battle_active = true
		_begin_phase(_phase_index)
	else:
		if hud:
			hud.set_objective("LEWATI KORIDOR REAKTOR MENUJU JEMBATAN INTI SYSTEM CORE!")


func _trigger_next_continuous_attack() -> void:
	var base_paces: Array[float] = [1.45, 1.15, 0.9]
	var pace: float = base_paces[_phase_index] if _phase_index < base_paces.size() else 0.95
	if _console_ready:
		pace += 0.6
	_attack_cooldown = pace

	var idx := _attack_index
	_attack_index += 1
	if _phase_index == 0:
		match idx % 3:
			0:
				_boss.call("execute_ground_shockwave")
			1:
				_boss.call("execute_core_laser", _player.global_position.x)
			2:
				_boss.call("execute_energy_slam", _player.global_position.x)
	elif _phase_index == 1:
		match idx % 4:
			0:
				_boss.call("execute_crossfire_cannon_barrage")
			1:
				_boss.call("execute_core_laser", _player.global_position.x)
			2:
				_boss.call("execute_ground_shockwave")
			3:
				_boss.call("execute_energy_slam", _player.global_position.x)
	else:
		match idx % 4:
			0:
				_boss.call("execute_apex_storm_rain")
			1:
				_boss.call("execute_core_laser", _player.global_position.x)
			2:
				_boss.call("execute_crossfire_cannon_barrage")
			3:
				_boss.call("execute_ground_shockwave")


func _on_boss_attack_finished() -> void:
	if not _battle_active or _console_ready or _transitioning or _handling_fall or GameState.active_quiz_open:
		return
	_attacks_survived_in_phase += 1
	if _attacks_survived_in_phase >= _required_waves:
		_expose_override_console_far_from_player()


func _expose_override_console_far_from_player() -> void:
	if _active_console_spots.is_empty():
		return
	var best_pos: Vector2 = _active_console_spots[0]
	var best_dist: float = -1.0
	for pos: Vector2 in _active_console_spots:
		var d := absf(pos.x - _player.global_position.x)
		if d > best_dist:
			best_dist = d
			best_pos = pos

	_console_node.position = best_pos
	if is_instance_valid(_console_sprite) and _tex_term_error:
		_console_sprite.texture = _tex_term_error
	_console_node.visible = true
	_console_ready = true
	_objective_arrow.visible = true
	_boss.call("set_overheated_visual", true)
	AudioManager.play_sfx("power_up", 0.08)
	if hud:
		hud.set_objective("INTI BOS TERBUKA! LARI KE TERMINAL MERAH DI BAWAH PANAH!")


func _on_console_entered(body: Node2D) -> void:
	if not _battle_active or not _console_ready or _transitioning or _handling_fall:
		return
	if not body.is_in_group("player") or GameState.active_quiz_open:
		return
	_open_boss_quiz()


func _open_boss_quiz() -> void:
	_console_ready = false
	_objective_arrow.visible = false
	if is_instance_valid(_player):
		_player.reset_virtual_inputs()
		_player.velocity.x = 0.0
	_boss.call("clear_active_attacks")
	if hud:
		hud.set_gameplay_controls_allowed(false)
	if quiz_ui and _phase_index < QUESTIONS.size():
		var qid := QUESTIONS[_phase_index]
		var prior_wrong: Array = _boss_wrong_options.get(qid, [])
		quiz_ui.open_quiz(qid, QUIZ_TIMER_SECS, true, prior_wrong)


func _on_quiz_wrong(question_id: String, selected: String) -> void:
	if _phase_index >= QUESTIONS.size() or question_id != QUESTIONS[_phase_index]:
		return
	# Remember wrong option so when player answers again, prior wrong options stay red & locked!
	var recorded: Array = _boss_wrong_options.get(question_id, [])
	if not selected.is_empty() and not recorded.has(selected):
		recorded.append(selected)
	_boss_wrong_options[question_id] = recorded

	# Deduct 1 heart on wrong answer during final boss!
	AudioManager.play_sfx("capture", 0.08)
	if camera:
		camera.add_trauma(0.45)
	var died := GameState.lose_life(1)
	if died:
		_death_queued = true
		_battle_active = false

	await get_tree().create_timer(0.68, true, false, true).timeout
	if not is_inside_tree() or _transitioning or _handling_fall:
		return
	if quiz_ui and quiz_ui.is_quiz_open():
		quiz_ui.close_quiz()
	if died:
		_handle_boss_death_restart("NYAWA HABIS! MENGULANG FASE %d BOS..." % (_phase_index + 1))
		return
	if is_instance_valid(_player):
		_player.reset_virtual_inputs()
		_player.velocity.x = 0.0
	if hud:
		hud.set_gameplay_controls_allowed(true)
	_console_node.visible = false
	_console_ready = false
	_required_waves = 2
	_attacks_survived_in_phase = 0
	_boss.call("set_overheated_visual", false)
	_attack_cooldown = 0.25
	if hud:
		hud.set_objective("JAWABAN SALAH (-1 NYAWA)! HINDARI SERANGAN BALASAN BOS!")


func _on_quiz_timeout(question_id: String) -> void:
	if _phase_index >= QUESTIONS.size() or question_id != QUESTIONS[_phase_index]:
		return
	# Waktu habis -> pertanyaan gugur (+0 poin) dan langsung lanjut ke fase bos berikutnya
	_on_quiz_correct(question_id, "timeout_forfeit")


func _on_quiz_correct(question_id: String, _consequence: String) -> void:
	if _phase_index >= QUESTIONS.size() or question_id != QUESTIONS[_phase_index]:
		return
	_battle_active = false
	_player.controls_locked = true
	_player.reset_virtual_inputs()
	if hud:
		hud.set_gameplay_controls_allowed(false)

	# Turn terminal BLUE (prop_terminal) on correct answer & fire cyan counter-beam into Titan's chest core!
	if is_instance_valid(_console_sprite) and _tex_term_fixed:
		_console_sprite.texture = _tex_term_fixed
	_counter_beam.clear_points()
	_counter_beam.add_point(_console_node.position + Vector2(0.0, -40.0))
	_counter_beam.add_point(_boss.position + Vector2(0.0, -2.0))
	_counter_beam.default_color = Color(0.15, 1.0, 0.88, 0.95)
	var b_tw := create_tween()
	b_tw.tween_property(_counter_beam, "default_color:a", 0.0, 0.55)
	await get_tree().create_timer(0.28).timeout
	if not is_inside_tree():
		return

	_console_node.visible = false
	await _boss.call("break_defense_layer")
	if not is_inside_tree():
		return

	var rem: int = int(_boss.get("shields_remaining"))
	_boss_hp_bar.value = float(rem)

	if rem <= 0:
		_defeat_boss()
		return

	# CINEMATIC BOSS EVOLUTION + ARENA TRANSFORMATION (Indoor -> Outdoor Storm -> Shattered Sky-Void!)
	var next_phase := _phase_index + 1
	var next_stage := next_phase + 1
	await _run_evolution_transition(next_stage)
	if not is_inside_tree():
		return

	_player.controls_locked = false
	_battle_active = true
	if hud:
		hud.set_gameplay_controls_allowed(true)
	_begin_phase(next_phase)


func _run_evolution_transition(next_stage: int) -> void:
	if hud:
		if next_stage == 2:
			hud.set_objective("PERINGATAN! SYSTEM GUARDIAN BEREVOLUSI KE FASE 2!")
		else:
			hud.set_objective("BAHAYA MAKSIMAL! EVOLUSI FINAL APEX LEVIATHAN!")

	# Dramatic Zoom-In on the mutating Boss!
	if camera:
		var z := 2.48 if next_stage == 2 else 2.58
		camera.tween_focus(Vector2(320.0, 146.0), Vector2(z, z), 0.65)
	_flash_screen(Color(1.0, 0.25, 0.18, 0.45), 0.5)

	await _boss.call("evolve_to_stage", next_stage)
	if not is_inside_tree():
		return

	# Transform arena environment & platforms, and place player safely on a solid deck!
	_build_arena_stage(next_stage, false)
	if next_stage == 2:
		_player.position = Vector2(242.0, 286.0)
	else:
		_player.position = Vector2(320.0, 296.0)
	_player.velocity = Vector2.ZERO
	_flash_screen(Color(1.0, 0.85, 0.92, 0.42), 0.55)

	if dialogue_ui:
		if next_stage == 2:
			dialogue_ui.start_dialogue([
				{
					"speaker": "boss",
					"mood": "angry",
					"text": "BATAS DAYA TERLAMPAUI. ATAP REAKTOR DIHANCURKAN — MODE OVERCLOCKED AKTIF!",
				},
				{
					"speaker": "professor",
					"mood": "shocked",
					"text": "Astaga, {player_name}! Jembatannya terbelah di tengah badai luar kota! Hati-hati melompati celah jurang saat menghindari serangannya!",
				},
			])
		else:
			dialogue_ui.start_dialogue([
				{
					"speaker": "boss",
					"mood": "angry",
					"text": "PROTOCOL APEX LEVIATHAN! SELURUH STRUKTUR AKAN RUNTUH BERSAMAMU!",
				},
				{
					"speaker": "player",
					"mood": "determined",
					"text": "Satu lapisan lagi! Aku tidak akan jatuh sekarang!",
				},
			])
		await dialogue_ui.dialogue_finished
	if not is_inside_tree():
		return

	# Smooth Zoom-Out to wide aerial view so all floating platforms & gaps are crystal clear!
	if camera:
		camera.tween_focus(Vector2(320.0, 180.0), Vector2(1.92, 1.92), 0.7)
	await get_tree().create_timer(0.4).timeout


func _on_player_hit_by_boss(_attack_name: String) -> void:
	if not _battle_active or _handling_fall or _death_queued or _transitioning or _death_restart_state != DeathRestartState.NONE or GameState.active_quiz_open or GameState.active_dialogue_open or _player.invulnerable_time > 0.0:
		return
	AudioManager.play_sfx("capture", 0.08)
	if camera:
		camera.add_trauma(0.55)
	var kb_dir := -1.0 if _player.global_position.x < 320.0 else 1.0
	_player.play_hurt(Vector2(kb_dir * 52.0, -125.0), 0.4)
	if GameState.lose_life(1):
		_death_queued = true
		_handle_boss_death_restart("NYAWA HABIS! MENGULANG FASE %d BOS..." % (_phase_index + 1))


func _defeat_boss() -> void:
	if _transitioning or not is_inside_tree():
		return
	if int(_boss.get("shields_remaining")) > 0:
		return
	_transitioning = true
	_battle_active = false
	_console_ready = false
	_console_node.visible = false
	_objective_arrow.visible = false
	_left_barrier_vis.visible = false
	_right_barrier_vis.visible = false
	_player.controls_locked = true
	_player.reset_virtual_inputs()
	if is_instance_valid(_boss):
		_boss.call("clear_active_attacks")
		_boss.set("is_defeated", true)
	GameState.mark_area_completed("system_core")
	if hud:
		hud.set_gameplay_controls_allowed(false)
		hud.set_objective("SYSTEM GUARDIAN MELEDAK & TUMBANG!")
	AudioManager.play_sfx("power_up", 0.0)
	if camera:
		camera.tween_focus(Vector2(320.0, 152.0), Vector2(2.24, 2.24), 0.7)

	# 1) KEEP chain explosion fireworks ("duar duar duar!"), then Guardian collapses in place (stays in arena)!
	if is_instance_valid(_boss):
		await _boss.call("play_chain_explosion_destruction")
	if not is_inside_tree():
		return

	# 2) Right in the SAME arena: Smooth Cyan Hologram of Professor Aria appears beside Hero -> Victory dialogue!
	if camera:
		camera.tween_focus(Vector2(300.0, 185.0), Vector2(2.1, 2.1), 0.65)
	await get_tree().create_timer(0.7).timeout
	if not is_inside_tree():
		return

	if dialogue_ui:
		dialogue_ui.start_dialogue([
			{
				"speaker": "professor",
				"mood": "happy",
				"text": "Luar biasa, {player_name}! System Guardian telah dilumpuhkan dan inti reaktor kembali stabil!",
			},
			{
				"speaker": "player",
				"mood": "happy",
				"text": "Akhirnya berhasil, Profesor! Energi pemulihannya mulai menyebar ke seluruh Kota EISD!",
			},
		])
		await dialogue_ui.dialogue_finished
	if not is_inside_tree():
		return

	area_completed.emit()


func _spawn_arena_hologram_aria() -> PanelContainer:
	var holo := PanelContainer.new()
	holo.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	holo.offset_left = 72
	holo.offset_right = 276
	holo.offset_top = -105.0
	holo.offset_bottom = 135.0
	holo.modulate.a = 0.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.11, 0.18, 0.84)
	sb.border_color = Color(0.0, 0.96, 0.86, 0.95)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(12)
	holo.add_theme_stylebox_override("panel", sb)
	_boss_bar_layer.add_child(holo)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	holo.add_child(v)

	var tag := Label.new()
	tag.text = "HOLOGRAM · PROFESOR ARIA"
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 11)
	tag.add_theme_color_override("font_color", Color(0.0, 0.98, 0.88))
	v.add_child(tag)

	var pic := TextureRect.new()
	var prof_happy := "res://assets/portraits/portrait_professor_happy.png"
	if not ResourceLoader.exists(prof_happy):
		prof_happy = "res://assets/portraits/portrait_professor.png"
	pic.texture = load(prof_happy) as Texture2D
	pic.custom_minimum_size = Vector2(168, 168)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.modulate = Color(0.78, 1.0, 0.98, 0.96)
	v.add_child(pic)
	return holo


func _build_preboss_corridor_obstacles() -> void:
	# Reactor Server Racks framing the pre-boss corridor
	var rack_tex := load("res://assets/sprites/server_rack_tall.png") as Texture2D
	if rack_tex:
		for rx: float in [-990.0, -595.0, -440.0, -140.0]:
			var rsp := Sprite2D.new()
			rsp.texture = rack_tex
			rsp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			rsp.position = Vector2(rx, SIDE_FLOOR_Y - 96.0)
			rsp.modulate = Color(0.50, 0.54, 0.66, 0.90)
			rsp.z_index = -9
			_approach_platform_root.add_child(rsp)

	# 2 Timed Laser Hazard Gates
	for lx: float in [-905.0, -405.0]:
		var laser := Node2D.new()
		laser.set_script(LASER_SCENE)
		laser.position = Vector2(lx, SIDE_FLOOR_Y)
		laser.set("laser_type", 1)
		laser.set("beam_length", 82.0)
		laser.set("warning_duration", 0.95)
		laser.set("active_duration", 1.15)
		laser.set("recovery_duration", 1.35)
		laser.set("phase_offset", 0.0 if lx < -700.0 else 0.9)
		laser.z_index = 4
		_approach_platform_root.add_child(laser)
		laser.connect("player_hit", func(_l: Node2D) -> void: _on_approach_hazard_hit())

	# Electrified Conduit on Deck 2
	var cond_tex := load("res://assets/sprites/prop_conduit.png") as Texture2D
	var cond_holder := Node2D.new()
	cond_holder.position = Vector2(-545.0, SIDE_FLOOR_Y)
	_approach_platform_root.add_child(cond_holder)
	if cond_tex:
		var csp := Sprite2D.new()
		csp.texture = cond_tex
		csp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		csp.position = Vector2(0.0, -14.0)
		csp.modulate = Color(1.08, 0.80, 0.78, 1.0)
		cond_holder.add_child(csp)
	var arcs := CPUParticles2D.new()
	arcs.position = Vector2(0.0, -16.0)
	arcs.amount = 18
	arcs.lifetime = 0.35
	arcs.direction = Vector2(0, -1)
	arcs.spread = 45.0
	arcs.gravity = Vector2(0, 120)
	arcs.initial_velocity_min = 45.0
	arcs.initial_velocity_max = 110.0
	arcs.color = Color(1.0, 0.24, 0.32, 0.98)
	cond_holder.add_child(arcs)
	var carea := Area2D.new()
	carea.collision_layer = 4
	carea.collision_mask = 1
	var ccol := CollisionShape2D.new()
	var csh := RectangleShape2D.new()
	csh.size = Vector2(36.0, 26.0)
	ccol.shape = csh
	ccol.position = Vector2(0.0, -13.0)
	carea.add_child(ccol)
	cond_holder.add_child(carea)
	carea.body_entered.connect(func(b: Node2D) -> void:
		if b.is_in_group("player"):
			_on_approach_hazard_hit()
	)
	_approach_conduits.append({"arcs": arcs, "col": ccol, "phase": 0.4})

	# Patrolling Security Cargo Crate on Deck 2
	var crate_tex := load("res://assets/sprites/prop_cargo_crate.png") as Texture2D
	var crate_holder := Node2D.new()
	crate_holder.position = Vector2(-470.0, SIDE_FLOOR_Y)
	_approach_platform_root.add_child(crate_holder)
	if crate_tex:
		var crsp := Sprite2D.new()
		crsp.texture = crate_tex
		crsp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		crsp.position = Vector2(0.0, -18.0)
		crsp.modulate = Color(1.06, 0.88, 0.86, 1.0)
		crate_holder.add_child(crsp)
	# Organic overloaded red-orange electric sparks signal active hazard without flat bars
	var cr_sparks := CPUParticles2D.new()
	cr_sparks.position = Vector2(0.0, -20.0)
	cr_sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	cr_sparks.emission_rect_extents = Vector2(16.0, 11.0)
	cr_sparks.emitting = true
	cr_sparks.amount = 10
	cr_sparks.lifetime = 0.36
	cr_sparks.direction = Vector2(0.0, -1.0)
	cr_sparks.spread = 120.0
	cr_sparks.gravity = Vector2(0.0, 160.0)
	cr_sparks.initial_velocity_min = 24.0
	cr_sparks.initial_velocity_max = 68.0
	cr_sparks.scale_amount_min = 1.6
	cr_sparks.scale_amount_max = 2.8
	cr_sparks.color = Color(1.0, 0.28, 0.30, 0.96)
	crate_holder.add_child(cr_sparks)
	var crarea := Area2D.new()
	crarea.collision_layer = 4
	crarea.collision_mask = 1
	var crcol := CollisionShape2D.new()
	var crsh := RectangleShape2D.new()
	crsh.size = Vector2(34.0, 30.0)
	crcol.shape = crsh
	crcol.position = Vector2(0.0, -15.0)
	crarea.add_child(crcol)
	crate_holder.add_child(crarea)
	crarea.body_entered.connect(func(b: Node2D) -> void:
		if b.is_in_group("player"):
			_on_approach_hazard_hit()
	)
	_approach_crates.append({"node": crate_holder, "origin_x": -470.0, "range": 28.0, "speed": 1.8})

	# Pre-Boss Staging Checkpoint Sensor (x = -175) rendered with energy conduit sprite
	_preboss_beacon = Sprite2D.new()
	_preboss_beacon.texture = cond_tex
	_preboss_beacon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_preboss_beacon.scale = Vector2(0.56, 0.56)
	_preboss_beacon.position = Vector2(-175.0, SIDE_FLOOR_Y - 27.0)
	_preboss_beacon.modulate = Color(1.0, 0.45, 0.35, 0.92)
	_approach_platform_root.add_child(_preboss_beacon)

	var cp_area := Area2D.new()
	cp_area.collision_layer = 8
	cp_area.collision_mask = 1
	var cp_col := CollisionShape2D.new()
	var cp_sh := RectangleShape2D.new()
	cp_sh.size = Vector2(40.0, 80.0)
	cp_col.shape = cp_sh
	cp_col.position = Vector2(-175.0, SIDE_FLOOR_Y - 40.0)
	cp_area.add_child(cp_col)
	_approach_platform_root.add_child(cp_area)
	cp_area.body_entered.connect(func(b: Node2D) -> void:
		if not _preboss_checkpoint_reached and b.is_in_group("player"):
			_preboss_checkpoint_reached = true
			if is_instance_valid(_preboss_beacon):
				_preboss_beacon.modulate = Color(0.65, 1.0, 0.95, 1.0)
			AudioManager.play_sfx("power_up", 0.1)
			if hud:
				hud.set_objective("CHECKPOINT AKTIF! LANGKAH KE JEMBATAN INTI DI KANAN!")
	)


func _spawn_approach_hover_platform(center_pos: Vector2, width: float, move_range: float, speed: float) -> void:
	var plat := AnimatableBody2D.new()
	plat.collision_layer = 2
	plat.sync_to_physics = true
	plat.position = center_pos
	plat.z_index = 1
	_approach_platform_root.add_child(plat)
	var tex := _tex_hover_plat if _tex_hover_plat else (load("res://assets/sprites/bridge_hover_platform.png") as Texture2D)
	if tex:
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.scale = Vector2(width / 96.0, 1.0)
		sp.position = Vector2(0.0, 4.0)
		plat.add_child(sp)
	var top_lip := ColorRect.new()
	top_lip.position = Vector2(-width * 0.5, -5.0)
	top_lip.size = Vector2(width, 2.5)
	top_lip.color = Color(0.35, 0.98, 1.0, 0.96)
	plat.add_child(top_lip)
	for tx: float in [-width * 0.3, width * 0.3]:
		var thruster := ColorRect.new()
		thruster.position = Vector2(tx - 6.0, 9.0)
		thruster.size = Vector2(12.0, 4.0)
		thruster.color = Color(0.18, 0.94, 1.0, 0.62)
		plat.add_child(thruster)
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(width, 14.0)
	col.shape = sh
	plat.add_child(col)
	_approach_hover_plats.append({"node": plat, "origin_x": center_pos.x, "range": move_range, "speed": speed})


func _on_approach_hazard_hit() -> void:
	if _intro_triggered or _handling_fall or _death_queued or _death_restart_state != DeathRestartState.NONE or _player.invulnerable_time > 0.0:
		return
	AudioManager.play_sfx("capture", 0.06)
	if camera:
		camera.add_trauma(0.45)
	_player.play_hurt(Vector2(-65.0, -125.0), 0.4)
	if GameState.lose_life(1):
		_death_queued = true
		_handle_preboss_respawn("NYAWA HABIS! MENGULANG DARI CHECKPOINT KORIDOR...")


func _handle_preboss_respawn(msg: String) -> void:
	if _handling_fall or _intro_triggered or _death_restart_state != DeathRestartState.NONE:
		return
	Engine.time_scale = 1.0
	if GameState.is_paused or get_tree().paused:
		GameState.set_paused(false)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_handling_fall = true
	_death_queued = false
	_player.controls_locked = true
	_player.reset_virtual_inputs()
	AudioManager.play_sfx("capture", -0.05)
	if hud:
		hud.set_gameplay_controls_allowed(false)
		hud.set_objective(msg)
	_death_restart_is_preboss = true
	_death_restart_state = DeathRestartState.FADE_OUT
	_death_restart_elapsed = 0.0
	_death_restart_started_msec = Time.get_ticks_msec()


func _flash_screen(col: Color, duration: float = 0.4) -> void:
	if not is_instance_valid(_flash_rect) or GameState.reduce_flashing:
		return
	_flash_base_color = col
	_flash_duration = maxf(0.05, duration)
	_flash_elapsed = 0.0
	_flash_active = true
	_flash_rect.color = col
