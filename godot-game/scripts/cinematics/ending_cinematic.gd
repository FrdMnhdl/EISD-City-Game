class_name EndingCinematic
extends Node2D

signal ending_finished()

var camera: CameraRig
var hud: HudController

var _played: bool = false

var _ui_layer: CanvasLayer
var _dark_city_wrap: Control
var _dark_sky: TextureRect
var _dark_mid: TextureRect
var _restored_city_bg: TextureRect
var _sky_embers: CPUParticles2D
var _subtitle_panel: PanelContainer
var _subtitle_label: Label
var _victory_box: CenterContainer
var _fade_curtain: ColorRect


func setup(p_cam: CameraRig, p_hud: HudController) -> void:
	camera = p_cam
	hud = p_hud


func _ready() -> void:
	GameState.set_area("ending", "Pemulihan Sistem")
	if hud:
		hud.set_gameplay_controls_allowed(false)
		hud.set_chase_meter_visible(false)
		hud.set_objective("")
		hud.visible = false
	_build_city_ending_ui()
	if not _played:
		_played = true
		AudioManager.play_bgm("ending", 0.7)
		call_deferred("_play_smooth_city_to_sky_ending")


func _build_city_ending_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 35
	add_child(_ui_layer)

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.clip_contents = true
	_ui_layer.add_child(root)

	# Stage 1: Kota Runyam / Gelap Rusak (Storm-Damaged Darkened EISD City)
	_dark_city_wrap = Control.new()
	_dark_city_wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(_dark_city_wrap)

	_dark_sky = TextureRect.new()
	_dark_sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dark_sky.texture = load("res://assets/environments/neon_bg_sky.png") as Texture2D
	_dark_sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_dark_sky.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_dark_sky.modulate = Color(0.26, 0.28, 0.38, 1.0)
	_dark_city_wrap.add_child(_dark_sky)

	_dark_mid = TextureRect.new()
	_dark_mid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dark_mid.texture = load("res://assets/environments/neon_bg_mid.png") as Texture2D
	_dark_mid.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_dark_mid.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_dark_mid.modulate = Color(0.24, 0.25, 0.34, 1.0)
	_dark_city_wrap.add_child(_dark_mid)

	# Stage 2 & 3: Restored Clean EISD City oversized vertically so panning it DOWNWARD smoothly pans CAMERA UPWARD toward the sky!
	_restored_city_bg = TextureRect.new()
	_restored_city_bg.texture = load("res://assets/environments/ending_eisd_restored.png") as Texture2D
	_restored_city_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_restored_city_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_restored_city_bg.position = Vector2(-90.0, -210.0)
	_restored_city_bg.size = Vector2(1460.0, 960.0)
	_restored_city_bg.modulate.a = 0.0
	root.add_child(_restored_city_bg)

	_sky_embers = CPUParticles2D.new()
	_sky_embers.position = Vector2(640.0, 720.0)
	_sky_embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_sky_embers.emission_rect_extents = Vector2(600.0, 14.0)
	_sky_embers.emitting = false
	_sky_embers.amount = 20
	_sky_embers.lifetime = 3.0
	_sky_embers.direction = Vector2(0.0, -1.0)
	_sky_embers.spread = 18.0
	_sky_embers.gravity = Vector2(0, -14)
	_sky_embers.initial_velocity_min = 42.0
	_sky_embers.initial_velocity_max = 98.0
	_sky_embers.scale_amount_min = 2.5
	_sky_embers.scale_amount_max = 5.0
	_sky_embers.color = Color(1.0, 0.88, 0.36, 0.85)
	_ui_layer.add_child(_sky_embers)

	# Subtitle Bar
	_subtitle_panel = PanelContainer.new()
	_subtitle_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_subtitle_panel.offset_left = 150
	_subtitle_panel.offset_right = -150
	_subtitle_panel.offset_top = -84
	_subtitle_panel.offset_bottom = -20
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.06, 0.12, 0.88)
	sb.border_color = Color(0.0, 0.94, 0.78, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	_subtitle_panel.add_theme_stylebox_override("panel", sb)
	root.add_child(_subtitle_panel)

	_subtitle_label = Label.new()
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_subtitle_label.add_theme_font_size_override("font_size", 19)
	_subtitle_label.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	_subtitle_panel.add_child(_subtitle_label)

	# Sky Victory + Clean Final Score Overlay (appears smoothly after camera pans up to the sky!)
	_victory_box = CenterContainer.new()
	_victory_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_victory_box.modulate.a = 0.0
	root.add_child(_victory_box)

	var v_panel := PanelContainer.new()
	var vsb := StyleBoxFlat.new()
	vsb.bg_color = Color(0.03, 0.05, 0.11, 0.74)
	vsb.border_color = Color(0.0, 0.94, 0.78, 0.92)
	vsb.set_border_width_all(2)
	vsb.set_corner_radius_all(16)
	vsb.content_margin_left = 44
	vsb.content_margin_right = 44
	vsb.content_margin_top = 26
	vsb.content_margin_bottom = 26
	v_panel.add_theme_stylebox_override("panel", vsb)
	_victory_box.add_child(v_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	v_panel.add_child(vbox)

	var v_title := Label.new()
	v_title.text = "PEMULIHAN SISTEM BERHASIL"
	v_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v_title.add_theme_font_size_override("font_size", 40)
	v_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.34))
	vbox.add_child(v_title)

	var v_sub := Label.new()
	v_sub.text = "EISD CITY RESTORED"
	v_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v_sub.add_theme_font_size_override("font_size", 22)
	v_sub.add_theme_color_override("font_color", Color(0.0, 0.98, 0.85))
	vbox.add_child(v_sub)

	var v_score := Label.new()
	v_score.text = "SKOR AKHIR %s:  %d / 900" % [GameState.player_name.to_upper(), clampi(ScoreManager.total_score, 0, 900)]
	v_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v_score.add_theme_font_size_override("font_size", 20)
	v_score.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	vbox.add_child(v_score)

	_fade_curtain = ColorRect.new()
	_fade_curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_curtain.color = Color(0.02, 0.03, 0.07, 1.0)
	_fade_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_fade_curtain)


func _play_smooth_city_to_sky_ending() -> void:
	# 1) Smooth fade-in onto Storm-Damaged / Dark EISD City ("Kota Runyam")
	_subtitle_label.text = "Gelombang pemulihan mengalir menyentuh jaringan EISD City yang sempat padam..."
	var fade_in := create_tween()
	fade_in.tween_property(_fade_curtain, "color:a", 0.0, 0.7)
	await get_tree().create_timer(2.0).timeout
	if not is_inside_tree():
		return

	# 2) Smooth crossfade -> Clean Restored EISD City ("Kota Bersih")
	AudioManager.play_sfx("power_up", 0.0)
	_subtitle_label.text = "Kota EISD kembali bersih, terang, dan beroperasi normal!"
	_sky_embers.emitting = true
	var restore_tw := create_tween().set_parallel(true)
	restore_tw.tween_property(_restored_city_bg, "modulate:a", 1.0, 1.6).set_trans(Tween.TRANS_SINE)
	restore_tw.tween_property(_dark_sky, "modulate", Color(0.85, 0.92, 1.0, 1.0), 1.4)
	restore_tw.tween_property(_dark_mid, "modulate", Color(0.85, 0.92, 1.0, 1.0), 1.4)
	await get_tree().create_timer(2.2).timeout
	if not is_inside_tree():
		return

	# 3) Smooth Camera Pan UPWARD toward the golden-cyan sky while displaying Victory & Final Score!
	_subtitle_panel.visible = false
	var sky_pan := create_tween().set_parallel(true)
	sky_pan.tween_property(_restored_city_bg, "position:y", 0.0, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	sky_pan.tween_property(_victory_box, "modulate:a", 1.0, 1.05).set_delay(0.85).set_trans(Tween.TRANS_QUAD)
	await get_tree().create_timer(3.4).timeout
	if not is_inside_tree():
		return

	# 4) Graceful audio & curtain fade -> ResultPage.tsx
	AudioManager.stop_bgm(0.75)
	var fade_out := create_tween()
	fade_out.tween_property(_fade_curtain, "color:a", 1.0, 0.75)
	await fade_out.finished
	if not is_inside_tree():
		return

	ending_finished.emit()
