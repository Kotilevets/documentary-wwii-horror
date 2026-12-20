extends "res://src/rendering/courier_boy.gd"
## A seated figure. Use the same wool lofts, closed rings and portrait rig
## as the boy. All non-moving layers of clothing share one draw surface.
const JACKET := Color(.161,.126,.094,.23)
const SEAM := Color(.082,.059,.045,.28)
const SHAWL := Color(.503,.396,.269,.56)
const RIBBON := Color(.183,.114,.078,.56)
const BINDING := Color(.51,.395,.271,.32)
const RUG := Color(.272,.189,.132,.685)
const SKIRT := Color(.094,.079,.064,.27)
const GLOVE := Color(.218,.157,.108,.21)
const TIMBER := Color(.196,.126,.074,.97)
const FRINGE := Color(.57,.463,.329,.29)
const WEAVE := """
shader_type spatial;
render_mode cull_disabled;
varying vec3 p;
void vertex(){ p = VERTEX*1000.; }
void fragment(){
	float seed=fract(52.982*fract(dot(floor(p),vec3(.06711,.00583,.12615))))-.5;
	float thread=sin(p.x*2.01+p.z*.55+.62*cos(p.y*1.64))*sin(p.y*1.32);
	float rim=pow(1.-max(0.,dot(VIEW,NORMAL)),2.);
	vec3 c=COLOR.rgb*(1.+seed*.19+thread*.084);
	ROUGHNESS=.88;
	if(COLOR.a>.94){
		float knot=p.z+sin(p.x*.022)*2.+sin(p.y*.07)*3.;
		float ring=length(vec2(knot,p.y-411.));
		c*=.79+.14*cos(ring*.91)+.13*cos(ring*.28)+.08*sin(4.5*ring);
	}else if(COLOR.a>.79){
		c*=.84+.17*cos(p.y*.73+p.x*1.36+p.z*.89);
		ROUGHNESS=.58;
	}else if(COLOR.a>.62){
		vec2 uv=vec2(p.x+p.y*.47+.23*p.z,p.y-.47*p.x+p.z*.51);
		vec2 gap=abs(fract(uv*.014+.5)-.5);
		vec2 light=1.-smoothstep(vec2(.055),vec2(.078),gap);
		vec2 dark=1.-smoothstep(vec2(.008),vec2(.026),abs(gap-.14));
		c*=1.+.32*(light.x+light.y)-.27*(dark.x+dark.y);
	}else if(COLOR.a>.5){
		// Little woven rosettes on the kerchief.
		vec2 v=fract(vec2(p.x+p.z*.67,p.y-p.z*.57)*.041)-.5;
		float petals=cos(5.*atan(v.y,v.x));
		c*=1.-.36*(1.-smoothstep(.1,.15,length(v)+.043*petals));
	}else{ c*=1.+.29*rim; }
	ALBEDO=c;
}"""
const FACE_ADULT := """
shader_type spatial;
uniform float blink;
uniform float speech;
uniform float smile;
uniform vec2 look;
varying vec3 q;
varying float seam;
void vertex(){
	q=VERTEX*1000.;
	float x=abs(q.x);
	float front=smoothstep(38.,84.,-q.z);
	float u=q.x/32.7;
	seam=q.y+42.+1.1*u+2.69*u*u;
	float mouth=front*(1.-smoothstep(21.,45.,x));
	float lip=mouth*exp(-pow(.071*abs(seam),2.));
	float jaw=max(front*(1.-smoothstep(-87.,-56.,q.y)),lip*(1.-smoothstep(-1.,.9,seam)));
	float cheek=front*exp(-pow(.037*abs(q.y+4.),2.))*smoothstep(21.,47.,x);
	VERTEX.x*=.931-.183*(1.-smoothstep(-96.,-21.,q.y))+.052*cheek;
	VERTEX.z*=.96;
	VERTEX.z+=.006*front*exp(-pow(.038*abs(q.y+3.),2.))*(1.-smoothstep(7.,24.,x))-.002*cheek;
	VERTEX.y*=.92+.081*smoothstep(23.,92.,q.y);
	VERTEX.y+=.005*front*exp(-pow(.085*abs(q.y-43.),2.));
	VERTEX.yz+=vec2(1.1,1.)*UV2*blink;
	VERTEX.y+=.002*smile*cheek+.007*smile*lip*smoothstep(3.,31.,x);
	VERTEX.y-=.011*speech*jaw;
	VERTEX.x*=1.+lip*(.05*smile-.07*speech);
	VERTEX.z+=.0016*speech*jaw;
}
void fragment(){
	float front=smoothstep(35.,79.,-q.z);
	float x=abs(q.x);
	float grain=fract(52.982*fract(dot(floor(q*1.6),vec3(.06711,.00583,.12615))));
	vec3 c=vec3(.485,.325,.223)*(.966+.44*(COLOR.r-COLOR.g)+.064*grain);
	float tired=front*exp(-dot(vec2((x-34.)*.062,(q.y-12.)*.105),vec2((x-34.)*.062,(q.y-12.)*.105)));
	float cheek=front*exp(-pow(.039*abs(q.y+6.),2.))*(.13+.75*smoothstep(19.,41.,x));
	c*=mix(vec3(1.),vec3(1.1,.72,.72),cheek)*(1.-.25*tired);
	float mouth=front*(1.-smoothstep(22.,32.,x));
	c*=mix(vec3(1.),vec3(.79,.45,.48),mouth*(1.-smoothstep(1.2,5.7,abs(seam))));
	float open=mouth*(1.-smoothstep(.72,1.6,abs(seam)));
	c=mix(c,vec3(.044,.012,.006),open*(.49+.5*smoothstep(.0,.15,speech)));
	ROUGHNESS=.72;
	if(COLOR.b>.65){
		vec2 eye=vec2(1.,1.1)*UV*1000.-look;
		float r=length(eye);
		vec3 iris=mix(vec3(.007),vec3(.125,.081,.045),smoothstep(2.9,3.8,r)*(1.-smoothstep(5.5,6.5,r)));
		c=mix(iris,vec3(.622,.563,.497),smoothstep(6.3,7.04,r));
		EMISSION=vec3(.78*(1.-smoothstep(.53,1.45,length(eye-vec2(2.03,1.7)))));
		ROUGHNESS=.26;
	}else if(COLOR.b>.39){
		c=vec3(.064,.037,.024)*(.47+grain);
	}
	ALBEDO=max(vec3(.005),c);
}"""
var _little := Node3D.new()
var _eyes := ShaderMaterial.new()
var _hand := Node3D.new()


func build(quality: int) -> void:
	_fine = quality>0
	_thread.shader = Shader.new()
	_thread.shader.code = WEAVE
	add_child(_body)
	_body.add_child(_head)
	_body.add_child(_little)
	_body.add_child(_hand)
	_face_mesh(_head,_skin,FACE_ADULT,0)
	_face_mesh(_little,_eyes,FACE,3)
	_kerchief()
	_bonnet()
	_seat()
	_winter_coat()
	_sister()


func _face_mesh(parent: Node3D, mat: ShaderMaterial, code: String, variant: int) -> void:
	mat.shader = Shader.new()
	mat.shader.code = code
	var head := MeshInstance3D.new()
	head.mesh = Portrait.make(Shape.SECTIONS.Head,variant)
	head.material_override = mat
	parent.add_child(head)


func _kerchief() -> void:
	_begin()
	# Two waves of hair escaping a tied, patterned square of cotton.
	for side: float in [-1.,1.]:
		_oval(Vector3(.063*side,.051,-.059),Vector3(.027,.041,.055),HAIR,Vector3(.17,0,.42*side))
		for j in 13:
			var start := Vector3(-.007*side,.063+.00195*j,-.097+.0014*j)
			var tip := Vector3((.081+j*.001)*side,.016+.003*j,-.057)
			_curved(start,tip,Vector3(.014*side,.019,-.026),.009,HAIR.lightened(.009*(j%3)),.004)
		_curved(Vector3(.073*side,.043,-.059),Vector3(.083*side,-.061,-.051),
				Vector3(.017*side,-.008,-.027),.011,HAIR,.001)
	# Concentric hoops start at the frame of the face and close at the nape.
	var steps := 68 if _fine else 44
	for j in 17:
		var t := j/16.
		var width := .093+.029*sin(PI*pow(t,.61))-.083*pow(t,8.)
		var height := .097+.055*sin(PI*pow(t,.64))-.096*pow(t,8.)
		for i in steps:
			var a := TAU*i/steps
			var upper := cos(a)
			var side := sin(a)
			var gather := pow(t,1.8)*.004+.002
			var fold := gather*(cos(11.*a+2.*t)+.45*sin(23.*a))
			var z := -.124+.026*side*side+.266*t
			var x := (width+fold)*side*(1.-.35*pow(maxf(0.,-upper),2.)*(1.-t))
			var y := (height+fold)*upper-.012-.012*t-.028*t*t
			var tint := SHAWL
			if j in [0,2]:
				tint = RIBBON
			_st.set_color(tint)
			_st.add_vertex(Vector3(x,y,z))
		if j>0:
			_skin_ring(steps)
		_first += steps
	_oval(Vector3(.008,-.114,-.116),Vector3(.031,.026,.025),SHAWL)
	for side: float in [-1.,1.]:
		var end := Vector3(.069*side,-.212-.031*side,-.115)
		_curved(Vector3(.008,-.105,-.093),end,Vector3(.003*side,.007,-.011),.019,SHAWL,.018)
		_oval(end,Vector3(.025,.053,.009),SHAWL,Vector3(.08,0,.37*side))
	_end(_head)


func _bonnet() -> void:
	_begin()
	for i in 19:
		var u := (i-9.)/9.
		var a := Vector3(.081*u,.062,-.097+.039*u*u)
		_curved(a,a+Vector3(-.013,.008*sin(i)-.031,.002),Vector3(.004,.001,-.012),.011,HAIR,.002)
	for s: float in [-1.,1.]:
		_oval(Vector3(.086*s,-.002,.01),Vector3(.026,.101,.086),BINDING)
		_curved(Vector3(.098*s,-.043,0),Vector3(.107*s,-.127,-.056),Vector3(.016*s,-.006,0),.012,BINDING,.007)
		for i in 7:
			_oval(Vector3(.087*s,.039-i*.014,-.047),Vector3(.014,.022,.017),HAIR,Vector3(.09,.14,.85*sin(i)))
	_form([[.049,.091,.11,0],[.056,.114,.124,.005],[.081,.11,.123,.007],
			[.119,.1,.108,.009],[.145,.069,.081,.016],[.166,.002,.004,.017]],BINDING,.65,42)
	for i in 3:
		var y := .064+.014*i
		_form([[y,.114,.124,.006],[y+.005,.112,.123,.006]],RIBBON,.09,42)
	for i in 12:
		_oval(Vector3(.023*sin(i*2.4),.168,.014+.023*cos(i*2.4)),Vector3(.018,.024,.02),FRINGE)
	_end(_little)


func _seat() -> void:
	_begin()
	for side: float in [-1.,1.]:
		_rod(Vector3(.847*side,-.036,-.068),Vector3(.839*side,.39,-.075),.115,TIMBER,.093,13)
		_rod(Vector3(.84*side,.317,-.247),Vector3(.84*side,.317,.12),.057,TIMBER,.052)
	for i in 3:
		var z := -.18+i*.11
		var y := .407+.002*sin(i)
		var length := 1.051+.028*cos(i*34.)
		_form([[-length,0,0,0],[-length,.042,.068,0],[length,.04,.071,0],[length,0,0,0]],
				TIMBER.lightened(.019*i),.54,10,Vector3(0,y,z),Basis(Vector3.BACK,PI*.5))
		for side: float in [-1.,1.]:
			_oval(Vector3(.84*side,y+.041,z),Vector3(.009,.003,.009),SEAM)
	_rod(Vector3(-.89,.181,-.119),Vector3(.903,.18,-.119),.038,TIMBER)
	# Felt boots and skirt read as one silhouette from a distance.
	for side: float in [-1.,1.]:
		var foot := Vector3(-.078+.079*side,.004,.248-.027*side)
		_form([[-.004,.051,.127,.053],[.012,.058,.131,.048],[.038,.063,.123,.047],
				[.061,.063,.118,.051],[.093,.061,.085,.029],[.122,.059,.069,.009],
				[.184,.064,.069,.018],[.257,.079,.077,.027],[.34,.071,.066,.029]],
				BOOT,.91,26,foot,Basis(Vector3.UP,.068*side))
		_rod(foot+Vector3(.001,.297,.015),foot+Vector3(0,.482,.047),.071,SEAM,.087)
	_form([[.18,.182,.138,.275],[.201,.184,.146,.276],[.237,.18,.135,.283],
			[.327,.152,.121,.297],[.398,.155,.17,.223],[.465,.182,.247,.125],
			[.502,.189,.254,.123],[.539,.167,.217,.107],[.588,.155,.162,.088]],
			SKIRT,1.91,52,Vector3(-.065,0,0))
	_end(self)


func _sleeve(a: Vector3, b: Vector3, cuff: bool) -> void:
	var d := a.distance_to(b)
	var axes := Basis(Quaternion(Vector3.UP,a.direction_to(b)))
	_form([[-.076,.007,.009,0],[-.059,.051,.047,0],[-.015,.074,.074,0],
			[.042,.076,.073,0],[.086,.062,.064,0],[.117,.072,.072,0],
			[d*.61,.067,.069,0],[d-.057,.063,.064,0],[d-.046,.07,.067,0],
			[d-.014,.063,.058,0],[d,.061,.057,0],[d,.012,.012,0]],JACKET,1.19,31,a,axes)
	if cuff:
		_form([[d-.052,.069,.067,0],[d-.007,.065,.061,0],[d,.056,.053,0]],
				SEAM,.64,29,a,axes)


func _winter_coat() -> void:
	_begin()
	var base := Vector3(-.061,0,-.039)
	_oval(Vector3(-.062,1.043,.004),Vector3(.139,.065,.12),RIBBON)
	_oval(Vector3(-.062,1.071,.008),Vector3(.117,.064,.101),SHAWL)
	_form([[.422,.191,.139,.017],[.455,.212,.184,.041],[.488,.226,.269,.129],
			[.518,.213,.276,.112],[.554,.196,.259,.104],[.588,.184,.188,.066],
			[.667,.154,.137,.006],[.747,.149,.135,0],[.827,.162,.148,.004],
			[.928,.171,.144,.006],[.992,.186,.117,.008],[1.023,.154,.111,.012],
			[1.059,.067,.053,.012]],JACKET,1.1,56,base)
	_form([[.67,.158,.147,.004],[.711,.159,.146,.004]],SEAM,.72,42,base)
	# Quilted panels and loops, staggered at the buttonholes.
	for i in 11:
		var a := -.137+i*.028
		_curved(base+Vector3(a,.594,.171-.035*absf(a)*6.),
				base+Vector3(a,.995,.116-.038*absf(a)*6.),
				Vector3(.004,0,-.014),.0033,SEAM,.002)
	for i in 4:
		var p := Vector3(-.103,.943-.089*i,.106-.009*sin(i))
		_oval(p,Vector3(.012,.012,.005),BOOT)
		_rod(p+Vector3(-.005,0,.005),p+Vector3(.005,0,.005),.0017,SHAWL)
	for side: float in [-1.,1.]:
		_oval(Vector3(-.061+.093*side,1.019,.023),Vector3(.061,.043,.12),
				SEAM,Vector3(.32,.21*side,.29*side))
	var right := Vector3(-.442,.818,-.013)
	_sleeve(Vector3(-.225,.958,-.036),right,false)
	_sleeve(right,Vector3(-.39,.916,.195),true)
	var left := Vector3(.34,.772,.07)
	_sleeve(Vector3(.097,.957,-.028),left,false)
	_sleeve(left,Vector3(.255,.726,.364),true)
	_oval(Vector3(.208,.737,.398),Vector3(.095,.043,.039),GLOVE,Vector3(0,.43,-.132))
	_oval(Vector3(.205,.774,.386),Vector3(.056,.02,.024),GLOVE,Vector3(.08,.33,-.51))
	_end(_body)
	_begin()
	# The mother's free hand rests on the shoulder of his coat.
	_oval(Vector3(-.009,.003,.04),Vector3(.047,.028,.063),GLOVE,Vector3(-.04,-.19,0))
	_oval(Vector3(.018,-.009,.04),Vector3(.016,.019,.041),GLOVE,Vector3(.18,.33,0))
	_end(_hand)


func _sister() -> void:
	_begin()
	# Both feet peek out of the crosswise fold over the knees.
	for i in 2:
		var base := Vector3(-.173,.574+i*.073,.28+i*.023)
		_oval(base,Vector3(.076,.037,.039),BOOT,Vector3(0,.39,-.27))
		_oval(base+Vector3(-.035,.019,.018),Vector3(.033,.045,.034),BOOT)
		_rod(base+Vector3(.015,0,0),base+Vector3(.122,.043,.012),.042,KNITTING,.047)
	_form([[.525,.097,.103,0],[.563,.161,.126,.01],[.621,.184,.132,.006],
			[.672,.189,.135,.014],[.742,.169,.127,.005],[.817,.115,.111,0],
			[.852,.095,.107,-.014],[.891,.053,.065,-.012],[.905,.004,.005,-.011]],
			RUG,.85,48,Vector3(-.286,.155,.223),Basis(Vector3.BACK,-.542))
	_form([[.845,.092,.105,.006],[.898,.119,.117,0],[.936,.117,.111,0],[.97,.06,.078,0]],
			FRINGE,.81,35,Vector3(.161,0,.239))
	for i in 2:
		var x := i*.016
		_curved(Vector3(.257,.85-x,.224),Vector3(-.102,.595-x,.343),
				Vector3(.009,-.036,.086),.013,FRINGE,.012)
	_oval(Vector3(.095,.882,.38),Vector3(.029,.042,.031),KNITTING,Vector3(0,.11,.5))
	_oval(Vector3(.111,.887,.399),Vector3(.015,.021,.019),KNITTING)
	# Her fingers still close round the spoon her mother mentions.
	var wood := Color(.244,.128,.063,.97)
	var tip := Vector3(.022,.975,.419)
	_rod(Vector3(.156,.815,.362),tip,.007,wood,.005,11)
	_oval(tip,Vector3(.021,.034,.008),wood,Vector3(.18,.14,.68),24)
	_oval(tip+Vector3(.001,0,.004),Vector3(.016,.027,.005),wood.darkened(.45),Vector3(.18,.14,.68),20)
	_end(_body)


func _blink(t: float, cycle: float) -> float:
	return 1.-smoothstep(.013,.116,absf(fposmod(t,cycle)-cycle*.5))


func pose(t: float, line: int, voice: float, still: bool) -> void:
	var mother_talking := line in [1,3,5,6]
	var reply := voice if mother_talking else 0.
	var breath := sin(t*2.28)
	var watch := .28-.28*cos(t*.74)
	if mother_talking or line==4 or still:
		watch = 0.
	_body.position = Vector3(.002*sin(t*1.63),.004*breath,0)
	_hand.position = Vector3(-.394,.944+.006*sin(t*2.71),.193)
	_head.position = Vector3(-.056,1.172+.001*breath,.013)
	_head.rotation = Vector3(-.067+.153*watch+.037*reply,.01+watch*.28+PI,-.069+.027*breath)
	_skin.set_shader_parameter("blink",_blink(t+1.04,4.1))
	_skin.set_shader_parameter("speech",reply)
	_skin.set_shader_parameter("smile",.346+.17*watch)
	_skin.set_shader_parameter("look",Vector2(.12-1.76*watch,.57-2.32*watch))
	_little.position = Vector3(.185,1.042+.003*breath,.254)
	_little.basis = Basis(Vector3.UP,-.135-.445*watch)*Basis(Vector3.RIGHT,-.073+.132*watch)
	_little.basis *= Basis(Vector3.BACK,.119+.036*breath)*Basis(Vector3.UP,PI)
	_little.scale = Vector3(.79,.785,.783)
	_eyes.set_shader_parameter("blink",_blink(t+2.09,3.47))
	_eyes.set_shader_parameter("speech",voice if line==7 else 0.)
	_eyes.set_shader_parameter("smile",.61+.23*watch)
	_eyes.set_shader_parameter("look",Vector2(1.68*watch,.44-1.84*watch))
