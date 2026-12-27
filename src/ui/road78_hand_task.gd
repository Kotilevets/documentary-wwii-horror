extends RefCounted
## State for the seven Act II close-ups. Moves and hints use the same IDs
## as the focus rectangles. Time only affects presentation and sound.

const INFO := {
	"bundle": [
		"Четыре узелка",
		"Лиза постелила на траву ещё один платок. Для меня. А я думал, их будет всего три.",
		"Разложи вещи по узелкам. В каждом ряду по одной вещи для Лизы, Мити, Дуни и Коли. Вспомни, где чьё.",
		"Выбери вещь, потом узелок. Во втором и третьем ряду смотри, что уже лежит у каждого.",
		"Завяжу так, чтобы Дуня сама смогла развязать."],
	"letter": [
		"Обгоревший листок",
		"Над одной буквой две капли чернил. А вдруг это точки над «ё»? Надо Лизе показать.",
		"Собери записку из девяти обрывков. Смотри, где сходятся буквы, линии и подпалины.",
		"Выбери два обрывка, чтобы поменять их местами. Нажми дважды на один и тот же, чтобы перевернуть его.",
		"Мама, мы целы.\nЖдём тебя\nу старой груши."],
	"planks": [
		"Гать",
		"Я первый ступил. Из щели на меня глянуло небо. А потом из воды пошли пузыри.",
		"Закрой провалы на трёх участках гати. У целой доски должны совпасть длина и оба края. Треснувшую оставь.",
		"Выбери доску на берегу, потом место над водой. У зарубки на конце доски должен быть выступ на опоре.",
		"Прошли. А сзади опять скрипнуло."],
	"voices": [
		"За стуком колёс",
		"Колёса стучат всё одинаково. А тут кто-то постучит, помолчит. Поезд прошёл. А там опять стучат.",
		"Слушай и считай удары между паузами. Повтори группы ударов по порядку. Так нужно ответить три раза.",
		"Светлые точки показывают удары. Начнёшь отвечать — точки погаснут. Можно слушать ещё раз.",
		"Я стукнул в ответ. И там сразу затихли."],
	"supper": [
		"Маленькая кастрюля",
		"Пока варили, я всё глядел вверх, не пролезет ли дым сквозь ветки.",
		"Свари картошку из ямы в три приёма. Каждый раз набери в кастрюлю ровно шесть ложек и раздели толчёнку по мискам.",
		"Цифра на картофелине показывает, сколько выйдет ложек. До варки можешь вынуть её обратно.",
		"В лесу ложкой об миску не стучат."],
	"keys": [
		"Связка ключей",
		"Чужие сараи. Мне дали целую связку. Я зажал её в кулаке, чтоб не звенела.",
		"Разложи ключи к замкам в обоих рядах сараев. У пары совпадают фигурка на бирке и место, где металл стёрся до блеска.",
		"Выбери ключ, затем замок. Сверь светлые потёртости по краям металлических колец.",
		"Теперь каждому отдам его ключ."],
	"water": [
		"У родника",
		"Маленькой дали пить из крышки. Она выпила и всё держала её у рта.",
		"Сходи за водой дважды. Отмерь нужное число кружек в одном сосуде. Второй верни пустым.",
		"Выбери, откуда и куда лить. Лей до края или до последней капли. Излишек вылей в ручей.",
		"Всем по кружке. Даже мне."]
}
const PACK_NAMES := ["Лиза","Митя","Дуня","Коля"]
# 0–7 are shared. The last four clues depend on the load saved at the pear tree.
const PACK := [
	["Красная нитка","Лиза штопала ею Дунину кофту."],
	["Шапочка","Митина. Он меня просил подержать."],
	["Кукла","Дуня укачивала её, как маленькую."],
	["Карандаш","Мой. С одной стороны я его сгрыз."],
	["Крупа","Её несёт та, у кого красная нитка."],
	["Варежка","Её нашли внутри шапочки."],
	["Платочек","Им куклу укрывали."],
	["Бумага","Заверну в неё карандаш."],
	["Игольник","У кого нитка, у того и иголки."],
	["Носки","Вязаны из той же шерсти, что и варежка."],
	["Лоскут","Ещё одно платье для куклы."],
	["Одеяло","Под ремень суну бумагу. Не потеряется."],
	["Миска","В неё поставим мешочек с крупой."],
	["Ложка","Чтобы не звякала, сунем в варежку."],
	["Салфетка","Её подложим кукле под голову."],
	["Миски","Бумагу проложу между ними. Трава высохла."]
]
const PLAY := 10
const POT := 12
const POUR := [[2,0],[2,1],[0,3],[1,3],[0,1],[1,0]]
# Small and large vessel, exact amount to carry. All solvable by full pours.
const TRIPS := [[3,5,4],[3,7,5],[4,7,6],[3,8,7],[4,9,6],[5,8,6],[5,9,7]]
const POT_SIZE := 6
const SECOND_ROW := 20

var kind: String
var info: Array
var done := false
var note := ""
var selected := -1
var scene := 0
var rng := RandomNumberGenerator.new()
var piece: Array[int] = []
var marks: Array[int] = []
var answer: Array[int] = []
var matched: Array[int] = []
var dishes := false
var heard := false
var cooked := false
var bowls: Array[int] = []
var water := Vector2i.ZERO
var capacity := Vector2i.ZERO
var target := 0


func build(activity: String, value: int) -> void:
	kind = activity
	info = INFO[kind]
	rng.seed = value ^ hash(kind)
	match kind:
		"bundle":
			dishes = value%2!=0
			_pack_row()
		"letter":
			piece = _shuffle(9)
			for i in 9:
				if piece[i]==i:
					_swap(i,(i+1)%9)
				marks.append(rng.randi_range(0,1))
			marks[rng.randi_range(0,8)] = 1
			note = "Надо разобрать, где они ждут."
		"supper":
			# Twelve potatoes, three equal loads. Reject a load that would
			# make a later batch impossible, before committing to cooking it.
			var food := [3,2,1,2,2,1,1,2,1,1,1,1] if rng.randi()%2 else [3,1,1,1,3,1,1,1,2,2,1,1]
			for i in _shuffle(12):
				piece.append(food[i])
				marks.append(0)
			_next_pot()
		"water":
			marks = _shuffle(TRIPS.size())
			_trip()
		"voices":
			_listen()
		"keys","planks":
			_pairs()


func _shuffle(n: int) -> Array[int]:
	var ids: Array[int] = []
	for i in n:
		ids.append(i)
	for i in range(n-1,0,-1):
		var j := rng.randi_range(0,i)
		var aux := ids[i]
		ids[i] = ids[j]
		ids[j] = aux
	return ids


func move(id: int) -> void:
	if done or id<0:
		return
	match kind:
		"bundle": _pack_item(id)
		"letter": _paper(id)
		"voices": _reply(id)
		"supper": _feed(id)
		"water": _pour(id)
		"keys","planks": _match_pair(id)


func hint() -> int:
	if done:
		return -1
	match kind:
		"bundle":
			return SECOND_ROW+piece[selected]%4 if selected>=0 else marks.find(0)
		"letter":
			if selected>=0:
				# A click on the same piece turns it. Only do this for
				# a misplaced selection if it cannot be put home directly.
				return selected if piece[selected]==selected else piece[selected]
			for i in 9:
				if piece[i]!=i:
					return i
			return marks.find(1)
		"voices":
			return answer[matched.size()]-1 if heard else PLAY
		"supper":
			return _meal_hint()
		"water":
			var choice := _water_hint()
			return choice.y if selected==choice.x else (choice.x if selected<0 else selected)
		"keys","planks":
			if selected>=0:
				var index := answer.find(piece[selected])
				return SECOND_ROW+index if index>=0 else selected
			return piece.find(answer[matched.find(-1)])
	return -1


func _swap(a: int, b: int) -> void:
	var aux := piece[a]
	piece[a] = piece[b]
	piece[b] = aux


func aligned() -> int:
	var count := 0
	for i in 9:
		count += int(piece[i]==i and not marks[i])
	return count


func _paper(id: int) -> void:
	if id>=9:
		return
	if selected<0:
		selected = id
		note = "Выбрать другое место или повернуть этот обрывок?"
		return
	if selected==id:
		marks[id] = 1-marks[id]
	else:
		_swap(id,selected)
		var aux := marks[id]
		marks[id] = marks[selected]
		marks[selected] = aux
	selected = -1
	done = aligned()==9
	note = "Внизу вроде бы про дерево." if aligned()<6 else "Уже можно прочесть."


func _pairs() -> void:
	# Plank signature = length in spans * 4 + the two end profiles.
	# Key signature = tag * 4 + position of the polished arc.
	var codes: Array[int] = []
	if kind=="keys":
		var shapes := _shuffle(5)
		for i in (3 if scene==0 else 2):
			var scars := _shuffle(4)
			for j in (2 if scene==0 else 3):
				codes.append(shapes[i]*4+scars[j])
		note = "У разных хозяев похожие бирки."
	else:
		var ends := _shuffle(4)
		var sizes := _shuffle(3)
		for i in 5:
			codes.append((sizes[i%3]+3)*4+ends[i%4])
		codes.append(codes[0]+32) # Same length and ends. Split across the grain.
		note = "Посчитаю зарубки на досках и над водой."
	answer.assign(codes.slice(0,6 if kind=="keys" else 4))
	piece.clear()
	for i in _shuffle(6):
		piece.append(codes[i])
	matched.resize(answer.size())
	matched.fill(-1)
	selected = -1


func _match_pair(id: int) -> void:
	var keys := kind=="keys"
	if id<piece.size() and id not in matched:
		if piece[id]>=32:
			note = "Трещина насквозь. Меня ещё выдержит, а других?"
			selected = -1
			return
		selected = -1 if selected==id else id
		note = "К какому замку?" if keys else "В какую прореху?"
		return
	var spot := id-SECOND_ROW
	if spot<0 or spot>=matched.size() or matched[spot]>=0:
		return
	if selected<0:
		note = "Сначала возьму ключ." if keys else "Сначала возьму доску."
		return
	var code := piece[selected]
	if code!=answer[spot]:
		var same_group := (code>>2)==(answer[spot]>>2)
		if keys:
			note = "Здесь металл блестит с другой стороны." if same_group else "Фигурка другая."
		else:
			note = "Края не сходятся." if same_group else "По длине не годится."
		return
	matched[spot] = selected
	selected = -1
	note = "Этот нашёлся." if keys else "Крепко легла."
	if -1 not in matched:
		if scene==(1 if keys else 2):
			done = true
		else:
			scene += 1
			_pairs()


func _listen() -> void:
	heard = false
	matched.clear()
	answer.clear()
	for i in 4+scene:
		var count := rng.randi_range(1,3)
		if i>0 and count==answer.back():
			count = count%3+1
		answer.append(count)
	note = "Прислушаюсь к стуку."


func _reply(id: int) -> void:
	if id==PLAY:
		heard = true
		note = "Считаю удары между паузами."
		return
	if not heard or id>=3:
		note = "Сперва надо послушать."
		return
	if id+1!=answer[matched.size()]:
		note = "Сбился. Переслушаю с начала. Верные группы оставлю."
		heard = false
		return
	matched.append(id+1)
	note = "А потом?"
	if matched.size()==answer.size():
		if scene==2:
			done = true
		else:
			scene += 1
			_listen()


func _next_pot() -> void:
	cooked = false
	answer = [1,2,3]
	if rng.randi()%2:
		answer = [2,1,3]
	bowls = [0,0,0]
	note = "Сначала детям. Потом в общую миску."


func load_size() -> int:
	var total := 0
	for i in marks.size():
		if marks[i]==1:
			total += piece[i]
	return total


func spoonfuls() -> int:
	return POT_SIZE-bowls[0]-bowls[1]-bowls[2]


func _feed(id: int) -> void:
	if cooked:
		var bowl := id-SECOND_ROW
		if bowl<0 or bowl>=3:
			return
		if bowls[bowl]>=answer[bowl]:
			note = "Здесь уже хватит."
			return
		if bowl==2 and bowls[0]+bowls[1]<3:
			note = "Малышам ещё не всем положили."
			return
		bowls[bowl] += 1
		note = "Ещё ложечку."
		if spoonfuls()==0:
			if scene==2:
				done = true
			else:
				scene += 1
				_next_pot()
	elif id==POT:
		if load_size()!=POT_SIZE:
			note = "Кастрюля ещё не полная."
			return
		if _plan()==-1:
			note = "Потом поровну не разложу. Поменяю картошку."
			return
		cooked = true
		for i in marks.size():
			if marks[i]==1:
				marks[i] = 2
		note = "Растолок. Теперь раздам детям, потом взрослым."
	elif id<marks.size() and marks[id]!=2:
		if marks[id]==0 and load_size()+piece[id]>POT_SIZE:
			note = "Столько не войдёт."
			return
		marks[id] = 1-marks[id]
		note = "Можно варить." if load_size()==POT_SIZE else "Ещё осталось место."


# Find a partition of the remaining potatoes into loads of six, with the
# current selection in this load. A bitmask is enough to return a hint.
func _plan() -> int:
	return _fill(0,0,load_size(),0)


func _fill(i: int, mask: int, first: int, second: int) -> int:
	if first>POT_SIZE or second>POT_SIZE:
		return -1
	if i==piece.size():
		return mask if first==POT_SIZE and (scene==2 or second==POT_SIZE) else -1
	if marks[i]!=0:
		return _fill(i+1,mask,first,second)
	var choice := _fill(i+1,mask | (1<<i),first+piece[i],second)
	if choice<0 and scene<2:
		choice = _fill(i+1,mask,first,second+piece[i])
	if choice<0 and scene==0:
		choice = _fill(i+1,mask,first,second)
	return choice


func _meal_hint() -> int:
	if cooked:
		for i in 3:
			if bowls[i]<answer[i]:
				return SECOND_ROW+i
	var next := _plan()
	if next<0:
		return marks.find(1)
	for i in piece.size():
		if next & (1<<i):
			return i
	return POT


func _trip() -> void:
	var trip: Array = TRIPS[marks[scene]]
	capacity = Vector2i(trip[0],trip[1])
	target = trip[2]
	water = Vector2i.ZERO
	selected = -1
	note = "Кружки остались у них. А у меня только два ведёрка."


func _transfer(before: Vector2i, from: int, to: int) -> Vector2i:
	var after := before
	if from==2:
		after[to] = capacity[to]
	elif to==3:
		after[from] = 0
	else:
		var n := mini(before[from],capacity[to]-before[to])
		after[from] -= n
		after[to] += n
	return after


func _full(at: Vector2i) -> bool:
	return at==Vector2i(0,target) or at==Vector2i(target,0)


func _pour(id: int) -> void:
	if id>3:
		return
	if selected<0:
		if id==3 or (id<2 and water[id]==0):
			note = "Выберу родник или сосуд с водой."
			return
		selected = id
		note = "А теперь куда лить?"
		return
	if id==selected:
		selected = -1
		note = "Начну с другого."
		return
	if id==2 or (id==3 and selected==2):
		note = "Так не пойдёт."
		return
	var after := _transfer(water,selected,id)
	selected = -1
	note = "Уже под самый край." if after==water else "Сколько ещё нужно?"
	water = after
	if _full(water):
		if scene==1:
			done = true
		else:
			scene += 1
			_trip()
			note = "Отнёс. На второй раз дали другую посуду."
	elif water.x==target or water.y==target:
		note = "Хватит! Лишнее из второго сосуда вылью в ручей."


# Shortest sequence from the actual (possibly mistaken) state.
func _water_hint() -> Vector2i:
	var queue: Array[Vector2i] = [water]
	var first := {water: Vector2i(-1,-1)}
	while not queue.is_empty():
		var start: Vector2i = queue.pop_front()
		for step in POUR:
			var end := _transfer(start,step[0],step[1])
			if first.has(end):
				continue
			first[end] = Vector2i(step[0],step[1]) if start==water else first[start]
			if _full(end):
				return first[end]
			queue.append(end)
	return Vector2i(-1,-1)


func _pack_row() -> void:
	selected = -1
	marks = [0,0,0,0]
	piece = _shuffle(4)
	var start := scene*4+(4 if scene==2 and dishes else 0)
	for i in 4:
		piece[i] += start
	note = "На каждого по узелку."
	if scene==1:
		note = "А эти вещи с чем положить?"
	elif scene==2:
		note = "На дне мешка гремят миски." if dishes else "Сено в одеяле до сих пор пахнет летом."


func _pack_item(id: int) -> void:
	if id<4 and not marks[id]:
		selected = id if selected!=id else -1
		note = PACK[piece[id]][1]
		return
	if id<SECOND_ROW or id>=SECOND_ROW+4:
		return
	if selected<0:
		note = "Сперва возьму вещь."
		return
	var item := piece[selected]
	if item%4!=id-SECOND_ROW:
		note = "Перепутал. " + PACK[item][1]
		return
	marks[selected] = 1
	matched.append(item)
	selected = -1
	note = "Ещё одну прибрал."
	if 0 not in marks:
		if scene==2:
			done = true
		else:
			scene += 1
			_pack_row()
