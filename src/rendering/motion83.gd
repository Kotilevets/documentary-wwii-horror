extends RefCounted
## Analytic cues use the scene clock. Only an actor following a player keeps
## a history, and that history is reset on a time jump or a teleport.


static func breath(time: float, rate: float, offset := .0) -> float:
	# Short intake, longer release, then a soft rest. Drift the cadence
	# without accumulating frame deltas or sharing a timer among actors.
	var a := time*rate+offset
	var u := fposmod(a+.26*sin(.311*a)+.102*sin(.647*a),TAU)/TAU
	return 2.*(smoothstep(.0,.39,u)-smoothstep(.39,.958,u))-1.


static func fixation(time: float, offset: float) -> Vector2:
	# Hold one point, make a quick saccade, correct once and hold again.
	# Units are millimetres on the cornea. Keep directed looks dominant.
	var t := time+offset
	var u := t*.806+.094*sin(t*1.14)+.058*sin(t*.71)
	var k := floorf(u)
	var part := u-k
	var previous := Vector2(sin((k-1.)*4.92+offset),sin((k-1.)*3.47+offset))
	var next := Vector2(sin(k*4.92+offset),sin(k*3.47+offset))
	var sweep := smoothstep(.0,.053,part)+.084*(smoothstep(.0,.053,part)-smoothstep(.083,.138,part))
	return previous.lerp(next,sweep)*Vector2(.44,.24)


static func shoe(side: float, cycle: float, stride: float, support: float, pace: float,
		run: float, lane: float, spread: float, rest: float, motion: float) -> Transform3D:
	# Contact rolls around the heel and then the toe. Rotate the pivot
	# through the boot's toe-out as well, so the sole cannot skate sideways.
	var swing := clampf((cycle-support)/(1.-support),.0,1.)
	var carry := smoothstep(.0,1.,swing)
	var z := stride*(cycle-.5*support-carry)*pace+side*rest*(1.-pace)
	# Lift early for toe clearance and ease down before heel strike.
	var lift := sin(PI*swing)
	lift *= lift*(1.+.38*cos(PI*swing))*pace
	var strike := lerpf(.176,.108,run)
	var push := lerpf(-.356,-.622,run)
	var roll := strike*(1.-smoothstep(.0,.111,cycle))+push*smoothstep(support-.137,support,cycle)
	var pivot := Vector3(.0,-.079,.058 if roll>0. else -.171)
	if swing>0.:
		var tilt := smoothstep(.18,.88,swing)
		roll = lerpf(push,strike,tilt)
		pivot.z = lerpf(-.171,.058,tilt)
	var toe := Basis(Vector3.UP,-spread*side)
	var foot := toe*Basis(Vector3.RIGHT,roll*pace)
	var ankle := Vector3(side*(lane+.019*lift),.079+lift*lerpf(.102,.234,run)*motion,z)
	return Transform3D(foot,ankle+toe*pivot-foot*pivot)


class Balance:
	var pace := .0
	var run := .0
	var phase := .0
	var stride := 1.
	var _stance := .0
	var _pivot := .0
	var _lead := 0
	var _turn := .0
	var _feet := Vector2.ZERO
	var _lift := Vector2.ZERO

	func reset(start: float, moving: float, length: float, yaw: float) -> void:
		phase = fposmod(start,1.)
		pace = moving
		stride = length
		run = .0
		_stance = yaw
		_pivot = .0
		_turn = .0
		_feet = Vector2.ZERO
		_lift = Vector2.ZERO

	func advance(dt: float, travel: float, moving: float, length: float, yaw: float) -> void:
		if dt<=.0:
			return
		# A walking companion sometimes has to run to catch up. Measure
		# actual travel in body lengths so children take shorter steps.
		var speed := travel/dt
		var rush := smoothstep(1.86,3.54,speed)
		run = lerpf(run,rush,1.-exp(-10.*dt))
		var span := length*lerpf(1.,1.62,run)
		var target := maxf(moving,smoothstep(.03,.46,speed))
		pace = move_toward(pace,target,dt*(6.2 if target>pace else 4.1))
		if travel>.00001:
			phase = fposmod(phase+2.*travel/(stride+span),1.)
		stride = span
		# A small turn is taken up by the hips. Once the shoulders turn
		# further, step with the outer boot before bringing the other round.
		var offset := angle_difference(_stance,yaw)
		if pace>.0:
			_stance = yaw
			_pivot = .0
			_feet = _feet.move_toward(Vector2.ZERO,dt*6.)
			_lift = _lift.move_toward(Vector2.ZERO,dt*1.)
			return
		if _pivot==.0 and absf(offset)>.31:
			_lead = 0 if offset>0. else 1
			_turn = offset
			_pivot = .001
		if _pivot>.0:
			_pivot = minf(1.,_pivot+dt/.475)
			# Unwrap near the current step, even as the route turns past PI.
			# Once the leading sole lands, keep it at the very same heading.
			offset = _turn+angle_difference(_turn,offset)
			if _pivot<.49:
				_turn = lerpf(_turn,offset,1.-exp(-13.*dt))
		for i in 2:
			var progress := smoothstep(.0,.49,_pivot) if i==_lead else smoothstep(.51,1.,_pivot)
			_feet[i] = clampf(-offset+_turn*progress,-.86,.86)
			_lift[i] = maxf(.0,.057*sin(PI*progress))
		if _pivot>=1.:
			_stance = wrapf(_stance+_turn,-PI,PI)
			_turn = .0
			_pivot = .0

	func plant(index: int, step: Transform3D, motion: float) -> Transform3D:
		var yaw := Basis(Vector3.UP,_feet[index])
		var ankle := yaw*step.origin+Vector3.UP*_lift[index]*motion
		return Transform3D(yaw*step.basis,ankle)

	func weight() -> float:
		return _lift.x-_lift.y
