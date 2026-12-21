extends RefCounted
## The path of Kolya's pencil and the ink it leaves are sampled together.
## Coordinates are millimetres from the top left, including the free margin.
const PX := 4
const SIZE := Vector2i(300,210)*PX
const MARGIN := Rect2(215,21,64,66)
const LEAD := Color("35302e")
const LEAF := Color("476139")
const BLUE := Color("137c98")
const LIGHT := Color("9a5c22")
const SOIL := Color("634434")
# Advance, then one or more pen strokes. Each pair is a knot, with
# ascenders above zero and the baseline at ten.
const SCRIPT := {
	" ":[6],
	"С":[14,[13,0,14,-5,11,-6,5,-3,1,3,1,8,4,10,9,9,14,5]],
	"К":[15,[-2,-2,2,-5,5,-6,4,3,2,10],[3,4,7,0,13,-6,16,-5],[4,3,8,3,10,9,13,9,15,7]],
	"а":[11,[9,1,6,0,2,2,1,7,3,10,7,7,9,1,8,8,9,10,12,7]],
	"б":[11,[1,6,2,0,5,-4,9,-5,12,-7],[9,3,6,1,2,3,1,7,4,10,9,8,10,4,8,2,7,4,11,6]],
	"в":[10,[0,8,6,1,8,-5,6,-6,2,-2,1,5,3,10,7,9,9,5,7,3,2,6,4,9,10,7]],
	"г":[9,[0,4,4,0,7,1,3,7,3,10,7,9,10,6]],
	"д":[11,[9,1,6,0,2,2,1,7,3,10,7,7,10,0,9,11,6,16,1,17,2,14,11,6]],
	"е":[9,[0,7,5,5,8,1,6,0,2,2,1,7,3,10,7,9,10,6]],
	"ё":[9,[0,7,5,5,8,1,6,0,2,2,1,7,3,10,7,9,10,6],[3,-3,3.3,-3.4],[7,-3.4,7.3,-3.7]],
	"ж":[16,[0,2,3,0,6,5,4,9,0,10],[8,0,7,6,8,10],[5,5,10,5,14,0,16,1],[9,5,12,5,14,10,17,7]],
	"з":[9,[0,3,4,0,7,1,6,4,3,6,7,5,8,9,5,15,1,16,0,13,10,6]],
	"и":[11,[0,4,3,0,2,8,3,10,7,7,10,0,9,8,10,10,12,7]],
	"к":[11,[1,3,3,0,2,7,1,10],[2,6,5,4,9,0,11,1],[3,5,7,5,9,10,12,7]],
	"л":[11,[0,9,2,10,5,6,8,0,9,1,9,8,10,10,12,7]],
	"м":[14,[0,9,2,10,6,0,7,8,8,9,13,0,12,8,14,10,16,7]],
	"н":[11,[0,3,3,0,2,8,1,10],[2,6,7,5,10,0,9,8,10,10,12,7]],
	"о":[10,[8,1,5,0,1,3,1,8,4,10,8,8,9,3,7,0,6,3,10,5]],
	"п":[11,[0,4,3,0,1,10,4,3,8,0,10,2,9,9,10,10,12,7]],
	"р":[10,[0,5,3,0,2,11,1,16],[2,7,5,1,8,0,9,3,8,9,10,10,12,7]],
	"с":[9,[8,3,8,0,4,1,1,5,2,9,5,10,10,6]],
	"т":[15,[0,4,3,0,1,10,5,2,8,0,7,10,11,2,14,0,13,8,14,10,16,7]],
	"у":[11,[0,4,3,0,2,7,3,10,7,7,10,0,8,12,5,17,1,17,2,14,12,6]],
	"ч":[11,[0,4,3,0,3,5,5,6,9,4,10,0,9,9,10,10,12,7]],
	"ш":[16,[0,4,3,0,2,9,4,10,7,6,9,0,8,9,10,10,13,7,15,0,14,9,16,10,18,7]],
	"ь":[10,[0,5,3,0,2,6,3,10,7,10,9,6,7,5,3,6,5,9,11,7]],
	"ю":[15,[0,4,3,0,2,7,1,10],[2,6,6,5,10,0,14,2,13,8,9,10,6,8,7,3,11,0,11,3,15,5]],
	"я":[11,[9,1,6,0,2,2,3,5,8,5,5,6,1,10,-1,9],[10,0,9,8,10,10,13,8]],
	".":[4,[1,9,1.75,9.6,1.5,10]],
	",":[5,[2,9,2,11,0,14]]
}
var canvas := Image.create(SIZE.x,SIZE.y,false,Image.FORMAT_RGBA8)
var texture := ImageTexture.create_from_image(canvas)
var tip := Vector3.ZERO
var pressure := .0
var cursor := MARGIN.get_center()
var marked := false
var _touching := false
var _paths: Array[Dictionary] = []
var _distance := .0
var _previous := .0
var _index := 0
var _point := Vector2(279,192)
var _dirty := false


func _stroke(coords: Array, colour := LEAD, radius := .51) -> void:
	var nodes := PackedVector2Array()
	for i in range(0,coords.size(),2):
		nodes.append(Vector2(coords[i],coords[i+1]))
	var path := PackedVector2Array([nodes[0]])
	for i in range(1,nodes.size()):
		var a := nodes[i-1]
		var b := nodes[i]
		var count := ceili(a.distance_to(b)*1.43)+1
		for j in range(1,count+1):
			path.append(a.cubic_interpolate(b,nodes[maxi(0,i-2)],nodes[mini(i+1,nodes.size()-1)],float(j)/count))
	var gap := _point.distance_to(path[0])
	if gap>.01:
		_append(_point,path[0],clampf(gap*.39,2.2,29.),Color.TRANSPARENT,0.)
	for i in range(1,path.size()):
		var p := path[i-1]
		var q := path[i]
		_append(p,q,p.distance_to(q),colour,radius*(.94+.18*p.direction_to(q).y+.071*sin(_distance*.37)))
	_point = path[-1]


func _append(a: Vector2, b: Vector2, length: float, colour: Color, r: float) -> void:
	if length<=.0001:
		return
	_paths.append({"a":a,"b":b,"start":_distance,"end":_distance+length,"ink":colour,"r":r})
	_distance += length


func _write(words: String, x: float, y: float, w: float, scale: float) -> void:
	var width := .0
	for ch in words:
		width += SCRIPT[ch][0]
	var dx := w/width
	var advance := 0.
	var join := false
	for ch in words:
		var glyph: Array = SCRIPT[ch]
		var y0 := y+.78*sin(advance*.092)+.32*cos(advance*.681)-advance*.014
		var sy := scale*(.97+.045*sin(advance*2.4))
		for j in range(1,glyph.size()):
			var knots: Array = glyph[j]
			var path: Array = []
			for i in range(0,knots.size(),2):
				var h: float = knots[i+1]
				path.append(x+dx*(advance+float(knots[i]))+.23*(10.-h)*sy)
				path.append(y0+(h-10.)*sy)
			if join and j==1 and ch not in [".",","] and _point.distance_to(Vector2(path[0],path[1]))<5.:
				_stroke([_point.x,_point.y,path[0],path[1]],LEAD,.38)
			_stroke(path,LEAD,.6*sqrt(scale))
		advance += glyph[0]
		join = ch!=" "


func _sprout() -> void:
	_stroke([72,87,94,83,116,84,135,80,156,82,178,80,199,85,207,84],SOIL)
	_stroke([95,88,109,87,123,88,141,84,153,85,176,84,191,88],SOIL,.31)
	_stroke([127,83,132,74,134,58,131,46,132,32],LEAF,.91)
	_stroke([130,81,135,68,135,53,132,40],LEAF,.38)
	_stroke([134,56,120,53,110,43,93,41,84,44,96,39,112,37,124,42,134,56],LEAF,.69)
	_stroke([87,43,99,41,110,41,122,46,134,56],LEAF,.46)
	_stroke([133,54,146,47,154,36,165,29,173,28,164,24,149,27,139,35,133,54],LEAF,.74)
	_stroke([134,52,145,36,156,30,170,28],LEAF,.46)
	for i in 6:
		_stroke([104+i*3,41+i*1.23,109+i*3,38+i*1.25],LEAF,.31)
		_stroke([138+i*3,47-i*3,146+i*3,44-i*3],LEAF,.33)
	_stroke([132,41,125,32,126,24,132,33,132,41],LEAF,.45)
	for x in [88,104,167,191]:
		_stroke([x-6,78,x,83,x-1,72,x+1,82,x+6,76],LEAF,.42)


func _ribbon() -> void:
	_stroke([180,82,183,39,184,15,189,17,188,39,184,81],SOIL,.74)
	_stroke([187,21,185,53,183,62],SOIL,.35)
	_stroke([182,28,188,28,190,32,185,34,181,32,182,28],BLUE,1.29)
	_stroke([183,29,170,18,150,18,141,13,145,20,139,23,157,27,169,25,183,32],BLUE,1.08)
	for i in 4:
		_stroke([145,15+i*2,154,19+i*2,168,19+i*1.58,183,30+i*.53],BLUE,.96)
	_stroke([187,30,198,38,202,53,196,49,192,55,193,43,185,33],BLUE,.96)
	for i in 4:
		_stroke([188,32,194+i*1.4,42,194+i*1.7,51],BLUE,.91)


func _sky(birds: bool) -> void:
	if birds:
		for at: Vector2 in [Vector2(52,39),Vector2(80,22)]:
			_stroke([at.x-18,at.y-9,at.x-6,at.y-6,at.x,at.y,at.x+6,at.y-10,at.x+14,at.y-12],LEAD,.78)
			_stroke([at.x-6,at.y-6,at.x,at.y+1,at.x+6,at.y-9],LEAD,.47)
		_stroke([31,58,54,55,42,61,63,60],LEAD,.34)
		return
	_stroke([61,21,48,24,43,36,48,47,60,50,71,42,71,30,62,22,55,23],LIGHT,.89)
	for i in 13:
		var v := Vector2.from_angle(i*TAU/13.)
		var a := Vector2(57,36)+v*18.
		var b := a+v*(7.+4.*(i%2))
		_stroke([a.x,a.y,b.x+.64,b.y],LIGHT,.68)
	_stroke([48,34,62,25,46,39,67,28,48,43,68,33,52,46,68,38,58,47],LIGHT,.43)


enum Line { PLANT, KNOT, SKY, FIRST, LAST, SIGN }


func start(line: Line, birds := false) -> void:
	_paths.clear()
	_distance = .0
	_previous = .0
	_index = 0
	match line:
		Line.PLANT: _sprout()
		Line.KNOT: _ribbon()
		Line.SKY: _sky(birds)
		Line.FIRST: _write("Семечки взошли.",31.,119.,156.,1.02)
		Line.LAST:
			_write("Когда вернёшься, покажу тебе",29.,144.,242.,.956)
			_write("нашу яблоню.",30.,170.,129.,1.02)
		Line.SIGN:
			_write("Коля",207.,186.,56.,1.28)
			_stroke([203,193,223,190,265,188,249,193],LEAD,.46)


func _dab(p: Vector2, c: Color, radius: float) -> void:
	var center := p*PX
	var width := radius*PX
	var x0 := roundi(center.x)
	var y0 := roundi(center.y)
	var span := ceili(width+.52)
	for y in range(y0-span,y0+span+1):
		for x in range(x0-span,x0+span+1):
			var d := center.distance_to(Vector2(x,y))
			if d>width+.58:
				continue
			var density := .81+.13*sin(x*39.71+y*18.49+x*y*.027)+.057*cos(x*.75+y*1.31)
			var ink := (1.-smoothstep(width-.67,width+.58,d))*density
			if ink>canvas.get_pixel(x,y).a:
				canvas.set_pixel(x,y,Color(c,ink))
	_dirty = true


func _mark(a: Vector2, b: Vector2, ink: Color, radius: float) -> void:
	var count := maxi(1,ceili(a.distance_to(b)*PX))
	for i in range(1,count+1):
		_dab(a.lerp(b,float(i)/count),ink,radius)


func _place(at: Vector2, lift: float) -> void:
	tip = Vector3(at.x-150.,105.-at.y,lift)*.001
	if _dirty:
		texture.update(canvas)
		_dirty = false


func trace(progress: float) -> void:
	var goal := _distance*clampf(progress,0.,1.)
	pressure = .0
	while _index<_paths.size():
		var p := _paths[_index]
		var a: Vector2 = p.a
		var b: Vector2 = p.b
		var prev := clampf(inverse_lerp(p.start,p.end,_previous),.0,1.)
		var to := clampf(inverse_lerp(p.start,p.end,goal),.0,1.)
		var at := a.lerp(b,to)
		var raised := .0
		if p.r>0.:
			if to>prev:
				_mark(a.lerp(b,prev),at,p.ink,p.r)
				pressure = 1.
		else:
			raised = minf(14.,a.distance_to(b)*.38)*sin(PI*to)
		if to<1.:
			_place(at,raised)
			break
		_index += 1
	_previous = goal
	if _index==_paths.size():
		_place(_point,0.)


func draw(delta: Vector2, down: bool) -> void:
	var next := (cursor+delta).clamp(MARGIN.position,MARGIN.end)
	pressure = 0.
	if down and (not _touching or not cursor.is_equal_approx(next)):
		_mark(cursor,next,LEAD,.59)
		marked = true
		pressure = minf(1.,delta.length()*2.)
	_touching = down
	cursor = next
	_point = cursor
	_place(cursor,0. if down else 6.)


func erase() -> void:
	canvas.fill_rect(Rect2i(MARGIN.position*PX,MARGIN.size*PX).grow(8),Color(0,0,0,0))
	marked = false
	_dirty = true
	draw(Vector2.ZERO,false)
