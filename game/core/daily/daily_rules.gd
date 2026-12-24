class_name DailyRules
extends RefCounted
## @api Pure daily-puzzle and streak rules (decision 0003). Day keys are local YYYY-MM-DD dates.
## State is the save section `daily`; every function returns a new independent state.

const SECONDS_PER_DAY: int = 86400
const DAYS_PER_WEEK: int = 7
## 1970-01-01 was a Thursday; ISO weeks start on Monday.
const EPOCH_WEEKDAY: int = 3


## @api Local calendar date for a UTC timestamp and the device offset in minutes.
static func day_key(unix_seconds: int, bias_minutes: int) -> String:
	return Time.get_date_string_from_unix_time(unix_seconds + bias_minutes * 60)


## @api Days since 1970-01-01, or -1 for anything that is not a real calendar date.
static func day_number(key: String) -> int:
	if key.length() != 10 or key[4] != "-" or key[7] != "-":
		return -1
	var month: int = int(key.substr(5, 2))
	if month < 1 or month > 12:
		return -1
	var first: int = Time.get_unix_time_from_datetime_string(key.substr(0, 8) + "01T00:00:00")
	var number: int = first / SECONDS_PER_DAY + int(key.substr(8, 2)) - 1
	return number if first >= 0 and key_for_number(number) == key else -1


static func key_for_number(number: int) -> String:
	return Time.get_date_string_from_unix_time(number * SECONDS_PER_DAY)


## @api Same puzzle for every player of a language; the pool repeats only after it is exhausted.
static func puzzle_index(key: String, pool_size: int) -> int:
	var number: int = day_number(key)
	if number < 0 or pool_size < 1:
		return 0
	return number % pool_size + 1


## @api Monday-based week number, enough to grant freezes once per ISO week.
static func week_number(key: String) -> int:
	var number: int = day_number(key)
	return -1 if number < 0 else (number + EPOCH_WEEKDAY) / DAYS_PER_WEEK


## @api Settle missed days and the weekly freeze when the player shows up on a day.
## A clock moved back changes nothing: last_seen_day never decreases.
static func visit(state: Dictionary, key: String, weekly_grant: int, max_held: int) -> Dictionary:
	var next: Dictionary = state.duplicate(true)
	var today: int = day_number(key)
	if today < 0 or is_rollback(state, key):
		return next
	var frozen: Array = next.get("frozen_days", [])
	next["frozen_days"] = frozen
	if int(next["streak"]) > 0:
		var missed: int = today - _last_covered(next) - 1
		while missed > 0 and int(next["freezes"]) > 0:
			frozen.append(key_for_number(_last_covered(next) + 1))
			next["freezes"] = int(next["freezes"]) - 1
			missed -= 1
		if missed > 0:
			next["streak"] = 0
			next["streak_broken_at"] = key
	var week: int = week_number(key)
	if next["last_freeze_week"] == null or int(next["last_freeze_week"]) < week:
		next["last_freeze_week"] = week
		next["freezes"] = mini(int(next["freezes"]) + weekly_grant, maxi(max_held, 0))
	next["last_seen_day"] = key
	return next


## @api Record one completion per day key. Rolled-back days never extend the streak.
static func complete(state: Dictionary, key: String) -> Dictionary:
	var next: Dictionary = state.duplicate(true)
	next["level_state"] = null
	if day_number(key) < 0 or is_completed(state, key):
		return next
	(next["completed_days"] as Array).append(key)
	if not is_rollback(state, key):
		next["streak"] = int(next["streak"]) + 1
		next["streak_broken_at"] = null
		next["last_seen_day"] = key
	return next


static func is_completed(state: Dictionary, key: String) -> bool:
	return key in (state["completed_days"] as Array)


static func is_frozen(state: Dictionary, key: String) -> bool:
	return key in (state.get("frozen_days", []) as Array)


static func is_rollback(state: Dictionary, key: String) -> bool:
	return state["last_seen_day"] != null and day_number(key) < day_number(state["last_seen_day"])


## @api True when every day of the key's calendar month has a completed puzzle.
static func month_complete(state: Dictionary, year: int, month: int) -> bool:
	for day: int in days_in_month(year, month):
		if not is_completed(state, "%04d-%02d-%02d" % [year, month, day + 1]):
			return false
	return true


static func days_in_month(year: int, month: int) -> int:
	var next_year: int = year + 1 if month == 12 else year
	var next_month: int = 1 if month == 12 else month + 1
	return (
		day_number("%04d-%02d-01" % [next_year, next_month])
		- day_number("%04d-%02d-01" % [year, month])
	)


## @api Monday is 0.
static func weekday(key: String) -> int:
	return (day_number(key) + EPOCH_WEEKDAY) % DAYS_PER_WEEK


static func _last_covered(state: Dictionary) -> int:
	var last: int = -1
	for key: String in state["completed_days"]:
		last = maxi(last, day_number(key))
	for key: String in state.get("frozen_days", []):
		last = maxi(last, day_number(key))
	return last
