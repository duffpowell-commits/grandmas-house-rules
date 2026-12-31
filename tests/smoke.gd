extends SceneTree

# Fixed-tick logic regressions; real browser/device acceptance remains independent.
const DT := 1.0 / 60.0
var dodges := 0
var seen := 0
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
	if game.size.x > game.size.y:
		event.position = game.size * 0.5 + (point - Vector2(195,415)) * minf(game.size.x/730,game.size.y/560)
	event.pressed = pressed
	game._input(event)

func _player_ball() -> Dictionary:
	for ball in game.balls:
		if not ball["enemy"]:
			return ball
	_check(false, "expected a player projectile from normal throw input")
	return {"vel": Vector2.ZERO, "radius": 0.0, "damage": 0.0, "life": 0.0}

func _test_reset() -> void:
	_begin()
	_touch(11, game._stick(), true)
	_touch(12, game._a(), true)
	_step(2)
	_touch(13, game._b(), true)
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
	_touch(21, game._a(), true)
	_step(2)
	_check(game.charging, "first new A press must charge")
	_touch(21, game._a(), false)
	_step(1)
	_player_ball()
	_touch(22, game._b(), true)
	_step(1)
	_check(game.player_roll_timer > 0.0, "first new B press must roll")
	_touch(22, game._b(), false)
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
	for viewport in [Vector2(360,640), Vector2(390,844), Vector2(412,780), Vector2(844,390), Vector2(667,375), Vector2(1280,720)]:
		_begin()
		game.size = viewport
		var is_wide: bool = viewport.x > viewport.y
		var span: float = minf(1100, viewport.x / minf(viewport.x/730,viewport.y/560)) if is_wide else 390.0
		var a := Vector2(195 + span/2 - 60,512) if is_wide else Vector2(334,737)
		var b := Vector2(195 + span/2 - 132,612) if is_wide else Vector2(238,793)
		var stick := Vector2(195 - span/2 + 88,590) if is_wide else Vector2(83,760)
		_check(game._a().is_equal_approx(a) and game._b().is_equal_approx(b) and game._stick().is_equal_approx(stick), "approved control placement " + str(viewport))
		_check(game.A_RADIUS == 51 and game.B_RADIUS == 43 and game.STICK_RADIUS == 75 and game.STICK_TRAVEL == 62 and game.STICK_THUMB_RADIUS == 28, "approved control sizes")
		for spec in [[stick,75.0],[a,51.0],[b,43.0]]:
			var center: Vector2 = spec[0]
			var r: float = spec[1]
			var bounds := Rect2(center - Vector2.ONE*r,Vector2.ONE*r*2)
			var screen_bounds := Rect2(game.origin + bounds.position*game.zoom,bounds.size*game.zoom)
			_check(Rect2(Vector2.ZERO,viewport).encloses(screen_bounds), "control stays wholly on-screen")
			_check(not bounds.intersects(game.YARD), "control does not obscure duel yard")
		var mute_bounds := Rect2(game.origin + game.MUTE_RECT.position*game.zoom,game.MUTE_RECT.size*game.zoom)
		_check(Rect2(Vector2.ZERO,viewport).encloses(mute_bounds) and not game.MUTE_RECT.intersects(game.CONTINUE_RECT),"menu mute fits beside existing choices")
		# Preserve transparent corners, including the outer part of each new badge.
		for point in [a+Vector2(46,46),b+Vector2(39,39),a-Vector2(49,49),b-Vector2(41,41)]:
			_touch(31, point, true)
			_check(game.a_touch_id == -1 and game.b_touch_id == -1, "transparent corner at %s in %s" % [point, viewport])
			_touch(31, point, false)
		# Actual atlas opacity inside the new, larger footprint (previous radii 38/32).
		_touch(35,a+Vector2(-40,-36),true)
		_touch(36,b+Vector2(-28,-36),true)
		_check(game.a_touch_id == 35 and game.b_touch_id == 36,"enlarged opaque badge area " + str(viewport))
		_touch(35,a,false)
		_touch(36,b,false)
		_touch(38,stick+Vector2(73,0),true)
		_check(game.joystick_id == 38 and game.joystick_vector.is_equal_approx(Vector2.RIGHT),"enlarged stick edge and full travel")
		_touch(32, a, true)
		_check(game.a_touch_id == 32 and game.b_touch_id == -1, "stick + visible A midpoint")
		_touch(33, a + Vector2(1,6), true)
		_check(game.a_touch_id == 32 and game.b_touch_id == -1, "second A touch must not fall through to B")
		_touch(34, b, true)
		_check(game.b_touch_id == 34 and game.joystick_id == 38, "simultaneous stick/A/B")
		_touch(32, a, false)
		_touch(34, b, false)
		_touch(38,stick,false)
		_check(game.joystick_vector == Vector2.ZERO and game.a_touch_id == -1 and game.b_touch_id == -1, "all enlarged touch ownership clears")
		_touch(39,stick+Vector2(76,0),true)
		_check(game.joystick_id == -1, "outside enlarged stick remains inactive")
		_touch(39,stick,false)

func _test_aim_assist() -> void:
	game.size = Vector2(390,844)
	game.rule = 4
	for angle in [-180.0,-90.0,-24.0,-23.1,-23.0,-22.9,-12.0,0.0,12.0,22.9,23.0,23.1,24.0,90.0,180.0]:
		_begin()
		game.player = Vector2(195,415)
		game.facing = Vector2.RIGHT
		game.cousin_throw_cd = 999
		game.cousin_roll_cd = 999
		var target := Vector2.RIGHT.rotated(deg_to_rad(angle))
		game.cousin = game.player + target*140
		_touch(44, game._a(), true)
		_step(2)
		# Hold remains normal. Fix rival location at release to test exact boundary.
		game.cousin = game.player + target*140
		var expected := target if absf(angle) <= 23.0 else Vector2.RIGHT
		_check(game._aim_direction().is_equal_approx(expected), "aim arrow at %.1f degrees" % angle)
		_touch(44, game._a(), false)
		_step(1)
		var ball := _player_ball()
		_check((ball.vel as Vector2).normalized().is_equal_approx(expected), "actual release at %.1f degrees" % angle)
		_check(game.facing == Vector2.RIGHT, "assist must not mutate facing")
	_begin()
	game.player = Vector2(195,415)
	game.cousin = game.player + Vector2.RIGHT.rotated(deg_to_rad(20))*140
	_touch(43,game._b(),true)
	_step(1)
	_check(game.player_roll_vector == Vector2.RIGHT and game.player_roll_timer > 0,"roll follows movement, not assisted aim")
	_touch(43,game._b(),false)
	game.cousin = game.player
	_check(game._aim_direction() == game.facing, "coincident fighters keep facing")
	game.rule = 0
	print("Aim assist: 15 signed angles including 22.9/23.0/23.1, real releases, arrow, roll, coincident target")

func _test_audio_and_copy() -> void:
	game.phase = "menu"
	game.jam_audio.muted = false
	_check(game.jam_audio.music.stream.loop, "music is configured to loop")
	# This game's test instance never writes settings or real scores.
	_touch(54, game.MUTE_RECT.get_center(), true)
	_check(game.jam_audio.muted and not game.jam_audio.music.playing, "menu mute stops music")
	await create_timer(0.12).timeout
	_touch(54,game.MUTE_RECT.get_center(),false)
	_touch(55,game.MUTE_RECT.get_center(),true)
	_check(not game.jam_audio.muted and game.jam_audio.music.playing, "menu unmute resumes music")
	await create_timer(0.12).timeout
	_touch(55,game.MUTE_RECT.get_center(),false)
	game._run_start(false)
	game._begin_fight()
	var m := InputEventKey.new()
	m.physical_keycode = KEY_M
	m.pressed = true
	game._input(m)
	_check(not game.jam_audio.muted, "no third action in fight")
	# Cold instance roundtrip with a unique isolated preference file.
	var test_path := "user://winter_audio_test_%d.cfg" % OS.get_process_id()
	var first = game.JamAudio.new()
	first.prefs_path = test_path
	root.add_child(first)
	_check(not first.muted and not first.activated and not first.music.playing, "fresh settings and no autoplay")
	first.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	first.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	_check(not first.activated and not first.music.playing, "focus changes before a gesture never start music")
	first.activate()
	_check(first.music.playing,"gesture starts music")
	# Leaving the game (other tab, locked phone) pauses; coming back resumes.
	for pair in [[Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_FOCUS_IN], [Node.NOTIFICATION_APPLICATION_PAUSED, Node.NOTIFICATION_APPLICATION_RESUMED]]:
		first.notification(pair[0])
		_check(first.music.stream_paused, "leaving the game pauses music")
		first.cue("hit")
		_check(not first.players["hit"].playing, "no sound cue while away")
		first.notification(pair[1])
		_check(not first.music.stream_paused and first.music.playing, "returning resumes music")
	# A press always means the player is here, even if focus-in was never sent.
	first.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	first.activate()
	_check(not first.music.stream_paused and first.music.playing, "a press resumes music without focus-in")
	# Overlapping reasons to be away: one of them ending is not a return.
	# Each step is [event, document.hidden at that moment, should be silent].
	for steps in [
		# Click outside the frame, switch tab away and back, then re-enter.
		[["blur",false,true],["visibilitychange",true,true],["visibilitychange",false,true],["focus",false,false]],
		# Focus reported before the page is visible again.
		[["visibilitychange",true,true],["blur",true,true],["focus",true,true],["visibilitychange",false,false]],
		# Hidden and shown with no blur at all.
		[["visibilitychange",true,true],["visibilitychange",false,false]],
	]:
		for step in steps:
			first._page_event(step[0], step[1])
			_check(first.music.stream_paused == step[2], "overlap %s: %s hidden=%s" % [steps.map(func(s): return s[0]), step[0], step[1]])
			first.cue("hit")
			_check(first.players["hit"].playing != step[2], "overlap cue: %s hidden=%s" % [step[0], step[1]])
	# Engine focus or resume cannot override a hidden page or a lost frame focus.
	for back in [Node.NOTIFICATION_APPLICATION_FOCUS_IN, Node.NOTIFICATION_APPLICATION_RESUMED]:
		first._page_event("visibilitychange", true)
		first.notification(back)
		_check(first.music.stream_paused, "engine return while the page is hidden stays silent")
		first._page_event("visibilitychange", false)
		_check(not first.music.stream_paused, "shown again after engine return resumes")
		first._page_event("blur", false)
		first.notification(back)
		_check(first.music.stream_paused, "engine return while the frame is unfocused stays silent")
		first._page_event("focus", false)
	# Paused and unfocused natively: both have to end, in either order.
	for order in [[Node.NOTIFICATION_APPLICATION_FOCUS_IN, Node.NOTIFICATION_APPLICATION_RESUMED], [Node.NOTIFICATION_APPLICATION_RESUMED, Node.NOTIFICATION_APPLICATION_FOCUS_IN]]:
		first.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		first.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		first.notification(order[0])
		_check(first.music.stream_paused, "one of two native returns stays silent")
		first.notification(order[1])
		_check(not first.music.stream_paused, "both native returns resume")
	# A real press is genuine input: it ends lost focus, but not a hidden page.
	first._page_event("blur", false)
	first._page_event("visibilitychange", true)
	first.activate()
	_check(first.music.stream_paused, "a press cannot unpause a hidden page")
	first._page_event("blur", true)
	first._page_event("visibilitychange", false)
	_check(first.music.stream_paused, "shown but unfocused waits for input")
	first.activate()
	_check(not first.music.stream_paused and first.music.playing, "a press resumes after click-away and tab return")
	for cue in ["throw","hit","roll","win","lose"]:
		first.cue(cue)
		_check(first.players[cue].playing, "sound cue " + cue)
	# Let the mixer own the streams before stopping them (headless driver too).
	await create_timer(0.24).timeout
	first.toggle()
	_check(first.muted and not first.music.playing,"mute stops loop")
	for cue in first.players:
		_check(not first.players[cue].playing, "mute stops " + cue)
		first.cue(cue)
		_check(not first.players[cue].playing, "mute suppresses " + cue)
	first.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	first.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	_check(first.muted and not first.music.playing, "leaving and returning stays muted")
	await create_timer(0.15).timeout
	first.free()
	var second = game.JamAudio.new()
	second.prefs_path = test_path
	root.add_child(second)
	second.activate()
	_check(second.muted and not second.music.playing,"fresh instance remembers muted state")
	second.toggle()
	_check(second.music.playing,"unmute restores sound")
	await create_timer(0.10).timeout
	second.stop_all()
	await create_timer(0.15).timeout
	second.free()
	var third = game.JamAudio.new()
	third.prefs_path = test_path
	root.add_child(third)
	_check(not third.muted and not third.music.playing,"fresh instance remembers unmuted state without autoplay")
	third.free()
	_check(DirAccess.remove_absolute(test_path) == OK,"isolated audio fixture cleanup")
	for count in [0,1,2,5]:
		game.wins = count
		var expected := "%d %s" % [count, "win" if count == 1 else "wins"]
		_check(game._result_summary().begins_with(expected + "   •"),"result pluralization")
	for card in game.Content.RULES + game.Content.RIVALS:
		_check(not "px/s" in card.card and not " s " in card.card and not "%" in card.card and not "aim error" in card.card,"plain words card: "+card.name)
	print("Audio: 5 cues, first gesture, menu-only mute, cold mute/unmute, pause when away; singular/plural and 11 cards")

func _test_charge_aim_and_roll() -> void:
	game.size = Vector2(390,844)
	_begin()
	# Normal movement input establishes facing; firing takes place after movement stops.
	Input.action_press("move_up")
	_step(3)
	Input.action_release("move_up")
	_check(game.facing.is_equal_approx(Vector2.UP), "movement must establish facing")
	_touch(41, game._a(), true)
	_step(1)
	_touch(41, game._a(), false)
	_step(1)
	var quick := _player_ball().duplicate()
	_check((quick["vel"] as Vector2).normalized().is_equal_approx(Vector2.UP), "tap aim must follow last facing")
	_check(absf((quick["vel"] as Vector2).length() - (240.0 + DT * 72.0) * 0.68) < 0.02, "tap must use slush speed")
	_begin()
	Input.action_press("move_left")
	_step(3)
	Input.action_release("move_left")
	_touch(42, game._a(), true)
	_step(60)
	_check(game.charging and game.charge > 0.98, "hold must build full charge before release")
	_touch(42, game._a(), false)
	_step(1)
	var charged := _player_ball()
	_check((charged["vel"] as Vector2).normalized().is_equal_approx(Vector2.LEFT), "charged aim must follow facing")
	_check(charged["radius"] > quick["radius"] and charged["damage"] > quick["damage"], "hold must create larger harder snowball")
	_check((charged["vel"] as Vector2).length() * charged["life"] > (quick["vel"] as Vector2).length() * quick["life"], "hold must travel farther than tap")
	_begin()
	var start: Vector2 = game.player
	var hp: float = game.player_hp
	_touch(43, game._b(), true)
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
	_touch(43, game._b(), false)
	_step(1)
	_touch(44, game._b(), true)
	_step(1)
	_check(game.player_roll_timer > 0.0, "fresh B press after cooldown must roll")
	_touch(44, game._b(), false)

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
			if ball["enemy"]:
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

func _test_result_throw_burst() -> void:
	# Called immediately after a projectile win. Exercise overlapping ui_accept
	# bindings too, including a burst that lasts longer than the initial guard.
	var score: int = game.points
	var round_index: int = game.stage
	var controls := InputMap.action_get_events("throw")
	for index in 8:
		var event: InputEvent = controls[index % controls.size()].duplicate()
		event.pressed = true
		game._input(event)
		event.pressed = false
		game._input(event)
		_check(game.phase == "result" and game.stage == round_index and game.points == score,
			"rapid throw skipped victory at tap %d (phase %s)" % [index+1,game.phase])
		if game.phase != "result":
			return
		for tick in 20:
			game._process(DT)
	for tick in 20:
		game._process(DT)
	_check(game.phase == "result", "quiet time must not auto-advance")
	var confirm: InputEvent = controls[0].duplicate()
	# A release from a held throw ends the burst only after another quiet gap.
	confirm.pressed = false
	game._input(confirm)
	confirm.pressed = true
	game._input(confirm)
	_check(game.phase == "result", "held throw release must not arm immediate confirmation")
	confirm.pressed = false
	game._input(confirm)
	for tick in 40:
		game._process(DT)
	confirm.pressed = true
	game._input(confirm)
	_check(game.phase == "card" and game.stage == round_index + 1, "fresh throw confirms once after pause")


	print("Victory guard: 8 taps across J/Z/Space/pad A, held release, fresh confirmation")

func _test_player_win() -> void:
	_begin()
	# Controlled close-range collision fixture; health is never assigned.
	game.cousin_throw_cd = 999.0
	game.cousin_roll_cd = 999.0
	for shot in range(8):
		if game.phase != "fight":
			break
		game.cousin = game.player + Vector2.RIGHT * 28.0
		_touch(51, game._a(), true)
		_step(1)
		_touch(51, game._a(), false)
		_step(1)
		_step(30)
	_check(game.cousin_hp == 0.0 and game.phase == "result" and game.result_text == "YOU WIN!", "player projectiles must win controlled collision fixture")
	_test_result_throw_burst()
	_check(game.phase == "card" and game.stage == 1, "win reaches Brother")

func _test_ladder() -> void:
	game._run_start(false)
	for i in 5:
		_check(game.stage == i and game.phase == "card", "ladder order")
		game._touch_down(1,Vector2(195,580))
		_check(game.yard == i % 3 and game.player_hp == 100, "fresh duel in rotated yard")
		game.cousin_throw_cd = 999
		game.cousin_roll_cd = 999
		for shot in 8:
			if game.phase != "fight":
				break
			game.cousin = game.player + Vector2.RIGHT * 28
			game._touch_down(1,game._a())
			game._touch_up(1)
			_step(31)
		_check(game.won_round and game.wins == i + 1, "real shots clear round")
		game._touch_down(1,Vector2(195,499))
	_check(game.phase == "menu" and game.medal == 3 and game.points >= 5000,"gold and menu")
	game._touch_down(1,Vector2(5,5))
	_check(game.phase == "menu","outside PLAY ignored")
	game._touch_down(1,Vector2(195,555))
	_check(game.daily and game.phase == "card","daily menu")
	var first: Dictionary = game.manifest.duplicate(true)
	var samples := []
	for attempt in 2:
		game._begin_fight()
		if attempt == 1:
			for i in 48:
				game.effects.randf()
				game.deck.randf()
		_step(111)
		samples.append([game.rng.state,game.cousin,game.balls.duplicate(true),game.elapsed])
		game._end_game(false)
		game._touch_down(1,Vector2(195,555))
	_check(samples[0] == samples[1] and first == game.manifest and game.points == 0,"daily replay independent of cosmetic and deck draws")

func _test_rules() -> void:
	game._run_start(false)
	for r in 6:
		for i in 5:
			game.stage = i
			game.rule = r
			game._begin_fight()
			for enemy in [false,true]:
				game._spawn_ball(game.player, Vector2.UP, enemy, 0.5)
				var ball: Dictionary = game.balls.pop_back()
				var speed := 276 * (0.68 if r == 0 else (1.15 if r == 5 else 1.0))
				_check(ball.vel.is_equal_approx(Vector2(30 if r == 2 else 0,-speed)), "symmetric speed and wind")
				_check(ball.radius == 7 and ball.damage == (28.5 if enemy and i == 2 else 24.5),"Dad heavy only")
				var spec: Dictionary = game.stats[int(enemy)]
				_check(spec.charge_s == (0.8 if r == 3 else 1.0),"charge rate")
				_check(spec.walk_px_s == (174 if enemy and i == 0 else 152),"Cousin speed")
				_check(spec.throw_interval_mul == (0.85 if enemy and i == 3 else 1.0),"Mom interval")
				_check(spec.aim_error_rad == (0.065 if enemy and i == 4 else 0.13),"Grandma aim")
			game.rng.seed = 1234 + r*5 + i
			game.cousin_roll_cd = 1.0
			_step(1)
			_check(is_equal_approx(game.cousin_roll_cd,1.0-DT),"one cooldown tick")
			game.cousin_roll_cd = 0
			game._spawn_ball(game.cousin-Vector2.RIGHT*65,Vector2.RIGHT,true,0)
			_step(1)
			_check(game.cousin_roll_cd == 0,"ignore own throw")
			game._spawn_ball(game.cousin-Vector2.RIGHT*65,Vector2.RIGHT,false,0)
			_step(1)
			_check(game.balls.back().get("seen",false),"incoming threat considered")
			seen += 1
			if game.cousin_roll_cd > 0:
				dodges += 1
				_check(game.cousin_roll_cd == (1.0 if i == 1 else 1.2),"dodge interval")
			else:
				var state: int = game.rng.state
				_step(1)
				_check(game.rng.state == state,"no second roll decision for same shot")
	_check(dodges > 0 and dodges < seen,"AI sometimes declines and sometimes rolls")
	print("Accepted dodges ",dodges," / ",seen)
	for y in 3:
		game.yard = y
		for r in [0,4]:
			game.rule = r
			game._begin_fight()
			var center: Vector2 = game.Content.COVER[y][0]
			_check((game._clamp_to_yard(center) == center) == (r == 4),"solid cover unless No Hiding")
			game._spawn_ball(center-Vector2.RIGHT*39,Vector2.RIGHT,false,0)
			game._update_balls(DT)
			_check(game.balls.is_empty() == (r != 4),"projectile cover")
	game.rule = 1
	game._begin_fight()
	game.player = game.YARD.get_center()
	game._walk(Vector2.RIGHT,0,DT)
	var distance := 0.0
	for i in 15:
		distance += game._walk(Vector2.ZERO,0,DT).x*152*DT
	_check(absf(distance-12.16)<0.01,"linear coast ends after .16 s")
	for action in ["move_left","move_right","move_up","move_down","throw","dodge"]:
		var events := InputMap.action_get_events(action)
		_check(events.size() >= 3 and events[0] is InputEventKey and events.back() is InputEventJoypadButton, "real key and gamepad binding "+action)

func _test_inputs() -> void:
	game._run_start(false)
	game._begin_fight()
	var key := InputEventKey.new()
	key.physical_keycode = KEY_W
	key.pressed = true
	Input.parse_input_event(key.duplicate())
	Input.flush_buffered_events()
	_step(2)
	_check(game.facing == Vector2.UP, "physical W")
	key.pressed = false
	Input.parse_input_event(key.duplicate())
	Input.flush_buffered_events()
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_DPAD_LEFT
	button.pressed = true
	Input.parse_input_event(button.duplicate())
	Input.flush_buffered_events()
	_step(2)
	_check(game.facing == Vector2.LEFT, "D-pad left")
	button.pressed = false
	Input.parse_input_event(button.duplicate())
	Input.flush_buffered_events()
	_touch(6,game._a(),true)
	_step(3)
	_touch(6,game._a(),false)
	_touch(7,game._b(),true)
	_step(1)
	_check(game.balls.is_empty() and not game.charging, "roll cancels simultaneous release")
	_touch(7,game._b(),false)
	game._begin_fight()
	game._spawn_ball(game.cousin+Vector2(50,0),Vector2.RIGHT,false,0)
	_step(1)
	_check(game.cousin_roll_cd == 0, "no dodge for receding ball")
	game._spawn_ball(game.cousin+Vector2(50,32),Vector2.LEFT,false,0)
	_step(1)
	_check(game.cousin_roll_cd == 0, "no dodge for off-axis miss")
	game._begin_fight()
	_touch(8,game._stick(),true)
	_touch(9,game._a(),true)
	_step(1)
	game.size = Vector2(844,390)
	_check(game.a_touch_id == -1 and not game.charging and game.joystick_id == -1,"rotation clears input")
	game.size = Vector2(390,844)

func _test_corrections() -> void:
	game._run_start(false)
	game.rule = 1
	_begin()
	# AI naturally moves toward center, brakes after its opening stride.
	while game.ai_flip_timer >= DT and game.elapsed < 0.6:
		_step(1)
	var initial: Vector2 = game.cousin
	_step(10)
	var end: Vector2 = game.cousin
	_step(3)
	print("Rival coast ",initial.distance_to(end))
	_check(absf(initial.distance_to(end)-174*0.08)<0.02 and end == game.cousin,"AI ice coast and stop")
	_begin()
	Input.action_press("move_right")
	Input.action_press("move_up")
	_step(30)
	Input.action_release("move_right")
	Input.action_release("move_up")
	initial = game.player
	_step(10)
	end = game.player
	_step(2)
	print("Player coast ",initial.distance_to(end))
	_check(absf(initial.distance_to(end)-152*0.08)<0.02 and end == game.player,"player ice coast and stop")
	var delays := []
	for r in [4,3]:
		game.rule = r
		_begin()
		for i in 120:
			_step(1)
			if game.ai_goal > 0:
				break
		_check(game.ai_goal > 0 and game.balls.is_empty(),"visible charge before first shot")
		_touch(44,game._a(),true)
		_step(12)
		_check(absf(game.charge - (0.25 if r == 3 else 0.2))<0.001,"actual player hold")
		_check(absf(game.ai_charge - 13*DT*(1.25 if r == 3 else 1.0))<0.001,"actual rival hold")
		for i in 60:
			_step(1)
			if game.ai_throws == 1:
				break
		_check(game.ai_throws == 1 and game.balls.back().enemy,"real timed rival throw")
		delays.append(game.elapsed)
	_check(delays[1] < delays[0]-0.07,"same target charged earlier")
	print("Release seconds normal / Quick Hands ",delays)
	for action in ["throw","dodge"]:
		_begin()
		var key := InputEventKey.new()
		key.physical_keycode = KEY_J if action == "throw" else KEY_K
		key.pressed = true
		Input.parse_input_event(key.duplicate())
		Input.flush_buffered_events()
		game.size = Vector2(844,390)
		_step(3)
		_check(not game.charging and game.player_roll_timer == 0, "held across resize "+action)
		key.pressed = false
		Input.parse_input_event(key.duplicate())
		Input.flush_buffered_events()
		_step(1)
		_check(game.balls.is_empty(),"no ghost release")
		key.pressed = true
		Input.parse_input_event(key.duplicate())
		Input.flush_buffered_events()
		_step(1)
		_check(game.charging if action == "throw" else game.player_roll_timer > 0,"fresh press "+action)
		key.pressed = false
		Input.parse_input_event(key.duplicate())
		Input.flush_buffered_events()
		game.size = Vector2(390,844)

func _run() -> void:
	var packed := load("res://scenes/Main.tscn") as PackedScene
	if packed == null:
		push_error("scene missing")
		quit(1)
		return
	game = packed.instantiate()
	game.persist_scores = false
	root.add_child(game)
	game.set_process(false)
	# Tight fixed-tick simulations cannot let real audio drain between throws.
	# Keep them silent and exercise all actual players separately below.
	game.jam_audio.muted = true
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
	_test_ladder()
	_test_rules()
	_test_inputs()
	_test_corrections()
	_test_aim_assist()
	await _test_audio_and_copy()
	game.jam_audio.stop_all()
	await create_timer(0.15).timeout
	game.queue_free()
	await process_frame
	await create_timer(0.15).timeout
	if failures.is_empty():
		print("LADDER SMOKE PASS: 30 pairings, cooldown, threat, cover, ice, gold, daily retry: menu/card/duel, equal slush, clean restart, touch circles at both sizes, tap/hold, aim, dodge, collision wins, menu return")
		quit(0)
	else:
		print("LADDER SMOKE FAIL: %d regression failures" % failures.size())
		quit(1)
