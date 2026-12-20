extends Node3D
## The surviving piers follow a regular pitch. The suspended ends no
## longer meet that grid. All dimensions below are in metres.
const Timber := preload("res://src/rendering/ferry_boat.gd").Timber
const X := -5.0
const BANK := 2.8
const FAR := -28.8
const TIMBERS := [-2.6,-7.2,-11.8,-16.4,-21.0,-25.6]
var _rng := RandomNumberGenerator.new()


func build(quality: int) -> void:
	_rng.seed = 419
	var m := Timber.new()
	for i in TIMBERS.size():
		_trestle(m,i,quality)
	_breach(m)
	m.mount(self,"BrokenTrestles")
	_span(m,BANK,-4.75,0.68,1.14,quality)
	_span(m,FAR,-18.96,0.68,1.15,quality)
	m.mount(self,"TimberDecks")
	_pier(m,quality)
	m.mount(self,"Landing")
	_mooring(m)
	m.mount(self,"WillowPost")


func _trestle(m: Timber, index: int, quality: int) -> void:
	var z: float = TIMBERS[index]
	var standing := index==0 or index>=4
	var h := 0.924 if index==0 else (0.945 if index==4 else 0.726)
	if standing:
		m.beam(Vector3(X-2,h-0.155,z),Vector3(X+2,h-0.155,z),0.29,0.25,0.126)
	for s: float in [-1,0,1]:
		var bottom := Vector3(X+s*1.52,-0.36,z)
		var top := Vector3(bottom.x,h-0.22,z)
		if not standing:
			var drift := _rng.randf_range(-0.49,0.51)
			top = Vector3(bottom.x+drift,_rng.randf_range(0.36,1.39),z+drift*0.52)
			if index==1 and s>0:
				top = Vector3(bottom.x-0.23,1.036,z)
		m.rod(bottom,top,0.166,0.104+0.026*s,10,0.137)
		var v := bottom.direction_to(top)
		m.rod(top-0.14*v,top-0.085*v,0.153,0.044,10)
		if not standing:
			for i in (7 if quality>0 else 4):
				var angle := TAU*i/7
				var a := top+Vector3(cos(angle),0,sin(angle))*0.099
				var b := a+v*_rng.randf_range(0.05,0.39)+Vector3(cos(angle),0,sin(angle))*0.068
				m.rod(a-v*0.07,b,0.034,0.216,5,0.003)
		elif s:
			var a := Vector3(X+1.52*s,-0.03,z+0.192)
			var b := Vector3(X,h-0.19,z+0.192)
			m.beam(a,b,0.126,0.155,0.146)
			m.rod(a+Vector3.UP*0.107,a+Vector3.UP*0.107+Vector3.BACK*0.09,0.032,0.047)
	if not standing:
		var j := float(index%2)*2.0-1.0
		var p := Vector3(X-1.69,0.17+0.43*j,z+0.188)
		m.beam(p,Vector3(X+1.79,0.18-0.57*j,z+0.16),0.21,0.17,0.108)


func _span(m: Timber, start: float, stop: float, y0: float, y1: float, quality: int) -> void:
	var run := Vector3(0,y1-y0,stop-start)
	var dir := signf(stop-start)
	var first := Vector3(X,y0,start)
	var end := first+run
	var count := ceili(absf(stop-start)/0.24)
	for i in count:
		var p := first+run*((i+0.5)/count)
		p.y -= 0.045+_rng.randf_range(-0.006,0.006)
		var left := _rng.randf_range(1.76,1.847)
		var right := _rng.randf_range(1.76,1.847)
		if i>=count-2:
			if dir<0:
				right -= 0.6
			else:
				left -= 0.7
		m.beam(p-Vector3.RIGHT*left,p+Vector3.RIGHT*right,absf(run.z)/count-0.009,0.09,
				_rng.randf_range(0.148,0.316))
		if quality>0:
			for s: float in [-1,1]:
				var bolt := p+Vector3.RIGHT*1.347*s
				if i<count-2:
					m.rod(bolt+Vector3.UP*0.042,bolt+Vector3.UP*0.054,0.017,0.042,6)
	for s: float in [-1,1]:
		for offset: float in [0.42,1.46]:
			var p := Vector3(s*offset,-0.172,0)
			m.beam(first+p,end+p,0.211,0.223,0.086)
			var snap := end+p+Vector3.BACK*dir*_rng.randf_range(0.18,1.23)
			snap.y -= _rng.randf_range(0.076,0.46)
			m.beam(end+p,snap,0.21,0.226,0.113)
			for i in 6:
				var split := snap+Vector3((i%3-1)*0.064,0.042*(i%2*2-1),0)
				var tail := split+Vector3(_rng.randf_range(-0.083,0.076),-_rng.randf_range(0.03,0.29),
						dir*_rng.randf_range(0.061,0.52))
				m.rod(split-Vector3.BACK*dir*0.09,tail,0.051,0.24,5,0.002)
		var track := Vector3(s*0.89,0.019,0)
		m.beam(first+track,end+track-run*0.06,0.293,0.043,0.181)
		var end_track := end+track+Vector3(0.134*s,-0.426,1.65*dir)
		m.beam(end+track-run*0.062,end_track,0.287,0.047,0.136)
		var edge := Vector3(s*1.632,0.084,0)
		m.beam(first+edge,end+edge-run*0.08,0.176,0.179,0.128)
		var posts := ceili(run.length()/1.852)
		var prev := Vector3.ZERO
		for i in posts+1:
			var p := first+run*(0.915*i/posts)+edge
			var h := 1.068
			var top := p+Vector3(s*0.026,h,0)
			if i==posts:
				top += Vector3(0.58*s,-0.419,dir*0.21)
			var foot := p-Vector3.UP*0.401
			m.beam(foot,top,0.147,0.137,0.152,Vector3.RIGHT)
			var sp := p+Vector3.RIGHT*s*0.058
			m.rod(sp,sp+Vector3.RIGHT*0.054*s,0.029,0.052)
			if i>0:
				var span := top-prev
				var mid := Vector3.UP*0.48
				if i<posts:
					m.beam(prev-mid,top-mid,0.085,0.113,0.101)
					m.beam(prev,top,0.145,0.118,0.203)
				else:
					m.beam(prev,prev+span*0.59+Vector3.UP*0.12,0.142,0.114,0.183)
					m.beam(top,top-span*0.28-Vector3.UP*0.37,0.141,0.108,0.144)
					m.beam(prev-mid,prev+span*0.73-Vector3.UP*0.82,0.09,0.097,0.155)
			if i==posts:
				var low := top+Vector3(s*0.417,-1.62,dir*1.18)
				_sag(m,top,low,0.375,0.026,0.123)
				m.beam(low,low+Vector3(0.167*s,-0.98,dir*0.82),0.145,0.133,0.161)
			prev = top


func _breach(m: Timber) -> void:
	# Two slanted girders and part of the near deck slipped together.
	var high := Vector3(X,0.827,-4.898)
	var low := Vector3(X-0.87,-0.17,-10.141)
	var axis := high.direction_to(low)
	var cross := Vector3(1,-0.17,-0.14).normalized()
	var normal := cross.cross(axis).normalized()
	for s: float in [-1,1]:
		var offset := cross*s*1.224
		m.beam(high+offset,low+offset,0.181,0.24,0.116,normal)
	for i in range(2,19):
		if i in [3,6,7,14]:
			continue
		var p := high.lerp(low,i/18.0)+normal*0.163
		var jut := _rng.randf_range(0.04,1.07) if i%3==0 else 1.53
		m.beam(p-cross*1.53,p+cross*jut,0.222,0.087,_rng.randf_range(0.094,0.195),normal)
	m.beam(Vector3(X+1.44,1.21,-7.33),Vector3(X-0.83,0.34,-10.628),0.19,0.172,0.14)
	m.beam(Vector3(X-1.98,-0.20,-14.68),Vector3(X+1.65,0.66,-17.03),0.18,0.16,0.09)
	m.beam(Vector3(X+1.48,-0.10,-13.21),Vector3(X-1.49,0.71,-16.74),0.18,0.166,0.121)


func _sag(m: Timber, a: Vector3, b: Vector3, slack: float, radius: float, tone: float) -> void:
	var prev := a
	for i in range(1,17):
		var t := i/16.0
		var p := a.lerp(b,t)-Vector3.UP*(4*t*(1-t)*slack)
		m.rod(prev,p,radius,tone,6)
		prev = p


func _mooring(m: Timber) -> void:
	var a := Vector3(7,0,-0.3)
	m.rod(a-Vector3.UP*0.39,a+Vector3.UP*0.919,0.098,0.127,10,0.084)
	m.rod(a+Vector3.UP*0.863,a+Vector3.UP*0.893,0.094,0.058,10)
	for i in 6:
		m.cord(a+Vector3.UP*(0.638+0.027*i),Vector2(0.104,0.104),0.014,0.286,0.027)
	_sag(m,a+Vector3(0.094,0.72,0),a+Vector3(0.18,0.309,0.08),0.127,0.015,0.316)
	_sag(m,a+Vector3(-0.09,0.72,0),a+Vector3(-0.24,0.113,-0.08),0.118,0.014,0.237)


func _pier(m: Timber, quality: int) -> void:
	var p := Vector3(12,0.43,-25)
	var end := Vector3(12,0.642,-28.8)
	for s: float in [-1,1]:
		var v := Vector3(s*1.63,-0.139,0)
		m.beam(p+v,end+v,0.209,0.173,0.119)
		for z: float in [-25.19,-27.14]:
			var foot := Vector3(12+s*1.85,-0.43,z)
			var top := foot+Vector3.UP*(1.71 if z>-26 else 1.34)
			m.rod(foot,top,0.145,0.142,11,0.113)
			m.rod(top-Vector3.UP*0.15,top-Vector3.UP*0.083,0.122,0.073,11)
			var base := top-Vector3.UP*0.44
			for i in 4:
				m.cord(base+Vector3.UP*(0.042*i),Vector2(0.131,0.131),0.024,0.296,0.04)
		m.beam(Vector3(12+s*1.832,0.547,-25.32),Vector3(12+s*1.832,0.737,-28.614),
				0.149,0.125,0.149)
	for i in 16:
		var a := p.lerp(end,(i+0.5)/16)
		var w := 2.0+_rng.randf_range(-0.036,0.031)
		m.beam(a-Vector3.RIGHT*w,a+Vector3.RIGHT*w,0.228,0.096,_rng.randf_range(0.161,0.334))
		if quality>0:
			for s: float in [-1,1]:
				var nail := a+Vector3.RIGHT*s*1.623
				m.rod(nail+Vector3.UP*0.044,nail+Vector3.UP*0.053,0.021,0.051)
	m.beam(p+Vector3(-1.85,-0.136,0),p+Vector3(1.85,-0.136,0),0.202,0.158,0.137)
	m.rod(Vector3(10.16,0.84,-25.03),Vector3(10.117,2.496,-25.03),0.046,0.153,9,0.035)
	# The rag tied at the bend is visible above the horizontal bank line.
	var origin := Vector3(10.117,2.405,-25.026)
	for i in 3:
		m.cord(origin+Vector3.UP*i*0.022,Vector2(0.044,0.047),0.019,0.691)
		m.cord(origin-Vector3.UP*(0.414+i*0.022),Vector2(0.044,0.047),0.019,0.62)
	for i in 17:
		for j in 6:
			var shade := 0.772 if j<5 else 0.653
			m.face(_rag(i,j),_rag(i+1,j),_rag(i+1,j+1),_rag(i,j+1),shade)


func _rag(i: int, j: int) -> Vector3:
	var t := i/17.0
	var v := j/6.0
	var edge := 0.074*sin(j*6.9)+0.118*cos(j*2.7)
	var x := 10.117-1.18*t+edge*pow(t,6)
	var y := 2.43-0.453*v-0.153*t+0.059*sin(t*8.01+v)*t
	var z := -25.023+t*(0.035+0.161*sin(10.3*t-0.877*v))
	return Vector3(x,y,z)
