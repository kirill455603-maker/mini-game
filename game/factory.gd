extends RefCounted

signal delivered(kind: int)
enum { ORE, BAR, GEAR, SAND, GLASS, BOT, DEPOT }
const NAMES = ["Руда", "Слиток", "Шестерня", "Кварц", "Стекло", "Робот", "Склад"]
const INPUTS = [[], [ORE], [BAR], [], [SAND], [GEAR, GLASS]]
const TIMES = [1.35, 1.65, 1.8, 1.45, 1.95, 2.2]
const TITLES = ["Первый сплав", "Под прессом", "Два заказа", "Стекольный цех",
	"Сборочный цех", "Форсаж", "Три партии", "Час пик"]
const LESSONS = [
	"Проведите пальцем от руды к слитку.\nЗатем соедините слиток со складом.",
	"Пресс делает шестерни из слитков.\nДобавьте его между плавильней и складом.",
	"У цеха один выход. Отправьте 3 слитка\nна склад, затем проведите путь к прессу.",
	"Стекло делают из кварца. Запустите\nобе линии и доставьте оба товара в срок.",
	"Для робота нужны шестерня и стекло.\nПодведите к сборке сразу две линии.",
	"Коснитесь цеха, чтобы удвоить скорость.\nУскоритель один. Переносите его между цехами.",
	"Сначала обеспечьте сборку деталями.\nПосле этого переключите цеха на склад.",
	"Склад ждёт четыре товара. Переключайте\nвыходы и ускоряйте самый медленный цех."
]
# Each order maps an item to its required quantity.
const ORDERS = [{BAR: 3}, {GEAR: 4}, {BAR: 3, GEAR: 4}, {GEAR: 6, GLASS: 6},
	{BOT: 6}, {BOT: 10}, {BOT: 7, GLASS: 4, GEAR: 4}, {BOT: 7, BAR: 4, GEAR: 3, GLASS: 5}]
const LIMITS = [0, 0, 42, 34, 32, 29, 34, 36]
var stage: int
var active: Array
var target: Dictionary
var count := {}
var stock := {}
var progress := {}
var routes := {}
var cargo := []
var boost := -1
var elapsed := 0.0
var limit: float
var moves := 0
var bonus := false

func _init(level: int):
	stage = level
	active = [ORE, BAR, DEPOT]
	if stage >= 1: active.insert(2, GEAR)
	if stage >= 3: active.append_array([SAND, GLASS])
	if stage >= 4: active.append(BOT)
	if stage < ORDERS.size():
		target = ORDERS[stage].duplicate()
		limit = LIMITS[stage]
	else:
		var n = stage - ORDERS.size()
		var amount = 8 + n / 3
		target = {BOT: amount, BAR: 3 + n % 4, GEAR: 5 - n % 3, GLASS: 4 + n % 3}
		limit = maxf(37, 41 - n * 0.4) + (amount - 8) * 2.0
	for i in active:
		progress[i] = 0.0
		stock[i] = {}
		count[i] = 0
		if i != DEPOT:
			for k in INPUTS[i]: stock[i][k] = 0

func valid(a: int, b: int) -> bool:
	if a == DEPOT or a not in active or b not in active: return false
	return a in target if b == DEPOT else a in INPUTS[b]

func link(a: int, b: int) -> bool:
	if not valid(a, b) or routes.get(a) == b: return false
	routes[a] = b
	moves += 1
	return true

func speed_up(i: int):
	if stage >= 5 and i in active and i != DEPOT:
		boost = -1 if boost == i else i

func won() -> bool:
	for i in target:
		if count[i] < target[i]: return false
	return true

func lost() -> bool:
	return limit > 0 and elapsed >= limit and not won()

func extend() -> bool:
	if not lost() or bonus: return false
	limit += 15
	bonus = true
	return true

func pending(a: int, b: int) -> int:
	var total = 0
	for c in cargo:
		if c.a == a and c.b == b: total += 1
	return total

func full(a: int, b: int) -> bool:
	var incoming = pending(a, b)
	if b == DEPOT: return count[a] + incoming >= target[a]
	return stock[b][a] + incoming >= 4

func step(dt: float):
	if won() or lost() or routes.is_empty(): return
	if limit > 0: dt = minf(dt, limit - elapsed)
	elapsed += dt
	for j in range(cargo.size() - 1, -1, -1):
		var c = cargo[j]
		c.t += dt / 0.86
		if c.t >= 1:
			cargo.remove_at(j)
			if c.b == DEPOT:
				count[c.a] += 1
				delivered.emit(c.a)
			else:
				stock[c.b][c.a] += 1
	for i in routes:
		var b = routes[i]
		if full(i, b) or 0 in stock[i].values(): continue
		progress[i] += dt * (2 if boost == i else 1) / TIMES[i]
		if progress[i] >= 1.0:
			progress[i] -= 1.0
			for k in stock[i]: stock[i][k] -= 1
			cargo.append({"a": i, "b": b, "t": 0.0})

# Same order for all players on the same local calendar date.
func daily_order(day: String):
	var rng = RandomNumberGenerator.new()
	rng.seed = day.hash()
	target = {BOT:rng.randi_range(5,9), GEAR:rng.randi_range(2,5),
		GLASS:rng.randi_range(3,6), BAR:rng.randi_range(2,4)}
	limit = 21 + target[BOT]*2 + maxf(target[GLASS]*1.95,target[GEAR]*1.8)
