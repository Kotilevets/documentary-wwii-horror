extends RefCounted
## Lida's handwriting. Coordinates are pixels on the back of a 15 × 10 cm
## print. The graphite marks and the pencil in the scene share one path.
const TEXT := [
	"Твой первый снимок.\nПод нашей яблоней.\nБабушка Лида",
	"Синица на ветке.\nА лететь боится!\nБабушка Лида",
	"На память внуку.\nНаше лето в саду.\nБабушка Лида"
]
const SIZE := Vector2i(1200,800)
const Pencil := preload("res://src/rendering/photo_inscription.gd").Pencil

# Each letter has an advance, a principal stroke with an exit stroke to
# the next letter and, occasionally, a bar, a breve or a separate stem.
const HAND := {
	" ":[40],
	"Т":[83,[32,-103,32,-71,31,-13,28,2,24,1,29,-17,41,-73,56,-102,65,-97,65,-73,62,-17,67,-1,83,-16],
			[-17,-75,-16,-99,0,-109,37,-107,76,-112,96,-122],[6,-105,3,-58,-3,-9,-11,0,-20,-2]],
	"П":[81,[62,-105,58,-68,58,-21,61,-4,69,0,81,-16],
			[-25,-79,-16,-98,8,-106,42,-104,73,-107,88,-116],[7,-102,2,-44,-4,-10,-14,0,-23,-7]],
	"С":[78,[53,-76,62,-100,54,-109,32,-105,8,-82,-3,-43,1,-12,16,1,42,-2,61,-10,78,-25]],
	"А":[75,[0,-17,-10,-7,-13,2,-1,3,17,-28,43,-89,52,-104,54,-89,52,-32,56,-5,63,0,75,-14],
			[-4,-32,14,-38,56,-42,67,-47]],
	"Н":[87,[-7,-41,10,-55,38,-55,57,-60,69,-78,69,-101,63,-106,57,-79,56,-22,61,-4,73,-1,87,-16],
			[-27,-72,-23,-91,-9,-105,1,-108,7,-96,4,-42,1,-5,7,-1,13,-13]],
	"Б":[79,[7,-104,4,-73,1,-26,4,-7,15,2,42,-2,61,-20,59,-42,38,-57,12,-54,4,-43,17,-42,38,-51],
			[-17,-84,-11,-99,5,-104,40,-106,66,-112,75,-122]],
	"Л":[84,[-19,-19,-22,-9,-17,-1,0,-4,22,-45,42,-92,51,-105,54,-88,56,-33,60,-7,69,-1,84,-17]],
	"а":[55,[0,-15,6,-34,19,-49,32,-51,39,-40,34,-49,20,-49,6,-30,4,-11,11,-1,26,-9,39,-43,40,-51,39,-15,43,-1,55,-15]],
	"б":[52,[0,-15,0,-46,5,-73,23,-85,41,-92,45,-99,40,-88,16,-80,3,-62,0,-35,7,-8,18,0,34,-5,42,-24,36,-46,20,-48,5,-35,3,-17,14,-9,36,-13,52,-22]],
	"в":[51,[0,-15,18,-48,28,-79,25,-95,15,-88,3,-51,4,-18,13,-3,27,-2,40,-17,39,-34,27,-43,12,-36,8,-25,20,-21,39,-20,51,-26]],
	"д":[53,[0,-14,8,-39,23,-50,36,-45,37,-34,31,-48,18,-48,5,-30,5,-7,17,0,30,-12,40,-50,39,4,34,32,20,45,7,43,9,27,26,10,53,-16]],
	"е":[41,[0,-16,19,-27,30,-43,23,-51,10,-44,3,-24,7,-7,20,-1,31,-5,41,-16]],
	"и":[57,[0,-16,11,-44,14,-50,10,-21,11,-5,18,-2,33,-19,44,-49,42,-18,45,-2,57,-17]],
	"й":[56,[0,-16,10,-42,13,-50,9,-20,12,-4,20,-2,35,-24,43,-49,42,-18,45,-3,56,-16],
			[9,-77,14,-66,27,-64,40,-77]],
	"к":[53,[0,-15,10,-42,14,-49,9,-7,10,-1,13,-23,27,-28,38,-47,45,-51,47,-46],
			[11,-22,25,-26,33,-20,37,-6,42,-2,53,-15]],
	"л":[55,[0,-8,4,-1,14,-7,27,-36,34,-51,37,-42,38,-16,43,-3,55,-16]],
	"м":[70,[0,-7,6,0,15,-14,24,-47,27,-51,33,-16,38,-6,50,-31,58,-52,56,-12,60,-3,70,-16]],
	"н":[57,[0,-15,12,-48,13,-44,9,-6,10,-1,13,-21,34,-28,43,-45,45,-51,42,-12,48,-2,57,-16]],
	"о":[48,[0,-16,1,-34,11,-50,26,-52,37,-41,38,-21,27,-4,11,-2,2,-16,3,-39,17,-51,24,-41,29,-32,39,-29,48,-35]],
	"п":[57,[0,-16,11,-47,13,-50,7,-9,8,-3,17,-31,32,-48,42,-46,42,-25,41,-8,47,-2,57,-16]],
	"р":[53,[0,-17,11,-48,13,-50,8,-8,5,39,7,40,12,-23,23,-44,33,-49,41,-33,39,-15,29,-3,18,-5,20,-10,36,-9,53,-20]],
	"с":[44,[0,-16,5,-36,17,-49,28,-49,32,-40,27,-41,20,-48,10,-42,3,-22,9,-4,24,-1,44,-19]],
	"т":[79,[0,-16,11,-46,14,-48,8,-8,9,-3,17,-31,32,-49,36,-44,34,-10,36,-6,46,-34,57,-48,66,-45,65,-20,66,-5,72,-2,79,-15]],
	"у":[55,[0,-16,11,-47,13,-49,10,-14,15,-2,29,-10,42,-40,45,-51,42,-12,36,22,25,42,9,44,7,34,26,11,55,-17]],
	"ц":[58,[0,-16,10,-44,14,-50,10,-15,14,-3,26,-7,40,-38,44,-49,41,-15,45,-1,51,-1,51,13,44,24,43,13,58,-17]],
	"ш":[82,[0,-16,11,-49,13,-44,9,-10,16,-2,30,-16,41,-50,39,-12,44,-2,56,-10,69,-46,70,-49,68,-19,73,-2,82,-16]],
	"ы":[71,[0,-17,11,-50,12,-45,9,-12,15,-2,32,-3,40,-16,32,-28,13,-20,16,-11,39,-9,54,-27,59,-48,58,-17,62,-3,71,-16]],
	"ь":[50,[0,-17,10,-47,14,-50,10,-18,14,-4,28,-1,39,-9,39,-23,30,-28,12,-19,18,-11,36,-9,50,-19]],
	"я":[56,[-2,-8,1,-1,10,-6,21,-23,38,-28,21,-25,12,-32,17,-45,32,-51,42,-47,40,-15,45,-2,56,-17]],
	".":[16,[8,-5,6,-1,10,0,12,-4,9,-7,7,-4]],
	"!":[25,[12,-90,12,-69,10,-24,9,-31,12,-78],
			[7,-6,4,-1,9,0,11,-5,8,-7,6,-3]]
}

static var _finished := {}
var ink: ImageTexture
var _tool: Pencil
var _path := PackedVector4Array()
var _times := PackedFloat64Array()
var _clock := .0
var _drawn := 0


static func texture(index: int) -> Texture2D:
	if index<0 or index>=TEXT.size():
		return null
	if not _finished.has(index):
		var script = new()
		script.prepare(index)
		script.sample(1.)
		_finished[index] = script.ink
	return _finished[index]


func prepare(index: int) -> void:
	_path.clear()
	_times.clear()
	_clock = .0
	_drawn = 0
	_tool = Pencil.new()
	_tool.paper = Image.create(SIZE.x,SIZE.y,false,Image.FORMAT_RGBA8)
	_tool.paper.fill(Color(Pencil.LEAD,.0))
	ink = ImageTexture.create_from_image(_tool.paper)
	if index<0 or index>=TEXT.size():
		return
	var lines := str(TEXT[index]).split("\n")
	_line(lines[0],Vector2(145,227),935.,1.02,.332,.016)
	_line(lines[1],Vector2(143,419),947.,1.01,.356,.024)
	_line(lines[2],Vector2(452,633),632.,.915,.379,.042)
	_stroke([Vector2(1096,577),Vector2(1072,611),Vector2(986,630),
			Vector2(800,649),Vector2(605,657),Vector2(460,658),Vector2(465,646),
			Vector2(550,646),Vector2(691,661),Vector2(876,670),Vector2(1087,651)],.77)
	_sprig()


func _line(value: String, origin: Vector2, width: float, height: float, lean: float, rise: float) -> void:
	var total := .0
	for ch in value:
		total += float(HAND[ch][0])
	var spacing := width/total
	var cursor := .0
	var run := PackedVector2Array()
	for ch in value:
		var glyph: Array = HAND[ch]
		var n := glyph.size()
		if ch in [" ",".","!","б","я"] and not run.is_empty():
			_stroke(run)
			run.clear()
		# Draw the horizontal bar and left stem before joining the
		# remaining capital to the word. Delay the breve of й.
		var strokes := range(1,n)
		if ch in ["Н","П","Т","А","Б"]:
			strokes.push_back(strokes.pop_front())
		for j: int in strokes:
			var knots: Array = glyph[j]
			var points := PackedVector2Array()
			for i in range(0,knots.size(),2):
				var x := cursor+float(knots[i])
				var y := float(knots[i+1])*height*(1.+.037*cos(x*.047))
				var bend := .027*sin(x*.032+origin.x)
				var wave := 2.47*sin(x*.024+origin.y)+1.43*sin(x*.067)
				points.append(origin+Vector2(x*spacing-y*(lean+bend),y-x*rise+wave))
			if not run.is_empty() and run[-1].distance_to(points[0])>20.:
				_stroke(run)
				run.clear()
			if not run.is_empty() and run[-1].distance_to(points[0])<2.:
				points.remove_at(0)
			run.append_array(points)
		if ch in ["Б","!","й"]:
			_stroke(run)
			run.clear()
		cursor += float(glyph[0])
	if not run.is_empty():
		_stroke(run)


func _lift(start: Vector2, finish: Vector2) -> void:
	var span := start.distance_to(finish)
	var duration := 23.+.26*span
	var count := maxi(10,ceili(span*.14))
	var height := clampf(.27+span*.002,.0,1.)
	for i in range(1,count+1):
		var s := float(i)/count
		var up := sin(s*PI)
		var p := start.lerp(finish,smoothstep(.0,1.,s))
		p.y -= up*minf(24.,span*.05)
		_clock += duration/count
		_path.append(Vector4(p.x,p.y,height*up,0.))
		_times.append(_clock)


func _stroke(points: PackedVector2Array, nib := 1.) -> void:
	if not _path.is_empty():
		var last := _path[-1]
		_lift(Vector2(last.x,last.y),points[0])
	var distance := .0
	var previous := points[0]
	for i in points.size()-1:
		var a := points[maxi(i-1,0)]
		var b := points[i]
		var c := points[i+1]
		var d := points[mini(i+2,points.size()-1)]
		# At a tight turn even a tiny chord can curve outwards when it
		# follows a long downstroke. Sample the tangent as well.
		var tangent := .5*maxf(c.distance_to(a),d.distance_to(b))
		var steps := maxi(3,ceili(maxf(b.distance_to(c)*.94,tangent*.68)))
		for j in range(1,steps+1):
			var p := b.cubic_interpolate(c,a,d,float(j)/steps)
			var delta := p-previous
			previous = p
			var ds := maxf(.001,delta.length())
			distance += ds
			var down := smoothstep(-.93,.89,(delta.y-.29*delta.x)/ds)
			var load := (.508+.492*down)*(.98+.072*cos(.129*distance)+.038*sin(.026*distance))
			# Taper entrance and exit strokes, allowing a full stop to stay dark.
			if points.size()>6:
				load *= .48+.52*smoothstep(.0,14.,distance)
				if i==points.size()-2:
					load *= .48+.52*smoothstep(.0,12.,p.distance_to(c))
			p += Vector2(.19*cos(.23*distance),.14*sin(.31*distance))
			_clock += ds*(.81+.34*down)
			_path.append(Vector4(p.x,p.y,.0,nib*(.38+2.55*load)))
			_times.append(_clock)


func sample(progress: float) -> Vector3:
	if _path.is_empty():
		return Vector3.ZERO
	var t := clampf(progress,.0,1.)*_clock
	var changed := false
	if _drawn and _times[_drawn-1]>t:
		_tool.paper.fill(Color(Pencil.LEAD,.0))
		_drawn = 0
		changed = true
	while _drawn<_path.size() and _times[_drawn]<=t:
		var p := _path[_drawn]
		if p.w>0.:
			_tool._dot(Vector2(p.x,p.y),p.w,.38)
			changed = true
		_drawn += 1
	if changed:
		ink.update(_tool.paper)
	var j := maxi(0,_drawn-1)
	var a := _path[j]
	if _drawn>0 and _drawn<_path.size():
		a = a.lerp(_path[_drawn],inverse_lerp(_times[j],_times[_drawn],t))
	return Vector3(a.x,a.y,a.z)


func _linework(knots: Array, nib := .65) -> void:
	var points := PackedVector2Array()
	for i in range(0,knots.size(),2):
		points.append(Vector2(knots[i],knots[i+1]))
	_stroke(points,nib)


func _sprig() -> void:
	_linework([152,577,196,558,235,535,274,515,317,490,352,462],.83)
	_linework([159,577,202,556,241,533,276,512],.52)
	_linework([245,531,257,562,262,588],.83)
	# The top indentation, two unequal lobes and the calyx.
	_linework([275,582,253,586,229,580,207,588,197,612,205,651,221,676,243,690,
			262,687,281,689,303,673,319,645,327,607,316,585,296,578,274,585,257,590],.86)
	_linework([251,678,257,684,264,679,262,687,269,689],.65)
	_linework([215,622,217,607,226,598,237,599],.53)
	_linework([310,609,311,628,306,646,295,660],.46)
	_linework([317,627,310,650,290,670],.55)
	_linework([311,647,299,663,282,675],.48)
	_linework([309,656,296,670,277,680],.39)
	# A pair of leaves.
	_linework([212,546,185,541,164,520,153,487,185,498,202,515,212,546])
	_linework([166,502,192,523,217,552],.43)
	_linework([186,518,195,519,197,530,184,526,193,538],.42)
	_linework([268,516,296,509,329,515,359,537,371,542,345,551,314,552,287,541,265,515])
	_linework([264,515,298,527,329,531,354,540],.51)
	_linework([303,547,293,527,310,514],.43)
	_linework([322,550,311,529,326,518],.39)
	_linework([339,546,332,533,343,527],.4)
