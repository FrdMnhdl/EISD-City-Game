extends Node

const OUT_DIR := "C:/Users/Farid Munadhil/.gemini/antigravity/brain/3855b340-dfd8-4e01-a2a0-035ccff59ce4/scratch/qa_shots_v2"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	call_deferred("_run_captures")


func _snap(filename: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_DIR + "/" + filename)
	print("CAPTURED V2: ", filename)


func _run_captures() -> void:
	GameState.start_new_session("Farid", "qa-v2-session")
	var main_scene := load("res://scenes/main.tscn") as PackedScene
	var main := main_scene.instantiate()
	get_tree().root.add_child(main)

	# 1. Opening Cinematic (100% fullscreen + sleek new HUD + white-haired elderly Professor!)
	await get_tree().create_timer(2.2).timeout
	await _snap("01_opening_v2.png")

	# 2. Neon District Chase (smooth road + young hero + Corrupted Hound + NO frozen gate!)
	main.call("_load_neon_district")
	await get_tree().create_timer(2.2).timeout
	await _snap("02_neon_chase_v2.png")

	# 3. Data Underground: Elevator + Security Gate (real pixel-art structures, ZERO ugly world text!)
	main.call("_load_data_underground")
	await get_tree().create_timer(0.8).timeout
	var dlg: Node = main.get_node("DialogueUI")
	dlg.call("_finish_dialogue")
	var under: Node = main.get_node("LevelContainer").get_child(0)
	var p: Node2D = under.get("_player") as Node2D
	if p:
		p.position = Vector2(970.0, 304.0)
	await get_tree().create_timer(0.9).timeout
	await _snap("03_underground_elevator_gate_v2.png")

	# 4. Data Underground: Power Routing Cables -> Conduits -> Giant Vault Blast Door
	if p:
		p.position = Vector2(1660.0, 304.0)
	await get_tree().create_timer(0.9).timeout
	await _snap("04_underground_power_vault_v2.png")

	# 5. System Core: NEW Colossal Front-Facing Articulated Titan Boss + Suspended Bridge Arena!
	main.call("_load_system_core")
	await get_tree().create_timer(0.9).timeout
	dlg.call("_finish_dialogue")
	await get_tree().create_timer(1.5).timeout
	await _snap("05_titan_boss_v2.png")

	print("ALL 5 V2 VISUAL QA CAPTURES COMPLETE")
	get_tree().quit(0)
