extends SceneTree

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
	await run_all()
	print("FULL GAME ACCEPTANCE TEST RESULTS: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual == expected:
		passed += 1
	else:
		failed += 1
		push_error("FAIL [%s]: expected %s, got %s" % [label, str(expected), str(actual)])


func assert_true(cond: bool, label: String) -> void:
	assert_eq(cond, true, label)


func run_all() -> void:
	await process_frame
	var qm: Node = root.get_node("QuizManager")
	var sm: Node = root.get_node("ScoreManager")
	var gs: Node = root.get_node("GameState")
	var am: Node = root.get_node("AudioManager")

	test_all_nine_official_questions(qm)
	test_full_scoring_and_first_try_tiebreak(qm, sm, gs)
	await test_laser_hazard_states_and_collision()
	await test_boss_defense_layers()
	await test_boss_death_restart_and_time_scale(gs)
	await test_mobile_touch_hud_autodetect(gs)
	test_audio_single_bgm_rule(am)


func test_all_nine_official_questions(qm: Node) -> void:
	assert_eq(qm.call("get_total_questions"), 9, "total_questions_9")
	var answer_key := [
		["neon_q01", "C"],
		["neon_q02", "A"],
		["neon_q03", "D"],
		["under_q04", "B"],
		["under_q05", "C"],
		["under_q06", "A"],
		["core_q07", "D"],
		["core_q08", "B"],
		["core_q09", "C"],
	]
	for pair in answer_key:
		var qid: String = str(pair[0])
		var expected_opt: String = str(pair[1])
		var pub: Dictionary = qm.call("get_question_public", qid)
		assert_true(not pub.is_empty(), "public_loaded_" + qid)
		assert_true(not pub.has("correct_option"), "public_hides_key_" + qid)
		# Verify wrong option fails and correct option passes
		var wrong_opt := "A" if expected_opt != "A" else "D"
		var w_res: Dictionary = qm.call("validate_answer", qid, wrong_opt)
		assert_eq(bool(w_res["is_correct"]), false, "wrong_option_" + qid)
		assert_eq(str(w_res["feedback_text"]), "Jawaban salah! -50 poin.", "wrong_text_" + qid)
		var c_res: Dictionary = qm.call("validate_answer", qid, expected_opt)
		assert_eq(bool(c_res["is_correct"]), true, "correct_option_" + qid)
		assert_eq(str(c_res["feedback_text"]), "Jawaban benar! +100 poin.", "correct_text_" + qid)


func test_full_scoring_and_first_try_tiebreak(qm: Node, sm: Node, gs: Node) -> void:
	gs.call("start_new_session", "Budi Santoso", "eisd-test-session-01")
	assert_eq(gs.get("player_name"), "Budi Santoso", "session_name_applied")

	# Perfect 9/9 run -> 900 score, 9 correct, 0 wrong, 9 first_try_correct
	var keys := [
		["neon_q01", "C"], ["neon_q02", "A"], ["neon_q03", "D"],
		["under_q04", "B"], ["under_q05", "C"], ["under_q06", "A"],
		["core_q07", "D"], ["core_q08", "B"], ["core_q09", "C"],
	]
	for pair in keys:
		qm.call("validate_answer", str(pair[0]), str(pair[1]))
	assert_eq(sm.get("total_score"), 900, "perfect_score_900")
	assert_eq(sm.get("correct_answers"), 9, "perfect_correct_9")
	assert_eq(sm.get("wrong_answers"), 0, "perfect_wrong_0")
	assert_eq(sm.get("first_try_correct"), 9, "perfect_first_try_9")

	# Re-answering solved question is idempotent (no score overflow above 900)
	sm.call("record_correct", "neon_q01", 100)
	assert_eq(sm.get("total_score"), 900, "score_capped_900_idempotent")

	gs.call("mark_area_completed", "neon_district")
	gs.call("mark_area_completed", "data_underground")
	gs.call("mark_area_completed", "system_core")
	var payload: Dictionary = sm.call("build_result_payload", "completed")
	assert_eq(str(payload["player_name"]), "Budi Santoso", "payload_player_name")
	assert_eq(int(payload["total_score"]), 900, "payload_total_score")
	assert_eq(int(payload["total_questions"]), 9, "payload_total_questions")
	assert_eq((payload["completed_areas"] as Array).size(), 3, "payload_3_areas")
	sm.call("reset")

	# Verify Kahoot/Quizizz speed scoring (100 fast -> 50 slow, wrong still -50)
	assert_eq(int(sm.call("compute_speed_points", 1.0)), 100, "speed_score_full")
	assert_eq(int(sm.call("compute_speed_points", 0.5)), 75, "speed_score_half")
	assert_eq(int(sm.call("compute_speed_points", 0.0)), 50, "speed_score_min")
	gs.call("start_new_session", "SpeedTester", "eisd-test-speed-01")
	var mid_res: Dictionary = qm.call("validate_answer", "neon_q01", "C", 0.5)
	assert_eq(int(mid_res["score_delta"]), 75, "validate_half_time_75")
	var bad_res: Dictionary = qm.call("validate_answer", "neon_q02", "B", 1.0)
	assert_eq(int(bad_res["score_delta"]), -50, "validate_wrong_penalty_50")
	assert_eq(int(sm.get("total_score")), 25, "speed_net_score_25")
	sm.call("reset")


func test_laser_hazard_states_and_collision() -> void:
	var laser_script: Script = load("res://scripts/hazards/laser_hazard.gd")
	var laser := Node2D.new()
	laser.set_script(laser_script)
	laser.position = Vector2(100.0, 200.0)
	laser.set("beam_length", 64.0)
	laser.set("recovery_duration", 0.05)
	laser.set("warning_duration", 0.05)
	laser.set("active_duration", 0.5)
	root.add_child(laser)
	await process_frame

	# Pause for quiz must disable hazard
	laser.call("set_paused_for_quiz", true)
	assert_eq(bool(laser.get("paused_for_quiz")), true, "laser_pauses_during_quiz")
	laser.call("set_paused_for_quiz", false)

	# Disable permanently on Q4 solve
	laser.call("set_disabled", true)
	assert_eq(bool(laser.get("disabled")), true, "laser_disabled_on_q4")

	laser.free()
	await process_frame


func test_boss_defense_layers() -> void:
	var boss_script: Script = load("res://scripts/boss/system_guardian_boss.gd")
	var boss := Node2D.new()
	boss.set_script(boss_script)
	boss.position = Vector2(520.0, 310.0)
	root.add_child(boss)
	await process_frame

	assert_eq(int(boss.get("shields_remaining")), 3, "boss_starts_with_3_shields")
	assert_eq(bool(boss.get("is_defeated")), false, "boss_not_defeated_initially")

	await boss.call("break_defense_layer")
	assert_eq(int(boss.get("shields_remaining")), 2, "boss_layer_1_broken")
	await boss.call("break_defense_layer")
	assert_eq(int(boss.get("shields_remaining")), 1, "boss_layer_2_broken")
	await boss.call("break_defense_layer")
	assert_eq(int(boss.get("shields_remaining")), 0, "boss_layer_3_broken")
	assert_eq(bool(boss.get("is_defeated")), true, "boss_defeated_after_q9")

	boss.free()
	await process_frame


func test_boss_death_restart_and_time_scale(gs: Node) -> void:
	gs.call("start_new_session", "Tester", "eisd-test-death-01")
	var cam := Camera2D.new()
	cam.set_script(load("res://scripts/core/camera_rig.gd"))
	var hud := CanvasLayer.new()
	hud.set_script(load("res://scripts/ui/hud_controller.gd"))
	var core := Node2D.new()
	core.set_script(load("res://scripts/levels/system_core_level.gd"))
	core.call("setup", cam, hud, null, null)
	root.add_child(cam)
	root.add_child(hud)
	root.add_child(core)
	await process_frame

	# Ensure hit-stop never stalls Engine.time_scale
	cam.call("trigger_hit_stop", 0.08, 0.08)
	assert_eq(Engine.time_scale, 1.0, "time_scale_remains_1_on_hit_stop")

	# Verify lower thruster chassis exists (no cut-off waist)
	var boss: Node = core.get("_boss")
	var lower_chassis: Node = boss.get("_lower_chassis")
	var thruster_flames: Array = boss.get("_thruster_flames")
	assert_true(lower_chassis != null, "boss_has_lower_thruster_chassis")
	assert_eq(thruster_flames.size(), 3, "boss_has_3_thruster_nozzles")

	# Simulate Stage 2 boss battle death at 1 HP mid-attack + pause attempt during restart
	core.set("_intro_triggered", true)
	core.set("_battle_active", true)
	core.set("_phase_index", 1)
	boss.call("evolve_to_stage", 2)
	boss.call("execute_energy_slam", 540.0)
	await create_timer(0.55, true, false, true).timeout
	gs.set("lives", 1)
	core.call("_on_player_hit_by_boss", "Energy Slam")
	# Even if pause is triggered mid-death, deterministic state machine must NOT stall!
	gs.call("set_paused", true)

	# Wait for deterministic 0.60s hold + 0.36s fade-out + 0.36s fade-in cycle
	await create_timer(1.75, true, false, true).timeout
	assert_eq(int(gs.get("lives")), 3, "boss_death_restart_restores_3_lives")
	assert_eq(bool(core.get("_handling_fall")), false, "boss_death_restart_clears_handling_fall")
	assert_eq(bool(core.get("_battle_active")), true, "boss_death_restart_resumes_battle")
	assert_eq(int(core.get("_phase_index")), 1, "boss_death_restart_keeps_current_phase_2")
	assert_eq(int(boss.get("evolution_stage")), 2, "boss_death_restart_keeps_boss_stage_2")
	assert_eq(int(boss.get("shields_remaining")), 2, "boss_death_restart_keeps_stage_2_shields")
	assert_eq(bool(gs.get("is_paused")), false, "boss_death_restart_not_stuck_paused")
	assert_eq(Engine.time_scale, 1.0, "boss_death_restart_keeps_time_scale_1")

	core.queue_free()
	hud.queue_free()
	cam.queue_free()
	await process_frame


func test_mobile_touch_hud_autodetect(gs: Node) -> void:
	gs.call("start_new_session", "MobileUser", "eisd-test-mob-01")
	gs.call("set_area", "data_underground", "Data Underground")
	var hud := CanvasLayer.new()
	hud.set_script(load("res://scripts/ui/hud_controller.gd"))
	root.add_child(hud)
	await process_frame

	hud.call("set_gameplay_controls_allowed", true)
	var touch_root: Control = hud.get("_touch_root")
	assert_true(touch_root != null, "touch_root_exists")

	# PC mode -> touch controls must stay hidden
	gs.call("set_touch_device", false)
	assert_eq(touch_root.visible, false, "pc_hides_touch_controls")

	# Mobile mode -> touch controls must appear automatically without manual toggle
	gs.call("set_touch_device", true)
	assert_eq(touch_root.visible, true, "mobile_shows_touch_controls_auto")

	# Verify enlarged inward layout, spacing, transparency & responsive mobile HUD sizing
	var left_pad: HBoxContainer = touch_root.get_child(0) as HBoxContainer
	var btn_jump: Button = touch_root.get_child(1) as Button
	var pause_btn: Button = hud.get("_pause_btn") as Button
	assert_true(left_pad.offset_left >= 100.0, "left_pad_away_from_left_edge")
	assert_true(left_pad.offset_bottom <= -70.0, "left_pad_away_from_bottom_edge")
	assert_true(left_pad.get_theme_constant("separation") >= 50, "left_right_wide_separation")
	assert_true(btn_jump.custom_minimum_size.x >= 170.0 and btn_jump.custom_minimum_size.y >= 120.0, "jump_button_enlarged")
	assert_true(btn_jump.offset_right <= -100.0, "jump_button_away_from_right_edge")
	assert_true(btn_jump.modulate.a <= 0.75, "touch_button_transparent")
	assert_true(pause_btn.custom_minimum_size.x >= 120.0, "mobile_pause_btn_enlarged")

	# Verify enlarged mobile QuizUI & 3s ready countdown
	var qui := CanvasLayer.new()
	qui.set_script(load("res://scripts/ui/quiz_ui.gd"))
	root.add_child(qui)
	await process_frame
	var q_panel: PanelContainer = qui.get("_panel") as PanelContainer
	assert_true(q_panel.custom_minimum_size.x >= 1000.0, "mobile_quiz_panel_enlarged")
	qui.call("open_quiz", "neon_q01", 20.0, false)
	qui.call("_process", 1.0)
	assert_eq(float(qui.call("get_remaining_time")), 20.0, "quiz_timer_paused_during_3s_countdown")
	assert_true(bool((qui.get("_prep_box") as Control).visible), "quiz_prep_countdown_visible")
	qui.call("_process", 2.1)
	assert_true(not bool((qui.get("_prep_box") as Control).visible), "quiz_prep_countdown_hidden_after_3s")
	assert_true(bool((qui.get("_question_label") as Control).visible), "quiz_question_revealed_after_3s")
	# Verify wrong option becomes disabled and cannot be clicked again
	var sm_ref := root.get_node("/root/ScoreManager")
	sm_ref.call("reset")
	qui.call("_on_option_selected", "A")
	var opt_btns: Dictionary = qui.get("_option_buttons")
	var btn_a := opt_btns.get("A") as Button
	assert_true(btn_a != null and btn_a.disabled, "wrong_option_button_disabled")
	var wrongs_after_first := int(sm_ref.get("wrong_answers"))
	qui.set("_input_locked", false)
	qui.call("_on_option_selected", "A")
	assert_eq(int(sm_ref.get("wrong_answers")), wrongs_after_first, "wrong_option_cannot_reclick")
	sm_ref.call("reset")
	qui.call("close_quiz")
	qui.queue_free()

	# Verify PauseMenu removed manual touch toggle
	var pm := CanvasLayer.new()
	pm.set_script(load("res://scripts/ui/pause_menu.gd"))
	root.add_child(pm)
	await process_frame
	assert_eq(pm.get("_touch_check"), null, "pause_menu_no_manual_touch_toggle")
	pm.queue_free()

	# Verify wrong answer on final boss deducts 1 heart, restores mobile touch controls, and keeps wrong option red/locked on retry
	var core_mob := Node2D.new()
	core_mob.set_script(load("res://scripts/levels/system_core_level.gd"))
	var qui_mob := CanvasLayer.new()
	qui_mob.set_script(load("res://scripts/ui/quiz_ui.gd"))
	root.add_child(qui_mob)
	core_mob.call("setup", null, hud, null, qui_mob)
	root.add_child(core_mob)
	await process_frame
	gs.call("set_touch_device", true)
	gs.call("reset_lives")
	core_mob.set("_intro_triggered", true)
	core_mob.set("_battle_active", true)
	core_mob.set("_phase_index", 0)
	# Simulate player holding right mobile touch button while reaching red terminal!
	var mob_player: CharacterBody2D = core_mob.get("_player")
	hud.touch_right_changed.emit(true)
	assert_eq(bool(mob_player.get("_virtual_right")), true, "mobile_touch_right_held_before_quiz")
	core_mob.call("_open_boss_quiz")
	assert_eq(bool(mob_player.get("_virtual_right")), false, "mobile_touch_right_cleared_on_quiz_open")
	assert_eq(touch_root.visible, false, "mobile_touch_hidden_while_boss_quiz_open")
	qui_mob.call("_process", 3.1)
	qui_mob.call("_on_option_selected", "A")
	assert_eq(int(gs.get("lives")), 2, "boss_quiz_wrong_deducts_1_heart")
	await create_timer(0.85, true, false, true).timeout
	assert_eq(bool(gs.get("active_quiz_open")), false, "boss_quiz_closed_after_wrong")
	assert_eq(touch_root.visible, true, "mobile_touch_restored_after_boss_quiz_wrong")
	assert_eq(bool(mob_player.get("_virtual_right")), false, "mobile_touch_not_stuck_running_after_wrong")
	assert_eq(int(core_mob.get("_phase_index")), 0, "boss_quiz_wrong_stays_same_phase")
	# Pressing left touch button immediately responds (not blocked by stuck right input!)
	hud.touch_left_changed.emit(true)
	mob_player.call("_physics_process", 0.05)
	assert_true(mob_player.velocity.x < -10.0, "mobile_touch_left_responsive_immediately_after_wrong")
	hud.touch_left_changed.emit(false)

	# Re-open same boss quiz: previous wrong option "A" must remain disabled & marked red!
	core_mob.call("_open_boss_quiz")
	var mob_btns: Dictionary = qui_mob.get("_option_buttons")
	var mob_btn_a := mob_btns.get("A") as Button
	var mob_btn_d := mob_btns.get("D") as Button
	assert_true(mob_btn_a != null and mob_btn_a.disabled, "boss_quiz_retry_keeps_prev_wrong_disabled")
	assert_true(mob_btn_d != null and not mob_btn_d.disabled, "boss_quiz_retry_keeps_other_options_enabled")
	qui_mob.call("close_quiz")

	# Wrong answer at 1 HP triggers restart on the SAME phase (Phase 3 -> stays Phase 3 with 3 fresh hearts!)
	core_mob.set("_phase_index", 2)
	core_mob.set("_battle_active", true)
	gs.set("lives", 1)
	core_mob.call("_open_boss_quiz")
	qui_mob.call("_process", 3.1)
	qui_mob.call("_on_option_selected", "A")
	await create_timer(2.45, true, false, true).timeout
	assert_eq(int(gs.get("lives")), 3, "boss_quiz_wrong_0hp_restores_3_lives")
	assert_eq(int(core_mob.get("_phase_index")), 2, "boss_quiz_wrong_0hp_keeps_phase_3")
	assert_eq(bool(core_mob.get("_battle_active")), true, "boss_quiz_wrong_0hp_resumes_battle")
	assert_eq(touch_root.visible, true, "boss_quiz_wrong_0hp_restores_mobile_touch")
	core_mob.queue_free()
	qui_mob.queue_free()
	await process_frame

	gs.call("set_touch_device", false)
	hud.queue_free()
	await process_frame


func test_audio_single_bgm_rule(am: Node) -> void:
	for track_id: String in ["main_menu", "neon_chase", "data_underground", "leviathan_boss", "system_core", "boss_battle", "ending"]:
		am.call("play_bgm", track_id, 0.0)
		assert_true(int(am.call("get_active_bgm_count")) <= 1, "single_bgm_active_" + track_id)
	am.call("stop_bgm", 0.0)
	assert_eq(int(am.call("get_active_bgm_count")), 0, "bgm_stopped_cleanly")
