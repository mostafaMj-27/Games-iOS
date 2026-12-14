extends Node

const SAVE_PATH := "user://malaf_sifr_save.json"
const TOTAL_MISSIONS := 12

var unlocked_mission: int = 1
var current_mission: int = 1
var best_ranks: Dictionary = {}
var story_choices: Dictionary = {}

var sensitivity: float = 1.0
var master_volume: float = 0.85
var quality_high: bool = false

const COL_BG := Color(0.035, 0.047, 0.068, 0.96)
const COL_PANEL := Color(0.06, 0.082, 0.115, 0.92)
const COL_CYAN := Color(0.18, 0.78, 0.88, 1.0)
const COL_AMBER := Color(0.95, 0.68, 0.22, 1.0)
const COL_RED := Color(0.92, 0.24, 0.24, 1.0)
const COL_GREEN := Color(0.24, 0.84, 0.48, 1.0)
const COL_TEXT := Color(0.92, 0.95, 0.98, 1.0)
const COL_MUTED := Color(0.62, 0.69, 0.78, 1.0)

func _ready() -> void:
	load_save()

func load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var txt := FileAccess.get_file_as_string(SAVE_PATH)
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	unlocked_mission = clampi(int(parsed.get("unlocked_mission", 1)), 1, TOTAL_MISSIONS)
	best_ranks = parsed.get("best_ranks", {})
	story_choices = parsed.get("story_choices", {})
	sensitivity = clampf(float(parsed.get("sensitivity", 1.0)), 0.4, 2.2)
	master_volume = clampf(float(parsed.get("master_volume", 0.85)), 0.0, 1.0)
	quality_high = bool(parsed.get("quality_high", false))

func save_game() -> void:
	var payload := {
		"unlocked_mission": unlocked_mission,
		"best_ranks": best_ranks,
		"story_choices": story_choices,
		"sensitivity": sensitivity,
		"master_volume": master_volume,
		"quality_high": quality_high,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(payload, "\t"))
		f.close()

func record_mission_complete(mission_id: int, rank: String) -> void:
	var key := str(mission_id)
	var order := {"مكشوف": 1, "محترف": 2, "شبح": 3}
	var prev_rank: String = str(best_ranks.get(key, ""))
	if order.get(rank, 0) >= order.get(prev_rank, 0):
		best_ranks[key] = rank
	if mission_id >= unlocked_mission and mission_id < TOTAL_MISSIONS:
		unlocked_mission = mission_id + 1
	save_game()

func unlock_all_missions() -> void:
	unlocked_mission = TOTAL_MISSIONS
	save_game()
