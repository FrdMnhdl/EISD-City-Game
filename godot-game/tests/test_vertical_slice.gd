extends SceneTree

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
	await run_all()
	print("VERTICAL SLICE TEST RESULTS: %d passed, %d failed" % [passed, failed])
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
	test_quiz_data(qm)
	test_scoring_rules(qm, sm)
	test_player_name_formatting(gs)
	await test_player_physics()
	test_audio_buses()


func test_quiz_data(qm: Node) -> void:
	assert_eq(qm.call("get_total_questions"), 9, "exact_9_questions")
	var expected_keys := {
		"neon_q01": "C",
		"neon_q02": "A",
		"neon_q03": "D",
		"under_q04": "B",
		"under_q05": "C",
		"under_q06": "A",
		"core_q07": "D",
		"core_q08": "B",
		"core_q09": "C",
	}
	for qid: String in expected_keys.keys():
		var pub: Dictionary = qm.call("get_question_public", qid)
		assert_true(not pub.is_empty(), "question_exists_" + qid)
		assert_true(not pub.has("correct_option"), "no_answer_leak_" + qid)
		var opts: Array = pub.get("options", [])
		assert_eq(opts.size(), 4, "four_options_" + qid)

	var q1: Dictionary = qm.call("get_question_public", "neon_q01")
	assert_eq(str(q1["question"]), "Apa maksud judul acara \"Code in Context\"?", "exact_q1_wording")
	var q9: Dictionary = qm.call("get_question_public", "core_q09")
	assert_eq(
		str(q9["question"]),
		"Setelah menjalankan fitur penyimpanan, aplikasi menampilkan notifikasi \"Data berhasil disimpan\". Bagaimana cara memastikan operasi tersebut benar-benar berhasil?",
		"exact_q9_wording"
	)


func test_scoring_rules(qm: Node, sm: Node) -> void:
	sm.call("reset")
	assert_eq(sm.get("total_score"), 0, "score_starts_at_0")

	var r_wrong: Dictionary = qm.call("validate_answer", "neon_q01", "A")
	assert_eq(bool(r_wrong["is_correct"]), false, "q1_wrong_detected")
	assert_eq(sm.get("total_score"), 0, "score_clamped_min_0")
	assert_eq(sm.get("wrong_answers"), 1, "wrong_count_1")
	assert_eq(str(r_wrong["feedback_text"]), "Jawaban salah! -50 poin.", "wrong_feedback_indonesian_no_hint")

	var r_ok: Dictionary = qm.call("validate_answer", "neon_q01", "C")
	assert_eq(bool(r_ok["is_correct"]), true, "q1_correct_detected")
	assert_eq(sm.get("total_score"), 100, "score_plus_100")
	assert_eq(sm.get("correct_answers"), 1, "correct_count_1")
	assert_eq(sm.get("first_try_correct"), 0, "not_first_try_after_wrong")

	var r_ok2: Dictionary = qm.call("validate_answer", "neon_q02", "A")
	assert_eq(bool(r_ok2["is_correct"]), true, "q2_correct")
	assert_eq(sm.get("total_score"), 200, "score_200")
	assert_eq(sm.get("first_try_correct"), 1, "first_try_1")

	qm.call("validate_answer", "neon_q03", "C")
	assert_eq(sm.get("total_score"), 150, "score_minus_50")
	sm.call("reset")


func test_player_name_formatting(gs: Node) -> void:
	gs.call("set_player_name", "  Farid Munadhil!@#  ")
	assert_eq(gs.get("player_name"), "Farid Munadhil", "sanitized_player_name")
	var formatted: String = gs.call("format_dialogue", "{player_name}, kau bisa mendengarku?")
	assert_eq(formatted, "Farid Munadhil, kau bisa mendengarku?", "dynamic_dialogue_name")
	gs.call("set_player_name", "X")
	assert_eq(gs.get("player_name"), "Peserta", "short_name_fallback")


func test_player_physics() -> void:
	var floor_body := StaticBody2D.new()
	floor_body.collision_layer = 2
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(800.0, 32.0)
	col.shape = sh
	col.position = Vector2(0.0, 16.0)
	floor_body.add_child(col)
	root.add_child(floor_body)

	var p_scene: PackedScene = load("res://scenes/characters/player.tscn")
	assert_true(p_scene != null, "player_scene_loaded")
	var player: CharacterBody2D = p_scene.instantiate() as CharacterBody2D
	assert_true(player != null, "player_instantiated")
	player.position = Vector2(0.0, -40.0)
	root.add_child(player)

	for _i in 35:
		await physics_frame
	assert_true(player.is_on_floor(), "player_landed_on_floor")

	var start_y := player.position.y
	player.call("set_virtual_jump", true)
	await physics_frame
	player.call("set_virtual_jump", false)
	var min_y := start_y
	for _i in 25:
		await physics_frame
		min_y = minf(min_y, player.position.y)
	assert_true(min_y < start_y - 20.0, "player_jumped_upward")

	var start_x := player.position.x
	player.call("set_virtual_right", true)
	for _i in 20:
		await physics_frame
	player.call("set_virtual_right", false)
	assert_true(player.position.x > start_x + 25.0, "player_moved_right")

	player.free()
	floor_body.free()
	await process_frame


func test_audio_buses() -> void:
	for b: StringName in [&"Master", &"MusicDuck", &"Music", &"SFX", &"UI"]:
		assert_true(AudioServer.get_bus_index(b) != -1, "audio_bus_exists_" + str(b))
