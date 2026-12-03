extends SceneTree

var passed: int = 0
var failed: int = 0


func _assert_ok(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("FAIL: " + msg)


func _initialize() -> void:
	await process_frame
	var game_state := root.get_node("GameState")
	var score_mgr := root.get_node("ScoreManager")
	game_state.call("start_new_session", "Budi", "test-3act-neon")

	var cam := Camera2D.new()
	cam.set_script(load("res://scripts/core/camera_rig.gd"))
	var hud := CanvasLayer.new()
	hud.set_script(load("res://scripts/ui/hud_controller.gd"))
	var neon := Node2D.new()
	neon.set_script(load("res://scripts/levels/neon_district_level.gd"))
	neon.call("setup", cam, hud, null, null)
	root.add_child(cam)
	root.add_child(hud)
	root.add_child(neon)

	var completed_flag := [false]
	neon.connect("area_completed", func() -> void: completed_flag[0] = true)

	await process_frame
	await process_frame

	# Verify Act 1 starts with 3 lives and Hound chase
	_assert_ok(int(game_state.get("lives")) == 3, "Initial lives == 3")
	_assert_ok(int(neon.get("_current_act")) == 1, "Neon starts at Act 1 (Hound Chase)")
	_assert_ok(is_instance_valid(neon.get("_hound")), "Hound exists in Act 1")

	# Trigger Q1 correct -> Building crushes Hound -> transitions into Act 2 Broken Bridge!
	score_mgr.call("record_correct", "neon_q01", 100)
	neon.call("_on_quiz_correct", "neon_q01", "city_gate_unlock")

	var t := 0.0
	while int(neon.get("_current_act")) == 1 and t < 4.5:
		await process_frame
		t += 0.016

	_assert_ok(int(neon.get("_current_act")) == 2, "Transitioned cleanly to Act 2 (Broken Bridge)")
	_assert_ok(neon.get("_act1_root") == null, "Act 1 street world cleaned up (Hound never returns)")
	_assert_ok(is_instance_valid(neon.get("_explore_root")), "Act 2 & 3 Bridge + Control Center world spawned")
	_assert_ok(is_instance_valid(neon.get("_moving_platform")), "Moving bridge platform exists")
	_assert_ok((neon.get("_collapsing_slabs") as Array).size() == 2, "2 collapsing slabs exist")
	_assert_ok((neon.get("_electric_cables") as Array).size() == 2, "2 electric cables exist")
	_assert_ok((neon.get("_repair_bridge_segments") as Array).size() == 3, "3 repairable bridge segments exist")

	# Verify 3-lives damage + loss works cleanly
	var died1: bool = bool(game_state.call("lose_life", 1))
	_assert_ok(not died1 and int(game_state.get("lives")) == 2, "1 hit reduces lives 3 -> 2")
	game_state.call("reset_lives")
	_assert_ok(int(game_state.get("lives")) == 3, "reset_lives restores to 3")

	# Trigger Q2 correct -> Broken bridge repairs itself!
	score_mgr.call("record_correct", "neon_q02", 100)
	neon.call("_on_quiz_correct", "neon_q02", "bridge_restore")
	await create_timer(1.1).timeout
	_assert_ok(bool(neon.get("_act2_solved")), "Act 2 solved & bridge segments restored")
	var segs: Array = neon.get("_repair_bridge_segments") as Array
	var first_col := (segs[0] as Dictionary)["col"] as CollisionShape2D
	_assert_ok(not first_col.disabled, "Restored energy bridge collision enabled")

	# Trigger Q3 correct -> Steel door opens -> Player enters elevator -> Descends -> area_completed!
	score_mgr.call("record_correct", "neon_q03", 100)
	neon.call("_on_quiz_correct", "neon_q03", "control_door_open")
	await create_timer(3.8).timeout
	_assert_ok(completed_flag[0], "Act 3 door opened, elevator descended, and area_completed emitted")

	# Verify Data Underground boots cleanly with sealed right shroud & lift doors!
	neon.queue_free()
	await process_frame
	var under := Node2D.new()
	under.set_script(load("res://scripts/levels/data_underground_level.gd"))
	under.call("setup", cam, hud, null, null)
	root.add_child(under)
	await process_frame
	_assert_ok(is_instance_valid(under.get("_right_shroud")), "Data Underground hides right section behind shroud")
	_assert_ok(is_instance_valid(under.get("_elev_door_left")), "Data Underground has closing left elevator door")
	_assert_ok(is_instance_valid(under.get("_elev_door_right")), "Data Underground has sealed right elevator door")
	_assert_ok(int(score_mgr.get("total_score")) == 300, "Total score after Q1-Q3 == 300")

	print("NEON 3-ACT + UNDERGROUND FLOW TEST: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
