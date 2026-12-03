class_name OpeningCinematic
extends Node2D

signal opening_finished()

const PLAYER_SCENE := preload("res://scenes/characters/player.tscn")
const HOUND_SCENE := preload("res://scenes/characters/corrupted_hound.tscn")

var camera: CameraRig
var hud: HudController
var dialogue_ui: DialogueUI

var _blackout_overlay: ColorRect
var _warning_layer: CanvasLayer
var _warning_strip: ColorRect
var _warning_label: Label
var _player: PlayerController
var _hound: CorruptedHound
var _rain: CPUParticles2D


func setup(p_cam: CameraRig, p_hud: HudController, p_dialogue: DialogueUI) -> void:
	camera = p_cam
	hud = p_hud
	dialogue_ui = p_dialogue


func _ready() -> void:
	_build_scene()
	if camera:
		camera.lock_to_fixed_position = true
		camera.fixed_position = Vector2(320.0, 174.0)
		camera.zoom = Vector2(1.86, 1.86)
	GameState.set_area("opening", "EISD City")
	if hud:
		hud.set_gameplay_controls_allowed(false)
		hud.set_chase_meter_visible(false)
		hud.set_objective("TRANSMISI DARURAT MASUK")
	call_deferred("_run_sequence")


func _build_scene() -> void:
	# Wide edge-to-edge fullscreen tiling (-640..+1280) so ultrawide/maximized Chrome NEVER shows black bars!
	var sky_tex := load("res://assets/environments/neon_bg_sky.png") as Texture2D
	var mid_tex := load("res://assets/environments/neon_bg_mid.png") as Texture2D
	for i in range(-1, 3):
		var sky := Sprite2D.new()
		sky.texture = sky_tex
		sky.centered = false
		sky.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sky.position = Vector2(i * 640.0, 0.0)
		sky.z_index = -25
		add_child(sky)

		var mid := Sprite2D.new()
		mid.texture = mid_tex
		mid.centered = false
		mid.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mid.position = Vector2(i * 640.0, 4.0)
		mid.z_index = -15
		add_child(mid)

	# Extra deep upper/lower fill for tall aspect ratios
	var upper_fill := ColorRect.new()
	upper_fill.position = Vector2(-640.0, -320.0)
	upper_fill.size = Vector2(2560.0, 322.0)
	upper_fill.color = Color(0.03, 0.07, 0.12, 1.0)
	upper_fill.z_index = -26
	add_child(upper_fill)

	var lower_fill := ColorRect.new()
	lower_fill.position = Vector2(-640.0, 344.0)
	lower_fill.size = Vector2(2560.0, 360.0)
	lower_fill.color = Color(0.04, 0.06, 0.1, 1.0)
	lower_fill.z_index = -6
	add_child(lower_fill)

	var tile_tex := load("res://assets/tiles/neon_tileset.png") as Texture2D
	for i in range(-12, 34):
		var sp := Sprite2D.new()
		sp.texture = tile_tex
		sp.region_enabled = true
		sp.region_rect = Rect2((1 if (posmod(i, 6) == 0) else 0) * 32, 0, 32, 32)
		sp.centered = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.position = Vector2(i * 32.0, 312.0)
		sp.z_index = -5
		add_child(sp)

		var sub := Sprite2D.new()
		sub.texture = tile_tex
		sub.region_enabled = true
		sub.region_rect = Rect2(64, 0, 32, 32)
		sub.centered = false
		sub.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sub.position = Vector2(i * 32.0, 344.0)
		sp.add_child(sub)

	var floor_body := StaticBody2D.new()
	floor_body.collision_layer = 2
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(1800.0, 40.0)
	col.shape = sh
	col.position = Vector2(320.0, 332.0)
	floor_body.add_child(col)
	add_child(floor_body)

	_player = PLAYER_SCENE.instantiate() as PlayerController
	_player.position = Vector2(220.0, 312.0)
	_player.controls_locked = true
	_player.z_index = 5
	add_child(_player)

	_hound = HOUND_SCENE.instantiate() as CorruptedHound
	_hound.position = Vector2(-110.0, 312.0)
	_hound.visible = false
	_hound.z_index = 6
	add_child(_hound)

	_rain = CPUParticles2D.new()
	_rain.position = Vector2(340.0, -24.0)
	_rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_rain.emission_rect_extents = Vector2(640.0, 4.0)
	_rain.amount = 40
	_rain.lifetime = 0.9
	_rain.direction = Vector2(-0.3, 1.0)
	_rain.spread = 3.0
	_rain.gravity = Vector2.ZERO
	_rain.initial_velocity_min = 340.0
	_rain.initial_velocity_max = 430.0
	_rain.color = Color(0.35, 0.92, 0.85, 0.35)
	_rain.z_index = 12
	add_child(_rain)

	# Fullscreen CanvasLayer for blackout & crisp emergency banner (never cropped on any aspect!)
	_warning_layer = CanvasLayer.new()
	_warning_layer.layer = 8
	add_child(_warning_layer)

	_blackout_overlay = ColorRect.new()
	_blackout_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blackout_overlay.color = Color(0.02, 0.04, 0.08, 0.0)
	_blackout_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_warning_layer.add_child(_blackout_overlay)

	_warning_strip = ColorRect.new()
	_warning_strip.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_warning_strip.offset_top = 86
	_warning_strip.offset_bottom = 126
	_warning_strip.color = Color(0.75, 0.08, 0.16, 0.0)
	_warning_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_warning_layer.add_child(_warning_strip)

	_warning_label = Label.new()
	_warning_label.text = "!  PERINGATAN DARURAT - GANGGUAN LISTRIK KOTA EISD  !"
	_warning_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_warning_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warning_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_warning_label.add_theme_font_size_override("font_size", 18)
	_warning_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.94, 0.0))
	_warning_strip.add_child(_warning_label)


func _run_sequence() -> void:
	AudioManager.play_bgm("main_menu", 0.6)
	await get_tree().create_timer(0.7).timeout
	if not is_inside_tree():
		return

	AudioManager.play_sfx("alarm", 0.0)
	if camera:
		camera.add_trauma(0.45)
		camera.tween_focus(Vector2(290.0, 195.0), Vector2(2.14, 2.14), 0.7)

	var flicker := create_tween()
	flicker.tween_property(_blackout_overlay, "color:a", 0.65, 0.12)
	flicker.tween_property(_blackout_overlay, "color:a", 0.15, 0.10)
	flicker.tween_property(_blackout_overlay, "color:a", 0.55, 0.14)
	flicker.tween_property(_blackout_overlay, "color:a", 0.28, 0.25)
	flicker.parallel().tween_property(_warning_strip, "color:a", 0.85, 0.25)
	flicker.parallel().tween_property(_warning_label, "theme_override_colors/font_color:a", 1.0, 0.25)
	await flicker.finished
	if not is_inside_tree():
		return

	if dialogue_ui:
		dialogue_ui.start_dialogue([
			{
				"speaker": "professor",
				"mood": "worried",
				"text": "{player_name}, kau bisa mendengarku? Ada gangguan besar pada sistem kota!",
			},
			{
				"speaker": "player",
				"mood": "shocked",
				"text": "Apa yang terjadi, Profesor?",
			},
			{
				"speaker": "professor",
				"mood": "worried",
				"text": "Pusat kendali kehilangan koneksi. Kita harus menemukan sumber kerusakannya!",
			},
		])
		await dialogue_ui.dialogue_finished
	if not is_inside_tree():
		return

	_hound.visible = true
	_hound.play_run(1.2)
	AudioManager.play_sfx("alarm", 0.06)
	if camera:
		camera.add_trauma(0.55)
		camera.tween_focus(Vector2(185.0, 212.0), Vector2(2.38, 2.38), 0.55)
	var rush := create_tween()
	rush.tween_property(_hound, "position:x", 72.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await rush.finished
	if not is_inside_tree():
		return
	_hound.play_lunge()

	if dialogue_ui:
		dialogue_ui.start_dialogue([
			{
				"speaker": "professor",
				"mood": "shocked",
				"text": "AWAS! Ada sesuatu yang mengejarmu. Cepat lari!",
			},
		])
		await dialogue_ui.dialogue_finished
	if not is_inside_tree():
		return

	opening_finished.emit()
