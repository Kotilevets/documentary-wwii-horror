extends Node3D
## The same child leaves the bench, carrying a folded handkerchief in both mittens.
const Crew := preload("res://src/rendering/camp_family.gd")
const Soil := preload("res://src/rendering/seed_bed.gd")
const START := Vector3(-.51,0.,-4.875)
var child: Crew.Whistler
var pips := Node3D.new()
var home := Transform3D()
var destination := Vector3.ZERO
var route := Vector3.ZERO
var distance := 0.
var footfall := 0
var carrying := true


func prepare(boy: Crew.Whistler) -> void:
	child = boy
	home = boy.transform
	boy.add_child(self)
	var cloth := MeshInstance3D.new()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 32
	for i in N+1:
		for j in N+1:
			var u := float(j)/N
			var v := float(i)/N
			var x := 2.*u-1.
			var z := 2.*v-1.
			var f := maxf(absf(x),absf(z))
			var fold := (.0042*cos(9.*x+3.*z)+.0023*sin(19.*z+5.*x))*f
			var h := .022*pow(f,4.)+fold+.004*sin(3.*x)*z
			surface.set_uv(Vector2(u,v))
			surface.add_vertex(Vector3(.083*x+.005*cos(7.*z),h,.066*z+.003*sin(8.*x)))
			if i*j>0:
				var n := i*(N+1)+j
				for at in [n-N-2,n-1,n,n,n-N-1,n-N-2]:
					surface.add_index(at)
	surface.generate_normals()
	cloth.mesh = surface.commit()
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """
shader_type spatial;
render_mode cull_disabled;
void fragment() {
	vec2 hem = min(UV,1.-UV);
	float d = min(hem.x,hem.y);
	vec2 thread = sin(6.283*UV*vec2(98.,85.));
	float line = step(.034,d)*(1.-step(.065,d))+step(.088,d)*(1.-step(.099,d));
	float fold = .94+.04*thread.x*thread.y+.02*thread.y;
	ALBEDO = mix(vec3(.74,.611,.389),vec3(.045,.198,.205),line)*fold;
	ROUGHNESS = .91;
}"""
	cloth.material_override = mat
	add_child(cloth)
	add_child(pips)
	var pit := Soil.pip_mesh()
	for j in 3:
		var pip := MeshInstance3D.new()
		pip.mesh = pit
		pip.position = [Vector3(-.017,.003,.001),Vector3(.007,.003,-.012),Vector3(.021,.004,.009)][j]
		pip.rotation = Vector3(.04,-.74+.93*j,.02)
		pips.add_child(pip)


func head_for(site: Vector3) -> void:
	destination = site+Vector3(.60,0.,.23)
	route = destination-START
	distance = 0.
	footfall = 0


# Smooth acceleration and braking with a constant stride on the path.
func travel(u: float) -> void:
	var a := .13
	var amount := u-.5*a
	if u<a:
		amount = u*u/(2.*a)
	elif u>1.-a:
		amount = 1.-a-(1.-u)*(1.-u)/(2.*a)
	amount /= 1.-a
	distance = route.length()*amount
	var heading := atan2(route.x,route.z)
	var turn := smoothstep(.83,1.,u)
	child.global_position = START+route*amount+Vector3(.44*sin(PI*amount),0.,0.)
	child.rotation.y = lerp_angle(lerp_angle(home.basis.get_euler().y,heading,smoothstep(0.,.16,u)),-2.62,turn)


func pose(t: float, voice: float, show_pips: float, gait: float, down: float, smile: float) -> void:
	child.toy.visible = false
	stride(t,voice,gait,down,smile)
	visible = carrying
	position = child._body.transform*Vector3(.002,.191+.062*show_pips,.207+.095*show_pips)
	rotation = Vector3(.11+.21*show_pips,.07+.031*sin(distance*PI/.452)*gait,-.034+.018*sin(3.*t))
	for i in 2:
		if carrying:
			var point := transform*Vector3(float(2*i-1)*.061,-.036,.001)
			_support(i,point)
		else:
			child._pose_arm(i,0.)


func stride(t: float, voice: float, gait: float, down: float, smile: float) -> void:
	var swing := distance*PI/.452
	var sway := sin(swing)*gait
	# Plant the supporting sole, including the toe as the heel rolls over.
	var drop := 0.
	for i in 2:
		var cycle := swing+PI*i
		var knee := (.16+.85*maxf(0.,-sin(cycle)))*gait
		var thigh := -.425*cos(cycle)*gait-.56*knee
		var shin := thigh+knee
		child.hips[i].rotation.x = thigh
		child.knees[i].rotation.x = knee
		var reach := .259*cos(thigh)+.022*sin(thigh)+.344*cos(shin)
		reach += (.117 if shin>0. else -.08)*sin(shin)
		drop = maxf(drop,reach)
	for hip in child.hips:
		hip.position.y = drop
	child._body.position += Vector3(.016*sway,drop-.603,.012*down)
	child._body.rotation.x += .093*gait+.087*down
	child._body.rotation.y += .091*sway
	child._head.position = child._body.transform*Vector3(.007,.486,.006)
	child._head.rotate_x(.59*down+.019*sin(t*2.7))
	preload("res://src/rendering/throat97.gd").bind_pose(child._skin,child._head,child._body,Vector3(.007,.344,.008),.05,.052,.072)
	child._skin.set_shader_parameter("speech",voice)
	child.dress86(t,GameState.flag("reduce_motion"))
	preload("res://src/rendering/performance84.gd").react(child,child._skin,t,voice,.33*smile,.14)
	preload("res://src/rendering/mood89.gd").accent(child._skin,t,smile)
	child._skin.set_shader_parameter("look",Vector2(.32,-2.3*down+.61))


func _support(i: int, point: Vector3) -> void:
	var side := float(2*i-1)
	var shoulder := child._body.transform*Vector3(.117*side,.308,.007)
	var mitten := child._palms[i]
	mitten.rotation = Vector3(-.03,-.74*side,.27*side)
	var wrist := point-mitten.basis*Vector3(0,0,.043)
	var axis := shoulder.direction_to(wrist)
	var span := shoulder.distance_to(wrist)
	var along := (.211*.211-.19*.19+span*span)/(2.*span)
	var pole := Vector3(.093*side,-1.,-.51).slide(axis).normalized()
	var elbow := shoulder+axis*along+pole*sqrt(maxf(0.,.211*.211-along*along))
	mitten.position = wrist
	child._upper[i].transform = Transform3D(Basis(Quaternion(Vector3.UP,shoulder.direction_to(elbow))),shoulder)
	child._lower[i].transform = Transform3D(Basis(Quaternion(Vector3.UP,elbow.direction_to(wrist))),elbow)
	preload("res://src/rendering/joints85.gd").follow(child._upper[i],child._lower[i],.211,.047,false,child._body)


func back() -> void:
	child.transform = home
	child.toy.visible = true
	visible = false
	for i in 2:
		child.hips[i].position.y = .603
		child.hips[i].rotation = Vector3.ZERO
		child.knees[i].rotation = Vector3.ZERO
