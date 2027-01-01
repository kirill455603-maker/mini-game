extends SceneTree

# The player below reads visible state only. It never writes to the model.
const Network = preload("res://network.gd")
const F = preload("res://factory.gd")
const DT = 1.0 / 60.0
const UPGRADES = ["route", "truck", "storage", "power", "express"]
const SAVE_PATH = "user://network-qa.bin"

var failures := 0
var ticks := 0
var upgrades := {}
var orders_played := 0

func check(ok: bool, why: String):
	if not ok:
		if failures < 12:
			printerr("NETWORK QA: ", why)
		failures += 1

func advance(sim, frames: int):
	for frame in frames:
		sim.step(DT)
	ticks += frames

func need(sim, kind: int) -> bool:
	return sim.count.get(kind, 0) < sim.target.get(kind, 0)

func gesture(sim):
	# Send parts to assembly first. When the order counter fills, redirect
	# intermediate goods to the depot. Make at most one gesture per decision.
	var building = need(sim, F.BOT)
	var pressing = building or need(sim, F.GEAR)
	var plan = {
		F.ORE: F.BAR,
		F.BAR: F.GEAR if pressing else F.DEPOT,
		F.SAND: F.GLASS,
		F.GEAR: F.BOT if building else F.DEPOT,
		F.GLASS: F.BOT if building else F.DEPOT,
		F.BOT: F.DEPOT,
	}
	for a in plan:
		var b = plan[a]
		if sim.routes.get(a) != b and sim.valid(a, b):
			check(sim.link(a, b), "Valid link rejected: %s to %s" % [a, b])
			return
	if building and sim.boost != F.BOT:
		sim.speed_up(F.BOT)

func invariant(sim):
	check(sim.routes.size() + sim.bypasses().size() <= sim.route_limit, "Overspent routes")
	check(sim.efficiency() >= 0 and sim.efficiency() <= 100, "Efficiency out of bounds")
	for kind in sim.target:
		check(kind in sim.active and sim.target[kind] > 0, "Inaccessible demand")
		check(sim.count[kind] >= 0 and sim.count[kind] <= sim.target[kind], "Demand exceeded")
	var reserved = sim.load_size()
	for i in sim.active:
		for k in sim.stock[i]:
			var n = sim.stock[i][k]
			var incoming = sim.pending(k, i)
			check(n >= 0 and n + incoming <= sim.capacity, "Invalid stock at %d" % i)
			check(incoming <= sim.trucks, "Vehicle budget exceeded")
			if i == F.DEPOT:
				reserved += incoming
				check(sim.count[k] + n + incoming <= sim.target[k], "Overdelivery")
	check(reserved <= sim.capacity, "Depot overflow")
	for c in sim.cargo:
		check(c.a in sim.active and c.b in sim.active and c.t >= 0 and c.t < 1, "Invalid shipment")

func advance_order(sim, gesture_frames: int):
	var before = sim.orders
	var before_score = sim.score
	for turn in 120:
		gesture(sim)
		advance(sim, gesture_frames)
		invariant(sim)
		if sim.lost() or sim.orders != before: break
	check(sim.orders == before + 1, "Unsolved %s seed %s wave %s: %s of %s, routes %s, %.1f / %.1f s"
		% [sim.mode, sim.map_seed, sim.wave, sim.count, sim.target, sim.routes, sim.elapsed, sim.limit])
	check(sim.score > before_score, "No points earned for completing an order")
	orders_played += sim.orders - before

func select_upgrade(sim, n: int):
	check(not sim.choices.is_empty(), "Missing upgrade after order")
	if sim.choices.is_empty(): return
	var snapshot = sim.snapshot().duplicate(true)
	advance(sim, 60)
	check(not sim.choose(-1) and not sim.choose(sim.choices.size()), "Invalid upgrade accepted")
	check(not sim.unlink(F.ORE), "Edited routes during upgrade selection")
	check(sim.snapshot() == snapshot, "Clock or cargo changed during upgrade selection")
	var chosen = n % sim.choices.size()
	var id = sim.choices[chosen]
	check(id in UPGRADES, "Unknown upgrade " + str(id))
	upgrades[id] = true
	var slots = sim.route_limit
	var capacity = sim.capacity
	sim.choose(chosen)
	check(sim.choices.is_empty(), "Selection did not resume simulation")
	if id == "truck": check(sim.trucks > snapshot.trucks, "Truck upgrade ineffective")
	if id == "power": check(sim.power > snapshot.power, "Power upgrade ineffective")
	if id == "express": check(sim.express > snapshot.express, "Speed upgrade ineffective")
	if id == "storage": check(sim.capacity > capacity, "Storage upgrade ineffective")
	if id == "route": check(sim.route_limit > slots, "Route upgrade ineffective")

func play(mode: String, map_seed: int, n: int, gesture_frames: int, region := 0):
	var sim = Network.new(mode, map_seed, region)
	check(sim.region == region, "Incorrect region")
	for i in n:
		if i: select_upgrade(sim, i + map_seed)
		advance_order(sim, gesture_frames)
		if sim.lost() or sim.orders <= i: return
	if mode in ["campaign", "daily", "weekly"]:
		check(sim.won() and not sim.lost(), "Missing final victory: " + mode)
		var complete = sim.snapshot()
		advance(sim, 240)
		check(sim.snapshot() == complete, "Simulation advanced after victory")
	else:
		check(not sim.won(), "Unexpected end of endless mode: " + mode)
	if map_seed == 1: print(mode, " #", region, ": ", sim.orders, " orders, score ", sim.score, ", efficiency ", sim.efficiency(), "%")

func generation():
	var maps = {}
	var demand = {}
	for value in range(1, 129):
		var sim = Network.new("daily", value, 0)
		var replay = Network.new("daily", value, 0)
		check(sim.positions == replay.positions and sim.target == replay.target, "Unstable challenge seed")
		check(sim.active.size() == 3 and sim.route_limit >= 2, "Unplayable starting network")
		maps[str(sim.positions)] = true
		demand[str(sim.target)] = true
		for i in sim.positions:
			var p = sim.positions[i]
			check(Rect2(80, 340, 561, 611).has_point(p), "Building outside board: %s" % p)
			for j in sim.positions:
				if i >= j: continue
				var sep = (sim.positions[j] - p).abs()
				check(sep.x >= 176 or sep.y >= 182, "Overlapping hit targets, seed %s" % value)
		# Keep all routes clear of unrelated buildings even before they unlock.
		for edge in [[0,1],[1,2],[3,4],[2,5],[4,5],[1,6],[2,6],[4,6],[5,6]]:
			for k in sim.positions:
				if k in edge: continue
				var p = sim.positions[k]
				var q = Geometry2D.get_closest_point_to_segment(p,sim.positions[edge[0]],sim.positions[edge[1]])
				check(p.distance_to(q) > 126, "Building obscures a route")
	check(maps.size() > 1 and demand.size() > 1, "All maps or orders identical")
	print("128 seeds: ", maps.size(), " layouts, ", demand.size(), " first-order variants")

func routing():
	var sim = Network.new("calm", 1, 0)
	advance(sim, 600)
	check(sim.elapsed == 0, "Planning should be free")
	check(not sim.link(F.ORE, F.DEPOT) and not sim.link(F.BAR, F.GEAR), "Impossible link accepted")
	check(sim.link(F.ORE, F.BAR), "Cannot send ore")
	check(not sim.link(F.ORE, F.BAR), "Duplicate link")
	for frame in 600:
		if sim.pending(F.ORE, F.BAR) > 0: break
		advance(sim, 1)
	check(sim.pending(F.ORE, F.BAR) == 1, "Missing first shipment")
	sim.unlink(F.ORE)
	check(not sim.routes.has(F.ORE), "Unlink failed")
	advance(sim, 360)
	check(sim.stock[F.BAR][F.ORE] == 1, "In-flight delivery lost or duplicated")
	sim.link(F.ORE, F.BAR)
	advance(sim, 900)
	check(sim.stock[F.BAR][F.ORE] == sim.capacity and sim.blocked(F.ORE), "Backpressure failed")
	check(sim.count[F.BAR] == 0 and sim.score == 0, "Scored without a depot route")
	sim.link(F.BAR, F.DEPOT)
	advance_order(sim, 60)

func deadlines():
	for mode in ["classic", "hard", "calm"]:
		var sim = Network.new(mode, 3, 0)
		sim.link(F.ORE, F.BAR)
		advance(sim, 7200)
		if mode == "calm":
			check(not sim.lost() and not sim.won(), "Calm mode timed out")
		else:
			check(sim.lost(), "Unfilled order did not fail: " + mode)
			check(sim.extend() and not sim.lost(), "Reward failed to resume")
			advance(sim, 1200)
			check(sim.lost() and not sim.extend(), "Repeated reward")

func disk_copy(sim):
	var out = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	out.store_var(sim.snapshot())
	out.close()
	var src = FileAccess.open(SAVE_PATH, FileAccess.READ)
	var saved = src.get_var()
	src.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	var copy = Network.new()
	check(copy.restore(saved), "Save rejected")
	check(sim.snapshot() == copy.snapshot(), "Restored state differs from saved state")
	return copy

func persistence():
	var sim = Network.new("weekly", 8821, 0)
	check(not sim.restore({}), "Empty save accepted")
	sim.link(F.ORE, F.BAR)
	sim.link(F.BAR, F.DEPOT)
	for frame in 600:
		if not sim.cargo.is_empty(): break
		advance(sim, 1)
	check(not sim.cargo.is_empty(), "Save should contain moving cargo")
	var initial = sim.snapshot()
	for key in ["stock", "reservation", "routes", "positions", "overlap", "cargo",
			"progress", "boost", "allowance", "choices", "version"]:
		var corrupt = sim.snapshot()
		match key:
			"stock": corrupt.stock[F.BAR][F.ORE] = -1
			"reservation": corrupt.stock[F.BAR][F.ORE] = sim.capacity
			"routes": corrupt.routes[F.ORE] = F.DEPOT
			"positions": corrupt.positions.erase(F.ORE)
			"overlap": corrupt.positions[F.BAR] = corrupt.positions[F.ORE]
			"progress": corrupt.progress[F.ORE] = NAN
			"boost": corrupt.boost = F.DEPOT
			"allowance": corrupt.route_limit += 1
			"cargo": corrupt.cargo[0].duration = 0.0
			"choices": corrupt.choices = ["truck", "power", "unknown"]
			"version": corrupt.version += 1
		check(not sim.restore(corrupt), "Malformed save accepted: " + key)
		check(initial == sim.snapshot(), "Invalid save altered live state")
	var restored = disk_copy(sim)
	advance(sim, 3600)
	advance(restored, 3600)
	check(sim.snapshot() == restored.snapshot(), "Save diverges on wave transition")
	check(not sim.choices.is_empty(), "Upgrade choices missing")
	restored = disk_copy(sim)
	for i in 3:
		select_upgrade(sim, i)
		select_upgrade(restored, i)
		advance_order(sim, 60)
		advance_order(restored, 60)
		check(sim.snapshot() == restored.snapshot(), "Restored RNG, timers or inventory diverged")

func _init():
	var start = Time.get_ticks_usec()
	generation()
	routing()
	deadlines()
	persistence()
	for region in 6:
		for value in [1, 729, 9221]: play("campaign", value, 6, 60, region)
	play("classic", 1, 7, 60)
	play("calm", 1, 7, 72)
	# Play each generated layout under one of two constraint sets. Interleave
	# demanding early shifts with the full nine-order weekly challenge.
	for value in range(1, 129):
		if value % 2: play("hard", value, 7, 45)
		else: play("weekly", value, 9, 60)
	print("Played 64 hard and 64 weekly seeds")
	for value in range(1, 17): play("daily", value, 6, 60)
	check(upgrades.size() == UPGRADES.size(), "Missing upgrade coverage: %s" % str(upgrades))
	var us_per_step = float(Time.get_ticks_usec() - start) / maxi(1, ticks)
	print("QA: ", orders_played, " orders, ", ticks, " ticks, ", snappedf(us_per_step, 0.01), " us/tick including test overhead")
	check(us_per_step < 1000, "Simulation exceeded 1 ms average on CI")
	if failures == 0: print("NETWORK QA OK")
	else: printerr("NETWORK QA FAILED: ", failures)
	quit(0 if failures == 0 else 1)
