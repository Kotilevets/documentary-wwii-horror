extends "res://src/rendering/road78_ground_props.gd"
## Permanent props, batched and cached by hamlet77_props. Keep signs and
## notices fragmentary. No facsimile papers or named historical buildings.


func hollow() -> void:
	_turned(Vector3.ZERO,[Vector2(.94,0),Vector2(.64,.62),Vector2(.52,3.8),
			Vector2(.37,5.19),Vector2(.0,5.21)],.091)
	for i in 7:
		var b := Basis(Vector3.UP,i*TAU/7.)
		_timber(b.x*.45+Vector3.UP*.43,b.x*1.51,.247,.074)
		var a := b.z*.25+Vector3.UP*(3.52+.63*cos(i))
		var tip := a+b.z*1.57+Vector3.UP*1.73
		_timber(a,tip,.217,.074)
		_timber(tip,tip+b.x*.71+Vector3.UP*1.34,.097,.063)
	for j in 17:
		var phase := TAU*j/17.
		var b := Basis(Vector3.BACK,phase)
		var at := Vector3(.21*cos(phase),1.27+.411*sin(phase),.587)
		_triangle(Vector3(0,1.27,.593),at,
				Vector3(.21*cos(phase+.38),1.27+.411*sin(phase+.38),.587),.005)
		_board(at,Vector3(.076,.16,.118),.142+.028*sin(j),b)


func notch() -> void:
	_turned(Vector3.ZERO,[Vector2(.53,.0),Vector2(.42,.79),Vector2(.39,.818),Vector2(0,.82)],.19)
	for j in 12:
		var b := Basis(Vector3.UP,TAU*j/12.)
		_board(b.x*.456+Vector3.UP*.339,Vector3(.124,.734,.22),.074+.014*cos(j),b)
	for i in 3:
		_board(Vector3(.0,.47+i*.093,.528),Vector3(.231,.036,.048),.49,Basis(Vector3.BACK,-.08))


func timber_perch() -> void:
	for s: int in [-1,1]:
		for t: int in [-1,1]:
			var foot := Vector3(1.37*s,0,1.27*t)
			var head := Vector3(.93*s,4.16,.83*t)
			_timber(foot,head,.217,.103)
			_timber(foot,Vector3(-.96*s,3.29,.94*t),.117,.089)
			_timber(foot,Vector3(.96*s,3.29,-.94*t),.117,.098)
		_board(Vector3(0,4.14,.91*s),Vector3(2.11,.162,.151),.16)
		_board(Vector3(.96*s,4.14,0),Vector3(.16,.11,1.99),.109)
		_timber(Vector3(.53*s,0,2.1),Vector3(.53*s,4.12,.91),.089,.135)
	for j in 11:
		_board(Vector3(0,j*.302+.28,2.04-j*.088),Vector3(1.13,.09,.093),.137)
		_board(Vector3(0,3.21,(j-5)*.213),Vector3(2.34,.133,.204),.095)


func linen_frame() -> void:
	for s: int in [-1,1]:
		_board(Vector3(2.41*s,1.04,0),Vector3(.166,2.14,.19),.098)
		_timber(Vector3(2.41*s,.84,0),Vector3(2.41*s,.0,-.7),.112,.109)
	for i in 6:
		var a := Vector3((i-3)*.8,1.7+.02*(i-3)*(i-3),0)
		var b := Vector3((i-2)*.8,1.7+.02*(i-2)*(i-2),0)
		_timber(a,b,.021,.12)
		if i not in [1,5]:
			_linen((a+b)*.5,.69-.046*i,1.15+.27*sin(i*2.),-.15,
					Basis(Vector3.BACK,atan2(b.y-a.y,.8)),.066)
			for k in [.28,.72]:
				_board(a.lerp(b,k),Vector3(.031,.107,.081),.168)


func mast() -> void:
	_turned(Vector3.ZERO,[Vector2(.184,0),Vector2(.083,7.61),Vector2(0,7.62)],.133)
	for s: int in [-1,1]:
		_timber(Vector3(.0,5.94,.0),Vector3(2.35*s,.0,1.45),.026,IRON)
	_timber(Vector3(.0,4.68,.0),Vector3(.0,.0,-1.62),.031,IRON)
	for i in 3:
		var y := 6.42+.41*i
		_board(Vector3(0,y,0),Vector3(2.23-.479*i,.064,.091),.158)
		for s: int in [-1,1]:
			_board(Vector3((.963-.24*i)*s,y+.09,0),Vector3(.085,.18,.091),.48)


func canvas_tent() -> void:
	for s: int in [-1,1]:
		_board(Vector3(.0,1.36,s*2.7),Vector3(.123,2.72,.126),.148)
		_board(Vector3(s*1.96,.41,0),Vector3(.078,.82,5.4),.273)
		for j in 6:
			var rot := Basis(Vector3.BACK,-s*.762)
			_board(Vector3(.99*s,1.746,j*.909-2.27),Vector3(2.89,.062,.916),.345-.013*(j%3),rot)
			_board(Vector3(.99*s,1.776,j*.909-2.685),Vector3(2.87,.047,.044),.193,rot)
			if not j%5:
				_timber(Vector3(1.96*s,.82,j-2.5),Vector3(2.48*s,0,j-2.5),.02,.18)
		_triangle(Vector3(.0,2.71,2.692),Vector3(1.95*s,.74,2.692),Vector3(1.95*s,.0,2.692),.329)
		_triangle(Vector3(.0,2.71,2.692),Vector3(1.95*s,.0,2.692),Vector3(.412*s,.0,2.692),.294)
	_triangle(Vector3(.0,2.71,-2.678),Vector3(1.95,.83,-2.678),Vector3(-1.95,.83,-2.678),.229)
	_board(Vector3(0,.82,-.14),Vector3(2.61,1.64,4.56),.018)
	_board(Vector3(.0,2.712,0),Vector3(.116,.091,5.63),.186)


func litter() -> void:
	for s: int in [-1,1]:
		_board(Vector3(.0,.39,.33*s),Vector3(2.56,.078,.084),EDGE)
		for j in [-1,1]:
			_board(Vector3(.79*j,.187,.33*s),Vector3(.084,.38,.086),.124)
	_board(Vector3(0,.42,0),Vector3(1.86,.062,.69),.346)
	for i in 6:
		_board(Vector3(-.63+.238*i,.452,0),Vector3(.194,.046,.73),.31+.041*cos(i))
	_board(Vector3(.71,.538,.0),Vector3(.36,.14,.53),.524,Basis(Vector3.BACK,.08))


func soup_kitchen() -> void:
	# Two iron cauldrons above a low firebox. The flue outlet is at y=2.90.
	_board(Vector3(0,.416,.0),Vector3(2.467,.83,1.32),.078)
	for s: int in [-1,1]:
		var p := Vector3(.641*s,.83,0)
		_turned(p,[Vector2(.446,.0),Vector2(.448,.124),Vector2(.48,.16),
				Vector2(.48,.204),Vector2(.13,.272),Vector2(.0,.275)],.073)
		_board(p+Vector3.UP*.31,Vector3(.216,.084,.093),.052)
		_board(p+Vector3(0,-.43,.67),Vector3(.48,.37,.075),.027)
		_board(p+Vector3(.12,-.38,.73),Vector3(.23,.042,.053),.127)
	_turned(Vector3.ZERO,[Vector2(.128,.83),Vector2(.11,2.75),Vector2(.136,2.81),
			Vector2(.134,2.9),Vector2(.106,2.9),Vector2(.098,2.48)],IRON)


func mess() -> void:
	_trestle(2.71,.97,.78)
	_kettle(Vector3(.63,.82,0))
	for i in 5:
		_vessel(Vector3(-1.03+.179*i,.824,.175),.814,.347)


func _trestle(w: float, d: float, h: float) -> void:
	for s: int in [-1,1]:
		for k: int in [-1,1]:
			_board(Vector3((w*.5-.093)*s,h*.5,(d*.5-.084)*k),Vector3(.093,h,.082),.107)
		_board(Vector3(0,h-.091,(d*.5-.082)*s),Vector3(w,.149,.061),.142)
	for i in 4:
		_board(Vector3(.0,h,(i-1.5)*d*.25),Vector3(w+.076,.084,d*.245),.179-.016*(i%3))


func weir() -> void:
	for i in 23:
		var x := (i-11)*.483
		var b := Basis(Vector3.BACK,.051*sin(i))
		_board(Vector3(x,.66,0),Vector3(.475,1.41+.153*sin(i*2.63),.325),.062+.017*cos(i),b)
		if i%4==0:
			_timber(Vector3(x,1.23,.02),Vector3(x,.0,1.54),.156,.116)
	_board(Vector3(.0,.844,.22),Vector3(11.18,.216,.118),.106)


func pilings() -> void:
	for j in 3:
		var p := Vector3((j-1)*.92,.0,.118*sin(j*4.32))
		var h := 1.77-.54*cos(j*2.64)
		_turned(p,[Vector2(.243,0),Vector2(.199,h),Vector2(.0,h)],.117)
		for i in 4:
			_board(p+Vector3(.15*sin(i*1.57),h,.136*cos(i*1.57)),
					Vector3(.052,.31*sin(i*1.43)+.348,.065),.181,Basis(Vector3.RIGHT,.16*sin(i)))


func wheelhouse() -> void:
	_logs(3.47,2.89,4.68,22,.083)
	_roof(3.956,3.25,4.69,1.93)
	for s: int in [-1,1]:
		_window(Vector3(2.78*s,3.74,2.971),0.,true,.049)
		_board(Vector3(2.87*s,1.15,3.12),Vector3(.23,2.42,.24),.146)
		_window(Vector3(3.571*s,2.81,1.06),s*PI*.5,true,.12)
	_board(Vector3(0,2.2,3.76),Vector3(.324,.338,1.65),.069)
	_board(Vector3(0,2.2,3.073),Vector3(.77,.74,.12),.043)


func sluice() -> void:
	for s: int in [-1,1]:
		_board(Vector3(.0,.849,.95*s),Vector3(8.92,1.69,.211),.062)
		for j in 6:
			_board(Vector3((j-2.5)*1.69,1.01,1.049*s),Vector3(.17,2.09,.165),.114)
	for i in 5:
		_board(Vector3(-4.37,.19+.34*i,.0),Vector3(.163,.308,1.86),.074)


func grain_sacks() -> void:
	for i in 5:
		var p := Vector3((i-2)*.435,.0,.128*sin(i*1.78))
		var h := .584+.146*sin(i*2.17)
		_turned(p,[Vector2(.155,.0),Vector2(.228,.186),Vector2(.189,h*.73),Vector2(.058,h),
				Vector2(.051,h+.04),Vector2(.12,h+.119),Vector2(.0,h+.103)],.327-.027*(i%3))
		_board(p+Vector3.UP*(h+.018),Vector3(.134,.029,.131),.076)


func signpost() -> void:
	_board(Vector3(0,1.397,0),Vector3(.183,2.79,.16),.124,Basis(Vector3.BACK,-.037))
	for s: int in [-1,1]:
		var p := Vector3(.37*s,2.15+.193*s,.141)
		_board(p,Vector3(1.31,.294,.086),.236)
		_triangle(p+Vector3(s*.621,.23,0),p+Vector3(s*.621,-.23,0),p+Vector3(s*.946,0,0),.25)
		_board(p+Vector3(-.284*s,0,.052),Vector3.ONE*.038,IRON)


func shop() -> void:
	_logs(4.62,3.21,3.16,15,.181)
	_roof(5.07,3.66,3.18,1.72)
	_door(Vector3(-3.281,.12,3.35),1.26,2.33,true)
	_board(Vector3(-3.281,.069,3.64),Vector3(1.681,.158,.814),.206)
	for j in 9:
		_board(Vector3(-3.849+j*.142,1.254,3.457),Vector3(.134,2.254,.049),.126+.019*cos(j*2.49))
	for side in [-1,1]:
		_board(Vector3(-3.281,1.265+.765*side,3.519),Vector3(1.294,.099,.098),.157)
		var x: float = 1.031+3.228*side
		_timber(Vector3(x,1.979,3.338),Vector3(x,2.428,4.562),.126,.146)
		_board(Vector3(x,2.304,3.333),Vector3(.154,.871,.119),.204)
	_board(Vector3(1.03,2.43,4.709),Vector3(7.232,.119,.101),.087)
	_panel(Vector3(1.03,2.431,4.762),Basis.IDENTITY,7.166,.052,Color(.316,.931,.13))
	for j in 3:
		var x := -1.26+j*2.28
		_window(Vector3(x,1.64,3.35),0.,true,.051)
		_board(Vector3(x,.91,3.623),Vector3(1.52,.092,.567),.227)
	for i in 29:
		var p := Vector3(1.03+(i-14)*.222,2.687,3.974)
		_board(p,Vector3(.212,.094,1.55),.139+.021*(i%3),Basis(Vector3.RIGHT,.32))


func market_stall() -> void:
	_trestle(3.27,1.15,.84)
	for s: int in [-1,1]:
		_board(Vector3(1.57*s,1.31,-.496),Vector3(.118,2.67,.132),.167)
		_timber(Vector3(1.57*s,1.68,-.44),Vector3(1.57*s,2.38,.71),.097,.136)
		_board(Vector3(1.59*s,2.584,.019),Vector3(.127,.143,1.98),.125,Basis(Vector3.RIGHT,.223))
	for j in 17:
		_board(Vector3((j-8)*.21,2.681,.019),Vector3(.208,.083,2.067),.129+.03*(j%4),
				Basis(Vector3.RIGHT,.223))


func salt_stall() -> void:
	market_stall()
	for j in 3:
		var p := Vector3((j-1)*.65,.88,.0)
		_turned(p,[Vector2(.21,0.),Vector2(.26,.26),Vector2(.24,.56),Vector2(.26,.6),
				Vector2(.214,.617),Vector2(.187,.438)],.298)
		_turned(p,[Vector2(.193,.443),Vector2(.111,.493),Vector2(.0,.501)],.724)
		_timber(p+Vector3(.037,.48,.0),p+Vector3(.19,.72,.177),.036,.128)
	_enamel_cup(Vector3(1.213,.889,.21),Basis.IDENTITY,1.22)


func scale_stall() -> void:
	market_stall()
	var centre := Vector3(.0,1.859,.08)
	_board(centre-Vector3.UP*.489,Vector3(.063,.981,.062),IRON)
	_board(centre,Vector3(1.671,.053,.06),IRON,Basis(Vector3.BACK,.053))
	for s: int in [-1,1]:
		var point := centre+Vector3(.75*s,.04*s,0)
		var dish := point-Vector3.UP*.67
		_turned(dish,[Vector2(0,.0),Vector2(.151,.0),Vector2(.303,.121)],.093)
		for i in 3:
			var edge := dish+Vector3.UP*.121+Vector3.RIGHT.rotated(Vector3.UP,i*TAU/3.)*.303
			_timber(point,edge,.015,.048)


func weights() -> void:
	_trestle(1.04,.63,.54)
	for j in 4:
		var p := Vector3(-.38+.236*j,.587,0)
		var h := .21-.036*j
		_turned(p,[Vector2(.43*h,0),Vector2(.51*h,.093),Vector2(.34*h,h),Vector2(.0,h)],.049)
		_board(p+Vector3.UP*(h+.026),Vector3(h*.36,.072,.054),.079)


func chapel() -> void:
	_logs(2.41,2.24,3.82,18,.269)
	_gable(2.91,2.55,3.81,1.944)
	for s: int in [-1,1]:
		var rot := Basis(Vector3.BACK,-s*.589)
		for j in 28:
			_board(Vector3(s*1.455,4.783,(j-13.5)*.182),Vector3(3.57,.097,.18),
					.081+.008*(j%3),rot)
		for j in 12:
			var h := 1.944*(1.-(j+.5)/12.)
			_board(Vector3(s*(j+.5)*.242,3.81+h*.5,0),Vector3(.244,h,4.883),.243)
	_door(Vector3(0,.21,2.379),1.42,2.42)
	_board(Vector3(0,.103,2.712),Vector3(2.14,.22,.93),.224)
	for s: int in [-1,1]:
		_window(Vector3(2.507*s,1.93,.11),s*PI*.5,true,.073)
		for k: int in [-1,1]:
			_board(Vector3(2.416*s,1.93,2.237*k),Vector3(.312,3.851,.337),.436)
	_turned(Vector3.UP*4.88,[Vector2(.91,0),Vector2(.91,1.76),Vector2(1.12,1.83),
			Vector2(.57,2.46),Vector2(.451,2.61),Vector2(.737,3.04),Vector2(.784,3.321),
			Vector2(.67,3.61),Vector2(.37,3.847),Vector2(.089,4.193)],.106)
	for i in 6:
		var b := Basis(Vector3.UP,i*TAU/6.)
		_board(b.z*.894+Vector3.UP*6.034,Vector3(.281,.693,.084),.052,b)
	_board(Vector3(0,9.573,0),Vector3(.092,1.36,.092),.123)
	for i in 3:
		_board(Vector3(0,9.27+.346*i,0),Vector3(.69 if i!=1 else 1.05,.081,.081),
				.123,Basis(Vector3.BACK,.38 if i==0 else .0))


func cowhouse() -> void:
	_logs(5.29,2.83,3.23,14,.123)
	_roof(5.68,3.29,3.28,1.668)
	_door(Vector3(0,.0,2.97),1.56,2.51,true)
	for j in 4:
		_window(Vector3((1.57+j%2*2.29)*(1 if j<2 else -1),1.78,2.96),.0,true,.051)
	for i in 12:
		_board(Vector3((i-5.5)*.132,1.16,3.052),Vector3(.129,2.26,.067),.096+.008*(i%3))
	_board(Vector3(.0,1.046,3.17),Vector3(1.843,.159,.124),.186,Basis(Vector3.BACK,-.36))


func trough() -> void:
	for s: int in [-1,1]:
		_board(Vector3(0,.32,.271*s),Vector3(2.92,.52,.085),.116,Basis(Vector3.RIGHT,.18*s))
		_board(Vector3(1.42*s,.318,.0),Vector3(.122,.512,.571),.114)
	_board(Vector3(0,.388,0),Vector3(2.79,.026,.495),.053)


func wattle() -> void:
	for i in 7:
		_board(Vector3(i-3,.634,0),Vector3(.067,1.34,.075),.134,Basis(Vector3.BACK,.047*cos(i*2.21)))
	for i in 6:
		for j in 17:
			var a := Vector3(i-3,.16+j*.061,.063 if (i+j)%2 else -.063)
			_timber(a,a+Vector3(1.041,.014*sin(i*4.1),-2.*a.z),.047,.096+.021*(j%4))


func picket_gate() -> void:
	_gate_leaf(-1)
	_gate_leaf(1)
	for s: int in [-1,1]:
		_board(Vector3(s*2.19,1.27,0),Vector3(.26,2.54,.26),.219)
		_board(Vector3(s*2.19,2.43,0),Vector3(.341,.146,.349),.429)
		_board(Vector3(s*2.19,2.68,0),Vector3(.196,.357,.191),.247)


func _gate_leaf(side: int) -> void:
	for j in 12:
		var h := 1.731+.216*cos(j*.27)
		var p := Vector3(side*(.091+j*.17),h*.5,.0)
		_board(p,Vector3(.13,h,.083),.179+.02*(j%3))
		_board(p+Vector3.UP*h*.5,Vector3(.092,.092,.083),.259,Basis(Vector3.BACK,.785))
	for y in [.34,1.19]:
		_board(Vector3(side*1.047,y,-.09),Vector3(2.073,.142,.094),.181)


func annex() -> void:
	_logs(6.42,2.98,3.44,17,.213)
	_roof(6.89,3.52,3.49,1.55)
	for j in 5:
		var p := Vector3(-5.09+2.53*j,1.926,3.121)
		_window(p,.0,true,.052)
		if j in [0,3,4]:
			_board(p+Vector3(0,-.31,.216),Vector3(1.83,.153,.089),.126,Basis(Vector3.BACK,.187))
	_board(Vector3(.0,.558,3.092),Vector3(4.7,.22,.26),.13)
	# Lower frames have been reclaimed for the annex. One of the
	# five bays is closed with boards of visibly different widths.
	for j in 5:
		var x := -5.09+2.53*j
		_board(Vector3(x,2.742,3.196),Vector3(1.47,.088,.18),.178)
		for k in [-1.,1.]:
			_timber(Vector3(x+.49*k,2.581,3.117),Vector3(x+.51*k,2.726,3.326),.062,.121)
	for i in 6:
		_board(Vector3(2.519,1.491+i*.174,3.213),Vector3(.816,.154,.063),.182+.071*sin(2.29*i))
	_chimney(Vector3(-2.74,.0,-.433),5.87)


func bench_desk() -> void:
	for s: int in [-1,1]:
		_board(Vector3(.613*s,.346,0),Vector3(.108,.694,.73),.113)
		_board(Vector3(.614*s,.561,-.562),Vector3(.084,1.11,.082),.114,Basis(Vector3.RIGHT,-.21))
	_board(Vector3(0,.74,.181),Vector3(1.565,.06,.536),.186,Basis(Vector3.RIGHT,-.124))
	_board(Vector3(0,.711,.451),Vector3(1.53,.036,.043),.082)
	_board(Vector3(0,.437,-.35),Vector3(1.54,.071,.395),.18)
	_board(Vector3(0,.856,-.614),Vector3(1.53,.21,.062),.17)
	_turned(Vector3(-.481,.796,.291),[Vector2(.054,0),Vector2(.053,.081),Vector2(.028,.095),
			Vector2(0,.096)],IRON)


func order_board() -> void:
	for s: int in [-1,1]:
		_board(Vector3(1.414*s,1.321,0),Vector3(.154,2.71,.148),.139)
		_board(Vector3(0,2.723,.141*s),Vector3(3.48,.082,.408),.076,Basis(Vector3.RIGHT,s*.418))
	for i in 9:
		_board(Vector3(0,.751+i*.21,.122),Vector3(3.08,.201,.064),.143+.019*(i%3))
	for j in [0,1,3,4]: # Centre sheet moves in the wind (life scene).
		var p := Vector3(-1.094+.519*j,1.521+.247*cos(j*1.79),.177)
		_board(p,Vector3(.399,.557,.013),.535-.05*(j%3),Basis(Vector3.BACK,.04*sin(j*2.41)))
		_board(p+Vector3(0,.23,.012),Vector3(.021,.022,.014),IRON)
		_board(p+Vector3(0,.153,.012),Vector3(.167,.041,.009),.105)
		for k in 6:
			_board(p+Vector3(0,.076-k*.046,.011),Vector3(.27+.069*sin(k+j),.012,.006),.217)


func hothouse() -> void:
	# A cold frame, with two frames propped open and several broken panes.
	for i in 3:
		_board(Vector3(0,.17+i*.221,0),Vector3(7.31,.218,2.211),.109+.021*i)
	for j in 6:
		var b := Basis(Vector3.RIGHT,.51 if j%4==1 else .185)
		var p := Vector3((j-2.5)*1.219,.94,-1.15)+b.z*1.14
		for i in 4:
			_board(p+b.x*((i-1.5)*.298),Vector3(.042,.083,2.29),.373,b)
		for i in 7:
			_board(p+b.z*((i-3)*.356),Vector3(1.207,.083,.045),.391,b)
		if j%3!=0:
			_board(p,Vector3(1.027,.023,2.13),.125,b)


func woodshed() -> void:
	for s: int in [-1,1]:
		for k: int in [-1,1]:
			_board(Vector3(s*3.59,1.244,k*1.42),Vector3(.159,2.54,.157),.138)
		for i in 9:
			_board(Vector3(3.61*s,.126+i*.251,.0),Vector3(.134,.196,3.01),.132+.016*(i%3))
	_roof(3.92,1.784,2.457,.84)
	logs()
