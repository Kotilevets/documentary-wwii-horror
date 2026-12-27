extends RefCounted
## The market has a moving, optional source of the first row of the
## memory task. Only a visible cab held in the centre counts. No waiting
## for a convoy is required to play the task at the story marker.
const QUESTIONS := [
	["Что мальчик попросил у женщины возле лавки?","Две спички","Кусочек мела",
	"Одну спичку он завернул в газету, а другую расщепил пополам."],
	["Какое слово тётя Поля просила передать мельнику?","Вдвоём","Вчера",
	"«Вдвоём». У мельницы мы услышали, как из разных мест отозвались двое."],
	["Почему Вера решила, что у неё две левые варежки?","Одна была вывернута","Мальчики поменялись",
	"Паша стаскивал варежки зубами. Правая оказалась вывернута наизнанку."]
]
const FOLLOW := {0:[4,5],1:[2,3],2:[4,6],3:[1,4],4:[4,5],5:[4,5],6:[1,3],7:[2,4],8:[1,3]}
var target := -1
var held := 0.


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


static func correct(s: Dictionary) -> int:
	return (int(s.seed)+int(s.leg/3))%2


static func answers(s: Dictionary) -> Array:
	var page: int = s.leg/3
	if s.recall[page]!="-":
		return ["Вернуться в тетрадь"]
	var choices: Array = QUESTIONS[page].slice(1,3)
	if correct(s)==1:
		choices.reverse()
	return choices+["Пока не помню"]


static func prompt(s: Dictionary) -> String:
	var page: int = s.leg/3
	var item: Array = QUESTIONS[page]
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
				return "Я нащупал за пазухой пустое место от Митиной дощечки."
		23,73:
			if has_column(s):
				return "Порядок первой колонны я разглядел сам."
		32:
			if memories.has("way_book"):
				return "За своей партой я вечно рисовал дом. Два окна и сени."
		40:
			if s.recall[0]=="1":
				return "Две спички. У одной вместо головки осталась чёрная крошка."
		56:
			if memories.has("road_share"):
				return "Женщина за проволокой тоже сперва отдала хлеб ребёнку."
		61:
			if s.recall[1]=="1":
				return "Вдвоём. Я повторял это слово всю дорогу до школы."
		84:
			if s.seen.count("1")>0:
				return "Номера с дверец я помню. Теперь бы не перепутать дорогу."
	return ""
