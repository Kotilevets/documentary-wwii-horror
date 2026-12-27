extends Node3D
## A shutter offcut for the oven, then an exercise book. The two surfaces
## share Kolya's stroke order but not the medium, scale or trailing arrow.
const Builder := preload("res://src/rendering/camp_photographer.gd").Joinery
const WOOD := Color(.56,.393,.235,.29)
const PAPER := Color(.793,.731,.582,.69)
const THREAD := Color(.143,.132,.093,.88)
const FLOWER := Color(.158,.389,.681,.83)
const INK := Color(.065,.127,.237,.67)
const CHAR := Color(.048,.031,.023,.69)
const NAME := [
	[0,0, .04,1.], [.66,.04,.05,.57,.67,1.],
	[1.16,.018,.98,.12,.87,.61,.96,.93,1.27,1.,1.5,.9,1.57,.35,1.45,.026,1.12,.01],
	[1.76,1.,1.96,.97,2.14,.015,2.64,.018,2.63,1.],
	[3.58,1.,3.59,.024,3.09,.04,2.97,.2,2.96,.39,3.17,.54,3.56,.54],
	[3.36,.54,2.92,1.02]]
const BOX := [
	[.34,.4,.36,1.53,1.57,1.49,1.59,.48],
	[.09,.63,.69,.01,1.89,.48],[.19,.67,.724,.115,1.88,.56],
	[.91,.56,.75,.66,.72,.83,.83,.94,1.,.96,1.11,.83,1.08,.64,.91,.56],
	[.87,.67,.95,.84,.83,.74,1.02,.76,.87,.85],
	[.68,1.12,1.15,1.09],[.86,1.54,.85,1.89],[1.04,1.52,1.07,1.89]]
const ARROW := [[0.,.45,1.36,.42],[.99,.04,1.47,.43,1.,.79]]
var _strokes: Array[Node3D] = []
var _points: Array[Vector3] = []
var _surface := Node3D.new()
var _pencil := Node3D.new()
var _flowers: Node3D
var _grip := preload("res://src/rendering/reply_pencil.gd").new()
var _join := Builder.new()
var _book := false


func build(book: bool) -> void:
	_book = book
	_join.prepare(GameState.graphics_quality())
	add_child(_surface)
	_surface.add_child(_grip)
	_grip.left.hide()
	_grip.scale = Vector3.ONE*.836
	_grip.right.add_child(_pencil)
	_grip.pencil.visible = book
	if book:
		position = Vector3(0.,.706,-.323)
		rotation.y = -.061
		_surface.position = Vector3(.094,.012,.0)
		_surface.rotation.x = -PI*.5
		_booklet()
		_embroidery()
	else:
		position = Vector3(-.867,.943,.913)
		rotation.x = -.35
		_join.begin()
		_join.box(Vector3.ZERO,Vector3(.485,.181,.024),WOOD)
		for j in 17:
			var x := sin(4.7*j)*.22
			_join.box(Vector3(x,.089*cos(j*PI),.003),Vector3(.014,.007,.021),WOOD.darkened(.16))
		for x: float in [-.217,.219]:
			_join.tube(Vector3(x,.055,0.),Vector3(x,.055,.014),.006,Color(.086,.06,.04,.47))
		_join.end(self,"Shutter")
		_surface.position.z = .0123
	_join.begin()
	var far := _grip.SHAFT*.085
	var edge := far*.124
	_join.tube(Vector3.ZERO,edge,.001,INK if book else CHAR,.0039 if book else .008,8)
	_join.tube(edge,far,.004 if book else .008,WOOD if book else CHAR,-1.,7)
	_join.end(_pencil,"Point")
	_pencil.visible = not book
	_grip.hide()


func _booklet() -> void:
	_join.begin()
	for side: float in [-1.,1.]:
		var x := side*.094
		_join.box(Vector3(x,.0015,0.),Vector3(.188,.003,.257),Color(.16,.233,.185,.69))
		for i in 4:
			_join.box(Vector3(x,.004+.002*i,.00045*sin(4.*i)),Vector3(.185-.00053*i,.002,.25),PAPER.darkened((3-i)*.067),Basis(Vector3.UP,.002*sin(i*8.)))
		for i in 17:
			_join.box(Vector3(x,.01118,.109-.012*i),Vector3(.182,.0001,.00048),Color(.29,.397,.51,.69))
		_join.box(Vector3(x+.067,.0112,0),Vector3(.00066,.0001,.249),Color(.68,.245,.21,.69))
	for i in 6:
		_join.tube(Vector3(0,.01,i*.042-.11),Vector3(0,.01,i*.042-.084),.0014,THREAD)
	_join.end(self,"Pages")


func _embroider_line(a: Vector3, b: Vector3, r: float, c: Color) -> void:
	_join.tube(a,b,r,c,-1.,7)


func _embroidery() -> void:
	_flowers = Node3D.new()
	add_child(_flowers)
	_flowers.position = Vector3(-.092,.014,-.002)
	_flowers.rotation.y = .13
	_join.begin()
	var cloth := Color(.325,.264,.17,.81)
	_join.box(Vector3.ZERO, Vector3(.123,.007,.169),cloth)
	for side: float in [-1.,1.]:
		for i in 29:
			var a := Vector3(.057*side,.00365,.079-i*.00552)
			_embroider_line(a,a+Vector3(-.002*side,.00026,-.0033),.00054,THREAD)
		for i in 11:
			var a := Vector3((i*.011-.055),.002,-.071)
			_embroider_line(a,a+Vector3(.002,.003,-.012),.0036,cloth.lightened(.041))
		_embroider_line(Vector3(-.064,.005,-.07),Vector3(.065,.005,-.07),.0021,THREAD)
		_embroider_line(Vector3(.065*side,.005,-.07),Vector3(.073*side,.002,-.029),.0016,THREAD)
	for i in 7:
		var at := Vector3(.03*cos(2.4*i),.006,-.049+i*.011)
		if i==6:
			at.x = .0
		_embroider_line(Vector3(-.017,.004,.064),at,.00091,Color(.121,.24,.079,.81))
		for j in 5:
			var tip := at + Vector3(.0088,0.,0.).rotated(Vector3.UP,1.257*j+.54*i)
			_embroider_line(at,tip,.00287,FLOWER.lightened(.07*(j%3)))
			_embroider_line(tip,tip.lerp(at,.35)+Vector3.UP*.0027,.00166,FLOWER.lightened(.31))
		_embroider_line(at,at+Vector3.UP*.004,.00283,Color(.96,.565,.084,.81))
	_join.end(_flowers,"ForgetMeNots")


func _trace(paths: Array, unit: float, origin: Vector2, width: float) -> void:
	for path: Array in paths:
		for i in range(2,path.size(),2):
			var a := (Vector2(path[i-2],path[i-1])+origin)*unit
			var b := (Vector2(path[i],path[i+1])+origin)*unit
			var steps := maxi(1,ceili(a.distance_to(b)/(.012 if not _book else .005)))
			for n in steps:
				var p := a.lerp(b,float(n)/steps)
				var q := a.lerp(b,float(n+1)/steps)
				var part := Node3D.new()
				_surface.add_child(part)
				part.position = Vector3(p.x,-p.y,0.)
				_join.begin()
				var delta := Vector3(q.x-p.x,p.y-q.y,0.)
				_join.tube(Vector3.ZERO,delta,width,INK if _book else CHAR,width*(.93+.09*sin(n)),6)
				_join.end(part,"Tick")
				_strokes.append(part)
				_points.append(part.position+delta)


func choose(bird: bool) -> void:
	if not _strokes.is_empty():
		return
	if _book:
		_trace(BOX if bird else NAME,.057 if bird else .034,Vector2(-1.,-.92) if bird else Vector2(-1.9,-1.62),.00104)
	else:
		_trace(BOX if bird else NAME,.078 if bird else .073,Vector2(-1.86,-.96) if bird else Vector2(-2.77,-.53),.00348)
		_trace(ARROW,.068,Vector2(1.33,-.43),.00323)
	draw_to(0.)


## Leave the first inscription on the page. Only the fresh strokes below
## it belong to the second animation, including after a resumed walk.
func second_hand(bird: bool) -> void:
	choose(bird)
	draw_to(1.)
	_strokes.clear()
	_points.clear()
	var name_lines := [
		[.0,.03,.03,1.02],[.72,.02,.7,.95],[.03,.49,.71,.46],
		[1.02,.04,1.04,1.],[1.03,.54,1.32,.52],
		[1.61,.015,1.42,.07,1.31,.36,1.36,.83,1.53,.97,1.81,.94,1.95,.62,1.94,.24,1.84,.04,1.6,.01],
		[2.23,1.03,2.21,.08,2.64,.055,2.81,.2,2.81,.46,2.67,.61,2.22,.61],
		[3.03,1.04,3.42,.01,3.83,1.01],[3.17,.64,3.67,.65]]
	_trace(name_lines,.032,Vector2(-1.99,1.91 if bird else 1.13),.00119)
	draw_to(0.)


func draw_to(progress: float) -> void:
	var cursor := smoothstep(.081,.92,progress)*_strokes.size()
	var count := roundi(cursor)
	for i in _strokes.size():
		_strokes[i].visible = i<count
	_grip.visible = progress>0. and progress<1. and not _points.is_empty()
	if _grip.visible:
		var step := mini(floori(cursor),_points.size()-1)
		var prev := _points[step-1] if step>0 else _strokes[0].position
		var point := prev.lerp(_points[step],cursor-step)
		var lift := smoothstep(.025,.08,prev.distance_to(_points[step]))*sin((cursor-step)*PI)
		var approach := 1.-smoothstep(.0,.082,progress)+smoothstep(.92,1.,progress)
		point += Vector3(.238,-.25,.211)*approach+Vector3.BACK*(.017*lift)
		_grip.sample(point/.836,progress*3.,GameState.flag("reduce_motion"))
