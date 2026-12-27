extends Node3D
## A single lantern changes worlds at the threshold. The wrist always
## follows the top of the wire, even while the body swings underneath.
const Props := preload("res://src/rendering/study_props.gd")
const Hand := preload("res://src/player/hand_rig.gd")
const Room := preload("res://src/rendering/dugout_room.gd")
const TOP := .380
var hand := Hand.new()
var lamp := Node3D.new()
var source := OmniLight3D.new()
var handle := Node3D.new()
var dust: MeshInstance3D


static func halo(parent: Node3D, p: Vector3, span: float, power: float) -> void:
	var glow := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE*span
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = Room.HALO
	mat.set_shader_parameter("power",power)
	quad.material = mat
	glow.mesh = quad
	glow.position = p
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(glow)


func _ready() -> void:
	add_child(lamp)
	add_child(handle)
	hand.mount(handle)
	dust = Props.place(lamp,"lantern",Vector3.ZERO)
	if not dust:
		_stock()
	source.position = Vector3(0,.17,0)
	source.light_color = Color("ffba69")
	source.omni_range = 2.82
	source.omni_attenuation = 1.33
	lamp.add_child(source)
	halo(lamp,Vector3(0,.176,0),1.07,1.78)


func _stock() -> void:
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color("706451")
	brass.metallic = .47
	var warm := StandardMaterial3D.new()
	warm.albedo_color = Color("fff1bd")
	warm.emission_enabled = true
	warm.emission = Color("ffbb60")
	warm.emission_energy_multiplier = 2.16
	for data: Array in [[0.,.062,.087,.071],[.062,.192,.065,.054],[.254,.03,.088,.037],
			[.284,.023,.034,.025]]:
		var cyl := CylinderMesh.new()
		cyl.bottom_radius = data[2]
		cyl.top_radius = data[3]
		cyl.height = data[1]
		cyl.material = warm if data[0]==.062 else brass
		var piece := MeshInstance3D.new()
		piece.mesh = cyl
		piece.position.y = float(data[0])+float(data[1])*.5
		lamp.add_child(piece)
	for side in [-1,1]:
		var post := CylinderMesh.new()
		post.height = .23
		post.top_radius = .005
		post.bottom_radius = .006
		post.material = brass
		var rib := MeshInstance3D.new()
		rib.mesh = post
		rib.position = Vector3(side*.073,.152,0.)
		lamp.add_child(rib)
	var loop := TorusMesh.new()
	loop.inner_radius = .059
	loop.outer_radius = .065
	loop.material = brass
	var wire := MeshInstance3D.new()
	wire.mesh = loop
	wire.position.y = TOP-.065
	wire.rotation.x = PI*.5
	lamp.add_child(wire)


func set_at(base: Vector3, yaw: float, sway: float, reach: float, gain: float, t: float) -> void:
	transform = Transform3D(Basis(Vector3.UP,yaw),base)
	lamp.rotation.z = sway
	var at := Vector3.UP*TOP
	lamp.position = at-lamp.basis*at
	source.light_energy = gain*(1.+.026*sin(t*8.)+.016*cos(t*14.))
	handle.visible = reach>.001
	if handle.visible:
		var grip := smoothstep(.63,1.,reach)
		hand.pose(Vector4(.15,.24,.25,.29)+Vector4(.72,.66,.64,.56)*grip,.65*grip,.31)
		hand.wrist.basis = Basis(Vector3.UP,.41)*Basis(Vector3.RIGHT,-.24)*Basis(Vector3.BACK,-.16)
		var rest := at-hand.wrist.basis*Vector3(-.006,-.034,-.085)
		hand.wrist.position = rest+Vector3(.322,.08,.42)*(1.-reach)+Vector3.UP*.065*sin(reach*PI)
		hand.touch_axis(hand.wrist.transform.affine_inverse()*at,
				hand.wrist.basis.inverse()*lamp.basis.x,.003,grip)
		hand.aim_sleeve(hand.wrist.position+Vector3(.192,-.095,.307))
