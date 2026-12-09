class_name HudController
extends CanvasLayer

signal pause_requested()
signal touch_left_changed(pressed: bool)
signal touch_right_changed(pressed: bool)
signal touch_jump_changed(pressed: bool)

var _avatar_frame: PanelContainer
var _player_avatar: TextureRect
var _player_label: Label
var _dot_sep: Label
var _area_label: Label
var _life_icons: Array[Control] = []
var _progress_pips: Array[ColorRect] = []
var _score_cap_label: Label
var _score_value_label: Label
var _score_delta_label: Label
var _objective_pill: PanelContainer
var _objective_label: Label
var _chase_box: PanelContainer
var _chase_bar: ProgressBar
var _chase_label: Label
var _pause_btn: Button
var _pause_icon: Control
var _pause_lbl: Label
var _touch_root: Control
var _btn_left: Button
var _btn_right: Button
var _btn_jump: Button
var _delta_tween: Tween
var _touch_override: int = -1
var _gameplay_controls_allowed: bool = false


class TouchIcon extends Control:
	var kind: String = "left"
	var fill_color: Color = Color(0.92, 0.99, 1.0, 1.0)
	var glow_color: Color = Color(0.0, 0.94, 0.78, 0.45)

	func _init(p_kind: String, p_min_size: Vector2) -> void:
		kind = p_kind
		custom_minimum_size = p_min_size
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var cx := w * 0.5
		var cy := h * 0.5
		if kind == "left":
			var pts := PackedVector2Array([
				Vector2(cx - 18.0, cy),
				Vector2(cx + 12.0, cy - 19.0),
				Vector2(cx + 12.0, cy + 19.0),
			])
			var glow := PackedVector2Array([
				Vector2(cx - 22.0, cy),
				Vector2(cx + 15.0, cy - 23.0),
				Vector2(cx + 15.0, cy + 23.0),
			])
			draw_colored_polygon(glow, glow_color)
			draw_colored_polygon(pts, fill_color)
		elif kind == "right":
			var pts := PackedVector2Array([
				Vector2(cx + 18.0, cy),
				Vector2(cx - 12.0, cy - 19.0),
				Vector2(cx - 12.0, cy + 19.0),
			])
			var glow := PackedVector2Array([
				Vector2(cx + 22.0, cy),
				Vector2(cx - 15.0, cy - 23.0),
				Vector2(cx - 15.0, cy + 23.0),
			])
			draw_colored_polygon(glow, glow_color)
			draw_colored_polygon(pts, fill_color)
		elif kind == "jump":
			var pts := PackedVector2Array([
				Vector2(cx, cy - 14.0),
				Vector2(cx + 18.0, cy + 8.0),
				Vector2(cx + 8.0, cy + 8.0),
				Vector2(cx + 8.0, cy + 16.0),
				Vector2(cx - 8.0, cy + 16.0),
				Vector2(cx - 8.0, cy + 8.0),
				Vector2(cx - 18.0, cy + 8.0),
			])
			draw_colored_polygon(pts, fill_color)
		elif kind == "pause":
			draw_rect(Rect2(cx - 6.0, cy - 7.0, 4.0, 14.0), fill_color)
			draw_rect(Rect2(cx + 2.0, cy - 7.0, 4.0, 14.0), fill_color)


class HeartIcon extends Control:
	var active: bool = true

	func _init() -> void:
		custom_minimum_size = Vector2(16, 14)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_active(is_on: bool) -> void:
		active = is_on
		queue_redraw()

	func _draw() -> void:
		var sx := size.x / 16.0
		var sy := size.y / 14.0
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(sx, sy))
		var col := Color(1.0, 0.24, 0.38, 1.0) if active else Color(0.24, 0.28, 0.38, 0.65)
		var hi := Color(1.0, 0.68, 0.76, 0.95) if active else Color(0.28, 0.32, 0.42, 0.3)
		var pts := PackedVector2Array([
			Vector2(8.0, 13.0),
			Vector2(1.5, 6.5),
			Vector2(1.5, 3.5),
			Vector2(4.2, 1.2),
			Vector2(6.8, 1.8),
			Vector2(8.0, 3.6),
			Vector2(9.2, 1.8),
			Vector2(11.8, 1.2),
			Vector2(14.5, 3.5),
			Vector2(14.5, 6.5),
		])
		draw_colored_polygon(pts, col)
		draw_rect(Rect2(3.5, 3.0, 2.5, 2.0), hi)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _ready() -> void:
	layer = 10
	_build_ui()
	_apply_responsive_hud()
	GameState.player_name_changed.connect(_on_player_name_changed)
	GameState.player_gender_changed.connect(_on_player_gender_changed)
	GameState.area_changed.connect(_on_area_changed)
	GameState.lives_changed.connect(_on_lives_changed)
	GameState.touch_device_changed.connect(func(_on: bool) -> void:
		_apply_responsive_hud()
		_update_touch_visibility()
	)
	GameState.overlay_state_changed.connect(_update_touch_visibility)
	ScoreManager.score_changed.connect(_on_score_changed)
	ScoreManager.stats_updated.connect(_refresh_progress)
	_on_player_name_changed(GameState.player_name)
	_on_player_gender_changed(GameState.player_gender)
	_on_lives_changed(GameState.lives, GameState.MAX_LIVES)
	_on_score_changed(ScoreManager.total_score, 0)
	_refresh_progress()
	_update_touch_visibility()


func _build_ui() -> void:
	var root := Control.new()
	root.name = "HudRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Sleek top HUD bar
	var top_margin := MarginContainer.new()
	top_margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_margin.add_theme_constant_override("margin_left", 18)
	top_margin.add_theme_constant_override("margin_right", 18)
	top_margin.add_theme_constant_override("margin_top", 12)
	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_margin)

	var top_hbox := HBoxContainer.new()
	top_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hbox.add_theme_constant_override("separation", 12)
	top_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	top_margin.add_child(top_hbox)

	# 1) TOP-LEFT: Compact Agent Card (Pixel Avatar + Name + Area + 9 Mission Pips)
	var agent_card := _make_glass_panel(Color(0.03, 0.06, 0.12, 0.82), Color(0.0, 0.94, 0.78, 0.45), 3, 0)
	agent_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hbox.add_child(agent_card)

	var agent_row := HBoxContainer.new()
	agent_row.add_theme_constant_override("separation", 10)
	agent_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	agent_card.add_child(agent_row)

	_avatar_frame = PanelContainer.new()
	var av_sb := StyleBoxFlat.new()
	av_sb.bg_color = Color(0.05, 0.1, 0.18, 1.0)
	av_sb.border_color = Color(0.0, 0.94, 0.78, 0.75)
	av_sb.set_border_width_all(1)
	av_sb.set_corner_radius_all(6)
	av_sb.set_content_margin_all(2)
	_avatar_frame.add_theme_stylebox_override("panel", av_sb)
	_avatar_frame.custom_minimum_size = Vector2(40, 40)
	_avatar_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	agent_row.add_child(_avatar_frame)

	_player_avatar = TextureRect.new()
	_player_avatar.custom_minimum_size = Vector2(36, 36)
	_player_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_player_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_player_avatar.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if ResourceLoader.exists("res://assets/portraits/portrait_player.png"):
		_player_avatar.texture = load("res://assets/portraits/portrait_player.png") as Texture2D
	_player_avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_avatar_frame.add_child(_player_avatar)

	var agent_info := VBoxContainer.new()
	agent_info.add_theme_constant_override("separation", 3)
	agent_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	agent_row.add_child(agent_info)

	var name_area_row := HBoxContainer.new()
	name_area_row.add_theme_constant_override("separation", 8)
	name_area_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	agent_info.add_child(name_area_row)

	_player_label = _make_label("PESERTA", 15, Color(0.96, 0.99, 1.0))
	name_area_row.add_child(_player_label)

	_dot_sep = _make_label("/", 12, Color(0.0, 0.94, 0.78, 0.75))
	name_area_row.add_child(_dot_sep)

	_area_label = _make_label("NEON DISTRICT", 12, Color(0.0, 0.94, 0.78))
	name_area_row.add_child(_area_label)

	# 3-Lives Hearts + 9-segment mission recovery pips
	var status_row := HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 10)
	status_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	status_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	agent_info.add_child(status_row)

	var hearts_row := HBoxContainer.new()
	hearts_row.add_theme_constant_override("separation", 3)
	hearts_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_row.add_child(hearts_row)
	_life_icons.clear()
	for _h in GameState.MAX_LIVES:
		var heart := HeartIcon.new()
		hearts_row.add_child(heart)
		_life_icons.append(heart)

	var pips_row := HBoxContainer.new()
	pips_row.add_theme_constant_override("separation", 3)
	pips_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pips_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_row.add_child(pips_row)
	_progress_pips.clear()
	for i in ScoreManager.TOTAL_QUESTIONS:
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(11, 5)
		pip.color = Color(0.18, 0.28, 0.42, 0.85)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pips_row.add_child(pip)
		_progress_pips.append(pip)

	# 2) TOP-CENTER: Slim Minimal Mission Strip (NO clunky orange wireframe box!)
	var sp_l := Control.new()
	sp_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hbox.add_child(sp_l)

	var center_col := VBoxContainer.new()
	center_col.add_theme_constant_override("separation", 6)
	center_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hbox.add_child(center_col)

	_objective_pill = _make_glass_panel(Color(0.03, 0.06, 0.12, 0.76), Color(0.0, 0.94, 0.78, 0.65), 3, 0)
	_objective_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_col.add_child(_objective_pill)

	_objective_label = _make_label("PULIHKAN SISTEM EISD CITY", 13, Color(0.88, 0.96, 1.0))
	_objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_objective_pill.add_child(_objective_label)

	# Slim integrated Chase Danger Bar (only visible during Neon District Chase)
	_chase_box = _make_glass_panel(Color(0.1, 0.03, 0.06, 0.82), Color(1.0, 0.22, 0.35, 0.7), 3, 0)
	_chase_box.visible = false
	_chase_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_col.add_child(_chase_box)

	var chase_vbox := VBoxContainer.new()
	chase_vbox.add_theme_constant_override("separation", 3)
	chase_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chase_box.add_child(chase_vbox)

	_chase_label = _make_label("JARAK CORRUPTED HOUND", 11, Color(1.0, 0.72, 0.78))
	_chase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chase_vbox.add_child(_chase_label)

	_chase_bar = ProgressBar.new()
	_chase_bar.min_value = 0.0
	_chase_bar.max_value = 100.0
	_chase_bar.value = 100.0
	_chase_bar.show_percentage = false
	_chase_bar.custom_minimum_size = Vector2(280, 7)
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.06, 0.02, 0.04, 0.95)
	bg_sb.set_corner_radius_all(3)
	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = Color(0.0, 0.94, 0.78, 1.0)
	fill_sb.set_corner_radius_all(3)
	_chase_bar.add_theme_stylebox_override("background", bg_sb)
	_chase_bar.add_theme_stylebox_override("fill", fill_sb)
	chase_vbox.add_child(_chase_bar)

	var sp_r := Control.new()
	sp_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hbox.add_child(sp_r)

	# 3) TOP-RIGHT: Compact Score Display + Sleek Pause Button
	var right_row := HBoxContainer.new()
	right_row.add_theme_constant_override("separation", 8)
	right_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hbox.add_child(right_row)

	var score_card := _make_glass_panel(Color(0.03, 0.06, 0.12, 0.82), Color(0.0, 0.94, 0.78, 0.45), 0, 3)
	score_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_row.add_child(score_card)

	var score_hbox := HBoxContainer.new()
	score_hbox.add_theme_constant_override("separation", 10)
	score_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	score_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	score_card.add_child(score_hbox)

	var score_col := VBoxContainer.new()
	score_col.add_theme_constant_override("separation", 0)
	score_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	score_hbox.add_child(score_col)

	_score_cap_label = _make_label("SKOR", 10, Color(0.55, 0.72, 0.85))
	_score_cap_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	score_col.add_child(_score_cap_label)

	_score_value_label = _make_label("0", 20, Color(0.96, 0.99, 1.0))
	_score_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	score_col.add_child(_score_value_label)

	_score_delta_label = _make_label("", 15, Color(0.2, 1.0, 0.65))
	_score_delta_label.visible = false
	score_hbox.add_child(_score_delta_label)

	_pause_btn = Button.new()
	_pause_btn.text = ""
	_pause_btn.custom_minimum_size = Vector2(96, 44)
	_pause_btn.focus_mode = Control.FOCUS_NONE
	_style_button(_pause_btn, Color(0.04, 0.08, 0.16, 0.85), Color(0.0, 0.94, 0.78, 0.5))
	_pause_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", 0.02)
		pause_requested.emit()
	)
	var pause_content := HBoxContainer.new()
	pause_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_content.alignment = BoxContainer.ALIGNMENT_CENTER
	pause_content.add_theme_constant_override("separation", 6)
	pause_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_btn.add_child(pause_content)
	_pause_icon = TouchIcon.new("pause", Vector2(18, 20))
	pause_content.add_child(_pause_icon)
	_pause_lbl = _make_label("JEDA", 13, Color(0.92, 0.98, 1.0))
	_pause_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pause_content.add_child(_pause_lbl)
	right_row.add_child(_pause_btn)

	# Mobile Touch Controls (STRICT: Left, Right, Jump ONLY — large ergonomic inward buttons with wide separation)
	_touch_root = Control.new()
	_touch_root.name = "MobileTouchControls"
	_touch_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_touch_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_touch_root)

	var left_pad := HBoxContainer.new()
	left_pad.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	left_pad.offset_left = 104
	left_pad.offset_bottom = -74
	left_pad.offset_top = -192
	left_pad.offset_right = 412
	left_pad.add_theme_constant_override("separation", 56)
	left_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch_root.add_child(left_pad)

	_btn_left = _make_touch_icon_button("left", "", Vector2(126, 118))
	_btn_left.button_down.connect(func() -> void: touch_left_changed.emit(true))
	_btn_left.button_up.connect(func() -> void: touch_left_changed.emit(false))
	_btn_left.mouse_exited.connect(func() -> void:
		if not _btn_left.button_pressed:
			touch_left_changed.emit(false)
	)
	left_pad.add_child(_btn_left)

	_btn_right = _make_touch_icon_button("right", "", Vector2(126, 118))
	_btn_right.button_down.connect(func() -> void: touch_right_changed.emit(true))
	_btn_right.button_up.connect(func() -> void: touch_right_changed.emit(false))
	_btn_right.mouse_exited.connect(func() -> void:
		if not _btn_right.button_pressed:
			touch_right_changed.emit(false)
	)
	left_pad.add_child(_btn_right)

	_btn_jump = _make_touch_icon_button("jump", "LOMPAT", Vector2(174, 124))
	_btn_jump.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_btn_jump.offset_right = -104
	_btn_jump.offset_left = -278
	_btn_jump.offset_bottom = -72
	_btn_jump.offset_top = -196
	_btn_jump.button_down.connect(func() -> void: touch_jump_changed.emit(true))
	_btn_jump.button_up.connect(func() -> void: touch_jump_changed.emit(false))
	_btn_jump.mouse_exited.connect(func() -> void:
		if not _btn_jump.button_pressed:
			touch_jump_changed.emit(false)
	)
	_touch_root.add_child(_btn_jump)


func _make_touch_icon_button(icon_kind: String, sub_label: String, min_size: Vector2) -> Button:
	var b := Button.new()
	b.text = ""
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	for state_name in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		var base_bg := Color(0.03, 0.08, 0.17, 0.26)
		sb.bg_color = Color(0.05, 0.14, 0.26, 0.36) if state_name == "hover" else (Color(0.08, 0.22, 0.36, 0.48) if state_name == "pressed" else base_bg)
		sb.border_color = Color(0.0, 0.96, 0.82, 0.62) if state_name != "normal" else Color(0.0, 0.94, 0.78, 0.45)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(14)
		b.add_theme_stylebox_override(state_name, sb)
	b.modulate = Color(1.0, 1.0, 1.0, 0.70)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(box)
	var icon := TouchIcon.new(icon_kind, Vector2(54, 46 if not sub_label.is_empty() else 54))
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(icon)
	if not sub_label.is_empty():
		var lbl := _make_label(sub_label, 17, Color(0.94, 0.99, 1.0))
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(lbl)
	return b


func _apply_responsive_hud() -> void:
	var is_mobile := GameState.is_touch_device
	if is_instance_valid(_avatar_frame):
		_avatar_frame.custom_minimum_size = Vector2(56, 56) if is_mobile else Vector2(40, 40)
	if is_instance_valid(_player_avatar):
		_player_avatar.custom_minimum_size = Vector2(50, 50) if is_mobile else Vector2(36, 36)
	if is_instance_valid(_player_label):
		_player_label.add_theme_font_size_override("font_size", 20 if is_mobile else 15)
	if is_instance_valid(_dot_sep):
		_dot_sep.add_theme_font_size_override("font_size", 16 if is_mobile else 12)
	if is_instance_valid(_area_label):
		_area_label.add_theme_font_size_override("font_size", 16 if is_mobile else 12)
	for heart in _life_icons:
		if is_instance_valid(heart):
			heart.custom_minimum_size = Vector2(22, 19) if is_mobile else Vector2(16, 14)
			heart.queue_redraw()
	for pip in _progress_pips:
		if is_instance_valid(pip):
			pip.custom_minimum_size = Vector2(15, 7) if is_mobile else Vector2(11, 5)
	if is_instance_valid(_objective_label):
		_objective_label.add_theme_font_size_override("font_size", 17 if is_mobile else 13)
	if is_instance_valid(_chase_label):
		_chase_label.add_theme_font_size_override("font_size", 15 if is_mobile else 11)
	if is_instance_valid(_chase_bar):
		_chase_bar.custom_minimum_size = Vector2(340, 11) if is_mobile else Vector2(280, 7)
	if is_instance_valid(_score_cap_label):
		_score_cap_label.add_theme_font_size_override("font_size", 14 if is_mobile else 10)
	if is_instance_valid(_score_value_label):
		_score_value_label.add_theme_font_size_override("font_size", 28 if is_mobile else 20)
	if is_instance_valid(_score_delta_label):
		_score_delta_label.add_theme_font_size_override("font_size", 20 if is_mobile else 15)
	if is_instance_valid(_pause_btn):
		_pause_btn.custom_minimum_size = Vector2(130, 58) if is_mobile else Vector2(96, 44)
	if is_instance_valid(_pause_icon):
		_pause_icon.custom_minimum_size = Vector2(24, 26) if is_mobile else Vector2(18, 20)
	if is_instance_valid(_pause_lbl):
		_pause_lbl.add_theme_font_size_override("font_size", 18 if is_mobile else 13)


func _make_glass_panel(bg: Color, accent_col: Color, left_accent_w: int, right_accent_w: int) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = Color(accent_col.r, accent_col.g, accent_col.b, 0.55)
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.border_width_left = maxi(1, left_accent_w)
	sb.border_width_right = maxi(1, right_accent_w)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", sb)
	return p


func _make_label(txt: String, font_size: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	return lbl


func _style_button(btn: Button, bg: Color, border: Color) -> void:
	for state_name in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg.lightened(0.12) if state_name == "hover" else (bg.lightened(0.22) if state_name == "pressed" else bg)
		sb.border_color = Color(0.0, 0.94, 0.78, 0.95) if state_name == "hover" else border
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(6)
		btn.add_theme_stylebox_override(state_name, sb)
	btn.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0))


func set_objective(text: String) -> void:
	if _objective_label:
		var cleaned := text.replace("▸", "").strip_edges()
		_objective_label.text = cleaned
		_objective_pill.visible = not cleaned.is_empty()


func set_chase_meter_visible(show_meter: bool) -> void:
	if _chase_box:
		_chase_box.visible = show_meter


func update_chase_distance(distance_0_to_100: float) -> void:
	if not _chase_bar:
		return
	var clamped := clampf(distance_0_to_100, 0.0, 100.0)
	_chase_bar.value = clamped
	var fill := _chase_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if clamped > 55.0:
		_chase_label.text = "JARAK PEMBURU - %d%%" % int(round(clamped))
		if fill:
			fill.bg_color = Color(0.0, 0.94, 0.78)
	elif clamped > 25.0:
		_chase_label.text = "PEMBURU MENDEKAT - %d%%" % int(round(clamped))
		if fill:
			fill.bg_color = Color(1.0, 0.62, 0.11)
	else:
		_chase_label.text = "BAHAYA KRITIS - %d%%" % int(round(clamped))
		if fill:
			fill.bg_color = Color(1.0, 0.2, 0.33)


func set_touch_controls_enabled(enabled: bool) -> void:
	_touch_override = 1 if enabled else 0
	_update_touch_visibility()


func set_gameplay_controls_allowed(allowed: bool) -> void:
	_gameplay_controls_allowed = allowed
	_update_touch_visibility()


func reset_touch_inputs() -> void:
	for btn: Button in [_btn_left, _btn_right, _btn_jump]:
		if is_instance_valid(btn):
			btn.button_pressed = false
			btn.release_focus()
	touch_left_changed.emit(false)
	touch_right_changed.emit(false)
	touch_jump_changed.emit(false)


func _update_touch_visibility() -> void:
	if _touch_root:
		var is_cinematic := GameState.current_area in ["opening", "ending"]
		var touch_on := GameState.is_touch_device if _touch_override == -1 else (_touch_override == 1)
		var can_show := _gameplay_controls_allowed \
			and not is_cinematic \
			and touch_on \
			and not GameState.active_quiz_open \
			and not GameState.active_dialogue_open
		if not can_show:
			reset_touch_inputs()
			for btn: Button in [_btn_left, _btn_right, _btn_jump]:
				if is_instance_valid(btn):
					btn.disabled = true
		else:
			for btn: Button in [_btn_left, _btn_right, _btn_jump]:
				if is_instance_valid(btn):
					btn.disabled = false
		_touch_root.visible = can_show


func _on_lives_changed(current_lives: int, _max_lives: int) -> void:
	for i in _life_icons.size():
		_life_icons[i].call("set_active", i < current_lives)


func _on_player_name_changed(new_name: String) -> void:
	if _player_label:
		_player_label.text = new_name.to_upper()


func _on_player_gender_changed(_new_gender: String) -> void:
	if _player_avatar:
		var path := GameState.get_player_portrait_path("neutral")
		if ResourceLoader.exists(path):
			_player_avatar.texture = load(path) as Texture2D


func _on_area_changed(_area_id: String, area_title: String) -> void:
	if _area_label:
		_area_label.text = area_title.to_upper()
	_update_touch_visibility()


func _on_score_changed(new_score: int, delta: int) -> void:
	if _score_value_label:
		_score_value_label.text = str(new_score)
	if _score_delta_label and delta != 0:
		_score_delta_label.text = ("+%d" % delta) if delta > 0 else ("%d" % delta)
		_score_delta_label.add_theme_color_override(
			"font_color",
			Color(0.2, 1.0, 0.65) if delta > 0 else Color(1.0, 0.3, 0.4)
		)
		_score_delta_label.visible = true
		_score_delta_label.modulate.a = 1.0
		if _delta_tween and _delta_tween.is_valid():
			_delta_tween.kill()
		_delta_tween = create_tween()
		_delta_tween.tween_interval(0.9)
		_delta_tween.tween_property(_score_delta_label, "modulate:a", 0.0, 0.4)
		_delta_tween.tween_callback(func() -> void: _score_delta_label.visible = false)


func _refresh_progress() -> void:
	var solved := ScoreManager.correct_answers
	for i in _progress_pips.size():
		if i < solved:
			_progress_pips[i].color = Color(0.0, 0.94, 0.78, 1.0)
		elif i == solved:
			_progress_pips[i].color = Color(1.0, 0.72, 0.2, 0.95)
		else:
			_progress_pips[i].color = Color(0.18, 0.28, 0.42, 0.8)
