extends "res://factory.gd"

# A wave is one customer's order. Buildings, buffers, work in progress and
# already travelling shipments survive the transition to the next customer.
enum { METALLURGY, FARMING, ELECTRONICS, CHEMICALS, AUTOMOBILES, LOGISTICS }
const MODES = ["classic", "calm", "hard", "daily", "weekly", "campaign"]
const UPGRADES = ["route", "truck", "storage", "power", "express"]
const CLIENTS = ["Верфь", "Депо", "Порт", "Арсенал", "НИИ", "Карьер"]
const UNLOCKS = [1, 1, 2, 3, 3, 4, 1]
const CELLS = [Vector2i(-1,-1), Vector2i(-1,0), Vector2i(-1,1),
	Vector2i(1,-1), Vector2i(1,0), Vector2i(0,1), Vector2i.ZERO]
const SAVE_KEYS = ["mode", "map_seed", "region", "wave", "orders", "score", "active",
	"target", "count", "stock", "progress", "routes", "cargo", "boost", "elapsed",
	"limit", "moves", "bonus", "positions", "route_limit", "capacity", "choices",
	"event_text", "consumer", "total_time", "shipped", "dispatch", "trucks", "power",
	"express", "extra_routes", "slow_traffic", "stalled_time", "work_time", "ore_rate",
	"sand_rate"]

var mode: String
var map_seed: int
var region: int
var wave := 1
var orders := 0
var score := 0
var positions := {}
var route_limit := 2
var capacity := 4
var choices := []
var event_text := ""
var consumer := ""
var total_time := 0.0
var shipped := 0
var dispatch := 0.0
var trucks := 1
var power := 1.0
var express := 1.0
var extra_routes := 0
var slow_traffic := false
var stalled_time := 0.0
var work_time := 0.0
var ore_rate := 1.0
var sand_rate := 1.0

func _init(mode_name := "classic", seed_value := 1, region_id := 0):
	super(0)
	mode = mode_name if mode_name in MODES else "classic"
	map_seed = seed_value
	region = clampi(region_id, 0, 5)
	if mode == "hard": capacity = 2
	elif region == CHEMICALS: capacity = 3
	var rng = _random(0)
	_generate_map(rng)
	ore_rate = rng.randf_range(0.94,1.12)
	sand_rate = rng.randf_range(0.94,1.12)
	if region == FARMING:
		ore_rate *= 1.35
		sand_rate *= 1.35
	_begin_order()

func _random(index: int) -> RandomNumberGenerator:
	# Give each order its own stream, independent of input timing, saves and FX.
	var rng = RandomNumberGenerator.new()
	rng.seed = hash([map_seed, region, index])
	return rng

func _generate_map(rng: RandomNumberGenerator):
	# A square grid with only neighbour edges keeps every possible straight
	# route clear of other machines, even when mirrored, rotated or jittered.
	var cells = CELLS.duplicate()
	if rng.randi_range(0,1): cells[ORE] = Vector2i(0,-1)
	if rng.randi_range(0,1): cells[SAND] = Vector2i(1,1)
	var flip_x = rng.randi_range(0,1)
	var flip_y = rng.randi_range(0,1)
	var swap_xy = rng.randi_range(0,1)
	for i in cells.size():
		var v: Vector2i = cells[i]
		if flip_x: v.x *= -1
		if flip_y: v.y *= -1
		if swap_xy: v = Vector2i(v.y,v.x)
		positions[i] = Vector2(360 + v.x*244 + rng.randi_range(-9,9),
			646 + v.y*246 + rng.randi_range(-7,7))

func _begin_order():
	elapsed = 0.0
	dispatch = 0.0
	stock[DEPOT] = {}
	for i in UNLOCKS.size():
		if UNLOCKS[i] > wave: continue
		if i not in active:
			active.append(i)
			progress[i] = 0.0
			stock[i] = {}
			for item in INPUTS[i]: stock[i][item] = 0
		count[i] = 0
	route_limit = active.size()-1 + extra_routes
	var rng = _random(wave)
	consumer = CLIENTS[rng.randi_range(0,CLIENTS.size()-1)]
	event_text = ""
	slow_traffic = false
	match wave:
		1: target = {BAR:rng.randi_range(2,3)}
		2: target = {GEAR:rng.randi_range(3,4)}
		3: target = {GEAR:rng.randi_range(3,5), GLASS:rng.randi_range(3,5)}
		4: target = {BOT:rng.randi_range(4,5)}
		_:
			var volume = 4 + (wave-4)/2
			target = {BOT:volume+rng.randi_range(0,2)}
			var goods = [GEAR,GLASS,BAR]
			for n in mini(wave-4,3):
				var item = goods.pop_at(rng.randi_range(0,goods.size()-1))
				target[item] = rng.randi_range(2,4) + wave/9
			_order_event(rng)
	match region:
		FARMING:
			for k in target: target[k] += 1
		ELECTRONICS:
			if wave >= 3: target[GLASS] = target.get(GLASS,0) + 2
		AUTOMOBILES:
			if wave >= 4: target[BOT] += 2
	for k in target: stock[DEPOT][k] = 0
	for i in routes.keys():
		if not valid(i,routes[i]): routes.erase(i)
	limit = _deadline()
	if wave > 1:
		var options = UPGRADES.duplicate()
		if extra_routes >= 3: options.erase("route")
		if trucks >= 3: options.erase("truck")
		choices.clear()
		for j in 3:
			choices.append(options.pop_at(rng.randi_range(0,options.size()-1)))

func _order_event(rng: RandomNumberGenerator):
	match rng.randi_range(0,2):
		0:
			target[BOT] += 2
			event_text = "Срочный заказ • +2 к сборке"
		1:
			slow_traffic = true
			event_text = "Ремонт дорог • время в пути +25%"
		2:
			var item = [BAR,GEAR,GLASS][rng.randi_range(0,2)]
			target[item] = target.get(item,0)+2
			event_text = "Допоставка • +2 детали"

func _deadline() -> float:
	if mode == "calm": return 0
	# Conservatively budget for a cold start, dispatch and a manual route
	# change after each product. Do not depend on the player's upgrade roll.
	var cold_start = [0,10,14,17,20][mini(wave,4)]
	var need = 0.0
	for i in target:
		need += target[i] * maxf(TIMES[i],2.1) + 2.0
	var slack = maxf(1, 10 - wave)
	if mode == "hard": slack -= 4
	if slow_traffic: slack += 2
	if region == LOGISTICS: slack += 5
	var deadline = cold_start + need + slack
	if wave > 7 and mode in ["classic","hard"]:
		# Tighten the margin towards the physical dispatch bottleneck. Higher
		# waves reward storage, automated bypasses and parallel transport.
		var units = 0
		for n in target.values(): units += n
		var reserve = 5.0 if mode == "hard" else 8.0
		var floor_time = _dispatch_period() * units + reserve
		var pressure = 0.21 if mode == "hard" else 0.13
		deadline = floor_time + (deadline-floor_time)*exp(-pressure*(wave-7))
	return ceilf(deadline)

func choose(index: int) -> bool:
	if index < 0 or index >= choices.size(): return false
	match choices[index]:
		"route":
			extra_routes += 1
			route_limit += 1
		"truck": trucks += 1
		"storage": capacity += 2
		"power": power += 0.15
		"express": express += 0.3
	choices.clear()
	return true

func link(a: int,b: int) -> bool:
	if not choices.is_empty() or lost() or won(): return false
	return super.link(a,b)

func unlink(a: int) -> bool:
	if not choices.is_empty() or lost() or won(): return false
	return routes.erase(a)

func speed_up(i: int):
	if not won() and not lost() and wave >= 4 and i in active and i != DEPOT and choices.is_empty():
		boost = -1 if boost == i else i

func won() -> bool:
	return (mode in ["campaign","daily"] and orders >= 6) or (mode == "weekly" and orders >= 9)

func efficiency() -> int:
	if work_time <= 0.0: return 100
	return clampi(roundi(100.0 * (1.0 - stalled_time/work_time)), 0, 100)

func load_size() -> int:
	var total = 0
	for n in stock[DEPOT].values(): total += n
	return total

func full(a: int, b: int) -> bool:
	if b != DEPOT: return stock[b][a] + pending(a,b) >= capacity
	if a not in target or count[a] + stock[b][a] + pending(a,b) >= target[a]:
		return true
	var reserved = load_size()
	for c in cargo:
		if c.b == DEPOT: reserved += 1
	return reserved >= capacity

func bypasses() -> Array:
	var result = []
	if extra_routes == 0: return result
	for a in target:
		if routes.get(a,DEPOT) != DEPOT and count[a] < target[a]:
			result.append(a)
			if result.size() == extra_routes: break
	return result

func _output(i: int, bypass: Array) -> int:
	var b = routes[i]
	if i in bypass and full(i,b) and not full(i,DEPOT): return DEPOT
	return b

func blocked(i: int) -> bool:
	if i == DEPOT: return load_size() >= capacity
	if not routes.has(i): return false
	var b = _output(i,bypasses())
	return full(i,b) or (progress[i] >= 1.0 and pending(i,b) >= trucks)

func _travel(a: int,b: int) -> float:
	var distance = positions[a].distance_to(positions[b])
	var speed = 180.0 if region == LOGISTICS else 240.0
	return distance * (1.25 if slow_traffic else 1.0)/(speed * express)

func _dispatch_period() -> float:
	return 1.15 if region == LOGISTICS else 0.85

func _rate(i: int) -> float:
	var rate = ore_rate if i == ORE else (sand_rate if i == SAND else 1.0)
	if region == ELECTRONICS and i == GEAR: rate *= 1.3
	if region == AUTOMOBILES and i == BOT: rate *= 0.82
	# A reaction cycle alternates high yield and cooler recovery phases.
	if region == CHEMICALS: rate *= 1.3 if fmod(total_time,16.0) < 8.0 else 0.7
	return rate * power * (2 if boost == i else 1)

func _receive(dt: float):
	for j in range(cargo.size()-1,-1,-1):
		var c = cargo[j]
		c.t += dt / c.duration
		if c.t >= 1:
			stock[c.b][c.a] += 1
			cargo.remove_at(j)
	if load_size() == 0: return
	dispatch += dt
	if dispatch < _dispatch_period(): return
	dispatch -= _dispatch_period()
	for i in target:
		if stock[DEPOT][i] > 0:
			stock[DEPOT][i] -= 1
			count[i] += 1
			shipped += 1
			delivered.emit(i)
			break

func _produce(dt: float):
	var bypass = bypasses()
	for i in routes:
		var b = _output(i,bypass)
		work_time += dt
		if full(i,b) or 0 in stock[i].values():
			stalled_time += dt
			continue
		progress[i] = minf(1.0,progress[i] + dt * _rate(i) / TIMES[i])
		if progress[i] < 1.0: continue
		if pending(i,b) >= trucks:
			stalled_time += dt
			continue
		progress[i] = 0.0
		for k in stock[i]: stock[i][k] -= 1
		cargo.append({"a":i,"b":b,"t":0.0,"duration":_travel(i,b)})

func step(dt: float):
	if dt <= 0 or won() or lost() or not choices.is_empty(): return
	if total_time == 0 and routes.is_empty(): return
	if limit > 0: dt = minf(dt,limit-elapsed)
	total_time += dt
	elapsed += dt
	_receive(dt)
	_produce(dt)
	if not super.won(): return
	orders += 1
	score += 100 + efficiency() + maxi(0,floori(limit-elapsed))
	if not won():
		wave += 1
		_begin_order()

func snapshot() -> Dictionary:
	var data = {"version":1}
	for key in SAVE_KEYS: data[key] = get(key)
	return data.duplicate(true)

func restore(data: Dictionary) -> bool:
	if data.get("version") != 1: return false
	for key in SAVE_KEYS:
		if not data.has(key) or typeof(data[key]) != typeof(get(key)): return false
		if typeof(data[key]) == TYPE_FLOAT and not is_finite(data[key]): return false
	if data.mode not in MODES or data.region < 0 or data.region > 5: return false
	if data.wave < 1 or data.orders not in [data.wave-1,data.wave]: return false
	if data.capacity < 1 or data.trucks < 1 or data.power <= 0 or data.express <= 0: return false
	if data.elapsed < 0 or data.limit < 0 or data.total_time < 0: return false
	if data.extra_routes not in range(4) or data.route_limit != data.active.size()-1 + data.extra_routes: return false
	if data.boost != -1 and (data.wave < 4 or data.boost == DEPOT or data.boost not in data.active): return false
	if data.target.is_empty() or data.choices.size() not in [0,3]: return false
	for key in data.choices:
		if key not in UPGRADES: return false
	var expected = []
	for i in UNLOCKS.size():
		if typeof(data.positions.get(i)) != TYPE_VECTOR2: return false
		var p = data.positions[i]
		if not p.is_finite() or not Rect2(95,380,530,530).has_point(p): return false
		for j in i:
			var delta = (p - data.positions[j]).abs()
			if delta.x < 218 and delta.y < 218: return false
		if UNLOCKS[i] > data.wave: continue
		expected.append(i)
		if typeof(data.stock.get(i)) != TYPE_DICTIONARY: return false
		if typeof(data.count.get(i)) != TYPE_INT or typeof(data.progress.get(i)) != TYPE_FLOAT: return false
		if not is_finite(data.progress[i]) or data.progress[i] < 0 or data.progress[i] > 1: return false
		var keys = data.target.keys() if i == DEPOT else INPUTS[i]
		if data.stock[i].size() != keys.size(): return false
		for k in keys:
			var n = data.stock[i].get(k)
			if typeof(n) != TYPE_INT or n < 0 or n > data.capacity: return false
	if data.active.size() != expected.size(): return false
	for i in expected:
		if i not in data.active: return false
	for k in data.target:
		if k not in expected or k not in [BAR,GEAR,GLASS,BOT]: return false
		if typeof(data.target[k]) != TYPE_INT or data.target[k] < 1: return false
		if data.count[k] < 0 or data.count[k] > data.target[k]: return false
	for a in data.routes:
		if not _saved_route(data,a,data.routes[a]): return false
	# Reserve space for every shipment, including trucks whose route has
	# since been removed. No item can be dispatched beyond the order.
	var reservations = data.stock.duplicate(true)
	for c in data.cargo:
		if typeof(c) != TYPE_DICTIONARY or not _saved_route(data,c.get("a"),c.get("b")): return false
		if typeof(c.get("duration")) != TYPE_FLOAT or c.duration <= 0: return false
		if typeof(c.get("t")) != TYPE_FLOAT or c.t < 0 or c.t >= 1: return false
		if not is_finite(c.t) or not is_finite(c.duration): return false
		reservations[c.b][c.a] += 1
		if reservations[c.b][c.a] > data.capacity: return false
	var depot_size = 0
	for k in data.target:
		if reservations[DEPOT][k] > data.target[k] - data.count[k]: return false
		depot_size += reservations[DEPOT][k]
	if depot_size > data.capacity: return false
	var copy = data.duplicate(true)
	for key in SAVE_KEYS: set(key,copy[key])
	return true

func _saved_route(data: Dictionary,a,b) -> bool:
	if a not in data.active or b not in data.active or a == DEPOT: return false
	return a in data.target if b == DEPOT else a in INPUTS[b]
