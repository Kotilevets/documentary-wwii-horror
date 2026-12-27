extends RefCounted
## Small, mip-mapped sprig masks. Each tree still shares one mesh and the
## same placement RNG. Nothing in the corona creates cover for enemies.
const SIZE := 192
static var _texture: ImageTexture

const SAMPLE := """
uniform sampler2D sprig : filter_linear_mipmap, repeat_disable;
float crown(vec2 uv) {
	if (uv.x<.01) return 1.;
	bool pine=uv.x>1.;
	vec2 at=vec2(uv.x-(pine?1.:0.),uv.y);
	vec2 brush=texture(sprig,at).rg;
	float m=pine?brush.g:brush.r;
	if(m<(pine?.27:.31)) discard;
	return .79+.33*m;
}
"""


static func _brush(pixels: PackedByteArray,channel: int,a: Vector2,b: Vector2,w: float,ink: int) -> void:
	var axis := b-a
	var side := axis.orthogonal().normalized()
	var steps := maxi(2,ceili(axis.length()*1.35))
	for i in steps+1:
		var t := float(i)/steps
		var point := a+axis*t
		var width := roundi(w*sqrt(4.*t*(1.-t)))
		for j in range(-width,width+1):
			var q := Vector2i((point+side*j).round())
			if min(q.x,q.y)<0 or max(q.x,q.y)>=SIZE:
				continue
			pixels[2*(q.x+SIZE*q.y)+channel] = ink


static func texture() -> ImageTexture:
	if _texture:
		return _texture
	var r := RandomNumberGenerator.new()
	r.seed = 29465
	var pixels := PackedByteArray()
	pixels.resize(2*SIZE*SIZE)
	# Drooping sprays built up around the stem, with a different tooth
	# spacing for the birch and the two pine variants.
	for kind in 2:
		var root := Vector2(96,191)
		_brush(pixels,kind,root,Vector2(96,3),3.,195)
		for j in 17:
			var start := root-Vector2(0,8.*j)
			var side := 1. if j%2==0 else -1.
			var end := start+Vector2(side*r.randf_range(68.,91.)*(1.-j*.028),-r.randf_range(32.,63.))
			if kind==1:
				# The top of a conifer triangle is narrower than its base.
				end.x=96.+(end.x-96.)*.85
			_brush(pixels,kind,start,end,1.8,198)
			for k in (22 if kind==1 else 12):
				var t := (k+.2)/(22. if kind==1 else 12.)
				var foot := start.lerp(end,t)+Vector2(0,r.randf_range(-2.,2.))
				var reach := Vector2(side*r.randf_range(5.,17.),r.randf_range(6.,22.)*(-1 if k%2==0 else 1))
				var width := r.randf_range(1.2,2.7) if kind==1 else r.randf_range(4.2,8.6)
				_brush(pixels,kind,foot,foot+reach,width,r.randi_range(147,255))
	var img := Image.create_from_data(SIZE,SIZE,false,Image.FORMAT_RG8,pixels)
	img.generate_mipmaps()
	_texture = ImageTexture.create_from_image(img)
	return _texture
