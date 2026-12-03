extends Node

const TRACK_PATHS := {
	"main_menu": "res://assets/audio/music/bgm_main_menu.ogg",
	"neon_chase": "res://assets/audio/music/bgm_neon_chase.ogg",
	"data_underground": "res://assets/audio/music/bgm_data_underground.ogg",
	"leviathan_boss": "res://assets/audio/music/bgm_leviathan_boss.ogg",
	"system_core": "res://assets/audio/music/bgm_system_core.ogg",
	"boss_battle": "res://assets/audio/music/bgm_boss_battle.ogg",
	"ending": "res://assets/audio/music/bgm_ending.ogg",
}

const SFX_PATHS := {
	"jump": "res://assets/audio/sfx/sfx_jump.wav",
	"land": "res://assets/audio/sfx/sfx_land.wav",
	"quiz_open": "res://assets/audio/sfx/sfx_quiz_open.wav",
	"quiz_correct": "res://assets/audio/sfx/sfx_quiz_correct.wav",
	"quiz_wrong": "res://assets/audio/sfx/sfx_quiz_wrong.wav",
	"alarm": "res://assets/audio/sfx/sfx_alarm.wav",
	"laser_warn": "res://assets/audio/sfx/sfx_laser_warn.wav",
	"laser_fire": "res://assets/audio/sfx/sfx_laser_fire.wav",
	"boss_slam": "res://assets/audio/sfx/sfx_boss_slam.wav",
	"boss_hit": "res://assets/audio/sfx/sfx_boss_hit.wav",
	"door_open": "res://assets/audio/sfx/sfx_door_open.wav",
	"ui_click": "res://assets/audio/sfx/sfx_ui_click.wav",
	"capture": "res://assets/audio/sfx/sfx_capture.wav",
	"power_up": "res://assets/audio/sfx/sfx_power_up.wav",
}

var _bgm_active: AudioStreamPlayer
var _bgm_inactive: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer
var _ui_player: AudioStreamPlayer
var _current_track_id: String = ""
var _fade_tween: Tween
var _duck_tween: Tween
var _sfx_cache: Dictionary = {}
var _bgm_cache: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bgm_active = AudioStreamPlayer.new()
	_bgm_active.name = "BgmActive"
	_bgm_active.bus = &"Music"
	add_child(_bgm_active)

	_bgm_inactive = AudioStreamPlayer.new()
	_bgm_inactive.name = "BgmInactive"
	_bgm_inactive.bus = &"Music"
	add_child(_bgm_inactive)

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "SfxPlayer"
	_sfx_player.bus = &"SFX"
	_sfx_player.max_polyphony = 6
	add_child(_sfx_player)

	_ui_player = AudioStreamPlayer.new()
	_ui_player.name = "UiPlayer"
	_ui_player.bus = &"UI"
	_ui_player.max_polyphony = 4
	add_child(_ui_player)

	set_music_volume(GameState.music_volume)
	set_sfx_volume(GameState.sfx_volume)


func _load_bgm(track_id: String) -> AudioStream:
	if _bgm_cache.has(track_id):
		return _bgm_cache[track_id] as AudioStream
	var path: String = str(TRACK_PATHS.get(track_id, ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var stream := load(path) as AudioStream
	if stream:
		if stream is AudioStreamOggVorbis:
			(stream as AudioStreamOggVorbis).loop = (track_id != "ending")
		_bgm_cache[track_id] = stream
	return stream


func _load_sfx(sfx_id: String) -> AudioStream:
	if _sfx_cache.has(sfx_id):
		return _sfx_cache[sfx_id] as AudioStream
	var path: String = str(SFX_PATHS.get(sfx_id, ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var stream := load(path) as AudioStream
	if stream:
		_sfx_cache[sfx_id] = stream
	return stream


func play_bgm(track_id: String, fade_secs: float = 0.85, force_restart: bool = false) -> void:
	if track_id == _current_track_id and _bgm_active.playing and not force_restart:
		return
	var stream := _load_bgm(track_id)
	if stream == null:
		return
	_current_track_id = track_id
	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()

	var outgoing := _bgm_active
	var incoming := _bgm_inactive
	_bgm_active = incoming
	_bgm_inactive = outgoing

	incoming.stop()
	incoming.stream = stream
	incoming.volume_db = -36.0 if fade_secs > 0.05 else 0.0
	incoming.play()

	if fade_secs <= 0.05:
		outgoing.stop()
		incoming.volume_db = 0.0
		return

	_fade_tween = create_tween().set_parallel(true)
	_fade_tween.set_ignore_time_scale(true)
	_fade_tween.tween_property(incoming, "volume_db", 0.0, fade_secs)
	if outgoing.playing:
		_fade_tween.tween_property(outgoing, "volume_db", -40.0, fade_secs)
		_fade_tween.chain().tween_callback(outgoing.stop)
	else:
		outgoing.stop()


func stop_bgm(fade_secs: float = 0.6) -> void:
	_current_track_id = ""
	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()
	if fade_secs <= 0.05:
		_bgm_active.stop()
		_bgm_inactive.stop()
		return
	_fade_tween = create_tween().set_parallel(true)
	_fade_tween.set_ignore_time_scale(true)
	if _bgm_active.playing:
		_fade_tween.tween_property(_bgm_active, "volume_db", -40.0, fade_secs)
	if _bgm_inactive.playing:
		_fade_tween.tween_property(_bgm_inactive, "volume_db", -40.0, fade_secs)
	_fade_tween.chain().tween_callback(func() -> void:
		_bgm_active.stop()
		_bgm_inactive.stop()
	)


func play_sfx(sfx_id: String, pitch_jitter: float = 0.04) -> void:
	var stream := _load_sfx(sfx_id)
	if stream == null:
		return
	var target := _ui_player if sfx_id.begins_with("ui_") or sfx_id.begins_with("quiz_") else _sfx_player
	target.stream = stream
	target.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter) if pitch_jitter > 0.0 else 1.0
	target.play()


func set_music_volume(slider01: float) -> void:
	var idx := AudioServer.get_bus_index(&"Music")
	if idx == -1:
		return
	var gain := clampf(slider01, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, gain <= 0.001)
	if gain > 0.001:
		AudioServer.set_bus_volume_linear(idx, gain * gain * 0.85)


func set_sfx_volume(slider01: float) -> void:
	var gain := clampf(slider01, 0.0, 1.0)
	for bus_name: StringName in [&"SFX", &"UI"]:
		var idx := AudioServer.get_bus_index(bus_name)
		if idx == -1:
			continue
		AudioServer.set_bus_mute(idx, gain <= 0.001)
		if gain > 0.001:
			AudioServer.set_bus_volume_linear(idx, gain * gain)


func set_music_ducked(active: bool) -> void:
	var idx := AudioServer.get_bus_index(&"MusicDuck")
	if idx == -1:
		return
	if _duck_tween and _duck_tween.is_valid():
		_duck_tween.kill()
	var from_db := AudioServer.get_bus_volume_db(idx)
	var to_db := -7.5 if active else 0.0
	_duck_tween = create_tween()
	_duck_tween.set_ignore_time_scale(true)
	_duck_tween.tween_method(
		func(db: float) -> void: AudioServer.set_bus_volume_db(idx, db),
		from_db,
		to_db,
		0.25
	)


func set_paused_state(paused: bool) -> void:
	_bgm_active.stream_paused = paused
	_bgm_inactive.stream_paused = paused


func get_active_bgm_count() -> int:
	var count := 0
	if _bgm_active.playing and not _bgm_active.stream_paused:
		count += 1
	if _bgm_inactive.playing and not _bgm_inactive.stream_paused:
		count += 1
	return count
