extends Node

const QUIZ_DATA_PATH := "res://data/quiz_questions.json"

var _questions_by_id: Dictionary = {}
var _ordered_questions: Array[Dictionary] = []
var _is_loaded: bool = false


func _ready() -> void:
	load_quiz_data()


func load_quiz_data() -> bool:
	_questions_by_id.clear()
	_ordered_questions.clear()
	if not FileAccess.file_exists(QUIZ_DATA_PATH):
		push_error("QuizManager: file data kuis tidak ditemukan: %s" % QUIZ_DATA_PATH)
		return false
	var raw_text := FileAccess.get_file_as_string(QUIZ_DATA_PATH)
	var parsed: Variant = JSON.parse_string(raw_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("QuizManager: format JSON kuis tidak valid")
		return false
	var root_dict: Dictionary = parsed
	var raw_questions: Variant = root_dict.get("questions", [])
	if typeof(raw_questions) != TYPE_ARRAY:
		push_error("QuizManager: daftar soal tidak valid")
		return false
	for item in raw_questions:
		if typeof(item) == TYPE_DICTIONARY:
			var q: Dictionary = item
			var qid: String = str(q.get("id", ""))
			if not qid.is_empty():
				_questions_by_id[qid] = q
				_ordered_questions.append(q)
	_is_loaded = _ordered_questions.size() == 9
	if not _is_loaded:
		push_error("QuizManager: jumlah soal harus tepat 9, ditemukan %d" % _ordered_questions.size())
	return _is_loaded


func get_total_questions() -> int:
	return _ordered_questions.size()


func get_question_public(question_id: String) -> Dictionary:
	if not _is_loaded:
		load_quiz_data()
	if not _questions_by_id.has(question_id):
		push_error("QuizManager: ID soal tidak ditemukan: %s" % question_id)
		return {}
	var q: Dictionary = _questions_by_id[question_id]
	var public_options: Array[Dictionary] = []
	for opt in q.get("options", []):
		if typeof(opt) == TYPE_DICTIONARY:
			var od: Dictionary = opt
			public_options.append({
				"id": str(od.get("id", "")),
				"text": str(od.get("text", "")),
			})
	# Sengaja tidak menyertakan correct_option agar UI publik tidak pernah memiliki kunci jawaban.
	return {
		"id": str(q.get("id", "")),
		"order": int(q.get("order", 0)),
		"area": str(q.get("area", "")),
		"area_label": str(q.get("area_label", "")),
		"question": str(q.get("question", "")),
		"options": public_options,
		"score_correct": int(q.get("score_correct", 100)),
		"score_wrong": int(q.get("score_wrong", -50)),
		"consequence_key": str(q.get("consequence_key", "")),
	}


func get_questions_for_area(area_id: String) -> Array[String]:
	if not _is_loaded:
		load_quiz_data()
	var ids: Array[String] = []
	for q in _ordered_questions:
		if str(q.get("area", "")) == area_id:
			ids.append(str(q.get("id", "")))
	return ids


func validate_answer(question_id: String, selected_option_id: String, speed_ratio: float = 1.0) -> Dictionary:
	if not _is_loaded:
		load_quiz_data()
	if not _questions_by_id.has(question_id):
		return {
			"valid": false,
			"is_correct": false,
			"score_delta": 0,
			"new_score": ScoreManager.total_score,
			"consequence_key": "",
			"feedback_text": "",
		}
	var q: Dictionary = _questions_by_id[question_id]
	var expected: String = str(q.get("correct_option", "")).strip_edges().to_upper()
	var chosen: String = selected_option_id.strip_edges().to_upper()
	var is_correct := chosen == expected
	if is_correct:
		var max_pts := int(q.get("score_correct", ScoreManager.SCORE_CORRECT))
		var pts := ScoreManager.compute_speed_points(speed_ratio, max_pts)
		var actual := ScoreManager.record_correct(question_id, pts)
		var fb := ("Jawaban benar! +%d poin." % actual) if actual > 0 else "Jawaban benar! Lapisan sistem ditembus."
		return {
			"valid": true,
			"is_correct": true,
			"score_delta": actual,
			"new_score": ScoreManager.total_score,
			"consequence_key": str(q.get("consequence_key", "")),
			"feedback_text": fb,
		}
	else:
		var pen := int(q.get("score_wrong", ScoreManager.SCORE_WRONG))
		ScoreManager.record_wrong(question_id, pen)
		return {
			"valid": true,
			"is_correct": false,
			"score_delta": pen,
			"new_score": ScoreManager.total_score,
			"consequence_key": "",
			"feedback_text": "Jawaban salah! %d poin." % pen,
		}
