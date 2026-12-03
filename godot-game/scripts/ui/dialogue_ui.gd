class_name DialogueUI
extends CanvasLayer

signal dialogue_finished()

const PORTRAIT_PATHS := {
	"player": "res://assets/portraits/portrait_player.png",
	"professor": "res://assets/portraits/portrait_professor_neutral.png",
	"boss": "res://assets/portraits/portrait_boss.png",
}

var _root: Control
var _panel: PanelContainer
var _portrait_frame: PanelContainer
var _portrait_rect: TextureRect
var _speaker_badge: PanelContainer
var _speaker_label: Label
var _body_label: RichTextLabel
var _hint_label: Label
var _portrait_tween: Tween

var _queue: Array[Dictionary] = []
var _current_index: int = -1
var _full_text: String = ""
var _visible_chars: float = 0.0
var _is_typing: bool = false
var _is_active: bool = false
var _textures: Dictionary = {}
var _advance_cooldown: float = 0.0


func _ready() -> void:
	layer = 20
	_preload_portraits()
	_build_ui()
	_root.visible = false


func _preload_portraits() -> void:
	for key in PORTRAIT_PATHS.keys():
		var path: String = str(PORTRAIT_PATHS[key])
		if ResourceLoader.exists(path):
			_textures[key] = load(path)


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "DialogueRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.gui_input.connect(_on_root_gui_input)
	add_child(_root)

	var dimmer := ColorRect.new()
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.02, 0.04, 0.08, 0.28)
	dimmer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dimmer)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	margin.offset_top = -224
	margin.offset_bottom = -18
	margin.add_theme_constant_override("margin_left", 42)
	margin.add_theme_constant_override("margin_right", 42)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(margin)

	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.07, 0.14, 0.95)
	sb.border_color = Color(0.0, 0.94, 0.78, 0.9)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 18
	sb.content_margin_right = 20
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 20)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(hbox)

	_portrait_frame = PanelContainer.new()
	var p_sb := StyleBoxFlat.new()
	p_sb.bg_color = Color(0.04, 0.08, 0.16, 1.0)
	p_sb.border_color = Color(0.0, 0.94, 0.78, 0.85)
	p_sb.set_border_width_all(2)
	p_sb.set_corner_radius_all(6)
	p_sb.set_content_margin_all(4)
	_portrait_frame.add_theme_stylebox_override("panel", p_sb)
	_portrait_frame.custom_minimum_size = Vector2(152, 152)
	_portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(_portrait_frame)

	_portrait_rect = TextureRect.new()
	_portrait_rect.custom_minimum_size = Vector2(144, 144)
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait_rect.pivot_offset = Vector2(72, 72)
	_portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_frame.add_child(_portrait_rect)

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 10)
	text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(text_col)

	var header_row := HBoxContainer.new()
	header_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_col.add_child(header_row)

	_speaker_badge = PanelContainer.new()
	var badge_sb := StyleBoxFlat.new()
	badge_sb.bg_color = Color(0.0, 0.35, 0.35, 0.95)
	badge_sb.border_color = Color(0.0, 0.94, 0.78, 1.0)
	badge_sb.set_border_width_all(2)
	badge_sb.set_corner_radius_all(6)
	badge_sb.content_margin_left = 12
	badge_sb.content_margin_right = 12
	badge_sb.content_margin_top = 4
	badge_sb.content_margin_bottom = 4
	_speaker_badge.add_theme_stylebox_override("panel", badge_sb)
	header_row.add_child(_speaker_badge)

	_speaker_label = Label.new()
	_speaker_label.text = "PROFESOR"
	_speaker_label.add_theme_font_size_override("font_size", 17)
	_speaker_label.add_theme_color_override("font_color", Color(0.95, 1.0, 1.0))
	_speaker_badge.add_child(_speaker_label)

	_body_label = RichTextLabel.new()
	_body_label.bbcode_enabled = false
	_body_label.fit_content = false
	_body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_label.add_theme_font_size_override("normal_font_size", 22)
	_body_label.add_theme_color_override("default_color", Color(0.94, 0.97, 1.0))
	_body_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_col.add_child(_body_label)

	var footer_row := HBoxContainer.new()
	footer_row.alignment = BoxContainer.ALIGNMENT_END
	footer_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_col.add_child(footer_row)

	_hint_label = Label.new()
	_hint_label.text = "Klik / Sentuh / Spasi untuk lanjut >>"
	_hint_label.add_theme_font_size_override("font_size", 14)
	_hint_label.add_theme_color_override("font_color", Color(0.0, 0.94, 0.78, 0.9))
	footer_row.add_child(_hint_label)


func start_dialogue(entries: Array[Dictionary]) -> void:
	if entries.is_empty():
		dialogue_finished.emit()
		return
	_queue = entries
	_current_index = -1
	_is_active = true
	_advance_cooldown = 0.18
	GameState.active_dialogue_open = true
	AudioManager.set_music_ducked(true)
	_root.visible = true
	_next_line()


func _next_line() -> void:
	_current_index += 1
	if _current_index >= _queue.size():
		_finish_dialogue()
		return
	var entry: Dictionary = _queue[_current_index]
	var speaker_key: String = str(entry.get("speaker", "professor"))
	var mood_key: String = str(entry.get("mood", "neutral")).strip_edges().to_lower()
	var raw_text: String = str(entry.get("text", ""))
	_full_text = GameState.format_dialogue(raw_text)

	var speaker_name := "Profesor Aria"
	var border_col := Color(0.0, 0.94, 0.78, 0.95)
	var badge_bg := Color(0.0, 0.34, 0.34, 0.95)
	if speaker_key == "player":
		speaker_name = GameState.player_name
		border_col = Color(0.2, 0.85, 1.0, 0.95) if GameState.player_gender == "male" else Color(1.0, 0.38, 0.78, 0.95)
		badge_bg = Color(0.05, 0.25, 0.45, 0.95) if GameState.player_gender == "male" else Color(0.38, 0.1, 0.32, 0.95)
	elif speaker_key == "boss":
		speaker_name = "SYSTEM GUARDIAN"
		border_col = Color(1.0, 0.2, 0.33, 0.95)
		badge_bg = Color(0.45, 0.06, 0.14, 0.95)

	_speaker_label.text = speaker_name.to_upper()
	var panel_sb := _panel.get_theme_stylebox("panel") as StyleBoxFlat
	if panel_sb:
		panel_sb.border_color = border_col
	var pframe_sb := _portrait_frame.get_theme_stylebox("panel") as StyleBoxFlat
	if pframe_sb:
		pframe_sb.border_color = border_col
	var badge_sb := _speaker_badge.get_theme_stylebox("panel") as StyleBoxFlat
	if badge_sb:
		badge_sb.border_color = border_col
		badge_sb.bg_color = badge_bg

	var portrait_tex := _resolve_portrait(speaker_key, mood_key)
	if portrait_tex != null:
		_portrait_rect.texture = portrait_tex
		_animate_portrait_pop(mood_key)

	_body_label.text = _full_text
	_body_label.visible_characters = 0
	_visible_chars = 0.0
	_is_typing = true
	AudioManager.play_sfx("ui_click", 0.05)


func _resolve_portrait(speaker_key: String, mood_key: String) -> Texture2D:
	var path := ""
	if speaker_key == "player":
		path = GameState.get_player_portrait_path(mood_key)
	elif speaker_key == "professor":
		var prof_mood := mood_key if mood_key in ["neutral", "worried", "shocked", "happy"] else "neutral"
		var candidate := "res://assets/portraits/portrait_professor_%s.png" % prof_mood
		if ResourceLoader.exists(candidate):
			path = candidate
		else:
			path = "res://assets/portraits/portrait_professor.png"
	elif speaker_key == "boss":
		if mood_key == "angry" and ResourceLoader.exists("res://assets/portraits/portrait_boss_angry.png"):
			path = "res://assets/portraits/portrait_boss_angry.png"
		else:
			path = "res://assets/portraits/portrait_boss.png"
	else:
		path = str(PORTRAIT_PATHS.get(speaker_key, "res://assets/portraits/portrait_professor.png"))

	if _textures.has(path):
		return _textures[path] as Texture2D
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		_textures[path] = tex
		return tex
	return null


func _animate_portrait_pop(mood_key: String) -> void:
	if not _portrait_rect:
		return
	if _portrait_tween and _portrait_tween.is_valid():
		_portrait_tween.kill()
	_portrait_rect.pivot_offset = _portrait_rect.size * 0.5
	if mood_key in ["shocked", "angry"]:
		_portrait_rect.scale = Vector2(1.09, 1.09)
	else:
		_portrait_rect.scale = Vector2(0.94, 1.04)
	_portrait_tween = create_tween()
	_portrait_tween.tween_property(_portrait_rect, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _finish_dialogue() -> void:
	_is_active = false
	_is_typing = false
	_root.visible = false
	GameState.active_dialogue_open = false
	AudioManager.set_music_ducked(false)
	dialogue_finished.emit()


func _process(delta: float) -> void:
	if not _is_active:
		return
	if _advance_cooldown > 0.0:
		_advance_cooldown = maxf(0.0, _advance_cooldown - delta)
	if _is_typing:
		_visible_chars += delta * 58.0
		var chars_int := int(_visible_chars)
		if chars_int >= _full_text.length():
			_body_label.visible_characters = -1
			_is_typing = false
		else:
			_body_label.visible_characters = chars_int


func _unhandled_input(event: InputEvent) -> void:
	if not _is_active or _advance_cooldown > 0.0:
		return
	if event.is_action_pressed(&"jump") or event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		_handle_advance()


func _on_root_gui_input(event: InputEvent) -> void:
	if not _is_active or _advance_cooldown > 0.0:
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_handle_advance()
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		_handle_advance()


func _handle_advance() -> void:
	_advance_cooldown = 0.14
	if _is_typing:
		_body_label.visible_characters = -1
		_is_typing = false
	else:
		_next_line()
