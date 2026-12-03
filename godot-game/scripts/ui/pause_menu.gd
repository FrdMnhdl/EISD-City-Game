class_name PauseMenu
extends CanvasLayer

signal resume_requested()
signal touch_toggle_changed(enabled: bool)
signal main_menu_requested()

var _root: Control
var _music_slider: HSlider
var _sfx_slider: HSlider
var _touch_check: CheckButton


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_root.visible = false
	GameState.pause_changed.connect(_on_pause_changed)


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "PauseRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var dimmer := ColorRect.new()
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.02, 0.04, 0.09, 0.72)
	_root.add_child(dimmer)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(440, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.16, 0.97)
	sb.border_color = Color(0.0, 0.94, 0.78, 0.9)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 24
	sb.content_margin_bottom = 24
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "PERMAINAN DIJEDA"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.0, 0.94, 0.78))
	vbox.add_child(title)

	var m_lbl := Label.new()
	m_lbl.text = "Volume Musik"
	m_lbl.add_theme_font_size_override("font_size", 16)
	vbox.add_child(m_lbl)

	_music_slider = HSlider.new()
	_music_slider.min_value = 0.0
	_music_slider.max_value = 1.0
	_music_slider.step = 0.05
	_music_slider.value = GameState.music_volume
	_music_slider.value_changed.connect(func(v: float) -> void:
		GameState.apply_audio_settings(v, GameState.sfx_volume)
	)
	vbox.add_child(_music_slider)

	var s_lbl := Label.new()
	s_lbl.text = "Volume Efek Suara"
	s_lbl.add_theme_font_size_override("font_size", 16)
	vbox.add_child(s_lbl)

	_sfx_slider = HSlider.new()
	_sfx_slider.min_value = 0.0
	_sfx_slider.max_value = 1.0
	_sfx_slider.step = 0.05
	_sfx_slider.value = GameState.sfx_volume
	_sfx_slider.value_changed.connect(func(v: float) -> void:
		GameState.apply_audio_settings(GameState.music_volume, v)
	)
	vbox.add_child(_sfx_slider)

	_touch_check = CheckButton.new()
	_touch_check.text = "Tampilkan Tombol Sentuh"
	_touch_check.button_pressed = GameState.is_touch_device
	_touch_check.toggled.connect(func(on: bool) -> void:
		GameState.set_touch_device(on)
		touch_toggle_changed.emit(on)
	)
	vbox.add_child(_touch_check)

	var btn_resume := _make_btn("LANJUTKAN PERMAINAN", Color(0.0, 0.45, 0.42), Color(0.0, 0.94, 0.78))
	btn_resume.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", 0.02)
		GameState.set_paused(false)
		resume_requested.emit()
	)
	vbox.add_child(btn_resume)

	var btn_menu := _make_btn("KEMBALI KE MENU UTAMA", Color(0.24, 0.09, 0.14), Color(1.0, 0.3, 0.42))
	btn_menu.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", 0.02)
		GameState.set_paused(false)
		BridgeManager.notify_request_main_menu()
		main_menu_requested.emit()
	)
	vbox.add_child(btn_menu)


func _make_btn(txt: String, bg: Color, border: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0, 48)
	b.add_theme_font_size_override("font_size", 17)
	for st in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg.lightened(0.14) if st == "hover" else bg
		sb.border_color = border
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(8)
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_color_override("font_color", Color(0.95, 0.99, 1.0))
	return b


func _on_pause_changed(paused: bool) -> void:
	_root.visible = paused
	if paused:
		_music_slider.value = GameState.music_volume
		_sfx_slider.value = GameState.sfx_volume
		_touch_check.set_pressed_no_signal(GameState.is_touch_device)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		GameState.toggle_pause()
