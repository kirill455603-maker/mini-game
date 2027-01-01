extends "res://art.gd"

const F = preload("res://factory.gd")
const SAVE = "user://shifts.cfg"
var sim
var pos := {}
var stage := 0
var daily := ""
var today_best := {}
var unlocked := 0
var best := {}
var mode := "play"
var speed := 1
var drag := -1
var finger := Vector2.ZERO
var clock := 0.0
var flash := 0.0
var message := ""
var message_time := 0.0
var actions := {}
var particles := []
var shop
var polar := false
var owned := false
var busy := false
var sounds := true
var player: AudioStreamPlayer
var effects := {}
var accumulator := 0.0

func _ready():
	var config = ConfigFile.new()
	if config.load(SAVE) == OK:
		unlocked = maxi(0, int(config.get_value("game","level",0)))
		today_best = config.get_value("game","today_best",{})
		best = config.get_value("game","best",{})
		sounds = config.get_value("game","sounds",true)
		polar = config.get_value("game","polar",false)
		owned = config.get_value("game","owned",false)
	if Engine.has_singleton("FactoryShop"):
		shop = Engine.get_singleton("FactoryShop")
		shop.connect("result", _result)
	player = AudioStreamPlayer.new()
	add_child(player)
	for freq in [245,420,660,880]:
		var data = PackedByteArray()
		for n in 3600:
			var v = sin(TAU*freq*n/22050.0)*pow(1-n/3600.0,3)
			data.append(int(45*v)&255)
		var clip = AudioStreamWAV.new()
		clip.mix_rate = 22050
		clip.format = AudioStreamWAV.FORMAT_8_BITS
		clip.data = data
		effects[freq] = clip
	get_viewport().size_changed.connect(_layout)
	_layout()
	start(unlocked)
	print("Potok ready")

func _layout():
	position = (get_viewport_rect().size - Vector2(720,1280))/2

func save():
	var config = ConfigFile.new()
	for key in ["best","today_best","sounds","owned","polar"]:
		config.set_value("game",key,get(key))
	config.set_value("game","level",unlocked)
	config.save(SAVE)

func sound(freq: int):
	if sounds:
		player.stream = effects[freq]
		player.play()

func start(level: int, day := ""):
	daily = day
	stage = level
	mode = "play"
	speed = 1
	drag = -1
	particles.clear()
	flash = 0
	message_time = 0
	sim = F.new(stage)
	if daily: sim.daily_order(daily)
	sim.delivered.connect(_delivered)
	pos = {0:Vector2(122,390),1:Vector2(122,644),2:Vector2(122,900),
		3:Vector2(598,390),4:Vector2(598,644),5:Vector2(360,900),6:Vector2(360,495)}
	if stage == 0:
		pos = {0:Vector2(164,406),1:Vector2(536,628),6:Vector2(182,872)}
	elif stage < 3:
		pos = {0:Vector2(145,415),1:Vector2(565,415),2:Vector2(565,857),6:Vector2(145,857)}
	elif stage == 3:
		pos[6] = Vector2(380,805)
		pos[4] = Vector2(598,690)
	if daily and daily.hash()%2 == 0:
		for i in pos: pos[i].x = 720 - pos[i].x
	queue_redraw()

func _delivered(k: int):
	flash = 0.45
	sound(660)
	for j in 14:
		var v = Vector2.from_angle(randf()*TAU)*randf_range(145,300)
		particles.append([pos[6],v,0.65,COLORS[k]])

func _process(dt):
	clock += dt
	flash -= dt
	message_time -= dt
	for i in range(particles.size()-1,-1,-1):
		var p = particles[i]
		p[0] += p[1]*dt
		p[1].y += dt*260
		p[2] -= dt
		if p[2] < 0: particles.remove_at(i)
	if mode == "play":
		accumulator += minf(dt,0.2)*speed
		while accumulator >= 1.0/60:
			sim.step(1.0/60)
			accumulator -= 1.0/60
		if sim.won():
			mode = "won"
			print("Potok complete ",stage+1)
			drag = -1
			sound(880)
			if daily:
				if not sim.bonus:
					today_best = {daily: minf(today_best.get(daily,INF),sim.elapsed)}
			else:
				unlocked = maxi(unlocked,stage+1)
				if not sim.bonus:
					best[stage] = minf(best.get(stage,INF),sim.elapsed)
			save()
		elif sim.lost():
			drag = -1
			mode = "lost"
			sound(245)
	queue_redraw()

func _notification(what):
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if mode == "play":
			drag = -1
			mode = "pause"
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not busy:
		if mode == "pause": mode = "play"
		elif mode == "play": mode = "pause"
		elif mode in ["shop","levels"]: mode = "pause"
		drag = -1

func nearest(p: Vector2) -> int:
	for i in sim.active:
		if (pos[i]-p).abs().x <= 88 and absf(pos[i].y-p.y) <= 91: return i
	return -1

func _input(e):
	if e is InputEventMouseMotion:
		finger = e.position - position
	if not e is InputEventMouseButton or e.button_index != MOUSE_BUTTON_LEFT: return
	finger = e.position - position
	if e.pressed:
		for key in actions:
			if actions[key].has_point(finger):
				act(key)
				return
		if mode == "play":
			drag = nearest(finger)
			if drag == 6: drag = -1
	elif mode == "play" and drag >= 0:
		var end = nearest(finger)
		if end == drag and stage >= 5:
			sim.speed_up(drag)
			sound(420)
		elif sim.link(drag,end):
			sound(420)
			message_time = 0
		elif end != -1 and not sim.valid(drag,end):
			notice("Подходящие цеха подсвечены при перетаскивании")
		drag = -1

func notice(t: String):
	message = t
	message_time = 3

func act(key: String):
	drag = -1
	sound(420)
	match key:
		"pause","shop","levels","play": mode = key
		"retry": start(stage,daily)
		"daily": start(7,Time.get_date_string_from_system())
		"return": start(unlocked)
		"next": start(stage+1)
		"speed": speed = 3-speed
		"sound":
			sounds = not sounds
			save()
		"theme":
			polar = not polar
			save()
		"buy","restore","video":
			if not busy and shop:
				busy = true
				shop.call(key)
		_:
			if key.is_valid_int() and int(key) <= unlocked: start(int(key))
	actions.clear()

func _result(value: String):
	busy = false
	match value:
		"time":
			if mode == "lost" and sim.extend(): mode = "play"
		"owned":
			owned = true
			polar = true
			save()
			notice("Тема «Полюс» открыта")
		"empty":
			owned = false
			polar = false
			save()
			notice("Покупок не найдено")
		_: notice("Не удалось завершить. Попробуйте позже.")

func title(i: int) -> String:
	return F.TITLES[i] if i < 8 else "Экспресс • %02d" % (i-7)

func button(key: String, r: Rect2, t: String, accent := false, enabled := true):
	if enabled: actions[key] = r
	box(r,LIME if accent else TILE,22)
	label(t,r.get_center(),29,(INK if accent else PAPER) if enabled else MUTE,0,r.size.x-22)

func _draw():
	if not sim: return
	actions.clear()
	draw_rect(Rect2(-position,get_viewport_rect().size),Color("142f44") if polar else INK)
	for x in range(24,720,32):
		for y in range(296,1010,32):
			draw_circle(Vector2(x,y),2,Color("3c5669") if polar else Color("27374a"))
	label(daily if daily else "СМЕНА  %02d" % (stage+1),Vector2(39,60),22,LIME,1)
	label("Заказ дня" if daily else title(stage),Vector2(37,111),40,PAPER,1,440)
	button("pause",Rect2(595,43,88,88),"")
	for x in [623,646]: box(Rect2(x,70,10,34),PAPER,4)
	button("speed",Rect2(491,43,88,88),"×%d" % speed,speed==2)
	box(Rect2(36,162,648,108),Color("1b293c"),26)
	var time = "∞" if sim.limit == 0 else str(ceili(sim.limit-sim.elapsed))+" с"
	label(time,Vector2(601,215),40,Color("ff9167") if sim.limit and sim.limit-sim.elapsed < 8 else PAPER)
	draw_line(Vector2(525,186),Vector2(525,246),Color("39495d"),2)
	var w = 448.0/sim.target.size()
	var x0 = 59.0
	for k in sim.target:
		var compressed = w < 160
		icon(k,Vector2(x0+23,204),0.60 if compressed else 0.78)
		var t = "%d/%d" % [sim.count[k], sim.target[k]]
		if sim.target.size() == 1: t = "На склад     " + t
		label(t,Vector2(x0+59,205),30,PAPER,1,w-69)
		box(Rect2(x0+5,241,w-14,7),Color("435469"),4)
		if sim.count[k]:
			box(Rect2(x0+5,241,(w-14)*sim.count[k]/sim.target[k],7),COLORS[k],4)
		x0 += w
	for a in sim.routes: belt(a,sim.routes[a])
	for c in sim.cargo:
		var p = point(c.a,c.b,c.t)
		draw_circle(p,21,INK)
		icon(c.a,p,0.56)
	if drag >= 0:
		draw_dashed_line(pos[drag],finger,COLORS[drag],7,14)
		icon(drag,finger,0.7)
	elif stage < 2:
		var chain = [0,1,6] if stage==0 else [0,1,2,6]
		for j in chain.size()-1:
			var a = chain[j]
			if not sim.routes.has(a):
				var b = chain[j+1]
				draw_dashed_line(pos[a],pos[b],Color("607991"),5,14)
				var h = point(a,b,0.31+0.38*fmod(clock*0.68,1.0))
				draw_circle(h,22,Color(LIME,0.22))
				draw_circle(h,11,LIME)
				break
	for i in sim.active: machine(i)
	for p in particles: draw_circle(p[0],p[2]*8,p[3])
	hints()
	if mode != "play": overlay()
	if message_time > 0:
		box(Rect2(27,1140,666,82),PAPER,20)
		label(message,Vector2(360,1181),24,INK,0,622)

func point(a: int,b: int,t: float) -> Vector2:
	return pos[a].lerp(pos[b],t)

func belt(a: int,b: int):
	var start_pos = pos[a]
	var end_pos = pos[b]
	var v = end_pos-start_pos
	draw_line(start_pos,end_pos,Color("070f1c"),39,true)
	draw_line(start_pos,end_pos,COLORS[a].darkened(0.42),30,true)
	draw_line(start_pos,end_pos,Color("1f2c3b"),22,true)
	var steps = ceili(v.length()/39)
	for j in steps:
		var p = point(a,b,(j+fmod(clock*speed*1.6,1.0))/steps)
		var d = v.normalized()*7
		draw_polyline([p-d+d.orthogonal(),p,p-d-d.orthogonal()],COLORS[a],4,true)

func machine(i: int):
	var p = pos[i]
	var c = COLORS[i]
	var highlighted = drag >= 0 and sim.valid(drag,i)
	var r = Rect2(p-Vector2(82,80),Vector2(164,160))
	if highlighted or sim.boost == i or (i==6 and flash > 0):
		box(r.grow(9),Color(c,0.24),38)
	box(Rect2(r.position+Vector2(0,8),r.size),Color("080f1c"),28)
	box(r,Color("25384d") if not polar else Color("285372"),28,c if highlighted or drag==i or sim.boost==i else Color("42556c"),4)
	icon(i,p+Vector2(0,-21),1.22)
	label(F.NAMES[i],p+Vector2(0,42),25,PAPER)
	if i != 6:
		box(Rect2(p+Vector2(-49,64),Vector2(98,6)),INK,3)
		if sim.progress[i]>0.03:
			box(Rect2(p+Vector2(-49,64),Vector2(98*sim.progress[i],6)),c,3)
		var x = p.x - (F.INPUTS[i].size()-1)*31
		for k in F.INPUTS[i]:
			box(Rect2(x-30,p.y-98,60,37),INK,14,Color("495c70"),2)
			icon(k,Vector2(x-11,p.y-80),0.38)
			label(str(sim.stock[i][k]),Vector2(x+12,p.y-80),19,COLORS[k])
			x+=62
	if sim.boost == i:
		box(Rect2(p+Vector2(35,-86),Vector2(58,38)),LIME,15)
		label("×2",p+Vector2(64,-67),22,INK)

func hints():
	box(Rect2(36,1040,648,182),Color("1b293c"),28)
	var heading = "КАК ИГРАТЬ" if stage < 8 else "ЭКСПРЕСС"
	var info = F.LESSONS[stage] if stage < 8 else "Выполните все заказы до конца смены.\nКасанием переносите ускоритель."
	if stage >= 6 and sim.count[5] == sim.target[5]:
		heading = "РОБОТЫ ГОТОВЫ"
		info = "Переключите нужные цеха на склад.\nСледите за счётчиками заказов вверху."
	if sim.routes.is_empty() and sim.limit:
		heading = "ВРЕМЯ ПОЙДЁТ С ПЕРВОЙ ЛИНИИ"
	if stage < 2 and sim.routes.size() == sim.active.size()-1:
		heading = "ЛИНИЯ ЗАПУЩЕНА"
		info = "Груз уже в пути. Нажмите ×1 вверху,\nчтобы ускорить время вдвое."
	if stage == 2 and sim.count[1] == 3 and sim.routes.get(1) != 2:
		heading = "СЛИТКИ ДОСТАВЛЕНЫ"
		info = "Соедините слиток с шестернёй,\nа шестерню — со складом."
	label(heading,Vector2(65,1081),21,LIME,1,590)
	var lines = info.split("\n")
	for j in lines.size(): label(lines[j],Vector2(65,1131+j*37),26,PAPER,1,590)

func menu_button(key: String, y: int, t: String, primary := false, enabled := true):
	button(key,Rect2(114,y,492,86),t,primary,enabled)

func overlay():
	actions.clear()
	draw_rect(Rect2(-position,get_viewport_rect().size),Color("0a101def"))
	box(Rect2(70,235,580,810),Color("18273b"),38,Color("3c5067"),3)
	label("П О Т О К    /    %02d" % (stage+1),Vector2(360,304),25,LIME)
	var heading = {"pause":"Пауза","won":"Заказ готов!","lost":"Время вышло",
		"levels":"Выбор смены","shop":"Мастерская"}[mode]
	label(heading,Vector2(360,385),48,PAPER)
	match mode:
		"pause":
			menu_button("play",462,"Продолжить",true)
			menu_button("retry",570,"Начать заново")
			menu_button("levels",678,"Выбрать смену")
			menu_button("shop",786,"Мастерская")
			menu_button("sound",894,"Звук  •  " + ("вкл" if sounds else "выкл"))
		"won","lost":
			var won = mode=="won"
			icon(6 if won else 5,Vector2(360,504),1.8)
			label("%.1f с   /   Линий проложено: %d" % [sim.elapsed,sim.moves],Vector2(360,615),26)
			if won:
				var record = "Рекорд  %.1f с" % best[stage] if stage in best else "С дополнительным временем"
				if daily:
					record = "Сегодня  %.1f с" % today_best[daily] if daily in today_best else "С дополнительным временем"
				label(record,Vector2(360,674),25,LIME)
				if daily: menu_button("return",744,"К обычным сменам",true)
				else: menu_button("next",744,"Далее  •  "+title(stage+1),true)
				menu_button("retry",864,"Улучшить время")
			else:
				menu_button("retry",675,"Повторить бесплатно",true,not busy)
				if shop and not sim.bonus:
					menu_button("video",780,"Загрузка…" if busy else "Реклама  •  +15 секунд",false,not busy)
				menu_button("levels",885,"Выбрать смену",false,not busy)
		"levels":
			for i in 9:
				var n = i if i<8 else maxi(unlocked,8)
				var rect = Rect2(111+(i%3)*171,470+(i/3)*123,154,103)
				var t = "%02d" % (i+1) if i<8 else "∞"
				button(str(n),rect,t if n<=unlocked else "—",n==unlocked,n<=unlocked)
				if n in best: label("%.1f с" % best[n],rect.get_center()+Vector2(0,31),17,INK if n==unlocked else LIME)
			var today = Time.get_date_string_from_system()
			var text = "Заказ дня" if unlocked >= 8 else "Заказ дня  •  после смены 8"
			if today in today_best: text += "   %.1f с" % today_best[today]
			menu_button("daily",826,text,unlocked>=8,unlocked>=8)
			menu_button("pause",929,"Назад")
		"shop":
			icon(4,Vector2(360,508),1.9)
			label("Тема «Полюс»",Vector2(360,604),33)
			label("Меняет цвета поля и цехов",Vector2(360,656),24,MUTE)
			if owned:
				menu_button("theme",707,"Выключить" if polar else "Включить",true)
			elif shop and shop.canPay():
				menu_button("buy",707,"Купить в RuStore",true,not busy)
				menu_button("restore",807,"Восстановить покупки",false,not busy)
			else:
				label("Покупки недоступны",Vector2(360,765),27,MUTE)
			menu_button("pause",911,"Назад")
