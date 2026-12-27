extends RefCounted
## Model in millimetres. Scalp rows sweep upwards from the hairline, and
## each smaller ribbon has its own root, lift, tapered tip and fibre chart.
## Walkers inherit the head bind and a single permanent skinned surface.
## Staged actors reuse a cached mesh on their existing Head transform.
enum Style { CROPPED, CAP, SCARF, BONNET, BOY, PART, BRAIDS, PINNED, SILVER, ROAD, GREY, STRAW }
const Dynamics := preload("res://src/rendering/tresses85.gd")
const FINISH := """
shader_type spatial;
render_mode cull_disabled;
#include "res://src/rendering/shaders/hair84.gdshaderinc"
#include "res://src/rendering/shaders/locks85.gdshaderinc"
instance uniform vec3 lock85 = vec3(0.);
instance uniform vec3 left_mid85 = vec3(0.);
instance uniform vec3 left_tip85 = vec3(0.);
instance uniform vec3 right_mid85 = vec3(0.);
instance uniform vec3 right_tip85 = vec3(0.);
void vertex(){
	if(UV.y>.99){
		bool right85=UV.y>1.49;
		UV.y-=right85?1.5:1.;
		VERTEX+=plait85(UV.y,right85?right_mid85:left_mid85,right85?right_tip85:left_tip85);
	}else{
		VERTEX+=lock85*lock_weight85(COLOR.a);
	}
}
void fragment(){
	vec3 tone=strand_pigment(COLOR.rgb,UV);
	ALBEDO=tone;
	ROUGHNESS=.57;
	SPECULAR=.16;
	EMISSION=strand_gloss(UV,VERTEX,NORMAL,VIEW)*smoothstep(.0,.155,tone.r);
}
"""
static var _meshes := {}
static var _material: ShaderMaterial
var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _uv := PackedVector2Array()
var _paint := PackedColorArray()
var _indices := PackedInt32Array()
var _style: Style
var _fine := true
var _shade: Color
var _wrap := false
var _short := false
var _split := .0
var _width := 1.
var _depth := 1.
var _height := 1.
var _offset := .0


func stage(head: Node3D, style: Style, tint: Color, fine := true) -> MeshInstance3D:
	var key := Vector3i(style,int(fine),tint.to_rgba32() >> 8)
	if not _meshes.has(key):
		_meshes[key] = bake(style,tint,fine)
	if not _material:
		_material = ShaderMaterial.new()
		_material.shader = Shader.new()
		_material.shader.code = FINISH
	var item := MeshInstance3D.new()
	item.name = "Locks"
	item.mesh = _meshes[key]
	item.material_override = _material
	item.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var spring := Dynamics.new()
	spring.braided = style==Style.ROAD
	spring.road = spring.braided
	item.set_meta(&"dynamics85",spring)
	head.add_child(item)
	return item


static func move_locks(head: Node3D, clock: float, still := false, breeze := .0) -> void:
	var item := head.get_node_or_null(^"Locks") as MeshInstance3D
	if not item:
		return
	var spring: Dynamics = item.get_meta(&"dynamics85")
	var frame := head.global_transform if head.is_inside_tree() else head.transform
	# The girl at the roadside rests against her mother's torso.
	var shoulder := Vector3.ZERO
	var axis := Vector3.RIGHT
	if spring.road:
		var inverse := head.basis.inverse()
		shoulder = inverse*Vector3(.0,-.224,.021)
		axis = (inverse*Vector3.RIGHT).normalized()
	spring.advance(clock,frame,still or GameState.flag("reduce_motion"),breeze,shoulder,axis)
	item.set_instance_shader_parameter(&"lock85",spring.locks)
	if spring.braided:
		item.set_instance_shader_parameter(&"left_mid85",spring.mid[0])
		item.set_instance_shader_parameter(&"left_tip85",spring.tip[0])
		item.set_instance_shader_parameter(&"right_mid85",spring.mid[1])
		item.set_instance_shader_parameter(&"right_tip85",spring.tip[1])


func sew(batch, style: Style, tint: Color, size: float) -> void:
	_grow(style,tint,batch.fine,true)
	var origin: int = batch.count
	for i in _points.size():
		batch.point(_points[i]*size,_normals[i],_uv[i],_paint[i])
	for index in _indices:
		batch.surface.add_index(origin+index)


func bake(style: Style, tint: Color, fine: bool) -> ArrayMesh:
	_grow(style,tint,fine,false)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _points
	a[Mesh.ARRAY_NORMAL] = _normals
	a[Mesh.ARRAY_COLOR] = _paint
	a[Mesh.ARRAY_TEX_UV] = _uv
	a[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	return mesh


func _grow(style: Style, tint: Color, fine: bool, walk: bool) -> void:
	_style = style
	_shade = tint
	_fine = fine
	_short = style in [Style.CAP,Style.CROPPED,Style.BONNET,Style.STRAW]
	_wrap = style == Style.SCARF
	_width = .916 if walk else (.932 if style in [Style.SCARF,Style.BONNET,Style.ROAD,Style.BOY,Style.SILVER] else 1.)
	_depth = .963 if style in [Style.SCARF,Style.BONNET,Style.ROAD,Style.BOY] else 1.
	_height = .992 if walk else 1.
	_offset = -11. if walk else .0
	if _wrap:
		_width = .867
		_height = .997
		_depth = .997 if walk else .935
	if walk and style in [Style.BRAIDS,Style.BOY]:
		_height = .88
	_split = .041 if _wrap or style in [Style.BRAIDS,Style.ROAD,Style.SILVER] else -.39 if style in [Style.BOY,Style.GREY] else .37
	_crown()
	if not _short:
		_edge()
	for side: float in [-1,1]:
		_temple(side)
		if style in [Style.BRAIDS,Style.ROAD]:
			_plait(side)
	if style in [Style.BOY,Style.BONNET,Style.ROAD]:
		_fringe()
	if style in [Style.PINNED,Style.SILVER]:
		_knot()


func _put(p: Vector3, n: Vector3, chart: Vector2, shade: float, free := .0) -> void:
	_points.append(.001*p)
	_normals.append(n.normalized())
	_uv.append(.001*chart)
	var c := _shade*clampf(shade,.21,1.98)
	# Twelve quantized levels in the existing hair mask.
	c.a = (226.+roundf(free*11.))/255.
	_paint.append(c)


func _join(origin: int, columns: int, rows: int) -> void:
	for j in rows-1:
		var start := origin+j*columns
		for i in columns-1:
			var a := start+i
			var b := a+columns
			_indices.append_array(PackedInt32Array([a,a+1,b,a+1,b+1,b]))


func _line(a: float) -> float:
	var u := absf(a)
	var part := absf(a-_split)
	var old := 8. if _style==Style.GREY else 0.
	var line := 73.+old+5.1*sin(3.3*u)-1.4*cos(11.*a)+1.2*sin(23.*a)
	line += 4.7*(1.-smoothstep(.0,.083,part))
	line -= (50.+old)*smoothstep(.56,1.28,u)
	line -= 28.*exp(-pow(absf(u-1.177)*8.,2.))
	line -= 70.*smoothstep(1.48,2.38,u)
	if _short:
		line -= 13.*(1.-smoothstep(.45,1.23,u))
	if _style==Style.STRAW:
		# Blend into the temple under the slanted brim.
		line = lerpf(83.-4.*sin(a),line,smoothstep(.52,.98,u))
	if _wrap:
		line += 2.4*cos(a*3.1)-5.
	return line


# The part is a shallow depression, with different lift on opposite banks.
# The sweep narrows at the crown rather than ending at a flat horizontal cut.
func _root(a: float, t: float) -> Vector3:
	var h := _line(a)
	var y := lerpf(h,125.,t)
	var top := smoothstep(78.,140.,y)
	var nape := 1.-smoothstep(-61.,19.,y)
	var v := absf(a-_split)
	var fork := 1.-smoothstep(.012,.087,v)
	var fore := 1.-smoothstep(.52,1.88,absf(a))
	var amount := .16 if _short or _wrap else .31
	var side := tanh((a-_split)*7.)
	var sweep := -.38 if _style in [Style.GREY,Style.SILVER,Style.PINNED] else .03
	var angle := a+(amount*fore*side+.14*sin(a)+sweep*fore)*sin(PI*t)
	var wave := sin(31.*a+1.3*sin(7.*t+a))+.69*sin(57.*a-3.*t)
	var fill := 3.7 if _short else (6.2 if _wrap else 8.7+1.6*fore)
	var lift := lerpf(-3.,fill+.91*wave-4.8*fork,smoothstep(.0,.21,t))
	var radial := lift*(1.-top*.84)
	var r := (98.7-17.*nape-35.*top)*_width+radial
	var d := (115.7-11.*nape-38.*top)*_depth+radial
	var x := r*sin(angle)
	var z := 4.+6.*top-9.*nape-d*cos(angle)
	y = y*_height+_offset+lift*(.29+.71*top)
	if _style==Style.BOY:
		y+=7.*fore*sin(PI*t)
	if _wrap:
		z-=1.5*fore
	var apex := Vector3(-2.,(126.+fill)*_height+_offset,10.)
	var p := Vector3(x,y,z).lerp(apex,smoothstep(.87,1.,t))
	if _style==Style.ROAD or (_style==Style.BOY and _offset==0.):
		# The close-up child face has a taller cranium than the street
		# rig. Add room above the temples as the child bows her head.
		var cap := smoothstep(74.,118.,p.y)
		p.y += 9.*cap
		p.x *= 1.+.045*cap
		p.z *= 1.+.055*cap
	if _short:
		var covered := smoothstep(44.,87.,p.y)
		p.x *= 1.-.078*covered
		p.z *= 1.-.094*covered
	if _wrap:
		# Only the hairline and the first waves are visible under a scarf.
		var tuck := smoothstep(.34,.72,t)
		p.x*=1.-.14*tuck
		p.y-=22.*tuck
		p.z*=1.-.14*tuck
	return p


func _outward(p: Vector3) -> Vector3:
	return Vector3(p.x,(p.y-36.)*.92,p.z*.85).normalized()


func _crown() -> void:
	var columns := 132 if _fine else 52
	var rows := 15 if _fine else 9
	if _short or _wrap:
		columns = 87 if _fine else 43
		rows = 11 if _fine else 6
	var start := _points.size()
	for j in rows+1:
		var t := float(j)/rows
		for i in columns+1:
			var a := TAU*i/columns-PI
			var p := _root(a,t)
			var flow := .86+.15*sin(38.*a)+.107*sin(a*79.)
			var pigment := flow*(.43+.56*smoothstep(.0,.31,t))
			pigment *= .89+.12*cos(5.1*a+1.9*t)-.22*(1.-smoothstep(.0,.055,absf(a-_split)))
			_put(p,_outward(p),Vector2(a*99.,t*164.),pigment)
	_join(start,columns+1,rows+1)
	# Macro locks are supported by the scalp even between wisps.
	var locks := (35 if _short or _wrap else 68) if _fine else (10 if _short or _wrap else 18)
	for i in locks:
		var a := (i+.5+.31*sin(i*8.81))*TAU/locks-PI
		if _wrap and absf(a)>1.24:
			continue
		var distance := .73+.17*sin(11.*i)
		var width := 5.18+.96*sin(i*5.2)
		if _short or _wrap:
			width *= .69
		var points := PackedVector3Array()
		var n := 11 if _fine else 6
		for j in n+1:
			var u := float(j)/n
			var p := _root(a+.013*sin(7.5*u+4.18*i),u*distance)
			var lift := (.62+1.7*sin(u*PI))*(.51 if _short or _wrap else 1.)
			p += _outward(p)*(lift-1.43*smoothstep(.78,.97,u))
			points.append(p)
		_ribbon(points,width,.86+.22*sin(i*13.4),i,3 if _fine else 2)
		if _fine and absf(a)<2.13:
			var loose := PackedVector3Array()
			for k in points.size():
				var p := points[k]
				var v := float(k)/n
				p += _outward(p)*(.62+3.1*sin(PI*v)-2.4*v)
				p.x += (2.1+.63*sin(i+6.*v))*sin(v*PI)
				p.y -= 2.*sin(i*.28)*sin(v*TAU)
				loose.append(p)
			_ribbon(loose,.34,1.22+.25*cos(i*27.),i+130,2)


func _ribbon(points: PackedVector3Array, width: float, shade: float, seed_i: int, columns: int) -> void:
	var first := _points.size()
	var along := 0.
	for i in points.size():
		var p := points[i]
		var prev := points[maxi(i-1,0)]
		var next := points[mini(i+1,points.size()-1)]
		var tangent := prev.direction_to(next)
		var n := _outward(p)
		var across := n.cross(tangent).normalized()
		n = tangent.cross(across)
		var t := float(i)/(points.size()-1)
		var free := smoothstep(.0,.91,t)
		if _short or _wrap:
			# Keep the strand inside the cap, with some freedom near the ear.
			var edge := 44. if _short else 61.
			free *= .49*(1.-smoothstep(edge-21.,edge+4.,p.y-_offset))
		elif seed_i>=130:
			free *= .84
		else:
			free *= .64+.23*cos(2.61*seed_i)
		var radius := width*(.36+.64*smoothstep(.0,.23,t))*(1.-.994*pow(t,2.4))
		along += p.distance_to(prev)
		for j in columns:
			var u := 2.*j/(columns-1)-1.
			var ridge := .34*radius*(1.-u*u)
			var norm := n+across*u*.44
			var chart := Vector2(seed_i*3.17+width*u,along)
			_put(p+across*radius*u+n*ridge,norm,chart,shade*(.69+.38*sin(t*PI)),free)
	_join(first,columns,points.size())


func _edge() -> void:
	# Fine, uneven wisps breaking up the skin boundary. Their first
	# vertices emerge from the skull and their tails lie on the scalp.
	var count := 61 if _fine else 12
	for i in count:
		var a := (i+.27*sin(i*1.7))/count*1.98-.99
		var direction := tanh((a-_split)*9.)
		var p := _root(a,.11)
		var q := _root(a+.096*direction,.27)
		var tip := p + Vector3(-4.3*direction,-7.-5.*cos(i*3.1),-.8)
		tip.z += -2.2*sin(27.*a)+1.2
		var path := PackedVector3Array()
		var n := 8 if _fine else 4
		for j in n+1:
			var t := float(j)/n
			var w := sin(t*PI)
			var v := q.lerp(tip,t)
			v += _outward(v)*(w*4.-1.+1.2*w*sin(7.*a))
			v.y -= 4.1*w
			v.x += w*direction*(1.9+cos(i*.31))
			path.append(v)
		_ribbon(path,.36 if i%3==0 else .87,.85+.3*sin(13.*i),i,2)


func _temple(s: float) -> void:
	var count := 19 if _fine else 5
	for i in count:
		var v := float(i)/count
		var start := _root(s*(.87+.33*v),.16)
		var end := Vector3((92.+2.9*sin(i)) * s * _width,3.+_offset+10.*sin(4.2*i),-57.+29.*v)
		var bent := Vector3(s*(4.7+1.7*sin(4.93*i)),-.62,-2.8)
		if _wrap or _style in [Style.BONNET,Style.BRAIDS,Style.SILVER]:
			end.y -= 12.+9.*cos(i*2.7)
		var path := PackedVector3Array()
		var n := 9 if _fine else 4
		for j in n+1:
			var t := float(j)/n
			var wave := 1.4*sin(8.*t+1.1*i)+.6*sin(19.*t+.27*i)
			path.append(start.lerp(end,t)+bent*(4.*t*(1.-t))+Vector3(s*wave,.0,wave))
		var r := .43 if i%3==0 else 2.15
		_ribbon(path,r,1.+.33*cos(i*2.19),i,2 if _fine else 3)


func _fringe() -> void:
	var count := 37 if _fine else 13
	for i in count:
		var u := 2.*i/(count-1)-1.
		var a := .86*u
		var start := _root(a,.46)
		var end := _root(a,.0)
		var low := 41. if _style==Style.BONNET else 56.
		end.y = low+6.6*sin(i*.57)+4.8*sin(5.*u)+3.*cos(i*4.3)+_offset
		end.z = -111.*_depth+32.*u*u
		end.x += -7.3+3.7*sin(5.*u)+2.4*cos(i)
		if _style==Style.BONNET:
			start = Vector3(68.*u,56.,-97.+27.*u*u)
			end.x = 66.*u-6.2+3.5*sin(6.7*u)+1.6*cos(i*.88)
			end.z = -104.+25.*u*u
			end.y = 39.+4.8*sin(7.*u)+2.8*cos(2.2*i)-4.5*u
		var path := PackedVector3Array()
		var n := 11 if _fine else 5
		for j in n+1:
			var t := float(j)/n
			var lift := sin(PI*t)
			var wave := .76*sin(12.*t+3.4*i)
			var bend := Vector3(-3.2+wave,4.6*sin(4.6*u),-10.+.73*wave)
			if _style==Style.BONNET:
				bend = Vector3(2.*wave,1.9*sin(4.*u),-4.1)
			path.append(start.lerp(end,t)+bend*lift)
		_ribbon(path,.57 if i%3==0 and _fine else 4.15,1.+.21*sin(i*.921),i,3)


# Interleaving three plies. Each one crosses the other two, alternately
# passing over and under. Use the same head attachment as the original bow.
func _plait(s: float) -> void:
	var road := _style==Style.ROAD
	var end := Vector3(95.*s,-202.,-113.) if road else Vector3(111.*s,-151.,-68.)
	var root := Vector3(91.*s,43.,38.)
	var steps := 77 if _fine else 40
	var n := 7 if _fine else 5
	for ply in 3:
		var first := _points.size()
		var last := root
		for j in steps+1:
			var t := float(j)/steps
			var phase := TAU*(3.46*t+ply/3.)
			var r := 1.-.38*t
			var p := root.lerp(end,t)+Vector3(12.*s,0.,-13. if road else 7.)*sin(PI*t)
			p += Vector3(11.9*sin(phase),.0,6.1*sin(phase*2.))*r
			var axis := last.direction_to(p) if j>0 else Vector3.DOWN
			var left := Vector3.FORWARD.cross(axis).normalized()
			var front := left.cross(axis)
			for k in n+1:
				var a := TAU*k/n
				var normal := left*cos(a)+front*sin(a)
				var tint := .87+.15*cos(3.7*ply)+.093*sin(phase*5.+a)
				# Use a separate UV tile for a fixed root and a free tip.
				var tile := 1000. if s<0. else 1500.
				_put((p+normal*r*9.)/(1. if road else 1.106),normal,Vector2(9.*a,tile+320.*t),tint)
			last = p
		_join(first,n+1,steps+1)


func _knot() -> void:
	var rows := 20 if _fine else 10
	var n := 52 if _fine else 16
	var first := _points.size()
	var center := Vector3(-3.,57.,108.)+Vector3.UP*_offset
	for j in rows+1:
		var t := float(j)/rows
		var arc := PI*t
		for k in n+1:
			var a := TAU*k/n+1.63*t
			var norm := Vector3(cos(a)*sin(arc),sin(a)*sin(arc),-cos(arc))
			var puff := 1.+.049*sin(19.*a-31.*t)+.026*sin(48.*a-79.*t)
			_put(center+norm*Vector3(56.,54.,49.)*puff,norm,Vector2(k*314./n,t*165.),.91+.14*cos(a*19.-31.*t))
	_join(first,n+1,rows+1)
