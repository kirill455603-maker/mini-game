extends "res://art.gd"

const Network = preload("res://network.gd")
const REGIONS = ["Металлургия","Фермерство","Электроника","Химия","Автопром","Логистика"]
const MODES = {"classic":"Классика", "calm":"Спокойный", "daily":"Заказ дня",
	"weekly":"Заказ недели", "hard":"Сложный", "campaign":"Кампания"}
const GOODS = [["Руда","Сталь","Шестерня","Кварц","Стекло","Робот","Склад"],
	["Зерно","Мука","Хлеб","Молоко","Сыр","Сэндвич","Склад"],
	["Медь","Провод","Плата","Кремний","Чип","Компьютер","Склад"],
	["Нефть","Смола","Пластик","Соль","Хлор","Трубы","Склад"],
	["Руда","Сталь","Кузов","Каучук","Шина","Авто","Склад"],
	["Бревно","Доска","Палета","Бумага","Коробка","Груз","Склад"]]
const RULES = ["Базовая цепочка","Большие партии","Спрос на чипы","Малые буферы","Долгая сборка","Медленные рейсы"]
const UPGRADES = {
	"route":["Обходной путь","Излишек едет прямо на склад"],
	"truck":["Грузовик","+1 машина на каждом маршруте"],
	"storage":["Складской модуль","+2 места в каждом буфере"],
	"power":["Новый станок","+15% к мощности цехов"],
	"express":["Экспресс","+30% к скорости перевозок"]
}
const MEDALS = ["Первый заказ","Пять заказов подряд","Сто поставок","КПД 75% за три заказа",
	"Сложный режим • 4 заказа","Испытание дня","Испытание недели","Все регионы"]
const SLOT = "user://network.save"
var network := false
var sim
var pos := {}
var mode := "play"
var medals := {}
var records := {}
var regions := 1
var next_save := 0.0
var finished := false
var pending := ""


func challenge_seed(kind: String) -> int:
	var day = int(Time.get_unix_time_from_system()/86400)
	return day if kind=="daily" else (day+3)/7

func open_network(kind: String, region_id := 0, snapshot := {}) -> bool:
	var key = challenge_seed(kind) if kind in ["daily","weekly"] else randi()
	var model = Network.new(kind,key,region_id)
	if snapshot and not model.restore(snapshot): return false
	sim = model
	pos = sim.positions
	mode = "upgrade" if sim.choices else "play"
	network = true
	finished = false
	next_save = 0
	return true

func checkpoint():
	if not network or finished or sim == null: return
	var file = FileAccess.open(SLOT+".tmp",FileAccess.WRITE)
	if not file: return
	file.store_var([1,sim.mode,sim.region,sim.snapshot()])
	file.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(SLOT+".tmp"),ProjectSettings.globalize_path(SLOT))

func resume_session() -> bool:
	if not FileAccess.file_exists(SLOT): return false
	var file = FileAccess.open(SLOT,FileAccess.READ)
	if not file: return false
	var data = file.get_var()
	if not data is Array or data.size()!=4 or data[0]!=1: return false
	if data[1] not in MODES or data[2] not in range(REGIONS.size()) or not data[3] is Dictionary: return false
	if data[3].get("mode") != data[1] or data[3].get("region") != data[2]: return false
	return open_network(data[1],data[2],data[3])

func record_key() -> String:
	if sim.mode in ["daily","weekly"]: return sim.mode + str(sim.map_seed)
	if sim.mode=="campaign": return "campaign"+str(sim.region)
	return sim.mode

func award():
	if sim.bonus: return
	var key = record_key()
	records[key] = maxi(records.get(key,0), sim.score)
	if sim.orders >= 1: medals[0] = true
	if sim.orders >= 5: medals[1] = true
	if sim.shipped >= 100: medals[2] = true
	if sim.orders >= 3 and sim.efficiency() >= 75: medals[3] = true
	if sim.mode=="hard" and sim.orders >= 4: medals[4] = true
	if sim.won() and sim.mode=="daily": medals[5] = true
	if sim.won() and sim.mode=="weekly": medals[6] = true
	if sim.won() and sim.mode=="campaign" and sim.region==REGIONS.size()-1: medals[7] = true

func end_session():
	finished = true
	if sim.won() and sim.mode=="campaign":
		regions = maxi(regions,mini(REGIONS.size(),sim.region+2))
	award()
	if FileAccess.file_exists(SLOT):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SLOT))
