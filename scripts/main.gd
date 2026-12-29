extends Control

const Art := preload("res://scripts/art.gd")
const FAMILY := preload("res://art/family.png")
var hurt := [0.0,0.0]
var release := [0.0,0.0]
var moving := [false,false]
const WIDTH := 390.0
const HEIGHT := 844.0
const YARD := Rect2(16, 155, 358, 520)
const PLAYER_SPEED := 152.0
const BASE_BALL_SPEED := 240.0
const BALL_DAMAGE := 16.0
const MAX_HP := 100.0
const ROLL_TIME := 0.24
const ROLL_COOLDOWN := 1.1
const A_CENTER := Vector2(334, 737)
const A_RADIUS := 51.0
const B_CENTER := Vector2(238, 793)
const B_RADIUS := 43.0
const STICK_RADIUS := 75.0
const STICK_TRAVEL := 62.0
const STICK_THUMB_RADIUS := 28.0
const AIM_ASSIST_ANGLE := deg_to_rad(23.0)
const JamAudio := preload("res://scripts/jam_audio.gd")
const MUTE_RECT := Rect2(120,650,150,36)
var jam_audio: JamAudio

# Throw also confirms menus. Require a quiet gap after the winning volley.
const VICTORY_THROW_GAP := 0.5
var victory_throw_guard := 0.0
var phase := "menu"
var player := Vector2(105, 485)
var cousin := Vector2(282, 310)
var facing := Vector2.RIGHT
var cousin_facing := Vector2.LEFT
var player_hp := MAX_HP
var cousin_hp := MAX_HP
var player_throw_cd := 0.0
var cousin_throw_cd := 0.0
var player_roll_cd := 0.0
var cousin_roll_cd := 0.0
var player_roll_timer := 0.0
var cousin_roll_timer := 0.0
var player_roll_vector := Vector2.RIGHT
var cousin_roll_vector := Vector2.LEFT
var charge := 0.0
var charging := false
var balls: Array[Dictionary] = []
var bursts: Array[Dictionary] = []
var sparkles: Array[Dictionary] = []
var ai_flip := 1.0
var ai_flip_timer := 1.0
var joystick_id := -1
var joystick_home := Vector2.ZERO
var joystick_pos := Vector2.ZERO
var joystick_vector := Vector2.ZERO
var a_touch_id := -1
var b_touch_id := -1

var previous_throw := false
var previous_dodge := false
var result_text := ""
var elapsed := 0.0
var rng := RandomNumberGenerator.new()

const Content = preload("res://scripts/content.gd")
const Replay = preload("res://replay.gd")
const MEDALS := ["Unranked","Bronze","Silver","Gold"]
var manifest := {}
var save_key := Replay.LADDER
var points := 0
var medal := 0
const PLAY := Rect2(51,453,288,65)
const DAILY := Rect2(51,535,288,55)
const START := Rect2(51,558,288,58)
var effects := RandomNumberGenerator.new()
var deck := RandomNumberGenerator.new()
var stage := 0
var rule := 0
var yard := 0

var daily := false
var day := ""
var rules: Array = []
var yards: Array = []
var wins := 0
var total := 0.0
var won_round := false
var record := ""
var persist_scores := true
var residue := 0.0
var stats := []
var coast := [0.0,0.0]
var glide := [Vector2.ZERO, Vector2.ZERO]
var tap := false
var roll_press := false
var wide := false
var span := WIDTH
var zoom := 1.0
var origin := Vector2.ZERO

var ai_rest := 0.0
var ai_hold := 0.0
var ai_charge := 0.0
var ai_goal := 0.0
var ai_throws := 0
var action_pixels: Image
const CHECKPOINT := "user://ghr_continue_v1"
const CONTINUE_RECT := Rect2(51,598,288,44)
var saved := {}

func _ready() -> void:
	action_pixels = Art.ATLAS.get_image()
	jam_audio = JamAudio.new()
	jam_audio.persist = persist_scores
	add_child(jam_audio)
	if persist_scores:
		saved = _load_checkpoint()
	get_window().title = "The Winter We Keep"
	effects.randomize()
	deck.randomize()
	record = _best()
	_layout()
	rng.randomize()
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(true)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_reset_action_input()
	if what == NOTIFICATION_RESIZED:
		_layout()
		_reset_action_input()
		queue_redraw()

func _process(delta: float) -> void:
	if phase == "result":
		victory_throw_guard = maxf(0.0, victory_throw_guard - delta)
	if phase == "fight":
		residue += minf(delta, 0.15)
		while residue >= 1.0/60.0 and phase == "fight":
			residue -= 1.0/60.0
			_update_fight(1.0/60.0)
	queue_redraw()

func _load_checkpoint() -> Dictionary:
	var file := FileAccess.open(CHECKPOINT,FileAccess.READ)
	if file == null or file.get_length() > 2048:
		return {}
	var digest := file.get_line()
	var body := file.get_line()
	if body.sha256_text() != digest:
		return {}
	var data = JSON.parse_string(body)
	if not data is Dictionary or data.is_empty():
		return {}
	if data.get("key","") not in [Replay.LADDER, Replay.daily().key]:
		return {}
	if not data.get("rules") is Array or data.rules.size() != 5:
		return {}
	for entry in data.rules:
		if entry not in [0.0,1.0,2.0,3.0,4.0,5.0]:
			return {}
	if data.get("wins",0) not in [1.0,2.0,3.0,4.0] or not str(data.get("state","")).is_valid_int():
		return {}
	if not data.get("points") is float or not data.get("total") is float:
		return {}
	return data

func _save_checkpoint(advance: bool) -> void:
	if not persist_scores:
		return
	saved = {}
	if advance:
		saved = {"key":save_key,"wins":wins,"points":points,"total":total,"state":str(rng.state),"rules":rules.duplicate()}
	var body := JSON.stringify(saved)
	var file := FileAccess.open(CHECKPOINT,FileAccess.WRITE)
	if file == null or not file.store_line(body.sha256_text()) or not file.store_line(body):
		record = "Continue unavailable"

func _continue_run() -> void:
	var checkpoint := _load_checkpoint()
	if checkpoint.is_empty():
		saved = {}
		return
	_run_start(checkpoint.key != Replay.LADDER,false,true)
	if not daily:
		for i in 5:
			rules[i] = int(checkpoint.rules[i])
	wins = int(checkpoint.wins)
	points = int(checkpoint.points)
	medal = 2 if wins >= 3 else 1
	total = checkpoint.total
	rng.state = int(checkpoint.state)
	_card(wins)

func _run_start(is_daily: bool, replay := false, resuming := false) -> void:
	if not resuming and not saved.is_empty():
		_save_checkpoint(false)
	daily = is_daily
	if daily:
		if not replay:
			manifest = Replay.daily()
		var streams := Replay.streams(manifest)
		rng = streams.gameplay
		effects = streams.cosmetic
		deck = streams.deck
		day = manifest.day
		save_key = manifest.key
		rules.clear()
		yards.clear()
		for entry in manifest.rounds:
			rules.append(Replay.RULES.find(entry.rule_id))
			yards.append(Content.YARD_IDS.find(Content.YARD_MAP[entry.yard_id]))
	else:
		day = ""
		save_key = Replay.LADDER
		rng.randomize()
		deck.randomize()
		effects.randomize()
		rules = [0]
		var pool := [1,2,3,4,5]
		for i in 4:
			rules.append(pool.pop_at(deck.randi_range(0, pool.size()-1)))
		yards = [0,1,2,0,1]
	points = 0
	medal = 0
	record = _best()
	total = 0
	wins = 0
	_card(0)

func _card(index: int) -> void:
	stage = index
	rule = rules[index]
	yard = yards[index]
	phase = "card"
	_reset_action_input()

func _begin_fight() -> void:
	residue = 0
	hurt = [0.0,0.0]
	release = [0.0,0.0]
	moving = [false,false]
	stats = Content.fighters(rule, stage)
	coast = [0.0,0.0]
	glide = [Vector2.ZERO, Vector2.ZERO]
	phase = "fight"
	player = Vector2(110, 475)
	cousin = Vector2(278, 315)
	facing = Vector2.RIGHT
	cousin_facing = Vector2.LEFT
	player_hp = MAX_HP
	cousin_hp = MAX_HP
	player_throw_cd = 0.0
	cousin_throw_cd = 1.07 - 0.065 * stage
	ai_hold = 0.0
	ai_charge = 0.0
	ai_goal = 0.0
	ai_rest = 0.0
	ai_throws = 0
	player_roll_cd = 0.0
	cousin_roll_cd = 0.0
	player_roll_timer = 0.0
	cousin_roll_timer = 0.0
	_reset_action_input()
	# A keyboard button held through the transition is not a new press.
	previous_throw = Input.is_action_pressed("throw")
	previous_dodge = Input.is_action_pressed("dodge")
	balls.clear()
	bursts.clear()
	sparkles.clear()
	elapsed = 0.0
	ai_flip = 1.0
	ai_flip_timer = 0.5

func _reset_action_input() -> void:
	tap = false
	roll_press = false
	charge = 0.0
	charging = false
	previous_throw = Input.is_action_pressed("throw")
	previous_dodge = Input.is_action_pressed("dodge")
	a_touch_id = -1
	b_touch_id = -1
	joystick_id = -1
	joystick_home = Vector2.ZERO
	joystick_pos = Vector2.ZERO
	joystick_vector = Vector2.ZERO

func _update_fight(delta: float) -> void:
	elapsed += delta
	var start := player
	var other := cousin
	for side in 2:
		hurt[side] -= delta
		release[side] -= delta
	player_throw_cd = maxf(0.0, player_throw_cd - delta)
	cousin_throw_cd = maxf(0.0, cousin_throw_cd - delta)
	player_roll_cd = maxf(0.0, player_roll_cd - delta)
	cousin_roll_cd = maxf(0.0, cousin_roll_cd - delta)
	var movement := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if joystick_vector.length() > 0.13:
		movement = joystick_vector
	if movement.length() > 0.13:
		facing = movement.normalized()
	if player_roll_timer > 0.0:
		player_roll_timer -= delta
		player = _clamp_to_yard(player + player_roll_vector * 410.0 * delta)
	else:
		var next := player + _walk(movement, 0, delta) * PLAYER_SPEED * delta
		player = _clamp_to_yard(next)
		if not player.is_equal_approx(next):
			coast[0] = 0.0
	var dodge_down := Input.is_action_pressed("dodge") or b_touch_id != -1
	var will_roll := (dodge_down or roll_press) and not previous_dodge and player_roll_cd <= 0.0
	var throw_down := Input.is_action_pressed("throw") or a_touch_id != -1
	if (throw_down or tap) and not previous_throw and player_roll_timer <= 0.0:
		charging = true
		charge = 0.0
	if throw_down and charging:
		charge = minf(1.0, charge + delta / float(stats[0].charge_s))
	if not will_roll and not throw_down and (previous_throw or tap) and charging:
		_player_throw()
		charging = false
		charge = 0.0
	previous_throw = throw_down
	if will_roll:
		coast[0] = 0.0
		player_roll_cd = ROLL_COOLDOWN
		player_roll_timer = ROLL_TIME
		jam_audio.cue("roll")
		player_roll_vector = movement.normalized() if movement.length() > 0.13 else facing
		charging = false
		charge = 0.0
	previous_dodge = dodge_down
	tap = false
	roll_press = false
	_update_cousin(delta)
	_separate()
	moving = [player != start,cousin != other]
	_update_balls(delta)
	for i in range(bursts.size()-1,-1,-1):
		bursts[i].time += delta
		if bursts[i].time >= 0.24:
			bursts.remove_at(i)
	for i in range(sparkles.size() - 1, -1, -1):
		sparkles[i]["life"] -= delta
		if sparkles[i]["life"] <= 0.0:
			sparkles.remove_at(i)
	if player_hp <= 0.0:
		_end_game(false)
	elif cousin_hp <= 0.0:
		_end_game(true)

# Snap only the launch direction and aim arrow, never movement or roll facing.
# Wind, range, damage, cover and the rival's motion still apply as before.
func _aim_direction() -> Vector2:
	var target := cousin - player
	if target.length_squared() > 0.0001:
		var direction := target.normalized()
		if absf(facing.angle_to(direction)) <= AIM_ASSIST_ANGLE + 0.000001:
			return direction
	return facing

func _player_throw() -> void:
	if player_throw_cd > 0.0 or player_roll_timer > 0.0:
		return
	var amount := charge
	_spawn_ball(player, _aim_direction(), false, amount)
	player_throw_cd = 0.26 + amount * 0.45

func _walk(direction: Vector2, side: int, delta: float) -> Vector2:
	var at := player if side == 0 else cousin
	if direction != Vector2.ZERO:
		glide[side] = direction
		coast[side] = stats[side].ice_coast_s if at.distance_to(YARD.get_center()) <= 64 else 0.0
		return direction
	if coast[side] <= 0:
		return Vector2.ZERO
	var t: float = coast[side]
	var step := minf(t, delta)
	coast[side] -= step
	return glide[side] * ((t - step/2) / float(stats[side].ice_coast_s)) * step/delta

func _best() -> String:
	var best := Replay.best(save_key)
	return "Best %d   /   %s" % [best.score, MEDALS[best.medal]]

func _cover() -> Array:
	return [] if rule == 4 else Content.COVER[yard]

func _separate() -> void:
	if player_roll_timer > 0 or cousin_roll_timer > 0:
		return
	var gap := cousin - player
	if gap.length() < 26:
		var axis := gap.normalized() if gap.length() > 0 else Vector2.RIGHT
		coast = [0.0, 0.0]
		var push := axis * (26 - gap.length()) / 2
		player = _clamp_to_yard(player - push)
		cousin = _clamp_to_yard(cousin + push)

func _update_cousin(delta: float) -> void:
	var toward := player - cousin
	var distance := toward.length()
	if distance > 0.01:
		cousin_facing = toward.normalized()
	ai_rest = maxf(0, ai_rest-delta)
	if cousin_roll_timer > 0:
		cousin_roll_timer -= delta
		cousin = _clamp_to_yard(cousin + cousin_roll_vector * 390.0 * delta)
		return
	# Telegraph before release. Both fighters gain the same charge per second.
	if ai_goal <= 0 and cousin_throw_cd <= 0 and distance < 400 and ai_rest <= 0:
		ai_goal = rng.randf_range(0.48,0.65)
		ai_charge = 0.0
		ai_hold = 0.0
	var desired := Vector2.ZERO
	if ai_goal > 0:
		ai_hold += delta
		ai_charge = minf(1,ai_charge + delta / float(stats[1].charge_s))
	elif ai_rest <= 0:
		ai_flip_timer -= delta
		if ai_flip_timer <= 0:
			ai_flip *= -1
			ai_flip_timer = rng.randf_range(0.42,0.69)
			ai_rest = (0.55 - stage*0.065) if ai_throws == 0 else 0.39 - stage*0.04
		elif ai_throws == 0:
			if distance > 96:
				desired = cousin_facing
		else:
			if distance > 170:
				desired += cousin_facing
			elif distance < 88:
				desired -= cousin_facing * 0.55
			desired += cousin_facing.orthogonal() * ai_flip * 0.72
	var target := cousin + _walk(desired.normalized(),1,delta) * float(stats[1].walk_px_s) * delta
	cousin = _clamp_to_yard(target)
	if not target.is_equal_approx(cousin):
		coast[1] = 0.0
	if ai_goal > 0 and ai_charge >= ai_goal:
		var aim_error := rng.randf_range(-stats[1].aim_error_rad, stats[1].aim_error_rad)
		_spawn_ball(cousin,cousin_facing.rotated(aim_error),true,ai_charge)
		ai_throws += 1
		ai_goal = 0
		ai_charge = 0
		ai_hold = 0
		ai_rest = 0.98 - stage*0.14
		cousin_throw_cd = rng.randf_range(1.60,2.00) * (1.0 - stage*0.065) * stats[1].throw_interval_mul
	elif ai_goal <= 0 and ai_rest <= 0 and cousin_roll_cd <= 0:
		_consider_roll()

func _consider_roll() -> void:
	# One decision per incoming shot. No repeated rolls of the dice every tick.
	for ball in balls:
		if ball.enemy or ball.get("seen",false):
			continue
		var velocity: Vector2 = ball.vel
		var offset: Vector2 = cousin - ball.pos
		if offset.length() > 77 or velocity.dot(offset) <= 0 or absf(velocity.normalized().cross(offset)) >= 13 + ball.radius:
			continue
		ball.seen = true
		if offset.length() < 34 or rng.randf() >= 0.16 + stage*0.065:
			continue
		coast[1] = 0.0
		cousin_roll_cd = stats[1].roll_cd_s
		cousin_roll_timer = ROLL_TIME
		jam_audio.cue("roll")
		cousin_roll_vector = velocity.orthogonal().normalized() * ai_flip
		break

func _spawn_ball(origin: Vector2, direction: Vector2, from_cousin: bool, power: float) -> void:
	var dir := direction.normalized()
	var tuning: Dictionary = stats[int(from_cousin)]
	var speed := (BASE_BALL_SPEED + power * 72.0) * float(tuning.ball_speed_mul)
	release[int(from_cousin)] = 0.165
	jam_audio.cue("throw")
	balls.append({
		"pos": origin + dir * 19.0,
		"vel": dir * speed + Vector2(tuning.world_vx_add, 0),
		"enemy": from_cousin,
		"radius": 5.0 + power * 4.0,
		"damage": (BALL_DAMAGE + power * 17.0) + (tuning.heavy_bonus if power >= 0.5 else 0),
		"life": 0.9 + power * 0.75
	})

func _update_balls(delta: float) -> void:
	for i in range(balls.size() - 1, -1, -1):
		var ball := balls[i]
		ball["pos"] += ball["vel"] * delta
		var blocked := false
		for center in _cover():
			if ball["pos"].distance_to(center) <= 18 + ball.radius:
				blocked = true
				break
		if blocked:
			balls.remove_at(i)
			continue
		ball["life"] -= delta
		var hit := false
		if not ball["enemy"]:
			if cousin_roll_timer <= 0.0 and ball["pos"].distance_to(cousin) < 13.0 + ball["radius"]:
				cousin_hp = maxf(0.0, cousin_hp - ball["damage"])
				hit = true
		else:
			if player_roll_timer <= 0.0 and ball["pos"].distance_to(player) < 13.0 + ball["radius"]:
				player_hp = maxf(0.0, player_hp - ball["damage"])
				hit = true
		if hit:
			jam_audio.cue("hit")
			bursts.append({"at":ball.pos, "time":0.0})
			hurt[0 if ball.enemy else 1] = 0.22
			for j in range(7):
				sparkles.append({"pos": ball["pos"] + Vector2(effects.randf_range(-15,15),effects.randf_range(-15,15)), "life": 0.22})
		if hit or ball["life"] <= 0.0 or not YARD.grow(-3).has_point(ball["pos"]):
			balls.remove_at(i)

func _end_game(won: bool) -> void:
	phase = "result"
	jam_audio.cue("win" if won else "lose")
	victory_throw_guard = VICTORY_THROW_GAP if won else 0.0
	won_round = won
	total += elapsed
	if won:
		wins += 1
		points += 1000 + ceili(player_hp) + maxi(0, 120 - int(elapsed))
	result_text = "YOU WIN!" if won else str(Content.RIVALS[stage].name).to_upper() + " WINS"
	medal = 3 if wins == 5 else (2 if wins >= 3 else (1 if wins >= 1 else 0))
	if persist_scores:
		record = _best() if Replay.record(save_key, points, medal) == OK else "Save unavailable"
		_save_checkpoint(won and stage < 4)
	_reset_action_input()

func _clamp_to_yard(at: Vector2) -> Vector2:
	for center in _cover():
		var v: Vector2 = at - center
		if v.length() < 31:
			at = center + (v.normalized() if v.length() > 0 else Vector2.RIGHT) * 31
	return Vector2(clampf(at.x, YARD.position.x + 17, YARD.end.x - 17), clampf(at.y, YARD.position.y + 17, YARD.end.y - 17))

func _layout() -> void:
	wide = size.x > size.y
	zoom = maxf(0.001, minf(size.x / (730.0 if wide else WIDTH), size.y / (560.0 if wide else HEIGHT)))
	span = minf(1100, size.x / zoom)
	origin = size * 0.5 - YARD.get_center() * zoom if wide else (size - Vector2(WIDTH, HEIGHT)*zoom)*0.5

func _stick() -> Vector2:
	return Vector2(195 - span/2 + 88,590) if wide else Vector2(83,760)

func _a() -> Vector2:
	return Vector2(195 + span/2 - 60,512) if wide else A_CENTER

func _b() -> Vector2:
	return Vector2(195 + span/2 - 132,612) if wide else B_CENTER

func _touch_pos(event_pos: Vector2) -> Vector2:
	return (event_pos - origin) / zoom

func _input(event: InputEvent) -> void:
	if jam_audio != null and event.is_pressed() and not event.is_echo():
		var pointer_press: bool = event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT)
		var mute_key: bool = event is InputEventKey and (event.physical_keycode == KEY_M or event.keycode == KEY_M)
		# If the first gesture is mute, apply its preference before unlocking audio.
		# That avoids even a brief music start when the player explicitly requests silence.
		if phase == "menu" and (mute_key or (pointer_press and MUTE_RECT.has_point(_touch_pos(event.position)))):
			jam_audio.toggle()
			jam_audio.activate()
			return
		if pointer_press or event is InputEventKey or event is InputEventJoypadButton:
			jam_audio.activate()
	if event is InputEventScreenTouch:
		var pos := _touch_pos(event.position)
		if event.pressed:
			_touch_down(event.index, pos)
		else:
			_touch_up(event.index)
	elif event is InputEventScreenDrag:
		if event.index == joystick_id:
			joystick_pos = _touch_pos(event.position)
			joystick_vector = ((joystick_pos - joystick_home) / STICK_TRAVEL).limit_length()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var pos := _touch_pos(event.position)
		if event.pressed:
			_touch_down(1000, pos)
		else:
			_touch_up(1000)
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and joystick_id == 1000:
		joystick_pos = _touch_pos(event.position)
		joystick_vector = ((joystick_pos - joystick_home) / STICK_TRAVEL).limit_length()
	if event is InputEventKey or event is InputEventJoypadButton:
		# Check before ui_accept because Space and gamepad A share both bindings.
		if phase == "result" and won_round and event.is_action("throw"):
			if victory_throw_guard > 0.0 or event.is_action_released("throw"):
				victory_throw_guard = VICTORY_THROW_GAP
				return
		if event.is_echo() or not event.is_pressed():
			return
		if phase == "fight":
			tap = tap or event.is_action_pressed("throw")
			roll_press = roll_press or event.is_action_pressed("dodge")
		elif phase == "menu" and not saved.is_empty() and event.is_action_pressed("ui_accept"):
			_continue_run()
		elif event.is_action_pressed("ui_accept") or event.is_action_pressed("throw"):
			_touch_down(-2, START.get_center() if phase == "card" else PLAY.get_center())
		elif event.is_action_pressed("dodge") or (event is InputEventKey and event.keycode == KEY_TAB):
			_touch_down(-2, DAILY.get_center())

func _button_hit(pos: Vector2, key: String, center: Vector2, radius: float) -> bool:
	var uv := (pos-center)/(2*radius)+Vector2(0.5,0.5)
	if not Rect2(0,0,1,1).has_point(uv):
		return false
	var region: Rect2 = Art.ICONS[key]
	return action_pixels.get_pixelv(Vector2i(region.position + uv*region.size)).a > 0.5

func _touch_down(id: int, pos: Vector2) -> void:
	if phase == "menu":
		if MUTE_RECT.has_point(pos):
			jam_audio.toggle()
		elif CONTINUE_RECT.has_point(pos) and not saved.is_empty():
			_continue_run()
		elif PLAY.has_point(pos) or DAILY.has_point(pos):
			_run_start(DAILY.has_point(pos))
	elif phase == "card":
		if START.has_point(pos):
			_begin_fight()
	elif phase == "result":
		if PLAY.has_point(pos):
			if won_round and stage < 4:
				_card(stage + 1)
			else:
				save_key = Replay.LADDER
				record = _best()
				phase = "menu"
		elif DAILY.has_point(pos) and (not won_round or stage == 4):
			_run_start(daily, daily)
	elif phase == "fight":
		if pos.distance_to(_stick()) <= STICK_RADIUS and joystick_id == -1:
			joystick_id = id
			joystick_home = _stick()
			joystick_pos = pos
			joystick_vector = ((pos - joystick_home) / STICK_TRAVEL).limit_length()
		elif _button_hit(pos,"A",_a(),A_RADIUS):
			if a_touch_id == -1:
				a_touch_id = id
				tap = true
		elif _button_hit(pos,"B",_b(),B_RADIUS):
			if b_touch_id == -1:
				b_touch_id = id
				roll_press = true

func _touch_up(id: int) -> void:
	if id == joystick_id:
		joystick_id = -1
		joystick_vector = Vector2.ZERO
	if id == a_touch_id:
		a_touch_id = -1
	if id == b_touch_id:
		b_touch_id = -1

const INK := Color("#122041")
const ICE := Color("#95fcff")
const GOLD := Color("#ffdc54")
const PINK := Color("#ff597a")
const YARDS := ["Backyard", "Driveway", "Winter Street"]
const PERKS := ["Happy Feet","Quick Roll","Heavy Hitter","Fast Release","Sharp Eye"]

func _text(message: String, at: Vector2, pixels := 17, tint := Color.WHITE, limit := 325) -> void:
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	while w > limit and pixels > 10:
		pixels -= 1
		w = font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	draw_string(font, (at - Vector2(w/2,0)).round(), message, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, tint)

func _button(rect: Rect2, label: String, tint := GOLD) -> void:
	draw_rect(rect.grow(3), INK)
	draw_rect(rect, tint)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x,4)),Color.WHITE)
	_text(label, rect.get_center()+Vector2(0,7),21,INK,275)

func _icon(key: String, center: Vector2, extent: Vector2, tint := Color.WHITE, fraction := 1.0) -> void:
	if fraction <= 0:
		return
	var src: Rect2 = Art.ICONS[key]
	var dst := Rect2(center - extent/2,extent)
	src.size.x *= fraction
	dst.size.x *= fraction
	draw_texture_rect_region(Art.ATLAS,dst,src,tint)

func _result_summary() -> String:
	return "%d %s   •   %d points   •   %.1f s" % [wins, "win" if wins == 1 else "wins", points, total]

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size), Color("#1a3663"))
	draw_set_transform(origin,0,Vector2.ONE*zoom)
	var index := 0 if phase == "menu" else yard
	var scene: Texture2D = Art.WIDE[index] if wide else Art.PHONE[index]
	var area := Rect2(Vector2.ZERO,Vector2(390,844))
	if wide:
		var ratio := YARD.size / Vector2(460,669)
		area = Rect2(YARD.position - Vector2(410,26)*ratio,Vector2(1280,720)*ratio)
	draw_texture_rect(scene,area,false)
	if wide and index == 0:
		# Cover the three small colour blocks with adjacent clean snow, retaining source bytes.
		var patch := Rect2(1040,456,74,28)
		var factor := area.size / scene.get_size()
		draw_texture_rect_region(scene,Rect2(area.position+patch.position*factor,patch.size*factor),Rect2(1040,424,74,28))
	if phase == "fight":
		_draw_fight()
	else:
		draw_rect(Rect2(14,168,362,484), Color("#101738ef"))
		draw_rect(Rect2(14,168,362,7), ICE)
		if phase == "menu":
			_text("FAMILY   /   SNOWBALL CUP",Vector2(195,218),16,ICE)
			draw_texture_rect(preload("res://art/winter-title.svg"),Rect2(25,237,340,122),false)
			_text("5 rivals   /   3 yards   /   6 house rules",Vector2(195,391))
			_text(record,Vector2(195,425),16,ICE)
			_button(PLAY, "PLAY LADDER")
			_button(DAILY, "DAILY   /   UTC", ICE)
			if saved.is_empty():
				_text("Enter or A   •   Tab or B for daily",Vector2(195,624),14)
			else:
				_button(CONTINUE_RECT,"CONTINUE   /   %d OF 5" % (int(saved.wins)+1), Color.WHITE)
			_button(MUTE_RECT, "MUTED" if jam_audio.muted else "SOUND ON", ICE)
		elif phase == "card":
			_text("%d / 5    •    %s    %s" % [stage+1, YARDS[yard],day],Vector2(195,211),16,ICE)
			_text(Content.RIVALS[stage].name.to_upper(),Vector2(195,259),34)
			draw_texture_rect_region(FAMILY,Rect2(19,237,64,64),Rect2(0,256*(stage+1),64,64))
			_text(PERKS[stage],Vector2(195,291),21,PINK)
			_text(Content.RIVALS[stage].card,Vector2(195,317),15)
			_text("HOUSE RULE",Vector2(195,372),15,ICE)
			_text(Content.RULES[rule].name,Vector2(195,410),31,GOLD)
			_text(Content.RULES[rule].card,Vector2(195,440),15)
			_text("Move to aim   /   WASD or D-pad",Vector2(195,495),16,ICE)
			_text("A (J) tap or hold & release   •   B (K) roll",Vector2(195,521),15)
			_button(START, "START DUEL")
			_text(("Daily v%d   /   " % manifest.version if daily else "") + record,Vector2(195,641),14,ICE)
		else:
			var advance := won_round and stage < 4
			_text("ROUND %d   /   %s" % [stage+1,YARDS[yard]],Vector2(195,223),18,ICE)
			_text("CUP CHAMPION" if wins == 5 else result_text,Vector2(195,287),35,GOLD)
			_text(_result_summary(),Vector2(195,337))
			_text("Next: " + Content.RIVALS[stage+1].name if advance else MEDALS[medal],Vector2(195,386),24,ICE)
			if not advance and medal > 0:
				_icon(MEDALS[medal].to_lower(),Vector2(107,375),Vector2(32,40))
			_text(record,Vector2(195,423),16)
			_button(PLAY, "NEXT ROUND" if advance else "MENU")
			if not advance:
				_button(DAILY,"REPLAY DAILY" if daily else "PLAY AGAIN",ICE)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func _hp(at: Vector2, label: String, health: float, color: Color) -> void:
	_text("%s  %d" % [label, ceili(health)],at,17,Color.WHITE,147)
	for i in 5:
		var p := at+Vector2(-56+i*28,20)
		_icon("empty",p,Vector2(28,20))
		_icon("home" if color == ICE else "away",p,Vector2(28,20),Color.WHITE,clampf((health-i*20)/20,0,1))

func _draw_fight() -> void:
	var left := 195 - span/2 + 84 if wide else 91.0
	var right := 390-left
	if wide:
		for x in [left,right]:
			draw_rect(Rect2(x-80,184,160,158),Color("#0c173ce8"))
	else:
		draw_rect(Rect2(0,0,390,143),Color("#0c173cd9"))
	_hp(Vector2(left,212 if wide else 37),"YOU",player_hp,ICE)
	_hp(Vector2(right,212 if wide else 37),Content.RIVALS[stage].name.to_upper(),cousin_hp,PINK)
	_text("%d / 5   •   %s" % [stage+1,YARDS[yard]],Vector2(left,295 if wide else 104),16,ICE,145)
	_text(Content.RULES[rule].name,Vector2(left,325 if wide else 130),18,GOLD,145)
	_text(PERKS[stage],Vector2(right,295 if wide else 104),16,PINK,145)
	_text("%.1f s" % elapsed,Vector2(right,325 if wide else 130),17)
	draw_rect(YARD.grow(1), INK, false, 2)
	if rule == 1:
		draw_circle(YARD.get_center(),64,Color("#7adaff"))
		draw_arc(YARD.get_center(),63,0,TAU,36,Color.WHITE,3)
	var banks := _cover()
	for i in banks.size():
		_icon("bank%d"%i,banks[i],Vector2(64,36))
	for side in ([0,1] if player.y < cousin.y else [1,0]):
		_actor(side)
	for ball in balls:
		draw_circle(ball.pos,ball.radius+2,PINK if ball.enemy else INK)
		draw_circle(ball.pos,ball.radius,Color.WHITE)
	for p in sparkles:
		draw_rect(Rect2(p.pos,Vector2(4,4)),Color("#4982b6"))
	for fx in bursts:
		_icon("burst%d"%mini(2,int(fx.time/0.08)),fx.at,Vector2(40,40))
	_icon("stick",_stick(),Vector2.ONE*STICK_RADIUS*2)
	_icon("thumb",_stick()+joystick_vector*(STICK_RADIUS-STICK_THUMB_RADIUS),Vector2.ONE*STICK_THUMB_RADIUS*2)
	_icon("A",_a(),Vector2.ONE*A_RADIUS*2,Color.WHITE if player_throw_cd <= 0 else Color.GRAY)
	_icon("B",_b(),Vector2.ONE*B_RADIUS*2,Color.WHITE if player_roll_cd <= 0 else Color.GRAY)
	var bar := Vector2(right-45,408) if wide else Vector2(178,714)
	draw_rect(Rect2(bar-Vector2(4,28),Vector2(98,42)),INK)
	draw_rect(Rect2(bar,Vector2(90,9)),Color("#44577c"))
	draw_rect(Rect2(bar,Vector2(charge*90,9)),GOLD)
	_text("CHARGE",bar+Vector2(45,-9),14)

func _actor(side: int) -> void:
	var at := player if side == 0 else cousin
	var look := facing if side == 0 else cousin_facing
	var roll := player_roll_timer if side == 0 else cousin_roll_timer
	var direction := 0 if look.y >= 0 else 2
	if absf(look.x) > absf(look.y):
		direction = 1 if look.x >= 0 else 3
	var row := (0 if side == 0 else stage + 1)*4 + direction
	var frame := int(elapsed*2)%2
	if roll > 0:
		frame = 11 + clampi(int((ROLL_TIME-roll)*12.5),0,2)
	elif hurt[side] > 0:
		frame = 14 if hurt[side] > 0.125 else 15
	elif release[side] > 0:
		frame = 9 if release[side] > 0.10 else 10
	elif side == 1 and ai_goal > 0:
		frame = 8 if ai_charge > ai_goal * 0.8 else 6 + int(ai_hold/0.15)%2
	elif side == 0 and charging:
		frame = 8 if charge >= 1 else 6 + int(elapsed/0.15)%2
	elif moving[side]:
		frame = 2 + int(elapsed/0.095)%4
	draw_circle(at+Vector2(0,5),13,Color("#42366382"))
	var feet := (at+Vector2(0,13)).round()
	draw_texture_rect_region(FAMILY, Rect2(feet-Vector2(32,58),Vector2(64,64)),Rect2(64*frame,64*row,64,64))
	if side == 1 and ai_goal > 0:
		var bar := Vector2(at.x-21,maxf(YARD.position.y+3,at.y-52))
		draw_rect(Rect2(bar,Vector2(42,8)),INK)
		draw_rect(Rect2(bar+Vector2(2,2),Vector2(38*ai_charge/ai_goal,4)),GOLD)
	var aim_look := _aim_direction() if side == 0 else look
	var tip := at + aim_look*30
	var normal := aim_look.orthogonal()
	for layer in 3:
		var radius := 11.0 - layer*2.5
		var color: Color = [Color.WHITE,INK,GOLD if side == 0 else PINK][layer]
		draw_colored_polygon(PackedVector2Array([tip+aim_look*radius,tip-aim_look*radius+normal*radius,tip-aim_look*radius-normal*radius]),color)
