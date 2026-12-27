extends "res://src/rendering/hamlet77_props.gd"
## A piece is baked once, then shared by all visits to the site. Keep the
## school's porch, lettering and stair spacing recognisable from the prologue.


# A few courses remain whitewashed, with the brick showing through.
# Surface markers are baked into the same mesh as the burned timbers.
func _lime(p: Vector3,size: Vector3) -> void:
	for q in 4:
		var b := Basis(Vector3.UP,q*PI*.5)
		var d := size.z if q%2==0 else size.x
		var w := size.x if q%2==0 else size.z
		_panel(p+b.z*(d*.5+.002),b,w,size.y,Color(.39,.01,.46))


func _fracture(p: Vector3,width: float,rows: int) -> void:
	for j in rows:
		var y := (j+.5)*.11
		for i in 3:
			for k in 3:
				if (i+j*2+k>4 and k>0) or (i==1 and k==1):
					continue
				var r := width/3.
				_board(p+Vector3((i-1)*r,y,(k-1)*r),Vector3(r-.009,.106,r-.009),
						.129+.09*sin(i+j+k*2.7),Basis(Vector3.UP,.055*cos(j*.73+i)))


func burnt_school() -> void:
	_ruins(7.1,3.42)
	for side in [-1,1]:
		var s := float(side)
		for j in 3:
			var p := Vector3((2.61+1.77*j)*s,.0,3.42)
			var h := 2.85 if j==0 else .7+.113*j+.56*(s+1.)
			_board(p-Vector3(.61*s,-h*.5,0),Vector3(.16,h,.16),.026)
			_board(p+Vector3(.0,.97 if h>1. else .66,.08),Vector3(1.34,.12,.19),.151,
					Basis(Vector3.BACK,-.24 if h<1. else .0))
			if j==0:
				_timber(p-Vector3(.61*s,-2.81,0),p+Vector3(.71*s,.6,.11),.093,CHAR)
		for z in [3.69,4.76]:
			_board(Vector3(s*1.39,1.81,z),Vector3(.17,2.7,.18),.061)
		_board(Vector3(s*1.39,3.,4.18),Vector3(.24,.26,2.1),.072)
		_timber(Vector3(s*1.39,2.83,5.),Vector3(0,4.02,5.),.17,.064)
		_timber(Vector3(s*1.39,2.83,5.),Vector3(3.66*s,.35,-.73),.15,CHAR)
		_board(Vector3(s*.81,1.54,3.43),Vector3(.14,2.46,.17),.053)
	for i in 3:
		_board(Vector3(0,.09+.165*i,4.54-.15*i),Vector3(3.21-i*.085,.167,2.04-.3*i),.093)
	_board(Vector3(0,3.15,5.035),Vector3(3.44,.55,.215),.101)
	_school_name()
	# One window still has a broken sash. The other lies face down.
	for j in 3:
		_board(Vector3(-2.611,.98+.56*j,3.476),Vector3(1.16,.058,.081),.138)
	_board(Vector3(-2.61,1.679,3.48),Vector3(.073,1.399,.071),.129)
	_board(Vector3(-3.167,1.579,3.48),Vector3(.081,1.211,.073),.083)
	for i in [-1,1]:
		_timber(Vector3(.794*i,.571,4.76),Vector3(1.389*i,1.36,4.47),.071,.11)
	_chimney(Vector3(-4.17,0,-.5),4.15)
	_lime(Vector3(-4.17,3.389,-.5),Vector3(.481,1.11,.47))
	_fracture(Vector3(-4.17,4.151,-.5),.5,2)
	_fracture(Vector3(4.17,1.42,-.5),.61,3)
	_board(Vector3(-4.17,1.42,-.5),Vector3(.58,2.84,.59),.15)
	_board(Vector3(4.17,.71,-.5),Vector3(.64,1.42,.63),.144)


func _ruins(w: float, d: float) -> void:
	_board(Vector3(0,.013,0),Vector3(w*2.,.084,d*2.),.024)
	# The low rectangular crowns in the Ustar photograph are interrupted
	# by collapsed wall sections. Keep the taller pieces behind the sill.
	for s: int in [-1,1]:
		for i in 3:
			var p := Vector3(0,.097+i*.179,d*s)
			_crown(p,Vector3.RIGHT*(w+.118),.092,.028+.013*i)
			_crown(Vector3(w*s,p.y+.079,0),Vector3.BACK*(d+.153),.093,.055-.011*i)
		for j in 5:
			var reach := (w*.62)*(.92-.147*j)
			_crown(Vector3((w-reach)*s,.617+j*.176,d*s),Vector3.RIGHT*(reach+.114),.096,.04-.004*j)
		for i in 3:
			var a := Vector3(s*(w-.24-i*.219),.476+i*.071,d*s)
			var b := Vector3((w-2.57-i*.437)*s,.074+i*.037,-d*.61*s)
			_timber(a,b,.137,.063-.019*i)
		# A cracked, irregular post without any outdoor collision.
		var foot := Vector3((w-.71)*s,0.,s*(d-.471))
		var split := foot+Vector3(-.14*s,1.442+.34*s,.084*s)
		_timber(foot,split,.142,CHAR)
		_timber(split-Vector3.UP*.163,split+Vector3(.07,.419,-.13),.082,.054)
		for k in 6:
			var a := Vector3(s*(w-.48),.243+.115*sin(k*3.94),s*(-d+.42+.398*k))
			var b := a+Vector3(-s*(1.94+.23*k),.527-.165*k,s*(.42+.178*k))
			_timber(a,b,.158,.039+.027*sin(k*2.11))
	# Broken rafters and laths still tied together in the centre.
	for j in 2:
		var p := Vector3(-2.46+j*.33,1.453-.61*j,-.89+2.49*j)
		var q := Vector3(2.31,.378,-1.62+2.21*j)
		_timber(p,q,.183,.062)
		if j==0:
			_timber(p,p+Vector3(-.68,-1.421,.194),.172,.043)
	for k in 8:
		var t := .074+.107*k
		var p := Vector3(-2.46,1.492,-.89).lerp(Vector3(2.31,.471,-1.62),t)
		var q := Vector3(-2.13,.862,1.6).lerp(Vector3(2.31,.471,.59),t)
		_timber(p,q.lerp(p,.45 if k in [3,4,7] else .0),.089,.075+.039*sin(k*7.33))
	for i in 42:
		var b := Basis(Vector3.UP,i*2.401)*Basis(Vector3.RIGHT,.37*sin(i*.93))
		var p := Vector3((w-.83)*cos(i*8.15),.13+.045*cos(3.12*i),(d-.81)*sin(i*.79))
		_board(p,Vector3(.31+.21*cos(i),.18,1.26+.73*cos(i*4.11)),.061+.041*cos(i*7.42),b)


func kiln() -> void:
	# Soot-darkened arch facing +X. Missing courses leave a broken flue.
	_board(Vector3(0,.76,0),Vector3(2.06,1.52,1.47),.19)
	_lime(Vector3(0,.76,0),Vector3(2.062,1.52,1.47))
	_board(Vector3(1.036,.959,0),Vector3(.014,.56,.58),.006)
	_oven_arch(Vector3(1.052,1.04,0))
	_board(Vector3(1.21,.61,0),Vector3(.51,.083,1.43),.31)
	for j in 13:
		for s: int in [-1,1]:
			var y := .064+j*.113
			var x := -.81+.12*(j%2)
			for i in 5:
				if sin(j*4.91+i+s)<.32:
					_board(Vector3(x+i*.38,y,.741*s),Vector3(.363,.106,.067),.084+.017*(i%3))
	_board(Vector3(.0,1.555,.0),Vector3(2.23,.12,1.63),.28)
	for i in 25:
		var r := .33 if i>3 else .427
		var m := Basis(Vector3.UP,PI*.5*(i%2))
		for s: int in [-1,1]:
			var p := Vector3(.0,1.666+i*.113,.0)+m.x*s*r*.5
			_board(p,Vector3(r-.014,.107,r*2.),.153+.057*cos(i*4.71+s),m)
	_lime(Vector3(0,2.983,0),Vector3(.661,1.842,.661))
	_fracture(Vector3(0,4.435,0),.675,3)
	for j in 17:
		var p := Vector3(.69*cos(j*2.11),1.656,.55*sin(j*3.72))
		if absf(p.x)>.439 or absf(p.z)>.471:
			_board(p,Vector3(.253,.113,.148),.136+.051*sin(8.43*j),Basis(Vector3.UP,.77*j))


func coals() -> void:
	for i in 37:
		var b := Basis(Vector3.UP,i*2.39)
		var d := i/37.
		var p := b.z*(d*2.09)+Vector3.UP*(.33-.3*d)
		_board(p,Vector3(.67,.31,.56),.078+.059*sin(i*9.31),b*Basis(Vector3.RIGHT,i*.74))
	for i in 6:
		_timber(Vector3(-1.6,.16,i*.33-1.),Vector3(1.61,.62-i*.08,.69-i*.28),.18,CHAR)


func shell() -> void:
	_ruins(3.84,2.61)


func broken_cart() -> void:
	_wheel(Vector3(-.821,.52,.45),.09)
	_wheel(Vector3(1.53,.145,.83),1.41)
	var b := Basis(Vector3.BACK,-.296)*Basis(Vector3.RIGHT,.145)
	var centre := Vector3(.0,.52,0)
	for i in 9:
		_board(centre+b.x*(i-4)*.15,Vector3(.141,.094,2.37),.117+.042*cos(i*3.4),b)
	for s: int in [-1,1]:
		_board(centre+b.x*.58*s-b.y*.042-b.z*1.42,Vector3(.068,.086,3.16),.131,b)
		for j in [-1,1]:
			_board(centre+b.x*.68*s+b.y*.27+b.z*j,Vector3(.081,.57,.091),.19,b)
		for i in (3 if s<0 else 1):
			_board(centre+b.x*.732*s+b.y*(.14+i*.175),Vector3(.045,.15,2.25),.095,b)


func cellar() -> void:
	for s: int in [-1,1]:
		for j in 8:
			var h := 1.21-j*.14
			_board(Vector3(s*(1.38+j*.193),h*.5,0),Vector3(.23,h,3.66),.087+.021*cos(j))
		_board(Vector3(.68*s,1.26,0),Vector3(1.32,.128,3.82),.061)
		_board(Vector3(.69*s,.54,1.81),Vector3(1.34,1.08,.056),CHAR)
		for j in 7:
			_board(Vector3(s*(.087+j*.19),.52,1.87),Vector3(.18,1.03,.076),.125+.051*cos(j),Basis(Vector3.RIGHT,-.21))
		for y in [.18,.87]:
			_board(Vector3(.71*s,y,2.-.22*y+.066),Vector3(1.23,.091,.069),.071)
	_board(Vector3(.0,.56,-.1),Vector3(2.74,1.21,3.57),.048)
	for j in 17:
		_board(Vector3(.0,1.35,.221*(j-8)),Vector3(3.1,.11,.203),.12+.043*cos(j))


func rail_section() -> void:
	# The top of both running surfaces is exactly the train's Y datum.
	for i in 32:
		var p := Vector3((i-15.5)*.625,-.21,.0)
		_board(p,Vector3(.25,.153,2.72+.11*cos(i*2.71)),.071+.026*sin(i*.71))
		for s: int in [-1,1]:
			_board(p+Vector3(.0,.082,.76*s),Vector3(.185,.021,.28),IRON)
	for s: int in [-1,1]:
		_board(Vector3(0,-.116,.76*s),Vector3(20.,.021,.132),IRON)
		_board(Vector3(0,-.07,.76*s),Vector3(20.,.091,.028),.045)
		_board(Vector3(0,-.017,.76*s),Vector3(20.,.034,.068),.285)


func rail_fence() -> void:
	for j in 3:
		var x := 2.*j-3.
		_board(Vector3(x,.513,0),Vector3(.145,1.066,.136),.135)
		_board(Vector3(x,.998,0),Vector3(.151,.132,.146),.39)
	for h in [.31,.861]:
		_board(Vector3(0,h,.092),Vector3(6.,.097,.064),.143)


func wires() -> void:
	_turned(Vector3.ZERO,[Vector2(.147,.0),Vector2(.106,7.37)],TIMBER)
	for j in 2:
		var h := 6.37+j*.57
		_board(Vector3(0,h,0),Vector3(.134,.119,1.86),.128)
		for z in [-.76,.76]:
			_board(Vector3(0,h+.093,z),Vector3(.091,.185,.092),.52)
			for i in 8:
				var p := Vector3(3.*i,h+.13-.52*sin(PI*i/8.),z)
				var q := Vector3(3.*i+3.,h+.13-.52*sin(PI*(i+1)/8.),z)
				_timber(p,q,.041,IRON)


func semaph() -> void:
	_board(Vector3(0,.39,0),Vector3(.73,.78,.72),.16)
	_board(Vector3(0,3.82,0),Vector3(.23,7.61,.23),.34)
	for s: int in [-1,1]:
		_board(Vector3(-.416,3.52,.23*s),Vector3(.056,7.08,.054),IRON)
		_timber(Vector3(0,1.68,0),Vector3(.76*s,.08,0),.087,.13)
	for j in 21:
		_board(Vector3(-.416,.13+j*.322,0),Vector3(.041,.045,.49),IRON)
	_board(Vector3(0,6.49,0),Vector3(1.24,.148,1.08),IRON)
	_board(Vector3(0,7.21,.16),Vector3(2.07,.365,.105),.07)
	_board(Vector3(1.42,7.21,.16),Vector3(1.32,.365,.104),.59)
	for x in [.12,1.98]:
		_board(Vector3(x,7.21,.164),Vector3(.19,.366,.12),.046)
	_board(Vector3(.0,7.2,.27),Vector3(.19,.19,.107),.32)


func water_tower() -> void:
	_turned(Vector3.ZERO,[Vector2(2.41,.0),Vector2(2.36,.74),Vector2(2.15,.85),
			Vector2(1.91,7.1),Vector2(2.21,7.31),Vector2(2.58,7.5)],.225)
	for i in 42:
		var b := Basis(Vector3.UP,TAU*i/42.)
		_board(b.z*2.46+Vector3.UP*9.09,Vector3(.357,3.27,.213),.146+.046*cos(i*4.72),b)
		if i%7==0:
			_window(b.z*2.57+Vector3.UP*9.17,TAU*i/42.,true,.027)
			_board(b.z*2.054+Vector3.UP*4.,Vector3(.31,6.23,.23),.147,b)
	_turned(Vector3.ZERO,[Vector2(2.76,10.69),Vector2(.49,12.61),Vector2(.48,13.07),
			Vector2(.68,13.15),Vector2(.0,13.58)],.076)
	_door(Vector3(.0,.0,2.29),1.35,2.43,true)


func waiting_seat() -> void:
	for s: int in [-1,1]:
		var x := .89*s
		_board(Vector3(x,.23,.162),Vector3(.09,.46,.115),IRON)
		_board(Vector3(x,.49,-.181),Vector3(.092,1.02,.101),IRON,Basis(Vector3.RIGHT,-.151))
		_timber(Vector3(x,.33,-.177),Vector3(x,.36,.25),.081,.065)
	for i in 4:
		_board(Vector3(0,.419,.146-.102*i),Vector3(2.26,.084,.093),.172+.03*cos(2.5*i))
	for i in 3:
		_board(Vector3(0,.661+i*.139,-.159-i*.024),Vector3(2.31,.13,.073),.242)


func gatepost() -> void:
	for s: int in [-1,1]:
		_board(Vector3(1.81*s,.956,0),Vector3(.211,2.01,.213),.081)
		_board(Vector3(1.81*s,1.954,0),Vector3(.26,.143,.248),.19)
		_board(Vector3(1.81*s,2.136,.0),Vector3(.14,.213,.147),.214)
	for y in [.342,1.064]:
		_board(Vector3(-.861,y,.0),Vector3(1.74,.092,.084),.12,Basis(Vector3.BACK,-.39))
	for i in 8:
		var x := -1.58+i*.21
		_board(Vector3(x,.721-i*.081,.089),Vector3(.144,1.14,.074),.107+.043*cos(i),Basis(Vector3.BACK,-.13))
	_timber(Vector3(.11,.08,.04),Vector3(1.77,1.22,.0),.108,.048)


func mooring() -> void:
	_turned(Vector3.ZERO,[Vector2(.16,.0),Vector2(.14,.93),Vector2(.122,.98),Vector2(.0,.98)],TIMBER)
	for i in 5:
		var y := .536+i*.052
		_turned(Vector3.ZERO,[Vector2(.145,y),Vector2(.182,y+.021),Vector2(.146,y+.051)],.247)


func concourse() -> void:
	_logs(7.7,2.58,3.45,17,.158)
	_roof(8.11,3.02,3.47,1.92)
	_chimney(Vector3(-4.9,.0,.67),5.87)
	_door(Vector3(.0,.27,2.71),1.46,2.21,true)
	for s: int in [-1,1]:
		var y := 2.81
		for i in 3:
			var x := s*(2.33+i*2.05)
			_window(Vector3(x,1.76,2.71),0.,true,.041)
			_window(Vector3(x,1.76,-2.71),PI,true,.036)
			_board(Vector3(x,2.26,2.81),Vector3(1.69,.097,.225),.43)
		_window(Vector3(s*7.81,1.71,0),s*PI*.5,true,.038)
		for j in 3:
			var p := Vector3(s*(1.81+j*2.66),.0,4.33)
			_board(p+Vector3.UP*1.37,Vector3(.147,2.77,.16),.284)
			for i in [-1,1]:
				_timber(p+Vector3.UP*2.07,p+Vector3(.56*i,2.7,0),.104,.153)
		_board(Vector3(0,y,-s*3.61),Vector3(15.56,.156,2.14),.061,Basis(Vector3.RIGHT,s*.13))
	for j in 2:
		_board(Vector3(.0,.08+.14*j,3.13-j*.21),Vector3(2.61,.152,1.11-j*.44),.172)
	_board(Vector3(.0,2.62,4.63),Vector3(15.64,.18,.16),.27)
	for j in 28:
		var b := Basis(Vector3.BACK,TAU*j/28.)
		_board(Vector3(.0,3.48,3.26)+b.y*.541,Vector3(.138,.097,.12),.128,b)
		if j%7==0:
			_board(Vector3(.0,3.48,3.28)+b.y*.416,Vector3(.027,.081,.099),.047,b)
	_turn_profile(Vector3(.0,3.48,3.14),PackedVector2Array([Vector2(.0,.0),Vector2(.54,.0),
			Vector2(.54,.113),Vector2(.0,.113)]),PackedFloat32Array([1.,.51,1.]),1.,.63,Basis(Vector3.RIGHT,PI*.5))
	_timber(Vector3(0,3.48,3.37),Vector3(.14,3.25,3.37),.051,IRON)
	_timber(Vector3(0,3.48,3.37),Vector3(-.32,3.67,3.37),.037,IRON)


func booth() -> void:
	_logs(1.68,1.41,2.58,13,.131)
	_roof(2.01,1.71,2.61,.89)
	_door(Vector3(-.76,.0,1.52),.92,2.07)
	_window(Vector3(.69,1.41,1.54),0.,true,.034)
	_board(Vector3(.69,.99,1.689),Vector3(1.31,.071,.38),.221)
	for i in 6:
		_board(Vector3(.41+i*.106,1.48,1.61),Vector3(.017,.512,.018),IRON)


func barrier() -> void:
	for s: int in [-1,1]:
		_board(Vector3(-2.39,.68,.161*s),Vector3(.184,1.38,.191),.21)
	_board(Vector3(2.93,.48,0),Vector3(.164,.96,.167),.21)
	_board(Vector3(-2.94,1.08,0),Vector3(.83,.56,.33),IRON)
	for j in 12:
		_board(Vector3((j-5.5)*.531,1.08,0),Vector3(.531,.19,.145),.56 if j%2==0 else .036)


func siding() -> void:
	for s: int in [-1,1]:
		for j in 4:
			_board(Vector3(0,.103+j*.184,1.71*s),Vector3(13.13,.174,.26),.086)
		for j in 7:
			_board(Vector3((j-3)*2.12,.42,1.86*s),Vector3(.13,.93,.159),.112)
	for j in 52:
		_board(Vector3((j-25.5)*.25,.78,.0),Vector3(.244,.13,3.72),.157+.041*cos(j*3.72))
	for j in 4:
		var p := Vector3(-3.1+.92*(j%2),1.17+.77*floori(j/2.),-.54)
		_board(p,Vector3(.896,.76,.72),.12)
		for s: int in [-1,1]:
			_board(p+Vector3(.32*s,0,.0),Vector3(.083,.78,.785),.191)
		_timber(p+Vector3(-.33,.33,.41),p+Vector3(.33,-.33,.41),.078,.17)


func causeway() -> void:
	# Sunk into the mud. The highest point is 5 cm above the walking surface.
	for i in 41:
		var b := Basis(Vector3.UP,.029*cos(4.2*i))
		var p := Vector3(.081*sin(i*2.7),-.033+.007*sin(i*5.9),(i-20)*.231)
		_board(p,Vector3(2.91+.28*cos(i*4.9),.145,.211),.147+.049*sin(i*4.68),b)
		if i%2==0:
			_board(p+b.x*1.11,Vector3(.045,.157,.046),IRON,b)


func footbridge() -> void:
	for i in 7:
		var x := (i-3)*.214
		_board(Vector3(x,-.018,.0),Vector3(.199,.14,6.78+.17*sin(i*5.9)),.164+.031*cos(i))
	for i in [-1,1]:
		_board(Vector3(.64*i,-.023,0),Vector3(.17,.145,6.89),.061)


func snag() -> void:
	_turned(Vector3.ZERO,[Vector2(.6,.0),Vector2(.43,1.72),Vector2(.12,1.89)],.063)
	for j in 17:
		var b := Basis(Vector3.UP,j*2.4)
		var d := .71+.33*sin(j*3.1)
		var h := .37+.23*cos(j*2.9)
		_timber(b.z*.28+Vector3.UP*h,b.z*d+Vector3.UP*.15,.127,.089)
		_timber(b.z*d+Vector3.UP*.15,b.z*1.46+Vector3.UP*.05+b.x*.32,.076,.062)
		if j%2==0:
			var start := b.z*.22+Vector3.UP*1.57
			var tip := b.z*.38+Vector3.UP*(1.97+.39*cos(j*.9))
			_timber(start,tip,.151,.117)
			_timber(tip,tip+Vector3.UP*(.33+.21*sin(j)),.054,.191)


func windbreak() -> void:
	for s: int in [-1,1]:
		_timber(Vector3(2.13*s,.0,1.17),Vector3(2.13*s,1.92,1.17),.106,.102)
		_timber(Vector3(2.13*s,.0,-1.69),Vector3(2.13*s,2.03,1.19),.131,.119)
	_board(Vector3(.0,1.849,1.17),Vector3(4.91,.163,.162),.136)
	for i in 33:
		var x := (i-16)*.143
		_timber(Vector3(x,.0,-1.72),Vector3(x,2.06+.071*cos(i),1.35),.145,.064+.039*sin(i))
	_board(Vector3(0,.29,.45),Vector3(3.55,.156,.52),.16)
	for s: int in [-1,1]:
		_board(Vector3(1.47*s,.111,.45),Vector3(.21,.26,.45),.074)
	_vessel(Vector3(1.31,.37,.45),1.27,.15)


func cache_lid() -> void:
	for j in 19:
		var z := (j-9)*.171
		_board(Vector3(0,.099,z),Vector3(2.36,.197,.16),.071+.026*sin(j))
	for s: int in [-1,1]:
		_board(Vector3(s*.814,.22,0),Vector3(.12,.13,3.41),.144)
	for i in 21:
		var b := Basis(Vector3.UP,i*2.4)
		_board(b.z*1.14+Vector3.UP*.28,Vector3(1.17,.13,.23),.067,b)


func spring_box() -> void:
	for j in 4:
		for s: int in [-1,1]:
			_board(Vector3(.0,.074+j*.14,s*.68),Vector3(1.82,.129,.15),.098)
			_board(Vector3(s*.71,.074+j*.14,.0),Vector3(.154,.129,1.71),.128)
	_board(Vector3(.0,.623,.36),Vector3(1.68,.112,.77),.106)
	_vessel(Vector3(.33,.681,.33),1.46,.167)


func willows() -> void:
	for i in 23:
		var b := Basis(Vector3.UP,i*2.4)
		var p := b.z*.25
		var m := p*2.+Vector3.UP*(.81+.47*cos(i))
		var q := m+p*3.+Vector3.UP*(.48+.38*sin(i))+b.x*.28
		_timber(p,m,.044,.071)
		_timber(m,q,.021,.113)
		_timber(m,q-b.x*.56-Vector3.UP*.35,.015,.142)
