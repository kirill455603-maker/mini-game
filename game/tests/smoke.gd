extends SceneTree

func _init():
	run.call_deferred()

func run():
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	for i in 10:
		game.start(i)
		for state in ["play","pause","levels","shop","lost","won"]:
			game.mode = state
			await process_frame
	game.start(0)
	for id in [0,1,1,6]:
		var event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = game.pos[id] + game.position
		event.pressed = game.drag == -1
		game._input(event)
	for i in 100: game._process(0.2)
	assert(game.mode == "won" and game.unlocked >= 1)
	game.act("home")
	game.act("modes")
	game.act("classic")
	assert(game.mode == "play" and game.network)
	game.sim.link(0,1)
	game.sim.link(1,6)
	for j in 100: game._process(0.2)
	assert(game.mode == "upgrade")
	await process_frame
	game.act("home")
	game.act("resume")
	assert(game.mode == "upgrade")
	game.act("pick0")
	assert(game.mode == "play" and game.sim.wave == 2)
	await process_frame
	game.act("stop")
	assert(game.mode == "summary" and not FileAccess.file_exists(game.SLOT))
	for region in 6:
		game.launch("campaign:" + str(region))
		await process_frame
		assert(game.resume_session())
		game.prepare_map()
		for state in ["home","regions","modes","medals","summary","replace","pause"]:
			game.mode = state
			await process_frame
	game.player.stop()
	game.queue_free()
	await process_frame
	await create_timer(0.3).timeout
	print("UI OK")
	quit()
