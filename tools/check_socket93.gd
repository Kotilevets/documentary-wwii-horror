extends Node3D
## Inspect the real carved inserts, including their common contact during
## partial closure. check_tear89 covers the compressed street buffer.
const Portrait := preload("res://src/rendering/portrait.gd")
const Shape := preload("res://src/rendering/figure_mesh.gd")
@onready var guard = $RunGuard
var passed := 0
var failed := 0


func _ready() -> void:
	if guard.first_start():
		_run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passed+=int(ok)
	failed+=int(not ok)


func _orbit(c: RefCounted, side: int, n: int, label: String) -> void:
	var p: PackedVector3Array = c._points
	var ink: PackedColorArray = c._tones
	var move: PackedVector2Array = c._closure
	var width := n+1
	var globe := -1
	for i in p.size():
		if ink[i].b>.65 and p[i].x*side>0.:
			globe=i
			break
	check(globe>=9*width,label+" eye charts found")
	if globe<9*width:
		return
	var mid := globe+(n>>1)
	var height := (p[mid+10*width].y-p[mid].y)*1000.
	var upper_half := (p[mid+10*width].y-p[mid+5*width].y)*1000.
	var dome := (.5*(p[mid+10*width].z+p[mid].z)-p[mid+5*width].z)*1000.
	var bed: float = c._depth(p[mid].x*1000.,p[mid+5*width].y*1000.)-p[mid+5*width].z*1000.
	check(height>6. and height<9.3 and upper_half>2.9 and dome>.27 and dome<1.2 and bed>3.7 and bed<5.4,
			label+" height %.2f convexity %.2f projection %.2f mm"%[height,dome,bed])
	var joined := true
	var ordered := true
	var edge_depth := INF
	var clearance := INF
	var widest := .0
	for i in width:
		var col := globe+i
		for j: int in [-1,11]:
			var rim := col+j*width
			var gap := 1 if j<0 else -1
			var tear := rim+gap*width
			var waterline := rim-gap*width
			joined=joined and p[rim]==p[tear] and move[rim]==move[tear]
			joined=joined and ink[waterline].b>.32 and ink[waterline].b<.35
			joined=joined and move[rim]==move[waterline]
			var edge := p[rim-gap*8*width]*1000.
			edge_depth=minf(edge_depth,edge.z-c._depth(edge.x,edge.y))
			if i>.25*n and i<.75*n:
				clearance=minf(clearance,1000.*(p[tear].z-p[waterline].z))
			var px := p[rim]*1000.
			if i==0 or i==n:
				edge_depth=minf(edge_depth,px.z-c._depth(px.x,px.y))
		for k in 6:
			var blink := .2*k
			var previous := -INF
			for r in range(-9,20):
				var at := col+r*width
				var y := p[at].y+move[at].x*blink
				if r!=-9 and r!=0 and r!=11:
					if k==5 and r>0 and r<=10:
						widest=maxf(widest,absf(y-previous))
					else:
						ordered=ordered and y>previous
				previous=y
	check(joined and clearance>.17 and clearance<.68,label+" continuous wet edge %.3f mm"%clearance)
	check(edge_depth>.43 and edge_depth<1.,label+" buried corners and outer lid %.3f mm"%edge_depth)
	check(ordered and widest<.000001,label+" no lid crossing from open to closed")


func _run() -> void:
	guard.begin("Socket93")
	for role in 5:
		for street in [true,false]:
			var c := Portrait.Carving.new()
			c.build(Shape.SECTIONS.Head,role,street)
			for side in [-1,1]:
				var n := Portrait.Carving.eye_steps96(role,street)
				_orbit(c,side,n,"%s role %d side %d"%["far" if street else "near",role,side])
			await get_tree().process_frame
	guard.end("Socket93")
	guard.finish(passed,failed)
