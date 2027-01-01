extends "res://session.gd"

const F = preload("res://factory.gd")
const SAVE = "user://shifts.cfg"
var stage := 0
var unlocked := 0
var best := {}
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
var reward_session
var sounds := true
var player: AudioStreamPlayer
var effects := {}
var accumulator := 0.0

func _ready():
	var config = ConfigFile.new()
	if config.load(SAVE) == OK:
		unlocked = maxi(0, int(config.get_value("game","level",0)))
		records = config.get_value("game","records",{})
		medals = config.get_value("game","medals",{})
		regions = config.get_value("game","regions",1)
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
	start(mini(7,unlocked))
	if unlocked or FileAccess.file_exists(SLOT): mode = "home"
	print("Potok ready")

func _layout():
	position = (get_viewport_rect().size - Vector2(720,1280))/2

func save():
	var config = ConfigFile.new()
	for key in ["best","records","medals","regions","sounds","owned","polar"]:
		config.set_value("game",key,get(key))
	config.set_value("game","level",unlocked)
	config.save(SAVE)

func sound(freq: int):
	if sounds:
		player.stream = effects[freq]
		player.play()

func start(level: int):
	checkpoint()
	network = false
	art_region = 0
	stage = level
	mode = "play"
	speed = 1
	drag = -1
	particles.clear()
	flash = 0
	message_time = 0
	sim = F.new(stage)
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
	queue_redraw()

func _delivered(k: int):
	flash = 0.45
	sound(660)
	for j in 14:
		var v = Vector2.from_angle(randf()*TAU)*randf_range(145,300)
		particles.append([pos[6]+v.normalized()*65,v,0.65,COLORS[k]])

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
		if network and (sim.won() or sim.lost()):
			end_session()
			save()
			mode = "summary"
			drag = -1
			sound(880 if sim.won() else 245)
		elif network and sim.choices:
			mode = "upgrade"
			drag = -1
			award()
			save()
			checkpoint()
			sound(880)
		elif network:
			next_save -= dt
			if next_save <= 0:
				next_save = 4
				checkpoint()
		elif sim.won():
			mode = "won"
			print("Potok complete ",stage+1)
			drag = -1
			sound(880)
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
		checkpoint()
		if mode == "play":
			drag = -1
			mode = "pause"
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if mode == "pause": mode = "play"
		elif mode == "play": mode = "pause"
		elif mode == "finish": mode = "pause"
		elif mode in ["shop","levels","regions","medals","replace","summary","modes"]: mode = "home"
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
		if network and end == -1 and finger.distance_to(pos[drag]) > 120:
			if sim.unlink(drag): notice("Маршрут снят")
		elif end == drag and ((network and sim.wave>=4) or (not network and stage>=5)):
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
		"pause","shop","levels","play","regions","medals","modes","finish": mode = key
		"home":
			checkpoint()
			mode = "home"
		"resume":
			if resume_session(): prepare_map()
			else: notice("Не удалось восстановить партию")
		"confirm": launch(pending)
		"retry":
			if network: launch(sim.mode+":"+str(sim.region))
			else: start(stage)
		"next":
			if stage < 7: start(stage+1)
			else: mode = "home"
		"stop":
			end_session()
			save()
			mode = "summary"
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
				if key == "video": reward_session = sim
				shop.call(key)
		_:
			if key.is_valid_int() and int(key) <= unlocked: start(int(key))
			elif key.begins_with("pick"):
				if sim.choose(int(key.right(1))):
					mode = "play"
					checkpoint()
			elif key.get_slice(":",0) in MODES:
				pending = key
				if FileAccess.file_exists(SLOT): mode = "replace"
				else: launch(key)
	actions.clear()

func launch(key: String):
	open_network(key.get_slice(":",0),int(key.get_slice(":",1)) if ":" in key else 0)
	prepare_map()

func prepare_map():
	art_region = sim.region
	sim.delivered.connect(_delivered)
	speed = 1
	drag = -1
	flash = 0
	particles.clear()
	message_time = 0
	checkpoint()

func _result(value: String):
	busy = false
	match value:
		"time":
			if mode == "lost" and reward_session == sim and sim.extend(): mode = "play"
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
	if mode != "play":
		overlay()
		draw_notice()
		return
	for x in range(24,720,32):
		for y in range(296,1010,32):
			draw_circle(Vector2(x,y),2,Color("3c5669") if polar else Color("27374a"))
	landscape()
	var tag = "ОБУЧЕНИЕ   /   %02d" % (stage+1)
	var caption = title(stage)
	if network:
		tag = "%s   /   ЗАКАЗ %02d" % [MODES[sim.mode].to_upper(), sim.wave]
		caption = REGIONS[sim.region]
	label(tag,Vector2(39,60),22,LIME,1,430)
	label(caption,Vector2(37,111),40,PAPER,1,440)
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
		if sim.target.size() == 1: t = (sim.consumer if network else "На склад") + "     " + t
		label(t,Vector2(x0+59,205),30,PAPER,1,w-69)
		box(Rect2(x0+5,241,w-14,7),Color("435469"),4)
		if sim.count[k]:
			box(Rect2(x0+5,241,(w-14)*sim.count[k]/sim.target[k],7),COLORS[k],4)
		x0 += w
	if network:
		if sim.wave >= 2: customer()
		for a in sim.bypasses(): draw_dashed_line(pos[a],pos[6],COLORS[a],8,13)
	for a in sim.routes: belt(a,sim.routes[a])
	for c in sim.cargo:
		var p = point(c.a,c.b,c.t)
		truck(c.a,p,(pos[c.b]-pos[c.a]).angle(),0.93)
	if drag >= 0:
		draw_dashed_line(pos[drag],finger,COLORS[drag],7,14)
		icon(drag,finger,0.7)
	elif not network and stage < 2:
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
	draw_notice()

func draw_notice():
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
	var stuck = network and sim.blocked(i)
	var queued = sim.load_size() if network and i == 6 else 0
	if stuck:
		box(r.grow(5+3*sin(clock*6)),Color("ff9167",0.30),32)
	building(i,p+Vector2(0,-17),1.0,sim.progress.get(i,0.0),stuck,queued,clock)
	var goods = GOODS[sim.region] if network else F.NAMES
	label(goods[i],p+Vector2(0,44),24,PAPER,0,149)
	if network and i==6:
		box(Rect2(p.x-47,p.y-98,94,37),INK,14)
		label("%d / %d" % [queued,sim.capacity],p+Vector2(0,-79),23,LIME)
	if i != 6:
		box(Rect2(p+Vector2(-49,64),Vector2(98,6)),INK,3)
		if sim.progress[i]>0.03:
			box(Rect2(p+Vector2(-49,64),Vector2(98*sim.progress[i],6)),c,3)
		var x = p.x - (F.INPUTS[i].size()-1)*31
		for k in F.INPUTS[i]:
			box(Rect2(x-30,p.y-98,60,37),INK,14,Color("495c70"),2)
			icon(k,Vector2(x-11,p.y-80),0.38)
			label(str(sim.stock[i][k]),Vector2(x+12,p.y-80),23,COLORS[k])
			x+=62
	if sim.boost == i:
		box(Rect2(p+Vector2(36,-59),Vector2(46,32)),LIME,15)
		label("×2",p+Vector2(59,-43),22,INK)

func hints():
	box(Rect2(36,1040,648,182),Color("1b293c"),28)
	if network:
		network_hints()
		return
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

func network_hints():
	var g = GOODS[sim.region]
	var info = ["Ведите от источника к цеху нужного цвета.","Затем отправьте продукт на склад."]
	match sim.wave:
		1: info = ["Цепочка: %s → %s → Склад" % [g[0],g[1]],"Ведите от здания к зданию. Пустое поле снимает линию."]
		2: info = ["Новый цех: %s → %s → Склад" % [g[1],g[2]],"Проведите новый путь из прежнего цеха."]
		3: info = ["Вторая линия: %s → %s → Склад" % [g[3],g[4]],"Запустите обе цепочки одновременно."]
		4: info = ["Сборка: %s + %s → %s" % [g[2],g[4],g[5]],"Коснитесь узкого места, чтобы дать ему ×2."]
		_:
			info = [sim.event_text if sim.event_text else "Склад отправляет товары по очереди.",
				"Завершите сборку, затем переключите цеха."]
			if sim.count[5] >= sim.target[5]:
				info[1] = "Отправьте оставшиеся товары на склад."
	if sim.blocked(6):
		info[1] = "Склад заполнен. Дождитесь отгрузки."
	elif sim.wave>1 and fmod(clock,8.0) > 5.5:
		for i in sim.routes:
			if sim.blocked(i):
				info[1] = "%s: очередь. Проверьте получателя." % g[i]
				break
	if drag>=0:
		var allowed = []
		for i in sim.active:
			if sim.valid(drag,i): allowed.append(g[i])
		if not allowed: allowed.append("нет заказов")
		info = ["%s → %s" % [g[drag],", ".join(allowed)],"Отпустите на пустом поле, чтобы снять линию."]
	label("%s   •   Линии %d/%d   •   %d очков" % [sim.consumer,sim.routes.size()+sim.bypasses().size(),sim.route_limit,sim.score],Vector2(62,1080),24,LIME,1,600)
	for j in 2: label(info[j],Vector2(62,1130+j*40),25,PAPER,1,597)

func overlay():
	actions.clear()
	draw_rect(Rect2(-position,get_viewport_rect().size),Color("0a101dfb"))
	box(Rect2(45,136,630,1008),Color("18273b"),42,Color("3c5067"),3)
	label("M I N I    F A C T O R Y",Vector2(360,199),24,LIME)
	var heading = {"pause":"Пауза","won":"Заказ готов!","lost":"Время вышло",
		"levels":"Обучение","shop":"Мастерская","home":"Ваш завод","regions":"Кампания",
		"upgrade":"Выберите улучшение","summary":"Итоги партии","modes":"Новая партия",
		"medals":"Достижения","finish":"Завершить?", "replace":"Новая сеть?"}[mode]
	label(heading,Vector2(360,278),46,PAPER,0,550)
	match mode:
		"home":
			building(5,Vector2(360,401),1.6,0.5,false,0,clock)
			var active_save = FileAccess.file_exists(SLOT)
			if active_save: menu_button("resume",503,"Продолжить сеть",true)
			else: menu_button("classic",503,"Классика",true)
			menu_button("modes",605,"Все режимы")
			menu_button("regions",707,"Кампания   •   %d / 6" % regions)
			menu_button("levels",809,"Обучение")
			menu_button("medals",911,"Достижения   •   %d / 8" % medals.size())
			menu_button("shop",1013,"Мастерская")
		"modes":
			var notes = ["До перегрузки","Без таймера","Меньше запасов и времени","6 заказов • смена в 00:00 UTC","9 заказов • с понедельника"]
			var j = 0
			for key in ["classic","calm","hard","daily","weekly"]:
				var y = 350+j*127
				button(key,Rect2(92,y,536,109),"")
				label(MODES[key],Vector2(360,y+35),30,PAPER)
				var row = key+str(challenge_seed(key)) if key in ["daily","weekly"] else key
				var extra = "  •  %d очков" % records[row] if row in records else ""
				label(notes[j]+extra,Vector2(360,y+76),23,MUTE)
				j+=1
			menu_button("home",1013,"Назад")
		"regions":
			for i in 6:
				var y = 348+i*109
				button("campaign:"+str(i),Rect2(93,y,534,95),"",false,i<regions)
				icon(i,Vector2(149,y+47),0.92)
				label(REGIONS[i],Vector2(202,y+31),27,PAPER if i<regions else MUTE,1)
				var detail = RULES[i] if i<regions else "Пройдите предыдущий регион"
				var key = "campaign"+str(i)
				if key in records: detail += "   •   %d очков" % records[key]
				label(detail,Vector2(202,y+67),22,MUTE,1,400)
			menu_button("home",1013,"Назад")
		"finish":
			label("Сохранение этой партии будет удалено.",Vector2(360,482),27,PAPER,0,550)
			label("Очки и достижения останутся.",Vector2(360,545),25,MUTE)
			menu_button("play",708,"Продолжить игру",true)
			menu_button("stop",832,"Завершить и подвести итоги")
		"replace":
			label("Текущая сеть будет заменена.",Vector2(360,463),29)
			label("Рекорды и достижения сохранятся.",Vector2(360,520),25,MUTE)
			menu_button("home",729,"Вернуться",true)
			menu_button("confirm",843,"Заменить сеть")
		"medals":
			for j in MEDALS.size():
				var y = 375 + j*79
				draw_circle(Vector2(133,y),17,LIME if j in medals else TILE)
				label(MEDALS[j],Vector2(180,y),27,PAPER if j in medals else MUTE,1,425)
			menu_button("home",1013,"Назад")
		"pause":
			menu_button("play",391,"Продолжить",true)
			menu_button("home",515,"Сохранить и выйти" if network else "Главное меню")
			menu_button("sound",639,"Звук  •  " + ("вкл" if sounds else "выкл"))
			if network:
				menu_button("finish",763,"Завершить партию")
				label("КПД %d%%  •  Доставлено %d" % [sim.efficiency(),sim.shipped],Vector2(360,928),25,LIME)
			else: menu_button("retry",763,"Начать заново")
		"upgrade":
			label("Заказ %d выполнен   •   %d очков" % [sim.orders,sim.score],Vector2(360,372),26,LIME)
			for j in sim.choices.size():
				var opt = UPGRADES[sim.choices[j]]
				var y = 445 + j*166
				button("pick"+str(j),Rect2(85,y,550,144),"")
				label(opt[0],Vector2(360,y+44),32,PAPER)
				label(opt[1],Vector2(360,y+98),24,MUTE,0,515)
			menu_button("home",1013,"Сохранить и выйти")
		"summary":
			var result = "Контракт закрыт" if sim.won() else ("Срок истёк" if sim.lost() else "Сеть остановлена")
			label(result,Vector2(360,376),32)
			label("%d очков" % sim.score,Vector2(360,465),52,LIME)
			label("Заказов %d   •   Поставок %d   •   КПД %d%%" % [sim.orders,sim.shipped,sim.efficiency()],Vector2(360,557),25,PAPER,0,560)
			label("Время %d с   •   Перестроений %d" % [sim.total_time,sim.moves],Vector2(360,608),26,MUTE)
			label("Личный рекорд   %d" % records.get(record_key(),0),Vector2(360,686),27,LIME)
			menu_button("retry",804,"Сыграть снова",true)
			menu_button("home",915,"Главное меню")
		"won","lost":
			var won = mode=="won"
			building(6 if won else 5,Vector2(360,455),1.65)
			label("%.1f с   /   Линий проложено: %d" % [sim.elapsed,sim.moves],Vector2(360,600),26)
			if won:
				label("Рекорд  %.1f с" % best[stage] if stage in best else "С дополнительным временем",Vector2(360,656),25,LIME)
				menu_button("next",726,"Далее  •  "+title(stage+1) if stage<7 else "Обучение пройдено",true)
				menu_button("retry",834,"Улучшить время")
			else:
				menu_button("retry",727,"Повторить бесплатно",true)
				if shop and not sim.bonus:
					menu_button("video",834,"Загрузка…" if busy else "Реклама  •  +15 секунд",false,not busy)
			menu_button("home",953,"Главное меню")
		"levels":
			for i in 8:
				var y = 343 + i*82
				var text = "%02d   %s" % [i+1, title(i)]
				if i in best: text += "   •   %.1f с" % best[i]
				button(str(i),Rect2(84,y,552,74),text,i==unlocked,i<=unlocked)
			menu_button("home",1013,"Назад")
		"shop":
			icon(4,Vector2(360,454),1.9)
			label("Тема «Полюс»",Vector2(360,552),33)
			label("Меняет цвета поля и цехов",Vector2(360,601),24,MUTE)
			if owned:
				menu_button("theme",707,"Выключить" if polar else "Включить",true)
			elif shop and shop.canPay():
				menu_button("buy",707,"Купить в RuStore",true,not busy)
				menu_button("restore",807,"Восстановить покупки",false,not busy)
			else: label("Покупки недоступны",Vector2(360,765),27,MUTE)
			menu_button("home",979,"Назад")

# Dispatch is automatic. Put the customer on a free plot beside the warehouse.
func customer():
	var plots = []
	for x in [116,360,604]:
		for y in [400,646,892]:
			var p = Vector2(x,y)
			var free = true
			for i in pos:
				if pos[i].distance_to(p)<150: free = false
			if free: plots.append(p)
	if plots.is_empty(): return
	var target = plots[sim.wave%plots.size()]
	var v = target - pos[6]
	draw_dashed_line(pos[6],target,Color("768aa2"),5,9)
	for k in sim.target:
		if sim.stock[6][k] > 0:
			truck(k,pos[6].lerp(target,sim.dispatch/sim.dispatch_period()),v.angle(),0.93)
			break
	box(Rect2(target-Vector2(76,68),Vector2(152,136)),Color("192739"),28)
	building(7,target+Vector2(0,-17),0.84)
	label(sim.consumer,target+Vector2(0,39),23,MUTE,0,142)
