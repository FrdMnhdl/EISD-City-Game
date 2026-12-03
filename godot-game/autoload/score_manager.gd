extends Node

signal score_changed(new_score: int, delta: int)
signal stats_updated()

const SCORE_CORRECT := 100
const SCORE_MIN_CORRECT := 50
const SCORE_WRONG := -50
const MIN_SCORE := 0
const MAX_SCORE := 900
const TOTAL_QUESTIONS := 9


func compute_speed_points(speed_ratio: float, max_points: int = SCORE_CORRECT) -> int:
	var r := clampf(speed_ratio, 0.0, 1.0)
	var min_pts := mini(SCORE_MIN_CORRECT, max_points)
	return clampi(roundi(float(min_pts) + float(max_points - min_pts) * r), min_pts, max_points)

var total_score: int = 0
var correct_answers: int = 0
var wrong_answers: int = 0
var first_try_correct: int = 0
var _records: Dictionary = {}


func reset() -> void:
	total_score = 0
	correct_answers = 0
	wrong_answers = 0
	first_try_correct = 0
	_records.clear()
	score_changed.emit(total_score, 0)
	stats_updated.emit()


func _ensure_record(question_id: String) -> Dictionary:
	if not _records.has(question_id):
		_records[question_id] = {
			"solved": false,
			"wrong_count": 0,
			"timed_out": false,
			"first_try": false,
		}
	return _records[question_id] as Dictionary


func is_question_solved(question_id: String) -> bool:
	if not _records.has(question_id):
		return false
	var rec: Dictionary = _records[question_id]
	return bool(rec.get("solved", false))


func record_correct(question_id: String, points: int = SCORE_CORRECT) -> int:
	var rec := _ensure_record(question_id)
	if bool(rec["solved"]):
		return 0
	rec["solved"] = true
	var is_first := int(rec["wrong_count"]) == 0 and not bool(rec["timed_out"])
	rec["first_try"] = is_first
	correct_answers += 1
	if is_first:
		first_try_correct += 1
	var before := total_score
	total_score = clampi(total_score + points, MIN_SCORE, MAX_SCORE)
	var actual_delta := total_score - before
	score_changed.emit(total_score, actual_delta)
	stats_updated.emit()
	BridgeManager.notify_score_updated(total_score, correct_answers, wrong_answers, first_try_correct)
	return actual_delta


func record_wrong(question_id: String, penalty: int = SCORE_WRONG) -> int:
	var rec := _ensure_record(question_id)
	if bool(rec["solved"]):
		return 0
	rec["wrong_count"] = int(rec["wrong_count"]) + 1
	wrong_answers += 1
	var before := total_score
	total_score = clampi(total_score + penalty, MIN_SCORE, MAX_SCORE)
	var actual_delta := total_score - before
	score_changed.emit(total_score, actual_delta)
	stats_updated.emit()
	BridgeManager.notify_score_updated(total_score, correct_answers, wrong_answers, first_try_correct)
	return actual_delta


func record_timeout(question_id: String) -> void:
	var rec := _ensure_record(question_id)
	if not bool(rec["solved"]):
		rec["timed_out"] = true


func build_result_payload(completion_status: String = "completed") -> Dictionary:
	return {
		"session_id": GameState.session_id,
		"player_name": GameState.player_name,
		"total_score": total_score,
		"correct_answers": correct_answers,
		"wrong_answers": wrong_answers,
		"first_try_correct": first_try_correct,
		"total_questions": TOTAL_QUESTIONS,
		"completed_areas": GameState.completed_areas.duplicate(),
		"duration_seconds": GameState.get_duration_seconds(),
		"completion_status": completion_status,
	}
