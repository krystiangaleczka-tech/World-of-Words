extends GutTest

const WEEKLY: int = 1
const HELD: int = 2


func _state() -> Dictionary:
	return SaveSchema.TEMPLATE["daily"].duplicate(true)


func _play(state: Dictionary, key: String) -> Dictionary:
	return DailyRules.complete(DailyRules.visit(state, key, WEEKLY, HELD), key)


func test_day_key_follows_the_device_offset() -> void:
	# 2026-12-24 23:30 UTC is already Christmas in Warsaw and still the 24th in New York.
	var late: int = 1798155000
	assert_eq(DailyRules.day_key(late, 0), "2026-12-24")
	assert_eq(DailyRules.day_key(late, 60), "2026-12-25")
	assert_eq(DailyRules.day_key(late, -300), "2026-12-24")


func test_calendar_arithmetic() -> void:
	assert_eq(DailyRules.key_for_number(DailyRules.day_number("2028-02-29")), "2028-02-29")
	assert_eq(DailyRules.day_number("2026-02-30"), -1)
	assert_eq(DailyRules.day_number("jutro"), -1)
	assert_eq(DailyRules.days_in_month(2026, 2), 28)
	assert_eq(DailyRules.days_in_month(2028, 2), 29)
	assert_eq(DailyRules.days_in_month(2026, 12), 31)
	assert_eq(DailyRules.weekday("2026-12-21"), 0, "Monday")
	assert_eq(DailyRules.weekday("2026-12-27"), 6, "Sunday")
	assert_eq(DailyRules.week_number("2026-12-21"), DailyRules.week_number("2026-12-27"))
	assert_eq(DailyRules.week_number("2026-12-28"), DailyRules.week_number("2026-12-27") + 1)


func test_pool_covers_a_year_without_repeats() -> void:
	var seen: Dictionary = {}
	var start: int = DailyRules.day_number("2026-12-24")
	for offset: int in 366:
		seen[DailyRules.puzzle_index(DailyRules.key_for_number(start + offset), 366)] = true
	assert_eq(seen.size(), 366)
	assert_true(seen.has(1) and seen.has(366))
	assert_eq(DailyRules.puzzle_index("2026-12-24", 0), 0)


func test_streak_counts_consecutive_days_once() -> void:
	var state: Dictionary = _state()
	for key: String in ["2026-12-22", "2026-12-23", "2026-12-24"]:
		state = _play(state, key)
		state = _play(state, key)
	assert_eq(int(state["streak"]), 3)
	assert_eq(state["completed_days"], ["2026-12-22", "2026-12-23", "2026-12-24"])
	assert_null(state["level_state"])


func test_missed_days_use_shields_then_break_the_streak() -> void:
	var state: Dictionary = _play(_state(), "2026-12-21")
	assert_eq(int(state["freezes"]), 1)
	state = _play(state, "2026-12-23")
	assert_eq(int(state["streak"]), 2, "one missed day is covered")
	assert_true(DailyRules.is_frozen(state, "2026-12-22"))
	assert_false(DailyRules.is_completed(state, "2026-12-22"))
	assert_eq(int(state["freezes"]), 0)
	state = DailyRules.visit(state, "2026-12-26", WEEKLY, HELD)
	assert_eq(int(state["streak"]), 0)
	assert_eq(state["streak_broken_at"], "2026-12-26")
	state = DailyRules.complete(state, "2026-12-26")
	assert_eq(int(state["streak"]), 1)


func test_weekly_shield_is_granted_once_and_capped() -> void:
	var state: Dictionary = _state()
	for key: String in ["2026-12-21", "2026-12-22", "2026-12-28", "2027-01-04", "2027-01-11"]:
		state["streak"] = 0
		state = DailyRules.visit(state, key, WEEKLY, HELD)
	assert_eq(int(state["freezes"]), HELD)


func test_clock_moved_back_never_builds_a_streak() -> void:
	var state: Dictionary = _play(_state(), "2026-12-24")
	var back: Dictionary = DailyRules.visit(state, "2026-12-20", WEEKLY, HELD)
	assert_eq_deep(back, state)
	back = DailyRules.complete(back, "2026-12-20")
	assert_true(DailyRules.is_completed(back, "2026-12-20"))
	assert_eq(int(back["streak"]), 1)
	assert_eq(back["last_seen_day"], "2026-12-24")


func test_month_is_complete_only_without_gaps() -> void:
	var state: Dictionary = _state()
	for day: int in range(1, 29):
		state["completed_days"].append("2026-02-%02d" % day)
	assert_true(DailyRules.month_complete(state, 2026, 2))
	state["completed_days"].erase("2026-02-14")
	assert_false(DailyRules.month_complete(state, 2026, 2))
