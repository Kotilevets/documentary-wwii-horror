extends RefCounted
## Model in millimetres. Scalp rows sweep upwards from the hairline, and
## each smaller ribbon has its own root, lift, tapered tip and fibre chart.
## Walkers inherit the head bind and a single permanent skinned surface.
## Staged actors reuse a cached mesh on their existing Head transform.
enum Style { CROPPED, CAP, SCARF, BONNET, BOY, PART, BRAIDS, PINNED, SILVER, ROAD, GREY, STRAW }
const Dynamics := preload("res://src/rendering/tresses85.gd")
const FIBRES := preload("res://assets/textures/cast/fibres93.png")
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
		VERTEX+=strand102(UV2,COLOR.a,lock85);
	}
}
void fragment(){
	vec3 tone=strand_pigment(COLOR.rgb,UV,VERTEX,NORMAL);
	ALBEDO=tone;
	vec3 coat97=strand_frame97(UV,VERTEX,NORMAL,TANGENT,BINORMAL);
	ROUGHNESS=coat97.x;
	SPECULAR=coat97.y;
	ANISOTROPY=coat97.z;
	ANISOTROPY_FLOW=vec2(1.,0.);
}
"""
static var _meshes := {}
static var _material: ShaderMaterial
var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _uv := PackedVector2Array()
var _binding102 := PackedVector2Array()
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
var _phase96 := .0
var _street_cut97 := false


# The hair can be a separate cached mesh or a section of a single skinned
# street character. Give the calendar, quality and costume no part in the
# strand pattern. Stage faces are normally assigned before Locks is built.
static func _head_seed96(head: Node3D) -> int:
	for child in head.get_children():
		if child is MeshInstance3D and child.material_override is ShaderMaterial:
			var id: Variant = child.material_override.get_shader_parameter(&"hair_seed96")
			if id!=null:
				return int(id)
	return 0


static func _street_seed96(batch) -> int:
	var tag := str(batch.get("name_tag")) if "name_tag" in batch else ""
	if tag.is_empty():
		tag = str(batch.get("role")) if "role" in batch else ""
	return tag.hash()%4093


func stage(head: Node3D, style: Style, tint: Color, fine := true) -> MeshInstance3D:
	var seed96 := _head_seed96(head)
	_phase96 = float(seed96)*.0381
	var key := Vector4i(style,int(fine),tint.to_rgba32() >> 8,seed96)
	if not _meshes.has(key):
		_meshes[key] = bake(style,tint,fine)
	if not _material:
		_material = ShaderMaterial.new()
		_material.shader = Shader.new()
		_material.shader.code = FINISH
		_material.set_shader_parameter(&"fibres93",FIBRES)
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
	for i in Dynamics.TAPS102.size():
		item.set_instance_shader_parameter(Dynamics.TAPS102[i],spring.packet102(i))
	if spring.braided:
		item.set_instance_shader_parameter(&"left_mid85",spring.mid[0])
		item.set_instance_shader_parameter(&"left_tip85",spring.tip[0])
		item.set_instance_shader_parameter(&"right_mid85",spring.mid[1])
		item.set_instance_shader_parameter(&"right_tip85",spring.tip[1])


func sew(batch, style: Style, tint: Color, size: float) -> void:
	_phase96 = float(_street_seed96(batch))*.0381
	_grow(style,tint,batch.fine,true)
	var origin: int = batch.count
	var mapped: bool = "strand102" in batch
	for i in _points.size():
		if mapped: batch.strand102 = _binding102[i]
		batch.point(_points[i]*size,_normals[i],_uv[i],_paint[i])
	if mapped: batch.strand102 = Vector2.ZERO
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
	a[Mesh.ARRAY_TEX_UV2] = _binding102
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
	_street_cut97 = walk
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
	_split += .044*sin(_phase96)
	_crown()
	_roots96()
	if not _short:
		_edge()
	if _fine:
		_flyaways93()
	_threads98()
	for side: float in [-1,1]:
		_temple(side)
		if not _wrap:
			_behind98(side)
		if style in [Style.BRAIDS,Style.ROAD]:
			_plait(side)
	if style in [Style.BOY,Style.BONNET,Style.ROAD]:
		_fringe()
	if style in [Style.PINNED,Style.SILVER]:
		_knot()


# Four supporting cones fit the sewn kerchief, in skull coordinates (mm).
# Columns are the radius at z = 0 and the change in radius per mm of depth.
# The tighter rear allowance also clears the folded strip at the nape.
const STREET97 := [Vector2(118.35,.51),Vector2(97.,.154),Vector2(99.,-.17),Vector2(217.,-1.48)]
const STAGE97 := [Vector2(132.98,.54),Vector2(109.,.079),Vector2(99.,-.17),Vector2(217.,-1.48)]
const TILT97 := Vector2(.244,.18)
const BACK97 := 101.
const BASE97 := -66.


func _under_scarf97(p: Vector3, weight: float) -> Vector3:
	# Reserve the full spring travel after UNORM8 packing. The maximum
	# gradient of a cone is below 2.2. The set is convex so interpolated
	# triangle interiors remain tucked when the tips move independently.
	var margin := .36+2.2*4.5*weight
	p.z = minf(p.z,BACK97-margin)
	p.y = maxf(p.y,BASE97+margin)
	var y := p.y+12.
	var radius := Vector2(p.x,y*(.84 if y>=0. else 1.30)).length()
	var tilt := TILT97.x if _street_cut97 else TILT97.y
	var shrink := 2.
	for cone: Vector2 in (STREET97 if _street_cut97 else STAGE97):
		var span := maxf(.001,radius-cone.y*tilt*y)
		shrink = minf(shrink,(cone.x+cone.y*p.z-margin)/span)
	# Ease the last few mm below the limit so adjacent locks keep their
	# own relief and the silhouette does not trace a hard crease.
	var join := maxf(.0,.052-absf(1.-shrink))
	shrink = minf(1.,shrink)-.25*join*join/.052
	return Vector3(p.x*shrink,y*shrink-12.,p.z)


func _ear98(p: Vector3) -> Vector3:
	# Braid plies sweep behind the lobe. The other locks tuck in
	# between the scalp and the attachment of the upper helix.
	if not _wrap and absf(p.x)>62. and absf(p.z+7.)<46.:
		var altitude98 := p.y-_offset
		var tucked98 := (1.-smoothstep(15.,25. if p.z>-.01 else 42.,absf(p.z+6.)))*(1.-smoothstep(29.,53.,altitude98))
		tucked98 *= smoothstep(-39.,-11.,altitude98)
		p.x *= 1.-.161*tucked98
	return p


func _put(p: Vector3, n: Vector3, chart: Vector2, shade: float, free := .0, aligned := false) -> void:
	if not aligned and chart.y<990.:
		p = _ear98(p)
	if _wrap:
		p = _under_scarf97(p,roundf(free*11.)/11.)
	_points.append(.001*p)
	_normals.append(n.normalized())
	_uv.append(.001*chart)
	_binding102.append(Vector2.ZERO)
	var c := _shade*clampf(shade,.21,1.98)
	# Twelve quantized levels in the existing hair mask.
	c.a = (226.+roundf(free*11.))/255.
	_paint.append(c)


# Keep the same spring on both sides and throughout the strip.
# x stays below the garment tag range. y measures root-to-tip travel.
func _mark102(first: int, columns: int, rows: int, key: float) -> void:
	var span := .0
	for j in range(1,rows):
		span += _points[first+j*columns].distance_to(_points[first+(j-1)*columns])
	var variation := fposmod(key*.618033989+_phase96*.13,1.)
	var stiffness := .03+.42*(.54*variation+.46*(1.-smoothstep(.018,.093,span)))
	for row in rows:
		var pair := Vector2(stiffness,float(row)/(rows-1))
		var start := first+row*columns
		var levels := roundf(_paint[start].a*255.)-226.
		if _short:
			# Use the tightest clearance across the entire row, including
			# quantization. The cap grips the strand above the rim.
			for col in columns:
				var gap := 48.+_offset-_points[start+col].y*1000.
				levels = minf(levels,floorf(maxf(.0,gap)*11./4.5))
		for col in columns:
			_binding102[start+col] = pair
			if _short:
				_paint[start+col].a = (226.+levels)/255.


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
	var line := 73.+old+4.4*sin(3.3*u)-.68*cos(11.*a)+.62*sin(23.*a)
	# A broad dip at the part and asymmetric banks, without a sawtooth
	# silhouette. Keep the two columns at the nape coincident.
	var temple := 1.-smoothstep(1.09,1.52,u)
	line += temple*(2.2*sin(5.2*a+_phase96)+1.43*sin(8.7*a-.33*_phase96))
	line += 3.2*(1.-smoothstep(.0,.117,part))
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
	else:
		# Arch around the pinna. Keep the temporal point ahead of
		# the opening, and let the hair descend again behind it.
		var opening98 := smoothstep(1.216,1.492,u)*(1.-smoothstep(1.576,1.888,u))
		var limit98 := 35.8+1.6*sin(_phase96+8.*a)
		line = lerpf(line,maxf(line,limit98),opening98)
	return line


# The part is a shallow depression, with different lift on opposite banks.
# The sweep narrows at the crown rather than ending at a flat horizontal cut.
func _root(a: float, t: float) -> Vector3:
	var h := _line(a)
	# Slow down vertically at the pole, so that the last rows describe
	# a dome rather than pinching into a small level disc.
	var rise := t+t*t*(1.-t)
	var y := lerpf(h,126.,rise)
	var top := smoothstep(66.,126.,y)
	var nape := 1.-smoothstep(-61.,19.,y)
	var v := absf(a-_split)
	var fork := 1.-smoothstep(.012,.087,v)
	var fore := 1.-smoothstep(.52,1.88,absf(a))
	var amount := .16 if _short or _wrap else .31
	var side := tanh((a-_split)*7.)
	# A plait is pulled straight back from the part. A brushed cut folds
	# over the part on one side. Avoid giving everyone the same quiff.
	var sweep := -.16 if _style==Style.PART else .03
	if _style in [Style.GREY,Style.SILVER,Style.PINNED]:
		sweep = -.34+.055*cos(_phase96)
	if _style in [Style.BRAIDS,Style.ROAD]:
		amount = .205
		sweep = .0
	elif _style==Style.BOY:
		sweep = .155+.062*sin(_phase96)
	var angle := a+(amount*fore*side+.14*sin(a)+sweep*fore)*sin(PI*t)
	var wave := sin(31.*a+1.3*sin(7.*t+a)+.43*_phase96)+.69*sin(57.*a-3.*t)
	var roll98 := sin(11.*a+_phase96+1.4*sin(4.7*t+.9*a))
	wave += 1.73*roll98*sin(PI*t)*(1.-top)*(.26 if _short or _wrap else 1.)
	var fill := 3.7 if _short else (6.2 if _wrap else 8.7+1.6*fore)
	var lift := lerpf(-3.,fill+.91*wave-4.8*fork,smoothstep(.0,.21,t))
	# Sink the edge below the exposed scalp and ease it out over the
	# first few millimetres. Avoid a floating shelf above the forehead.
	lift-=2.2*(1.-smoothstep(.0,.137,t))*(1.-smoothstep(1.03,1.52,absf(a)))
	# Broader curls underneath the smaller locks give the outline its
	# changing height. Protect the scalp, nape seam, pole and hat margins.
	if not _short and not _wrap:
		var round101 := smoothstep(.0,.28,t)*(1.-smoothstep(.63,.96,t))
		var bank101 := sin(6.*a+.62*_phase96+1.73*t)+.42*sin(14.*a-3.42*t)
		var crease101 := 1.-smoothstep(.012,.065,v)
		var height101 := 2.44*bank101+1.14*side-3.8*crease101
		if _style in [Style.BRAIDS,Style.ROAD]:
			height101 = 1.49*bank101-2.48-3.5*crease101
		lift += round101*fore*height101
	var radial := lift*(1.-top*.78)
	var dome := sqrt(maxf(0.,1.-pow(clampf((y-64.)/62.,0.,1.),2.46)))
	var r := ((99.6-17.*nape)*_width+radial+top*6.2)*dome
	var d := ((114.7-11.*nape)*_depth+radial+top*9.1)*dome
	var x := r*sin(angle)
	var z := 4.+6.*top-9.*nape-d*cos(angle)
	y = y*_height+_offset+lift*(.29+.71*top)
	if _style==Style.BOY:
		y+=7.*fore*sin(PI*t)
	if _wrap:
		z-=1.5*fore
	var apex := Vector3(-2.,(126.+fill)*_height+_offset,10.)
	var soft := smoothstep(.72,1.,t)
	var p := Vector3(x-2.*top,lerpf(y,apex.y,soft),z)
	# A part has two rounded banks and a narrow, darker root. The
	# surface closes smoothly towards the common tip.
	p.y += 1.37*exp(-pow(absf((v-.14)/.084),2.))*sin(PI*t)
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
	for j in rows:
		var t := float(j)/rows
		# Spend two of the rows on the transition into the frontal hairline.
		t*=.54+.46*smoothstep(.0,.34,t)
		for i in columns+1:
			var a := TAU*i/columns-PI
			var p := _root(a,t)
			var flow := .864+.144*sin(38.*a+.4*_phase96)+.133*sin(a*79.-1.4*t)
			var pigment := flow*(.43+.56*smoothstep(.0,.31,t))
			pigment *= .89+.12*cos(5.1*a+1.9*t)-.22*(1.-smoothstep(.0,.055,absf(a-_split)))
			# Tilt the normal towards the valley between two locks without
			# perturbing the pin at the nape or the shared crown point.
			var bank := sin(PI*t)*(1.-smoothstep(2.58,PI,absf(a)))
			var angle101 := 11.*a+_phase96+1.4*sin(4.7*t+.9*a)
			var slope := bank*(.106*cos(angle101)+.055*cos(31.*a+1.3*sin(7.*t+a)+.43*_phase96))
			var n101 := _outward(p)-Vector3(cos(a),.0,sin(a))*slope
			_put(p,n101,Vector2(a*99.-1000.,t*164.),pigment)
	_join(start,columns+1,rows)
	var rim := start+(rows-1)*(columns+1)
	var pole := _points.size()
	_put(_root(.0,1.),Vector3.UP,Vector2(-1000.,164.),.91)
	for i in columns:
		_indices.append_array(PackedInt32Array([rim+i,rim+i+1,pole]))
	# Macro locks are supported by the scalp even between wisps.
	var locks := (35 if _short or _wrap else 60) if _fine else (10 if _short or _wrap else 18)
	for i in locks:
		var a := (i+.5+.31*sin(i*8.81))*TAU/locks-PI
		if _wrap and absf(a)>1.24:
			continue
		# Keep the two banks clear of the exposed scalp at the part.
		if absf(a-_split)<.048: a=_split+(.048 if a>=_split else -.048)
		var distance := .72+.205*sin(11.*i+_phase96)
		var width := 5.86+1.56*sin(i*5.2+.22*_phase96)
		if _short or _wrap:
			width *= .69
		var points := PackedVector3Array()
		var n := 11 if _fine else 6
		for j in n+1:
			var u := float(j)/n
			# The thickest locks start behind the soft front line.
			var root_t := .048+.027*sin(3.83*i)
			var p := _root(a+.013*sin(7.5*u+4.18*i),lerpf(root_t,distance,u))
			var stand101 := 3.14+1.43*sin(i*2.39996+_phase96)
			var lift := (.72+stand101*sin(u*PI))*(.38 if _short or _wrap else 1.)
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
			_ribbon(loose,1.29,1.17+.28*cos(i*27.),i+130,2)


func _ribbon(points: PackedVector3Array, width: float, shade: float, seed_i: int, columns: int) -> void:
	var first := _points.size()
	# Dense locks, secondary tufts, wisps and separated flyaways.
	var group := 3 if seed_i>=130 else (0 if width>=4. else 1 if width>=2. else 2)
	var slot := 8*group+posmod(seed_i*5+int(_style)+int(_phase96*97.),8)
	var phase98 := .77*_phase96+seed_i*2.399
	var last := Vector3.ZERO
	for i in points.size():
		var p := points[i]
		var prev := points[maxi(i-1,0)]
		var next := points[mini(i+1,points.size()-1)]
		var tangent := prev.direction_to(next)
		var n := _outward(p)
		var across := n.cross(tangent).normalized()
		if across.dot(last)<0.:
			across = -across
		last = across
		n = tangent.cross(across)
		if n.dot(_outward(p))<0.:
			n = -n
		var t := float(i)/(points.size()-1)
		# The broad face of a bundle rolls around its path. Keep both
		# ends attached and vary the twist between neighbouring locks.
		var turn98 := sin(PI*t)*(.285*sin(t*5.3+phase98)+.158*sin(10.6*t+.6*phase98))
		across = across.rotated(tangent,turn98)
		n = n.rotated(tangent,turn98)
		var free := smoothstep(.0,.91,t)
		if _short or _wrap:
			# Keep the strand inside the cap, with some freedom near the ear.
			var edge := 44. if _short else 61.
			free *= .49*(1.-smoothstep(edge-21.,edge+4.,p.y-_offset))
		elif seed_i>=130:
			free *= .84
		else:
			free *= .64+.23*cos(2.61*seed_i)
		var radius := width*(.42+.58*smoothstep(.0,.22,t))*(1.-.63*pow(t,2.72))
		radius*=1.+.127*sin(phase98+t*8.6)*sin(t*PI)
		# Secondary ribbons end in tapered fibres rather than flat strips.
		if width<3. or _style in [Style.BONNET,Style.BOY,Style.ROAD]:
			radius*=1.-.79*smoothstep(.54,1.,t)
		for j in columns:
			var u := 2.*j/(columns-1)-1.
			var ridge := (.28+.047*cos(t*7.+phase98))*radius*(1.-u*u)
			var norm := n+across*(u*.46+.086*sin(phase98+t*9.))
			# Stagger the end across the section so the two edges do not
			# finish on a straight line even at low texture resolution.
			var offset101 := .69*radius*u*sin(phase98)*smoothstep(.42,.9,t)
			# Leave a gap between the integer slots (also after UV packing).
			var chart := Vector2(1000.*(1.5+slot+.498*u),800.*t)
			_put(p+across*radius*u+n*ridge+tangent*offset101,norm,chart,shade*(.642+.385*sin(t*PI)+.085*cos(phase98+u)),free)
	_mark102(first,columns,points.size(),seed_i+signf(points[0].x)*.38)
	_join(first,columns,points.size())


# Short, close-set hairs below the first dark wave. The sub-millimetre
# tips terminate along the forehead and sideburns. All rows stay attached
# to the scalp; they must never move with the larger spring-driven locks.
func _roots96() -> void:
	var count := 54 if _fine else 22
	var steps := 4 if _fine else 3
	for i in count:
		var phase := i*2.3987+_phase96
		var u := (float(i)+.5+.34*sin(phase))/count
		var a := lerpf(-1.25,1.25,u)
		var temple := smoothstep(.71,1.19,absf(a))
		var turn := tanh((a-_split)*7.)
		var length96 := 6.7+2.38*sin(phase*1.63)+2.21*temple
		var width := .54+.19*cos(2.16*phase)
		var first := _points.size()
		var slot := 16+posmod(5*i+int(_style),8)
		var last := Vector3.ZERO
		for j in steps+1:
			var t := float(j)/steps
			var wave := sin(PI*t)
			var angle := a-.011*turn*t-.021*turn*t*t+.008*wave*cos(phase)
			var base := _root(angle,.118*(1.-t))
			var n := _outward(base)
			var axis := Vector3(cos(angle),.0,sin(angle))
			var p := base+n*(-.7+7.82*smoothstep(.02,.85,t)+1.21*wave)
			p.y-=length96*t*t
			p+=axis*(.89*wave+1.6*t*t)*sin(phase)
			var tangent := last.direction_to(p) if j>0 else Vector3.DOWN
			var across := n.cross(tangent)
			if across.length_squared()<.001:
				across = axis
			across=across.normalized()
			if across.dot(axis)<.0: across=-across
			last = p
			var radius := width*(1.-.91*smoothstep(.28,1.,t))
			p = _ear98(p)
			for side: float in [-1.,1.]:
				var chart := Vector2(1000.*(1.5+slot+.498*side),800.*t)
				_put(p+side*radius*across,n,chart,1.+.27*sin(phase)+.23*t,.0,true)
		_join(first,2,steps+1)


func _edge() -> void:
	# Follow the curvature of the brow all the way to the free tip.
	# Cutting a straight chord here buries the short hairs inside the head.
	var count := 59 if _fine else 12
	for i in count:
		var a := (i+.32*sin(i*1.7+_phase96))/count*2.08-1.04
		var direction := tanh((a-_split)*9.)
		var reach := 2.2+3.1*cos(i*2.7)+2.45*sin(i*1.62)
		var drift := direction*(.033+.042*sin(i*3.87))
		var path := PackedVector3Array()
		var n := 6 if _fine else 4
		for j in n+1:
			var t := float(j)/n
			var w := sin(t*PI)
			var v := _root(a+drift*(1.-t)+.017*w*sin(i*.31),.015+.28*(1.-t))
			v += _outward(v)*(-.5+3.3*w+4.2*t)
			v.y -= reach*t*t+2.7*w
			v.x -= direction*(2.6*t*t+1.6*w)+2.3*t*cos(3.84*i)
			path.append(v)
		var width := .98+.21*sin(2.815*i) if i%3 else 1.48
		_ribbon(path,width,.95+.35*sin(13.*i),i+130 if i%3==1 else i,2)


func _temple(s: float) -> void:
	var count := 19 if _fine else 5
	for i in count:
		var v := float(i)/count
		var start := _root(s*(.87+.33*v),.16)
		var end := Vector3((92.+2.9*sin(i)) * s * _width,4.+_offset+10.*sin(4.2*i+_phase96*s),-60.+30.*v)
		var bent := Vector3(s*(4.7+1.7*sin(4.93*i)),-.62,-2.8)
		if _wrap or _style in [Style.BONNET,Style.BRAIDS,Style.SILVER]:
			end.y -= 12.+9.*cos(i*2.7)
		var path := PackedVector3Array()
		var n := 9 if _fine else 4
		for j in n+1:
			var t := float(j)/n
			var wave := 1.4*sin(8.*t+1.1*i)+.6*sin(19.*t+.27*i)
			path.append(start.lerp(end,t)+bent*(4.*t*(1.-t))+Vector3(s*wave,.0,wave))
		var r := .86 if i%3==0 else 1.74+.39*sin(2.38*i)
		_ribbon(path,r,1.+.33*cos(i*2.19),i,2 if _fine else 3)


# Sweep the hair around the posterior edge of the pinna. The shaft
# leaves the crown behind the upper rim and returns into the nape.
func _behind98(side: float) -> void:
	var count := 9 if _fine else 4
	for i in count:
		var ratio := (i+.5)/count
		var seed98 := i*2.399+side*.97+_phase96
		var angle := 1.65+.257*ratio+.014*sin(seed98)
		var short98 := 5. if _short else .0
		var root := _root(side*angle,.32)
		var end := Vector3((98.8-9.2*ratio)*side*_width,
				_offset-5.-25.*ratio+4.1*cos(seed98),17.2+28.*ratio)
		var path := PackedVector3Array()
		for j in 6:
			var u := float(j)/5.
			var arc := sin(u*PI)
			var p := root.lerp(end,u)
			p.z = maxf(17.,p.z-arc*(2.9+1.3*sin(6.*u+seed98)))
			p.x += side*arc*(5.2-short98*.44+1.43*sin(6.*u+seed98))
			path.append(p)
		_ribbon(path,2.41+.51*cos(seed98),.875+.154*sin(seed98),67+i,2)


func _fringe() -> void:
	var count := 37 if _fine else 13
	for i in count:
		var u := 2.*i/(count-1)-1.
		var a := .86*u
		var start := _root(a,.46)
		var end := _root(a,.0)
		var phase101 := _phase96+2.399963*i
		var sweep101 := 6.4*sin(3.6*u+.34*_phase96)-3.8*cos(1.7*u)
		var low := 41. if _style==Style.BONNET else 56.
		end.y = low+6.6*sin(i*.57)+4.8*sin(5.*u)+3.*cos(i*4.3)+_offset
		end.z = -111.*_depth+32.*u*u
		end.x += -7.3+3.7*sin(5.*u)+2.4*cos(i)
		if _style==Style.BONNET:
			start = Vector3(68.*u,56.,-97.+27.*u*u)
			end.x = 66.*u-6.2+3.5*sin(6.7*u)+1.6*cos(i*.88)
			end.z = -104.+25.*u*u
			# Keep an uneven central run under the rim. A full sweep on
			# the short bangs leaves two isolated peaks over the brows.
			end.x += .27*sweep101
			end.y = 41.6+1.8*sin(7.*u)+1.95*cos(phase101)+2.8*u*u
			end.z += .83*cos(phase101)-1.56*(1.-u*u)
		else:
			end.x += sweep101
			end.y += 6.5+3.5*sin(phase101)+3.8*cos(6.*u+.21*_phase96)
			end.z += 1.9*cos(phase101)+1.7*sin(8.1*u)
		var path := PackedVector3Array()
		var n := 11 if _fine else 5
		for j in n+1:
			var t := float(j)/n
			var lift := sin(PI*t)
			var wave := .76*sin(12.*t+3.4*i)
			var bend := Vector3(-3.2+wave,4.6*sin(4.6*u),-10.+.73*wave)
			if _style==Style.BONNET:
				bend = Vector3(2.*wave,1.9*sin(4.*u),-4.1)
			var curl101 := 3.8*cos(4.1*u+.23*_phase96)+2.1*sin(t*5.+phase101)
			bend.x += curl101*(.29 if _style==Style.BONNET else 1.)
			path.append(start.lerp(end,t)+bend*lift)
		var width101 := 1.14 if i%3==0 and _fine else 3.05+.82*sin(phase101)
		_ribbon(path,width101,1.+.21*sin(i*.921),i,3)
		# Fine hairs peel out of the same lock, sharing its movement.
		# Keep the last samples short and narrow instead of adding a
		# second triangular tuft. Their 0.77..0.90 chart sits between
		# the separate shafts and the masked atlas ribbons.
		if _fine and _style!=Style.ROAD and i%3!=0:
			_tip101(path,phase101,i,-1.)
			_tip101(path,phase101,i,1.)


func _tip101(path: PackedVector3Array, phase: float, id: int, side: float) -> void:
	var first := _points.size()
	var length101 := 3.5+2.1*sin(phase+side*1.63)
	if _style==Style.BONNET: length101 *= .47
	var width := .195+.056*sin(phase+side*2.21)
	var previous := Vector3.RIGHT
	for j in 7:
		var u := j/6.
		var at := j+5
		var p := path[at]
		var n := _outward(p)
		var along := (p-path[at-1]).normalized()
		var cross_axis := n.cross(along)
		if cross_axis.dot(previous)<.0: cross_axis=-cross_axis
		cross_axis = previous.lerp(cross_axis,.71).normalized()
		previous = cross_axis
		var v := smoothstep(.0,.96,u)
		p += n*(-1.42+2.61*v+1.63*sin(PI*u))
		p += along*(length101*u*u)
		p += cross_axis*(side*v*(2.+1.38*sin(phase+u*4.+side)))
		var radius := width*(1.-.894*smoothstep(.23,1.,u))
		var free := smoothstep(.0,.91,at/11.)*smoothstep(.0,.52,u)
		if _short:
			free *= .49*(1.-smoothstep(23.,48.,path[at].y-_offset))
		else:
			free *= .64+.23*cos(2.61*id)
		for edge: float in [-1.,1.]:
			var chart := Vector2(780.+2.6*id+side*.58+edge*.46,148.*u)
			_put(p+edge*radius*cross_axis,n+.128*edge*cross_axis,chart,1.01+.32*sin(phase+side)+.14*v,free)
	_mark102(first,2,7,2.*id+side*.5+227.)
	_join(first,2,7)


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
				# Compress each ply where it passes underneath the next.
				# Keep both ends pinned to the existing ribbons.
				var weave101 := sin(PI*t)*cos(phase*2.)
				var flank101 := .084*sin(phase*2.+a)*sin(PI*t)
				var roll101 := normal+flank101*(front*cos(a)-left*sin(a))
				tint *= 1.-.168*maxf(.0,weave101*cos(a))
				# Use a separate UV tile for a fixed root and a free tip.
				var tile := 1000. if s<0. else 1500.
				var radial101 := 9.*r*(1.-.074*weave101*cos(2.*a))
				_put((p+normal*radial101)/(1. if road else 1.106),roll101,Vector2(9.*a,tile+320.*t),tint)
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


# Spring-following free fibres return into the locks at one end. Keep
# the corners of a headscarf inside its hem and the plait roots fixed.
func _flyaways93() -> void:
	var count := 14 if _short or _wrap else (18 if _style in [Style.ROAD,Style.BRAIDS] else 30)
	for i in count:
		var a := (float(i)+.51+.27*sin(i*7.33))/count*TAU-PI
		var forward := absf(a)<1.17
		if (_wrap or _short) and (forward or absf(a)>2.04):
			continue
		var phase := i*4.196
		var drift := .21*sin(phase)+.055
		var path := PackedVector3Array()
		for j in 9:
			var u := float(j)/8.
			var bend := sin(u*PI)
			var grow := (.16+.19*(.5+.5*cos(phase)))*(1.-u)
			var p := _root(a+drift*u+.019*sin(6.*u+phase),grow)
			p+=_outward(p)*(-1.6+7.8*bend+1.82*sin(phase+9.*u)+3.*u)
			p.y-=(6.+5.7*sin(phase))*u*u
			path.append(p)
		_ribbon(path,1.42+.46*cos(phase),.98+.29*sin(phase),i+251,2)


# Fine, independent hairs crossing a wider lock. The 0.55..0.76 chart
# is disjoint from the knot, braids and atlas. Positions are in mm.
func _threads98() -> void:
	var count := 64 if _fine else 12
	if _wrap or _short:
		count = 26 if _fine else 8
	elif _style in [Style.ROAD,Style.BRAIDS]:
		count = 30 if _fine else 10
	var steps := 6 if _fine else 4
	for i in count:
		var first := _points.size()
		var phase := i*2.399963+_phase96
		var band := float(i>>1)/float(count>>1)
		var a := lerpf(-1.19,1.19,band+.42*sin(phase)*2./count)
		var w := .19+.073*sin(phase*1.67)
		var long_hair := i%2==0 and not _wrap and not _short
		var direction := tanh((a-_split)*7.)
		var rise := .32+.118*cos(phase*2.14)
		var lift := 3.2+1.4*cos(phase*.83)
		var previous98 := Vector3(cos(a),0.,sin(a))
		for j in steps+1:
			var u := float(j)/steps
			var arc := sin(u*PI)
			var curl := arc*(.029*sin(phase+u*5.6)+.058*direction)
			var tilt := a+curl+.034*u*sin(phase)
			var t := lerpf(rise,.009 if not long_hair else .82,u)
			var p := _root(tilt,t)
			var n := _outward(p)
			var offset := -1.05+arc*(lift+(1.6 if long_hair else .0))
			if not long_hair:
				offset += (3.5+1.04*cos(phase))*u*u
				p.y -= (3.3+2.67*sin(phase))*u*u
			p += n*offset
			# Transport the width around the dome without turning the strip
			# over at the two points where the shaft sinks into the scalp.
			var across98 := Vector3(cos(tilt),.22*arc*sin(phase),sin(tilt))
			var lateral98 := across98-n*across98.dot(n)
			var cross_axis := previous98.lerp(lateral98,.68).normalized()
			previous98=cross_axis
			var half := w*(1.-.887*smoothstep(.37,1.,u))
			var mobile := (.21 if _wrap or _short else .73)*smoothstep(.0,.77,u)
			if long_hair: mobile *= 1.-smoothstep(.67,1.,u)
			if _short or _wrap:
				mobile *= 1.-smoothstep(29.,61.,p.y-_offset)
			var shade := .99+.28*cos(phase)+.42*arc
			for side: float in [-1.,1.]:
				var chart := Vector2(555.+3.*i+side*.52,389.+u*193.)
				_put(p+side*half*cross_axis,n+.12*side*cross_axis,chart,shade,mobile)
		_mark102(first,2,steps+1,i+375.)
		_join(first,2,steps+1)
