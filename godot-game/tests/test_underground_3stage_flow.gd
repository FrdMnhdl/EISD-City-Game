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
	game_state.call("start_new_session", "Sinta", "test-underground-v5")

	var cam := Camera2D.new()
	cam.set_script(load("res://scripts/core/camera_rig.gd"))
	var hud := CanvasLayer.new()
	hud.set_script(load("res://scripts/ui/hud_controller.gd"))
	var under := Node2D.new()
	under.set_script(load("res://scripts/levels/data_underground_level.gd"))
	under.call("setup", cam, hud, null, null)
	root.add_child(cam)
	root.add_child(hud)
	root.add_child(under)

	var completed_flag := [false]
	under.connect("area_completed", func() -> void: completed_flag[0] = true)

	await process_frame
	await process_frame

	# 1) Stage 1: Verify Runaway Data Train & track cargo exist!
	_assert_ok(is_instance_valid(under.get("_train_node")), "Stage 1 Runaway Data Train exists")
	_assert_ok((under.get("_moving_crates") as Array).size() == 3, "Stage 1 has 3 track cargo obstacles")
	_assert_ok(is_instance_valid(under.get("_right_shroud")), "Stage 2 right shroud hides Stage 3 before lift")
	_assert_ok(is_instance_valid(under.get("_leviathan")), "Stage 3 Data Leviathan exists in grand hall")
	_assert_ok((under.get("_server_rack_leds") as Array).size() == 6, "Stage 3 has 6 towering server racks")

	# Solve Q4 (MCP) -> Train diverts & stops, gate opens!
	score_mgr.call("record_correct", "under_q04", 100)
	under.call("_on_quiz_correct", "under_q04", "train_diverted")
	await create_timer(1.5).timeout
	_assert_ok(bool(under.get("_train_stopped")), "Stage 1 Runaway Train diverted & stopped cleanly")
	_assert_ok(not is_instance_valid(under.get("_corridor_gate_body")), "Stage 1 security gate unlocked")

	# 2) Stage 2: Verify preserved Elevator Q5 stabilizes & opens right door!
	score_mgr.call("record_correct", "under_q05", 100)
	under.call("_on_quiz_correct", "under_q05", "elevator_stabilized")
	await create_timer(0.8).timeout
	_assert_ok(bool(under.get("_elevator_stabilized")), "Stage 2 Elevator stabilized unchanged")
	_assert_ok(not is_instance_valid(under.get("_elevator_gate_body")), "Stage 2 right elevator gate unlocked")

	# 3) Stage 3: Data Leviathan wrong-answer reaction + Q6 correct dissolution & Vault open!
	var lev := under.get("_leviathan") as Node2D
	lev.set("is_active", true)
	under.call("_on_quiz_wrong", "under_q06", "B")
	await create_timer(0.25).timeout
	_assert_ok(not bool(lev.get("is_defeated")), "Data Leviathan remains active on wrong Q6 answer")

	score_mgr.call("record_correct", "under_q06", 100)
	under.call("_on_quiz_correct", "under_q06", "leviathan_dissolved")
	await create_timer(3.6).timeout
	_assert_ok(bool(lev.get("is_defeated")), "Data Leviathan defeated & dissolved into particles")
	_assert_ok(not lev.visible, "Data Leviathan completely vanished after dissolution")
	_assert_ok(not is_instance_valid(under.get("_vault_body")), "Giant System Core Vault Door opened")

	# Walk through exit trigger -> emits area_completed -> System Core loads cleanly!
	var player := under.get("_player") as Node2D
	under.call("_on_exit_entered", player)
	await process_frame
	_assert_ok(completed_flag[0], "Exiting Vault emits area_completed to enter System Core")
	_assert_ok(int(score_mgr.get("total_score")) == 300, "Score after Q4-Q6 == 300")

	# Verify System Core boots cleanly right after Data Underground!
	under.queue_free()
	await process_frame
	var core := Node2D.new()
	core.set_script(load("res://scripts/levels/system_core_level.gd"))
	core.call("setup", cam, hud, null, null)
	root.add_child(core)
	await process_frame
	_assert_ok(is_instance_valid(core.get("_boss")), "System Core boots cleanly after Data Underground")

	print("DATA UNDERGROUND 3-STAGE -> SYSTEM CORE TEST: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
