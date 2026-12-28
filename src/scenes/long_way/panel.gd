extends Control
## Painted on a 1920 × 1080 safe area. No dialogue box owns the game clock.
const IVORY := Color("f5edda")
const ASH := Color("d3c8b4")
const AMBER := Color("eec27f")
const DARK := Color("161716")
const SKY := Color("9bccc6")
const RED := Color("ed9479")
var host
var paper: Font
var hit: Array[Rect2] = []
var cursor := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper = get_theme_default_font()
	size = Vector2(1920,1080)
	pivot_offset = Vector2.ZERO
	get_viewport().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	position = (get_viewport_rect().size - size) / 2.0


func _line(a: Vector2, b: Vector2, ink: Color, width := 1.5) -> void:
	draw_line(a,b,ink,width,true)


func _text(at: Vector2, copy: String, pt := 28, ink := IVORY, width := 1400., center := false) -> void:
	var align := HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	draw_multiline_string(paper,at,copy,align,width,pt,-1,ink)


func _slab(x: float, y: float, w: float, h: float, a := .91) -> void:
	draw_rect(Rect2(x,y,w,h),Color(DARK,a))


func button_at(point: Vector2) -> int:
	for i in hit.size():
		if hit[i].has_point(point):
			return i
	return -1


static func interaction_hint() -> String:
	return Controls.key_name(Controls.key_of("interact")) + " / A"


func _buttons(labels: Array, x: int, y: int, w: int, dy := 59) -> void:
	var i := 0
	for label in labels:
		var r := Rect2(x,y + i * dy,w,dy-6)
		hit.append(r)
		if i == cursor:
			draw_rect(r,AMBER)
		else:
			draw_rect(r,Color(IVORY,.085))
		_text(r.position+Vector2(22,dy*.62),str(label),25,DARK if i==cursor else IVORY,w-44)
		i += 1


func _draw() -> void:
	hit.clear()
	if not is_instance_valid(host) or host.ep.is_empty():
		return
	var h = host
	var episode: Dictionary = h.ep
	var step: Dictionary = h.current
	var head: String = h.header()
	match h.mode:
		"field":
			_field(h)
		"listen":
			var row: Array = h.ear.records[h.ear.index]
			_slab(0,603,1920,477,.87)
			_line(Vector2(220,603),Vector2(1700,603),SKY,2.)
			_text(Vector2(222,679),row[0],42,IVORY,1450)
			_text(Vector2(224,739),h.ear.caption,26,SKY,1450)
			_text(Vector2(224,802),h.ear.summary() if h.ear.answer>=0 else row[1],29,IVORY,1450)
			_buttons(h.buttons(),220,886,1470,57)
		"talk":
			_slab(0,751,1920,329,.82)
			var callback: String = h.echo_line()
			if callback!="":
				_slab(325,55,1270,115,.81)
				_text(Vector2(366,101),callback,27,AMBER,1188,true)
			_text(Vector2(227,802),str(episode.get("speaker","Лиза") if h.road and not h.approach and step.role=="visitor" else h.book.cast.get(step.role,"Коля")).to_upper(),23,AMBER)
			_text(Vector2(227,855),step.speech,33,IVORY,1485)
			if step.has("options"):
				_buttons(step.options,220,935,1470,57)
				for i in step.options.size():
					if h.ear.tried(step,i):
						_text(Vector2(1486,970+i*57),"Уже выбирали",21,DARK if cursor==i else SKY,186,true)
			else:
				_buttons(["За дело" if not str(step.game).is_empty() else "Дальше"],1220,964,480)
		"map":
			_map(h)
		"pause","confirm","caught","scrap","end","notes","recall":
			_slab(0,0,1920,1080,.44)
			_slab(470,135,980,810,.95)
			_line(Vector2(470,135),Vector2(1450,135),AMBER,3)
			_text(Vector2(540,221),head,22,AMBER)
			_text(Vector2(540,298),h.card_title(),45,IVORY,850)
			_text(Vector2(540,372),h.card_text(),24 if h.mode=="end" and h.ear.answer>=0 else 28,ASH,827)
			var choices: Array = h.buttons()
			_buttons(choices,535,875-choices.size()*60,844,60)
		"intro","history":
			_slab(0,0,1920,1080,.22)
			_slab(89,90,1034,900,.934)
			_line(Vector2(89,90),Vector2(1123,90),AMBER,3.)
			_text(Vector2(154,174),head,22,AMBER)
			var src: Array = h.book.sources[episode.source]
			if h.mode=="intro":
				_text(Vector2(154,288),episode.title,59,IVORY,900)
				_text(Vector2(154,358),episode.period,30,AMBER)
				_text(Vector2(154,447),episode.lead,34,IVORY,874)
				_line(Vector2(154,620),Vector2(1045,620),Color(ASH,.35))
				_text(Vector2(154,683),str(step.prompt)+"   ·   "+h.site(),28,SKY,870)
				_text(Vector2(154,777),"Коля и его близкие вымышлены. События разных мест сведены в одну историю.",22,ASH,862)
			else:
				_text(Vector2(154,256),str(src[0]),32,IVORY,866)
				_text(Vector2(154,368),episode.history,27,IVORY,875)
				_text(Vector2(154,610),"КАК ЭТО ПОКАЗАНО В ИГРЕ",22,AMBER)
				_text(Vector2(154,663),episode.detail,26,ASH,875)
			_buttons(h.buttons(),151,833,890,59)
			if h.mode=="intro":
				if h.ear.index>=0 and h.ear.answer<0:
					_slab(1230,729,610,59,.88)
					_text(Vector2(1268,768),"Пробел   /   X     Прислушаться по подсказке",23,SKY)
				_slab(1230,793,610,197,.83)
				_text(Vector2(1268,849),"Действие: " + interaction_hint() + "     План: M / Y",24,IVORY)
				_text(Vector2(1268,897),"Shift   бег      Ctrl   пригнуться      Esc   пауза",24,ASH)
				_text(Vector2(1268,945),"W A S D / стик    |    Enter / A    |    Esc / B",23,ASH)
		"loading":
			_slab(0,0,1920,1080,1.0)
			_text(Vector2(110,922),"14 октября 1942 года   /   Гарнизон" if h.approach else ("Октябрь 1942 года   /   Ночная дорога" if h.road else "Сентябрь 1942 года   /   В избе"),30,ASH)


func _field(h) -> void:
	var d: float = h.dist()
	var index: int = h.state.step
	if h.alert>.03:
		var a: float = h.alert
		for i in 12:
			draw_rect(Rect2(7*i,7*i,1920-14*i,1080-14*i),Color(.46,.13,.06,(1.-i/13.)*a*.6),false,8)
		_slab(730,65,460,80,.79)
		_text(Vector2(745,109),"Вас заметили. Скройтесь за укрытием",21,RED,430,true)
		draw_rect(Rect2(749,122,422*a,4),RED)
	_slab(52,47,633,152,.79)
	_line(Vector2(52,47),Vector2(52,199),SKY,4.)
	_text(Vector2(78,85),h.header()+"   ·   %02d / %02d"%[index+1,h.ep.steps.size()],20,SKY)
	_text(Vector2(78,127),h.current.prompt,27,IVORY,577)
	var msg: String = "M   План местности     ·     Esc   Пауза"
	if h.patrols.size()>0:
		msg = "Ctrl   Пригнуться    ·    Shift   Бежать    ·    M   Карта"
	if h.road:
		if h.approach and h.ep.zone=="market" and h.soundscape.rolling():
			msg = "Гул моторов скрывает звук шагов"
		elif h.ep.zone=="rail" and h.soundscape.rolling():
			msg = "Поезд заглушает шаги. Держитесь вне поля зрения."
		elif h.noise_radius()>=16.:
			msg = "Слышно далеко   ·   Отпустите бег или пригнитесь"
		elif h.noise_radius()==8.:
			msg = "Под ивами шаги тише"
	if h.raid():
		msg = "Гул над лугом    ·    Пригнитесь, пока не стихнет"
	if h.ear.available(h):
		_slab(52,900,431,62,.88)
		_line(Vector2(52,900),Vector2(52,962),SKY,4.)
		_text(Vector2(77,940),"Пробел   /   X     Прислушаться",24,SKY)
	_slab(52,974,712,54,.78)
	_text(Vector2(72,1010),msg,22,RED if h.raid() else ASH)
	draw_circle(Vector2(960,540),4.3,Color(0,0,0,.54))
	draw_circle(Vector2(960,540),2.6,IVORY)
	if h.approach and h.state.leg in [2,7] and h.state.step<=3:
		_slab(1435,47,431,92,.81)
		var total := 3 if h.state.leg==2 else 4
		_text(Vector2(1462,85),"Замечено машин    %d / %d"%[h.Recall.known(h.state),total],23,AMBER)
		_text(Vector2(1462,117),"Удерживайте взгляд на кабине",20,IVORY)
		if h.observation.held>0.:
			draw_arc(Vector2(960,540),24.,-PI*.5,-PI*.5+TAU*h.observation.held/.34,36,AMBER,4.,true)
	if h.notice_left>0.:
		_slab(502,829,916,84,.82)
		_text(Vector2(520,863),h.notice,23,AMBER,880,true)
	if not h.state.get("done",false) and (h.show_target or d<14.):
		var dir: Vector3 = h.camera.to_local(h.goal()+Vector3.UP*1.25)
		var a := atan2(dir.x,-dir.z)
		var x := 960.+clampf(a*685.,-715.,715.)
		var y := 320. if d>4. else 704.
		var sign_text := "‹   " if a< -1.02 else ""
		if a>1.02:
			sign_text="›   "
		var title: String = sign_text+h.site()+"   ·   %d м"%ceili(d)
		if d<4.2:
			title = interaction_hint()+"     "+h.site()
		var w := paper.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x+51.
		_slab(x-w*.5,y-37,w,56,.85)
		_text(Vector2(x-w*.5,y),title,24,AMBER if d<4.2 else IVORY,w,true)
		if d>4.2:
			_line(Vector2(x-8,y+28),Vector2(x,y+36),AMBER,3)
			_line(Vector2(x,y+36),Vector2(x+8,y+28),AMBER,3)
	if h.near_scrap():
		_slab(670,749,580,59,.85)
		_text(Vector2(670,788),interaction_hint()+"      Осмотреть находку",26,AMBER,580,true)
	if h.state.get("done",false):
		_slab(554,591,812,62,.94)
		_text(Vector2(554,632),interaction_hint()+"     Закончить главу",25,SKY,812,true)
	if h.held_low:
		_slab(1618,972,236,56,.76)
		_text(Vector2(1636,1011),"Пригнувшись",23,SKY)


func _pin(p: Vector3) -> Vector2:
	return Vector2(686+p.x*5.36,511+p.z*4.52)


func _map(h) -> void:
	_slab(0,0,1920,1080,.92)
	_text(Vector2(102,106),h.header()+"   /   "+str(h.ep.title),31,IVORY)
	if h.ep.zone in ["bridge","class"]:
		var water := _pin(Vector3(0,0,27)).y
		_line(Vector2(121,water),Vector2(1251,water),Color(SKY,.43),23.)
		for crossing in 4:
			var x := _pin(h.at(crossing)).x
			_line(Vector2(x,water-18),Vector2(x,water+18),ASH,11.)
	for i in 12:
		var pos: Vector2 = _pin(h.at(i))
		for adj in [i+1,i+4]:
			if adj>=12 or (adj==i+1 and i%4==3):
				continue
			_line(pos,_pin(h.at(adj)),Color(ASH,.26),3.)
		var col := AMBER if int(h.current.place)==i else ASH
		draw_circle(pos,9,col)
		if int(h.current.place)==i:
			draw_arc(pos,21,0,TAU,32,col,3.,true)
		_text(pos + Vector2(-125,61),str(h.book.sites[h.ep.zone][i]),23,col,250,true)
	if h.approach and h.ep.zone=="market":
		_line(_pin(Vector3(-101,0,-76)),_pin(Vector3(101,0,-76)),Color(ASH,.51),9.)
		_text(Vector2(402,144),"Дорога     ·     грузовики",19,IVORY,560,true)
	if h.road and h.ep.zone=="rail":
		_line(_pin(Vector3(-101,0,-76)),_pin(Vector3(101,0,-76)),ASH,2.)
		_line(_pin(Vector3(-101,0,-78)),_pin(Vector3(101,0,-78)),ASH,2.)
	for g in h.patrols:
		var pos := _pin(g.actor.position)
		if h.road and g.dir.length()>.01:
			var forward := Vector2(g.dir.x,g.dir.z)
			draw_colored_polygon(PackedVector2Array([pos,pos+forward.rotated(-.89)*117.,
				pos+forward*132.,pos+forward.rotated(.89)*117.]),Color(RED,.16))
		draw_circle(pos,8,RED)
		_line(pos,pos+Vector2(g.dir.x,g.dir.z)*26.,RED,2.)
	if h.scrap!=null:
		var target := _pin(h.scrap.position)
		_text(target+Vector2(-13,-25),"?",32,IVORY)
	var dot := _pin(h.body.position)
	var front: Vector3 = -h.body.basis.z
	draw_circle(dot,12,SKY)
	_line(dot,dot+Vector2(front.x,front.z)*32.,SKY,4.)
	_line(Vector2(1270,137),Vector2(1270,940),Color(ASH,.4))
	_text(Vector2(1330,191),"КУДА ИДТИ",22,AMBER)
	_text(Vector2(1330,250),h.site(),36,IVORY,510)
	_text(Vector2(1330,319),h.current.prompt,26,IVORY,487)
	_text(Vector2(1330,489),"Голубая точка    ·    Коля",22,SKY)
	_text(Vector2(1330,544),"Золотое кольцо    ·    цель",22,AMBER)
	_text(Vector2(1330,599),h.map_legend(),22,RED if not h.patrols.is_empty() else SKY)
	_text(Vector2(1330,654),"?    ·    личная находка",22,IVORY)
	_text(Vector2(1330,759),"В тетради    %d / %d"%[h.state.scraps.count("1"),h.book.episodes.size()],24,ASH)
	_buttons(h.buttons(),1328,809,490)
	_text(Vector2(102,963),"Условный план. Линии показывают проходы. Можно срезать путь.",23,ASH)
