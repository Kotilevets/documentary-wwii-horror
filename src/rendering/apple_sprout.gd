extends Node3D
## The first apple seedling. Two oval cotyledons, two serrated leaves and
## a folded shoot all meet at the same stem. Dimensions in metres.
const Bed := preload("res://src/rendering/seed_bed.gd")
const LEAF := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
void fragment() {
	if (!FRONT_FACING) NORMAL=-NORMAL;
	float x=UV.x, y=abs(UV.y);
	float wire=1.-smoothstep(.012,.064,abs(y));
	float branch=abs(fract(x*7.-y*(.79-.24*y)+.5)-.5);
	float vein=(1.-smoothstep(.017,.059,branch))*(1.-y);
	float noise=texture(grain,UV*vec2(2.,.37)).r;
	vec3 grass=mix(vec3(.055,.207,.022),vec3(.224,.538,.043),x*.42+.4*y+noise*.46);
	grass=mix(grass,vec3(.60,.78,.161),.68*wire+.36*vein+.33*smoothstep(.85,.99,y));
	ALBEDO=grass;
	ROUGHNESS=.425;
	EMISSION=grass*.165;
	BACKLIGHT=grass*.51;
}"""
var _leaf := ShaderMaterial.new()
var _shoot := Node3D.new()
var _bark := StandardMaterial3D.new()
var _dew := StandardMaterial3D.new()
var _knot := Vector3(.003,.051,-.002)


func _ready() -> void:
	name = "FirstLeaves"
	# The middle pip was just behind centre in the original planting.
	var seed: Vector2 = Bed.LAND[1]
	position = Vector3(seed.x,.076,seed.y)
	_leaf.shader = Shader.new()
	_leaf.shader.code = LEAF
	_leaf.set_shader_parameter("grain",Bed.SOIL)
	_bark.albedo_color = Color("86a536")
	_bark.roughness = .73
	_dew.albedo_color = Color("a2d683")
	_dew.roughness = .045
	_dew.emission_enabled = true
	_dew.emission = Color("bcd586")
	_dew.emission_energy_multiplier = .23
	add_child(_shoot)
	var base := Vector3(0,-.01,0)
	for j in range(1,9):
		var u := j/8.
		var p := Vector3(0,-.01,0).lerp(_knot,u)+Vector3(.003,0,.002)*sin(PI*u)
		_shaft(base,p,.00172-.00078*u)
		base = p
	_shaft(_knot-Vector3.UP*.0006,_knot+Vector3.UP*.005,.00094)
	_blade(2.82,.044,.0117,.006,false)
	_blade(-.39,.041,.0128,.002,false)
	_blade(.74,.036,.0101,.032,true)
	_blade(-2.45,.037,.0122,.024,true)
	_blade(-.05,.014,.0036,.035,true)


func _shaft(a: Vector3,b: Vector3,r: float) -> void:
	var tube := CylinderMesh.new()
	tube.height = a.distance_to(b)+r*.43
	tube.top_radius = r
	tube.bottom_radius = r*1.11
	tube.radial_segments = 10
	tube.material = _bark
	var limb := MeshInstance3D.new()
	limb.mesh = tube
	limb.position = (a+b)*.5
	limb.basis = Basis(Quaternion(Vector3.UP,a.direction_to(b)))
	_shoot.add_child(limb)


func _blade(angle: float, length: float, width: float, height: float, serrated: bool) -> void:
	var axis := Vector3.RIGHT.rotated(Vector3.UP,angle)
	var cross_axis := axis.cross(Vector3.UP)
	var root := _knot+Vector3.UP*(.004 if serrated else -.005)
	var neck := root+axis*.0042+Vector3.UP*(.006 if serrated else .001)
	_shaft(root,neck,.00067)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(_leaf)
	for i in 45:
		var u := i/44.
		var r: float = width*pow(maxf(.00004,sin(u*PI)),.86 if serrated else .56)
		r *= 1.+(.29-u)*.39 if serrated else .89+.28*u
		var at := neck+axis*(u*length)+Vector3.UP*(u*height+.0096*sin(u*PI))
		at += cross_axis*.0013*sin(u*PI)
		for j in 9:
			var v := (j-4)*.25
			var rim := v*r
			if serrated and (j==0 or j==8) and i%3==1:
				rim *= 1.092
			var bow := r*(.21*absf(v)+.31*v*(1.-u*1.44)+.045*v*sin(26.*u))
			var p := at+cross_axis*rim+Vector3.UP*bow
			if i==27 and j==5 and angle==-.39:
				_bead(p+Vector3.UP*.00114)
			surface.set_uv(Vector2(u,v))
			surface.add_vertex(p)
			if i and j:
				for index in [-10,-1,0,0,-9,-10]:
					surface.add_index(9*i+j+index)
	surface.generate_normals()
	var leaf := MeshInstance3D.new()
	leaf.mesh = surface.commit()
	_shoot.add_child(leaf)


func _bead(p: Vector3) -> void:
	var droplet := MeshInstance3D.new()
	var orb := SphereMesh.new()
	orb.radius = .00178
	orb.height = .00272
	orb.material = _dew
	droplet.mesh = orb
	droplet.position = p
	_shoot.add_child(droplet)


func sample(clock: float, still: bool) -> void:
	var u := .0 if still else clock
	_shoot.rotation.z = .037*sin(u*2.56)+.012*sin(u*5.02)
	_shoot.rotation.x = .024*sin(u*1.37)
