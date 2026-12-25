extends SceneTree

# Fixed-tick logic regressions; real browser/device acceptance remains independent.
const DT := 1.0 / 60.0
var failures: Array[String] = []
var game: Control

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)

func _step(count: int) -> void:
	for i in range(count):
		if game.phase != "fight":
			break
		game._update_fight(DT)

func _begin() -> void:
	game.rng.seed = 12345
	game._begin_fight()

func _touch(id: int, point: Vector2, pressed: bool) -> void:
	# Feed the same screen-touch input path as the game, including canvas scaling.
	var scale := minf(game.size.x / 390.0, game.size.y / 844.0)
	var offset := (game.size - Vector2(390, 844) * scale) * 0.5
	var event := InputEventScreenTouch.new()
	event.index = id
	event.position = offset + point * scale
	event.pressed = pressed
	game._input(event)

func _player_ball() -> Dictionary:
	for ball in game.balls:
		if ball["enemy"]:
			return ball
	_check(false, "expected a player projectile from normal throw input")
	return {"vel": Vector2.ZERO, "radius": 0.0, "damage": 0.0, "life": 0.0}

func _test_reset() -> void:
	_begin()
	_touch(11, Vector2(91, 755), true)
	_touch(12, Vector2(302, 724), true)
	_step(2)
	_touch(13, Vector2(337, 801), true)
	_step(1)
	_check(game.previous_throw and game.previous_dodge, "fixture must set both action edges")
	game._end_game(false)
	game._touch_down(50, Vector2(195, 499))
	game._touch_down(50, Vector2(195, 490))
	game._touch_down(50, Vector2(195, 580))
	_check(game.phase == "fight", "new duel through menu/card")
	_check(not game.previous_throw and not game.previous_dodge, "new duel must clear action edges")
	_check(game.a_touch_id == -1 and game.b_touch_id == -1 and game.joystick_id == -1, "new duel must clear touch ownership")
	_check(not game.charging and is_zero_approx(game.charge) and game.joystick_vector == Vector2.ZERO, "new duel must clear charge and joystick")
	_touch(21, Vector2(302, 724), true)
	_step(2)
	_check(game.charging, "first new A press must charge")
	_touch(21, Vector2(302, 724), false)
	_step(1)
	_player_ball()
	_touch(22, Vector2(337, 801), true)
	_step(1)
	_check(game.player_roll_timer > 0.0, "first new B press must roll")
	_touch(22, Vector2(337, 801), false)
	# A held physical button from the previous duel must not create a new edge.
	Input.action_press("throw")
	Input.action_press("dodge")
	_begin()
	_step(2)
	_check(not game.charging and game.player_roll_timer <= 0.0, "held keyboard actions must wait for release")
	Input.action_release("throw")
	Input.action_release("dodge")
	_step(1)
	Input.action_press("throw")
	_step(2)
	_check(game.charging, "fresh keyboard A action must charge")
	Input.action_release("throw")
	_step(1)
	_player_ball()
	Input.action_press("dodge")
	_step(1)
	_check(game.player_roll_timer > 0.0, "fresh keyboard B action must roll")
	Input.action_release("dodge")

func _test_hitboxes() -> void:
	for viewport in [Vector2(390, 844), Vector2(1280, 720)]:
		_begin()
		game.size = viewport
		# Points inside old rectangles but outside the visible circles, and off-canvas.
		for point in [Vector2(260, 690), Vector2(340, 685), Vector2(260, 790), Vector2(385, 820), Vector2(400, 724)]:
			_touch(31, point, true)
			_check(game.a_touch_id == -1 and game.b_touch_id == -1, "off-circle touch activated A/B at %s in %s" % [point, viewport])
			_touch(31, point, false)
		_touch(32, Vector2(302, 724), true)
		_check(game.a_touch_id == 32 and game.b_touch_id == -1, "visible A midpoint")
		_touch(33, Vector2(303, 730), true)
		_check(game.a_touch_id == 32 and game.b_touch_id == -1, "second A touch must not fall through to B")
		_touch(34, Vector2(337, 801), true)
		_check(game.b_touch_id == 34, "visible B midpoint supports simultaneous A/B")
		_touch(32, Vector2(302, 724), false)
		_touch(34, Vector2(337, 801), false)

func _test_charge_aim_and_roll() -> void:
	_begin()
	# Normal movement input establishes facing; firing takes place after movement stops.
	Input.action_press("move_up")
	_step(3)
	Input.action_release("move_up")
	_check(game.facing.is_equal_approx(Vector2.UP), "movement must establish facing")
	_touch(41, Vector2(302, 724), true)
	_step(1)
	_touch(41, Vector2(302, 724), false)
	_step(1)
	var quick := _player_ball().duplicate()
	_check((quick["vel"] as Vector2).normalized().is_equal_approx(Vector2.UP), "tap aim must follow last facing")
	_check(absf((quick["vel"] as Vector2).length() - (240.0 + DT * 72.0) * 0.68) < 0.02, "tap must use slush speed")
	_begin()
	Input.action_press("move_left")
	_step(3)
	Input.action_release("move_left")
	_touch(42, Vector2(302, 724), true)
	_step(60)
	_check(game.charging and game.charge > 0.98, "hold must build full charge before release")
	_touch(42, Vector2(302, 724), false)
	_step(1)
	var charged := _player_ball()
	_check((charged["vel"] as Vector2).normalized().is_equal_approx(Vector2.LEFT), "charged aim must follow facing")
	_check(charged["radius"] > quick["radius"] and charged["damage"] > quick["damage"], "hold must create larger harder snowball")
	_check((charged["vel"] as Vector2).length() * charged["life"] > (quick["vel"] as Vector2).length() * quick["life"], "hold must travel farther than tap")
	_begin()
	var start: Vector2 = game.player
	var hp: float = game.player_hp
	_touch(43, Vector2(337, 801), true)
	_step(1)
	_check(game.player_roll_timer > 0.0 and game.player_roll_cd > 0.0, "B must start roll and cooldown")
	# A rival projectile passes directly through the rolling player.
	game._spawn_ball(game.player - Vector2.RIGHT * 19.0, Vector2.RIGHT, true, 0.0)
	_step(1)
	_check(game.player_hp == hp, "rolling player must evade a direct projectile")
	_step(10)
	_check(game.player.x - start.x > 60.0, "roll must displace player along facing")
	_step(65)
	_check(game.player_roll_timer <= 0.0, "holding B must not retrigger on cooldown expiry")
	_touch(43, Vector2(337, 801), false)
	_step(1)
	_touch(44, Vector2(337, 801), true)
	_step(1)
	_check(game.player_roll_timer > 0.0, "fresh B press after cooldown must roll")
	_touch(44, Vector2(337, 801), false)

func _test_ai_win() -> void:
	_begin()
	var hits := 0
	var before: float = game.player_hp
	var start: Vector2 = game.cousin
	var moved := false
	var saw_projectile := false
	# No injected rival shots, health writes, or player inputs. Real seeded AI updates.
	for i in range(60 * 120):
		if game.phase != "fight":
			break
		_step(1)
		for ball in game.balls:
			if not ball["enemy"]:
				saw_projectile = true
		if game.player_hp < before:
			hits += 1
			before = game.player_hp
		moved = moved or game.cousin.distance_to(start) > 10.0
	_check(moved and saw_projectile and hits > 1, "AI must move, throw and land multiple real projectiles")
	_check(game.player_hp == 0.0 and game.phase == "result" and game.result_text == "LITTLE COUSIN WINS", "AI must win through real collisions")
	print("AI WIN evidence: hits=%d HP=%s time=%.2fs" % [hits, game.player_hp, game.elapsed])
	game._touch_down(50, Vector2(195, 499))
	_check(game.phase == "menu", "loss returns to menu")

func _test_player_win() -> void:
	_begin()
	# Controlled close-range collision fixture; health is never assigned.
	game.cousin_throw_cd = 999.0
	game.cousin_roll_cd = 999.0
	for shot in range(8):
		if game.phase != "fight":
			break
		game.cousin = game.player + Vector2.RIGHT * 28.0
		_touch(51, Vector2(302, 724), true)
		_step(1)
		_touch(51, Vector2(302, 724), false)
		_step(1)
		_step(30)
	_check(game.cousin_hp == 0.0 and game.phase == "result" and game.result_text == "YOU WIN!", "player projectiles must win controlled collision fixture")
	game._touch_down(50, Vector2(195, 499))
	_check(game.phase == "menu", "win returns to menu")

func _run() -> void:
	var packed := load("res://scenes/Main.tscn") as PackedScene
	if packed == null:
		push_error("scene missing")
		quit(1)
		return
	game = packed.instantiate()
	root.add_child(game)
	game.set_process(false)
	await process_frame
	_check(game.phase == "menu", "must open menu")
	game._touch_down(50, Vector2(195, 490))
	_check(game.phase == "card", "menu must reach rules card")
	game._touch_down(50, Vector2(195, 580))
	_check(game.phase == "fight", "card must start duel")
	_check(game.player_hp == 100.0 and game.cousin_hp == 100.0, "both fighters need health")
	game._spawn_ball(game.player, Vector2.RIGHT, false, 0.0)
	game._spawn_ball(game.cousin, Vector2.LEFT, true, 0.0)
	var player_speed := (game.balls[0]["vel"] as Vector2).length()
	var ai_speed := (game.balls[1]["vel"] as Vector2).length()
	_check(absf(player_speed - ai_speed) < 0.01 and absf(player_speed - 240.0 * 0.68) < 0.01, "Slushy Snow must slow both equally")
	_test_reset()
	_test_hitboxes()
	_test_charge_aim_and_roll()
	_test_ai_win()
	_test_player_win()
	game.queue_free()
	if failures.is_empty():
		print("SLICE1 SMOKE PASS: menu/card/duel, equal slush, clean restart, touch circles at both sizes, tap/hold, aim, dodge, collision wins, menu return")
		quit(0)
	else:
		print("SLICE1 SMOKE FAIL: %d regression failures" % failures.size())
		quit(1)
