extends Node

signal player_name_changed(new_name: String)
signal player_gender_changed(new_gender: String)
signal area_changed(area_id: String, area_title: String)
signal pause_changed(paused: bool)
signal settings_changed()
signal lives_changed(current_lives: int, max_lives: int)
signal player_died()
signal touch_device_changed(enabled: bool)
signal overlay_state_changed()

const DEFAULT_PLAYER_NAME := "Peserta"
const MAX_LIVES := 3

var player_name: String = DEFAULT_PLAYER_NAME
var player_gender: String = "male"
var lives: int = MAX_LIVES
var session_id: String = ""
var current_area: String = "opening"
var completed_areas: Array[String] = []
var session_start_msec: int = 0
var is_paused: bool = false
var run_finished: bool = false
var is_touch_device: bool = false

var music_volume: float = 0.75
var sfx_volume: float = 0.85
var shake_strength: float = 1.0
var reduce_flashing: bool = false

var current_checkpoint: String = "neon_q01"
var active_quiz_open: bool = false:
	set(value):
		if active_quiz_open != value:
			active_quiz_open = value
			overlay_state_changed.emit()
var active_dialogue_open: bool = false:
	set(value):
		if active_dialogue_open != value:
			active_dialogue_open = value
			overlay_state_changed.emit()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	session_id = _generate_session_id()
	session_start_msec = Time.get_ticks_msec()
	if OS.has_feature("web"):
		is_touch_device = OS.has_feature("mobile")
	else:
		is_touch_device = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")


func set_touch_device(enabled: bool) -> void:
	is_touch_device = enabled
	touch_device_changed.emit(enabled)


func sanitize_player_name(raw_name: String) -> String:
	var cleaned := raw_name.strip_edges()
	var allowed := ""
	for i in cleaned.length():
		var ch := cleaned.substr(i, 1)
		var code := ch.unicode_at(0)
		var is_letter := (code >= 65 and code <= 90) or (code >= 97 and code <= 122)
		var is_digit := code >= 48 and code <= 57
		var is_extra := ch == " " or ch == "_" or ch == "-" or ch == "."
		if is_letter or is_digit or is_extra:
			allowed += ch
	allowed = allowed.strip_edges()
	while allowed.contains("  "):
		allowed = allowed.replace("  ", " ")
	if allowed.length() > 20:
		allowed = allowed.substr(0, 20).strip_edges()
	if allowed.length() < 2:
		return DEFAULT_PLAYER_NAME
	return allowed


func set_player_name(raw_name: String) -> void:
	var clean := sanitize_player_name(raw_name)
	player_name = clean
	player_name_changed.emit(player_name)


func set_player_gender(raw_gender: String) -> void:
	var normalized := raw_gender.strip_edges().to_lower()
	if normalized == "female" or normalized == "cewek" or normalized == "f":
		player_gender = "female"
	else:
		player_gender = "male"
	player_gender_changed.emit(player_gender)


func get_player_portrait_path(mood: String = "neutral") -> String:
	var valid_mood := mood if mood in ["neutral", "determined", "shocked", "happy"] else "neutral"
	var candidate := "res://assets/portraits/portrait_%s_%s.png" % [player_gender, valid_mood]
	if ResourceLoader.exists(candidate):
		return candidate
	var fallback := "res://assets/portraits/portrait_%s_neutral.png" % player_gender
	if ResourceLoader.exists(fallback):
		return fallback
	return "res://assets/portraits/portrait_player.png"


func start_new_session(raw_name: String = "", provided_session_id: String = "") -> void:
	if not raw_name.is_empty():
		player_name = sanitize_player_name(raw_name)
	if not provided_session_id.is_empty():
		session_id = provided_session_id
	else:
		session_id = _generate_session_id()
	current_area = "opening"
	completed_areas.clear()
	session_start_msec = Time.get_ticks_msec()
	is_paused = false
	run_finished = false
	active_quiz_open = false
	active_dialogue_open = false
	current_checkpoint = "neon_q01"
	lives = MAX_LIVES
	ScoreManager.reset()
	get_tree().paused = false
	player_name_changed.emit(player_name)
	lives_changed.emit(lives, MAX_LIVES)


func reset_lives() -> void:
	lives = MAX_LIVES
	lives_changed.emit(lives, MAX_LIVES)


func lose_life(amount: int = 1) -> bool:
	if lives <= 0:
		return true
	lives = maxi(0, lives - amount)
	lives_changed.emit(lives, MAX_LIVES)
	if lives <= 0:
		player_died.emit()
		return true
	return false


func set_area(area_id: String, area_title: String) -> void:
	current_area = area_id
	area_changed.emit(area_id, area_title)
	BridgeManager.notify_area_changed(area_id, area_title)


func mark_area_completed(area_id: String) -> void:
	if not completed_areas.has(area_id):
		completed_areas.append(area_id)


func format_dialogue(template: String) -> String:
	return template.replace("{player_name}", player_name)


func get_duration_seconds() -> int:
	var elapsed_ms := maxi(0, Time.get_ticks_msec() - session_start_msec)
	return int(round(float(elapsed_ms) / 1000.0))


func set_paused(paused: bool) -> void:
	if run_finished:
		return
	is_paused = paused
	get_tree().paused = paused
	AudioManager.set_paused_state(paused)
	pause_changed.emit(paused)


func toggle_pause() -> void:
	if run_finished or current_area == "opening" or current_area == "ending":
		return
	set_paused(not is_paused)


func apply_audio_settings(p_music: float, p_sfx: float) -> void:
	music_volume = clampf(p_music, 0.0, 1.0)
	sfx_volume = clampf(p_sfx, 0.0, 1.0)
	AudioManager.set_music_volume(music_volume)
	AudioManager.set_sfx_volume(sfx_volume)
	settings_changed.emit()


func _generate_session_id() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var parts: PackedStringArray = []
	for _i in 4:
		parts.append("%08x" % rng.randi())
	return "eisd-%d-%s" % [Time.get_unix_time_from_system(), "".join(parts).substr(0, 16)]
