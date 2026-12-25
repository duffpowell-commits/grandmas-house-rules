extends SceneTree

# Headless slice-1 logic smoke; not a substitute for browser or phone acceptance.
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var packed := load("res://scenes/Main.tscn") as PackedScene
	assert(packed != null, "scene missing")
	var game := packed.instantiate()
	root.add_child(game)
	await process_frame
	assert(game.phase == "menu", "must open menu")
	game._touch_down(50, Vector2(195, 490))
	assert(game.phase == "card", "menu must reach rules card")
	game._touch_down(50, Vector2(195, 580))
	assert(game.phase == "fight", "card must start duel")
	assert(game.player_hp == 100.0 and game.cousin_hp == 100.0, "both fighters need health")
	game.balls.clear()
	game._spawn_ball(game.player, Vector2.RIGHT, false, 0.0)
	assert(game.balls.size() == 1, "player needs a projectile")
	var player_speed := (game.balls[0]["vel"] as Vector2).length()
	game.balls.clear()
	game._spawn_ball(game.cousin, Vector2.LEFT, true, 0.0)
	assert(game.balls.size() == 1, "cousin needs a projectile")
	var ai_speed := (game.balls[0]["vel"] as Vector2).length()
	assert(absf(player_speed - ai_speed) < 0.01, "Slushy Snow must affect BOTH equally")
	assert(absf(player_speed - 240.0 * 0.68) < 0.01, "Slushy Snow multiplier failed")
	game.balls.clear()
	game.cousin_throw_cd = 0.0
	game._update_fight(0.016)
	assert(game.balls.size() > 0, "cousin should attack")
	game._begin_fight()
	game.player_hp = 0.0
	game._update_fight(0.016)
	assert(game.phase == "result" and game.result_text == "LITTLE COUSIN WINS", "cousin can win")
	game._touch_down(50, Vector2(195, 499))
	assert(game.phase == "menu", "loss returns to menu")
	game._begin_fight()
	game.cousin_hp = 0.0
	game._update_fight(0.016)
	assert(game.phase == "result" and game.result_text == "YOU WIN!", "player can win")
	game._touch_down(50, Vector2(195, 499))
	assert(game.phase == "menu", "win returns to menu")
	print("SLICE1 SMOKE PASS: menu/card/duel, equal slush, AI projectile, both outcomes, menu return")
	game.queue_free()
	quit(0)
