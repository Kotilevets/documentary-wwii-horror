extends RefCounted
## Pure puzzle state. Replaying a seed reconstructs the same table.
## hint() returns one playable move, including a way out of a dead end.

const INFO := {
	"bread": [
		"Бабушкина краюха",
		"Половину спрячу в карман. Мама скажет, что уже ела. Я всё равно принесу.",
		"Положи маме на платок шесть кусочков. Себе оставь шесть. Обе половины должны быть равны по толщине. Каждому по корочке.",
		"Одна зарубка — одна мерка. Нажми на ломтик ещё раз, чтобы вернуть его на доску.",
		"Поровну. И маме корочка."],
	"roof": [
		"Скворечник",
		"Пусть крыша выйдет косая. Лишь бы в щели дождь не затекал.",
		"Собери оба ската крыши. Надо, чтобы все пары меток на краях соседних дощечек сошлись в один ромб. Начни слева, от края рамы.",
		"Выбери две дощечки, чтобы поменять их местами. Повторный нажим снимает выбор.",
		"Прижались друг к дружке. Дождь не пройдёт."],
	"cloth": [
		"Стежок за стежком",
		"С изнанки узелок, а сверху крестик. Мама меня так учила.",
		"Повтори левую половину узора справа, как в зеркале. Считай клетки от среднего шва.",
		"Нажми на пустую клетку, чтобы вышить крестик. На готовую — чтобы распустить его.",
		"Узелок под шов. И ничего не видно."],
	"bundle": [
		"Узелок",
		"Вместо чемодана платок. Два угла потуже, а два, что остались, свяжу сам.",
		"Умести семь вещей на платке. Места с узлами оставь свободными. Можно укладывать вещи вплотную.",
		"Выбери вещь и укажи её левый верхний угол на ткани. Нажми на уложенную вещь, чтобы вынуть.",
		"Теперь концы сойдутся."],
	"tracks": [
		"На сырой земле",
		"Выбраться бы по тихой тропке. По той, где ребята босиком ходили.",
		"Пройди по босым следам сначала к канаве, потом к лесу. Шагай в соседний столбец вправо, прямо или наискосок. Обходи сапоги и собачьи лапы.",
		"В тупике нажми на пройденный след, чтобы вернуться. Смотри на несколько шагов вперёд.",
		"Здесь прошли наши."],
	"light": [
		"У кромки луга",
		"Петька где-то совсем рядом. Только мне из травы видно одну полоску.",
		"Глянь сквозь траву и запомни вещи слева направо. Пригнись и укажи их в том же порядке.",
		"Как услышу гул, сам пригнусь. Можно выглянуть ещё раз. Надо осмотреть три места.",
		"Всё запомнил. Теперь можно показать остальным."]
}
# Seven stitches wide. Mirror each fragment about the seam. The figures
# are designs for the game, not facsimiles of a particular textile.
const PATTERNS := [
	["...x...", "..x.x..", ".x...x.", "x..x..x", ".x...x.", "..x.x..", "...x..."],
	[".x...x.", "x.x.x.x", ".x.x.x.", "...x...", "..xxx..", ".x.x.x.", "...x..."],
	[".xx....", "x.x....", "...x..x", "..xx.x.", ".xxxx..", "..x.x..", ".xx.xx."],
	["..x.x..", ".x.x.x.", "x..x..x", "..xxx..", "x..x..x", ".x.x.x.", "..x.x.."],
	["...x...", "..xxx..", ".x.x.x.", "...x...", ".x.x.x.", "..xxx..", "...x..."]
]
const THINGS := ["Чугунок","Тетрадь","Бутыль","Ложка","Полотенце","Соль","Хлеб"]
const SHAPES := [Vector2i(2,2),Vector2i(2,3),Vector2i(1,3),Vector2i(1,4),Vector2i(1,3),Vector2i(1,2),Vector2i(3,2)]
const MEADOW := ["Колесо","Кружка","Мяч","Кепка","Бутылка","Корзина","Лопата","Ведро"]
const FOREST := ["Жёлудь","Листок","Шишка","Перо","Гриб","Веточка","Пуговица","Кукла"]
const UNDER_ROOTS := [
	"Под корнями",
	"Девочка там всё плачет. Я загляну под корни. Вдруг отыщется?",
	"Раздвинь траву и запомни, что под корнями слева направо. Отпусти траву и выбери находки в том же порядке.",
	"Трава распрямляется. Если не успеешь, раздвинь ещё раз. Осмотри все три углубления.",
	"Пуговка! А за ней и кукла."]
const MOVES := [0, -1, 1]
const PEEK := 10
const CELL := 20
const COLS := 8
const ROWS := 5
const ROUNDS := 3

var kind: String
var info: Array
var done := false
var note := ""
var in_forest := false
var props: Array
var selected := -1
var rng := RandomNumberGenerator.new()
var answer: Array[int] = []
var piece: Array[int] = []
var marks: Array[int] = []
var limit := 0
var scene := 0
var open := false
var near := 0.0
var seen := false


func build(activity: String, value: int) -> void:
	kind = activity
	info = INFO[kind]
	rng.seed = value ^ hash(kind)
	match kind:
		"bread":
			# One heel per side, equal total measure. Disguise the two
			# original piles and accept any split respecting these rules.
			var first := [2,3,4,5,6,7]
			var other := [2,2,4,6,6,7]
			for i in 3:
				var u := rng.randi_range(0,5)
				var v := rng.randi_range(0,5)
				if first[u] > 2 and first[v] < 7:
					first[u] -= 1
					first[v] += 1
			var ids := _shuffled(12)
			for i in ids:
				marks.append(first[i] if i<6 else other[i-6])
				piece.append(0)
				answer.append(int(i<6))
				if i==0 or i==6:
					limit |= 1 << (piece.size()-1)
		"roof":
			_slope()
		"cloth":
			var design: Array = PATTERNS[rng.randi_range(0,PATTERNS.size()-1)]
			var corners := rng.randi_range(1,3)
			for y in 7:
				for x in 7:
					var stitched: bool = design[y][x]=="x"
					if absi(y-3)==3 and absi(x-3)==3:
						stitched = (corners & (1 if x==0 else 2))!=0
					answer.append(int(stitched))
					piece.append(0)
					limit += int(stitched)
		"bundle":
			_pack()
		"tracks":
			_path()
		"light":
			in_forest = value%2!=0
			if in_forest:
				info = UNDER_ROOTS
			props = FOREST if in_forest else MEADOW
			marks = _shuffled(props.size())
			_round()


func _shuffled(n: int) -> Array[int]:
	var ids: Array[int] = []
	for i in n:
		ids.append(i)
	for i in range(n-1,0,-1):
		var j := rng.randi_range(0,i)
		var aux := ids[i]
		ids[i] = ids[j]
		ids[j] = aux
	return ids


func _slope() -> void:
	marks = _shuffled(8)
	piece = _shuffled(7)
	# Guarantee a substantial mix, even on a lucky shuffle.
	if joints()>2:
		piece.assign([4,3,2,1,6,5,0])


func _pack() -> void:
	var starts := [0,2,4,5,12,13,20] if rng.randi_range(0,1) else [18,0,16,2,17,15,3]
	var right := rng.randi_range(0,1)
	var down := rng.randi_range(0,1)
	for i in starts.size():
		var p := coord(starts[i])
		if right:
			p.x = 6 - SHAPES[i].x - p.x
		if down:
			p.y = 5 - SHAPES[i].y - p.y
		var cell := p.x + 6*p.y
		answer.append(cell)
		piece.append(-1)
		for j in 30:
			if covers(cell,i,j):
				assert(not marks.has(j))
				marks.append(j)
	assert(marks.size()==28)


static func coord(cell: int) -> Vector2i:
	return Vector2i(cell%6, floori(cell/6.))


static func covers(start: int, id: int, cell: int) -> bool:
	return start>=0 and Rect2i(coord(start),SHAPES[id]).has_point(coord(cell))


func owner(cell: int) -> int:
	for i in piece.size():
		if covers(piece[i],i,cell):
			return i
	return -1


func fits(cell: int) -> bool:
	if selected<0:
		return false
	var end: Vector2i = coord(cell)+SHAPES[selected]
	if end.x>6 or end.y>5:
		return false
	for j in 30:
		if covers(cell,selected,j) and (not marks.has(j) or owner(j)>=0):
			return false
	return true


func _path() -> void:
	piece.clear()
	marks.clear()
	var row := rng.randi_range(0,1)
	var dy := 1
	if rng.randi_range(0,1):
		dy = -1
		row = ROWS-1-row
	var exit := (ROWS-1-rng.randi_range(0,1)) if dy>0 else rng.randi_range(0,1)
	for i in COLS*ROWS:
		marks.append(rng.randi_range(1,2))
	for col in COLS:
		var step := row*COLS+col
		if col==0:
			piece.append(step)
		marks[step] = 0
		# Alternative forks and dead ends. Never remove the guaranteed path.
		if col>0 and col<COLS-1:
			for i in rng.randi_range(1,3):
				marks[rng.randi_range(0,ROWS-1)*COLS+col] = 0
		var distance := absi(exit-row)
		if distance>=COLS-1-col:
			row += signi(exit-row)
		else:
			row = clampi(row+rng.randi_range(-1,1),0,ROWS-1)


func next_step(a: int, b: int) -> bool:
	return b%COLS==a%COLS+1 and absi((b-b%COLS)-(a-a%COLS))<=COLS and marks[b]==0


func _way_out(start: int) -> int:
	for dy in MOVES:
		var child: int = start+1+dy*COLS
		if child>=0 and child<marks.size() and next_step(start,child):
			if child%COLS==COLS-1 or _way_out(child)>=0:
				return child
	return -1


func _round() -> void:
	answer = _shuffled(6 if in_forest else props.size())
	if in_forest and scene==ROUNDS-1:
		answer.resize(scene)
		answer.append_array([6,7])
	else:
		answer.resize(scene+2)
	piece.clear()
	open = false
	near = 0.
	seen = false
	selected = -1


func look(delta: float) -> void:
	if not open:
		return
	near = minf(1.,near + delta/5.5)
	if near>=1.:
		open = false
		note = "Трава снова сомкнулась." if in_forest else "Я пригнулся. Сверху не видать."


func slices() -> int:
	var value := 0
	for i in 12:
		value += piece[i]*marks[i]
	return value


func crusts() -> int:
	var value := 0
	for i in 12:
		if limit & (1<<i):
			value += piece[i]
	return value


func joints() -> int:
	var count := int(piece[0]==0)+int(piece[-1]==6)
	for i in 6:
		count += int(piece[i]+1==piece[i+1])
	return count


func good_stitches() -> int:
	var correct := 0
	for i in 49:
		correct += int(answer[i]==1 and piece[i]==1)
	return correct


func move(id: int) -> void:
	if done or id<0:
		return
	note = ""
	match kind:
		"bread":
			piece[id] = 1-piece[id]
			done = piece.count(1)==6 and slices()==27 and crusts()==1
			if not done and piece.count(1)==6:
				note = "Корочки вместе. Разделю." if crusts()!=1 else "Мамина половина " + ("потяжелее." if slices()>27 else "полегче.")
		"roof":
			if selected<0:
				selected = id
			else:
				var tmp := piece[id]
				piece[id] = piece[selected]
				piece[selected] = tmp
				selected = -1
			if joints()==8:
				if scene==0:
					scene = 1
					note = "Один скат готов. Остался второй."
					_slope()
				else:
					done = true
		"cloth":
			piece[id] = 1-piece[id]
			done = piece==answer
		"bundle":
			if id<CELL:
				if piece[id]>=0:
					piece[id] = -1
				selected = -1 if selected==id else id
			else:
				var cell := id-CELL
				var occupied := owner(cell)
				if occupied>=0:
					piece[occupied] = -1
					selected = occupied
				elif selected<0:
					note = "Сперва выбери вещь."
				elif fits(cell):
					piece[selected] = cell
					selected = -1
				else:
					note = "Тут мало места. Проверь верхний левый угол."
			done = not piece.has(-1)
		"tracks":
			if piece.has(id):
				piece.resize(piece.find(id)+1)
			elif next_step(piece[-1],id):
				piece.append(id)
				if piece.size()==COLS:
					if scene==0:
						scene = 1
						note = "За канавой следы опять расходятся."
						_path()
					else:
						done = true
			elif marks[id]!=0:
				note = "У самой дороги собака." if marks[id]==2 else "Сапог с подковкой. Там ходит часовой."
			else:
				note = "Далеко. Нужен след в соседнем ряду."
		"light":
			if id==PEEK:
				open = not open
				seen = true
				near = 0.
			elif not open and seen:
				if id==answer[piece.size()]:
					piece.append(id)
					if piece==answer:
						scene += 1
						if scene==ROUNDS:
							done = true
						else:
							_round()
							note = "Погляжу под другим корнем." if in_forest else "Запомнил. Погляжу чуть дальше."
				else:
					note = "Не сходится. Погляжу ещё раз."


func hint() -> int:
	if done:
		return -1
	match kind:
		"roof":
			if selected>=0:
				return piece[selected]
			for i in 7:
				if piece[i]!=i:
					return i
		"bundle":
			# Return any piece blocking the known packing, then fill a gap.
			for i in 7:
				if piece[i]>=0 and piece[i]!=answer[i]:
					return CELL+piece[i]
			if selected>=0:
				return CELL+answer[selected]
			return piece.find(-1)
		"tracks":
			var step := _way_out(piece[-1])
			return step if step>=0 else piece[-2]
		"light":
			return PEEK if open or not seen else answer[piece.size()]
		"cloth","bread":
			for i in piece.size():
				if piece[i]!=answer[i]:
					return i
	return -1
