extends "res://src/ui/road78_hand.gd"
## Four close-ups on the way home. Reuse the campaign's navigation,
## audio cues, pulse, controller mapping and delayed completion signal.
const Job := preload("res://src/ui/return80_hand_task.gd")
const GREEN := Color("acd1bc")
const COPPER := Color("ebc287")
const SLATE := Color("354052")
const SCRAP := Color("dfcda8")
const RED := Color("903f32")
const WOOL := ["a76043","8f8759","50756d","806050","586779","aa8146"]
const CELL := 124.
const CORNER := Vector2(684,338)
var job: Job
var nib := SystemFont.new()


func build(kind: String, seed_value: int) -> void:
	assert(Job.STORY.has(kind))
	process_mode = Node.PROCESS_MODE_ALWAYS
	size = Vector2(1920,1080)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_seed = seed_value
	_still = GameState.flag("reduce_motion")
	_ink = COPPER if kind in ["cart","shelter"] else GREEN
	nib.font_names = PackedStringArray(["Georgia","DejaVu Serif","Times New Roman"])
	if not _sound.is_inside_tree():
		add_child(_sound)
		add_child(_train)
	_sound.stop()
	_sound.stream = Sfx.stream_for("hay_rustle") if kind in ["letter","lesson"] else Sound.get_tone("wood")
	_sound.volume_linear = GameState.world_volume()*.23
	_hint = -1
	_finish = -1.
	_pulse = 0.
	_end = false
	job = Job.new()
	job.build(kind,seed_value)
	task = job
	_cursor = 0
	_slots.clear()
	_tray.clear()
	queue_redraw()


func _draw() -> void:
	if not job:
		return
	_brush.seed = 4819
	_slots.clear()
	_tray.clear()
	_box(Rect2(-2500,-1500,6920,4080),Color(.038,.041,.039,.965))
	_text(Vector2(90,82),"Б Р Я Н Щ И Н А     /     О С Е Н Ь    1 9 4 3",21,_ink)
	_text(Vector2(88,162),job.info[0],54,WHITE)
	_para(Vector2(858,87),"«"+str(job.info[1])+"»",27,960,MUTED)
	_line(Vector2(90,184),Vector2(1830,184),ASH)
	for i in 6:
		_timber(Rect2(90,213+114*i,1168,113),Color("342d26").lightened(.008*(i%3)))
	_box(Rect2(90,213,1168,73),Color("191917d8"))
	match job.kind:
		"cart": _cart()
		"shelter": _shelter()
		"lesson": _lesson()
		"letter": _letters()
	_box(ART,Color(BLACK,.72),5.)
	_text(Vector2(1320,256),"К А К   С Д Е Л А Т Ь",21,_ink)
	_para(Vector2(1320,314),job.info[2],27,510)
	_para(Vector2(1320,520),job.info[3],25,510,MUTED)
	_line(Vector2(1320,660),Vector2(1830,660),ASH)
	if job.done:
		_para(Vector2(1320,752),job.info[4],32,505,_ink)
		return
	_para(Vector2(1320,699),job.note,24,510,_ink)
	_button(HINT,Rect2(1320,792,246,74),"Подсказка  ·  "+("Y" if _pad else "H"))
	_button(AGAIN,Rect2(1584,792,246,74),"Сначала  ·  "+("X" if _pad else "R"))
	_button(BACK,Rect2(1508,939,322,66),"Вернуться  ·  "+("B" if _pad else "Esc"))
	if not _slots.has(_cursor):
		_cursor = _slots.keys()[0]
	for i in [_cursor,_hint]:
		if i<0 or not _slots.has(i):
			continue
		var r: Rect2 = _slots[i]
		_box(r.grow(1.),BLACK,5.)
		_box(r,_ink if i==_hint else WHITE,3.)
		if i==_hint:
			_box(r.grow(-7.),_ink,2.)
		if _pulse>0. and not _still and i==_cursor:
			_box(r,Color(PAPER,_pulse*.62))
	_text(Vector2(90,982),"Крестовина, LB / RB   ·   Выбрать     /     A   ·   Действие" if _pad else "Мышь, стрелки, Tab   ·   Выбрать     /     Щелчок или Enter   ·   Действие",24,MUTED)


func _bar(label: String, counter: String) -> void:
	_text(Vector2(128,260),label,23,_ink)
	_text(Vector2(756,260),counter,23,PAPER,465)


func _pin(p: Vector2) -> void:
	draw_circle(p,6.,Color("332b26"))
	draw_circle(p-Vector2(1,2),4.,Color("968877"))
	_line(p-Vector2(4,3),p+Vector2(3,1),DARK,1.5)


func _knotted(p: Vector2, dishes: bool) -> void:
	var cloth := Color("9b745c") if dishes else Color("627975")
	var h := 22. if dishes else 30.
	_oval(p+Vector2(2,26),43,10,Color(BLACK,.59))
	_oval(p+Vector2(0,4),43,h,cloth)
	var knot := p+Vector2(0,3-h)
	for side in [-1,1]:
		_oval(knot+Vector2(side*13,-7),18,7,cloth.lightened(.2),-.45*side)
		for i in 3:
			var b := p+Vector2(side*(13+i*11),4+h*(.8-i*.3))
			_line(knot,b,Color(BLACK,.19),6.)
			_line(knot+Vector2(2,0),b+Vector2(2,0),Color(PAPER,.2),2.)
	if dishes:
		for j in 3:
			draw_arc(p+Vector2(0,-19+j*6),38,.67,PI-.67,36,Color(PAPER,.34),2.,true)
	_oval(knot,12,8,cloth.darkened(.2))
	_line(knot-Vector2(9,3),knot+Vector2(9,3),cloth.lightened(.34),3.)


func _cargo(r: Rect2, item: int, vertical: bool) -> void:
	var center := r.get_center()
	if item>=6:
		_knotted(center+Vector2(0,5),item==6)
		return
	var tint := Color(WOOL[item])
	var run := Vector2.DOWN if vertical else Vector2.RIGHT
	var side := Vector2.RIGHT if vertical else Vector2.DOWN
	var w := r.size.dot(run)
	var h := r.size.dot(side)
	_box(Rect2(r.position+Vector2(4,5),r.size),Color(BLACK,.6))
	_linen(r,tint)
	for end in [-1.,1.]:
		var origin: Vector2 = center+run*(w*.5-13.)*end
		_line(origin-side*h*.44,origin+side*h*.44,Color(PAPER,.43),5.)
		for j in range(-2,3):
			var spot: Vector2 = origin-run*8.*end+side*j*h*.154
			_line(spot-run*4.*end,spot+side*4.,Color(PAPER,.75),2.)
			_line(spot-run*4.*end,spot-side*4.,Color(PAPER,.75),2.)
		origin = center+run*w*.17*end
		_line(origin-side*h*.5,origin+side*h*.5,DARK,8.)
		_line(origin-side*h*.5,origin+side*h*.5,Color("d4b37f"),4.)
	_line(center-run*w*.5,center+run*w*.5,Color("c4a471"),3.)


func _cell(at: int) -> Rect2:
	return Rect2(CORNER+Vector2(at%4,at>>2)*CELL,Vector2.ONE*CELL)


func _cart() -> void:
	_bar("ЗАДНИЙ БОРТ", "Уложено узелков    %d / 8"%(8-job.marks.count(-1)))
	for x in [624,1200]:
		_timber(Rect2(x,391,40,385),Color("61513a"),true)
		_linen(Rect2(x+2,554,36,57),Color("4a443f"))
		_pin(Vector2(x+19,580))
	_timber(Rect2(660,311,544,550),Color("825639"))
	for i in 8:
		_timber(Rect2(682+i*62,335,61,502),Color("4a372b").lightened(.027*(i%3)),true)
	for x in [671,1192]:
		for y in [325,846]:
			_pin(Vector2(x,y))
	var occupied := job.occupied()
	var preview := 0
	if _cursor>=Job.DEST and _cursor<Job.DEST+16 and job.selected>=0:
		preview = job.shape(job.selected,_cursor-Job.DEST)
	for cell in 16:
		var r := _cell(cell)
		_box(r.grow(-2),Color(PAPER,.42),2.)
		if not (occupied&(1<<cell)):
			_slot(Job.DEST+cell,r.grow(-2))
			if preview&(1<<cell):
				_box(r.grow(-4),Color(GREEN if not (preview&occupied) else RED,.41))
	for i in 8:
		var item := job.piece[i]
		var at := job.marks[i]
		var r := Rect2(117+(i%2)*241,303+(i>>1)*145,230,136)
		if at>=0:
			var start := _cell(at).position
			var dims := Vector2(1,Job.LENGTH[item]) if job.upright[i] else Vector2(Job.LENGTH[item],1)
			_cargo(Rect2(start,dims*CELL).grow(-8),item,job.upright[i])
			_text(r.position+Vector2(0,74),"В телеге",21,MUTED,r.size.x)
		else:
			_box(r,Color("19191588"))
			_cargo(Rect2(r.position+Vector2(19,19),Vector2(132,67)),item,false)
			_text(r.position+Vector2(0,118),Job.ITEMS[item],22,PAPER,r.size.x)
			_text(r.position+Vector2(155,60),str(Job.LENGTH[item]),32,COPPER,60)
			if item<6:
				var p := r.position+Vector2(185,78)
				var d := Vector2.DOWN if job.upright[i] else Vector2.RIGHT
				_line(p-d*11,p+d*11,COPPER,3.)
				for side in [-1.,1.]:
					_line(p+d*11,p+d*2+d.orthogonal()*side*8,COPPER,3.)
			_area(i,r)


func _pine(r: Rect2, n: int, tint: Color) -> void:
	_box(Rect2(r.position+Vector2(3,5),r.size),Color(BLACK,.7))
	_timber(r,tint)
	var p := r.position+r.size*Vector2(.76,.67)
	_oval(p,13.,5.,Color(BLACK,.35),-.07)
	_oval(p,8.,3.,Color(BLACK,.45),.08)
	for i in range(1,n):
		var origin := r.position+Vector2(i*r.size.x/n,1)
		_line(origin,origin+Vector2(0,14),PAPER,2.4)
		origin.y += r.size.y-16.
		_line(origin,origin+Vector2(0,14),PAPER,2.4)
	_pin(r.position+Vector2(11,r.size.y*.5))
	_pin(r.end-Vector2(11,r.size.y*.5))


func _shelter() -> void:
	_bar("ПРИМЕРКА", "Подобрано досок    %d / 8"%(8-job.marks.count(-1)))
	for i in 8:
		var r := Rect2(116,301+i*72,407,66)
		if job.marks[i]>=0:
			_line(r.position+Vector2(7,31),r.end-Vector2(79,35),Color(PAPER,.2),1.)
			continue
		var n := job.answer[job.piece[i]]
		_pine(Rect2(r.position+Vector2(11,10),Vector2(52*n,46)),n,Color("966943"))
		_text(r.position+Vector2(335,44),str(n),30,COPPER,62)
		_area(i,r)
	_timber(Rect2(535,296,29,589),Color("654327"),true)
	for row in 4:
		var r := Rect2(580,301+144*row,650,135)
		var width := job.spans[row]
		var step := 58.
		var a := r.position+Vector2(36,55)
		_box(r,Color("171819cc"))
		_text(r.position+Vector2(26,35),"Пролёт     %d"%width,23,PAPER)
		if job.marks.count(row)==2:
			_text(r.position+Vector2(435,35),"Накрыто",22,GREEN,190)
		else:
			_slot(Job.DEST+row,r)
			if job.marks.has(row):
				_text(r.position+Vector2(340,35),"Осталось    %d   +   1"%(job.needed(row)-1),21,COPPER,281)
		var x := a.x+step*width
		for edge in [a.x-16,x-5]:
			_timber(Rect2(edge,a.y-8,20,80),Color("644633"),true)
		for k in width:
			_box(Rect2(a.x+step*k,a.y,step-1,62),Color(PAPER,.33),2.)
		var starter := job.starters[row]
		if starter<0:
			continue
		var n := job.answer[job.piece[starter]]
		_pine(Rect2(a,Vector2(step*n,62)),n,Color("966943"))
		_box(Rect2(a+Vector2(step*(n-1),0),Vector2(step,62)),Color(SCRAP,.22))
		for id in 8:
			if id!=starter and job.marks[id]==row:
				var length := job.answer[job.piece[id]]
				_pine(Rect2(x-length*step,a.y-4,length*step,62),length,Color("84634b"))
				_box(Rect2(x-length*step,a.y-5,step,67),GREEN,2.)



func _sheet(r: Rect2, tone: Color, lines: int, margin := true) -> void:
	_box(Rect2(r.position+Vector2(4,6),r.size),Color(BLACK,.61))
	_box(r,tone)
	var tint := Color(SLATE,.28)
	for i in lines:
		var p := r.position+Vector2(0,r.size.y*(i+1)/(lines+1))
		_line(p,p+Vector2(r.size.x,0),tint,1.3)
	if margin:
		var start := r.position+Vector2(r.size.x*.16,0)
		_line(start,start+Vector2(0,r.size.y),Color(RED,.55),1.6)
	var corner := r.end-Vector2(15,0)
	draw_colored_polygon(PackedVector2Array([corner,corner+Vector2(15,-15),r.end]),tone.darkened(.22))
	for i in 11:
		_oval(r.position+r.size*Vector2(_brush.randf(),_brush.randf()),_brush.randf_range(1.,4.),_brush.randf_range(1.,5.),Color(RED,.09))


func _ink_line(s: String, r: Rect2, points: int, c := SLATE) -> void:
	var type_size := points
	while type_size>17 and nib.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1.,type_size).x>r.size.x-8:
		type_size -= 1
	draw_string(nib,r.position+Vector2(0,r.size.y*.5+type_size*.32),s,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,type_size,c)


func _spool(p: Vector2) -> void:
	_oval(p+Vector2(4,31),52,19,Color(BLACK,.52))
	_oval(p+Vector2(0,29),46,13,Color("946c4c"))
	_box(Rect2(p-Vector2(38,28),Vector2(76,54)),RED)
	for i in 14:
		_oval(p+Vector2(0,24-i*4),38,10,RED.lightened(i%3*.052))
	_oval(p+Vector2(0,-29),46,14,Color("ae835e"))
	_oval(p+Vector2(0,-31),42,11,Color("cfad80"))
	_oval(p+Vector2(0,-31),10,5,Color("58402c"))


func _sew() -> void:
	var h := 364.+(job.piece[job.pair[0]]>>1)*55.
	var c := Vector2(671,589)
	var sheets := Rect2(c-Vector2(350,h*.5),Vector2(700,h))
	_sheet(sheets.grow(6),Color("b8a689"),0,false)
	_sheet(sheets,SCRAP,11,false)
	for offset in [-1,1]:
		var start := c+Vector2(302*offset,-h*.5)
		_line(start,start+Vector2(0,h),Color(RED,.55),2.)
		for i in 18:
			var p := c+Vector2(i*offset,-h*.5)
			_line(p,p+Vector2(0,h),Color(SLATE,.29-.016*i),1.3)
	var holes: Array[Vector2] = []
	for i in 3:
		var p := c+Vector2(0,(i-1)*(h*.5-77))
		holes.append(p)
		_oval(p,12.,15.,Color("b29e88"))
		_oval(p,9.,12.,Color("4e433d"))
		_oval(p,6.,8.,Color("211d1a"))
		_slot(i+Job.DEST,Rect2(p-Vector2(61,41),Vector2(122,82)))
	var side := 1. if job.torn()==2 else -1.
	var spot := c+Vector2(0,side*h*.5)
	draw_colored_polygon(PackedVector2Array([spot-Vector2(19,0),spot+Vector2(-1,-33*side),spot+Vector2(2,-19*side),spot+Vector2(14,0)]),DARK)
	draw_arc(spot+Vector2(0,-11*side),28.,0.,TAU,33,WHITE,4.,true)
	_ink_line("Надрыв",Rect2(spot+Vector2(55,-26*side-24),Vector2(155,48)),25,RED)
	_spool(Vector2(201,400))
	var start := Vector2(225,417)
	var points := PackedVector2Array([start,start+Vector2(25,41),start+Vector2(12,86),start+Vector2(58,103)])
	if not job.thread.is_empty():
		for i in job.thread.size():
			points.append(holes[job.thread[i]]+Vector2(i*5-4,0))
	for j in range(1,points.size()):
		_line(points[j-1],points[j],Color(RED,.68),5.)
		_line(points[j-1],points[j],RED,2.)
	var eye := points[points.size()-1]
	_line(eye,eye+Vector2(114,57),Color(SLATE,.74),4.)
	_line(eye-Vector2(0,2),eye+Vector2(114,55),WHITE,2.)
	_oval(eye,10,5,SLATE,.46)
	_oval(eye,7,2,RED,.46)
	for i in 4:
		var p := Vector2(1087,435+i*87)
		var stitched := i<job.thread.size()
		draw_circle(p,8.,GREEN if stitched else ASH)
		_text(p+Vector2(24,7),str(i+1),23,GREEN if stitched else MUTED)
		if i<3:
			_line(p+Vector2(0,12),p+Vector2(0,75),GREEN if stitched else ASH,2.)


func _lesson() -> void:
	_bar("БУМАГА И НИТКИ" if job.pair.is_empty() else "ПРОШИТЬ СГИБ","Тетрадей готово    %d / 3"%job.scene)
	if not job.pair.is_empty():
		_sew()
		return
	for i in 6:
		var h := 139.+(job.piece[i]>>1)*36.
		var r := Rect2(121+(i%3)*377,303+floori(i/3.)*287,351,266)
		if job.marks[i]>=0:
			if job.piece[i]%2==0:
				var book := Rect2(r.position+Vector2(109,231-h),Vector2(139,h))
				_sheet(book.grow(3),Color("b8a689"),0,false)
				_sheet(book,SCRAP,5+(job.piece[i]>>1))
				var a := book.position+Vector2(7,22)
				_line(a,a+Vector2(0,h-44),RED,3.)
				for j in 3:
					_oval(a+Vector2(0,j*(h-44)*.5),4,4,SLATE)
				_ink_line("№ "+str(job.marks[i]+1),book,32)
			continue
		var p := r.position+Vector2(32,231-h)
		_sheet(Rect2(p,Vector2(252,h)),SCRAP.lightened(.03*(i%3)),5+(job.piece[i]>>1))
		var s := p+Vector2(273,0)
		_line(s,s+Vector2(0,h),COPPER,2.)
		for delta in [0.,h]:
			_line(s+Vector2(-7,delta),s+Vector2(7,delta),COPPER,2.)
		_text(s+Vector2(10,h*.5+9),str(5+(job.piece[i]>>1)),24,PAPER)
		_area(i,r)


func _letters() -> void:
	_bar("СО СЛОВ РЕБЯТ","На своих местах    %d / 8"%(8-job.marks.count(-1)))
	for side in 2:
		var pos := Vector2(124+560*side,307)
		var data: Array = Job.NOTES[job.notes[side]]
		var r := Rect2(pos,Vector2(541,349))
		_sheet(r,SCRAP,0,false)
		_para(pos+Vector2(24,37),data[0],23,496,SLATE)
		_line(pos+Vector2(20,119),pos+Vector2(521,119),Color(RED,.67))
		for row in 4:
			var id := 4*side+row
			var a := pos+Vector2(21,129+53*row)
			var line := Rect2(a+Vector2(151,0),Vector2(340,48))
			_text(a+Vector2(0,32),Job.FIELDS[row],22,SLATE)
			if not job.marks.has(id):
				_box(line,Color(SLATE,.095))
				_line(line.position+Vector2(0,47),line.end,Color(SLATE,.48),1.5)
				_slot(Job.DEST+id,Rect2(a,Vector2(491,48)))
			else:
				_ink_line(data[row+1],line,25)
	for i in 8:
		var r := Rect2(120+(i%4)*279,679+(i>>2)*100,268,85)
		if job.marks[i]>=0:
			_text(r.position+Vector2(0,50),"Вписано",21,MUTED,r.size.x)
			continue
		var code := job.piece[i]
		var data: Array = Job.NOTES[job.notes[code>>2]]
		_sheet(r.grow(-6),Color("e5d7b6"),0,false)
		_ink_line(data[code%4+1],r.grow(-7),24)
		_area(i,r)
