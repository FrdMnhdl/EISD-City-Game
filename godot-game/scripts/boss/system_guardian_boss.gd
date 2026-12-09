class_name SystemGuardianBoss
extends Node2D

signal attack_finished()
signal player_hit_by_attack(attack_name: String)

var shields_remaining: int = 3
var evolution_stage: int = 1
var is_defeated: bool = false
var is_attacking: bool = false
var is_emerged: bool = false
var camera: CameraRig = null
var track_target: Node2D = null

var _torso: Sprite2D
var _head: Sprite2D
var _core: Sprite2D
var _core_halo: Polygon2D
var _hand_l: Sprite2D
var _hand_r: Sprite2D
var _cannon_l: Sprite2D
var _cannon_r: Sprite2D

# Articulated hydraulic arm linkages
var _arm_l_outer: Line2D
var _arm_l_inner: Line2D
var _arm_r_outer: Line2D
var _arm_r_inner: Line2D
var _elbow_l: Polygon2D
var _elbow_r: Polygon2D
var _cannon_strut_l: Line2D
var _cannon_strut_r: Line2D

# Visual Evolution Overlays (Stage 2 Overclocked Crimson + Stage 3 Apex Leviathan Nightmare Wings!)
var _stage2_parts: Node2D
var _stage3_parts: Node2D
var _head_horns: Node2D
var _eye_flares: Node2D
var _aura_particles: CPUParticles2D

# Lower Armored Hover-Thruster Chassis (eliminates floating cut-off torso in flying boss battle!)
var _lower_chassis: Node2D
var _lower_armor_root: Node2D
var _pelvic_core_glow: Polygon2D
var _lower_vent_glows: Array[Polygon2D] = []
var _lower_conduit_glows: Array[Line2D] = []
var _thruster_flames: Array[Dictionary] = []
var _thruster_exhaust: CPUParticles2D

var _shield_arcs: Array[Polygon2D] = []
var _damage_sparks: CPUParticles2D
var _emerge_steam: CPUParticles2D
var _burst_particles: CPUParticles2D
var _attack_layer: Node2D
var _unit_circle_pts: PackedVector2Array = PackedVector2Array()
var _unit_ring_pts: PackedVector2Array = PackedVector2Array()

var _t: float = 0.0
var _core_spin_speed: float = 1.6
var _attack_epoch: int = 0
var _base_tint: Color = Color.WHITE
var _hand_l_rest := Vector2(-106.0, 32.0)
var _hand_r_rest := Vector2(106.0, 32.0)
var _cannon_l_rest := Vector2(-228.0, 26.0)
var _cannon_r_rest := Vector2(228.0, 26.0)
var _head_rest := Vector2(0.0, -108.0)
var _torso_rest := Vector2(0.0, -8.0)


func _ready() -> void:
	_build_articulated_titan()
	_build_evolution_layers()


func _build_articulated_titan() -> void:
	_torso = Sprite2D.new()
	_torso.texture = load("res://assets/sprites/boss_titan_torso.png") as Texture2D
	_torso.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_torso.position = _torso_rest
	_torso.scale = Vector2(1.14, 1.14)
	_torso.z_index = -10
	add_child(_torso)

	_build_lower_thruster_chassis()

	_cannon_strut_l = _make_arm_line(14.0, Color(0.18, 0.21, 0.27, 1.0), -8)
	_cannon_strut_r = _make_arm_line(14.0, Color(0.18, 0.21, 0.27, 1.0), -8)
	_arm_l_outer = _make_arm_line(24.0, Color(0.24, 0.28, 0.34, 1.0), -7)
	_arm_l_inner = _make_arm_line(8.0, Color(1.0, 0.52, 0.14, 0.9), -6)
	_arm_r_outer = _make_arm_line(24.0, Color(0.24, 0.28, 0.34, 1.0), -7)
	_arm_r_inner = _make_arm_line(8.0, Color(1.0, 0.52, 0.14, 0.9), -6)

	_elbow_l = _make_circle_poly(14.0, Color(0.45, 0.5, 0.58, 1.0))
	_elbow_l.z_index = -6
	add_child(_elbow_l)

	_elbow_r = _make_circle_poly(14.0, Color(0.45, 0.5, 0.58, 1.0))
	_elbow_r.z_index = -6
	add_child(_elbow_r)

	_core_halo = _make_circle_poly(56.0, Color(1.0, 0.45, 0.08, 0.3))
	_core_halo.position = Vector2(0.0, -2.0)
	_core_halo.z_index = -9
	add_child(_core_halo)

	_core = Sprite2D.new()
	_core.texture = load("res://assets/sprites/boss_titan_core.png") as Texture2D
	_core.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_core.position = Vector2(0.0, -2.0)
	_core.scale = Vector2(1.12, 1.12)
	_core.z_index = -8
	add_child(_core)

	_head = Sprite2D.new()
	_head.texture = load("res://assets/sprites/boss_titan_head.png") as Texture2D
	_head.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_head.position = _head_rest
	_head.scale = Vector2(1.15, 1.15)
	_head.z_index = -5
	add_child(_head)

	_cannon_l = Sprite2D.new()
	_cannon_l.texture = load("res://assets/sprites/boss_titan_cannon_l.png") as Texture2D
	_cannon_l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_cannon_l.position = _cannon_l_rest
	_cannon_l.scale = Vector2(1.15, 1.15)
	_cannon_l.z_index = -5
	add_child(_cannon_l)

	_cannon_r = Sprite2D.new()
	_cannon_r.texture = load("res://assets/sprites/boss_titan_cannon_r.png") as Texture2D
	_cannon_r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_cannon_r.position = _cannon_r_rest
	_cannon_r.scale = Vector2(1.15, 1.15)
	_cannon_r.z_index = -5
	add_child(_cannon_r)

	_hand_l = Sprite2D.new()
	_hand_l.texture = load("res://assets/sprites/boss_titan_hand_l.png") as Texture2D
	_hand_l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hand_l.position = _hand_l_rest
	_hand_l.scale = Vector2(1.12, 1.12)
	_hand_l.z_index = -4
	add_child(_hand_l)

	_hand_r = Sprite2D.new()
	_hand_r.texture = load("res://assets/sprites/boss_titan_hand_r.png") as Texture2D
	_hand_r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hand_r.position = _hand_r_rest
	_hand_r.scale = Vector2(1.12, 1.12)
	_hand_r.z_index = -4
	add_child(_hand_r)

	for i in 3:
		var ring := _make_ring_poly(62.0 + i * 11.0, 3.0, Color(1.0, 0.35 + i * 0.14, 0.15, 0.45))
		ring.position = Vector2(0.0, -2.0)
		ring.z_index = -3
		add_child(ring)
		_shield_arcs.append(ring)

	_damage_sparks = CPUParticles2D.new()
	_damage_sparks.position = Vector2(0.0, -2.0)
	_damage_sparks.emitting = false
	_damage_sparks.amount = 22
	_damage_sparks.one_shot = true
	_damage_sparks.explosiveness = 0.88
	_damage_sparks.lifetime = 0.65
	_damage_sparks.spread = 180.0
	_damage_sparks.gravity = Vector2(0, 260)
	_damage_sparks.initial_velocity_min = 70.0
	_damage_sparks.initial_velocity_max = 195.0
	_damage_sparks.scale_amount_min = 2.5
	_damage_sparks.scale_amount_max = 4.5
	_damage_sparks.color = Color(0.0, 0.96, 0.82, 1.0)
	_damage_sparks.z_index = 14
	add_child(_damage_sparks)

	_emerge_steam = CPUParticles2D.new()
	_emerge_steam.position = Vector2(0.0, 120.0)
	_emerge_steam.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_emerge_steam.emission_rect_extents = Vector2(210.0, 12.0)
	_emerge_steam.emitting = false
	_emerge_steam.amount = 22
	_emerge_steam.lifetime = 0.85
	_emerge_steam.direction = Vector2(0, -1)
	_emerge_steam.spread = 35.0
	_emerge_steam.gravity = Vector2(0, -80)
	_emerge_steam.initial_velocity_min = 60.0
	_emerge_steam.initial_velocity_max = 155.0
	_emerge_steam.scale_amount_min = 3.0
	_emerge_steam.scale_amount_max = 6.0
	_emerge_steam.color = Color(1.0, 0.55, 0.18, 0.75)
	_emerge_steam.z_index = 10
	add_child(_emerge_steam)

	_burst_particles = CPUParticles2D.new()
	_burst_particles.one_shot = true
	_burst_particles.explosiveness = 0.94
	_burst_particles.emitting = false
	_burst_particles.amount = 22
	_burst_particles.lifetime = 0.52
	_burst_particles.direction = Vector2(0.0, -0.4)
	_burst_particles.spread = 180.0
	_burst_particles.gravity = Vector2(0.0, 210.0)
	_burst_particles.initial_velocity_min = 65.0
	_burst_particles.initial_velocity_max = 190.0
	_burst_particles.scale_amount_min = 2.8
	_burst_particles.scale_amount_max = 5.2
	_burst_particles.color = Color(1.0, 0.72, 0.18, 0.95)
	_burst_particles.z_index = 19
	add_child(_burst_particles)

	_attack_layer = Node2D.new()
	_attack_layer.name = "AttackLayer"
	_attack_layer.z_index = 12
	add_child(_attack_layer)

	_refresh_shields()
	_update_arm_linkages()
	_update_lower_chassis_stage_visuals()


func _build_lower_thruster_chassis() -> void:
	_lower_chassis = Node2D.new()
	_lower_chassis.name = "LowerThrusterChassis"
	_lower_chassis.z_index = -11
	add_child(_lower_chassis)

	_lower_armor_root = Node2D.new()
	_lower_chassis.add_child(_lower_armor_root)

	var col_outline := Color(0.06, 0.08, 0.12, 1.0)
	var col_dark := Color(0.14, 0.17, 0.24, 1.0)
	var col_mid := Color(0.22, 0.27, 0.35, 1.0)
	var col_hi := Color(0.32, 0.38, 0.48, 1.0)

	# 1) Armored Waist Connector & Heavy Pelvic Skirt locking seamlessly onto bottom of torso (y = 118..188)
	var waist_outline := Polygon2D.new()
	waist_outline.polygon = PackedVector2Array([
		Vector2(-86.0, 118.0), Vector2(86.0, 118.0),
		Vector2(108.0, 144.0), Vector2(96.0, 174.0),
		Vector2(44.0, 180.0), Vector2(0.0, 188.0),
		Vector2(-44.0, 180.0), Vector2(-96.0, 174.0),
		Vector2(-108.0, 144.0),
	])
	waist_outline.color = col_outline
	_lower_armor_root.add_child(waist_outline)

	var waist_plate := Polygon2D.new()
	waist_plate.polygon = PackedVector2Array([
		Vector2(-78.0, 122.0), Vector2(78.0, 122.0),
		Vector2(98.0, 144.0), Vector2(88.0, 168.0),
		Vector2(40.0, 174.0), Vector2(0.0, 180.0),
		Vector2(-40.0, 174.0), Vector2(-88.0, 168.0),
		Vector2(-98.0, 144.0),
	])
	waist_plate.color = col_dark
	_lower_armor_root.add_child(waist_plate)

	# Beveled angular hip-skirt armor wings (left & right) + heat-vent slits
	for side: float in [-1.0, 1.0]:
		var hip_wing := Polygon2D.new()
		hip_wing.polygon = PackedVector2Array([
			Vector2(side * 42.0, 128.0),
			Vector2(side * 94.0, 144.0),
			Vector2(side * 86.0, 166.0),
			Vector2(side * 46.0, 168.0),
		])
		hip_wing.color = col_mid
		_lower_armor_root.add_child(hip_wing)

		var hip_bevel := Polygon2D.new()
		hip_bevel.polygon = PackedVector2Array([
			Vector2(side * 46.0, 130.0),
			Vector2(side * 88.0, 144.0),
			Vector2(side * 82.0, 150.0),
			Vector2(side * 48.0, 138.0),
		])
		hip_bevel.color = col_hi
		_lower_armor_root.add_child(hip_bevel)

		# 2 glowing heat-vent slits per hip skirt
		for vi in range(2):
			var vy := 148.0 + float(vi) * 9.0
			var vent := Polygon2D.new()
			vent.polygon = PackedVector2Array([
				Vector2(side * 54.0, vy),
				Vector2(side * 80.0, vy + 2.0),
				Vector2(side * 78.0, vy + 6.0),
				Vector2(side * 52.0, vy + 4.0),
			])
			vent.color = Color(1.0, 0.48, 0.14, 0.92)
			_lower_chassis.add_child(vent)
			_lower_vent_glows.append(vent)

		# Cyber-hydraulic stabilizer cable looping from lower waist to side booster pod
		var cable_outer := Line2D.new()
		cable_outer.width = 10.0
		cable_outer.default_color = col_outline
		cable_outer.joint_mode = Line2D.LINE_JOINT_ROUND
		cable_outer.points = PackedVector2Array([
			Vector2(side * 76.0, 124.0),
			Vector2(side * 116.0, 140.0),
			Vector2(side * 102.0, 168.0),
		])
		_lower_armor_root.add_child(cable_outer)

		var cable_glow := Line2D.new()
		cable_glow.width = 3.5
		cable_glow.default_color = Color(1.0, 0.50, 0.14, 0.88)
		cable_glow.joint_mode = Line2D.LINE_JOINT_ROUND
		cable_glow.points = cable_outer.points
		_lower_chassis.add_child(cable_glow)
		_lower_conduit_glows.append(cable_glow)

	# Central armored pelvic shield + glowing energy stabilizer core
	var center_shield := Polygon2D.new()
	center_shield.polygon = PackedVector2Array([
		Vector2(-32.0, 126.0), Vector2(32.0, 126.0),
		Vector2(26.0, 174.0), Vector2(0.0, 184.0), Vector2(-26.0, 174.0),
	])
	center_shield.color = col_mid
	_lower_armor_root.add_child(center_shield)

	var shield_hi := Polygon2D.new()
	shield_hi.polygon = PackedVector2Array([
		Vector2(-24.0, 130.0), Vector2(24.0, 130.0),
		Vector2(20.0, 140.0), Vector2(-20.0, 140.0),
	])
	shield_hi.color = col_hi
	_lower_armor_root.add_child(shield_hi)

	_pelvic_core_glow = Polygon2D.new()
	_pelvic_core_glow.polygon = PackedVector2Array([
		Vector2(-10.0, 144.0), Vector2(10.0, 144.0),
		Vector2(6.0, 170.0), Vector2(0.0, 176.0), Vector2(-6.0, 170.0),
	])
	_pelvic_core_glow.color = Color(1.0, 0.56, 0.14, 0.96)
	_lower_chassis.add_child(_pelvic_core_glow)

	# 2) Triple Heavy Rocket-Thruster Bell Nozzles (1 giant main central + 2 angled side booster pods)
	var thruster_specs := [
		{"pos": Vector2(0.0, 178.0), "rot": 0.0, "top_w": 30.0, "bot_w": 42.0, "h": 30.0, "flame_w": 38.0, "flame_len": 106.0, "phase": 0.0},
		{"pos": Vector2(-82.0, 166.0), "rot": 0.18, "top_w": 18.0, "bot_w": 26.0, "h": 26.0, "flame_w": 22.0, "flame_len": 72.0, "phase": 1.7},
		{"pos": Vector2(82.0, 166.0), "rot": -0.18, "top_w": 18.0, "bot_w": 26.0, "h": 26.0, "flame_w": 22.0, "flame_len": 72.0, "phase": 3.4},
	]
	for spec: Dictionary in thruster_specs:
		var pod := Node2D.new()
		pod.position = spec["pos"]
		pod.rotation = float(spec["rot"])
		_lower_chassis.add_child(pod)

		var tw := float(spec["top_w"])
		var bw := float(spec["bot_w"])
		var nh := float(spec["h"])
		var fw := float(spec["flame_w"])
		var fl := float(spec["flame_len"])

		# Outer fiery jet plume (drawn behind nozzle mouth)
		var outer_flame := Polygon2D.new()
		outer_flame.position = Vector2(0.0, nh - 3.0)
		outer_flame.polygon = PackedVector2Array([
			Vector2(-fw, 0.0), Vector2(fw, 0.0),
			Vector2(fw * 0.55, fl * 0.58), Vector2(0.0, fl),
			Vector2(-fw * 0.55, fl * 0.58),
		])
		outer_flame.color = Color(1.0, 0.38, 0.08, 0.72)
		outer_flame.z_index = -2
		pod.add_child(outer_flame)

		# Mid plasma cone
		var mid_flame := Polygon2D.new()
		mid_flame.position = Vector2(0.0, nh - 3.0)
		mid_flame.polygon = PackedVector2Array([
			Vector2(-fw * 0.68, 0.0), Vector2(fw * 0.68, 0.0),
			Vector2(fw * 0.34, fl * 0.48), Vector2(0.0, fl * 0.78),
			Vector2(-fw * 0.34, fl * 0.48),
		])
		mid_flame.color = Color(1.0, 0.62, 0.16, 0.92)
		mid_flame.z_index = -1
		pod.add_child(mid_flame)

		# Blinding hot inner plasma core
		var core_flame := Polygon2D.new()
		core_flame.position = Vector2(0.0, nh - 3.0)
		core_flame.polygon = PackedVector2Array([
			Vector2(-fw * 0.38, 0.0), Vector2(fw * 0.38, 0.0),
			Vector2(fw * 0.16, fl * 0.34), Vector2(0.0, fl * 0.52),
			Vector2(-fw * 0.16, fl * 0.34),
		])
		core_flame.color = Color(1.0, 0.96, 0.74, 0.98)
		core_flame.z_index = 0
		pod.add_child(core_flame)

		# Heavy armored nozzle bell housing
		var bell_out := Polygon2D.new()
		bell_out.polygon = PackedVector2Array([
			Vector2(-tw - 4.0, 0.0), Vector2(tw + 4.0, 0.0),
			Vector2(bw + 4.0, nh), Vector2(-bw - 4.0, nh),
		])
		bell_out.color = col_outline
		pod.add_child(bell_out)

		var bell_body := Polygon2D.new()
		bell_body.polygon = PackedVector2Array([
			Vector2(-tw, 2.0), Vector2(tw, 2.0),
			Vector2(bw, nh - 3.0), Vector2(-bw, nh - 3.0),
		])
		bell_body.color = col_mid
		pod.add_child(bell_body)

		var bell_rib := Polygon2D.new()
		bell_rib.polygon = PackedVector2Array([
			Vector2(-tw - 2.0, nh * 0.42), Vector2(tw + 2.0, nh * 0.42),
			Vector2(tw + 5.0, nh * 0.62), Vector2(-tw - 5.0, nh * 0.62),
		])
		bell_rib.color = col_hi
		pod.add_child(bell_rib)

		var nozzle_lip := Polygon2D.new()
		nozzle_lip.polygon = PackedVector2Array([
			Vector2(-bw + 4.0, nh - 5.0), Vector2(bw - 4.0, nh - 5.0),
			Vector2(bw - 2.0, nh), Vector2(-bw + 2.0, nh),
		])
		nozzle_lip.color = Color(1.0, 0.74, 0.34, 0.95)
		pod.add_child(nozzle_lip)

		_thruster_flames.append({
			"outer": outer_flame,
			"mid": mid_flame,
			"core": core_flame,
			"lip": nozzle_lip,
			"phase": float(spec["phase"]),
		})

	# Continuous downward plasma exhaust sparks from the giant thruster assembly
	_thruster_exhaust = CPUParticles2D.new()
	_thruster_exhaust.position = Vector2(0.0, 206.0)
	_thruster_exhaust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_thruster_exhaust.emission_rect_extents = Vector2(92.0, 6.0)
	_thruster_exhaust.emitting = true
	_thruster_exhaust.amount = 28
	_thruster_exhaust.lifetime = 0.42
	_thruster_exhaust.direction = Vector2(0.0, 1.0)
	_thruster_exhaust.spread = 16.0
	_thruster_exhaust.gravity = Vector2.ZERO
	_thruster_exhaust.initial_velocity_min = 160.0
	_thruster_exhaust.initial_velocity_max = 280.0
	_thruster_exhaust.scale_amount_min = 2.2
	_thruster_exhaust.scale_amount_max = 4.6
	_thruster_exhaust.color = Color(1.0, 0.58, 0.18, 0.85)
	_thruster_exhaust.z_index = -3
	_lower_chassis.add_child(_thruster_exhaust)


func _update_lower_chassis_stage_visuals() -> void:
	var outer_col := Color(1.0, 0.38, 0.08, 0.72)
	var mid_col := Color(1.0, 0.62, 0.16, 0.92)
	var core_col := Color(1.0, 0.96, 0.74, 0.98)
	var vent_col := Color(1.0, 0.50, 0.14, 0.92)
	if evolution_stage == 2:
		outer_col = Color(1.0, 0.18, 0.10, 0.80)
		mid_col = Color(1.0, 0.40, 0.12, 0.96)
		core_col = Color(1.0, 0.92, 0.68, 1.0)
		vent_col = Color(1.0, 0.24, 0.14, 0.96)
	elif evolution_stage >= 3:
		outer_col = Color(0.95, 0.10, 0.48, 0.84)
		mid_col = Color(1.0, 0.22, 0.58, 0.96)
		core_col = Color(1.0, 0.88, 0.98, 1.0)
		vent_col = Color(1.0, 0.16, 0.48, 0.98)
	if is_instance_valid(_pelvic_core_glow):
		_pelvic_core_glow.color = mid_col
	for v in _lower_vent_glows:
		if is_instance_valid(v):
			v.color = vent_col
	for c in _lower_conduit_glows:
		if is_instance_valid(c):
			c.default_color = vent_col
	for fl: Dictionary in _thruster_flames:
		if is_instance_valid(fl["outer"]):
			(fl["outer"] as Polygon2D).color = outer_col
		if is_instance_valid(fl["mid"]):
			(fl["mid"] as Polygon2D).color = mid_col
		if is_instance_valid(fl["core"]):
			(fl["core"] as Polygon2D).color = core_col
		if is_instance_valid(fl["lip"]):
			(fl["lip"] as Polygon2D).color = mid_col
	if is_instance_valid(_thruster_exhaust):
		_thruster_exhaust.color = mid_col
		_thruster_exhaust.emitting = not is_defeated


func _build_evolution_layers() -> void:
	# STAGE 2 EVOLUTION: Jagged Overclocked Shoulder Blades + Molten Armor Fins + Head Horns!
	_stage2_parts = Node2D.new()
	_stage2_parts.visible = false
	_stage2_parts.z_index = -11
	add_child(_stage2_parts)

	for side: float in [-1.0, 1.0]:
		var blade_outer := Polygon2D.new()
		blade_outer.polygon = PackedVector2Array([
			Vector2(side * 120.0, -76.0),
			Vector2(side * 255.0, -158.0),
			Vector2(side * 228.0, -72.0),
			Vector2(side * 276.0, -96.0),
			Vector2(side * 192.0, -18.0),
			Vector2(side * 124.0, -24.0),
		])
		blade_outer.color = Color(0.18, 0.06, 0.09, 0.98)
		_stage2_parts.add_child(blade_outer)

		var blade_glow := Polygon2D.new()
		blade_glow.polygon = PackedVector2Array([
			Vector2(side * 136.0, -68.0),
			Vector2(side * 242.0, -142.0),
			Vector2(side * 214.0, -74.0),
			Vector2(side * 144.0, -34.0),
		])
		blade_glow.color = Color(1.0, 0.24, 0.14, 0.92)
		_stage2_parts.add_child(blade_glow)

	_head_horns = Node2D.new()
	_head_horns.visible = false
	_head_horns.z_index = 1
	_head.add_child(_head_horns)
	for side: float in [-1.0, 1.0]:
		var horn := Polygon2D.new()
		horn.polygon = PackedVector2Array([
			Vector2(side * 20.0, -32.0),
			Vector2(side * 58.0, -76.0),
			Vector2(side * 38.0, -26.0),
		])
		horn.color = Color(1.0, 0.28, 0.14, 1.0)
		_head_horns.add_child(horn)

	_eye_flares = Node2D.new()
	_eye_flares.visible = false
	_eye_flares.z_index = 2
	_head.add_child(_eye_flares)
	for side: float in [-1.0, 1.0]:
		var flare := Polygon2D.new()
		flare.polygon = PackedVector2Array([
			Vector2(side * 14.0, -4.0),
			Vector2(side * 52.0, -16.0),
			Vector2(side * 44.0, -2.0),
		])
		flare.color = Color(1.0, 0.16, 0.34, 0.9)
		_eye_flares.add_child(flare)

	# STAGE 3 EVOLUTION: Colossal Nightmare Crimson-Violet Energy Wings + Demonic Crown Halo!
	_stage3_parts = Node2D.new()
	_stage3_parts.visible = false
	_stage3_parts.z_index = -12
	add_child(_stage3_parts)

	for side: float in [-1.0, 1.0]:
		var wing_pts_list := [
			PackedVector2Array([Vector2(side * 95.0, -45.0), Vector2(side * 340.0, -210.0), Vector2(side * 280.0, -90.0)]),
			PackedVector2Array([Vector2(side * 105.0, -18.0), Vector2(side * 360.0, -110.0), Vector2(side * 290.0, -18.0)]),
			PackedVector2Array([Vector2(side * 105.0, 10.0), Vector2(side * 330.0, -20.0), Vector2(side * 255.0, 52.0)]),
		]
		for k in wing_pts_list.size():
			var w_poly := Polygon2D.new()
			w_poly.polygon = wing_pts_list[k]
			w_poly.color = Color(0.95, 0.12, 0.38, 0.78 - k * 0.12)
			_stage3_parts.add_child(w_poly)

	var nightmare_ring := _make_ring_poly(145.0, 6.0, Color(1.0, 0.14, 0.42, 0.55))
	nightmare_ring.position = Vector2(0.0, -56.0)
	_stage3_parts.add_child(nightmare_ring)

	_aura_particles = CPUParticles2D.new()
	_aura_particles.position = Vector2(0.0, 10.0)
	_aura_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_aura_particles.emission_rect_extents = Vector2(230.0, 90.0)
	_aura_particles.emitting = false
	_aura_particles.amount = 20
	_aura_particles.lifetime = 0.85
	_aura_particles.direction = Vector2(0, -1)
	_aura_particles.spread = 35.0
	_aura_particles.gravity = Vector2(0, -90)
	_aura_particles.initial_velocity_min = 45.0
	_aura_particles.initial_velocity_max = 125.0
	_aura_particles.scale_amount_min = 2.0
	_aura_particles.scale_amount_max = 4.5
	_aura_particles.color = Color(1.0, 0.25, 0.3, 0.85)
	_aura_particles.z_index = -2
	add_child(_aura_particles)


func _make_arm_line(w: float, col: Color, z: int) -> Line2D:
	var ln := Line2D.new()
	ln.width = w
	ln.default_color = col
	ln.joint_mode = Line2D.LINE_JOINT_ROUND
	ln.begin_cap_mode = Line2D.LINE_CAP_ROUND
	ln.end_cap_mode = Line2D.LINE_CAP_ROUND
	ln.z_index = z
	add_child(ln)
	return ln


func _make_circle_poly(r: float, col: Color) -> Polygon2D:
	if _unit_circle_pts.is_empty():
		for i in 16:
			var a := (float(i) / 16.0) * TAU
			_unit_circle_pts.append(Vector2(cos(a), sin(a)))
	var poly := Polygon2D.new()
	var pts := PackedVector2Array()
	for p in _unit_circle_pts:
		pts.append(p * r)
	poly.polygon = pts
	poly.color = col
	return poly


func _make_ring_poly(radius: float, thickness: float, col: Color) -> Polygon2D:
	var poly := Polygon2D.new()
	var pts := PackedVector2Array()
	var segs := 20
	for i in range(segs + 1):
		var a := (float(i) / float(segs)) * TAU
		pts.append(Vector2(cos(a) * radius, sin(a) * radius))
	for i in range(segs, -1, -1):
		var a := (float(i) / float(segs)) * TAU
		pts.append(Vector2(cos(a) * (radius - thickness), sin(a) * (radius - thickness)))
	poly.polygon = pts
	poly.color = col
	return poly


func _refresh_shields() -> void:
	for i in _shield_arcs.size():
		_shield_arcs[i].visible = shields_remaining > i


func _update_arm_linkages() -> void:
	if not _torso or not _hand_l or not _hand_r:
		return
	var ty := _torso.position.y
	var shoulder_l := Vector2(-132.0, ty - 40.0)
	var shoulder_r := Vector2(132.0, ty - 40.0)
	var fist_l := _hand_l.position + Vector2(-8.0, -8.0)
	var fist_r := _hand_r.position + Vector2(8.0, -8.0)
	var elbow_l_pos := Vector2(lerpf(shoulder_l.x, fist_l.x, 0.5) - 34.0, lerpf(shoulder_l.y, fist_l.y, 0.5) - 16.0)
	var elbow_r_pos := Vector2(lerpf(shoulder_r.x, fist_r.x, 0.5) + 34.0, lerpf(shoulder_r.y, fist_r.y, 0.5) - 16.0)

	_arm_l_outer.points = PackedVector2Array([shoulder_l, elbow_l_pos, fist_l])
	_arm_l_inner.points = PackedVector2Array([shoulder_l, elbow_l_pos, fist_l])
	_arm_r_outer.points = PackedVector2Array([shoulder_r, elbow_r_pos, fist_r])
	_arm_r_inner.points = PackedVector2Array([shoulder_r, elbow_r_pos, fist_r])
	_elbow_l.position = elbow_l_pos
	_elbow_r.position = elbow_r_pos

	if _cannon_l and _cannon_r:
		_cannon_strut_l.points = PackedVector2Array([Vector2(-156.0, ty - 18.0), _cannon_l.position + Vector2(22.0, -8.0)])
		_cannon_strut_r.points = PackedVector2Array([Vector2(156.0, ty - 18.0), _cannon_r.position + Vector2(-22.0, -8.0)])


func emerge_from_abyss(target_y: float = 164.0) -> void:
	visible = true
	is_emerged = false
	position.y = 445.0
	_emerge_steam.emitting = true
	AudioManager.play_sfx("alarm", -0.05)
	if camera:
		camera.add_trauma(0.85)

	var rise_tw := create_tween()
	rise_tw.tween_property(self, "position:y", target_y, 2.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.95).timeout
	if not is_inside_tree():
		return
	AudioManager.play_sfx("boss_slam", -0.04)
	if camera:
		camera.add_trauma(0.75)
	await rise_tw.finished
	if not is_inside_tree():
		return
	_emerge_steam.emitting = false
	is_emerged = true

	var ready_tw := create_tween().set_parallel(true)
	ready_tw.tween_property(_hand_l, "position", _hand_l_rest + Vector2(-24.0, -22.0), 0.25).set_trans(Tween.TRANS_BACK)
	ready_tw.tween_property(_hand_r, "position", _hand_r_rest + Vector2(24.0, -22.0), 0.25).set_trans(Tween.TRANS_BACK)
	await ready_tw.finished
	if not is_inside_tree():
		return
	AudioManager.play_sfx("boss_slam", 0.04)
	if camera:
		camera.add_trauma(0.55)


func evolve_to_stage(stage: int) -> void:
	evolution_stage = clampi(stage, 1, 3)
	clear_active_attacks()
	AudioManager.play_sfx("alarm", 0.08)
	AudioManager.play_sfx("boss_slam", -0.06)
	if camera:
		camera.add_trauma(0.9)
	_damage_sparks.color = Color(1.0, 0.22, 0.36, 1.0)
	_damage_sparks.restart()
	_damage_sparks.emitting = true

	if evolution_stage == 2:
		_base_tint = Color(1.0, 0.68, 0.62, 1.0)
		_core_spin_speed = 3.2
		_stage2_parts.visible = true
		_head_horns.visible = true
		_eye_flares.visible = true
		_aura_particles.color = Color(1.0, 0.34, 0.16, 0.9)
		_aura_particles.emitting = true
		_arm_l_inner.default_color = Color(1.0, 0.2, 0.2, 1.0)
		_arm_r_inner.default_color = Color(1.0, 0.2, 0.2, 1.0)
		_core_halo.color = Color(1.0, 0.24, 0.12, 0.55)
		_update_lower_chassis_stage_visuals()
		var tw := create_tween().set_parallel(true)
		tw.tween_property(self, "scale", Vector2(1.06, 1.06), 0.75).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		for part: Sprite2D in [_torso, _head, _hand_l, _hand_r, _cannon_l, _cannon_r]:
			tw.tween_property(part, "modulate", _base_tint, 0.65)
		if is_instance_valid(_lower_armor_root):
			tw.tween_property(_lower_armor_root, "modulate", _base_tint, 0.65)
		await tw.finished
	elif evolution_stage == 3:
		_base_tint = Color(0.92, 0.44, 0.62, 1.0)
		_core_spin_speed = 5.4
		_stage2_parts.visible = true
		_stage3_parts.visible = true
		_head_horns.visible = true
		_eye_flares.visible = true
		_aura_particles.color = Color(1.0, 0.12, 0.46, 0.95)
		_aura_particles.amount = 28
		_aura_particles.emitting = true
		_arm_l_inner.default_color = Color(1.0, 0.12, 0.45, 1.0)
		_arm_r_inner.default_color = Color(1.0, 0.12, 0.45, 1.0)
		_core_halo.color = Color(1.0, 0.12, 0.42, 0.72)
		_update_lower_chassis_stage_visuals()
		var tw := create_tween().set_parallel(true)
		tw.tween_property(self, "scale", Vector2(1.12, 1.12), 0.85).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		for part: Sprite2D in [_torso, _head, _hand_l, _hand_r, _cannon_l, _cannon_r]:
			tw.tween_property(part, "modulate", _base_tint, 0.7)
		if is_instance_valid(_lower_armor_root):
			tw.tween_property(_lower_armor_root, "modulate", _base_tint, 0.7)
		await tw.finished


func reset_to_stage_one() -> void:
	reset_to_stage(1)


func reset_to_stage(stage: int) -> void:
	var target_stage := clampi(stage, 1, 3)
	Engine.time_scale = 1.0
	clear_active_attacks()
	evolution_stage = target_stage
	shields_remaining = 4 - target_stage
	is_defeated = false
	is_emerged = true
	visible = true
	rotation = 0.0
	position = Vector2(320.0, 164.0)
	_damage_sparks.emitting = false
	_emerge_steam.emitting = false
	if is_instance_valid(_burst_particles):
		_burst_particles.emitting = false

	if target_stage == 1:
		_base_tint = Color.WHITE
		_core_spin_speed = 1.6
		scale = Vector2.ONE
		_stage2_parts.visible = false
		_stage3_parts.visible = false
		_head_horns.visible = false
		_eye_flares.visible = false
		_aura_particles.emitting = false
		_arm_l_inner.default_color = Color(1.0, 0.52, 0.14, 0.9)
		_arm_r_inner.default_color = Color(1.0, 0.52, 0.14, 0.9)
		_core_halo.color = Color(1.0, 0.45, 0.08, 0.3)
	elif target_stage == 2:
		_base_tint = Color(1.0, 0.68, 0.62, 1.0)
		_core_spin_speed = 3.2
		scale = Vector2(1.06, 1.06)
		_stage2_parts.visible = true
		_stage3_parts.visible = false
		_head_horns.visible = true
		_eye_flares.visible = true
		_aura_particles.color = Color(1.0, 0.34, 0.16, 0.9)
		_aura_particles.amount = 20
		_aura_particles.emitting = true
		_arm_l_inner.default_color = Color(1.0, 0.2, 0.2, 1.0)
		_arm_r_inner.default_color = Color(1.0, 0.2, 0.2, 1.0)
		_core_halo.color = Color(1.0, 0.24, 0.12, 0.55)
	else:
		_base_tint = Color(0.92, 0.44, 0.62, 1.0)
		_core_spin_speed = 5.4
		scale = Vector2(1.12, 1.12)
		_stage2_parts.visible = true
		_stage3_parts.visible = true
		_head_horns.visible = true
		_eye_flares.visible = true
		_aura_particles.color = Color(1.0, 0.12, 0.46, 0.95)
		_aura_particles.amount = 28
		_aura_particles.emitting = true
		_arm_l_inner.default_color = Color(1.0, 0.12, 0.45, 1.0)
		_arm_r_inner.default_color = Color(1.0, 0.12, 0.45, 1.0)
		_core_halo.color = Color(1.0, 0.12, 0.42, 0.72)

	for part: Sprite2D in [_torso, _head, _hand_l, _hand_r, _cannon_l, _cannon_r]:
		part.modulate = _base_tint
	_core.modulate = Color.WHITE
	if is_instance_valid(_lower_armor_root):
		_lower_armor_root.modulate = _base_tint
	_head.position = _head_rest
	_hand_l.position = _hand_l_rest
	_hand_r.position = _hand_r_rest
	_cannon_l.position = _cannon_l_rest
	_cannon_r.position = _cannon_r_rest
	_refresh_shields()
	_update_arm_linkages()
	_update_lower_chassis_stage_visuals()


func set_overheated_visual(overheated: bool) -> void:
	if overheated:
		_core_spin_speed = 0.5
		if _core_halo:
			_core_halo.color = Color(0.0, 0.96, 0.82, 0.65)
	else:
		_core_spin_speed = 1.6 if evolution_stage == 1 else (3.2 if evolution_stage == 2 else 5.4)
		if _core_halo:
			if evolution_stage == 3:
				_core_halo.color = Color(1.0, 0.12, 0.42, 0.72)
			elif evolution_stage == 2:
				_core_halo.color = Color(1.0, 0.24, 0.12, 0.55)
			else:
				_core_halo.color = Color(1.0, 0.45, 0.08, 0.3)


func _process(delta: float) -> void:
	if is_defeated:
		_update_arm_linkages()
		return
	_t += delta
	var breath_amp := 4.5 if evolution_stage == 1 else (6.0 if evolution_stage == 2 else 7.5)
	var breath := sin(_t * (2.1 + evolution_stage * 0.45)) * breath_amp
	if _torso:
		_torso.position.y = _torso_rest.y + breath
	if is_instance_valid(_lower_chassis):
		_lower_chassis.position.y = breath
		var stage_boost := 1.0 if evolution_stage == 1 else (1.22 if evolution_stage == 2 else 1.38)
		for fl: Dictionary in _thruster_flames:
			var ph := float(fl["phase"])
			var flick := sin(_t * 36.0 + ph) * 0.18 + cos(_t * 23.0 + ph) * 0.10
			if is_instance_valid(fl["outer"]):
				(fl["outer"] as Polygon2D).scale = Vector2(0.94 + flick * 0.22, (0.92 + flick) * stage_boost)
			if is_instance_valid(fl["mid"]):
				(fl["mid"] as Polygon2D).scale = Vector2(0.95 + flick * 0.18, (0.94 + flick * 0.9) * stage_boost)
			if is_instance_valid(fl["core"]):
				(fl["core"] as Polygon2D).scale = Vector2(0.96 + flick * 0.14, (0.95 + flick * 0.8) * stage_boost)
	if _core:
		_core.position.y = -2.0 + breath
		_core.rotation += delta * _core_spin_speed
	if _core_halo:
		_core_halo.position.y = -2.0 + breath
		var pulse := 0.94 + 0.1 * sin(_t * 6.0)
		_core_halo.scale = Vector2(pulse, pulse)
	if _stage2_parts and _stage2_parts.visible:
		_stage2_parts.position.y = breath * 0.9
	if _stage3_parts and _stage3_parts.visible:
		_stage3_parts.position.y = breath * 1.15
		var wing_flare := 1.0 + 0.03 * sin(_t * 4.5)
		_stage3_parts.scale = Vector2(wing_flare, 1.0)
	for i in _shield_arcs.size():
		var ring := _shield_arcs[i]
		ring.position.y = -2.0 + breath
		ring.rotation += delta * (0.6 if i % 2 == 0 else -0.8)

	if _head:
		var look_x := 0.0
		if is_instance_valid(track_target):
			look_x = clampf((track_target.global_position.x - global_position.x) * 0.045, -10.0, 10.0)
		_head.position.x = lerpf(_head.position.x, look_x, clampf(delta * 5.0, 0.0, 1.0))
		_head.position.y = _head_rest.y + breath * 1.15
		_head.rotation = lerpf(_head.rotation, look_x * 0.008, clampf(delta * 5.0, 0.0, 1.0))

	if is_emerged and not is_attacking:
		var hand_bob := sin(_t * 2.6 + 0.6) * 5.5
		var cannon_bob := cos(_t * 1.9) * 3.5
		_hand_l.position = _hand_l.position.lerp(_hand_l_rest + Vector2(0.0, hand_bob), clampf(delta * 6.0, 0.0, 1.0))
		_hand_r.position = _hand_r.position.lerp(_hand_r_rest + Vector2(0.0, -hand_bob), clampf(delta * 6.0, 0.0, 1.0))
		_cannon_l.position = _cannon_l.position.lerp(_cannon_l_rest + Vector2(0.0, cannon_bob), clampf(delta * 6.0, 0.0, 1.0))
		_cannon_r.position = _cannon_r.position.lerp(_cannon_r_rest + Vector2(0.0, -cannon_bob), clampf(delta * 6.0, 0.0, 1.0))

	_update_arm_linkages()


func break_defense_layer() -> void:
	shields_remaining = maxi(0, shields_remaining - 1)
	_refresh_shields()
	AudioManager.play_sfx("boss_hit", 0.04)
	if camera:
		camera.add_trauma(0.85)
		camera.trigger_hit_stop(0.08, 0.08)

	_damage_sparks.color = Color(0.0, 0.96, 0.82, 1.0)
	_damage_sparks.restart()
	_damage_sparks.emitting = true

	var tw := create_tween().set_parallel(true)
	for part: Sprite2D in [_torso, _head, _core, _hand_l, _hand_r, _cannon_l, _cannon_r]:
		tw.tween_property(part, "modulate", Color(0.25, 1.0, 0.88, 1.0), 0.09)
	if is_instance_valid(_lower_armor_root):
		tw.tween_property(_lower_armor_root, "modulate", Color(0.25, 1.0, 0.88, 1.0), 0.09)
	tw.tween_property(_head, "position:y", _head_rest.y - 16.0, 0.12)
	tw.tween_property(_hand_l, "position:x", _hand_l_rest.x - 28.0, 0.14)
	tw.tween_property(_hand_r, "position:x", _hand_r_rest.x + 28.0, 0.14)
	await tw.finished
	if not is_inside_tree():
		return

	var rec := create_tween().set_parallel(true)
	for part: Sprite2D in [_torso, _head, _hand_l, _hand_r, _cannon_l, _cannon_r]:
		rec.tween_property(part, "modulate", _base_tint, 0.25)
	if is_instance_valid(_lower_armor_root):
		rec.tween_property(_lower_armor_root, "modulate", _base_tint, 0.25)
	rec.tween_property(_core, "modulate", Color.WHITE, 0.25)
	await rec.finished
	if not is_inside_tree():
		return

	if shields_remaining <= 0:
		is_defeated = true
		clear_active_attacks()
		_aura_particles.emitting = false


func play_chain_explosion_destruction() -> void:
	is_defeated = true
	clear_active_attacks()
	_aura_particles.emitting = false

	# Phase A: Rapid staggered multi-explosions across torso, arms, cannons, head ("DUAR DUAR DUAR!")
	var explosion_offsets: Array[Vector2] = [
		Vector2(-125.0, -18.0),
		Vector2(130.0, -14.0),
		Vector2(-56.0, -48.0),
		Vector2(62.0, 12.0),
		Vector2(-160.0, 26.0),
		Vector2(158.0, 28.0),
		Vector2(0.0, -76.0),
	]
	for i in explosion_offsets.size():
		if not is_inside_tree():
			return
		var pos := explosion_offsets[i]
		_spawn_explosion_burst(pos, 52.0, i % 2 == 0)
		AudioManager.play_sfx("boss_slam" if i % 2 == 0 else "boss_hit", -0.05 + i * 0.04)
		if camera:
			camera.add_trauma(0.45)
		var flash_col := Color(1.0, 0.72, 0.28, 1.0) if i % 2 == 0 else Color(1.0, 1.0, 1.0, 1.0)
		for part: Sprite2D in [_torso, _head, _core, _hand_l, _hand_r, _cannon_l, _cannon_r]:
			part.modulate = flash_col
		position += Vector2(randf_range(-5.0, 5.0), randf_range(-4.0, 4.0))
		await get_tree().create_timer(0.18).timeout
		if not is_inside_tree():
			return
		for part: Sprite2D in [_torso, _head, _core, _hand_l, _hand_r, _cannon_l, _cannon_r]:
			part.modulate = _base_tint

	# Phase B: FINAL MASSIVE CORE DETONATION ("DUARRRR!") -> Guardian collapses in place (stays visible for ending dialogue!)
	AudioManager.play_sfx("boss_slam", -0.14)
	AudioManager.play_sfx("capture", -0.08)
	if camera:
		camera.add_trauma(1.0)
		camera.trigger_hit_stop(0.09, 0.08)

	_spawn_explosion_burst(Vector2(0.0, -24.0), 145.0, true)
	_spawn_explosion_burst(Vector2(-35.0, -8.0), 110.0, false)
	_spawn_explosion_burst(Vector2(35.0, -42.0), 110.0, true)

	_damage_sparks.amount = 48
	_damage_sparks.color = Color(1.0, 0.62, 0.16, 1.0)
	_damage_sparks.restart()
	_damage_sparks.emitting = true

	var collapse_tw := create_tween().set_parallel(true)
	collapse_tw.tween_property(self, "position:y", position.y + 44.0, 0.72).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	collapse_tw.tween_property(self, "rotation", 0.06, 0.72)
	collapse_tw.tween_property(_head, "position", _head_rest + Vector2(6.0, 22.0), 0.72)
	collapse_tw.tween_property(_hand_l, "position", _hand_l_rest + Vector2(-18.0, 28.0), 0.72)
	collapse_tw.tween_property(_hand_r, "position", _hand_r_rest + Vector2(18.0, 28.0), 0.72)
	for part: Sprite2D in [_torso, _head, _hand_l, _hand_r, _cannon_l, _cannon_r]:
		collapse_tw.tween_property(part, "modulate", Color(0.55, 0.62, 0.72, 1.0), 0.72)
	if is_instance_valid(_lower_armor_root):
		collapse_tw.tween_property(_lower_armor_root, "modulate", Color(0.55, 0.62, 0.72, 1.0), 0.72)
	if is_instance_valid(_thruster_exhaust):
		_thruster_exhaust.emitting = false
	for fl: Dictionary in _thruster_flames:
		for key: String in ["outer", "mid", "core"]:
			if is_instance_valid(fl[key]):
				collapse_tw.tween_property(fl[key], "scale", Vector2(0.0, 0.0), 0.45)
	collapse_tw.tween_property(_core, "modulate", Color(0.25, 1.0, 0.92, 1.0), 0.75)
	collapse_tw.tween_property(_core_halo, "color", Color(0.0, 0.94, 0.85, 0.55), 0.75)
	await collapse_tw.finished
	if not is_inside_tree():
		return
	AudioManager.play_sfx("boss_slam", 0.0)
	if camera:
		camera.add_trauma(0.7)
	_damage_sparks.emitting = false


func _spawn_explosion_burst(local_pos: Vector2, radius: float, fiery: bool) -> void:
	var core_col := Color(1.0, 0.72, 0.18, 0.95) if fiery else Color(0.25, 0.98, 0.92, 0.95)
	var ring_col := Color(1.0, 0.28, 0.14, 0.9) if fiery else Color(1.0, 0.24, 0.52, 0.9)

	var flash := _make_circle_poly(1.0, Color(1.0, 0.96, 0.82, 0.95))
	flash.position = local_pos
	flash.scale = Vector2(radius * 0.48, radius * 0.48)
	flash.z_index = 18
	_attack_layer.add_child(flash)

	var ring := _make_ring_poly(radius, 8.0, ring_col)
	ring.position = local_pos
	ring.scale = Vector2(0.18, 0.18)
	ring.z_index = 17
	_attack_layer.add_child(ring)

	if is_instance_valid(_burst_particles):
		_burst_particles.position = local_pos
		_burst_particles.color = core_col
		_burst_particles.restart()
		_burst_particles.emitting = true

	var tw_f := flash.create_tween().set_parallel(true)
	tw_f.tween_property(flash, "scale", Vector2(radius, radius), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw_f.tween_property(flash, "modulate:a", 0.0, 0.26)
	tw_f.finished.connect(flash.queue_free)

	var tw_r := ring.create_tween().set_parallel(true)
	tw_r.tween_property(ring, "scale", Vector2(1.45, 1.45), 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw_r.tween_property(ring, "modulate:a", 0.0, 0.42)
	tw_r.finished.connect(ring.queue_free)


func clear_active_attacks() -> void:
	_attack_epoch += 1
	for child in _attack_layer.get_children():
		child.queue_free()
	is_attacking = false
	set_overheated_visual(false)


func _new_attack_scope(ttl_secs: float) -> Node2D:
	var scope := Node2D.new()
	_attack_layer.add_child(scope)
	var ttl := Timer.new()
	ttl.one_shot = true
	ttl.wait_time = maxf(0.1, ttl_secs)
	ttl.timeout.connect(scope.queue_free)
	scope.add_child(ttl)
	ttl.start()
	return scope


func _build_tapered_beam(parent_node: Node, origin: Vector2, target_pos: Vector2, half_start: float, half_end: float, col: Color, z_val: int) -> Polygon2D:
	var dir := (target_pos - origin).normalized()
	var perp := Vector2(-dir.y, dir.x)
	var poly := Polygon2D.new()
	poly.polygon = PackedVector2Array([
		origin - perp * half_start,
		origin + perp * half_start,
		target_pos + perp * half_end,
		target_pos - perp * half_end,
	])
	poly.color = col
	poly.z_index = z_val
	parent_node.add_child(poly)
	return poly


# ATTACK 1: CENTRAL CORE LASER (Emerges straight out of chest reactor core -> smooth fiery plasma beam!)
func execute_core_laser(target_world_x: float) -> void:
	if is_defeated or is_attacking:
		return
	is_attacking = true
	var epoch := _attack_epoch
	_core_spin_speed = 11.5
	AudioManager.play_sfx("laser_warn", 0.0)

	var core_origin := Vector2(0.0, -2.0)
	var local_tx := clampf(target_world_x - global_position.x, -280.0, 280.0)
	var floor_local_y := 110.0 if absf(local_tx) > 138.0 else 142.0
	var beam_w := 64.0 + (evolution_stage - 1) * 8.0
	var warn_t := 0.85 - (evolution_stage - 1) * 0.1
	var end_y := floor_local_y + 22.0
	var ray_scale := (end_y - core_origin.y) / (floor_local_y - core_origin.y)
	var end_target := Vector2(local_tx * ray_scale, end_y)
	var floor_target := Vector2(local_tx, floor_local_y)

	var scope := _new_attack_scope(warn_t + 1.4)
	var aura_col := Color(1.0, 0.36, 0.08, 0.36) if evolution_stage < 3 else Color(0.95, 0.12, 0.55, 0.38)
	var body_col := Color(1.0, 0.48, 0.12, 0.92) if evolution_stage < 3 else Color(1.0, 0.16, 0.48, 0.94)
	var core_col := Color(1.0, 0.98, 0.86, 1.0)

	# Chest reactor charging orb & lock-on sightline
	var charge_orb := _make_circle_poly(12.0, body_col)
	charge_orb.position = core_origin
	charge_orb.z_index = 6
	scope.add_child(charge_orb)

	var charge_inner := _make_circle_poly(6.0, core_col)
	charge_inner.position = core_origin
	charge_inner.z_index = 7
	scope.add_child(charge_inner)

	_build_tapered_beam(scope, core_origin, end_target, 6.0, beam_w * 0.42, Color(1.0, 0.48, 0.12, 0.22), 2)
	var sight := Line2D.new()
	sight.add_point(core_origin)
	sight.add_point(floor_target)
	sight.width = 3.0
	sight.default_color = Color(1.0, 0.25, 0.25, 0.88)
	sight.z_index = 4
	scope.add_child(sight)

	var floor_warn := ColorRect.new()
	floor_warn.position = Vector2(local_tx - beam_w * 0.5, floor_local_y - 7.0)
	floor_warn.size = Vector2(beam_w, 7.0)
	floor_warn.color = Color(1.0, 0.24, 0.28, 0.94)
	floor_warn.z_index = 4
	scope.add_child(floor_warn)

	var charge_tw := create_tween().set_parallel(true)
	charge_tw.tween_property(_core, "scale", Vector2(1.38, 1.38), warn_t * 0.9).set_trans(Tween.TRANS_SINE)
	charge_tw.tween_property(charge_orb, "scale", Vector2(2.3, 2.3), warn_t * 0.9)
	charge_tw.tween_property(_hand_l, "position", _hand_l_rest + Vector2(-28.0, -18.0), 0.4)
	charge_tw.tween_property(_hand_r, "position", _hand_r_rest + Vector2(28.0, -18.0), 0.4)
	await get_tree().create_timer(warn_t).timeout
	if not is_inside_tree() or not is_attacking or epoch != _attack_epoch:
		if is_instance_valid(scope):
			scope.queue_free()
		return

	for c in scope.get_children():
		c.queue_free()

	AudioManager.play_sfx("laser_fire", 0.0)
	if camera:
		camera.add_trauma(0.62)

	# 3-layer seamless plasma laser roaring directly out of chest reactor core (0, -2)!
	var outer_beam := _build_tapered_beam(scope, core_origin, end_target, 22.0, beam_w * 0.72, aura_col, 4)
	var mid_beam := _build_tapered_beam(scope, core_origin, end_target, 14.0, beam_w * 0.50, body_col, 5)
	var hot_beam := _build_tapered_beam(scope, core_origin, end_target, 6.0, beam_w * 0.21, core_col, 6)

	var muzzle_ring := _make_ring_poly(34.0, 6.0, body_col)
	muzzle_ring.position = core_origin
	muzzle_ring.z_index = 7
	scope.add_child(muzzle_ring)
	var muzzle_core := _make_circle_poly(16.0, core_col)
	muzzle_core.position = core_origin
	muzzle_core.z_index = 8
	scope.add_child(muzzle_core)

	var impact_dome := _make_circle_poly(beam_w * 0.48, body_col)
	impact_dome.position = floor_target
	impact_dome.scale = Vector2(1.15, 0.48)
	impact_dome.z_index = 7
	scope.add_child(impact_dome)

	var pulse_tw := mid_beam.create_tween().set_loops(4)
	pulse_tw.tween_property(mid_beam, "modulate:a", 0.82, 0.07)
	pulse_tw.tween_property(mid_beam, "modulate:a", 1.0, 0.07)

	_spawn_explosion_burst(floor_target + Vector2(0.0, -6.0), 42.0, evolution_stage < 3)
	var hurt := _spawn_hurt_area(Vector2(local_tx, floor_local_y - 36.0), Vector2(beam_w - 8.0, 88.0), "Core Laser", scope)
	await get_tree().create_timer(0.62).timeout
	if not is_inside_tree() or not is_attacking or epoch != _attack_epoch:
		if is_instance_valid(scope):
			scope.queue_free()
		return

	if is_instance_valid(hurt):
		hurt.queue_free()
	if is_instance_valid(scope):
		var fade_tw := scope.create_tween().set_parallel(true)
		var added_fade := false
		for n in [outer_beam, mid_beam, hot_beam, muzzle_ring, muzzle_core, impact_dome]:
			if is_instance_valid(n):
				fade_tw.tween_property(n, "modulate:a", 0.0, 0.16)
				added_fade = true
		if added_fade:
			await fade_tw.finished
		else:
			fade_tw.kill()
	if not is_inside_tree() or epoch != _attack_epoch:
		if is_instance_valid(scope):
			scope.queue_free()
		return
	if is_instance_valid(scope):
		scope.queue_free()

	var cool := create_tween()
	cool.tween_property(_core, "scale", Vector2(1.12, 1.12), 0.24)
	await get_tree().create_timer(0.22).timeout
	if epoch == _attack_epoch:
		is_attacking = false
		attack_finished.emit()


# ATTACK 2: TWIN FIST BRIDGE SLAM + DUAL OUTWARD SHOCKWAVES
func execute_ground_shockwave() -> void:
	if is_defeated or is_attacking:
		return
	is_attacking = true
	var epoch := _attack_epoch
	AudioManager.play_sfx("laser_warn", 0.06)

	var warn_t := 0.78 - (evolution_stage - 1) * 0.08
	var scope := _new_attack_scope(warn_t + 2.4)
	var raise_tw := create_tween().set_parallel(true)
	raise_tw.tween_property(_hand_l, "position", _hand_l_rest + Vector2(-22.0, -82.0), 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	raise_tw.tween_property(_hand_r, "position", _hand_r_rest + Vector2(22.0, -82.0), 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	raise_tw.tween_property(_hand_l, "modulate", Color(1.0, 0.72, 0.45, 1.0), 0.48)
	raise_tw.tween_property(_hand_r, "modulate", Color(1.0, 0.72, 0.45, 1.0), 0.48)

	var floor_warn := ColorRect.new()
	floor_warn.position = Vector2(-280.0, 134.0)
	floor_warn.size = Vector2(560.0, 7.0)
	floor_warn.color = Color(1.0, 0.62, 0.12, 0.68)
	scope.add_child(floor_warn)

	await get_tree().create_timer(warn_t).timeout
	if not is_inside_tree() or not is_attacking or epoch != _attack_epoch:
		if is_instance_valid(scope):
			scope.queue_free()
		return
	if is_instance_valid(floor_warn):
		floor_warn.queue_free()

	var slam_tw := create_tween().set_parallel(true)
	slam_tw.tween_property(_hand_l, "position", Vector2(-66.0, 108.0), 0.15).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	slam_tw.tween_property(_hand_r, "position", Vector2(66.0, 108.0), 0.15).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	await slam_tw.finished
	if not is_inside_tree() or not is_attacking or epoch != _attack_epoch:
		if is_instance_valid(scope):
			scope.queue_free()
		return

	AudioManager.play_sfx("boss_slam", 0.0)
	if camera:
		camera.add_trauma(0.75)

	var wave_l := _create_shockwave_node(Vector2(-48.0, 140.0), -1.0)
	var wave_r := _create_shockwave_node(Vector2(48.0, 140.0), 1.0)
	var upper_wave_l := _create_shockwave_node(Vector2(-74.0, 104.0), -1.0)
	var upper_wave_r := _create_shockwave_node(Vector2(74.0, 104.0), 1.0)
	for w in [wave_l, wave_r, upper_wave_l, upper_wave_r]:
		scope.add_child(w)

	var travel_t := 1.45 - (evolution_stage - 1) * 0.14
	var wave_tw := scope.create_tween().set_parallel(true)
	wave_tw.tween_property(wave_l, "position:x", -340.0, travel_t)
	wave_tw.tween_property(wave_r, "position:x", 340.0, travel_t)
	wave_tw.tween_property(upper_wave_l, "position:x", -340.0, travel_t)
	wave_tw.tween_property(upper_wave_r, "position:x", 340.0, travel_t)
	var hand_rec := create_tween().set_parallel(true)
	hand_rec.tween_property(_hand_l, "modulate", _base_tint, 0.42)
	hand_rec.tween_property(_hand_r, "modulate", _base_tint, 0.42)
	await get_tree().create_timer(travel_t).timeout
	if not is_inside_tree() or not is_attacking or epoch != _attack_epoch:
		if is_instance_valid(scope):
			scope.queue_free()
		return

	if is_instance_valid(scope):
		scope.queue_free()
	await get_tree().create_timer(0.2).timeout
	if epoch == _attack_epoch:
		is_attacking = false
		attack_finished.emit()


func _create_shockwave_node(start_pos: Vector2, dir: float) -> Node2D:
	var wave := Node2D.new()
	wave.position = start_pos

	var vis := Node2D.new()
	vis.scale.x = dir
	wave.add_child(vis)

	var aura := Polygon2D.new()
	aura.polygon = PackedVector2Array([
		Vector2(-20, 0), Vector2(-6, -18), Vector2(10, -28), Vector2(20, 0)
	])
	aura.color = Color(1.0, 0.34, 0.08, 0.44) if evolution_stage < 3 else Color(1.0, 0.12, 0.45, 0.46)
	vis.add_child(aura)

	var crest := Polygon2D.new()
	crest.polygon = PackedVector2Array([
		Vector2(-15, 0), Vector2(-3, -14), Vector2(7, -23), Vector2(15, 0)
	])
	crest.color = Color(1.0, 0.52, 0.14, 0.96) if evolution_stage < 3 else Color(1.0, 0.18, 0.54, 0.96)
	vis.add_child(crest)

	var core := Polygon2D.new()
	core.polygon = PackedVector2Array([
		Vector2(-8, 0), Vector2(-1, -8), Vector2(4, -14), Vector2(8, 0)
	])
	core.color = Color(1.0, 0.96, 0.80, 1.0)
	vis.add_child(core)

	var trail := Polygon2D.new()
	trail.polygon = PackedVector2Array([
		Vector2(-24, -2), Vector2(-14, -7), Vector2(-10, -2), Vector2(-18, 0)
	])
	trail.color = Color(1.0, 0.78, 0.28, 0.85) if evolution_stage < 3 else Color(1.0, 0.35, 0.78, 0.85)
	vis.add_child(trail)

	var area := Area2D.new()
	area.collision_layer = 4
	area.collision_mask = 1
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(22.0, 20.0)
	col.shape = sh
	col.position = Vector2(0.0, -10.0)
	area.add_child(col)
	wave.add_child(area)
	area.body_entered.connect(_on_attack_area_hit.bind("Ground Shockwave"))
	return wave


# ATTACK 3: FOREARM CANNON ENERGY SLAM (Beam fires straight from the forearm cannon muzzle onto target floor!)
func execute_energy_slam(target_world_x: float) -> void:
	if is_defeated or is_attacking:
		return
	is_attacking = true
	var epoch := _attack_epoch
	AudioManager.play_sfx("laser_warn", -0.05)

	var local_tx := clampf(target_world_x - global_position.x, -260.0, 260.0)
	var use_left := local_tx < 0.0
	var cannon := _cannon_l if use_left else _cannon_r
	var rest_pos := _cannon_l_rest if use_left else _cannon_r_rest
	var zone_w := 76.0 + (evolution_stage - 1) * 6.0
	var warn_t := 0.85 - (evolution_stage - 1) * 0.1
	var floor_y := 110.0 if absf(local_tx) > 138.0 else 142.0
	var scope := _new_attack_scope(warn_t + 1.4)

	var aim_tw := create_tween().set_parallel(true)
	aim_tw.tween_property(cannon, "position", Vector2(clampf(local_tx * 0.85, -240.0, 240.0), rest_pos.y - 18.0), 0.34)
	aim_tw.tween_property(cannon, "modulate", Color(1.0, 0.65, 0.55, 1.0), 0.34)

	var floor_mark := ColorRect.new()
	floor_mark.position = Vector2(local_tx - zone_w * 0.5, floor_y - 7.0)
	floor_mark.size = Vector2(zone_w, 7.0)
	floor_mark.color = Color(1.0, 0.24, 0.32, 0.94)
	scope.add_child(floor_mark)

	await get_tree().create_timer(warn_t).timeout
	if not is_inside_tree() or not is_attacking or epoch != _attack_epoch:
		if is_instance_valid(scope):
			scope.queue_free()
		return

	if is_instance_valid(floor_mark):
		floor_mark.queue_free()

	AudioManager.play_sfx("boss_slam", 0.05)
	if camera:
		camera.add_trauma(0.7)
	var muzzle := cannon.position + Vector2(0.0, 14.0)
	var recoil := create_tween().set_parallel(true)
	recoil.tween_property(cannon, "position", cannon.position + Vector2(0.0, -18.0), 0.12)
	recoil.tween_property(cannon, "modulate", _base_tint, 0.32)

	var body_col := Color(1.0, 0.42, 0.14, 0.92) if evolution_stage < 3 else Color(1.0, 0.16, 0.48, 0.94)
	var aura_col := Color(1.0, 0.32, 0.08, 0.36) if evolution_stage < 3 else Color(0.95, 0.12, 0.55, 0.38)
	var target_pt := Vector2(local_tx, floor_y + 12.0)

	var b_aura := _build_tapered_beam(scope, muzzle, target_pt, 16.0, zone_w * 0.58, aura_col, 4)
	var b_mid := _build_tapered_beam(scope, muzzle, target_pt, 10.0, zone_w * 0.42, body_col, 5)
	var b_core := _build_tapered_beam(scope, muzzle, target_pt, 4.0, zone_w * 0.16, Color(1.0, 0.98, 0.86, 1.0), 6)

	var muzzle_orb := _make_circle_poly(14.0, Color(1.0, 0.96, 0.82, 1.0))
	muzzle_orb.position = muzzle
	muzzle_orb.z_index = 7
	scope.add_child(muzzle_orb)

	_spawn_explosion_burst(Vector2(local_tx, floor_y - 6.0), 46.0, evolution_stage < 3)
	var hurt := _spawn_hurt_area(Vector2(local_tx, floor_y - 44.0), Vector2(zone_w - 10.0, 96.0), "Energy Slam", scope)
	await get_tree().create_timer(0.3).timeout
	if not is_inside_tree() or not is_attacking or epoch != _attack_epoch:
		if is_instance_valid(scope):
			scope.queue_free()
		return
	if is_instance_valid(hurt):
		hurt.queue_free()
	if is_instance_valid(scope):
		var fade := scope.create_tween().set_parallel(true)
		var added_fade := false
		for n in [b_aura, b_mid, b_core, muzzle_orb]:
			if is_instance_valid(n):
				fade.tween_property(n, "modulate:a", 0.0, 0.18)
				added_fade = true
		if added_fade:
			await fade.finished
		else:
			fade.kill()
	if not is_inside_tree() or epoch != _attack_epoch:
		if is_instance_valid(scope):
			scope.queue_free()
		return
	if is_instance_valid(scope):
		scope.queue_free()

	await get_tree().create_timer(0.2).timeout
	if epoch == _attack_epoch:
		is_attacking = false
		attack_finished.emit()


# STAGE 2 SIGNATURE: TWIN CONVERGING CROSSFIRE CANNON BARRAGE (Fired directly from BOTH forearm cannon nozzles!)
func execute_crossfire_cannon_barrage() -> void:
	if is_defeated or is_attacking:
		return
	is_attacking = true
	var epoch := _attack_epoch
	AudioManager.play_sfx("laser_warn", 0.05)

	var scope := _new_attack_scope(3.2)
	var aim_tw := create_tween().set_parallel(true)
	aim_tw.tween_property(_cannon_l, "position", _cannon_l_rest + Vector2(-12.0, -22.0), 0.32)
	aim_tw.tween_property(_cannon_r, "position", _cannon_r_rest + Vector2(12.0, -22.0), 0.32)
	aim_tw.tween_property(_cannon_l, "modulate", Color(1.0, 0.45, 0.25, 1.0), 0.32)
	aim_tw.tween_property(_cannon_r, "modulate", Color(1.0, 0.45, 0.25, 1.0), 0.32)

	var salvo_pairs: Array[Array] = [[-220.0, 220.0], [-108.0, 108.0]]
	for pair: Array in salvo_pairs:
		if not is_inside_tree() or not is_attacking or epoch != _attack_epoch:
			if is_instance_valid(scope):
				scope.queue_free()
			return
		var salvo_scope := Node2D.new()
		scope.add_child(salvo_scope)
		for idx_i in pair.size():
			var tx := float(pair[idx_i])
			var y_floor := 110.0 if absf(tx) > 138.0 else 142.0
			var muz := (_cannon_l.position if idx_i == 0 else _cannon_r.position) + Vector2(0.0, 14.0)
			_build_tapered_beam(salvo_scope, muz, Vector2(tx, y_floor), 4.0, 22.0, Color(1.0, 0.52, 0.14, 0.24), 2)
			var w := ColorRect.new()
			w.position = Vector2(tx - 24.0, y_floor - 7.0)
			w.size = Vector2(48.0, 7.0)
			w.color = Color(1.0, 0.25, 0.28, 0.94)
			w.z_index = 4
			salvo_scope.add_child(w)

		await get_tree().create_timer(0.62).timeout
		if not is_inside_tree() or not is_attacking or epoch != _attack_epoch:
			if is_instance_valid(scope):
				scope.queue_free()
			return
		for c in salvo_scope.get_children():
			c.queue_free()

		AudioManager.play_sfx("boss_slam", 0.06)
		if camera:
			camera.add_trauma(0.55)
		for idx_i in pair.size():
			var tx := float(pair[idx_i])
			var y_floor := 110.0 if absf(tx) > 138.0 else 142.0
			var muz := (_cannon_l.position if idx_i == 0 else _cannon_r.position) + Vector2(0.0, 14.0)
			var target_pt := Vector2(tx, y_floor + 10.0)
			_build_tapered_beam(salvo_scope, muz, target_pt, 14.0, 28.0, Color(1.0, 0.36, 0.10, 0.38), 4)
			_build_tapered_beam(salvo_scope, muz, target_pt, 8.0, 20.0, Color(1.0, 0.52, 0.16, 0.94), 5)
			_build_tapered_beam(salvo_scope, muz, target_pt, 3.5, 8.0, Color(1.0, 0.98, 0.85, 1.0), 6)
			var orb := _make_circle_poly(12.0, Color(1.0, 0.96, 0.82, 1.0))
			orb.position = muz
			orb.z_index = 7
			salvo_scope.add_child(orb)
			_spawn_explosion_burst(Vector2(tx, y_floor - 6.0), 42.0, true)
			_spawn_hurt_area(Vector2(tx, y_floor - 42.0), Vector2(44.0, 84.0), "Crossfire Cannon", salvo_scope)

		await get_tree().create_timer(0.28).timeout
		if is_instance_valid(salvo_scope):
			salvo_scope.queue_free()
		if not is_inside_tree() or not is_attacking or epoch != _attack_epoch:
			if is_instance_valid(scope):
				scope.queue_free()
			return

	if is_instance_valid(scope):
		scope.queue_free()
	var rec := create_tween().set_parallel(true)
	rec.tween_property(_cannon_l, "modulate", _base_tint, 0.28)
	rec.tween_property(_cannon_r, "modulate", _base_tint, 0.28)
	await rec.finished
	if not is_inside_tree():
		return
	if epoch == _attack_epoch:
		is_attacking = false
		attack_finished.emit()


# STAGE 3 SIGNATURE: APEX VOID ORBITAL RAIN (5 staggered crimson-violet sky beams with electric cores!)
func execute_apex_storm_rain() -> void:
	if is_defeated or is_attacking:
		return
	is_attacking = true
	var epoch := _attack_epoch
	AudioManager.play_sfx("alarm", 0.08)
	_core_spin_speed = 11.5

	var scope := _new_attack_scope(2.8)
	var xs: Array[float] = [-230.0, -115.0, 0.0, 115.0, 230.0]
	var warns: Array[Node2D] = []
	for tx: float in xs:
		var y_floor := 110.0 if absf(tx) > 138.0 else 142.0
		var w_holder := Node2D.new()
		scope.add_child(w_holder)
		_build_tapered_beam(w_holder, Vector2(tx, -140.0), Vector2(tx, y_floor), 14.0, 18.0, Color(1.0, 0.16, 0.46, 0.22), 2)
		var w_line := Line2D.new()
		w_line.add_point(Vector2(tx, -140.0))
		w_line.add_point(Vector2(tx, y_floor))
		w_line.width = 2.0
		w_line.default_color = Color(1.0, 0.24, 0.56, 0.85)
		w_holder.add_child(w_line)
		warns.append(w_holder)

	await get_tree().create_timer(0.72).timeout
	if not is_inside_tree() or not is_attacking or epoch != _attack_epoch:
		if is_instance_valid(scope):
			scope.queue_free()
		return

	for i in xs.size():
		if not is_inside_tree() or not is_attacking or epoch != _attack_epoch:
			if is_instance_valid(scope):
				scope.queue_free()
			return
		if i < warns.size() and is_instance_valid(warns[i]):
			warns[i].queue_free()
		var tx := xs[i]
		var y_floor := 110.0 if absf(tx) > 138.0 else 142.0
		AudioManager.play_sfx("laser_fire", 0.04 + i * 0.03)
		if camera:
			camera.add_trauma(0.42)

		var strike_scope := Node2D.new()
		scope.add_child(strike_scope)

		_build_tapered_beam(strike_scope, Vector2(tx, -150.0), Vector2(tx, y_floor + 10.0), 22.0, 26.0, Color(0.95, 0.12, 0.58, 0.36), 4)
		_build_tapered_beam(strike_scope, Vector2(tx, -150.0), Vector2(tx, y_floor + 10.0), 14.0, 18.0, Color(1.0, 0.16, 0.48, 0.94), 5)
		_build_tapered_beam(strike_scope, Vector2(tx, -150.0), Vector2(tx, y_floor + 10.0), 6.0, 8.0, Color(0.98, 0.92, 1.0, 1.0), 6)

		_spawn_explosion_burst(Vector2(tx, y_floor - 6.0), 46.0, false)
		_spawn_hurt_area(Vector2(tx, y_floor - 44.0), Vector2(36.0, 92.0), "Apex Orbital Rain", strike_scope)
		await get_tree().create_timer(0.18).timeout
		if is_instance_valid(strike_scope):
			strike_scope.queue_free()

	if is_instance_valid(scope):
		scope.queue_free()
	await get_tree().create_timer(0.22).timeout
	if epoch == _attack_epoch:
		is_attacking = false
		attack_finished.emit()


func _spawn_hurt_area(local_center: Vector2, sz: Vector2, attack_name: String, parent_node: Node = null) -> Area2D:
	var area := Area2D.new()
	area.collision_layer = 4
	area.collision_mask = 1
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = sz
	col.shape = sh
	col.position = local_center
	area.add_child(col)
	var target_parent := parent_node if parent_node != null else _attack_layer
	target_parent.add_child(area)
	area.body_entered.connect(_on_attack_area_hit.bind(attack_name))
	return area


func _on_attack_area_hit(body: Node2D, attack_name: String) -> void:
	if GameState.active_quiz_open or is_defeated:
		return
	if body.is_in_group("player"):
		player_hit_by_attack.emit(attack_name)
