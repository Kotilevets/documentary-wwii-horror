extends Node3D
## A folded field map, read from +Z. One side stays under the pencil.
## All the printed marks are drawn in a single, one-shot map atlas.
const CROSSING := Vector3(-0.102,0.0016,-0.090)
const PEN_RADIUS := 0.043


const SHEET := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D ink : source_color, filter_linear, repeat_disable;
uniform float unfold;
uniform float right_leaf;
uniform float pencil;
uniform float settle;

float hash(vec2 p) {
	vec3 v = fract(vec3(p.xyx)*vec3(0.1031,0.1030,0.0973));
	v += dot(v,v.yzx + 33.33);
	return fract((v.x+v.y)*v.z);
}
float noise(vec2 p) {
	vec2 f=fract(p);
	f=f*f*(3.0-2.0*f);
	vec2 i=floor(p);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),
	           mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);
}

// Keep the rail along the binding fixed. The far corner lags the hand
// and rolls over in a wave before settling against the planks.
vec3 fold(vec3 p) {
	float x=p.x, z=p.z;
	float r=abs(x)/0.34;
	float v=clamp((z+0.238)/0.478,0.0,1.0);
	float edge=smoothstep(0.265,0.34,abs(x));
	float lip=smoothstep(0.16,0.24,abs(z));
	float crease=right_leaf>0.5 ? mix(-x,x,unfold) : x;
	float ripple=(0.0007*sin(crease*68.+z*25.)+0.0005*sin(crease*31.-z*100.))*(edge+lip);
	ripple+=0.0033*edge*lip*(0.62+0.38*cos(z*3.+crease*22.));
	ripple-=0.00045*exp(-abs(x)*180.0);
	float binding = exp(-abs(x)*80.0);
	float a=0.0;
	float y=0.0016+ripple;
	if (right_leaf>0.5) {
		float moving=sin(PI*unfold);
		a=PI*(1.0-unfold) + moving*(0.42*v + 0.34*(r-0.524));
		a += settle*(0.016+v*0.04)*r;
		y=0.002+0.002*(1.0-unfold)-0.0008*binding+ripple;
		y+=moving*(0.003*sin(12.0*v+3.*unfold))*v;
	}
	return vec3(x*cos(a), y+x*sin(a), z+0.00047*edge*sin(x*232.+z*95.));
}
void vertex() {
	float shift=mix(-0.17,0.17,right_leaf);
	vec3 p=VERTEX+vec3(shift,0.,0.);
	UV=vec2(0.5+p.x/0.68,0.5+p.z/0.48);
	vec3 bent=fold(p);
	vec3 dx=fold(p+vec3(0.0006,0.,0.))-bent;
	vec3 dz=fold(p+vec3(0.,0.,0.0006))-bent;
	NORMAL=normalize(cross(dz,dx));
	VERTEX=bent-vec3(shift,0.,0.);
}
void fragment() {
	vec2 uv=UV;
	vec2 at=uv*vec2(2720.,1920.);
	vec2 page=vec2(uv.x*2./3.,uv.y);
	if (!FRONT_FACING) {
		page=vec2((4.-2.*uv.x)/3.,uv.y);
	}
	vec3 ground=texture(ink,page).rgb;
	vec2 foldline=abs(fract(uv*vec2(4.,2.)+0.5)-0.5);
	float lip=min(foldline.x,foldline.y);
	float edge=min(min(uv.x,1.-uv.x),min(uv.y,1.-uv.y));
	float speck=hash(floor(at));
	float grain=noise(at*.175);
	float stain=noise(at*.008);
	float dark=1.0-0.19*exp(-85.*lip)+0.085*exp(-180.*abs(lip-0.012));
	dark*=1.0-0.16*exp(-edge*55.)-0.26*exp(-abs(uv.x-.5)*95.);
	dark*=0.97+0.16*(speck-.5)+0.12*(grain-.5)+0.18*(stain-.5);
	dark-=0.075*smoothstep(.78,.93,stain+0.13*grain);
	dark-=0.32*smoothstep(.966,.999,speck)*grain;
	vec3 col=ground*dark;
	if (pencil>0.0 && FRONT_FACING) {
		vec2 d=at-vec2(952.,940.);
		float a=atan(d.y,d.x);
		float phase=fract(a/(2.*PI)+1.);
		float dist=length(d)-172.0+2.6*sin(3.*a)+1.2*sin(7.*a)+1.5*(grain-.5);
		float aa=max(1.,fwidth(dist));
		float graphite=1.-smoothstep(4.-aa,4.+aa,abs(dist));
		float tail=(1.-smoothstep(1.-aa,1.+aa,abs(dist+7.+3.*sin(a*5.))))*0.55;
		float shade=(0.95-0.17*speck)*(1.-0.1*cos(12.*a));
		if (phase<=pencil) col=mix(col,vec3(0.37,0.026,0.012),max(graphite,tail)*shade);
	}
	ALBEDO=col;
	ROUGHNESS=0.96;
}
"""
var _leaf: ShaderMaterial
var _base: ShaderMaterial
var _last := -1.0


static func grip(t: float) -> Vector3:
	var u := smoothstep(4.0,7.2,t)
	var a := PI * (1.0-u)
	return Vector3(0.178*cos(a),0.002+0.002*(1.0-u)+0.178*sin(a),-0.323)


func _ready() -> void:
	var atlas := SubViewport.new()
	atlas.name = "FieldSheet"
	atlas.size = Vector2i(4080,1920)
	atlas.disable_3d = true
	atlas.gui_disable_input = true
	atlas.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(atlas)
	atlas.add_child(Print.new())
	var shader := Shader.new()
	shader.code = SHEET
	for side in 2:
		var paper := PlaneMesh.new()
		paper.size = Vector2(0.34,0.48)
		paper.subdivide_width = 42
		paper.subdivide_depth = 52
		var m := ShaderMaterial.new()
		m.shader = shader
		m.set_shader_parameter("ink",atlas.get_texture())
		m.set_shader_parameter("right_leaf",float(side))
		if side==0:
			_base = m
		else:
			_leaf = m
		var page := MeshInstance3D.new()
		page.mesh = paper
		page.material_override = m
		page.position = Vector3(0.17*(2*side-1),0,-0.085)
		page.extra_cull_margin = 0.8
		add_child(page)
	pose(0.0,false)


func pose(t: float, still: bool) -> void:
	t = 12.0 if still else clampf(t,4.0,11.49)
	if t==_last:
		return
	_last = t
	var u := smoothstep(4.0,7.2,t)
	var after := maxf(0,t-7.2)
	_leaf.set_shader_parameter("unfold",u)
	_leaf.set_shader_parameter("settle",absf(sin(after*16.0))*exp(-after*7.0))
	_base.set_shader_parameter("pencil",smoothstep(10.15,11.48,t))


class Print extends Node2D:
	const PAPER := Color("dfd0a8")
	const INK := Color("372c24")
	const PALE := Color("a98b63")
	const RUST := Color("843829")
	const ROAD := Color("ca9460")
	const GROVE := Color("8c956d")
	const PINE := Color("414733")
	const WATER := Color("628488")
	const STREAM := Color("294d54")
	const H := 355
	const V := 326
	const CORNER := Vector2(117,166)
	var _rng := RandomNumberGenerator.new()


	func _text(s: String, p: Vector2, h: int, tint := INK, a := 0.0, halo := true) -> void:
		var font := ThemeDB.fallback_font
		var w := font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,h).x
		draw_set_transform(p,a)
		var b := Vector2(-0.5*w,h*0.32)
		if halo:
			draw_string_outline(font,b,s,HORIZONTAL_ALIGNMENT_LEFT,-1,h,5,PAPER)
		draw_string(font,b,s,HORIZONTAL_ALIGNMENT_LEFT,-1,h,tint)
		draw_set_transform(Vector2.ZERO)


	func _line(points: PackedVector2Array, tint: Color, width := 2.0) -> void:
		draw_polyline(points,tint,width,true)


	func _curve(points: PackedVector2Array) -> PackedVector2Array:
		var dense := PackedVector2Array()
		for i in range(points.size()-1):
			for j in 14:
				dense.append(points[i].cubic_interpolate(points[i+1],points[maxi(i-1,0)],
						points[mini(i+2,points.size()-1)],float(j)/14.0))
		dense.append(points[-1])
		return dense


	func _shift(p: PackedVector2Array, offset: float) -> PackedVector2Array:
		var q := PackedVector2Array()
		for i in p.size():
			var d := p[mini(p.size()-1,i+1)]-p[maxi(0,i-1)]
			q.append(p[i]+d.orthogonal().normalized()*offset)
		return q


	func _water() -> void:
		var stream := _curve([Vector2(1830,166),Vector2(1730,300),Vector2(1540,400),
				Vector2(1300,360),Vector2(1070,431),Vector2(880,640),Vector2(866,835),
				Vector2(952,940),Vector2(1027,1010),Vector2(1078,1132),Vector2(1082,1230),
				Vector2(955,1380),Vector2(720,1490),Vector2(618,1690),Vector2(665,1796)])
		for d: float in [-94,94,-84,84]:
			_line(_shift(stream,d),Color("ad976b"),1.8)
		_line(stream,STREAM,119)
		_line(stream,WATER,110)
		for j in 3:
			var weight := -46.0+46.0*j
			var path := _shift(stream,weight)
			_line(path,Color("abc0a9"),1.7)
			for i in range(1,path.size()-1):
				if _rng.randf()>0.44:
					var v := Vector2(_rng.randf_range(-15,15),_rng.randf_range(-7,7))
					draw_line(path[i]+v,path[i+1]+v,Color("bed1b8"),1.5)


	func _road(points: PackedVector2Array, major := false) -> void:
		var p := _curve(points)
		if major:
			for i in range(1,p.size(),4):
				var v := (p[i]-p[i-1]).normalized().orthogonal()
				draw_line(p[i]-v*16,p[i]+v*16,INK,2)
			_line(p,INK,21)
			_line(p,ROAD,12)
		else:
			_line(p,PAPER,10)
			_line(p,INK,5)


	func _banks() -> void:
		_road([Vector2(117,1210),Vector2(360,1204),Vector2(527,1130),Vector2(750,1050),
				Vector2(952,940),Vector2(1184,811),Vector2(1507,715),Vector2(1734,695),
				Vector2(2189,487),Vector2(2602,414)],true)
		_road([Vector2(370,166),Vector2(456,535),Vector2(518,866),Vector2(527,1130),
				Vector2(384,1352),Vector2(406,1796)])
		_road([Vector2(2602,1280),Vector2(2150,1150),Vector2(1880,978),Vector2(1734,695)])
		_road([Vector2(1184,811),Vector2(1358,1060),Vector2(1476,1480),Vector2(1584,1796)])
		_water()
		var p := Vector2(952,940)
		for s: float in [-1,1]:
			draw_set_transform(p,-0.509)
			var box := Rect2(-88,-26,68,52) if s<0 else Rect2(26,-26,62,52)
			draw_rect(box,INK,true)
			draw_rect(box.grow(-6),PAPER,true)
			for j in range(35,82,11):
				draw_line(Vector2(j*s,-25),Vector2(j*s,25),INK,3)
			draw_line(Vector2(s*87,-31),Vector2(s*87,31),INK,7)
			for h: float in [-27,27]:
				draw_line(Vector2(87*s,h),Vector2(111*s,h*1.35),INK,4)
			draw_set_transform(Vector2.ZERO)
			draw_line(p+Vector2(-28,s*30),p+Vector2(28,-s*30),RUST,9,true)
		_willow()


	func _willow() -> void:
		var mooring := Vector2(1136,1124)
		draw_set_transform(mooring,0.09)
		var boat := PackedVector2Array([Vector2(-30,-38),Vector2(-18,-29),Vector2(-12,1),
			Vector2(-17,35),Vector2(-40,35),Vector2(-47,1),Vector2(-42,-29)])
		draw_colored_polygon(boat,PAPER)
		boat.append(boat[0])
		_line(boat,INK,5)
		for h: float in [-9,12]:
			draw_line(Vector2(-44,h),Vector2(-15,h),INK,5)
		draw_line(Vector2(-27,-36),Vector2(38,23),INK,3)
		draw_set_transform(Vector2.ZERO)
		var tree := mooring+Vector2(44,-39)
		draw_line(tree+Vector2(-7,68),tree+Vector2(-2,4),INK,13,true)
		for i in range(-4,5):
			var end := tree+Vector2(i*12,32+_rng.randf_range(-15,8))
			var crest := tree+Vector2(i*10,-32+absf(i)*2)
			var stem := _curve([tree+Vector2(0,20),crest,end-Vector2(0,27),end])
			_line(stem,PINE,8)
			_line(stem+PackedVector2Array([end+Vector2(0,5)]),INK,2)

	func _relief(c: Vector2, width: float, height: float, rings: int, rotation_angle: float) -> void:
		var phase := _rng.randf_range(0,TAU)
		var rot := Transform2D(rotation_angle,c)
		for j in range(2,rings+2):
			var points := PackedVector2Array()
			for i in 121:
				var a := i*TAU/120.0
				var radius := float(j)/(rings+1)*(0.86+0.078*cos(a*3+phase)+0.048*sin(5*a))
				var peak := Vector2(width*cos(a),height*sin(a))*radius
				points.append(rot*(peak + Vector2(17*cos(j*0.52),6*sin(j*0.66))))
			_line(points,Color("be996e") if j%4 else Color("af8050"),2.0 if j%4 else 3.5)
		draw_circle(c,5,INK)
		_text(str(_rng.randi_range(95,164))+",2",c+Vector2(45,-2),23,INK,0,false)


	func _forest(c: Vector2, w: float, h: float) -> void:
		var phase := _rng.randf_range(0,TAU)
		var points := PackedVector2Array()
		for i in 60:
			var a := i*TAU/60
			var r := 0.88+0.051*sin(4*a+phase)+0.05*cos(7*a)+_rng.randf_range(-0.035,0.035)
			points.append(c+Vector2(w*cos(a),h*sin(a))*r)
		draw_colored_polygon(points,GROVE)
		for pos in points:
			draw_circle(pos,2.1,PINE)
		for i in int(w*h/451.0):
			var theta := _rng.randf_range(0,TAU)
			var radius := 0.765*sqrt(_rng.randf())
			var root := c+Vector2(w*cos(theta),h*sin(theta))*radius
			if i%6==0:
				draw_line(root+Vector2(0,-12),root+Vector2(0,10),PINE,2.7)
				for dy in [-13,-7,0]:
					_line([root+Vector2(-9,dy+8),root+Vector2(0,dy),root+Vector2(9,dy+8)],PINE,2.5)
			elif i%4==0:
				draw_arc(root,5,0,TAU,8,PINE,2)
			else:
				draw_line(root,root+Vector2(7,-7),Color("536048"),1.9)


	func _village(start: Vector2, rows: int, direction: float) -> void:
		draw_set_transform(start,direction)
		for i in rows:
			var p := Vector2(0,38*i)
			for s: float in [-1,1]:
				var w := _rng.randf_range(19,38)
				draw_rect(Rect2(p+Vector2(46*s-w*0.5,-8),Vector2(w,_rng.randi_range(12,21))),INK)
				if _rng.randf()<0.57:
					draw_rect(Rect2(p+Vector2(75*s,-2),Vector2(14,15)),RUST)
				draw_line(p+Vector2(24*s,18),p+Vector2(87*s,18),INK,1.8)
		draw_set_transform(Vector2.ZERO)


	func _rose(c: Vector2, s: float) -> void:
		draw_set_transform(c,0,Vector2.ONE*s)
		for r: float in [40,89,95]:
			draw_arc(Vector2.ZERO,r,0,TAU,80,INK,2.3,true)
		for i in 48:
			var ray := Vector2.UP.rotated(i*TAU/48)
			draw_line(ray*76,ray*88,INK,3 if i%3==0 else 1.6,true)
		for i in 8:
			var dir := Vector2.UP.rotated(i*TAU/8)
			var end := dir*(119 if i%2==0 else 68)
			var side := dir.orthogonal()*(14 if i%2==0 else 8)
			draw_colored_polygon(PackedVector2Array([side,end,Vector2.ZERO]),INK)
			draw_colored_polygon(PackedVector2Array([-side,end,Vector2.ZERO]),PAPER)
			_line([side,end,-side],INK,3)
		draw_circle(Vector2.ZERO,11,PAPER)
		draw_circle(Vector2.ZERO,7,RUST)
		draw_set_transform(Vector2.ZERO)
		_text("С",c-Vector2(0,150*s),int(42*s),INK)


	func _frame() -> void:
		draw_rect(Rect2(CORNER,Vector2(H*7,V*5)),INK,false,5)
		draw_rect(Rect2(CORNER,Vector2(H*7,V*5)).grow(10),INK,false,1.7)
		for i in 8:
			var x := CORNER.x+i*H
			if i>0 and i<7:
				draw_line(Vector2(x,166),Vector2(x,1796),Color("423a358b"),2,true)
			if i==7:
				continue
			var id := "BCDEFGH"[i]
			for z in [134,1830]:
				_text(id,Vector2(x+H/2.0,z),39,RUST if i==2 else INK)
				for k in range(0,10,2):
					var y := 164 if z<166 else 1792
					draw_rect(Rect2(x+H*0.1*k,y,H*0.1,10),INK)
		for i in 6:
			var y := CORNER.y+i*V
			if i>0 and i<5:
				draw_line(Vector2(117,y),Vector2(2602,y),Color("423a358b"),2,true)
			if i==5:
				continue
			for x in [57,2657]:
				_text(str(39+i),Vector2(x,y+V/2.0),43,RUST if i==2 else INK)
				for k in range(0,10,2):
					var px := 117 if x<117 else 2592
					draw_rect(Rect2(px,y+V*0.1*k,10,V*0.1),INK)
		_text("ЛИСТ  VII",Vector2(252,66),39)
		_text("О  Л  Ь  Х  О  В  К  А",Vector2(1360,61),60)
		_text("1  :  25 000",Vector2(2440,68),41)
		# A kilometre is 40 mm at 1:25 000, or 160 texels on this sheet.
		for i in 8:
			draw_rect(Rect2(1040+i*80.0,1860,80,12),INK,i%2==0,-1 if i%2==0 else 2)
		for i in 5:
			_text(str(i) if i<4 else "4 км",Vector2(1040+160*i,1890),21,INK,0,false)
		_text("р. Ольха   /   южный берег",Vector2(366,1873),33)
		_rose(Vector2(2367,1559),1.0)


	func _cover() -> void:
		draw_rect(Rect2(2720,0,1360,1920),Color("bbab84"))
		draw_rect(Rect2(2833,176,1124,1550),INK,false,7)
		draw_rect(Rect2(2854,196,1082,1510),INK,false,2)
		_text("Л И С Т     V I I",Vector2(3395,331),44,INK,0,false)
		_rose(Vector2(3395,714),1.47)
		_text("ПОЛЕВАЯ КАРТА",Vector2(3395,1022),93,INK,0,false)
		draw_line(Vector2(3020,1124),Vector2(3770,1124),INK,3)
		_text("О  Л  Ь  Х  О  В  К  А",Vector2(3395,1237),57,INK,0,false)
		_text("1  :  25 000",Vector2(3395,1466),46,INK,0,false)
		_text("экз. 03",Vector2(3726,1594),42,RUST,-0.08,false)


	func _draw() -> void:
		_rng.seed = 481941
		draw_rect(Rect2(0,0,4080,1920),PAPER)
		_relief(Vector2(573,614),440,313,10,0.4)
		_relief(Vector2(522,1455),340,235,8,-0.3)
		_relief(Vector2(1508,1155),429,374,11,-0.32)
		_relief(Vector2(2083,960),486,395,10,0.24)
		_relief(Vector2(2040,435),301,206,6,-0.4)
		_forest(Vector2(304,405),166,212)
		_forest(Vector2(902,305),373,126)
		_forest(Vector2(298,990),172,223)
		_forest(Vector2(1422,574),268,138)
		_forest(Vector2(2082,543),400,260)
		_forest(Vector2(2353,864),225,166)
		_forest(Vector2(1639,1507),470,246)
		_forest(Vector2(1202,1506),168,101)
		_forest(Vector2(402,1429),244,129)
		_banks()
		_village(Vector2(455,548),5,-0.156)
		_village(Vector2(1778,849),5,-0.54)
		_text("ур. Дубки",Vector2(1534,1518),43,PINE)
		_text("лесн.",Vector2(1420,980),29)
		_text("кл.",Vector2(975,614),29)
		draw_rect(Rect2(0,0,2720,166),PAPER)
		draw_rect(Rect2(0,1796,2720,124),PAPER)
		_frame()
		_text("р. Ольха",Vector2(992,1284),41,STREAM,-1.03)
		_text("ст. переправа",Vector2(685,771),41,INK,-0.23)
		_text("D-41",Vector2(1199,934),59,RUST,-0.13)
		_text("ива",Vector2(1263,1172),39,INK,-0.18)
		_text("Ольховка",Vector2(605,531),49,INK,-0.12)
		_text("Лесопилка",Vector2(1963,822),52,INK,-0.18)
		_cover()
