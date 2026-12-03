extends Node

signal host_command_received(command: String, data: Dictionary)

var _js_callback: Variant = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_read_initial_web_config()
	_register_web_listener()


func _read_initial_web_config() -> void:
	if not OS.has_feature("web"):
		return
	var raw_json: Variant = JavaScriptBridge.eval("""
	(function() {
		try {
			var params = new URLSearchParams(window.location.search);
			var cfg = window.__EISD_GAME_CONFIG__ || {};
			return JSON.stringify({
				player_name: cfg.playerName || params.get('player') || '',
				character_gender: cfg.characterGender || params.get('gender') || 'male',
				session_id: cfg.sessionId || params.get('session') || '',
				music_volume: typeof cfg.musicVolume === 'number' ? cfg.musicVolume : parseFloat(params.get('music') || '0.75'),
				sfx_volume: typeof cfg.sfxVolume === 'number' ? cfg.sfxVolume : parseFloat(params.get('sfx') || '0.85'),
				touch: !!(cfg.touch !== undefined ? cfg.touch : (params.get('touch') !== null ? params.get('touch') === '1' : (/Android|webOS|iPhone|iPad|iPod|BlackBerry|IEMobile|Opera Mini/i.test(navigator.userAgent || '') || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1) || (window.matchMedia && window.matchMedia('(pointer: coarse)').matches && navigator.maxTouchPoints > 0))))
			});
		} catch (e) {
			return '{}';
		}
	})();
	""", true)
	if typeof(raw_json) == TYPE_STRING and not str(raw_json).is_empty():
		var parsed: Variant = JSON.parse_string(str(raw_json))
		if typeof(parsed) == TYPE_DICTIONARY:
			var d: Dictionary = parsed
			var pname := str(d.get("player_name", ""))
			var pgender := str(d.get("character_gender", "male"))
			var sid := str(d.get("session_id", ""))
			if not pname.is_empty():
				GameState.set_player_name(pname)
			if not pgender.is_empty():
				GameState.set_player_gender(pgender)
			if not sid.is_empty():
				GameState.session_id = sid
			if d.has("music_volume") and d.has("sfx_volume"):
				GameState.apply_audio_settings(float(d["music_volume"]), float(d["sfx_volume"]))
			GameState.set_touch_device(bool(d.get("touch", false)))


func _register_web_listener() -> void:
	if not OS.has_feature("web"):
		return
	_js_callback = JavaScriptBridge.create_callback(_on_js_host_message)
	var window_obj: Variant = JavaScriptBridge.get_interface("window")
	if window_obj != null:
		window_obj.eisdReceiveFromHost = _js_callback
	JavaScriptBridge.eval("""
	(function() {
		if (window.__EISD_LISTENER_ATTACHED__) return;
		window.__EISD_LISTENER_ATTACHED__ = true;
		window.addEventListener('message', function(ev) {
			if (!ev || !ev.data || ev.data.source !== 'eisd_host') return;
			if (typeof window.eisdReceiveFromHost === 'function') {
				window.eisdReceiveFromHost(JSON.stringify(ev.data));
			}
		});
	})();
	""", true)


func _on_js_host_message(args: Array) -> void:
	if args.is_empty():
		return
	var parsed: Variant = JSON.parse_string(str(args[0]))
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var msg: Dictionary = parsed
	var cmd := str(msg.get("type", ""))
	var data: Dictionary = msg.get("payload", {}) if typeof(msg.get("payload")) == TYPE_DICTIONARY else {}
	match cmd:
		"SET_AUDIO":
			GameState.apply_audio_settings(
				float(data.get("musicVolume", GameState.music_volume)),
				float(data.get("sfxVolume", GameState.sfx_volume))
			)
		"SET_PLAYER_CONFIG":
			var p_name := str(data.get("playerName", ""))
			var p_gender := str(data.get("characterGender", ""))
			var s_id := str(data.get("sessionId", ""))
			if not p_name.is_empty():
				GameState.set_player_name(p_name)
			if not p_gender.is_empty():
				GameState.set_player_gender(p_gender)
			if not s_id.is_empty():
				GameState.session_id = s_id
		"SET_PAUSED":
			GameState.set_paused(bool(data.get("paused", false)))
	host_command_received.emit(cmd, data)


func _emit_to_host(event_type: String, payload: Dictionary) -> void:
	if not OS.has_feature("web"):
		return
	var envelope := {
		"source": "eisd_godot",
		"type": event_type,
		"payload": payload,
	}
	var json_str := JSON.stringify(envelope)
	var escaped := json_str.replace("\\", "\\\\").replace("'", "\\'")
	JavaScriptBridge.eval("""
	(function() {
		try {
			var msg = JSON.parse('%s');
			if (window.parent && window.parent !== window) {
				window.parent.postMessage(msg, '*');
			}
			if (typeof window.EISD_ON_GODOT_EVENT === 'function') {
				window.EISD_ON_GODOT_EVENT(msg);
			}
		} catch (e) {
			console.error('EISD Bridge error:', e);
		}
	})();
	""" % escaped, true)


func notify_ready() -> void:
	_emit_to_host("GODOT_READY", {
		"player_name": GameState.player_name,
		"session_id": GameState.session_id,
	})


func notify_area_changed(area_id: String, area_title: String) -> void:
	_emit_to_host("AREA_CHANGED", {
		"area_id": area_id,
		"area_title": area_title,
	})


func notify_score_updated(score: int, correct: int, wrong: int, first_try: int) -> void:
	_emit_to_host("SCORE_UPDATED", {
		"total_score": score,
		"correct_answers": correct,
		"wrong_answers": wrong,
		"first_try_correct": first_try,
	})


func notify_game_completed(result_payload: Dictionary) -> void:
	_emit_to_host("GAME_COMPLETED", result_payload)


func notify_request_main_menu() -> void:
	_emit_to_host("REQUEST_MAIN_MENU", {})
