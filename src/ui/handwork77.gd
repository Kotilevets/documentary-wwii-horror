extends Control
## A tabletop shown over a paused world. The owner manages input mode,
## progression and freeing this panel, including cancellation.
signal solved
signal cancelled

const Task := preload("res://src/ui/handwork77_task.gd")
const HINT := 90
const AGAIN := 91
const BACK := 92
const ART := Rect2(90,213,1168,684)
const BLACK := Color("11100f")
const DARK := Color("272320")
const MUTED := Color("bfb4a3")
const PAPER := Color("eee7d9")
const ASH := Color("57504a")
const WHITE := Color("fffbec")

var task: Task
var _seed: int
var _ink := Color("edca8e")
var _slots := {}
var _cursor := 0
var _hint := -1
var _age := 0.0
var _pulse := 0.0
var _finish := -1.0
var _end := false
var _pad := false
var _last := -1
var _swap := -1
var _tilt := Vector2.ZERO
var _still := false
var _brush := RandomNumberGenerator.new()
var _sound := AudioStreamPlayer.new()


func build(kind: String, seed_value: int) -> void:
	assert(kind in Task.INFO)
	process_mode = Node.PROCESS_MODE_ALWAYS
	size = Vector2(1920,1080)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_seed = seed_value
	_still = GameState.flag("reduce_motion")
	if kind in ["bundle","tracks","light"]:
		_ink = Color("dfddd2")
	if not _sound.is_inside_tree():
		add_child(_sound)
	_sound.stop()
	_sound.stream = Sfx.stream_for("step_player_board" if kind=="roof" else "hay_rustle")
	_sound.volume_linear = GameState.world_volume() * .23
	_sound.pitch_scale = 1.33
	_hint = -1
	_finish = -1.
	_last = -1
	_swap = -1
	_pulse = 0.
	_end = false
	task = Task.new()
	task.build(kind,seed_value)
	_cursor = Task.PEEK if kind=="light" else (task.piece[0] if kind=="tracks" else 0)
	_slots.clear()
	queue_redraw()


func press(id: int) -> void:
	if not task or _end or task.done:
		return
	if id==BACK:
		_sound.stop()
		_end = true
		cancelled.emit()
		return
	if id==AGAIN:
		build(task.kind,_seed)
		return
	if id==HINT:
		_hint = task.hint()
		_cursor = _hint
		task.note = "Светлая рамка подсказывает следующий шаг."
	elif id>=0:
		_cursor = id
		_hint = -1
		_last = id
		_swap = task.selected
		var stage := task.scene
		task.move(id)
		if task.scene!=stage:
			_swap = -1
			if task.kind=="tracks":
				_cursor = task.piece[0]
			elif task.kind=="roof":
				_cursor = 0
		if _sound.stream and (task.kind!="light" or id==Task.PEEK):
			_sound.play()
		if task.kind=="light":
			_cursor = Task.PEEK if task.open or not task.seen else task.marks[0] if id==Task.PEEK else id
		if task.done:
			_finish = .82
		_pulse = .22
	queue_redraw()


func _process(delta: float) -> void:
	if not task or _end:
		return
	_age += delta
	if _pulse>0.:
		_pulse = maxf(0.,_pulse-delta)
		queue_redraw()
	if _finish>=0.:
		_finish -= delta
		if _finish<=0.:
			_sound.stop()
			_end = true
			solved.emit()
			return
		queue_redraw()
	elif task.open:
		task.look(delta)
		if not task.open:
			_hint = -1
			_cursor = task.marks[0]
		queue_redraw()



func _pick(p: Vector2) -> int:
	for key in _slots:
		if _slots[key].has_point(p):
			return key
	return -1


func _navigate(dir: Vector2) -> void:
	if not _slots.has(_cursor):
		_cursor = _slots.keys()[0]
		return
	# Left/right always reaches adjacent slices, even once some of the
	# bread has moved to the handkerchief on the lower half of the board.
	if task.kind=="bread" and dir.x!=0. and _cursor<12:
		_cursor = wrapi(_cursor+int(dir.x),0,12)
		queue_redraw()
		return
	var start: Vector2 = _slots[_cursor].get_center()
	var shortest := INF
	var next := _cursor
	for key in _slots:
		var offset: Vector2 = _slots[key].get_center()-start
		var forward := dir.dot(offset)
		var side := absf(dir.cross(offset))
		if forward<6. or side>forward*1.5:
			continue
		var weight := forward+side*2.
		if weight<shortest:
			shortest = weight
			next = key
	_cursor = next
	queue_redraw()


func _input(e: InputEvent) -> void:
	if not is_visible_in_tree() or not task or _end:
		return
	if e is InputEventJoypadMotion and e.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
		var axis := 0 if e.axis==JOY_AXIS_LEFT_X else 1
		if absf(e.axis_value)<.35:
			_tilt[axis] = 0.
		elif absf(e.axis_value)>.65 and _tilt[axis]==0. and not _slots.is_empty():
			_tilt[axis] = signf(e.axis_value)
			_pad = true
			_navigate((Vector2.RIGHT if axis==0 else Vector2.DOWN)*_tilt[axis])
			get_viewport().set_input_as_handled()
		return
	if e is InputEventMouseMotion:
		var id := _pick(get_global_transform_with_canvas().affine_inverse()*e.position)
		if id>=0 and id!=_cursor:
			_pad = false
			_cursor = id
			queue_redraw()
		return
	if not e.is_pressed() or _slots.is_empty():
		return
	if e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_LEFT:
			var id := _pick(get_global_transform_with_canvas().affine_inverse()*e.position)
			if id>=0:
				get_viewport().set_input_as_handled()
				press(id)
		return
	if not (e is InputEventKey or e is InputEventJoypadButton):
		return
	get_viewport().set_input_as_handled()
	_pad = e is InputEventJoypadButton
	var key: int = e.physical_keycode if e is InputEventKey else KEY_NONE
	var pad: int = e.button_index if _pad else -1
	if e.is_action_pressed("ui_left",true) or key==KEY_A or pad==JOY_BUTTON_DPAD_LEFT:
		_navigate(Vector2.LEFT)
	elif e.is_action_pressed("ui_right",true) or key==KEY_D or pad==JOY_BUTTON_DPAD_RIGHT:
		_navigate(Vector2.RIGHT)
	elif e.is_action_pressed("ui_up",true) or key==KEY_W or pad==JOY_BUTTON_DPAD_UP:
		_navigate(Vector2.UP)
	elif e.is_action_pressed("ui_down",true) or key==KEY_S or pad==JOY_BUTTON_DPAD_DOWN:
		_navigate(Vector2.DOWN)
	elif e.is_echo():
		return
	elif key==KEY_TAB or pad==JOY_BUTTON_RIGHT_SHOULDER:
		var step := -1 if e is InputEventKey and e.shift_pressed else 1
		var ids := _slots.keys()
		_cursor = ids[wrapi(ids.find(_cursor)+step,0,ids.size())]
		queue_redraw()
	elif e.is_action_pressed("ui_cancel") or pad==JOY_BUTTON_B:
		press(BACK)
	elif key==KEY_H or pad==JOY_BUTTON_Y:
		press(HINT)
	elif key==KEY_R or pad==JOY_BUTTON_X:
		press(AGAIN)
	elif e.is_action_pressed("ui_accept") or key==KEY_E or pad==JOY_BUTTON_A:
		press(_cursor)


func _text(p: Vector2, s: String, points: int, c:=PAPER, width:=-1.) -> void:
	draw_string(get_theme_default_font(),p,s,HORIZONTAL_ALIGNMENT_CENTER if width>0 else HORIZONTAL_ALIGNMENT_LEFT,width,points,c)


func _para(p: Vector2, s: String, points: int, width: float, c:=PAPER) -> void:
	draw_multiline_string(get_theme_default_font(),p,s,HORIZONTAL_ALIGNMENT_LEFT,width,points,-1,c,TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND)


func _line(a: Vector2, b: Vector2, c: Color, w:=2.) -> void:
	draw_line(a,b,c,w,true)


func _box(r: Rect2, c: Color, outline:=0.) -> void:
	draw_rect(r,c,outline<=0.,outline if outline>0. else -1.)


func _oval(at: Vector2, rx: float, ry: float, c: Color, angle:=0.) -> void:
	var shape := PackedVector2Array()
	for i in 28:
		var t := TAU*i/28.
		shape.append(at+Vector2(rx*cos(t),ry*sin(t)).rotated(angle))
	draw_colored_polygon(shape,c)


func _slot(id: int, r: Rect2) -> void:
	_slots[id] = r


func _button(id: int, r: Rect2, s: String) -> void:
	_slot(id,r)
	_box(r,Color("3c3933") if id==_cursor else DARK)
	_box(r,ASH,1.)
	_text(r.position+Vector2(0,r.size.y*.5+9),s,25,PAPER,r.size.x)


func _timber(r: Rect2, tone: Color, vertical:=false) -> void:
	_box(r,tone)
	var run := Vector2(r.size.x,0)
	var span := Vector2(0,r.size.y)
	if vertical:
		var temp := span
		span = run
		run = temp
	var ridge := Color(BLACK,.20)
	for i in int(span.length()*.31):
		var point := r.position+span*_brush.randf_range(.04,.96)
		var from := point + run*_brush.randf_range(.0,.68)
		var to := point + run*_brush.randf_range(.71,1.)
		_line(from,to,ridge if i%4 else Color(PAPER,.1),_brush.randf_range(.7,1.9))
	_line(r.position,r.position+run,Color(WHITE,.23))
	_line(r.position+span,r.end,BLACK,3.)


func _linen(r: Rect2, c: Color) -> void:
	_box(r,c)
	for i in range(0,int(r.size.y),8):
		var p := r.position+Vector2(0,i)
		_line(p,p+Vector2(r.size.x,0),Color(WHITE,.09),1.)
	for i in range(0,int(r.size.x),6):
		var p := r.position+Vector2(i,0)
		_line(p,p+Vector2(0,r.size.y),Color(BLACK,.085),2.)
	_box(r.grow(-6),Color(BLACK,.55),2.)


func _draw() -> void:
	if not task:
		return
	_brush.seed = 7044
	_slots.clear()
	_box(Rect2(-2500,-1500,6920,4080),Color(.035,.032,.029,.958))
	_text(Vector2(90,82),"В О С П О М И Н А Н И Я    К О Л И",21,_ink)
	_text(Vector2(88,162),task.info[0],60,WHITE)
	_para(Vector2(888,104),"«"+str(task.info[1])+"»",27,930,MUTED)
	_line(Vector2(90,184),Vector2(1830,184),ASH)
	_box(ART,DARK)
	if task.kind not in ["tracks","light"]:
		for i in 6:
			_timber(Rect2(90,213+114*i,1168,113),Color("39322b").lightened(.011*(i%3)))
	match task.kind:
		"bread": _bread()
		"roof": _roof()
		"cloth": _cloth()
		"bundle": _bundle()
		"tracks": _tracks()
		"light": _light()
	_box(ART,Color(BLACK,.72),5.)
	_text(Vector2(1320,256),"К А К   С Д Е Л А Т Ь",21,_ink)
	_para(Vector2(1320,314),task.info[2],28,510)
	_para(Vector2(1320,530),task.info[3],25,510,MUTED)
	_line(Vector2(1320,660),Vector2(1830,660),ASH)
	if not task.done:
		_para(Vector2(1320,707),task.note,24,510,_ink)
		_button(HINT,Rect2(1320,792,246,74),"Подсказка  ·  "+("Y" if _pad else "H"))
		_button(AGAIN,Rect2(1584,792,246,74),"Сначала  ·  "+("X" if _pad else "R"))
		_button(BACK,Rect2(1508,939,322,66),"Вернуться  ·  "+("B" if _pad else "Esc"))
		for i in [_hint,_cursor]:
			if i>=0 and _slots.has(i):
				var r: Rect2 = _slots[i]
				_box(r.grow(1.),BLACK,5.)
				_box(r,_ink if i==_hint else WHITE,3.)
				if i==_hint:
					_box(r.grow(-7.),_ink,2.)
				if _pulse>0. and not _still and i==_cursor:
					_box(r,Color(PAPER,_pulse*.62))
		_text(Vector2(90,982),"Крестовина   ·   Выбрать     /     A   ·   Действие" if _pad else "Мышь или стрелки   ·   Выбрать     /     Щелчок или Enter   ·   Действие",24,MUTED)
	else:
		_para(Vector2(1320,752),task.info[4],32,505,_ink)

func _slice(p: Vector2, width: float, height: float, heel: bool, n: int) -> void:
	var crust := Color("754931")
	var loaf := Color("bd9764") if not heel else Color("996942")
	var crumb := Color("e4c891") if not heel else Color("be8653")
	_oval(p+Vector2(7,height*.39),width*.65,20,Color(BLACK,.46))
	for offset in [10.,4.,.0]:
		var poly := PackedVector2Array()
		for j in 35:
			var a := j*TAU/35.
			var xy := Vector2(signf(cos(a))*pow(absf(cos(a)),.63)*width*.5,signf(sin(a))*pow(absf(sin(a)),.56)*height*.5)
			poly.append(p+xy*(1.-.065*offset/10.)+Vector2(offset*.23,offset))
		draw_colored_polygon(poly,crust if offset>5 else (loaf if offset>1 else crumb))
		draw_polyline(poly,loaf if offset==0 else crust,4.,true)
	for i in 47:
		var dot := Vector2(_brush.randf_range(-.39,.39)*width,_brush.randf_range(-.4,.4)*height)
		_oval(p+dot,_brush.randf_range(.8,2.4),_brush.randf_range(1.,3.1),Color(crust,.33))
	if heel:
		for i in 3:
			var y := (i-1)*26.
			_oval(p+Vector2(0,y),24,3,crust,-.27)
	if n>0:
		for i in n:
			var at := p+Vector2((i-.5*(n-1))*9.,height*.5+22)
			_line(at,at+Vector2(3,14),WHITE,2.4)


func _bread() -> void:
	_text(Vector2(123,265),"МНЕ",23,_ink)
	_text(Vector2(898,265),"%d ломт.    /    %d мер."%[12-task.piece.count(1),54-task.slices()],25)
	_timber(Rect2(113,291,1122,211),Color("735133"))
	_linen(Rect2(113,545,1122,224),Color("796557"))
	for j in 2:
		_line(Vector2(117,559+j*8),Vector2(1233,559+j*8),Color("b49771"),3.)
	for i in 12:
		var x := 167.+i*92.
		var at := Vector2(x,655 if task.piece[i] else 380)
		var is_heel := (task.limit & (1<<i))!=0
		var offset := 0.
		if i==_last and not _still:
			offset = (-275. if task.piece[i] else 275.) * smoothstep(0.,.22,_pulse)
		_slice(at+Vector2(0,offset),74,128,is_heel,task.marks[i])
		_slot(i,Rect2(x-43,at.y-78,86,184))
	_text(Vector2(123,824),"МАМЕ",23,_ink)
	_text(Vector2(394,824),"Корочки    %d / 1"%task.crusts(),24)
	_text(Vector2(822,824),"%d / 6 ломт.    ·    %d / 27 мер."%[task.piece.count(1),task.slices()],25)
	_text(Vector2(123,867),"На кусочках с корочкой видны три тёмные полоски.",22,MUTED)


func _diamond(p: Vector2, side: int, joined: bool) -> void:
	var d := Vector2(side*21.,0.)
	var c := WHITE if joined else DARK
	draw_colored_polygon(PackedVector2Array([p+Vector2(0,-17),p+d,p+Vector2(0,17)]),c)
	_line(p+Vector2(0,-17),p+d,Color(WHITE,.7))
	_line(p+Vector2(0,17),p+d,Color(BLACK,.5))


func _roof() -> void:
	_text(Vector2(126,267),"СКАТ КРЫШИ    %d / 2"%(task.scene+1),22,_ink)
	_text(Vector2(948,267),"Сошлось   %d / 8"%task.joints(),25)
	var base := Vector2(214,347)
	var plank := 131
	_box(Rect2(base-Vector2(39,44),Vector2(1000,521)),BLACK)
	for j in 2:
		_timber(Rect2(base+Vector2(-45, -39 if j==0 else 441),Vector2(1006,38)),Color("906941"))
		_timber(Rect2(base+Vector2(-45 if j==0 else 918,0),Vector2(45,441)),Color("a1764a"),true)
		var edge := base+Vector2(j*917,41+51*task.marks[j*7])
		var joined: bool = task.piece[j*6]==j*6
		_diamond(edge,2*j-1,joined)
	for i in 7:
		var x: float = base.x+i*plank
		var id := task.piece[i]
		var target := x
		if _swap>=0 and i in [_last,_swap] and not _still:
			var source := _swap if i==_last else _last
			x += (source-i)*plank*smoothstep(0.,.22,_pulse)
		var r := Rect2(x+2,base.y,plank-4,439)
		_timber(r,Color("d4ad77").darkened((id%3)*.06),true)
		var knot := Vector2(x+70+21*cos(id),427+41*id)
		for j in 7:
			_oval(knot,17-2*j,29-3*j,Color("895c3a") if j%2==0 else Color("a97d4a"),.18)
		for j in 2:
			var near := i+j
			var p := Vector2(x+plank*j,base.y+41+task.marks[id+j]*51)
			var joined := (near==0 and id==0) or (near==7 and id==6) or (near>0 and near<7 and task.piece[near-1]+1==task.piece[near])
			_diamond(p,1-2*j,joined)
			var nail := Vector2(x+plank*.5,base.y+20+j*400)
			draw_circle(nail,6,DARK)
			draw_circle(nail-Vector2.ONE,3,ASH)
		if task.selected==i:
			_box(r.grow(-6),WHITE,5.)
			_box(r,Color(WHITE,.2))
		_slot(i,Rect2(target+2,base.y,plank-4,439))
	_text(Vector2(126,866),"Целый ромб светлеет. " + ("Выбери другую дощечку." if task.selected>=0 else "Отметь дощечку."),24,MUTED)


func _stitch(p: Vector2, d: Vector2, c: Color) -> void:
	_line(p-d+Vector2(0,2),p+d+Vector2(0,2),Color(BLACK,.54),8.)
	_line(p-d,p+d,c,7.)
	_line(p-d-Vector2(0,2),p+d-Vector2(0,2),c.lightened(.23),1.5)


func _cloth() -> void:
	_text(Vector2(295,267),"КАК БЫЛО",22,_ink)
	_text(Vector2(791,267),"КРЕСТИКОВ   %d / %d"%[task.piece.count(1),task.limit],23,_ink)
	_linen(Rect2(127,296,1094,508),Color("bfaa87"))
	for side in 2:
		var sign_x := side*2-1
		var dx := 674+sign_x*499
		for i in 4:
			_line(Vector2(dx+i*sign_x*6,304),Vector2(dx+i*sign_x*6,796),DARK,3.)
		for i in 49:
			var p := Vector2(674+sign_x*(54+60*(i%7)),368+60*floori(i/7.))
			var r := Rect2(p-Vector2(30,30),Vector2(60,60))
			_box(r,Color(DARK,.2),1.)
			for x in [-1,1]:
				for y in [-1,1]:
					draw_circle(p+Vector2(17*x,17*y),3,Color(BLACK,.5))
			var sewn := task.answer[i] if side==0 else task.piece[i]
			if sewn:
				_stitch(p,Vector2(17,17),Color("633625"))
				var progress := 1.-smoothstep(.0,.22,_pulse) if side and i==_last and not _still else 1.
				_stitch(p,Vector2(-17,17)*progress,Color("713a2a"))
			if side:
				_slot(i,r.grow(-1))
	for i in 21:
		var p := Vector2(674,315+i*23)
		_stitch(p,Vector2(1,7),Color("eae2cc"))
	_text(Vector2(128,860),"По обе стороны шва совпало   %d / %d"%[task.good_stitches(),task.limit],25)

func _prop(at: Vector2, id: int, k: float) -> void:
	# Two inks keep a recognizable silhouette against the daylight.
	var deep := Color("181817")
	var hi := Color("827d6e")
	draw_set_transform(at,0.,Vector2(k,k))
	match id:
		0: # cart wheel
			draw_arc(Vector2.ZERO,49,0.,TAU,50,deep,9.,true)
			for i in 12:
				_line(Vector2.ZERO,Vector2(45,0).rotated(i*TAU/12),deep,4.)
			draw_circle(Vector2.ZERO,11,deep)
			draw_circle(Vector2.ZERO,4,hi)
		1: # mug
			draw_arc(Vector2(30,0),27,-2.,2.,32,deep,9.,true)
			_box(Rect2(-45,-31,78,72),deep)
			_oval(Vector2(-6,40),39,6,deep)
			_oval(Vector2(-6,-31),41,7,deep)
			_oval(Vector2(-6,-31),33,3,hi)
			_line(Vector2(-35,-17),Vector2(-35,28),hi,3.)
		2: # ball of rags
			draw_circle(Vector2(0,8),43,deep)
			for i in 4:
				draw_arc(Vector2(-17,5),43+i,5.2,7.56,24,hi,2.,true)
			draw_arc(Vector2(13,-6),39,1.,3.7,30,hi,3.,true)
			_line(Vector2(26,42),Vector2(50,50),deep,3.)
		3: # cap
			_oval(Vector2(-10,6),46,33,deep)
			_oval(Vector2(28,32),34,7,deep,.17)
			_box(Rect2(-51,20,78,17),deep)
			_line(Vector2(-42,23),Vector2(27,23),hi,2.)
			draw_circle(Vector2(-9,-27),6,deep)
		4:
			_box(Rect2(-23,-7,46,57),deep)
			_oval(Vector2(0,-7),23,18,deep)
			_box(Rect2(-9,-47,18,35),deep)
			_box(Rect2(-11,-53,22,9),deep)
			_line(Vector2(-13,-7),Vector2(-13,31),hi,4.)
			_line(Vector2(-4,-38),Vector2(-4,-23),hi,2.)
		5:
			_oval(Vector2(0,2),54,39,deep)
			_box(Rect2(-36,29,72,13),deep)
			_oval(Vector2(0,-32),43,7,deep)
			_box(Rect2(-35,-41,70,20),deep)
			_oval(Vector2(0,-41),40,6,deep)
			_oval(Vector2(0,-41),31,3,hi)
			draw_arc(Vector2(-6,0),34,PI*.93,PI*1.23,16,hi,4.,true)
		6: # spade
			_line(Vector2(-23,32),Vector2(28,-49),deep,9.)
			_line(Vector2(16,-58),Vector2(42,-41),deep,10.)
			draw_colored_polygon(PackedVector2Array([Vector2(-41,1),Vector2(12,31),Vector2(-11,60),Vector2(-52,62),Vector2(-58,32)]),deep)
			_line(Vector2(-17,17),Vector2(-30,39),hi,3.)
		8: # basket
			draw_arc(Vector2.ZERO,43,PI,TAU,28,deep,7.,true)
			draw_colored_polygon(PackedVector2Array([Vector2(-55,-5),Vector2(55,-5),Vector2(36,47),Vector2(-36,47)]),deep)
			for j in 4:
				_line(Vector2(-43+j*4,5+j*11),Vector2(43-j*4,5+j*11),hi,2.)
		9: # pail
			draw_arc(Vector2(0,-14),37,PI,TAU,26,deep,3.,true)
			draw_colored_polygon(PackedVector2Array([Vector2(-38,-21),Vector2(38,-21),Vector2(30,52),Vector2(-30,52)]),deep)
			_line(Vector2(-41,-22),Vector2(41,-22),deep,5.)
			_line(Vector2(-27,-13),Vector2(-19,43),hi,3.)
		7:
			_oval(Vector2(0,-31),20,29,deep)
			_oval(Vector2(-4,-34),12,19,hi)
			_line(Vector2(0,-9),Vector2(0,53),deep,8.)
			_oval(Vector2(0,46),6,12,deep)
	draw_set_transform(Vector2.ZERO)


func _bundle() -> void:
	const ICONS := [5,-1,4,7,-1,-1,-1]
	_linen(Rect2(119,242,740,624),Color("928a7a"))
	var base := Vector2(151,274)
	var grid := 112
	for i in 30:
		var r := Rect2(base+Vector2(Task.coord(i))*grid,Vector2.ONE*grid)
		_box(r,Color(BLACK,.38),2.)
		if task.marks.has(i):
			_slot(Task.CELL+i,r)
		else:
			_box(r,Color(BLACK,.38))
			var c := r.get_center()
			for sign_x in [-1,1]:
				_oval(c+Vector2(sign_x*21,0),33,18,Color("3c3830"),-.64*sign_x)
			_oval(c,22,26,Color("625e53"),.27)
			_text(r.position+Vector2(0,94),"Узел",20,PAPER,112)
	if task.selected>=0 and _cursor>=Task.CELL and _cursor<50 and task.owner(_cursor-Task.CELL)<0:
		var preview := Rect2(base+Vector2(Task.coord(_cursor-Task.CELL))*grid,Vector2(Task.SHAPES[task.selected])*grid)
		if task.fits(_cursor-Task.CELL):
			_box(preview,Color(WHITE,.33))
			_box(preview.grow(-5.),WHITE,3.)
	for i in 7:
		var chosen := task.selected==i
		var cell := task.piece[i]
		var dim: Vector2i = Task.SHAPES[i]
		var btn := Rect2(902,254+i*79,320,68)
		_slot(i,btn)
		_box(btn,Color("645b4f") if chosen else DARK)
		var tone := ASH if cell>=0 else PAPER
		_text(btn.position+Vector2(14,43),Task.THINGS[i],24,tone)
		_text(btn.position+Vector2(230,43),"%d × %d"%[dim.x,dim.y],24,tone)
		if cell<0:
			continue
		var r := Rect2(base+Vector2(Task.coord(cell))*grid,Vector2(dim)*grid).grow(-7)
		var c := r.get_center()
		_box(r,Color(BLACK,.12))
		if ICONS[i]>=0:
			var k := minf(r.size.x/68.,r.size.y/125.)
			_prop(c,ICONS[i],k if i!=0 else 1.65)
		elif i==1:
			_box(r,Color("dcd3b9"))
			_box(r.grow(-12.),ASH,2.)
			_line(r.position+Vector2(15,0),r.position+Vector2(15,r.size.y),ASH,7.)
			_text(r.position+Vector2(0,85),"Т Е Т Р А Д Ь",20,DARK,r.size.x)
			for j in 4:
				_line(r.position+Vector2(42,142+22*j),r.position+Vector2(171,142+22*j),ASH,1.)
		elif i==6:
			_oval(c,157,94,Color("453824"))
			_oval(c,147,87,Color("956e41"))
			for j in 4:
				_oval(c+Vector2(-84+56*j,-4),13,62,Color("d6b989"),-.38)
		else:
			_linen(r,Color("c4b8a0"))
			for j in 6:
				_line(r.position+Vector2(0,12+j*4),r.position+Vector2(r.size.x,12+j*4),ASH,1.5)
			if i==5:
				_text(c-Vector2(r.size.x/2,0),"Соль",21,DARK,r.size.x)
			_line(c-Vector2(r.size.x/2,22),c+Vector2(r.size.x/2,22),DARK,5.)
	_text(Vector2(904,860),"Уложено   %d / 7"%(7-task.piece.count(-1)),24)


func _print_mark(at: Vector2, kind: int, c: Color) -> void:
	# Local toe direction is +X.
	match kind:
		0:
			_oval(at+Vector2(-21,2),15,12,c)
			_oval(at+Vector2(-9,6),17,8,c,-.17)
			_oval(at+Vector2(6,1),16,18,c,-.18)
			for i in 5:
				draw_circle(at+Vector2(28-i*1.8,-14+i*8),5.4-i*.44,c)
		1:
			_box(Rect2(at+Vector2(-38,-16),Vector2(23,32)),c)
			_box(Rect2(at+Vector2(-5,-19),Vector2(25,38)),c)
			_oval(at+Vector2(19,0),19,19,c)
			for i in 4:
				_line(at+Vector2(i*8,-15),at+Vector2(i*8,15),Color("837866"),3.)
		2:
			_oval(at+Vector2(-8,0),13,17,c)
			for i in 4:
				var a := i*PI*.29-1.37
				_oval(at+Vector2(24*cos(a),21*sin(a)),8,5.5,c,a)


func _tracks() -> void:
	_box(ART,Color("918777"))
	for i in 1700:
		var at := ART.position+Vector2(_brush.randf_range(4,1164),_brush.randf_range(4,680))
		_line(at,at+Vector2(_brush.randf_range(-4,4),2),Color(DARK,.2),2.)
	_box(Rect2(90,213,1168,77),DARK)
	for i in 3:
		var c := Vector2(166+i*312,251)
		_print_mark(c,i,PAPER)
		_text(c+Vector2(67,9),["Босиком","Сапог","Лапа"][i],24)
	_text(Vector2(1102,260),"%d / 8"%task.piece.size(),24)
	var base := Vector2(183,352)
	for i in 40:
		var p := base+Vector2(i%8*140,floori(i/8.)*106)
		var r := Rect2(p-Vector2(63,47),Vector2(126,94))
		_slot(i,r)
		var mark := task.piece.find(i)
		if mark>=0:
			_oval(p,51,39,DARK)
			if mark>0:
				var from := base+Vector2((mark-1)*140,floori(task.piece[mark-1]/8.)*106)
				_line(from+(p-from).normalized()*41,p+(from-p).normalized()*41,DARK,5.)
		_print_mark(p,task.marks[i],PAPER if mark>=0 else DARK)
	_text(Vector2(141,869),"Коля" if task.scene==0 else "За канавой",22,DARK)
	_text(Vector2(1025,869),"К канаве   →" if task.scene==0 else "К деревьям   →",22,DARK)


func _forest_item(at: Vector2, id: int) -> void:
	var c := Color("1e1915")
	var mid := Color("897967")
	draw_set_transform(at,0.,Vector2(1.42,1.42))
	match id:
		0:
			_oval(Vector2(0,14),28,39,c)
			_oval(Vector2(0,-16),36,21,c)
			_line(Vector2(0,-28),Vector2(10,-48),c,5.)
			draw_arc(Vector2(0,-37),39,.79,2.38,24,mid,2.,true)
		1:
			_oval(Vector2(0,0),30,51,c,.48)
			_line(Vector2(-10,23),Vector2(-34,58),c,4.)
			_line(Vector2(-20,37),Vector2(19,-40),mid,3.)
			for j in 3:
				_line(Vector2(-12+j*8,23-j*17),Vector2(20+j*4,13-j*16),mid,2.)
		2:
			_oval(Vector2(0,6),30,49,c)
			for j in 5:
				var count := 3 if j in [0,4] else 4
				for i in count:
					var v := Vector2((i-(count-1)*.5)*16,j*16-27)
					_oval(v,10,14,c)
					draw_arc(v,10,.5,2.6,9,mid,2.,true)
			_line(Vector2(0,-37),Vector2(-8,-57),c,5.)
		3:
			_line(Vector2(-38,57),Vector2(35,-52),c,3.)
			for i in 19:
				var v := Vector2(-21+i*3,32-i*4.5)
				var d := sin(i*PI/19)
				_line(v,v+Vector2(-6,-26)*d,c,4.)
				_line(v,v+Vector2(30,-3)*d,c,4.)
		4:
			_oval(Vector2(0,16),17,35,c)
			_oval(Vector2(0,-12),42,25,c)
			draw_arc(Vector2(0,-34),43,1.,2.,25,mid,3.)
			for i in 3:
				draw_circle(Vector2(i*17-19,-23+i*3),3,mid)
		5:
			_line(Vector2(-48,43),Vector2(52,-32),c,8.)
			_line(Vector2(-22,25),Vector2(-29,-26),c,5.)
			_line(Vector2(21,-10),Vector2(33,-47),c,4.)
			_line(Vector2(3,4),Vector2(35,21),c,6.)
		6:
			draw_circle(Vector2.ZERO,43,c)
			draw_arc(Vector2.ZERO,34,0.,TAU,42,mid,3.,true)
			for i in 4:
				draw_circle(Vector2(16,0).rotated(i*PI/2-.23),6,mid)
		7:
			_oval(Vector2(0,-30),23,26,c)
			_oval(Vector2(0,-28),15,16,mid)
			for sign_x in [-1,1]:
				_oval(Vector2(sign_x*28,1),24,8,c,sign_x*.34)
				_oval(Vector2(sign_x*12,43),9,15,c,-sign_x*.13)
				draw_circle(Vector2(sign_x*6,-30),2.7,c)
			draw_colored_polygon(PackedVector2Array([Vector2(-12,-12),Vector2(12,-12),Vector2(35,32),Vector2(-35,32)]),c)
			_line(Vector2(-26,26),Vector2(26,26),mid,2.)
			draw_circle(Vector2(0,8),4,mid)
	draw_set_transform(Vector2.ZERO)


func _light() -> void:
	_box(ART,Color("28241e"))
	var forest := task.in_forest
	var label := "ПОД КОРНЯМИ" if forest else "СКВОЗЬ ТРАВУ"
	_text(Vector2(124,268),(label+"   %d / 3")%mini(Task.ROUNDS,task.scene+1),23,_ink)
	_text(Vector2(967,268),"Вещей   %d / %d"%[task.piece.size(),task.answer.size()],24)
	var slit := Rect2(90,329,1168,239)
	if task.open:
		_box(slit,Color("b8ad96"))
		var sway := .0 if _still else sin(_age*3)*3
		for i in task.answer.size():
			var x := 674+(i-.5*(task.answer.size()-1))*251
			var at := Vector2(x,451+sway)
			_oval(at+Vector2(11,83),94,11,Color(BLACK,.3))
			if forest:
				_forest_item(at,task.answer[i])
			else:
				_prop(at,[0,1,2,3,4,8,6,9][task.answer[i]],1.53)
		for j in 2:
			var edge := slit.position+Vector2(0,j*slit.size.y)
			for i in 36:
				_line(edge,edge+Vector2(1168,0),Color(BLACK,.34-i*.009),2.)
				edge.y += 1-2*j
		_box(Rect2(95,286,1158*task.near,4),PAPER)
		var warning := "Трава распрямляется…" if forest else "Гул всё ближе…"
		_text(Vector2(90,717),warning if task.near>.62 else "Слева направо. Запомни порядок.",27,WHITE,1168)
	else:
		_box(slit,Color("161411"))
		var recall := PackedStringArray()
		for value in task.piece:
			recall.append(task.props[value])
		_text(Vector2(90,450),"   ·   ".join(recall) if not recall.is_empty() else "Что было слева?" if task.seen else "Сначала надо заглянуть.",26,PAPER,1168)
		for i in (8 if task.seen else 0):
			var id := task.marks[i]
			var r := Rect2(120+(i%4)*279,590+floori(i/4.)*83,270,74)
			_button(id,r,task.props[id])
	for j in 2:
		var y := 319 if j==0 else 576
		for i in 177:
			var root := Vector2(_brush.randf_range(140,1208),y)
			var sway := .0 if _still or not task.open else 3.*sin(_age*3+i)
			var tip := root+Vector2(_brush.randf_range(-48,48)+sway,_brush.randf_range(13,49)*(1 if j==0 else -1))
			var tint := Color("24211c").lightened(_brush.randf_range(.0,.053))
			if j==1 or forest:
				_line(root,tip,tint,_brush.randf_range(1.2,5.1))
			if i%2==0:
				_oval(root,21,6,tint,_brush.randf_range(-.57,.57))
	var action := "Пригнуться" if not forest else "Отпустить траву"
	if not task.open:
		action = "Взглянуть ещё раз" if task.seen else ("Раздвинуть траву" if forest else "Выглянуть")
	_button(Task.PEEK,Rect2(400,787,548,70),action)
