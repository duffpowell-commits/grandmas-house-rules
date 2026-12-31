extends RefCounted

const VERSION := 1
const LADDER := "ladder"
const YARDS := ["backyard", "driveway", "winter_street"]
const RIVALS := ["little_cousin", "big_brother", "dad", "mom", "grandma"]
const RULES := ["slushy_snow", "ice_patch", "windy", "quick_hands", "no_hiding", "powder_day"]
const PREFIX := "user://ghr_scores_1_"
const MAX_SCORE := 2147483647


static func daily() -> Dictionary:
	return at_utc(int(Time.get_unix_time_from_system()))


static func _seed_for(spec: String, tag: String) -> int:
	return (spec + "|" + tag).sha256_text().left(15).hex_to_int()


static func at_utc(seconds: int, version: int = VERSION) -> Dictionary:
	var day := Time.get_date_string_from_unix_time(seconds)
	var key := "daily_v%d_%s" % [version, day]
	var spec := "ghr|" + key + "|" + ",".join(YARDS) + "|" + ",".join(RIVALS) + "|" + ",".join(RULES)
	var offset := _seed_for(spec, "yard") % YARDS.size()
	var remaining := RULES.duplicate()
	var rounds := []
	for i in RIVALS.size():
		var pick := _seed_for(spec, "rule%d" % i) % remaining.size()
		rounds.append({
			"yard_id": YARDS[(offset + i) % YARDS.size()],
			"rival_id": RIVALS[i],
			"rule_id": remaining.pop_at(pick),
		})
	return {
		"key": key, "day": day, "version": version, "rounds": rounds,
		"gameplay_seed": _seed_for(spec, "gameplay"),
		"cosmetic_seed": _seed_for(spec, "cosmetic"),
		"deck_seed": _seed_for(spec, "deck"),
	}


static func streams(manifest: Dictionary) -> Dictionary:
	var result := {}
	for tag in ["gameplay", "cosmetic", "deck"]:
		var rng := RandomNumberGenerator.new()
		rng.seed = manifest[tag + "_seed"]
		result[tag] = rng
	return result


static func _valid_key(key: String) -> bool:
	return key == LADDER or (key.begins_with("daily_v") and key.length() <= 40 and key.replace("-", "_").is_valid_ascii_identifier())


static func _valid_record(score: int, medal: int) -> bool:
	return score >= 0 and score <= MAX_SCORE and medal >= 0 and medal <= 3


static func _encode(key: String, score: int, medal: int) -> String:
	var body := "%s|%d|%d" % [key, score, medal]
	return body + "|" + body.sha256_text()


static func _slot(key: String, suffix: String) -> Dictionary:
	var path := PREFIX + key + suffix
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > 128:
		return {}
	var data := file.get_as_text()
	var parts := data.split("|")
	if parts.size() != 4 or parts[1].length() > 10 or parts[2].length() != 1:
		return {}
	var score := parts[1].to_int()
	var medal := parts[2].to_int()
	if not _valid_record(score, medal) or data != _encode(key, score, medal):
		return {}
	return {"score": score, "medal": medal}


static func best(key: String) -> Dictionary:
	var result := {"score": 0, "medal": 0}
	if _valid_key(key):
		for suffix in [".a", ".b"]:
			var entry := _slot(key, suffix)
			result.score = maxi(result.score, entry.get("score", 0))
			result.medal = maxi(result.medal, entry.get("medal", 0))
	return result


# Preserve the previous complete record until its successor has been verified.
static func record(key: String, score: int, medal: int) -> Error:
	if not _valid_key(key) or not _valid_record(score, medal):
		return ERR_INVALID_PARAMETER
	var previous := best(key)
	var next := {"score": maxi(previous.score, score), "medal": maxi(previous.medal, medal)}
	if next == previous:
		return OK
	var suffix := ".b" if _slot(key, ".a") == previous else ".a"
	var file := FileAccess.open(PREFIX + key + suffix, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var written := file.store_string(_encode(key, next.score, next.medal))
	file.close()
	if not written or _slot(key, suffix) != next:
		return ERR_FILE_CANT_WRITE
	return OK
