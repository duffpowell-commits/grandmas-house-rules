extends RefCounted

# Generated from ghr_balance_v1_r2.json. Retain Replay v1 IDs in saved seeds.
const BASE := {"hp": 100, "walk_px_s": 152, "roll_cd_s": 1.1, "roll_s": 0.24, "roll_px_s": 410, "charge_s": 1, "heavy_bonus": 0, "aim_error_rad": 0.13, "throw_interval_mul": 1, "ball_speed_mul": 1, "ice_coast_s": 0, "world_vx_add": 0, "cover_enabled": true, "ball_radius_add": 0}
const RIVAL_BASE := {"roll_px_s": 390, "roll_cd_s": 1.2}
const RULES := [{"id": "slushy_snow", "name": "Slushy Snow", "card": "Both throw slower snowballs.", "set": {"ball_speed_mul": 0.68}}, {"id": "ice_patch", "name": "Ice Patch", "card": "You both slide a little after stopping on the ice.", "set": {"ice_coast_s": 0.16}}, {"id": "windy", "name": "Windy", "card": "The wind pushes every snowball right.", "set": {"world_vx_add": 30}}, {"id": "quick_hands", "name": "Quick Hands", "card": "Both charge throws faster.", "set": {"charge_s": 0.8}}, {"id": "no_hiding", "name": "No Hiding", "card": "All cover is removed for both players.", "set": {"cover_enabled": false}}, {"id": "powder_day", "name": "Powder Day", "card": "Both throw faster snowballs.", "set": {"ball_speed_mul": 1.15}}]
const RIVALS := [{"id": "little_cousin", "name": "Little Cousin", "card": "Fast on their feet.", "set": {"walk_px_s": 174}}, {"id": "big_brother", "name": "Big Brother", "card": "Can roll again sooner.", "set": {"roll_cd_s": 1.0}}, {"id": "dad", "name": "Dad", "card": "Throws at half charge or more hit harder.", "set": {"heavy_bonus": 4}}, {"id": "mom", "name": "Mom", "card": "Waits less between throws.", "set": {"throw_interval_mul": 0.85}}, {"id": "grandma", "name": "Grandma", "card": "Throws with extra accuracy.", "set": {"aim_error_rad": 0.065}}]
const YARD_IDS := ["day_modern_backyard", "sunset_driveway", "neon_winter_street"]
const YARD_MAP := {"backyard":YARD_IDS[0], "driveway":YARD_IDS[1], "winter_street":YARD_IDS[2]}
const COVER := [
	[Vector2(78,315), Vector2(312,515)],
	[Vector2(117,360), Vector2(273,470)],
	[Vector2(195,265), Vector2(195,565)]
]

static func fighters(rule: int, stage: int) -> Array:
	var pair := [BASE.duplicate(), BASE.duplicate()]
	pair[1].merge(RIVAL_BASE, true)
	for fighter in pair:
		fighter.merge(RULES[rule].set, true)
	pair[1].merge(RIVALS[stage].set, true)
	return pair
