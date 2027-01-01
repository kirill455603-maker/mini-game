extends SceneTree

const F = preload("res://factory.gd")
var failures = 0

func check(ok: bool, message: String):
	if not ok:
		printerr(message)
		failures += 1

func _init():
	var f = F.new(0)
	check(not f.link(F.ORE, F.DEPOT), "No raw ore at depot")
	check(not f.link(F.BAR, F.GEAR), "No locked press")
	f.link(F.ORE, F.BAR)
	for i in 900: f.step(0.03)
	check(f.stock[F.BAR][F.ORE] == 4, "Capacity")
	f.speed_up(0)
	check(f.boost == -1, "Boost locked")
	f = F.new(2)
	f.step(99)
	check(f.elapsed == 0, "Planning is free")
	f.link(0, 1)
	f.link(1, F.DEPOT)
	for i in 140: f.step(0.03)
	f.link(1, 2)
	for i in 60: f.step(0.03)
	check(f.count[1] == 1, "Shipment survives rerouting")
	for i in 2000: f.step(0.03)
	check(f.lost() and f.extend() and not f.lost(), "Reward")
	for i in 600: f.step(0.03)
	check(not f.extend(), "One reward")
	for level in 46:
		f = F.new(level if level < 32 else 7)
		if level >= 32:
			f.daily_order("2027-01-%02d" % (level-31))
		for a in f.active:
			for b in f.active:
				if b != F.DEPOT and f.valid(a,b): f.link(a,b)
		f.speed_up(F.BOT)
		for tick in 4500:
			for k in f.target:
				var next = f.routes.get(k, -1)
				if next == F.DEPOT: continue
				if next != -1:
					var needed = f.target.get(next, 0)
					if next == F.GEAR: needed += f.target.get(F.BOT, 0)
					var sent = f.stock[next][k] + f.pending(k,next) + f.count[next]
					for c in f.cargo:
						if c.a == next: sent += 1
					if next == F.GEAR and F.BOT in f.target:
						sent += f.stock[F.BOT][next] + f.count[F.BOT] + f.pending(F.BOT,F.DEPOT)
					if sent < needed: continue
				f.link(k,F.DEPOT)
			f.step(1.0/60)
			if f.won() or f.lost(): break
		print("Shift ", level+1, " finished at ", f.elapsed, " / ", f.limit)
		check(f.won(), "Unsolved shift %d" % (level+1))
	quit(failures)
