class_name MainGame
extends Node2D

const OPENING_SCRIPT := preload("res://scripts/cinematics/opening_cinematic.gd")
const NEON_SCRIPT := preload("res://scripts/levels/neon_district_level.gd")

@onready var camera_rig: CameraRig = $CameraRig
@onready var level_container: Node2D = $LevelContainer
@onready var hud: HudController = $HudController
@onready var dialogue_ui: DialogueUI = $DialogueUI
@onready var quiz_ui: QuizUI = $QuizUI
@onready var pause_menu: PauseMenu = $PauseMenu

var _current_stage: Node = null
var _fade_layer: CanvasLayer
var _fade_rect: ColorRect


func _ready() -> void:
	_build_transition_overlay()
	hud.pause_requested.connect(func() -> void: GameState.toggle_pause())
	pause_menu.touch_toggle_changed.connect(func(on: bool) -> void: hud.set_touch_controls_enabled(on))
	BridgeManager.notify_ready()
	call_deferred("_start_game_flow")


func _build_transition_overlay() -> void:
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 50
	add_child(_fade_layer)
	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0.03, 0.05, 0.09, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_layer.add_child(_fade_rect)


func _start_game_flow() -> void:
	GameState.start_new_session(GameState.player_name, GameState.session_id)
	_load_opening()


func _swap_stage(next_stage: Node) -> void:
	if dialogue_ui and GameState.active_dialogue_open:
		dialogue_ui.call("_finish_dialogue")
	if quiz_ui and quiz_ui.is_quiz_open():
		quiz_ui.close_quiz()
	var tw_out := create_tween()
	tw_out.tween_property(_fade_rect, "color:a", 1.0, 0.25)
	await tw_out.finished
	if not is_inside_tree():
		return

	if is_instance_valid(_current_stage):
		_current_stage.queue_free()
		_current_stage = null
		await get_tree().process_frame

	_current_stage = next_stage
	level_container.add_child(_current_stage)

	var tw_in := create_tween()
	tw_in.tween_property(_fade_rect, "color:a", 0.0, 0.35)


func _load_opening() -> void:
	var opening := Node2D.new()
	opening.name = "OpeningCinematic"
	opening.set_script(OPENING_SCRIPT)
	opening.setup(camera_rig, hud, dialogue_ui)
	opening.opening_finished.connect(_load_neon_district)
	await _swap_stage(opening)


func _load_neon_district() -> void:
	var neon := Node2D.new()
	neon.name = "NeonDistrictLevel"
	neon.set_script(NEON_SCRIPT)
	neon.setup(camera_rig, hud, dialogue_ui, quiz_ui)
	neon.area_completed.connect(_load_data_underground)
	await _swap_stage(neon)


func _load_data_underground() -> void:
	if ResourceLoader.exists("res://scripts/levels/data_underground_level.gd"):
		var script_res := load("res://scripts/levels/data_underground_level.gd") as Script
		var under := Node2D.new()
		under.name = "DataUndergroundLevel"
		under.set_script(script_res)
		under.setup(camera_rig, hud, dialogue_ui, quiz_ui)
		under.area_completed.connect(_load_system_core)
		await _swap_stage(under)
	else:
		_load_ending_cinematic()


func _load_system_core() -> void:
	if ResourceLoader.exists("res://scripts/levels/system_core_level.gd"):
		var script_res := load("res://scripts/levels/system_core_level.gd") as Script
		var core := Node2D.new()
		core.name = "SystemCoreLevel"
		core.set_script(script_res)
		core.setup(camera_rig, hud, dialogue_ui, quiz_ui)
		core.area_completed.connect(_load_ending_cinematic)
		await _swap_stage(core)
	else:
		_load_ending_cinematic()


func _load_ending_cinematic() -> void:
	if ResourceLoader.exists("res://scripts/cinematics/ending_cinematic.gd"):
		var script_res := load("res://scripts/cinematics/ending_cinematic.gd") as Script
		var ending := Node2D.new()
		ending.name = "EndingCinematic"
		ending.set_script(script_res)
		ending.setup(camera_rig, hud)
		ending.ending_finished.connect(_on_game_completed)
		await _swap_stage(ending)
	else:
		_on_game_completed()


func _on_game_completed() -> void:
	GameState.run_finished = true
	var payload := ScoreManager.build_result_payload("completed")
	BridgeManager.notify_game_completed(payload)
