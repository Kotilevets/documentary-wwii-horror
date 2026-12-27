extends "res://src/rendering/village_people.gd".Pattern
## Tailored sections share the thirteen bones and one indexed draw call.
## Cloth coordinates live on the rest surface. Don't tie print or dirt
## to the camera or to the world as people talk, turn or lift their arms.
const FACES := preload("res://src/rendering/street_portrait.gd")
const Needle := preload("res://src/rendering/cloth83.gd")
const HAND := Color(.351,.213,.148,.665)
const LEATHER := Color(.059,.038,.025,.954)
const METAL := Color(.201,.165,.102,.958)
const LINEN := Color(.491,.391,.271)
const BLACK := Color(.022,.019,.016)
const HAIR := Color(.054,.029,.017,.899)
const PALETTE := {
	"grandma":[Color(.081,.059,.042),Color(.465,.369,.254)],
	"mother":[Color(.081,.128,.116),Color(.227,.075,.042)],
	"teacher":[Color(.054,.061,.071),Color(.226,.167,.128)],
	"girl":[Color(.158,.059,.047),Color(.406,.305,.185)],
	"boy":[Color(.163,.132,.093),Color(.076,.061,.042)],
	"neighbour":[Color(.093,.069,.055),Color(.141,.118,.098)],
	"guard":[Color(.061,.076,.064),Color(.061,.069,.056)],
	"father":[Color(.074,.112,.099),Color(.082,.069,.054)]
}
# Local identity, not a reconstruction of named witnesses. Keep the
# schoolchildren's clothes consistent between October and the return.
const WARDROBE := {
	"Лиза":[Color(.124,.077,.06),Color(.324,.262,.155)],
	"Дуня":[Color(.194,.151,.093),Color(.492,.344,.212)],
	"Митя":[Color(.128,.127,.097),Color(.162,.091,.053)],
	"Вера":[Color(.089,.107,.099),Color(.217,.084,.049)],
	"Сашка":[Color(.183,.132,.071),Color(.058,.051,.041)],
	"Егор":[Color(.107,.102,.069),Color(.086,.072,.062)],
	"Мельник":[Color(.153,.132,.111),Color(.139,.113,.082)],
	"Нюра":[Color(.364,.289,.188),Color(.534,.462,.331)],
	"Тётя Поля":[Color(.063,.074,.077),Color(.225,.151,.122)]
}
var person := ""
var young := false
var which := 0
var light := false
var name_tag := ""
var head_wrap := false
var sewing_hem := false


func point(at: Vector3, normal: Vector3, uv: Vector2, c: Color) -> void:
	if sewing_hem:
		var drop := clampf((.02-at.y)*2.97,.0,1.)
		var portion := drop*smoothstep(.019,.087,-at.z)
		surface.set_bones(PackedInt32Array([0,2,0,0]))
		surface.set_weights(PackedFloat32Array([1.-portion,portion,.0,.0]))
	super.point(at,normal,uv,c)


func sew(id: String, cut: int, quality: int, wardrobe := "", summer := false) -> ArrayMesh:
	person = id
	name_tag = wardrobe
	fine = quality>0
	which = cut
	guard = person=="guard"
	young = person in ["boy","girl"]
	kerchief = person in ["grandma","mother","girl"]
	head_wrap = person in ["grandma","mother"] or name_tag in ["Нюра","Дуня","Вера","Сторожиха","Женщина с рынка","Женщина с подводы"]
	light = summer and not guard
	role = 0 if guard else 1
	var colors: Array = WARDROBE.get(name_tag,PALETTE[id])
	coat = colors[0]*(.89+.09*cut)
	scarf = colors[1]*(1.09-.09*cut)
	if light and not kerchief and person!="teacher":
		coat = coat.lerp(LINEN,.31 if person=="boy" else .62)
	coat.a = .785 if light and (young or kerchief) else .854 if not light and person in ["father","boy","neighbour"] else 1.
	scarf.a = .711 if head_wrap and person!="grandma" else .789 if person in ["boy","grandma"] else 1.
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_bind(0)
	sewing_hem = not guard
	if guard:
		_jacket()
		_webbing()
	else:
		_dress()
	sewing_hem = false
	_bind(1)
	_head()
	if guard:
		_bind(2)
		_sling()
	for j in 2:
		_limb(j)
	return surface.commit()


func _loft(rows: Array, cloth: Color, steps: int, seam := -1, cut := Needle.Cut.BINDING) -> void:
	var n := steps if fine else maxi(10,roundi(steps*.56))
	Needle.shape(self,rows,cloth,n,seam,cut,.42*which+.15*float(name_tag.hash()%5))


func _button(p: Vector3, r: float) -> void:
	egg(p,Vector3(r,r,.0036),BLACK,Vector3.ZERO,10)
	egg(p+Vector3.FORWARD*.0028,Vector3(.68*r,.68*r,.0024),METAL.darkened(.29),Vector3.ZERO,8)
	if fine:
		tube(p+Vector3(-.003,0,-.005),p+Vector3(.003,0,-.005),.00084,LINEN,.00084,5)


func _dress() -> void:
	var skirt := kerchief or person=="teacher"
	var hem := (-.376 if young else -.461) if skirt else (-.113 if light else -.149)
	var width := (.234 if young else .249) if skirt else .197
	var depth := .203 if skirt else .164
	var trim := coat.darkened(.34)
	var body := [[hem,width,depth,.016,.018],[hem+.009,width+.002,depth+.003,.016,.018],
		[hem+.036,width-.003,depth,.015,.017]]
	if skirt:
		body.append([-.216,.22,.186,.011,.014])
	body.append_array([[-.069,.197,.166,.006,.008],[-.029,.192,.153,.006,.009],
		[.034,.183,.148,.0,.009],[.074,.159,.138,.0,.003],[.102,.154,.132,.0,.003],
		[.124,.162,.136,.0,.008],[.139,.166,.139,.0,.008],[.153,.171,.143,.0,.006],
		[.169,.17,.143,-.003,.009],[.186,.168,.141,-.003,.005],[.208,.167,.147,-.005,.006],
		[.235,.17,.151,-.008,.005],[.262,.172,.153,-.009,.006],[.296,.175,.151,-.011,.005],
		[.333,.177,.146,-.012,.003],[.355,.183,.143,-.011,.004],[.378,.188,.139,-.011,.004],
		[.402,.195,.134,-.01,.003],[.427,.202,.128,-.009,.004],[.456,.213,.12,-.005,.004],
		[.485,.212,.11,.0,.002],[.509,.189,.099,.0,.003],[.527,.14,.088,.0,.002],
		[.54,.086,.07,.0,.0],[.541,.055,.056,.0,.0]])
	_loft(body,coat,56,1,Needle.Cut.JACKET)
	var under := coat.darkened(.66)
	egg(Vector3(.0,hem+.01,.016),Vector3(width*.98,.013,depth),under,Vector3.ZERO,15)
	tube(Vector3(.0,.51,.0),Vector3(.0,.655,-.029),.053,HAND.darkened(.29),.052,16)
	var facing := LINEN.darkened(.19) if person=="teacher" or (young and light) else trim
	_loft([[.477,.116,.111,-.015,.002],[.499,.11,.107,-.016,.002],
		[.523,.094,.084,-.014,.002],[.548,.081,.069,-.011,.002],
		[.555,.072,.062,-.011,.002],[.55,.048,.057,-.016,.002]],facing,37,4)
	if light or person not in ["mother","grandma"]:
		Needle.tailored_collar(self,facing.darkened(.31),facing)
	var centre := .038 if not skirt and light else .005
	var previous := Vector3(centre,.477,-.134)
	for i in 5:
		var z: float = [-.136,-.159,-.17,-.16,-.145][i]
		var p := Vector3(centre,.465-i*.085,z)
		rail(previous,p,.024,.004,coat.darkened(.185))
		_button(p+Vector3.FORWARD*.005,.007 if light else .009)
		if fine:
			for side: float in [-1.,1.]:
				var offset := Vector3(.009*side,0.,-.003)
				Needle.cord(self,[previous+offset,p+offset],[.00094,.00094],coat.lightened(.022),4)
		previous = p
	if skirt:
		if person=="teacher" and not head_wrap:
			_book()
		elif person in ["mother","grandma"]:
			if head_wrap and not light:
				Needle.shoulder_wrap(self,scarf)
			if name_tag in ["Лиза","Женщина из шалаша","Женщина с подводы"]:
				_pockets()
			else:
				_apron()
		elif not light:
			_pockets()
		if young:
			_loft([[.084,.166,.143,.0,.002],[.113,.168,.146,.0,.003]],trim,35,0)
		return
	if not light:
		_pockets()
	# Narrow adult belt or woven child's tie.
	if person=="boy" and not light:
		return
	var belt := Color(.127,.047,.021,.78) if light else LEATHER
	_loft([[.083,.165,.146,0,.0],[.087,.167,.148,0,.0],[.115,.168,.149,0,.0],[.121,.167,.147,0,.0]],belt,38,1)
	if light:
		rail(Vector3(-.09,.106,-.13),Vector3(-.114,-.099,-.164),.028,.009,belt)
	else:
		box(Vector3(.0,.101,-.15),Vector3(.06,.046,.008),METAL)
		box(Vector3(.0,.101,-.156),Vector3(.048,.03,.004),LEATHER)


func _pockets() -> void:
	for s: float in [-1.,1.]:
		var grid := []
		var tones := []
		var uv := []
		var n := 9 if fine else 5
		for j in 8:
			var line := PackedVector3Array()
			var colors := PackedColorArray()
			var coords := PackedVector2Array()
			var y: float = [-.07,-.064,-.037,-.009,.028,.031,.038,.071][j]
			for i in n+1:
				var u := float(i)/n
				var x := lerpf(.043,.149,u)
				var fall := (1.-y*10.)*.006
				var rad := sqrt(1.-pow(x/(.19+fall),2.))
				var lip := .009 if j==5 else .006 if j==6 else .0
				var z := -.168*rad-fall-.004*sin(PI*u)-lip
				var edge := .007*pow(absf(2.*u-1.),6.)
				line.append(Vector3(x*s,y+.009*u+(edge if j<2 else .0),z))
				colors.append(coat.darkened(.29 if j==4 else .06 if j>4 else .14))
				coords.append(Vector2(u*.126,y))
			grid.append(line)
			tones.append(colors)
			uv.append(coords)
		Needle.panel(self,grid,tones,uv,s<0.)
		var path := PackedVector3Array()
		for j in range(6,-1,-1):
			path.append(grid[j][0])
		path.append_array(grid[0].slice(1,n))
		for j in 7:
			path.append(grid[j][n])
		var widths := []
		widths.resize(path.size())
		widths.fill(.0014)
		Needle.cord(self,path,widths,coat.lightened(.021),5)
		_button(grid[6][n>>1]+Vector3.FORWARD*.004,.0064)


func _book() -> void:
	var axes := Basis.from_euler(Vector3(.19,.0,-.214))
	var p := Vector3(.134,.252,-.167)
	box(p,Vector3(.151,.216,.026),Color(.039,.071,.068),axes)
	box(p+axes*Vector3(.002,.0,-.002),Vector3(.151,.21,.019),LINEN,axes)
	box(p+axes*Vector3(.0,.045,-.014),Vector3(.081,.042,.002),LINEN,axes)
	for i in 3:
		box(p+axes*Vector3(.0,.054-i*.009,-.016),Vector3(.061,.002,.001),LEATHER,axes)


func _apron() -> void:
	var linen := coat.lightened(.107 if person=="grandma" else .063)
	linen.a = 1.
	var rows := [[-.35,.188,.207,.008],[-.332,.188,.207,.008],
		[-.326,.187,.209,.009],[-.288,.191,.202,.009],[-.088,.158,.17,.004],
		[.044,.14,.158,.004],[.069,.135,.146,.002]]
	var grid := []
	var tones := []
	var coords := []
	var n := 40 if fine else 22
	for k in rows.size():
		var line := PackedVector3Array()
		var tint := PackedColorArray()
		var pattern := PackedVector2Array()
		for i in n+1:
			var t := 2.*i/n-1.
			var p := _apron_pt(rows[k],t)
			p.y += .005*sin(4.*t)*smoothstep(.0,.35,-p.y)
			if k==rows.size()-1:
				p.z = -.159*sqrt(1.-.6*t*t)
			else:
				p.z -= .006
			line.append(p)
			var shade := scarf.darkened(.36) if k in [1,2] else linen
			shade.a = 1.
			tint.append(shade.darkened(.049*sin(t*16.+p.y*4.)))
			pattern.append(Vector2(t*.183,p.y))
		grid.append(line)
		tones.append(tint)
		coords.append(pattern)
	Needle.panel(self,grid,tones,coords)
	_loft([[.039,.188,.19,.0,.001],[.044,.19,.195,.0,.001],[.071,.177,.169,.0,.002]],linen,37,0)
	for s: float in [-1.,1.]:
		rail(Vector3(.0,.061,.17),Vector3(s*.091,-.135,.194),.028,.014,linen)


func _apron_pt(r: Array, t: float) -> Vector3:
	var y: float = r[0]
	return Vector3(r[1]*t,y,r[3]-r[2]*sqrt(1.-.741*t*t)-.009*sin(t*16.+y*4.)-.025)


func _webbing() -> void:
	for s: float in [-1.,1.]:
		var strap := Vector3(.138*s,.317,-.127)
		box(strap,Vector3(.041,.032,.011),METAL.darkened(.36))
		box(strap+Vector3.FORWARD*.006,Vector3(.031,.018,.006),LEATHER)
		for j in 3:
			var p := Vector3((.104+.037*j)*s,.123,-.164)
			box(p,Vector3(.034,.079,.025),LEATHER)
			box(p+Vector3(0,.022,-.013),Vector3(.036,.024,.008),BLACK)
			_button(p+Vector3(.0,.011,-.017),.0042)


func _head() -> void:
	if guard:
		FACES.mount(self,1 if which!=2 else 4,1.,false,false,person,fine)
		var iron := Color(.044,.051,.041)
		Needle.helmet(self,iron)
		for s: float in [-1.,1.]:
			Needle.chinstrap(self,s,BLACK)
			egg(Vector3(.114*s,.081,.012),Vector3(.01,.009,.009),LEATHER,Vector3.ZERO,9)
		return
	var style := 2 if person=="grandma" else 3 if young else 4 if person=="teacher" else which
	if name_tag in ["Дуня","Митя","Вера","Лиза","Егор"]:
		style = 0 if young else 1
	var size := 1.106 if young else 1.
	FACES.mount(self,style,size,young,kerchief,person,fine)
	var hair := HAIR.lightened(.011*which)
	if name_tag in ["Митя","Сашка"]:
		hair = Color(.163,.093,.041,.901)
	if name_tag=="Мельник":
		hair = Color(.216,.187,.149,.901)
	if person=="grandma":
		hair = Color(.213,.184,.146,.9)
	if head_wrap:
		Needle.hairline(self,size,hair,true,person=="grandma")
		Needle.scarf_front(self,scarf,size)
		return
	egg(Vector3(.0,.042,.045)*size,Vector3(.095,.111,.089)*size,hair,Vector3.ZERO,16)
	if person in ["boy","father"] and name_tag!="Сашка":
		Needle.hairline(self,size,hair,true,false)
		_flat_cap(size)
		return
	Needle.hairline(self,size,hair,false,false)
	egg(Vector3(.0,.082,.016)*size,Vector3(.097,.066,.104)*size,hair,Vector3(.116,.0,.0),22)
	for s: float in [-1.,1.]:
		egg(Vector3(.088*s,.046,.026)*size,Vector3(.012,.061,.061)*size,hair,Vector3(.0,.0,.093*s),14)
		if person=="girl":
			for i in 11:
				var p := Vector3((.103+.004*sin(i*PI*.54))*s,.025-.024*i,.044+.003*i)
				egg(p,Vector3(.024,.043,.027),hair,Vector3(.0,.0,s*(.42 if i%2 else -.42)),11)
			var bow := Vector3(.103*s,-.199,.068)
			for k: float in [-1.,1.]:
				egg(bow+Vector3(.021*k,.005*k,.0),Vector3(.026,.013,.014),scarf,Vector3(.0,.0,.4*k),10)
		elif person=="neighbour" and name_tag!="Мельник":
			for i in 5:
				var p := Vector3(.005+i*.0066,-.036-.0008*i-.00032*i*i,-.114+.00061*i*i)
				p.x *= s
				egg(p,Vector3(.011,.005,.006),hair,Vector3(.0,-.19*s,-.134*i*s),10)
				if fine:
					for k in 4:
						var w := p+Vector3((k-2.)*.0019*s,.002,-.006)
						Needle.cord(self,[w,w+Vector3(s*.004,-.003,.0),w+Vector3(s*.006,-.007,.001)],
							[.0013,.001,.00032],hair.lightened(.006*k),4)
		elif person=="teacher" and not head_wrap:
			var ring := Vector3(.036*s,.012,-.122)
			var last := ring+Vector3(.024*s,.0,.0)
			for i in range(1,21):
				var a := TAU*i/20.
				var next := ring+Vector3(.024*s*cos(a),.021*sin(a),.0)
				tube(last,next,.0017,METAL,.0017,6)
				last = next
			tube(last,Vector3(s*.094,.024,-.004),.0019,METAL,.0019,6)
			tube(Vector3(.012*s,.018,-.122),Vector3(.0,.02,-.128),.002,METAL,.002,6)

func _flat_cap(size: float) -> void:
	var textile := scarf
	textile.a = .782 if person=="boy" else 1.
	var peak := Vector3(.0,.054,-.101)*size
	egg(peak,Vector3(.093,.01,.066)*size,textile.darkened(.36),Vector3(-.159,.0,0),18)
	egg(Vector3(.0,.094,-.006)*size,Vector3(.116,.065,.143)*size,textile,Vector3(-.211,.0,-.04),23)
	tube(Vector3(.0,.047,.0)*size,Vector3(.0,.066,.0)*size,.105*size,textile.darkened(.33),.112*size,26)
	var top := Vector3(0,.158,-.022)*size
	egg(top,Vector3(.008,.005,.008),LEATHER,Vector3.ZERO,10)
	for i in 7:
		var a := i*TAU/7.
		var last := top
		for j in 8:
			var t := (j+1)*.201
			var p := Vector3(.116*cos(a)*sin(t),.066*cos(t),.144*sin(a)*sin(t))
			p = (Basis.from_euler(Vector3(-.211,.0,-.04))*p+Vector3(.0,.094,-.006))*size
			tube(last,p,.00115,textile.darkened(.39),.00116,5)
			last = p


func _limb(j: int) -> void:
	var side := 2.*j-1.
	_bind(3+j*2)
	Needle.sleeve(self,side,coat,light,person in ["boy","father","neighbour"])
	Needle.hand(self,side,LEATHER if guard else HAND,guard or person=="teacher" and j==1)
	_bind(7+3*j)
	var legs := Color(.061,.056,.049) if guard else Color(.071,.058,.051) if kerchief or person=="teacher" else Color(.087,.073,.053)
	_loft([[-.408,.065,.067,0,.002],[-.371,.077,.075,0,.003],[-.332,.079,.084,0,.003],
		[-.267,.079,.078,0,.003],[-.214,.084,.085,0,.004],[-.149,.091,.087,0,.004],
		[-.083,.095,.089,0,.003],[.03,.095,.086,0,.003]],legs,20,1,Needle.Cut.LEG)
	_bind(8+3*j)
	egg(Vector3.ZERO,Vector3(.077,.075,.075),legs,Vector3.ZERO,10)
	_loft([[-.311,.062,.063,0,.002],[-.238,.073,.073,0,.003],[-.218,.08,.08,0,.005],
		[-.202,.074,.075,0,.005],[-.18,.081,.081,0,.004],[-.116,.081,.081,0,.003],
		[-.053,.079,.075,0,.004],[.023,.074,.074,0,.002]],legs,22,3,Needle.Cut.LEG)
	var boot := .091 if guard else .32 if light else .24
	tube(Vector3.DOWN*boot,Vector3.DOWN*.419,.073,LEATHER,.061,17)
	tube(Vector3.DOWN*.355,Vector3.DOWN*.37,.07,LEATHER.darkened(.28),.068,15)
	tube(Vector3.DOWN*boot,Vector3.DOWN*(boot+.019),.081,BLACK,.077,12)
	_bind(9+3*j)
	egg(Vector3(.0,-.021,-.054),Vector3(.062,.059,.13),LEATHER,Vector3(.12,.0,.0),12)
	egg(Vector3(.0,-.061,-.059),Vector3(.066,.019,.132),BLACK,Vector3.ZERO,12)
	box(Vector3(.0,-.067,.014),Vector3(.112,.023,.1),BLACK)
	if young and fine:
		for i in 3:
			var z := -.075-i*.021
			tube(Vector3(-.033,.035-i*.003,z),Vector3(.034,.033-i*.003,z-.012),.0025,LEATHER.lightened(.054),.0025,6)
