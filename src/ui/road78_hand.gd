extends Control
## A tabletop shown over a paused world. The owner manages input mode,
## progression and freeing this panel, including cancellation.
signal solved
signal cancelled

const Task := preload("res://src/ui/road78_hand_task.gd")
const Sound := preload("res://src/ui/road78_hand_sound.gd")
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
var _tray := {}
var _distance := 0.
var _listening := false
var _timer := 0.
var _taps := 0
var _group := 0
var _echo := 0
var _train := AudioStreamPlayer.new()
var _pulse := 0.0
var _finish := -1.0
var _end := false
var _pad := false
var _tilt := Vector2.ZERO
var _still := false
var _words: Array[Control] = []
var _brush := RandomNumberGenerator.new()
var _sound := AudioStreamPlayer.new()


func build(kind: String, seed_value: int) -> void:
	assert(kind in Task.INFO)
	process_mode = Node.PROCESS_MODE_ALWAYS
	size = Vector2(1920,1080)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_seed = seed_value
	_still = GameState.flag("reduce_motion")
	_ink = Color("d4ded8") if kind in ["planks","voices","water"] else Color("edca8e")
	if not _sound.is_inside_tree():
		add_child(_sound)
		add_child(_train)
	_sound.stop()
	_train.stop()
	match kind:
		"letter","bundle": _sound.stream = Sfx.stream_for("hay_rustle")
		"planks": _sound.stream = Sfx.stream_for("step_player_board")
		"voices":
			_train.stream = Sound.get_tone("train")
			_train.volume_linear = GameState.world_volume()*.18
			_sound.stream = Sound.get_tone(kind)
		_: _sound.stream = Sound.get_tone(kind)
	_sound.volume_linear = GameState.world_volume()*(.43 if kind=="voices" else .23)
	_sound.pitch_scale = 1.
	_hint = -1
	_finish = -1.
	_pulse = 0.
	_end = false
	_listening = false
	_distance = 0.
	_group = 0
	_echo = 0
	_timer = 0.
	task = Task.new()
	task.build(kind,seed_value)
	_cursor = _first()
	_slots.clear()
	_tray.clear()
	_set_ink()
	queue_redraw()


func _first() -> int:
	match task.kind:
		"water": return 2
		"voices": return Task.PLAY
		"supper": return Task.SECOND_ROW if task.cooked else task.marks.find(0)
	return 0


func press(id: int) -> void:
	if not task or _end or task.done:
		return
	if id==BACK:
		_sound.stop()
		_train.stop()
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
		var stage := task.scene
		var cooked := task.cooked
		task.move(id)
		if stage!=task.scene or cooked!=task.cooked:
			_cursor = _first()
		if task.kind=="voices":
			_group = 0
			_taps = 0
			_echo = 0
			_listening = id==Task.PLAY
			if _listening:
				_train.play()
				_timer = .35
			else:
				_train.stop()
				_echo = id+1 if id<3 else 0
				_timer = 0.
		elif _sound.stream:
			_sound.pitch_scale = 1.24 if task.kind=="letter" else .95+.035*(id%4)
			_sound.play()
		if task.done:
			_finish = .92
		_pulse = .22
	queue_redraw()


func _tap(delta: float) -> void:
	_timer -= delta
	if _timer>0.:
		return
	if _listening:
		if _taps==task.answer[_group]:
			_group += 1
			_taps = 0
			if _group==task.answer.size():
				_train.stop()
				_listening = false
				task.note = "Теперь повторю по памяти."
				if _cursor==Task.PLAY and _hint<0:
					_cursor = 0
				queue_redraw()
				return
		_taps += 1
		_timer = .19 if _taps<task.answer[_group] else .68
		_sound.pitch_scale = .93
	else:
		_echo -= 1
		_timer = .17
		_sound.pitch_scale = 1.11
	_sound.play()
	queue_redraw()


func _process(delta: float) -> void:
	if not task or _end:
		return
	if _listening or _echo>0:
		_tap(delta)
		if _listening and not _still:
			_distance = fmod(_distance+delta*205.,1136.)
			queue_redraw()
	if _pulse>0.:
		_pulse = maxf(0.,_pulse-delta)
		queue_redraw()
	if _finish>=0.:
		_finish -= delta
		if _finish<=0.:
			_sound.stop()
			_train.stop()
			_end = true
			solved.emit()
			return
		queue_redraw()


func _advice() -> String:
	if task.kind=="supper" and task.cooked:
		return "Нажми на миску, чтобы положить ложку. Сначала накрой детям, затем взрослым."
	return task.info[3]


func _pick(p: Vector2) -> int:
	for key in _tray:
		if _tray[key].has_point(p):
			return key
	for key in _slots:
		if _slots[key].has_point(p):
			return key
	return -1


func _navigate(dir: Vector2) -> void:
	if _slots.is_empty():
		return
	if not _slots.has(_cursor):
		_cursor = _slots.keys()[0]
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
	var key: int = (e.physical_keycode if e.physical_keycode else e.keycode) if e is InputEventKey else KEY_NONE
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
	elif key==KEY_TAB or pad in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
		var step := -1 if (e is InputEventKey and e.shift_pressed) or pad==JOY_BUTTON_LEFT_SHOULDER else 1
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
	_tray.clear()
	_box(Rect2(-2500,-1500,6920,4080),Color(.035,.032,.029,.958))
	_text(Vector2(90,82),"Б Р Я Н Щ И Н А     /     К О Л Я",21,_ink)
	_text(Vector2(88,162),task.info[0],54,WHITE)
	_para(Vector2(888,104),"«"+str(task.info[1])+"»",27,930,MUTED)
	_line(Vector2(90,184),Vector2(1830,184),ASH)
	_box(ART,DARK)
	if task.kind not in ["voices","water"]:
		for i in 6:
			_timber(Rect2(90,213+114*i,1168,113),Color("39322b").lightened(.011*(i%3)))
	match task.kind:
		"bundle": _bundles()
		"letter": _letter()
		"keys": _keys()
		"planks": _planks()
		"voices": _voices()
		"supper": _supper()
		"water": _water()
	_box(ART,Color(BLACK,.72),5.)
	_text(Vector2(1320,256),"К А К   С Д Е Л А Т Ь",21,_ink)
	_para(Vector2(1320,314),task.info[2],27,510)
	_para(Vector2(1320,520),_advice(),25,510,MUTED)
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


func _area(id: int, r: Rect2) -> void:
	_slot(id,r)
	if task.selected==id:
		_box(r.grow(-6),Color("edbf75"),4.)
		_box(r.grow(-9),Color("efc575",.13))


# Clip a single line at actual tear positions. This preserves connections
# in the handwriting even when a fragment contains only half a letter.
func _set_ink() -> void:
	for panel in _words:
		panel.queue_free()
	_words.clear()
	if task.kind!="letter":
		return
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Segoe Script","Monotype Corsiva","Georgia","DejaVu Serif"])
	var lines := ["Мы у тётки.", "Ждём вас", "у старой груши."]
	for i in 9:
		var panel := Control.new()
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.size = Vector2(324,116)
		panel.clip_contents = true
		panel.pivot_offset = panel.size*.5
		var row := floori(i/3.)
		var s: String = lines[row]
		var points := 111
		while font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x>922. and points>53:
			points -= 2
		var label := Label.new()
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_override("font",font)
		label.add_theme_font_size_override("font_size",points)
		label.add_theme_color_override("font_color",Color("333543"))
		label.text = s
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.size = Vector2(972,224)
		label.position = Vector2(-(i%3)*324,-54)
		panel.add_child(label)
		add_child(panel)
		_words.append(panel)


func _letter() -> void:
	_text(Vector2(133,262),"ЗАПИСКА",22,_ink)
	_text(Vector2(870,262),"На месте    %d / 9"%task.aligned(),24,PAPER,350)
	for i in 9:
		var page := task.piece[i]
		var gap := Vector2.ZERO if task.done else Vector2(13,16)
		var offset := Vector2(i%3-1,floori(i/3.)-1)*(Vector2(324,177)+gap)
		var r := Rect2(Vector2(506,485)+offset,Vector2(324,177))
		var pos := r.get_center()
		var turn := PI if task.marks[i] else 0.
		draw_set_transform(pos,turn)
		_fragment(page)
		draw_set_transform(Vector2.ZERO)
		_words[page].position = pos-_words[page].size*.5
		_words[page].rotation = turn
		_area(i,r.grow(3))


func _fragment(page: int) -> void:
	_brush.seed = 83+page
	var paper := Color("d1bd96")
	var shadow := Color("4e3327")
	var col := page%3
	var row := floori(page/3.)
	var edge := PackedVector2Array()
	for i in 4:
		var a: Vector2 = [Vector2(-162,-88),Vector2(162,-88),Vector2(162,88),Vector2(-162,88)][i]
		var b: Vector2 = Vector2(-a.x,a.y) if i%2==0 else Vector2(a.x,-a.y)
		var worn: bool = [row==0,col==2,row==2,col==0][i]
		for k in 27:
			var p := a.lerp(b,k/27.)
			var wave := _brush.randf_range(.0,.04)
			if worn:
				wave += .07+.06*sin(k*.45)
			edge.append(p*(1.-wave))
	draw_colored_polygon(edge,shadow)
	draw_polyline(edge,Color("1c1814"),7.,true)
	var shape := edge.duplicate()
	for i in shape.size():
		shape[i] *= .982
	draw_colored_polygon(shape,paper)
	for i in 120:
		var q := Vector2(_brush.randf_range(-137.,137.),_brush.randf_range(-72.,72.))
		_line(q,q+Vector2(_brush.randf_range(1.,10.),.3),Color(shadow,.13),.8)
	for y in 3:
		var level := -75.+y*57.+row*6.
		_line(Vector2(-152,level),Vector2(151,level),Color("5e6579",.55),1.5)
	if col==0:
		_line(Vector2(-125,-78),Vector2(-125,78),Color("a3503f",.56),2.)
	# Scorched corners and a stain spanning the two tears.
	for i in 36:
		var p := edge[_brush.randi_range(0,edge.size()-1)]
		if (col==0 and p.x< -120.) or (row==0 and p.y< -64.) or (row==2 and p.y>57.) or (col==2 and p.x>117.):
			for step in 3:
				_oval(p*(1.+step*.022),14.-step*4.,9.-2.*step,Color(shadow.darkened(.32*step),.4),p.angle())
	for j in 2:
		var stain := Vector2(129,62) if j==0 else Vector2(508,235)
		var origin := stain-Vector2(col*324,row*177)
		for i in 118:
			var dot := origin+Vector2.from_angle(TAU*i/118.)*(74.+_brush.randf_range(-2.,2.))
			if absf(dot.x)<155. and absf(dot.y)<79.:
				draw_circle(dot,_brush.randf_range(2.,6.),Color(shadow,.16))


func _ripples(r: Rect2) -> void:
	_box(r,Color("222d30"))
	for i in 360:
		var p := r.position+Vector2(_brush.randf_range(4.,r.size.x-111.),_brush.randf_range(6.,r.size.y-6.))
		var shade := Color("919988",.17) if i%3 else Color("091113",.66)
		var length := _brush.randf_range(9.,107.)
		_line(p,p+Vector2(length,_brush.randf_range(-2.5,2.5)),shade,_brush.randf_range(1.,3.))
	for i in 28:
		var p := r.position+Vector2(_brush.randf_range(24.,r.size.x-24.),r.size.y-4.)
		var end := p+Vector2(_brush.randf_range(-21.,21.),_brush.randf_range(-89.,-15.))
		_line(p,end,Color("4d5041"),2.)
		if i%3==2:
			_oval(end,2.8,12.,Color("675946"),p.angle_to_point(end)+PI*.5)


func _planks() -> void:
	_text(Vector2(128,259),"ГАТЬ     %d / 3"%(task.scene+1),22,_ink)
	_text(Vector2(740,259),"НА БЕРЕГУ",22,_ink)
	_text(Vector2(980,259),"Уложено   %d / 4"%(4-task.matched.count(-1)),22,PAPER)
	_ripples(Rect2(110,281,583,597))
	for i in 4:
		var at := Vector2(402.,352.+145.*i)
		var code := task.answer[i]
		var fixed := task.matched[i]>=0
		_board(at,code,true,fixed)
		if not fixed:
			_slot(Task.SECOND_ROW+i,Rect2(at-Vector2(267,56),Vector2(534,112)))
	for i in 6:
		if i in task.matched:
			continue
		var at := Vector2(974.,333.+97.*i)
		_board(at,task.piece[i],false,true)
		_area(i,Rect2(at-Vector2(243,44),Vector2(486,88)))


func _board(p: Vector2, code: int, support: bool, laid: bool) -> void:
	var spans := (code%32)>>2
	var half := 39.*spans
	var base := Color("b4875a")
	var taken := Color("6c513b")
	var measure := Vector2(half,32)
	if laid:
		_timber(Rect2(p-measure+Vector2(0,7),measure*2.),Color("493122"))
		_timber(Rect2(p-measure,measure*2.),base)
		for j in 4:
			_oval(p+Vector2(half*.44,7),19.-j*4.,10.-j*2.,taken if j%2==0 else base,-.12)
	for j in 2:
		var d := 1.-2*j
		var edge := p-Vector2(d*half,0)
		if support:
			var start := edge.x if j==1 else p.x-278
			_timber(Rect2(start,p.y-45.,278.-half,90.),taken)
			draw_circle(edge-Vector2(46*d,0),6.,Color("342820"))
			draw_circle(edge-Vector2(45*d,0),2.,Color("a59476"))
		var notch := (code & (1<<j))!=0
		if notch:
			var wedge := PackedVector2Array([edge+Vector2(-d,-24.),edge+Vector2(d*28,0),edge+Vector2(-d,24.)])
			draw_colored_polygon(wedge,taken if support else Color("332b25"))
			draw_polyline(wedge,Color("d7bd90"),2.8,true)
		else:
			_line(edge-Vector2(0,31),edge+Vector2(0,31),Color("d7bd90"),2.8)
	for i in spans:
		var q := p+Vector2(39.*(2*i+1-spans),0)
		_line(q-Vector2(1,10),q+Vector2(1,10),Color("38271d") if laid else WHITE,3.8)
	if code>=32:
		draw_polyline(PackedVector2Array([p+Vector2(-51,-32),p+Vector2(-9,-15),p+Vector2(-43,-2),p+Vector2(8,21),p+Vector2(-18,34)]),BLACK,6.,true)


func _keys() -> void:
	_text(Vector2(130,264),"СВЯЗКА    %d / 2"%(task.scene+1),22,_ink)
	_text(Vector2(951,264),"Подобрано    %d / 6"%(6-task.matched.count(-1)),22,PAPER)
	_linen(Rect2(109,288,1128,264),Color("52483c"))
	_text(Vector2(130,591),"ЗАМКИ",22,_ink)
	for i in 6:
		var x := 204.+i*187.
		var key := Vector2(x,367.)
		var lock := Vector2(x,686.)
		_timber(Rect2(x-90,610,180,260),Color("704e37"),true)
		_timber(Rect2(x-87,774,174,65),Color("8c6548"))
		if i not in task.matched:
			_lock(key,task.piece[i],true)
			_area(i,Rect2(x-86.,302,172,236))
		if task.matched[i]>=0:
			_lock(lock,task.answer[i],false)
			_line(lock+Vector2(-37,115),lock+Vector2(-15,138),WHITE,6.)
			_line(lock+Vector2(-15,138),lock+Vector2(47,77),WHITE,6.)
		else:
			_lock(lock,task.answer[i],false)
			_slot(Task.SECOND_ROW+i,Rect2(x-86.,614,172,250))


func _lock(p: Vector2, code: int, key: bool) -> void:
	var iron := Color("77736c")
	var shine := Color("b6af9f")
	var ink := Color("24211d")
	if key:
		_box(Rect2(p+Vector2(-10,44),Vector2(19,110)),ink)
		_box(Rect2(p+Vector2(-6,44),Vector2(13,108)),iron)
		_line(p+Vector2(-4,46),p+Vector2(-4,147),shine,3.)
		for j in 3:
			var r := Rect2(p+Vector2(2,116+14*j),Vector2(20+15*(j%2),10))
			_box(r,iron)
			_line(r.position,r.position+Vector2(r.size.x,0),shine)
	else:
		var r := Rect2(p+Vector2(-63,49),Vector2(126,111))
		_box(r.grow(4),ink)
		_box(r,iron.darkened(.49))
		_box(r.grow(-6),iron,2.)
		var hole := p+Vector2(0,91)
		draw_circle(hole,14.,BLACK)
		draw_colored_polygon(PackedVector2Array([hole,hole+Vector2(-12,44),hole+Vector2(12,44)]),BLACK)
		for dir in [-1,1]:
			draw_circle(hole+Vector2(44*dir,16),5.,iron)
			draw_circle(hole+Vector2(43*dir,15),2.,shine)
	draw_circle(p,60.,ink)
	draw_circle(p,56.,iron)
	draw_circle(p,43.,ink)
	draw_circle(p,36.,Color("cfad73"))
	for i in 18:
		var start := _brush.randf()*TAU
		draw_arc(p,_brush.randf_range(45.,55.),start,start+.23,6,Color(ink,.44),2.,true)
	var angle := PI*.5*(code%4)
	draw_arc(p,50.,angle-.49,angle+.49,24,WHITE,11.,true)
	draw_arc(p,57.,angle-.45,angle+.45,24,Color("ffda90"),3.,true)
	var shape := code>>2
	if shape==0:
		draw_circle(p,22.,ink,false,4.,true)
	elif shape==1:
		_box(Rect2(p-Vector2(18,18),Vector2(36,36)),ink,4.)
	elif shape==2:
		draw_polyline(PackedVector2Array([p+Vector2(0,-24),p+Vector2(22,15),p+Vector2(-22,15),p+Vector2(0,-24)]),ink,4.,true)
	elif shape==3:
		for i in 4:
			var d := Vector2.from_angle(i*PI*.5)*24.
			_line(p,p+d,ink,5.)
	else:
		for i in 5:
			var a := Vector2.from_angle(i*TAU/5.-PI*.5)*23.
			var b := a.rotated(TAU*2./5.)
			_line(p+a,p+b,ink,4.)


func _brace(a: Vector2, b: Vector2, c: Color, width: float) -> void:
	if a.x>1250. or b.x<98.:
		return
	if a.x<98.:
		a = a.lerp(b,(98.-a.x)/(b.x-a.x))
	if b.x>1250.:
		b = a.lerp(b,(1250.-a.x)/(b.x-a.x))
	_line(a,b,c,width)


func _voices() -> void:
	var dark := Color("161919")
	for y in 66:
		_box(Rect2(94,217+y*4,1160,4),Color("273038").lerp(Color("918879"),y/65.))
	draw_circle(Vector2(1028,275),32.,Color("f8eacc",.73))
	for layer in 2:
		for i in 112:
			var x := _brush.randf_range(132,1214)
			var top := Vector2(x,_brush.randf_range(254,386)+21*layer)
			var tint := Color("243032",.38+.28*layer)
			for n in 3:
				var y := top+Vector2(0,n*29)
				draw_colored_polygon(PackedVector2Array([y+Vector2(-22-n*6,82),y,y+Vector2(22+n*6,82)]),tint)
	var frame := Rect2(96,242,1156,228)
	for i in range(-1,5):
		var x := 113.+i*284.+fmod(_distance,284.)
		if x>1267. or x< -184.:
			continue
		var wagon := i-floori(_distance/284.)
		var y := 346.+posmod(wagon,2)*7.
		var r := Rect2(x,y,266,91)
		_box(r.intersection(frame),dark)
		for j in 21:
			_brace(Vector2(x+12+j*12,y+5),Vector2(x+12+j*12,y+84),Color("2b2c28"),2.)
		for j in [8,134]:
			var p := Vector2(x+j,y+6)
			_box(Rect2(p,Vector2(119,75)).intersection(frame),Color("333331"),4.)
			_brace(p+Vector2(0,74),p+Vector2(119,0),Color("333331"),6.)
		for j in [32,68,194,230]:
			if x+j>112. and x+j<1236.:
				draw_circle(Vector2(x+j,450),18.,dark)
				draw_circle(Vector2(x+j,450),9.,Color("48453e"),false,2.)
		_box(Rect2(x-8,y-5,282,10).intersection(frame),dark)
		_box(Rect2(x-13,434,289,11).intersection(frame),dark)
	_line(Vector2(94,468),Vector2(1254,468),BLACK,10.)
	for i in 3:
		var p := Vector2(226+i*433,261)
		_line(p,p+Vector2(-4,207),BLACK,9.)
		_line(p-Vector2(33,0),p+Vector2(33,0),BLACK,5.)
		for j in [-26,26]:
			_line(p+Vector2(j,-9),p+Vector2(j,4),BLACK,6.)
			if i==2:
				continue
			var wire := PackedVector2Array()
			for k in 31:
				wire.append(p+Vector2(j+k*433./30.,-6.+25.*sin(PI*k/30.)))
			draw_polyline(wire,BLACK,2.,true)
	_box(Rect2(95,476,1158,417),Color("1c201f"))
	_text(Vector2(134,531),"ОТВЕТ   %d / 3"%(task.scene+1),22,_ink)
	_text(Vector2(598,531),"Слушаю…" if _listening else "Запомнил    %d / %d"%[task.matched.size(),task.answer.size()],23,PAPER,626)
	var n := task.answer.size()
	for i in n:
		var center := Vector2(674.+(i-(n-1)*.5)*177.,614)
		var passed := i<task.matched.size()
		var on := _listening and _group==i
		var dots := 0
		if passed or i<_group:
			dots = task.answer[i]
		if on:
			dots = _taps
		var r := Rect2(center-Vector2(77,47),Vector2(154,94))
		_box(r,Color("545349") if on else Color("2e3330"))
		_box(r,WHITE if passed or on else ASH,3.)
		if dots>0:
			_dots(center,dots)
		else:
			_text(center-Vector2(60,-8),str(i+1),24,MUTED,120)
	_button(Task.PLAY,Rect2(141,726,296,121),"Слушать ещё" if task.heard else "Слушать")
	for i in 3:
		var r := Rect2(475+i*253,726,223,121)
		_timber(r,Color("66513e"))
		_dots(r.get_center()-Vector2(0,17),i+1)
		_text(r.position+Vector2(0,99),["Один удар","Два удара","Три удара"][i],23,WHITE,223)
		_slot(i,r)


func _dots(at: Vector2, n: int) -> void:
	for i in n:
		var p := at+Vector2((i-(n-1)*.5)*39.,0.)
		draw_circle(p,16.,Color("d3ab76"),false,2.,true)
		draw_circle(p,11.,WHITE)


func _supper() -> void:
	_text(Vector2(126,264),"ВАРКА     %d / 3"%(task.scene+1),22,_ink)
	if not task.cooked:
		_text(Vector2(756,264),"В кастрюле   %d / 6 ложек"%task.load_size(),23,PAPER,430)
		_linen(Rect2(128,292,565,555),Color("7e6956"))
		for i in 12:
			var p := Vector2(205.+(i%4)*136.,384.+174.*floori(i/4.))
			if task.marks[i]==2:
				continue
			if task.marks[i]==1:
				_oval(p,46,33,Color(BLACK,.6))
				_text(p-Vector2(48,-8),"−"+str(task.piece[i]),25,WHITE,96)
			else:
				_spud(p,task.piece[i],i)
			_slot(i,Rect2(p-Vector2(61,74),Vector2(122,148)))
		var center := Vector2(975,477)
		_pot(center,1.)
		var placed := 0
		for i in 12:
			if task.marks[i]!=1:
				continue
			var p := center+Vector2(104.*((placed%3)-1),-41.+80.*floori(placed/3.))
			_spud(p,task.piece[i],i)
			_tray[i] = Rect2(p-Vector2(50,39),Vector2(100,78))
			if i==_cursor:
				_box(_tray[i],WHITE,2.)
			placed += 1
		_button(Task.POT,Rect2(780,737,392,91),"Сварить и растолочь")
	else:
		_text(Vector2(772,264),"Осталось    %d / 6 ложек"%task.spoonfuls(),23,PAPER,423)
		var center := Vector2(677.,407.)
		_pot(center,.89)
		if task.spoonfuls()>0:
			_oval(center,139.,77.,Color("997445"))
			_oval(center-Vector2(0,3),132.,72.,Color("cca96d"))
			for j in 160:
				var p := Vector2.from_angle(_brush.randf()*TAU)*_brush.randf_range(0,112)
				_oval(center+p*Vector2(1.,.53),_brush.randf_range(1.,6.),3.,Color(WHITE,.17))
		_line(center+Vector2(44,25),center+Vector2(286,-87),Color("5c3f2a"),22.)
		_line(center+Vector2(44,21),center+Vector2(286,-91),Color("a47143"),13.)
		_oval(center+Vector2(33,27),56,26,Color("684426"),-.4)
		_oval(center+Vector2(33,21),52,23,Color("99673d"),-.4)
		for i in 3:
			var p := Vector2(305.+i*368.,711.)
			_text(p-Vector2(157,97),["Младшему","Старшему","Взрослым"][task.answer[i]-1],25,PAPER,314)
			_oval(p+Vector2(0,19),131,67,BLACK)
			_oval(p+Vector2(0,11),131,67,Color("856648"))
			_oval(p,131,67,Color("b79464"))
			_oval(p,114,54,Color("68492e"))
			_oval(p+Vector2(0,7),98,43,Color("775635"))
			for j in task.bowls[i]:
				var q := p+Vector2((j-(task.bowls[i]-1)*.5)*45.,0.)
				_oval(q,34,28,Color("d8bc81"),.2*j)
				_oval(q-Vector2(0,7),28,16,Color("eed4a1"),-.24*j)
			_text(p+Vector2(-157,124),"%d / %d"%[task.bowls[i],task.answer[i]],28,_ink,314)
			_slot(Task.SECOND_ROW+i,Rect2(p-Vector2(157,132),Vector2(314,275)))


func _pot(p: Vector2, scale_factor: float) -> void:
	draw_set_transform(p,0.,Vector2.ONE*scale_factor)
	_oval(Vector2(0,68),211,117,Color(BLACK,.71))
	for side in [-1,1]:
		_oval(Vector2(side*192,-15),55,33,BLACK)
		_oval(Vector2(side*192,-18),52,32,Color("55554e"))
		_oval(Vector2(side*192,-16),34,18,Color("241f1c"))
	for j in 12:
		_oval(Vector2(0,55-j*5),169+j*2,111,Color("262826").lightened(.014*j))
	_oval(Vector2.ZERO,194,116,Color("9f9c89"))
	_oval(Vector2.ZERO,184,107,Color("232321"))
	_oval(Vector2(0,9),163,92,Color("3d3d33"))
	draw_set_transform(Vector2.ZERO)


func _spud(p: Vector2, measures: int, id: int) -> void:
	_brush.seed = 479+id
	var angle := _brush.randf_range(-.72,.72)
	var width := 31.+7.*measures
	var shade := Color("9d6b37")
	_oval(p+Vector2(0,9),width,29.+measures*3,Color(BLACK,.62),angle)
	_oval(p+Vector2(0,4),width,29.+measures*3,shade,angle)
	_oval(p,width,27.+measures*3,Color("c6985d"),angle)
	_oval(p-Vector2(4,6),width*.81,20.,Color("d5aa6e"),angle)
	for i in 21:
		var q := p+Vector2(_brush.randf_range(-width*.81,width*.81),_brush.randf_range(-15.,15.)).rotated(angle)
		_oval(q,2.5,1.8,shade,angle)
	draw_circle(p,18.,Color("d8ae73"))
	_text(p+Vector2(-35,9),str(measures),27,BLACK,70)


func _water() -> void:
	_ripples(Rect2(94,217,1160,676))
	_box(Rect2(98,224,1151,72),Color(BLACK,.81))
	_text(Vector2(127,268),"ПОХОД    %d / 2"%(task.scene+1),22,_ink)
	_text(Vector2(524,268),"В один сосуд     ·     %d %s"%[task.target,"кружки" if task.target==4 else "кружек"],25,PAPER,714)
	_rocks()
	for i in 2:
		var p := Vector2(782.+i*282.,658.)
		var capacity := task.capacity[i]
		var amount := task.water[i]
		_timber(Rect2(p+Vector2(-133,46),Vector2(266,37)),Color("584637"))
		_oval(p+Vector2(0,33),110.,28.,Color(BLACK,.57))
		_vessel(p,capacity,amount)
		_box(Rect2(p.x-126,759,252,79),Color(BLACK,.73))
		_text(Vector2(p.x-125,810),"%d / %d"%[amount,capacity],33,WHITE,250)
		_area(i,Rect2(p.x-134,323,268,530))


func _vessel(p: Vector2, slots: int, amount: int) -> void:
	var height := slots*31.
	var lip := p-Vector2(0,height)
	var metal := Color("75736b")
	_oval(p,94.,33.,metal.darkened(.43))
	_box(Rect2(lip-Vector2(94,0),Vector2(188,height)),metal)
	for j in range(0,182,4):
		var tone := Color(WHITE,.11*sin(j*.02)+.08) if j<98 else Color(BLACK,.0033*(j-95))
		_line(lip+Vector2(j-91,0),p+Vector2(j-91,13.),tone,4.)
	_oval(lip,100.,31.,Color("b7b3a3"))
	_oval(lip,92.,26.,Color("35352e"))
	if amount>0:
		var level := p-Vector2(0,amount*31.)
		_oval(p,86.,23.,Color("345762"))
		_box(Rect2(level-Vector2(86,0),Vector2(172,amount*31)),Color("345762"))
		_oval(level,86.,22.,Color("85afbb"))
		_oval(level-Vector2(2,3),75.,19.,Color("648892"))
		_oval(level-Vector2(15,6),44.,2.,Color("adccd0"))
	for j in slots+1:
		var q := p+Vector2(-95,14-j*31.)
		_line(q,q+Vector2(23.,4.),WHITE,3.2)
	_oval(p+Vector2(89,-height*.63),11,11,Color("36332a"))
	draw_arc(p+Vector2(0,-height*.68),99,.09,PI-.09,39,Color("252721"),9.,true)
	draw_arc(p+Vector2(0,-height*.68),99,.09,PI-.09,39,Color("aba593"),3.,true)


func _rocks() -> void:
	for i in 53:
		var p := Vector2(_brush.randf_range(186.,528.),_brush.randf_range(352.,516.))
		var r := _brush.randf_range(22.,58.)
		_oval(p,r,r*.6,Color("252827"))
		_oval(p-Vector2(0,6),r,r*.52,Color("535149"))
		_oval(p-Vector2(2,14),r*.85,r*.31,Color("6a6b60"))
	_timber(Rect2(207,376,174,49),Color("66503c"))
	_oval(Vector2(379.,400.),11.,24.,Color("ac8961"))
	_oval(Vector2(379.,400.),8.,18.,BLACK)
	for i in 14:
		var shade := Color("b8d2d0",_brush.randf_range(.39,.88))
		var prev := Vector2(380,389+i)
		for j in 12:
			var next := Vector2(386.+j*6.+i*.5,389.+i+j*j*1.14)
			_line(prev,next,shade,1.6)
			prev = next
	for i in 4:
		var p := Vector2(460,539)
		_oval(p,75.-i*13.,18.-i*3.7,Color("9db7b7") if i%2==0 else Color("375052"))
	_box(Rect2(141,568,421,60),Color(BLACK,.83))
	_text(Vector2(141,608),"Родник    ·    набрать",24,WHITE,421)
	_area(2,Rect2(125,323,471,317))
	for i in 6:
		var q := Vector2(358.,729.)
		_oval(q,155.-i*23.,29.-i*4.,Color("738984") if i%2==0 else Color("283438"))
	_box(Rect2(141,776,421,61),Color(BLACK,.83))
	_text(Vector2(141,815),"В ручей    ·    вылить",24,WHITE,421)
	_area(3,Rect2(125,665,471,188))


func _bundles() -> void:
	_text(Vector2(127,266),"РЯД    %d / 3"%(task.scene+1),23,_ink)
	_text(Vector2(954,266),"Собрано    %d / 12"%task.matched.size(),23)
	for i in 4:
		var x := 123.+i*279.
		var r := Rect2(x,296,265,312)
		var id := task.piece[i]
		if not task.marks[i]:
			_box(r,Color("292726"))
			_pack_icon(Vector2(x+132,376),id)
			_text(Vector2(x,480),Task.PACK[id][0],25,_ink,265)
			_para(Vector2(x+18,520),Task.PACK[id][1],21,230,PAPER)
			_area(i,r)
		else:
			_text(Vector2(x,462),"Уложено",23,MUTED,265)
		var cloth := Rect2(x,635,265,226)
		var tint: Color = [Color("774d3c"),Color("475561"),Color("67504c"),Color("57583f")][i]
		_linen(cloth,tint)
		_line(Vector2(x+16,701),Vector2(x+248,701),Color(PAPER,.49))
		_text(Vector2(x,682),Task.PACK_NAMES[i],29,WHITE,265)
		var k := 0
		for packed in task.matched:
			if packed%4==i:
				_text(Vector2(x,739.+42.*k),Task.PACK[packed][0],23,PAPER,265)
				k += 1
		_slot(Task.SECOND_ROW+i,cloth)


func _pack_icon(p: Vector2, id: int) -> void:
	var wood := Color("ae8357")
	var cloth := Color("a48f72")
	var wool := Color("6f7e83")
	var blue := Color("3b4953")
	var red := Color("a34b38")
	var ochre := Color("c5a162")
	_oval(p+Vector2(0,45),83.,13.,Color(BLACK,.75))
	match id:
		0:
			_oval(p,49.,45.,red)
			for i in 12:
				draw_arc(p,19+i*2,-2.+i*.4,2.+i*.4,24,red.lightened(.2*(i%3)),2.,true)
			draw_polyline(PackedVector2Array([p,p+Vector2(52,36),p+Vector2(81,6),p+Vector2(100,27)]),red,4.,true)
		1:
			_oval(p,61.,43.,wool)
			_linen(Rect2(p+Vector2(-67,6),Vector2(134,32)),blue)
			_oval(p-Vector2(0,45),13,12,cloth)
		2:
			_oval(p-Vector2(0,27),26.,26.,wood)
			_oval(p-Vector2(0,42),26.,14.,Color("714c30"))
			for d in [-1,1]:
				draw_circle(p+Vector2(9*d,-25),3.,BLACK)
				_oval(p+Vector2(32*d,9),25.,7.,wood,d*.42)
			draw_colored_polygon(PackedVector2Array([p-Vector2(11,5),p+Vector2(11,-5),p+Vector2(44,46),p+Vector2(-44,46)]),red)
			_line(p+Vector2(-32,33),p+Vector2(32,33),ochre,4.)
		3:
			draw_set_transform(p,-.45)
			draw_colored_polygon(PackedVector2Array([Vector2(-96,0),Vector2(-57,-11),Vector2(-57,11)]),wood)
			_box(Rect2(-62,-11,146,22),red)
			_line(Vector2(-95,0),Vector2(-83,0),BLACK,6.)
			_line(Vector2(-59,-6),Vector2(79,-6),ochre,3.)
			draw_set_transform(Vector2.ZERO)
		4:
			_oval(p+Vector2(0,8),62.,42.,cloth)
			_oval(p-Vector2(0,22),53.,19.,Color("644a33"))
			for i in 104:
				var dot := Vector2.from_angle(_brush.randf()*TAU)*_brush.randf_range(0.,46.)
				_oval(p-Vector2(0,22)+dot*Vector2(1.,.28),3.,2.,ochre.lightened(.18*(i%3)))
		5,9:
			for j in (1 if id==5 else 2):
				var q := p+Vector2(-15+50*j,0)
				_oval(q,29.,43.,wool)
				_oval(q+Vector2(28,8),14.,28.,wool,.6)
				var top := 26 if id==5 else -44
				_linen(Rect2(q+Vector2(-28,top),Vector2(56,23)),blue)
		8:
			_oval(p+Vector2(0,16),64.,34.,red)
			for j in 5:
				var a := p+Vector2(-30+15*j,5)
				var b := a+Vector2(-16+8*j,-47)
				_line(a,b,WHITE)
				draw_circle(b,4.,ochre)
		12,15:
			for j in (1 if id==12 else 3):
				var q := p-Vector2(0,21*j)
				_oval(q+Vector2(0,17),68.,29.,Color("666966"))
				_oval(q,77.,19.,Color("bcbcaf"))
				_oval(q,68.,14.,Color("4b4e4d"))
		13:
			_line(p+Vector2(-37,19),p+Vector2(84,-31),wood,16.)
			_oval(p+Vector2(-49,25),36,21,wood,-.4)
			_oval(p+Vector2(-49,22),30,17,Color("805f3e"),-.4)
		_:
			var tone: Color = {6:Color("b58b70"),7:PAPER,10:red,11:blue,14:cloth}[id]
			_linen(Rect2(p-Vector2(73,43),Vector2(146,86)),tone)
			if id==11:
				_linen(Rect2(p-Vector2(12,53),Vector2(24,106)),wood)
			elif id==7:
				for j in 5:
					_line(p+Vector2(-63,-28+14*j),p+Vector2(63,-28+14*j),MUTED,1.)
			else:
				_line(p+Vector2(-50,-42),p+Vector2(-50,42),ochre,4.)
