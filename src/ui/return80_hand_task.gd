extends "res://src/ui/road78_hand_task.gd"
## Autumn 1943. The four tasks are untimed. Both solvers check the whole
## remaining layout, so a valid early move never forces a restart.
const STORY := {
	"cart": [
		"В обратный путь",
		"Мама платок завяжет, а потом потянет за уголок, он и распустится. Мои узлы теперь ножом резать придётся.",
		"Размести восемь узелков в задней части телеги. Впереди поедут дети. Число на каждом узелке показывает, сколько клеток он займёт.",
		"Выбери узелок, потом первую клетку. Клади по стрелке вправо или вниз. Для остальных тоже оставь место.",
		"Всё уместилось. Теперь можно сажать ребят."],
	"shelter": [
		"Чтобы не текло",
		"В лесу, бывало, лежу и звёзды считаю. А тут лягу и буду эти доски считать.",
		"На каждый пролёт подбери две доски. Одна должна зайти на другую ровно на одно деление. Для пролёта в пять годятся, к примеру, две тройки.",
		"Выбери доску, потом пролёт. Первую клади от левого края, вторую от правого. Доски нужны все.",
		"Я мелом черту провёл. По ней и положим."],
	"lesson": [
		"Нитка на троих",
		"Спросил, что писать на обложке. Учительница говорит, пока ничего. На обложке тоже будем решать.",
		"Подбери два листка одной высоты. Прошей сгиб от середины к надрыву, потом к дальнему краю и обратно в середину.",
		"Нажимай на проколы вдоль сгиба. Надрыв обведён мелом. На каждую тетрадку хватит одной нитки.",
		"Три тетрадки. Ещё бы карандаш на троих."],
	"letter": [
		"Куда передать ответ",
		"У Анны Павловны лист в кармане размок. Взял я его сушить, а он у меня в руках на полоски разошёлся.",
		"Собери две записки для соседей. Сверяй, что каждый сказал о себе, о родных и о том, где его искать.",
		"Выбери полоску, потом строку на одном из листков. Имена вымышлены. Пришёл ли ответ, Коля не знает.",
		"Перепишу начисто. Бумажки прижму камнем."]
}
const DEST := 20
const ITEMS := ["Половик","Подстилка","Одеяло","Ватник","Скатерть","Платок","Миски","Чугунок"]
const LENGTH := [3,3,2,2,2,2,1,1]
const FIELDS := ["Кто просил","Кого ищет","Примета","Куда нести"]
# Fictional children. Each possible pair has distinct kin, features and
# places. Spelling out the words on the card avoids relying on colour.
const NOTES := [
	["Меня зовут Ваня. Бабушка носит платок с луной. Буду ждать у ручейка.",
	 "Ваня","бабушку","платок с месяцем","к ручью"],
	["Я Тася. Мой брат сам себе сшил сумку. Спросите меня у мельника.",
	 "Тася","брата","самодельная сумка","на мельницу"],
	["Я Филя. Мама сама заштопала рукав. Оставьте весточку учительнице.",
	 "Филя","маму","штопаный рукав","в школу"],
	["Я Уля. У тёти на шее бусы. Найдёте её, спросите меня у старой яблони.",
	 "Уля","тётю","бусы","в сад"],
	["Я Лёва. У отца на руке шрам. Передайте весть через перевозчика.",
	 "Лёва","отца","рубец на руке","к лодке"],
	["Я Дуся. Сестра носит две косы. Ждать буду у колодезного журавля.",
	 "Дуся","сестру","две косички","к колодцу"],
	["Я Ося. Дедушка плохо слышит. Спросите меня у кузнеца.",
	 "Ося","дедушку","туг на ухо","к кузнецу"],
	["Меня Галя зовут. У дяди палка из орешника. Я живу у моста за баней.",
	 "Галя","дядю","ореховая палка","к мостику"]
]
var upright: Array[bool] = []
var spans: Array[int] = []
var starters: Array[int] = []
var pair: Array[int] = []
var thread: Array[int] = []
var notes: Array[int] = []


func build(activity: String, value: int) -> void:
	kind = activity
	info = STORY[kind]
	rng.seed = value ^ hash(kind)
	scene = 0
	done = false
	selected = -1
	piece = _shuffle(6 if kind=="lesson" else 8)
	marks.resize(piece.size())
	marks.fill(-1)
	match kind:
		"cart":
			# Create only arrangements that can be tiled without rotating.
			upright.resize(8)
			for attempt in 16:
				var count := 0
				for i in 8:
					upright[i] = piece[i]<2 if attempt==15 else LENGTH[piece[i]]>1 and rng.randi()%2==1
					count += int(upright[i])
				if count in [2,3,4] and _tile(0,255):
					break
			note = "Сначала примерю, где ляжет длинное."
		"shelter":
			spans.clear()
			starters.assign([-1,-1,-1,-1])
			answer.clear()
			for i in 4:
				var width := rng.randi_range(5+i,7+i)
				var first := rng.randi_range(maxi(width-5,2),mini(6,width-1))
				spans.append(width)
				answer.append(first)
				answer.append(width+1-first)
			spans.sort()
			note = "У стыка доски немного перекроют друг друга."
		"lesson":
			thread.clear()
			pair.clear()
			answer = _shuffle(3)
			note = "У высоких листков сгиб длиннее."
		"letter":
			notes = _shuffle(NOTES.size())
			note = "У каждого свой листок."


func move(id: int) -> void:
	if done or id<0:
		return
	if kind=="lesson":
		_book(id)
		return
	if id<marks.size() and marks[id]<0:
		selected = -1 if id==selected else id
		if selected<0:
			note = "Возьму другое."
		elif kind=="cart":
			if LENGTH[piece[id]]==1:
				note = "Сюда нужна всего одна клетка."
			else:
				note = "Теперь найду верхнюю клетку." if upright[id] else "Теперь найду левую клетку."
		elif kind=="shelter":
			note = "Где ей будет впору?"
		else:
			note = "К чему подходит эта полоска?"
		return
	if id<DEST or id>=DEST+destinations():
		return
	if selected<0:
		note = "Сначала нужно выбрать, что положить."
		return
	var dest := id-DEST
	if not legal(selected,dest):
		match kind:
			"cart":
				note = "Остальным места не хватит." if shape(selected,dest)&occupied()==0 and shape(selected,dest)!=0 else "Не входит. Примерю от другой клетки."
			"shelter":
				note = "Так без щелей все четыре не закрыть. Примерю иначе."
			"letter":
				note = "Что-то не сходится. Ещё раз перечитаю."
		return
	if kind=="shelter" and starters[dest]<0:
		starters[dest] = selected
	marks[selected] = dest
	selected = -1
	done = not marks.has(-1)
	match kind:
		"cart": note = "Легло ровно."
		"shelter": note = "Сошлись внахлёст." if marks.count(dest)==2 else "От другого края нужна доска на %d."%needed(dest)
		"letter": note = "Так и запишу."


func destinations() -> int:
	match kind:
		"cart": return 16
		"shelter": return 4
	return 8


func hint() -> int:
	if done:
		return -1
	if kind=="lesson":
		if not pair.is_empty():
			return DEST+stitch()
		if selected<0:
			return marks.find(-1)
		return piece.find(piece[selected]^1)
	if selected<0:
		return marks.find(-1)
	for dest in destinations():
		if legal(selected,dest):
			return DEST+dest
	return -1


func legal(id: int, dest: int) -> bool:
	match kind:
		"cart":
			var form := shape(id,dest)
			var filled := occupied()
			if not form or form&filled:
				return false
			var left := 0
			for i in 8:
				if marks[i]<0 and i!=id:
					left |= 1<<i
			return _tile(filled|form,left)
		"shelter":
			if marks.count(dest)>=2:
				return false
			marks[id] = dest
			var fits := _roof()
			marks[id] = -1
			return fits
	return piece[id]==dest


func shape(id: int, at: int) -> int:
	var n: int = LENGTH[piece[id]]
	if (at>>2 if upright[id] else at%4)+n>4:
		return 0
	var form := 0
	for j in n:
		form |= 1<<(at+j*(4 if upright[id] else 1))
	return form


func occupied() -> int:
	var cells := 0
	for id in 8:
		if marks[id]>=0:
			cells |= shape(id,marks[id])
	return cells


func _tile(cells: int, left: int) -> bool:
	if left==0:
		return cells==65535
	var at := 0
	while cells&(1<<at):
		at += 1
	var seen := 0
	for i in 8:
		if not (left&(1<<i)):
			continue
		var form := shape(i,at)
		if not form or cells&form or seen==form:
			continue
		if _tile(cells|form,left^(1<<i)):
			return true
		seen = form
	return false


func needed(row: int) -> int:
	var size := spans[row]+1
	for id in 8:
		if marks[id]==row:
			size -= answer[piece[id]]
	return size


func _roof() -> bool:
	var row := -1
	for i in 4:
		var count := marks.count(i)
		var missing := needed(i)
		if count==2 and missing!=0 or count==1 and (missing<2 or missing>6):
			return false
		if count==1 or count==0 and row<0:
			row = i
	if row<0:
		return true
	for id in 8:
		if marks[id]<0:
			marks[id] = row
			var good := _roof()
			marks[id] = -1
			if good:
				return true
	return false


func torn() -> int:
	return 0 if answer[mini(2,scene)]%2==0 else 2


func stitch() -> int:
	return [1,torn(),2-torn(),1][thread.size()]


func _book(id: int) -> void:
	if not pair.is_empty():
		if id!=DEST+stitch():
			note = "Веди иголку от середины к надрыву, потом к другому краю и в середину."
			return
		thread.append(id-DEST)
		if thread.size()==4:
			marks[pair[0]] = scene
			marks[pair[1]] = scene
			scene += 1
			done = scene==3
			pair.clear()
			thread.clear()
			note = "Готово. Для следующей ещё два листка."
		else:
			note = ["","Теперь к надрыву.","К дальнему краю.","Снова в середину."][thread.size()]
		return
	if id>=6 or marks[id]>=0:
		return
	if id==selected:
		selected = -1
		note = "Присмотрюсь ещё раз."
	elif selected<0:
		selected = id
		note = "Теперь листок такой же высоты."
	elif piece[id]>>1!=piece[selected]>>1:
		note = "Края не сходятся. Поищу ещё."
	else:
		pair.assign([selected,id])
		selected = -1
		note = "Проколы совпали. Начну с середины."
