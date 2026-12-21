extends Control
## Finder marks and paper copies use the same 3:2 area as the camera.
const Stage := preload("res://src/rendering/first_stage.gd")
const OLD := preload("res://assets/textures/ui/camp_print.png")
const IVORY := Color("f5ead2")
const DARK := Color("171715")
const GOLD := Color("ffdb93")
enum Mode { NONE, OLD_PRINT, FINDER, PROOF, COMPARE, ALBUM }
var mode := Mode.NONE
var zoom := .0
var lift := .0
var fresh: ImageTexture
var previous: ImageTexture
var _labels: Array[Label] = []


func build(copy: Dictionary) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(1920,1080)
	for i in 4:
		var s := MenuStyle.label([copy.move,copy.zoom,copy.flap,copy.shoot][i],23,GOLD if i==3 else IVORY)
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		s.size = Vector2(468,58)
		s.position = Vector2(24+468*i,1021)
		s.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(s)
		_labels.append(s)
	hide()


func display(style: Mode, progress: float, lens: float, tips: bool) -> void:
	mode = style
	lift = progress
	zoom = lens
	visible = style!=Mode.NONE
	for s in _labels:
		s.visible = style==Mode.FINDER and tips
	queue_redraw()


func _paper(tex: Texture2D, centre: Vector2, width: float, angle: float) -> void:
	if not tex:
		return
	draw_set_transform(centre,angle)
	var dims := Vector2(width,width*2./3.)
	var area := Rect2(-dims*.5,dims)
	var margin := width*.018
	var sheet := area.grow_individual(margin,margin,margin,1.54*margin)
	for j in 6:
		var shadow := sheet.grow(j*2.)
		shadow.position += Vector2(6,11)
		draw_rect(shadow,Color(0,0,0,.074))
	draw_rect(sheet,IVORY)
	draw_texture_rect(tex,area,false)
	draw_rect(area,Color(.11,.07,.03,.35),false,1.4)
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	var all := Rect2(Vector2.ZERO,size)
	match mode:
		Mode.OLD_PRINT:
			draw_rect(all,Color(.058,.039,.022,.21*lift))
			_paper(OLD,Vector2(1010,1550-1060*lift),1104.,-.052-.14*(1.-lift))
		Mode.FINDER:
			_gate()
		Mode.PROOF,Mode.ALBUM,Mode.COMPARE:
			draw_rect(all,Color(.053,.046,.032,.84*lift))
			if mode==Mode.COMPARE:
				_paper(previous,Vector2(493,494),830.,-.032)
				_paper(fresh,Vector2(1427,494),830.,.027)
			elif mode==Mode.ALBUM:
				_paper(OLD,Vector2(510,450),801.,-.068)
				_paper(fresh,Vector2(1390,446),906.,.048)
			else:
				_paper(fresh,Vector2(960,1540-1109*lift),1120.,.019+.097*(1.-lift))


func _gate() -> void:
	var box := Rect2(Stage.GATE)
	for x in [.0,box.end.x]:
		draw_rect(Rect2(x,0,box.position.x,size.y),DARK)
	for y in [.0,box.end.y]:
		draw_rect(Rect2(box.position.x,y,box.size.x,box.position.y),DARK)
	draw_rect(box.grow(3),Color(IVORY,.67),false,1.)
	for ix in [-1,1]:
		for iy in [-1,1]:
			var p := box.get_center()+(box.size*.5-Vector2(21,21))*Vector2(ix,iy)
			var mark := PackedVector2Array([p-Vector2(ix*62.,0),p,p-Vector2(0,iy*62.)])
			draw_polyline(mark,Color(.07,.06,.04,.57),5.,true)
			draw_polyline(mark,IVORY,2.,true)
			var cross := box.get_center()+box.size/6.*Vector2(ix,iy)
			for axis: Vector2 in [Vector2.RIGHT,Vector2.UP]:
				draw_line(cross-axis*11.,cross+axis*11.,Color(0,0,0,.4),3.)
				draw_line(cross-axis*11.,cross+axis*11.,Color(IVORY,.88),1.5)
	for j in 21:
		var p := Vector2(1752,790-j*25)
		draw_line(p,p+Vector2(43 if j%5==0 else 21,0),Color(IVORY,.59),2.)
	var h := 790.-500.*zoom
	draw_colored_polygon(PackedVector2Array([Vector2(1746,h),Vector2(1729,h-10),Vector2(1729,h+10)]),GOLD)
	for i in 2:
		var p := Vector2(1773,243 if i else 837)
		draw_line(p-Vector2(11,0),p+Vector2(11,0),GOLD,3.)
		if i:
			draw_line(p-Vector2(0,11),p+Vector2(0,11),GOLD,3.)
