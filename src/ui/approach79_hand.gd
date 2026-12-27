extends "res://src/ui/road78_hand.gd"
## Shares keyboard/controller navigation, timer, ink, cloth and the
## quiet sound palette with Act II. The world is paused by the chapter.
const Puzzle := preload("res://src/ui/approach79_hand_task.gd")
const TEAL := Color("aecdc4")
const OCHRE := Color("e6bc7e")
const PALE := Color("eddfbc")
const RUST := Color("aa6550")
const ZINC := Color("827d6e")
const GRAPHITE := Color("3b3430")
var pz: Puzzle


func build(kind: String, seed_value: int) -> void:
	assert(kind in Puzzle.STORY)
	process_mode=Node.PROCESS_MODE_ALWAYS
	size=Vector2(1920,1080)
	mouse_filter=Control.MOUSE_FILTER_STOP
	_seed=seed_value
	_still=GameState.flag("reduce_motion")
	_ink=TEAL if kind in ["wagons","home","desks"] else OCHRE
	if not _sound.is_inside_tree():
		add_child(_sound)
		add_child(_train)
	_sound.stop()
	_train.stop()
	match kind:
		"triage","grain": _sound.stream=Sfx.stream_for("hay_rustle")
		"salt": _sound.stream=Sound.get_tone("keys")
		"wagons": _sound.stream=Sound.get_tone("voices")
		"home": _sound.stream=Sfx.stream_for("step_player_board")
		_: _sound.stream=Sound.get_tone("wood")
	_sound.volume_linear=GameState.world_volume()*.23
	_hint=-1
	_finish=-1.
	_pulse=0.
	_end=false
	pz=Puzzle.new()
	pz.build(kind,seed_value)
	task=pz
	_cursor=_first()
	_slots.clear()
	_tray.clear()
	queue_redraw()


func _first() -> int:
	match pz.kind:
		"home": return pz.selected
		"wagons": return 12
	return 0


func press(id: int) -> void:
	if not pz or _end or pz.done:
		return
	if id==BACK:
		_sound.stop()
		_end=true
		cancelled.emit()
		return
	if id==AGAIN:
		build(pz.kind,_seed)
		return
	if id==HINT:
		_hint=pz.hint()
		_cursor=_hint
		pz.note="Светлая рамка подсказывает следующий шаг."
	elif id>=0:
		_cursor=id
		_hint=-1
		var stage:=pz.scene
		pz.move(id)
		if stage!=pz.scene:
			_cursor=_first()
		if _sound.stream:
			_sound.pitch_scale=.88+.046*(id%6) if pz.kind!="home" else 1.17+.043*(id%3)
			_sound.play()
		if pz.done:
			_finish=.94
		_pulse=.24
	queue_redraw()


func _draw() -> void:
	if not pz:
		return
	_brush.seed=81731
	_slots.clear()
	_tray.clear()
	_box(Rect2(-2500,-1500,6920,4080),Color(.035,.032,.029,.958))
	_text(Vector2(90,82),"Б Р Я Н Щ И Н А     /     К О Л Я",21,_ink)
	_text(Vector2(88,162),pz.info[0],54,WHITE)
	_para(Vector2(888,104),"«"+str(pz.info[1])+"»",27,930,MUTED)
	_line(Vector2(90,184),Vector2(1830,184),ASH)
	_box(ART,Color("282c29"))
	if pz.kind not in ["wagons","home","desks"]:
		for i in 6:
			_timber(Rect2(90,213+114*i,1168,113),Color("39322b").lightened(.011*(i%3)))
	match pz.kind:
		"triage": _clothes()
		"grain": _grain()
		"wagons": _wagons()
		"desks": _classroom()
		"salt": _salt()
		"print": _alphabet()
		"home": _return_path()
	_box(ART,Color(BLACK,.72),5.)
	_text(Vector2(1320,256),"К А К   С Д Е Л А Т Ь",21,_ink)
	_para(Vector2(1320,314),task.info[2],27,510)
	_para(Vector2(1320,520),task.info[3],25,510,MUTED)
	_line(Vector2(1320,660),Vector2(1830,660),ASH)
	if not task.done:
		_para(Vector2(1320,699),task.note,24,510,_ink)
		_button(HINT,Rect2(1320,792,246,74),"Подсказка  ·  "+("Y" if _pad else "H"))
		_button(AGAIN,Rect2(1584,792,246,74),"Сначала  ·  "+("X" if _pad else "R"))
		_button(BACK,Rect2(1508,939,322,66),"Вернуться  ·  "+("B" if _pad else "Esc"))
		if not _slots.has(_cursor):
			_cursor = _slots.keys()[0]
		for i in [_cursor,_hint]:
			if i>=0 and _slots.has(i):
				var r: Rect2 = _slots[i]
				_box(r.grow(1.),BLACK,5.)
				_box(r,_ink if i==_hint else WHITE,3.)
				if i==_hint:
					_box(r.grow(-7.),_ink,2.)
				if _pulse>0. and not _still and i==_cursor:
					_box(r,Color(PAPER,_pulse*.62))
		_text(Vector2(90,982),"Крестовина, LB / RB   ·   Выбрать     /     A   ·   Действие" if _pad else "Мышь, стрелки, Tab   ·   Выбрать     /     Щелчок или Enter   ·   Действие",24,MUTED)
	else:
		_para(Vector2(1320,752),task.info[4],32,505,_ink)


func _bar(topic:String, summary:String) -> void:
	_box(Rect2(90,213,1168,79),Color("211f1dd9"))
	var page:String="   /   %d ИЗ %d"%[pz.scene+1,Puzzle.LIMIT[pz.kind]] if Puzzle.LIMIT[pz.kind]>1 else ""
	_text(Vector2(128,262),topic+page,23,_ink)
	_text(Vector2(752,262),summary,23,PAPER,466)
	_line(Vector2(126,287),Vector2(1222,287),ASH)


func _ring(c:Vector2, radius:float, shade:Color, width:=2.) -> void:
	draw_arc(c,radius,0.,TAU,36,shade,width,true)


func _chosen(id:int, rect:Rect2, matched:=false) -> void:
	if matched:
		_box(rect,Color("201d19ab"))
		_box(rect.grow(-3.),Color(TEAL,.35),2.)
		_text(rect.get_center()+Vector2(-30,9),"Готово",21,TEAL)
	else:
		_area(id,rect)


func _clothes() -> void:
	_bar("ПРОСУШИТЬ", "Сложено пар   %d / 6"%int(pz.marks.count(1)/2.))
	for row in 2:
		var y:=327+row*277
		_line(Vector2(112,y),Vector2(1238,y),BLACK,9.)
		_line(Vector2(112,y-3),Vector2(1238,y-3),ZINC,4.)
		for col in 6:
			var id:=row*6+col
			var rect:=Rect2(125+185*col,y-16,172,251)
			var n:=pz.piece[id]
			if pz.marks[id]==1:
				_box(rect.grow(-5.),Color("201e1c66"))
				_text(Vector2(rect.position.x,y+120),"Пара",22,TEAL,rect.size.x)
				continue
			var c:=rect.get_center()
			var wool:Color=[Color("a76652"),Color("618584"),Color("b78d59")][n%3]
			var edge:=Color("e9daba")
			var flip:=1 if row==1 else -1
			var back:=c-Vector2(37,87)
			if n<6:
				_oval(c+Vector2(41*flip,3),21,42,wool.darkened(.16),.56*flip)
				_oval(c+Vector2(0,39),44,57,wool)
				_linen(Rect2(c-Vector2(43,38),Vector2(86,101)),wool)
			else:
				_oval(c+Vector2(19*flip,57),67,33,wool,-.23*flip)
				_linen(Rect2(back,Vector2(74,146)),wool)
			_linen(Rect2(back,Vector2(74,60)),wool.darkened(.12))
			for j in 1+int(n/3.)%2:
				_line(back+Vector2(1,28+j*13),back+Vector2(72,28+j*13),edge,6.)
			for j in 3:
				var p:=c+Vector2((j-1)*21,6)
				match n%3:
					0:
						_line(p+Vector2(-7,-8),p+Vector2(7,8),edge,4.)
						_line(p+Vector2(-7,8),p+Vector2(7,-8),edge,4.)
					1:
						_line(p+Vector2(-10,-8),p+Vector2(0,6),edge,4.)
						_line(p+Vector2(0,6),p+Vector2(10,-8),edge,4.)
					2:
						_ring(p,6.8,edge,3.8)
			_timber(Rect2(c.x-7,y-14,14,39),Color("b89161"),true)
			_line(Vector2(c.x-7,y+6),Vector2(c.x+7,y+6),GRAPHITE,3.)
			_chosen(id,rect)


func _sack(c:Vector2, ink:Color, mark:int, scale_factor:float) -> void:
	var thin:=pz.second and mark==1
	draw_set_transform(c,0.,Vector2.ONE*scale_factor)
	_oval(Vector2(4,44),54,15,Color(BLACK,.43))
	draw_colored_polygon(PackedVector2Array([Vector2(-26,-62),Vector2(24,-62),Vector2(8,-38),Vector2(-9,-38)]),ink)
	if thin:
		_oval(Vector2(1,28),50,24,ink.darkened(.19))
		_oval(Vector2(-4,26),44,22,ink)
		draw_colored_polygon(PackedVector2Array([Vector2(-13,-40),Vector2(-38,23),Vector2(36,23),Vector2(11,-38)]),ink)
		_line(Vector2(-14,-38),Vector2(-32,13),ZINC,3.)
		_line(Vector2(-23,-19),Vector2(21,-10),ZINC)
		_line(Vector2(-16,-32),Vector2(16,-28),ZINC)
		for j in 6:
			var crumb:=Vector2(29+j*5,46+sin(j*3.4)*7.)
			draw_circle(crumb,1.+float(j%3),PALE)
	else:
		_oval(Vector2(0,2),48,51,ink.darkened(.12))
		_oval(Vector2(-4,1),44,50,ink)
	_line(Vector2(-16,-42),Vector2(17,-42),DARK,5.)
	for i in (0 if thin else 8):
		_line(Vector2(-25+i*7,-31),Vector2(-29+i*7,33),Color(BLACK,.12),2.)
	_box(Rect2(-22,-17,44,44),PALE)
	_text(Vector2(-22,16),str(mark),31,GRAPHITE,44)
	draw_set_transform(Vector2.ZERO)


func _grain() -> void:
	_bar("ПОВОЗКА","На каждый борт   %d мер"%pz.target)
	for i in 6:
		var r:=Rect2(127+i*185,309,164,203)
		_box(r,Color("26221d9a"))
		_sack(r.get_center()-Vector2(0,16),Color("b69770"),pz.piece[i],1.14)
		var word:String=["Слева","Справа","На земле"][pz.marks[i]]
		_text(r.position+Vector2(0,184),word,23,MUTED if pz.marks[i]<0 else OCHRE,164)
		_chosen(i,r)
	for side in 2:
		var x:=127+side*558
		var r:=Rect2(x,539,534,310)
		_oval(r.get_center()+Vector2(0,136),147,28,BLACK)
		for j in 4:
			_timber(Rect2(x+4,543+72*j,526,70),Color("614532").lightened(.019*(j%3)))
		for j in 2:
			_timber(Rect2(x+14+j*484,537,21,305),Color("80654b"),true)
			for k in 4:
				draw_circle(Vector2(x+24+j*484,560+80*k),5,GRAPHITE)
		_box(Rect2(x+43,550,448,65),Color("28201be6"))
		var caption:="Левый" if side==0 else "Правый"
		_text(Vector2(x,591),caption+" борт    ·    %d / %d"%[pz.loaded(side),pz.target],26,WHITE,534)
		var count:=0
		for i in 6:
			if pz.marks[i]==side:
				_sack(Vector2(x+114+153*(count%3),673+106*floori(count/3.)),Color("bfa67f"),pz.piece[i],.8)
				count+=1
		if count==0:
			_text(Vector2(x,737),"Положить сюда",26,PALE,534)
		_slot(12+side,r)


func _lorry(c:Vector2, plate:int, right:bool) -> void:
	var turn:=1. if right else -1.
	draw_set_transform(c,0.,Vector2(turn,1.))
	_oval(Vector2(0,48),107,9,Color(BLACK,.55))
	_box(Rect2(-109,4,210,21),BLACK)
	_box(Rect2(-106,-40,127,52),Color("655948"))
	_box(Rect2(-105,-62,124,39),Color("827963"))
	_line(Vector2(-104,-63),Vector2(18,-63),Color("a1987f"),3.)
	for i in 5:
		_line(Vector2(-96+26*i,-60),Vector2(-96+26*i,8),Color("312d2c"),4.)
	for i in 3:
		_line(Vector2(-105,-21+13*i),Vector2(19,-21+13*i),ZINC)
	_box(Rect2(25,-56,46,74),Color("999484"))
	_box(Rect2(30,-51,37,29),Color("343c40"))
	_line(Vector2(35,-25),Vector2(58,-48),Color(WHITE,.33),4.)
	_box(Rect2(70,-21,39,39),Color("898674"))
	_box(Rect2(107,-12,6,9),OCHRE)
	_box(Rect2(70,0,42,8),GRAPHITE)
	for i in [-70,73]:
		draw_circle(Vector2(i,28),24,BLACK)
		draw_circle(Vector2(i,28),13,ZINC)
		draw_circle(Vector2(i,28),7,GRAPHITE)
	draw_set_transform(Vector2.ZERO)
	_box(Rect2(c+Vector2(47*turn-16,-16),Vector2(32,32)),PALE)
	_text(c+Vector2(47*turn-16,10),str(plate),27,GRAPHITE,32)


func _wagons() -> void:
	_bar("ДОРОГА", "Вспомнил   %d / %d"%[pz.matched.size(),pz.answer.size()])
	_box(Rect2(92,292,1164,223),Color("60584d"))
	_box(Rect2(92,292,1164,138),Color("6d7675"))
	for i in 37:
		var x:=135+_brush.randf_range(0,1078)
		var y:=_brush.randf_range(311,373)
		_line(Vector2(x,429),Vector2(x,y),Color("424845"),3.)
		_oval(Vector2(x,y+24),_brush.randf_range(12,44),_brush.randf_range(22,51),Color("474d48a4"))
	var n:=pz.answer.size()
	for i in n:
		var pos:=Vector2(674+(i-(n-1)*.5)*278,403)
		if not pz.heard or i<pz.matched.size():
			_lorry(pos,pz.answer[i],pz.marks[i]==1)
			_text(pos+Vector2(-122,94),"%d.    № %d    %s"%[i+1,pz.answer[i],"вправо" if pz.marks[i]==1 else "влево"],23,WHITE,244)
		else:
			_box(Rect2(pos-Vector2(102,68),Vector2(204,116)),Color("211f1dd9"))
			_text(pos+Vector2(-102,6),"?" if i==pz.matched.size() else "·",39,WHITE,204)
	if not pz.heard:
		_text(Vector2(125,628),"Читай слева направо, начиная с первой машины.",27,PAPER,1098)
		_button(12,Rect2(376,715,596,90),"Вспомнить")
	else:
		for i in 9:
			var r:=Rect2(117+i*126,556,106,108)
			_box(r,PALE if pz.selected==i+1 else DARK)
			_box(r.grow(-6),ZINC,2.)
			_text(r.position+Vector2(0,70),str(i+1),42,GRAPHITE if pz.selected==i+1 else PAPER,106)
			_slot(i,r)
		_button(10,Rect2(120,721,326,91),"←   Влево")
		_button(11,Rect2(470,721,326,91),"Вправо   →")
		_button(12,Rect2(839,721,397,91),"Посмотреть ещё раз")



func _classroom() -> void:
	_bar("СМЕНА", "Вспомнил   %d / 6"%pz.marks.count(1))
	_timber(Rect2(123,309,509,79),Color("76583d"))
	_box(Rect2(132,317,490,62),Color("2d4740"))
	_text(Vector2(132,357),"Д О С К А",26,PAPER,490)
	_text(Vector2(124,427),"Окно",23,TEAL,220)
	_text(Vector2(410,427),"Проход",23,TEAL,220)
	for row in 3:
		var y:=455+row*144
		_timber(Rect2(124,y+9,506,86),Color("735640"))
		_timber(Rect2(134,y+107,485,19),Color("594430"))
		_oval(Vector2(377,y+24),16,10,GRAPHITE)
		_oval(Vector2(377,y+24),10,6,BLACK)
		for col in 2:
			var id:=row*2+col
			var r:=Rect2(143+col*254,y+18,214,65)
			if pz.marks[id]==1:
				_box(r,PALE)
				_text(r.position+Vector2(0,42),pz.pupil(id),26,GRAPHITE,r.size.x)
			else:
				_slot(20+id,r)
				_box(r,Color(BLACK,.46))
				_text(r.position+Vector2(0,42),"·",32,WHITE,r.size.x)
	for i in 6:
		var n:=pz.piece[i]
		var r:=Rect2(666+288*(i%2),308+187*floori(i/2.),274,174)
		if pz.marks[n]==1:
			_box(r,Color("282520"))
			_text(r.position+Vector2(0,94),pz.pupil(n),24,MUTED,r.size.x)
		else:
			_box(r,PALE)
			_box(r.grow(-6),Color(GRAPHITE,.26),1.)
			_text(r.position+Vector2(16,39),pz.pupil(n),26,GRAPHITE)
			_line(r.position+Vector2(16,50),r.position+Vector2(257,50),Color(RUST,.52))
			_para(r.position+Vector2(16,81),pz.verses[n],21,239,GRAPHITE)
			_area(i,r)


func _brass(c:Vector2,mass:int) -> void:
	var rad:=30+mass*2
	_box(Rect2(c-Vector2(rad,19),Vector2(rad*2,43)),Color("aa8147"))
	_oval(c+Vector2(0,24),rad,7,Color("845d31"))
	_oval(c-Vector2(0,19),rad,8,OCHRE)
	_box(Rect2(c-Vector2(8,35),Vector2(16,19)),Color("946933"))
	_oval(c-Vector2(0,34),15,7,OCHRE)
	_line(c+Vector2(-rad+8,-16),c+Vector2(-rad+8,22),Color(PALE,.62),3.)
	_text(c+Vector2(-rad,16),str(mass),27,DARK,rad*2)


func _salt() -> void:
	_bar("СЕМЬЯ", "Заказ   %d мер соли"%pz.target)
	var pivot:=Vector2(674,381)
	_box(Rect2(654,377,40,204),ZINC)
	_box(Rect2(660,408,6,189),Color(PALE,.41))
	_box(Rect2(577,583,194,16),ZINC)
	_box(Rect2(568,597,212,9),DARK)
	var vec:=Vector2(285,clampf((pz.portions-pz.weight)*7.,-45.,45.))
	_line(pivot-vec,pivot+vec,ZINC,16.)
	_line(pivot-vec-Vector2(0,5),pivot+vec-Vector2(0,5),OCHRE)
	_line(pivot,pivot+Vector2(0,-57).rotated(vec.angle()),OCHRE,4.)
	draw_circle(pivot,19,DARK)
	draw_circle(pivot,11,OCHRE)
	for k in 2:
		var point:=pivot+vec*(-1 if k==0 else 1)
		var dish:=point+Vector2(0,149)
		for flip in [-1,1]:
			_line(point,dish+Vector2(158*flip,0),ZINC,4.)
		_oval(dish+Vector2(0,9),163,21,Color("a68757"))
		_oval(dish,163,14,Color("736043"))
		if k==0:
			var j:=0
			for i in 4:
				if pz.marks[i]==1:
					var d:=j-(pz.marks.count(1)-1)*.5
					_brass(dish+Vector2(77*d,-31),Puzzle.WEIGHTS[i])
					j+=1
		else:
			for i in pz.portions*17:
				var x:=_brush.randf_range(-10,10)*pz.portions
				var y:=_brush.randf_range(-5.,1.)*(pz.portions-absf(x)*.1)
				draw_circle(dish+Vector2(x,y),_brush.randf_range(1.3,4.2),PALE.lightened(_brush.randf()))
		var caption:="Гири   %d"%pz.weight if k==0 else "Соль   %d"%pz.portions
		_text(Vector2(dish.x-200,638),caption,25,WHITE,400)
	for i in 4:
		var r:=Rect2(117+i*135,670,123,110)
		_box(r,DARK)
		_box(r,ASH,2.)
		if pz.marks[i]==0:
			_brass(r.get_center(),Puzzle.WEIGHTS[i])
		else:
			_text(r.position+Vector2(0,65),"Снять %d"%Puzzle.WEIGHTS[i],23,TEAL,123)
		_slot(i,r)
	_button(8,Rect2(690,670,170,110),"+ 1")
	_button(9,Rect2(871,670,170,110),"+ 2")
	_button(10,Rect2(1052,670,170,110),"– 1")
	_button(12,Rect2(403,802,542,73),"Завернуть соль")


func _alphabet() -> void:
	var written:=pz.matched.size()
	var s:=pz.phrase.substr(0,2)+" "+pz.phrase.substr(2)
	_bar("АЗБУКА","На доске   %d / 6"%written)
	var paper:=Rect2(124,315,495,546)
	_timber(paper,Color("946943"))
	_box(paper.grow(-14),Color("2b3d39"))
	_box(paper.grow(-16),Color(BLACK,.5),2.)
	for i in 12:
		_line(Vector2(148,369+i*37),Vector2(596,369+i*37),Color("dedac119"),1.)
	_text(Vector2(123,387),"Для младших",26,PALE,495)
	_text(Vector2(123,465),s,55,WHITE,495)
	for i in 6:
		var pos:=Vector2(169+i*61+(40 if i>=2 else 0),599)
		if i<written:
			_box(Rect2(pos-Vector2(0,55),Vector2(54,75)),PALE)
			draw_circle(pos+Vector2(27,-48),3.,GRAPHITE)
			_text(pos,pz.phrase[i],47,GRAPHITE,54)
		else:
			_line(pos+Vector2(3,8),pos+Vector2(51,8),OCHRE if i==written else ZINC,5. if i==written else 2.)
	for pin in 6-written:
		var c:=Vector2(166+22*(pin%3),736+27*int(pin/3.))
		_line(c,c+Vector2(4,11),ZINC)
		draw_circle(c,7,Color("bb824e"))
		draw_circle(c-Vector2(1,1),5,OCHRE)
	_para(Vector2(269,730),"Пусть буквы будут крупные. Чтобы видно было и в сумерках.",23,309,PALE)
	for i in 9:
		var r:=Rect2(668+190*(i%3),309+151*floori(i/3.),177,139)
		var c:=r.get_center()
		_box(r,Color(BLACK,.61))
		if pz.matched.has(i):
			_text(r.position+Vector2(0,84),"·",38,MUTED,r.size.x)
			continue
		var turns:=pz.marks[pz.piece[i]]
		draw_set_transform(c,-turns*PI*.5)
		_box(Rect2(-57,-56,114,112),Color("b89566"))
		_box(Rect2(-54,-54,108,108),Color("dfcda8"))
		_box(Rect2(-19,-54,38,10),GRAPHITE)
		_line(Vector2(-43,-40),Vector2(-30,-45),Color(ZINC,.7))
		_text(Vector2(-48,25),pz.glyph(i),68,GRAPHITE,96)
		draw_set_transform(Vector2.ZERO)
		_area(i,r)
	_button(10,Rect2(665,787,270,73),"Повернуть")
	_button(11,Rect2(955,787,270,73),"Прикрепить")


func _tree(c:Vector2, factor:float, tint:Color) -> void:
	_line(c,c-Vector2(0,45*factor),GRAPHITE,3.*factor)
	for k in 3:
		var pos:=c-Vector2(0,(k*12+6)*factor)
		var w:=(17-k*2)*factor
		draw_colored_polygon(PackedVector2Array([pos+Vector2(w,0),pos-Vector2(0,24*factor),pos-Vector2(w,0)]),tint)


func _landmark(c:Vector2,i:int) -> void:
	match i:
		0:
			for j in 3:
				var y:=-12+j*11
				_line(c+Vector2(-32,y+4),c+Vector2(30,y-4),Color("8b613d"),9.)
				draw_circle(c+Vector2(30,y-4),5,OCHRE)
		1,2:
			var h:=21 if i==1 else 46
			_box(Rect2(c-Vector2(17,h-17),Vector2(34,h)),Color("815737"))
			_oval(c-Vector2(0,h-17),18,6,OCHRE)
			for k in [-1,1]:
				_line(c+Vector2(0,5),c+Vector2(25*k,18),Color("815737"),5.)
			if i==2:
				_oval(c-Vector2(0,4),8,12,BLACK)
		3:
			_oval(c+Vector2(0,15),21,9,Color("a36548"))
			_oval(c,23,15,ZINC)
			_oval(c-Vector2(0,8),23,7,GRAPHITE)
			for x in [-1,1]:
				_line(c+Vector2(0,-26),c+Vector2(31*x,17),Color("795237"),4.)
		4:
			_box(Rect2(c-Vector2(24,7),Vector2(48,27)),Color("946a46"))
			draw_colored_polygon(PackedVector2Array([c-Vector2(43,0),c-Vector2(0,28),c+Vector2(43,0)]),Color("6d804f"))
			_box(Rect2(c-Vector2(9,3),Vector2(15,23)),BLACK)
			_box(Rect2(c+Vector2(10,6),Vector2(7,7)),OCHRE)


func _forest_at(id:int) -> Vector2:
	return Vector2(214+184*(id%6),384+130*floori(id/6.))


func _return_path() -> void:
	for i in 5:
		var x:=111+i*228
		var known:=false
		for id in pz.route:
			if pz.marks[id]==i:
				known=true
				break
		_box(Rect2(x,231,214,69),Color("475749") if known else Color("313835"))
		_landmark(Vector2(x+46,268),i)
		_text(Vector2(x+90,274),Puzzle.LAND[i],20,TEAL if known else PAPER)
	_linen(Rect2(112,317,1124,553),Color("b1af92"))
	for i in 246:
		var pos:=Vector2(_brush.randf_range(127,1226),_brush.randf_range(363,861))
		_tree(pos,_brush.randf_range(.33,.86),Color("667662a3"))
	for ab in pz.links:
		_line(_forest_at(ab.x),_forest_at(ab.y),Color("6a6048"),16.)
		_line(_forest_at(ab.x),_forest_at(ab.y),Color("ebdbb3"),10.)
	for i in range(1,pz.route.size()):
		_line(_forest_at(pz.route[i-1]),_forest_at(pz.route[i]),Color("993923"),7.)
	for i in 24:
		var c:=_forest_at(i)
		var marker:=pz.marks[i]
		if marker>=0:
			draw_circle(c,37,PALE)
			_ring(c,37,GRAPHITE)
			_landmark(c,marker)
		else:
			draw_circle(c,11,GRAPHITE)
			draw_circle(c,7,PALE)
		if pz.route.has(i):
			_ring(c,41 if marker>=0 else 18,Color("993923"),4.)
		if pz.selected==i:
			_ring(c,49,Color("922916"),6.)
			_ring(c,44,WHITE,2.)
		_slot(i,Rect2(c-Vector2(65,53),Vector2(130,106)))
