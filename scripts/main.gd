extends Control

# Slice 1: all visuals are explicitly temporary shapes. No final assets.
const WIDTH := 390.0
const HEIGHT := 844.0
const YARD := Rect2(16, 155, 358, 520)
const PLAYER_SPEED := 152.0
const COUSIN_SPEED := 174.0 # HAPPY FEET: only this movement-speed knob differs.
const BASE_BALL_SPEED := 240.0
const SLUSH_MULTIPLIER := 0.68 # Rule applies equally to both combatants.
const BALL_DAMAGE := 16.0
const MAX_HP := 100.0
const ROLL_TIME := 0.24
const ROLL_COOLDOWN := 1.1
const A_CENTER := Vector2(302, 724)
const A_RADIUS := 38.0
const B_CENTER := Vector2(337, 801)
const B_RADIUS := 32.0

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
var sparkles: Array[Dictionary] = []
var ai_flip := 1.0
var ai_flip_timer := 1.0
var joystick_id := -1
var joystick_home := Vector2.ZERO
var joystick_pos := Vector2.ZERO
var joystick_vector := Vector2.ZERO
var a_touch_id := -1
var b_touch_id := -1
var touch_started := false
var previous_throw := false
var previous_dodge := false
var result_text := ""
var elapsed := 0.0
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.randomize()
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(true)

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()

func _process(delta: float) -> void:
	delta = min(delta, 0.05)
	if phase == "fight":
		_update_fight(delta)
	queue_redraw()

func _begin_fight() -> void:
	phase = "fight"
	player = Vector2(110, 475)
	cousin = Vector2(278, 315)
	facing = Vector2.RIGHT
	cousin_facing = Vector2.LEFT
	player_hp = MAX_HP
	cousin_hp = MAX_HP
	player_throw_cd = 0.0
	cousin_throw_cd = 0.65
	player_roll_cd = 0.0
	cousin_roll_cd = 0.0
	player_roll_timer = 0.0
	cousin_roll_timer = 0.0
	_reset_action_input()
	# A keyboard button held through the transition is not a new press.
	previous_throw = Input.is_action_pressed("throw")
	previous_dodge = Input.is_action_pressed("dodge")
	balls.clear()
	sparkles.clear()
	elapsed = 0.0
	ai_flip = 1.0
	ai_flip_timer = 0.8

func _reset_action_input() -> void:
	charge = 0.0
	charging = false
	previous_throw = false
	previous_dodge = false
	a_touch_id = -1
	b_touch_id = -1
	joystick_id = -1
	joystick_home = Vector2.ZERO
	joystick_pos = Vector2.ZERO
	joystick_vector = Vector2.ZERO

func _update_fight(delta: float) -> void:
	elapsed += delta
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
		player = _clamp_to_yard(player + movement * PLAYER_SPEED * delta)
	var throw_down := Input.is_action_pressed("throw") or a_touch_id != -1
	if throw_down and not previous_throw and player_roll_timer <= 0.0:
		charging = true
		charge = 0.0
	if throw_down and charging:
		charge = minf(1.0, charge + delta / 1.0)
	if not throw_down and previous_throw and charging:
		_player_throw()
		charging = false
		charge = 0.0
	previous_throw = throw_down
	var dodge_down := Input.is_action_pressed("dodge") or b_touch_id != -1
	if dodge_down and not previous_dodge and player_roll_cd <= 0.0:
		player_roll_cd = ROLL_COOLDOWN
		player_roll_timer = ROLL_TIME
		player_roll_vector = movement.normalized() if movement.length() > 0.13 else facing
		charging = false
		charge = 0.0
	previous_dodge = dodge_down
	_update_cousin(delta)
	_update_balls(delta)
	for i in range(sparkles.size() - 1, -1, -1):
		sparkles[i]["life"] -= delta
		if sparkles[i]["life"] <= 0.0:
			sparkles.remove_at(i)
	if player_hp <= 0.0:
		_end_game(false)
	elif cousin_hp <= 0.0:
		_end_game(true)

func _player_throw() -> void:
	if player_throw_cd > 0.0 or player_roll_timer > 0.0:
		return
	var amount := charge
	_spawn_ball(player, facing, false, amount)
	player_throw_cd = 0.26 + amount * 0.45

func _update_cousin(delta: float) -> void:
	var toward := player - cousin
	var distance := toward.length()
	if distance > 0.01:
		cousin_facing = toward.normalized()
	ai_flip_timer -= delta
	if ai_flip_timer <= 0.0:
		ai_flip *= -1.0
		ai_flip_timer = rng.randf_range(0.75, 1.65)
	if cousin_roll_timer > 0.0:
		cousin_roll_timer -= delta
		cousin = _clamp_to_yard(cousin + cousin_roll_vector * 390.0 * delta)
	else:
		var desired := Vector2.ZERO
		if distance > 178:
			desired += cousin_facing * 0.85
		elif distance < 107:
			desired -= cousin_facing * 0.75
		desired += Vector2(-cousin_facing.y, cousin_facing.x) * ai_flip * 0.8
		if desired.length() > 0.01:
			cousin = _clamp_to_yard(cousin + desired.normalized() * COUSIN_SPEED * delta)
		for ball in balls:
			if ball["enemy"] and ball["pos"].distance_to(cousin) < 77.0 and cousin_roll_cd <= 0.0:
				if ball["vel"].dot(cousin - ball["pos"]) > 0.0:
					cousin_roll_cd = 2.4
					cousin_roll_timer = ROLL_TIME
					var evade := Vector2(-ball["vel"].y, ball["vel"].x).normalized() * ai_flip
					cousin_roll_vector = evade
					break
	cousin_roll_cd = maxf(0.0, cousin_roll_cd - delta)
	if cousin_throw_cd <= 0.0 and distance < 400:
		var aim_error := rng.randf_range(-0.13, 0.13)
		_spawn_ball(cousin, cousin_facing.rotated(aim_error), true, rng.randf_range(0.0, 0.65))
		cousin_throw_cd = rng.randf_range(0.88, 1.42)

func _spawn_ball(origin: Vector2, direction: Vector2, from_cousin: bool, power: float) -> void:
	var dir := direction.normalized()
	var speed := (BASE_BALL_SPEED + power * 72.0) * SLUSH_MULTIPLIER
	balls.append({
		"pos": origin + dir * 19.0,
		"vel": dir * speed,
		"enemy": not from_cousin,
		"radius": 5.0 + power * 4.0,
		"damage": BALL_DAMAGE + power * 17.0,
		"life": 0.9 + power * 0.75
	})

func _update_balls(delta: float) -> void:
	for i in range(balls.size() - 1, -1, -1):
		var ball := balls[i]
		ball["pos"] += ball["vel"] * delta
		ball["life"] -= delta
		var hit := false
		if ball["enemy"]:
			if cousin_roll_timer <= 0.0 and ball["pos"].distance_to(cousin) < 13.0 + ball["radius"]:
				cousin_hp = maxf(0.0, cousin_hp - ball["damage"])
				hit = true
		else:
			if player_roll_timer <= 0.0 and ball["pos"].distance_to(player) < 13.0 + ball["radius"]:
				player_hp = maxf(0.0, player_hp - ball["damage"])
				hit = true
		if hit:
			for j in range(7):
				sparkles.append({"pos": ball["pos"] + Vector2(rng.randf_range(-15,15),rng.randf_range(-15,15)), "life": 0.22})
		if hit or ball["life"] <= 0.0 or not YARD.grow(-3).has_point(ball["pos"]):
			balls.remove_at(i)

func _end_game(won: bool) -> void:
	phase = "result"
	result_text = "YOU WIN!" if won else "LITTLE COUSIN WINS"
	_reset_action_input()

func _clamp_to_yard(at: Vector2) -> Vector2:
	return Vector2(clampf(at.x, YARD.position.x + 17, YARD.end.x - 17), clampf(at.y, YARD.position.y + 17, YARD.end.y - 17))

func _touch_pos(event_pos: Vector2) -> Vector2:
	var scale := minf(size.x / WIDTH, size.y / HEIGHT)
	var offset := (size - Vector2(WIDTH, HEIGHT) * scale) * 0.5
	return (event_pos - offset) / scale

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var pos := _touch_pos(event.position)
		if event.pressed:
			_touch_down(event.index, pos)
		else:
			_touch_up(event.index)
	elif event is InputEventScreenDrag:
		if event.index == joystick_id:
			joystick_pos = _touch_pos(event.position)
			joystick_vector = ((joystick_pos - joystick_home) / 51.0).limit_length()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var pos := _touch_pos(event.position)
		if event.pressed:
			_touch_down(1000, pos)
		else:
			_touch_up(1000)
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and joystick_id == 1000:
		joystick_pos = _touch_pos(event.position)
		joystick_vector = ((joystick_pos - joystick_home) / 51.0).limit_length()
	if event is InputEventKey and event.pressed and not event.echo:
		if phase == "menu" and (event.keycode == KEY_ENTER or event.keycode == KEY_SPACE):
			phase = "card"
		elif phase == "card" and (event.keycode == KEY_ENTER or event.keycode == KEY_SPACE):
			_begin_fight()
		elif phase == "result" and (event.keycode == KEY_ENTER or event.keycode == KEY_SPACE):
			phase = "menu"

func _touch_down(id: int, pos: Vector2) -> void:
	if phase == "menu":
		phase = "card"
	elif phase == "card":
		_begin_fight()
	elif phase == "result":
		phase = "menu"
	elif phase == "fight":
		if pos.y >= 676 and pos.x < 185 and joystick_id == -1:
			joystick_id = id
			joystick_home = Vector2(91, 755)
			joystick_pos = pos
			joystick_vector = ((pos - joystick_home) / 51.0).limit_length()
		elif pos.distance_squared_to(A_CENTER) <= A_RADIUS * A_RADIUS:
			if a_touch_id == -1:
				a_touch_id = id
		elif pos.distance_squared_to(B_CENTER) <= B_RADIUS * B_RADIUS:
			if b_touch_id == -1:
				b_touch_id = id

func _touch_up(id: int) -> void:
	if id == joystick_id:
		joystick_id = -1
		joystick_vector = Vector2.ZERO
	if id == a_touch_id:
		a_touch_id = -1
	if id == b_touch_id:
		b_touch_id = -1

func _draw() -> void:
	var scale := minf(size.x / WIDTH, size.y / HEIGHT)
	var origin := (size - Vector2(WIDTH, HEIGHT) * scale) * 0.5
	draw_set_transform(origin, 0.0, Vector2.ONE * scale)
	draw_rect(Rect2(0,0,WIDTH,HEIGHT), Color("#d9f3fc"))
	if phase == "menu":
		_draw_menu()
	elif phase == "card":
		_draw_card()
	elif phase == "fight":
		_draw_fight()
	else:
		_draw_result()
	_draw_label("PLACEHOLDER ART / NOT FINAL", Vector2(195, 835), 12, Color("#31516b"), HORIZONTAL_ALIGNMENT_CENTER)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _rect(rect: Rect2, color: Color) -> void:
	draw_rect(rect, color)

func _draw_label(message: String, where: Vector2, font_size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font := ThemeDB.fallback_font
	var width := 0.0
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		width = font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x * 0.5
	draw_string(font, Vector2(where.x - width, where.y), message, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

func _draw_button(label: String, rect: Rect2) -> void:
	_rect(rect.grow(4), Color("#19354a"))
	_rect(rect, Color("#ffda70"))
	_draw_label(label, rect.get_center() + Vector2(0,7), 21, Color("#1f3949"), HORIZONTAL_ALIGNMENT_CENTER)

func _draw_menu() -> void:
	_rect(Rect2(24,185,342,440),Color("#274d69"))
	_rect(Rect2(30,191,330,428),Color("#f6fdff"))
	_draw_label("GRANDMA'S", Vector2(195,279), 38,Color("#1b4b67"), HORIZONTAL_ALIGNMENT_CENTER)
	_draw_label("HOUSE RULES", Vector2(195,325), 37,Color("#1b4b67"), HORIZONTAL_ALIGNMENT_CENTER)
	_draw_label("A SNOWBALL DUEL", Vector2(195,375), 19,Color("#367595"), HORIZONTAL_ALIGNMENT_CENTER)
	_draw_button("PLAY",Rect2(85,453,220,66))
	_draw_label("SLICE 1: LITTLE COUSIN",Vector2(195,573),16,Color("#23536d"), HORIZONTAL_ALIGNMENT_CENTER)
	_draw_label("Tap PLAY / Enter",Vector2(195,698),17,Color("#21536c"), HORIZONTAL_ALIGNMENT_CENTER)

func _draw_card() -> void:
	_rect(Rect2(18,175,354,466), Color("#254c69"))
	_rect(Rect2(24,181,342,454), Color("#ffffff"))
	_draw_label("HOUSE RULE #1",Vector2(195,235),23,Color("#2c607c"),HORIZONTAL_ALIGNMENT_CENTER)
	_draw_label("SLUSHY SNOW",Vector2(195,308),32,Color("#17405d"),HORIZONTAL_ALIGNMENT_CENTER)
	_draw_label("Snowballs fly SLOWER",Vector2(195,355),19,Color("#305c75"),HORIZONTAL_ALIGNMENT_CENTER)
	_draw_label("for BOTH fighters.",Vector2(195,384),19,Color("#305c75"),HORIZONTAL_ALIGNMENT_CENTER)
	_rect(Rect2(40,420,310,2),Color("#c7dce8"))
	_draw_label("LITTLE COUSIN PERK",Vector2(195,468),20,Color("#305c75"),HORIZONTAL_ALIGNMENT_CENTER)
	_draw_label("HAPPY FEET",Vector2(195,506),29,Color("#d75e5a"),HORIZONTAL_ALIGNMENT_CENTER)
	_draw_label("Moves faster between throws.",Vector2(195,542),17,Color("#305c75"),HORIZONTAL_ALIGNMENT_CENTER)
	_draw_button("START DUEL",Rect2(85,568,220,50))
	_draw_label("Tap card / Enter",Vector2(195,695),16,Color("#2b5b76"),HORIZONTAL_ALIGNMENT_CENTER)

func _draw_fight() -> void:
	_rect(Rect2(0,0,390,148),Color("#1d4763"))
	_draw_label("YOU",Vector2(21,33),17,Color.WHITE)
	_draw_label("LITTLE COUSIN",Vector2(235,33),16,Color.WHITE)
	_rect(Rect2(19,45,146,20),Color("#0e283e"))
	_rect(Rect2(225,45,146,20),Color("#0e283e"))
	_rect(Rect2(22,48,140.0 * player_hp / MAX_HP,14),Color("#63d4d1"))
	_rect(Rect2(228,48,140.0 * cousin_hp / MAX_HP,14),Color("#ff8d86"))
	_draw_label("SLUSHY SNOW  |  BOTH: SLOW BALLS",Vector2(195,91),15,Color("#e7faff"),HORIZONTAL_ALIGNMENT_CENTER)
	_draw_label("COUSIN: HAPPY FEET",Vector2(195,119),14,Color("#ffdf95"),HORIZONTAL_ALIGNMENT_CENTER)
	_rect(YARD.grow(4),Color("#286385"))
	_rect(YARD,Color("#edfbfd"))
	for x in range(6):
		for y in range(9):
			if (x+y) % 2 == 0:
				_rect(Rect2(24 + x*60,162+y*56,56,52),Color("#e4f5f9"))
	for x in range(9):
		_rect(Rect2(21 + x*42,158,22,7),Color("#81b5c8"))
		_rect(Rect2(21 + x*42,662,22,7),Color("#81b5c8"))
	_draw_tree(Vector2(49,214))
	_draw_tree(Vector2(343,618))
	_draw_character(player,Color("#58bccc"),facing,player_roll_timer > 0.0)
	_draw_character(cousin,Color("#f27f7c"),cousin_facing,cousin_roll_timer > 0.0)
	for ball in balls:
		_rect(Rect2(ball["pos"] - Vector2.ONE * (ball["radius"]+2),Vector2.ONE*(ball["radius"]+2)*2),Color("#377ba0"))
		_rect(Rect2(ball["pos"] - Vector2.ONE * ball["radius"],Vector2.ONE*ball["radius"]*2),Color("#ffffff"))
	for p in sparkles:
		_rect(Rect2(p["pos"],Vector2(4,4)),Color("#7bcbdc"))
	_rect(Rect2(0,680,390,150),Color("#b3e4f2"))
	draw_arc(Vector2(91,755),54,0,TAU,32,Color("#356b88"),4)
	draw_circle(Vector2(91,755),42,Color("#d8f6fb"))
	draw_circle(Vector2(91,755)+joystick_vector*33.0,19,Color("#4c9aaf"))
	draw_circle(A_CENTER,A_RADIUS,Color("#174a6a"))
	draw_circle(A_CENTER,A_RADIUS - 4.0,Color("#f9cf6a"))
	_draw_label("A",Vector2(302,733),31,Color("#1b4561"),HORIZONTAL_ALIGNMENT_CENTER)
	draw_circle(B_CENTER,B_RADIUS,Color("#174a6a"))
	draw_circle(B_CENTER,B_RADIUS - 3.0,Color("#ee9a91"))
	_draw_label("B",Vector2(337,809),26,Color("#1b4561"),HORIZONTAL_ALIGNMENT_CENTER)
	_draw_label("MOVE",Vector2(90,703),14,Color("#1c5271"),HORIZONTAL_ALIGNMENT_CENTER)
	_draw_label("THROW",Vector2(302,675),14,Color("#1c5271"),HORIZONTAL_ALIGNMENT_CENTER)
	_draw_label("ROLL",Vector2(260,808),14,Color("#1c5271"),HORIZONTAL_ALIGNMENT_CENTER)
	_rect(Rect2(192,775,67,12),Color("#315974"))
	_rect(Rect2(194,777,63*charge,8),Color("#f5bd57"))

func _draw_tree(at: Vector2) -> void:
	_rect(Rect2(at+Vector2(-5,2),Vector2(10,17)),Color("#a16c54"))
	_rect(Rect2(at+Vector2(-18,-14),Vector2(36,25)),Color("#46b2aa"))
	_rect(Rect2(at+Vector2(-11,-19),Vector2(23,7)),Color.WHITE)

func _draw_character(at: Vector2, color: Color, look: Vector2, rolling: bool) -> void:
	var alpha := 0.5 if rolling else 1.0
	var col := color
	col.a = alpha
	_rect(Rect2(at+Vector2(-13,11),Vector2(27,8)),Color(0.28,0.53,0.64,0.45))
	_rect(Rect2(at-Vector2(15,15),Vector2(30,30)),Color("#224b64"))
	_rect(Rect2(at-Vector2(12,12),Vector2(24,24)),col)
	_rect(Rect2(at+Vector2(-7,-4),Vector2(5,5)),Color("#173d56"))
	_rect(Rect2(at+Vector2(3,-4),Vector2(5,5)),Color("#173d56"))
	_rect(Rect2(at + look*15.0 - Vector2(3,3),Vector2(6,6)),Color("#ffffff"))

func _draw_result() -> void:
	_rect(Rect2(24,211,342,380),Color("#1f4e6c"))
	_rect(Rect2(31,218,328,366),Color("#f9feff"))
	_draw_label(result_text,Vector2(195,325),26,Color("#204e6a"),HORIZONTAL_ALIGNMENT_CENTER)
	_draw_label("YOU: %d  |  COUSIN: %d" % [ceili(player_hp), ceili(cousin_hp)],Vector2(195,384),17,Color("#3a6780"),HORIZONTAL_ALIGNMENT_CENTER)
	_draw_button("BACK TO MENU",Rect2(74,462,242,61))
	_draw_label("Tap / Enter",Vector2(195,655),17,Color("#285d79"),HORIZONTAL_ALIGNMENT_CENTER)
