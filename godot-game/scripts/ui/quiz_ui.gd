class_name QuizUI
extends CanvasLayer

signal answer_correct(question_id: String, consequence_key: String)
signal answer_wrong(question_id: String, selected_option_id: String)
signal quiz_timed_out(question_id: String)

var _root: Control
var _dimmer: ColorRect
var _top_holder: CenterContainer
var _panel: PanelContainer
var _area_badge: Label
var _timer_label: Label
var _timer_bar: ProgressBar
var _question_label: Label
var _options_box: VBoxContainer
var _feedback_label: Label
var _prep_box: CenterContainer
var _prep_title_label: Label
var _prep_count_label: Label

var _option_buttons: Dictionary = {}
var _wrong_marked_ids: Dictionary = {}
var _current_question_id: String = ""
var _time_total: float = 20.0
var _time_left: float = 20.0
var _prep_remaining: float = 0.0
var _last_prep_step: int = 0
var _is_open: bool = false
var _input_locked: bool = false
var _solved: bool = false
var _close_after_wrong: bool = false


func _ready() -> void:
	layer = 30
	_build_ui()
	_apply_responsive_layout()
	GameState.touch_device_changed.connect(func(_on: bool) -> void: _apply_responsive_layout())
	_root.visible = false


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "QuizRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	_dimmer = ColorRect.new()
	_dimmer.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_dimmer.offset_bottom = 492
	_dimmer.color = Color(0.02, 0.04, 0.09, 0.28)
	_dimmer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_dimmer)

	_top_holder = CenterContainer.new()
	_top_holder.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_top_holder.offset_top = 122
	_top_holder.offset_bottom = 486
	_top_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_top_holder)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(820, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.07, 0.14, 0.93)
	sb.border_color = Color(0.0, 0.94, 0.78, 0.92)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	_panel.add_theme_stylebox_override("panel", sb)
	_top_holder.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 9)
	_panel.add_child(vbox)

	# Header: Area + question number & Remaining Timer
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	vbox.add_child(header)

	_area_badge = Label.new()
	_area_badge.text = "TERMINAL DIAGNOSTIK — SOAL 1 / 9"
	_area_badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_area_badge.add_theme_font_size_override("font_size", 16)
	_area_badge.add_theme_color_override("font_color", Color(0.0, 0.94, 0.78))
	header.add_child(_area_badge)

	_timer_label = Label.new()
	_timer_label.text = "WAKTU: 20 dtk"
	_timer_label.add_theme_font_size_override("font_size", 18)
	_timer_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	header.add_child(_timer_label)

	_timer_bar = ProgressBar.new()
	_timer_bar.min_value = 0.0
	_timer_bar.max_value = 20.0
	_timer_bar.value = 20.0
	_timer_bar.show_percentage = false
	_timer_bar.custom_minimum_size = Vector2(0, 10)
	var tb_bg := StyleBoxFlat.new()
	tb_bg.bg_color = Color(0.08, 0.12, 0.2, 1.0)
	tb_bg.set_corner_radius_all(4)
	var tb_fill := StyleBoxFlat.new()
	tb_fill.bg_color = Color(0.0, 0.94, 0.78, 1.0)
	tb_fill.set_corner_radius_all(4)
	_timer_bar.add_theme_stylebox_override("background", tb_bg)
	_timer_bar.add_theme_stylebox_override("fill", tb_fill)
	vbox.add_child(_timer_bar)

	# Minimalist 3-second ready countdown view
	_prep_box = CenterContainer.new()
	_prep_box.custom_minimum_size = Vector2(0, 180)
	_prep_box.visible = false
	vbox.add_child(_prep_box)

	var prep_inner := VBoxContainer.new()
	prep_inner.alignment = BoxContainer.ALIGNMENT_CENTER
	prep_inner.add_theme_constant_override("separation", 6)
	_prep_box.add_child(prep_inner)

	_prep_title_label = Label.new()
	_prep_title_label.text = "BERSIAP MENJAWAB"
	_prep_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prep_title_label.add_theme_font_size_override("font_size", 14)
	_prep_title_label.add_theme_color_override("font_color", Color(0.62, 0.76, 0.9, 0.9))
	prep_inner.add_child(_prep_title_label)

	_prep_count_label = Label.new()
	_prep_count_label.text = "3"
	_prep_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prep_count_label.add_theme_font_size_override("font_size", 64)
	_prep_count_label.add_theme_color_override("font_color", Color(0.0, 0.94, 0.78))
	prep_inner.add_child(_prep_count_label)

	# Question text
	_question_label = Label.new()
	_question_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_question_label.add_theme_font_size_override("font_size", 19)
	_question_label.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	vbox.add_child(_question_label)

	# Four options container
	_options_box = VBoxContainer.new()
	_options_box.add_theme_constant_override("separation", 7)
	vbox.add_child(_options_box)

	# Clean minimal feedback line (ONLY score/result feedback, ZERO hints)
	_feedback_label = Label.new()
	_feedback_label.text = ""
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.custom_minimum_size = Vector2(0, 24)
	_feedback_label.add_theme_font_size_override("font_size", 16)
	vbox.add_child(_feedback_label)


func open_quiz(question_id: String, time_limit_secs: float = 20.0, close_on_wrong: bool = false) -> void:
	var q: Dictionary = QuizManager.get_question_public(question_id)
	if q.is_empty():
		push_error("QuizUI: gagal membuka soal %s" % question_id)
		return
	_current_question_id = question_id
	_time_total = maxf(5.0, time_limit_secs)
	_time_left = _time_total
	_prep_remaining = 3.0
	_last_prep_step = 3
	_is_open = true
	_input_locked = true
	_solved = false
	_close_after_wrong = close_on_wrong
	_wrong_marked_ids.clear()

	GameState.active_quiz_open = true
	AudioManager.set_music_ducked(true)
	AudioManager.play_sfx("quiz_open", 0.0)

	var q_order := int(q.get("order", 1))
	var area_lbl := str(q.get("area_label", "EISD City"))
	_area_badge.text = "%s — SOAL %d / 9" % [area_lbl.to_upper(), q_order]
	_question_label.text = str(q.get("question", ""))
	_feedback_label.text = ""

	_timer_bar.max_value = _time_total
	_timer_bar.value = _time_left
	_update_timer_visuals()
	_timer_label.text = "BERSIAP  |  %d dtk" % ceili(_time_total)

	# Hold question & options behind minimalist 3s countdown
	_prep_box.visible = true
	_prep_count_label.text = "3"
	_question_label.visible = false
	_options_box.visible = false
	_feedback_label.visible = false

	# Rebuild 4 option buttons
	for child in _options_box.get_children():
		child.queue_free()
	_option_buttons.clear()

	_apply_responsive_layout()
	var options: Array = q.get("options", [])
	var is_mobile := GameState.is_touch_device
	for opt in options:
		if typeof(opt) != TYPE_DICTIONARY:
			continue
		var od: Dictionary = opt
		var opt_id: String = str(od.get("id", ""))
		var opt_text: String = str(od.get("text", ""))
		var btn := Button.new()
		btn.text = "%s.  %s" % [opt_id, opt_text]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.custom_minimum_size = Vector2(0, 62 if is_mobile else 42)
		btn.add_theme_font_size_override("font_size", 22 if is_mobile else 16)
		btn.focus_mode = Control.FOCUS_NONE
		_apply_option_style(btn, "default")
		btn.pressed.connect(_on_option_selected.bind(opt_id))
		_options_box.add_child(btn)
		_option_buttons[opt_id] = btn

	_root.visible = true
	_panel.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_panel, "modulate:a", 1.0, 0.16)
	_animate_prep_tick()


func _apply_responsive_layout() -> void:
	if not is_instance_valid(_panel):
		return
	var is_mobile := GameState.is_touch_device
	_dimmer.offset_bottom = 696 if is_mobile else 492
	_top_holder.offset_top = 86 if is_mobile else 122
	_top_holder.offset_bottom = 682 if is_mobile else 486
	_panel.custom_minimum_size = Vector2(1060 if is_mobile else 820, 0)
	_area_badge.add_theme_font_size_override("font_size", 21 if is_mobile else 16)
	_timer_label.add_theme_font_size_override("font_size", 23 if is_mobile else 18)
	_timer_bar.custom_minimum_size = Vector2(0, 14 if is_mobile else 10)
	_question_label.add_theme_font_size_override("font_size", 25 if is_mobile else 19)
	_options_box.add_theme_constant_override("separation", 10 if is_mobile else 7)
	_feedback_label.add_theme_font_size_override("font_size", 21 if is_mobile else 16)
	if is_instance_valid(_prep_box):
		_prep_box.custom_minimum_size = Vector2(0, 240 if is_mobile else 180)
		_prep_title_label.add_theme_font_size_override("font_size", 18 if is_mobile else 14)
		_prep_count_label.add_theme_font_size_override("font_size", 84 if is_mobile else 64)
	for btn_var in _option_buttons.values():
		var btn := btn_var as Button
		if is_instance_valid(btn):
			btn.custom_minimum_size = Vector2(0, 62 if is_mobile else 42)
			btn.add_theme_font_size_override("font_size", 22 if is_mobile else 16)


func close_quiz() -> void:
	_is_open = false
	_input_locked = true
	_prep_remaining = 0.0
	_last_prep_step = 0
	if is_instance_valid(_prep_box):
		_prep_box.visible = false
	_root.visible = false
	GameState.active_quiz_open = false
	AudioManager.set_music_ducked(false)


func is_quiz_open() -> bool:
	return _is_open


func get_remaining_time() -> float:
	return _time_left


func _on_option_selected(option_id: String) -> void:
	if not _is_open or _input_locked or _solved or _wrong_marked_ids.has(option_id):
		return
	# Anti double-click: kunci input singkat setiap kali peserta mengirim jawaban.
	_input_locked = true
	var speed_ratio := clampf(_time_left / maxf(1.0, _time_total), 0.0, 1.0)
	var res: Dictionary = QuizManager.validate_answer(_current_question_id, option_id, speed_ratio)
	var btn := _option_buttons.get(option_id) as Button

	if bool(res.get("is_correct", false)):
		_solved = true
		if btn:
			_apply_option_style(btn, "correct")
		_feedback_label.text = str(res.get("feedback_text", "Jawaban benar! +100 poin."))
		_feedback_label.add_theme_color_override("font_color", Color(0.2, 1.0, 0.6))
		AudioManager.play_sfx("quiz_correct", 0.0)
		var qid := _current_question_id
		var consequence := str(res.get("consequence_key", ""))
		await get_tree().create_timer(0.75).timeout
		if not is_inside_tree():
			return
		close_quiz()
		answer_correct.emit(qid, consequence)
	else:
		_wrong_marked_ids[option_id] = true
		if btn:
			btn.disabled = true
			btn.mouse_default_cursor_shape = Control.CURSOR_ARROW
			_apply_option_style(btn, "wrong")
		_feedback_label.text = str(res.get("feedback_text", "Jawaban salah! -50 poin."))
		_feedback_label.add_theme_color_override("font_color", Color(1.0, 0.3, 0.4))
		AudioManager.play_sfx("quiz_wrong", 0.0)
		var qid := _current_question_id
		answer_wrong.emit(qid, option_id)
		if _close_after_wrong:
			await get_tree().create_timer(0.65).timeout
			if not is_inside_tree():
				return
			close_quiz()
		else:
			await get_tree().create_timer(0.45).timeout
			if not is_inside_tree():
				return
			if _is_open and not _solved:
				_input_locked = false


func _animate_prep_tick() -> void:
	if not is_instance_valid(_prep_count_label):
		return
	_prep_count_label.pivot_offset = _prep_count_label.size * 0.5
	_prep_count_label.scale = Vector2(1.18, 1.18)
	_prep_count_label.modulate.a = 0.55
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_prep_count_label, "scale", Vector2.ONE, 0.22) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_prep_count_label, "modulate:a", 1.0, 0.16)


func _process(delta: float) -> void:
	if not _is_open or _solved:
		return
	if _prep_remaining > 0.0:
		_prep_remaining = maxf(0.0, _prep_remaining - delta)
		if _prep_remaining > 0.0:
			var step := maxi(1, ceili(_prep_remaining))
			if step != _last_prep_step:
				_last_prep_step = step
				_prep_count_label.text = str(step)
				_animate_prep_tick()
			return
		# Countdown finished: reveal question and start scoring timer
		_prep_box.visible = false
		_question_label.visible = true
		_options_box.visible = true
		_feedback_label.visible = true
		_input_locked = false
		_update_timer_visuals()
		return
	_time_left = maxf(0.0, _time_left - delta)
	_timer_bar.value = _time_left
	_update_timer_visuals()
	if _time_left <= 0.0:
		_solved = true
		_input_locked = true
		var qid := _current_question_id
		ScoreManager.record_timeout(qid)
		_feedback_label.text = "Waktu habis! Pertanyaan gugur (+0 poin)."
		_feedback_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.32))
		AudioManager.play_sfx("quiz_wrong", 0.0)
		call_deferred("_finish_timeout", qid)


func _finish_timeout(qid: String) -> void:
	await get_tree().create_timer(0.85).timeout
	if not is_inside_tree():
		return
	close_quiz()
	quiz_timed_out.emit(qid)


func _update_timer_visuals() -> void:
	var secs := ceili(_time_left)
	var ratio := clampf(_time_left / maxf(1.0, _time_total), 0.0, 1.0)
	var live_pts := ScoreManager.compute_speed_points(ratio)
	_timer_label.text = "WAKTU: %d dtk  |  +%d POIN" % [secs, live_pts]
	var fill := _timer_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if _time_left > _time_total * 0.45:
		_timer_label.add_theme_color_override("font_color", Color(0.0, 0.94, 0.78))
		if fill:
			fill.bg_color = Color(0.0, 0.94, 0.78)
	elif _time_left > _time_total * 0.22:
		_timer_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.2))
		if fill:
			fill.bg_color = Color(1.0, 0.62, 0.11)
	else:
		_timer_label.add_theme_color_override("font_color", Color(1.0, 0.28, 0.38))
		if fill:
			fill.bg_color = Color(1.0, 0.2, 0.33)


func _apply_option_style(btn: Button, state: String) -> void:
	var bg := Color(0.09, 0.14, 0.24, 0.95)
	var border := Color(0.28, 0.44, 0.64, 0.85)
	var txt_col := Color(0.94, 0.97, 1.0)
	if state == "correct":
		bg = Color(0.06, 0.36, 0.22, 0.98)
		border = Color(0.15, 1.0, 0.55, 1.0)
		txt_col = Color(0.92, 1.0, 0.95)
	elif state == "wrong":
		bg = Color(0.42, 0.07, 0.13, 0.98)
		border = Color(1.0, 0.22, 0.35, 1.0)
		txt_col = Color(1.0, 0.92, 0.94)

	for s_name in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg.lightened(0.08) if (s_name == "hover" and state == "default") else bg
		sb.border_color = Color(0.0, 0.94, 0.78, 1.0) if (s_name == "hover" and state == "default") else border
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(8)
		sb.content_margin_left = 16
		sb.content_margin_right = 16
		sb.content_margin_top = 10
		sb.content_margin_bottom = 10
		btn.add_theme_stylebox_override(s_name, sb)
	btn.add_theme_color_override("font_color", txt_col)
	btn.add_theme_color_override("font_hover_color", txt_col)
	btn.add_theme_color_override("font_pressed_color", txt_col)
	btn.add_theme_color_override("font_disabled_color", Color(0.88, 0.56, 0.62) if state == "wrong" else txt_col)
