extends "res://src/ui/road78_hand_task.gd"
## Same move/hint interface as the earlier tabletop, with independent
## puzzles. None requires remembering a timed sequence without a replay.
const STORY := {
	"triage": [
		"На тёплой печке",
		"Я сперва думал, что все серые. К окну поднёс, а у каждой свой рубчик и своя нитка.",
		"Собери сухие вещи по парам. Сверяй форму, цвет пряжи, узор и число полосок у края.",
		"Выбери вещь, потом её пару. У каждого цвета свой узор.",
		"Всё по парам. А что там под печкой?"],
	"grain": [
		"Мука для леса",
		"Колесо шло по выбитой колее. С правого борта на мой рукав сыпалась мука.",
		"Нагрузи повозку ровно. Положи на каждый борт по три мешка. Суммарный вес слева и справа должен совпасть.",
		"Выбери мешок, затем борт. Цифры показывают вес. Любой мешок можно перенести.",
		"Теперь колесо не задевает за борт."],
	"wagons": [
		"Вдоль дороги",
		"Сначала видно стекло. Потом номер на дверце, ещё мгновение и опять одна пыль.",
		"Запомни номера и направление проезда. Повтори по порядку, какая машина куда ехала.",
		"Нажми «Вспомнить», затем выбери номер и стрелку. В любой момент можно посмотреть снова.",
		"Всё удержал в голове."],
	"desks": [
		"Чернильница на двоих",
		"Анна Павловна перевернула картинки. За дверью скрипнула парта. А там никого.",
		"Вспомни, кто где сидел в двух сменах. Доска впереди, окно слева. За каждой партой двое.",
		"Выбери ученика по его словам, потом место. Соседи делили одну чернильницу.",
		"Все за партами. Будто урок сейчас начнётся."],
	"salt": [
		"Щепотка соли",
		"Ссыпали по щепотке. А я смотрел, как крупинки застревают в щели между досками.",
		"Отвесь соль трём семьям. Положи на левую чашу гири по заказу. На правую насыпь столько же соли.",
		"Гири можно снять. Добавляй одну или две меры, снимай по одной. Проверь вес и заверни соль.",
		"Три свёртка. Ни крупинки на столе."],
	"print": [
		"Школьная азбука",
		"На картонках остались круглые следы от кнопок. На нескольких по две дырочки.",
		"Собери строчку для малышей. Выбери нужную букву. Поверни её засечкой вверх и прикрепи к доске.",
		"С пробелом я справлюсь. Если попадётся лишняя буква, просто выбери другую.",
		"Прочтите, ребята. Я всё верно сложил?"],
	"home": [
		"Назад к зимовью",
		"Если в темноте идти, деревья одно на другое похожи. А у того пня корни как пальцы.",
		"Покажи по памяти дорогу от соснового завала до землянки. Вверху по порядку отмечены приметы.",
		"Нажимай на соседний участок вдоль тропинки. Если упёрся в чащу, пройди обратно.",
		"Нашёл. Под корнями знакомый дымок."]
}
const CLASS := [
	["Оля","Олей"],["Костя","Костей"],["Нина","Ниной"],
	["Федя","Федей"],["Маня","Маней"],["Гриша","Гришей"],
	["Лёня","Лёней"],["Рая","Раей"],["Боря","Борей"],
	["Валя","Валей"],["Люба","Любой"],["Сеня","Сеней"]]
const LOADS := [[1,4,7,2,4,6],[2,3,7,1,5,6],[1,5,7,2,3,8],[2,6,7,3,4,8],[3,5,8,2,7,7],[1,5,8,3,4,7]]
const WEIGHTS := [1,2,4,5]
const LAND := ["Завал","Пень","Дупло","Кухня","Землянка"]
const LIMIT := {"triage":2,"grain":2,"wagons":3,"desks":2,"salt":3,"print":1,"home":1}
var phrase := ""
var pupils: Array[int] = []
var verses: Array[String] = []
var recall := false
var second := false
var links: Array[Vector2i] = []
var path_order: Array[int] = []
var route: Array[int] = []
var weight := 0
var portions := 0
var load_ids: Array[int] = []


func build(activity: String, value: int) -> void:
	kind = activity
	info = STORY[activity]
	rng.seed = value ^ hash(kind)
	scene = 0
	done = false
	recall = kind=="wagons" and (value&1)==1
	second = (kind=="wagons" and (value&2)==2) or (kind=="grain" and (value&1)==1)
	if recall:
		scene = 1
	phrase = "МЫДОМА" if (value&1)==0 else "МЫЖИВЫ"
	if kind=="grain":
		# The return trip always includes a slack one-measure bag.
		var stock := [0,1,2,5] if second else [3,4]
		for i in _shuffle(stock.size()):
			load_ids.append(stock[i])
		if second:
			info = info.duplicate()
			info[1] = "На пустом боку мешка складки. Я заглянул внутрь, а на самом дне крошки."
	elif kind=="desks":
		pupils = _shuffle(CLASS.size())
	elif kind=="salt":
		load_ids = _shuffle(4)
	_begin()


func _begin() -> void:
	piece.clear()
	marks.clear()
	answer.clear()
	matched.clear()
	selected = -1
	heard = false
	match kind:
		"triage":
			# One sock or mitten per design on each of the two rails.
			var designs := _shuffle(12).slice(0,6)
			for side in 2:
				for i in _shuffle(6):
					piece.append(designs[i])
					marks.append(0)
			note = "На каждой жерди по одной вещи из пары."
		"grain":
			for i in _shuffle(6):
				piece.append(LOADS[load_ids[scene]][i])
				marks.append(-1)
			target = int(piece.reduce(func(a,b): return a+b)/2)
			note = "На борт надо погрузить по %d мер."%target
		"wagons":
			piece = _shuffle(9)
			if scene==0:
				answer.assign([4,7,2,5] if second else [4,7,2])
				for i in answer.size():
					marks.append(1)
			else:
				for i in 4:
					answer.append(piece[i]+1)
					marks.append(rng.randi_range(0,1))
				if marks.count(marks[0])==marks.size():
					marks[1]=1-marks[0]
			note = "Первую колонну я уже видел. Теперь вспомню остальные." if recall and scene==1 else "Машины шли в таком порядке."
		"desks":
			piece = _shuffle(6)
			marks.assign([0,0,0,0,0,0])
			verse()
			note = "У каждого свой сосед по парте."
		"salt":
			weight = 0
			portions = 0
			target = 6+load_ids[scene]
			marks.assign([0,0,0,0])
			note = "Нужно ровно %d мер."%target
		"print":
			piece = _shuffle(9)
			var turns := [1,2,3,1,2,3]
			for i in _shuffle(6):
				marks.append(turns[i])
			marks.append_array([1,2,3])
			note = "На верхней стороне каждой литеры есть чёрточка."
		"home":
			_forest()
			note = "Покажу пальцем по тропинке."


func _complete() -> void:
	if scene+1==LIMIT[kind]:
		done = true
	else:
		scene += 1
		_begin()


func move(id: int) -> void:
	if done or id<0:
		return
	match kind:
		"triage":
			if id>=12 or marks[id]==1:
				return
			if selected<0 or int(id/6.)==int(selected/6.):
				selected = -1 if selected==id else id
			elif piece[id]==piece[selected]:
				marks[id]=1
				marks[selected]=1
				selected=-1
				note="Пара нашлась."
				if not marks.has(0):
					_complete()
			else:
				note="Не подходит. Присмотрись к форме и полоскам."
		"grain":
			if id<6:
				selected = -1 if selected==id else id
			elif id in [12,13] and selected>=0:
				marks[selected]=id-12
				selected=-1
				if not marks.has(-1):
					if marks.count(0)!=3:
						note="По три на каждый борт. Мешки можно переносить."
					elif loaded(0)!=target:
						note="Телега кренится. Переложу тяжёлый на другую сторону."
					else:
						_complete()
				else:
					note="На земле осталось %d из 6."%marks.count(-1)
		"wagons": _traffic(id)
		"desks":
			if id<6 and marks[piece[id]]==0:
				selected = -1 if selected==id else id
			elif id in range(20,26) and selected>=0 and not marks[id-20]:
				if piece[selected]==id-20:
					marks[id-20]=1
					selected=-1
					note="Точно. Это место занято."
					if not marks.has(0):
						_complete()
				else:
					note="Кто-то другой тут сидел. Вспомни соседа."
		"salt":
			if id<4:
				marks[id]=1-marks[id]
				weight+=WEIGHTS[id]*(1 if marks[id] else -1)
			elif id in [8,9,10]:
				portions=clampi(portions+int([1,2,-1][id-8]),0,12)
			elif id==12 and portions==target and weight==target:
				_complete()
				return
			if weight!=target:
				note="Слева на гирях %d. Нужно %d."%[weight,target]
			elif portions==weight:
				note="Чаши ровно. Можно заворачивать."
			else:
				note="Соли пока мало." if portions<weight else "Надо отсыпать лишнюю соль."
		"print": _press_letter(id)
		"home": _walk(id)


func hint() -> int:
	if done:
		return -1
	match kind:
		"triage":
			if selected==-1:
				return marks.find(0)
			return piece.rfind(piece[selected]) if selected<6 else piece.find(piece[selected])
		"grain":
			var best_mask := 0
			var fewest := 7
			for mask in 64:
				var count:=0
				var total:=0
				var errors:=0
				for i in 6:
					var side := (mask>>i)&1
					count+=side
					total+=side*piece[i]
					if side!=marks[i]:
						errors+=1
				if count==3 and total==target and errors<fewest:
					best_mask=mask
					fewest=errors
			if selected>=0:
				return 12+((best_mask>>selected)&1)
			for i in 6:
				if marks[i]!=((best_mask>>i)&1):
					return i
		"wagons":
			if not heard:
				return 12
			var n:=matched.size()
			return 10+marks[n] if selected==answer[n] else answer[n]-1
		"desks":
			return piece.find(marks.find(0)) if selected==-1 else 20+piece[selected]
		"salt":
			if weight!=target:
				var best:=-1
				var count:=5
				for mask in 16:
					var total:=0
					var changes:=0
					var first:=-1
					for i in 4:
						var bit:=(mask>>i)&1
						total+=bit*WEIGHTS[i]
						if marks[i]!=bit:
							changes+=1
							first=i
					if total==target and changes<count:
						count=changes
						best=first
				return best
			if portions==target:
				return 12
			return 10 if portions>target else (9 if target-portions>=2 else 8)
		"print":
			if selected>=0 and glyph(selected)==phrase[matched.size()]:
				return 10 if marks[piece[selected]]>0 else 11
			for i in 9:
				if not matched.has(i) and glyph(i)==phrase[matched.size()]:
					return i
		"home":
			var at_step:=path_order.find(selected)
			return route[-2] if at_step<0 else path_order[at_step+1]
	return -1


func loaded(side:int) -> int:
	var total:=0
	for i in 6:
		if marks[i]==side:
			total+=piece[i]
	return total


func _traffic(id:int) -> void:
	if id==12:
		heard=not heard
		selected=-1
		note="Какая машина следующая?" if heard else "Запомню направление каждой."
	elif heard:
		if id<9:
			selected=id+1
		elif id in [10,11] and selected>0:
			var n:=matched.size()
			if selected==answer[n] and marks[n]==id-10:
				matched.append(selected)
				note="Да, так и ехала."
				if matched.size()==answer.size():
					_complete()
					return
			else:
				note="Не так. Можно посмотреть ещё раз."
			selected=-1


func pupil(i:int, case_id:=0) -> String:
	return CLASS[pupils[scene*6+i]][case_id]


func verse() -> void:
	if scene==0:
		verses.assign([
			"Сижу впереди всех у окна.",
			"Мы с %s за одной партой."%pupil(0,1),
			"Прямо за мной %s."%pupil(4),
			"Передо мной %s."%pupil(1),
			"Я на последней парте у окна.",
			"Я у прохода. Прямо впереди %s."%pupil(3)])
	else:
		verses.assign([
			"Я у окна. Передо мной доска.",
			"Сижу впереди, за мной %s."%pupil(3),
			"Из окна у средней парты дует.",
			"Мы с %s за одной партой."%pupil(2,1),
			"Сижу рядом с %s."%pupil(5,1),
			"На последней парте у прохода."])


func glyph(id:int) -> String:
	return (phrase+"БЕР")[piece[id]]


func _press_letter(id:int) -> void:
	if id<9 and not matched.has(id):
		selected=id
	elif selected>=0:
		var letter:=piece[selected]
		if id==10:
			marks[letter]=posmod(marks[letter]-1,4)
		elif id==11:
			if marks[letter]!=0:
				note="Поверни чёрточкой вверх."
				return
			if glyph(selected)!=phrase[matched.size()]:
				note="Тут нужна другая буква."
				return
			matched.append(selected)
			note="Ещё одна на месте."
			selected=-1
			if matched.size()==phrase.length():
				_complete()


func _edge(a:int,b:int) -> bool:
	return links.has(Vector2i(a,b)) or links.has(Vector2i(b,a))


func _forest() -> void:
	# A seeded spanning tree. The longest branch from the starting pine
	# carries all landmarks. No dead end can skip a landmark.
	var start:=int([0,5,18,23][rng.randi_range(0,3)])
	for attempt in 30:
		links.clear()
		path_order.clear()
		var stack:Array[int]=[start]
		var visited:Array[int]=[start]
		while not stack.is_empty():
			var a:int=stack.back()
			var b:=-1
			for step in _shuffle(4):
				var to:=a+int([1,-1,6,-6][step])
				if to<0 or to>=24 or visited.has(to):
					continue
				if step<2 and int(to/6.)!=int(a/6.):
					continue
				b=to
				break
			if b>=0:
				stack.append(b)
				links.append(Vector2i(a,b))
				visited.append(b)
				if stack.size()>path_order.size():
					path_order=stack.duplicate()
			else:
				stack.pop_back()
		if path_order.size()>=19:
			break
	marks.resize(24)
	marks.fill(-1)
	for i in LAND.size():
		marks[path_order[roundi(i*(path_order.size()-1)/4.)]]=i
	selected=start
	route.assign([start])


func _walk(id:int) -> void:
	if id>=24 or not _edge(selected,id):
		note="Здесь чаща. Нужна тропа от моих следов."
		return
	if route.size()>=2 and id==route[-2]:
		route.pop_back()
	else:
		route.append(id)
	selected=id
	if marks[id]>=0:
		note="Нашёл знакомое место."
	elif path_order.has(id):
		note="Дальше по тропинке."
	else:
		note="Кажется, мы свернули."
	if marks[id]==4:
		_complete()
