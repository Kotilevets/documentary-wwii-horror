extends RefCounted
## The market has a moving, optional source of the first row of the
## memory task. Only a visible cab held in the centre counts. No waiting
## for a convoy is required to play the task at the story marker.
const QUESTIONS := [
	["Что мальчик попросил у женщины возле лавки?","Две спички","Кусочек мела",
	"Одну спичку он завернул в газету, а другую расщепил пополам."],
	["Какое слово тётя Поля просила передать мельнику?","Вдвоём","Вчера",
	"«Вдвоём». Сперва закашляли в амбаре. Потом за окном."],
	["Почему Вера решила, что у неё две левые варежки?","Одна была вывернута","Мальчики поменялись",
	"Паша стаскивал варежки зубами. Правая оказалась вывернута наизнанку."]
]
# One common question and one specific to each route per day. Only
# finished decisions enter the question, never a later find or choice.
const ROUTES := [
	[["Что держал в руке человек в пальто?","Газету","Рукавицы",
	"В одной руке газета. Другой он гладил рукав мальчишки."],
	["Какой след узнал бы на дороге Коля?","С круглым бугорком","С полосой от каблука",
	"Сквозь дырку в подошве выдавился пятачок грязи."]],
	[["Что Вера разглядела на дне лодки?","Две пары сапог","Две рубахи",
	"У одного сапога не было подошвы. Вера обрадовалась, что Пашке сапоги велики."],
	["Что Коля забрал из сушильни?","Шапку с помпоном","Рубаху",
	"Две рубахи я оставил на жерди. Шапку с синим помпоном унёс с собой."]],
	[["Что сделал Паша, когда получил лепёшку?","Разломил пополам","Спрятал за пазуху",
	"Я думал, съест разом. А он разделил лепёшку надвое."],
	["Что Вера сделала с кусочком от Паши?","Откусила","Вернула ему",
	"Вера откусила и заплакала. Я ни разу не видел, чтобы она при людях ела."]]
]
const FOLLOW := {0:[4,5],3:[1,4],4:[4,5],6:[1,5]}
var target := -1
var held := 0.


static func escort(s: Dictionary) -> Array:
	# Slots are [who spoke, last stop together]. On a resumed chapter the
	# caller recreates the same companion at the last completed location.
	match s.leg:
		1:
			if s.step<=3:
				return [2,3]
			if s.step==4:
				return [2,4] if s.choices[1]=="0" else [3,4]
			return [5,7]
		2:
			return [0,3] if s.step<=3 else [4,6]
		5:
			if s.step>5 and s.choices[5]=="0":
				return [5,7]
			return [4,6]
		7:
			if s.step>4 and s.choices[7]=="1":
				return [5,6]
			return [2,4]
		8:
			return [1,3] if s.step<=3 else [5,6]
	return FOLLOW.get(s.leg,[])


func clear() -> void:
	target = -1
	held = 0.


static func known(s: Dictionary) -> int:
	if s.leg==2:
		return s.seen.substr(0,3).count("1")
	if s.leg==7:
		return s.seen.substr(3,4).count("1")
	return 0


static func has_column(s: Dictionary) -> bool:
	return known(s)==(4 if s.leg==7 else 3)


func observe(h,delta: float) -> void:
	var s: Dictionary = h.state
	if s.leg not in [2,7] or s.step>3 or h.body.position.z> -41. or has_column(s):
		clear()
		return
	var eye: Vector3 = h.camera.global_position
	var items: Array = h.soundscape.vehicles()
	var best := .976
	var index := -1
	var start := 3 if s.leg==7 else 0
	for i in items.size():
		var truck: Node3D = items[i]
		if s.seen[start+i]=="1" or not truck.visible:
			continue
		var point := truck.to_global(Vector3(.905,1.34,-1.02))
		var dir := point-eye
		var score: float = -h.camera.global_basis.z.dot(dir.normalized())
		if dir.length()>36. or score<=best:
			continue
		var ray := PhysicsRayQueryParameters3D.create(eye,point,1)
		if not h.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			continue
		best = score
		index = i
	if index!=target or index==-1:
		clear()
		target = index
	if index<0:
		return
	held += delta
	if held>=.34:
		s.seen[start+index]="1"
		h._remember()
		var caption := "На дверце  %d     ·     %d из %d" % [items[index].get_meta("number"),known(s),items.size()]
		if has_column(s):
			caption += "     ·     Первую колонну я запомнил."
		h._note(caption,3.)
		clear()


static func question(s: Dictionary, page: int) -> Array:
	# Before version 81 only the shared question could be answered.
	if s.get("recall","---")[page]!="-" and s.get("question_set","---")[page]!="+":
		return QUESTIONS[page]
	var branch: String = s.choices[[2,5,7][page]]
	if branch=="-" or ((int(s.seed) >> (6+page)) & 1)==0:
		return QUESTIONS[page]
	return ROUTES[page][int(branch)]


static func correct(s: Dictionary) -> int:
	# Read a different bit each evening. Alternating left/right made the
	# third answer predictable without remembering the scene.
	return (int(s.seed) >> int(s.leg/3)) & 1


static func answers(s: Dictionary) -> Array:
	var page: int = s.leg/3
	if s.recall[page]!="-":
		return ["Вернуться в тетрадь"]
	var choices: Array = question(s,page).slice(1,3)
	if correct(s)==1:
		choices.reverse()
	return choices+["Пока не помню"]


static func prompt(s: Dictionary) -> String:
	var page: int = s.leg/3
	var item := question(s,page)
	match s.recall[page]:
		"1": return "Да, теперь помню.\n\n"+item[3]
		"0": return "Нет, я перепутал.\n\n"+item[3]
	return item[0]


static func echo(s: Dictionary, memories: Array) -> String:
	match 10*s.leg+s.step:
		4:
			if memories.has("path_ribbon"):
				return "Я вспомнил, как Дуня отдала ленту для отца."
			if memories.has("path_height"):
				return "У Мити тоже была своя примета. Зарубки на дощечке, которую он отдал Лизе."
		16:
			if s.scraps[0]=="1":
				return "Я взялся за пуговицу и крутил её, как часовой. Лишь бы не оборачиваться."
		24:
			if s.choices[1]=="1":
				return "Егор остановился за коровником. А Сашка уже здесь. Он знает короткую дорогу."
		23,73:
			if has_column(s):
				return "Порядок машин у северной ограды я разглядел сам."
		27:
			if s.choices[2]=="0":
				return "У лавки он только гладил мальчишку по рукаву. Почему же я так боюсь его рук?"
			return "Из-за сена видны только сапоги. Не поймёшь, стоит он к нам лицом или спиной."
		32:
			if memories.has("way_book"):
				return "За своей партой я вечно рисовал дом. Два окна и сени."
		40:
			if s.recall[0]=="1":
				return question(s,0)[3]
		46:
			if s.choices[2]=="0":
				return "Я всё глядел на рукав пальто. Так вот чью руку я видел вчера."
			return "Если это Пашкин след, то почему рядом со сторожем я не вижу Паши?"
		56:
			if memories.has("road_share"):
				return "Женщина за проволокой тоже сперва отдала хлеб ребёнку."
			if s.scraps[1]=="1":
				return "На камне у мельницы тоже две корки лежали. Обе надкусанные."
		61:
			if s.recall[1]=="1":
				return question(s,1)[3]
		62:
			if s.scraps[3]=="1":
				if s.choices[3]=="1":
					return "Один в классе был Кочегаром, другой Капитаном. Как бы они меня прозвали?"
				return "Мальчишка у печки, наверно, тоже из таких букв складывал своё «Кочегар»."
		71:
			if s.scraps[4]=="1":
				return "Пузырёк в донышке стакана я, наверно, всю жизнь помнить буду. И как эту соль отмеряли."
		75:
			if s.scraps[2]=="1" and known(s)>0:
				return "Я убрал зелёное стёклышко. Пашку мне хотелось разглядеть как есть."
		81:
			if s.scraps[7]=="1":
				return "Иголка в петлице. Я мог бы её нарисовать. А выдай мне сейчас пальто, не узнаю."
		83:
			if s.scraps[5]=="1":
				return "Моя ладонь в два раза меньше той, что на мешке. И ложка у меня самая маленькая."
		84:
			if s.seen.count("1")>1:
				return "Номера с дверец я помню. Теперь бы не перепутать дорогу."
		86:
			if s.choices[8]=="1" and s.scraps[6]=="1":
				return "Я всё думал про букву с двумя ножками. Младший Паша тоже мог её нарисовать."
	return ""
