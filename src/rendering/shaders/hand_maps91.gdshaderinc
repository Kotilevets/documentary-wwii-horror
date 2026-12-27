// Chart pairs are aligned, with volar on top and dorsal below. UV.x is the
// width coordinate (-1..1, thenar side positive), UV.y the dorsal cosine.
// UV2 = (wrist to knuckles 0..1, -1) or (joint phase -0.2..3.36, digit 1..5).
#include "res://src/rendering/shaders/skin101.gdshaderinc"
uniform sampler2D hand_color91 : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D hand_normal91 : filter_linear_mipmap, repeat_disable;
uniform sampler2D hand_material91 : filter_linear_mipmap, repeat_disable;
uniform float hand_seed91 = 0.;

// Width, PIP, DIP and distal length in mm. Keep in step with bake_hands91.py.
const vec4 scale_hand91[6] = vec4[6](
	vec4(72.,0.,0.,104.), vec4(16.8,34.,56.,17.), vec4(17.2,37.,61.,18.),
	vec4(16.,35.,57.,17.), vec4(14.,28.,45.,15.), vec4(20.2,32.,56.,20.));

void hand_maps91(vec2 uv91, vec2 uv2_91, float age91, float nail91, vec3 point91,
		inout vec3 normal91, inout vec3 albedo91, inout float rough91) {
	int id91 = clamp(int(round(uv2_91.y)),0,5);
	bool digit91 = id91 > 0;
	vec4 mm91 = scale_hand91[id91];
	float phase91 = uv2_91.x;
	float x91 = clamp(uv91.x,-1.,1.);
	float y91 = phase91 * mm91.w;
	if (digit91) {
		y91 = mm91.y*min(phase91,1.) + (mm91.z-mm91.y)*clamp(phase91-1.,0.,1.)
			+ mm91.w*max(phase91-2.,0.);
	}
	float height91 = digit91 ? mm91.z+1.36*mm91.w : mm91.w;
	float dorsal91 = smoothstep(-.34,.34,uv91.y);
	// Small, repeatable chart offsets vary the fingerprint cores and palm
	// folds. Anchor the silhouette, webbing, interphalangeal joints and nails.
	float key91 = hand_seed91+age91*12.7+float(id91)*.41;
	vec2 shift91 = fract(vec2(key91*.827,key91*1.34))*2.-1.;
	float envelope91 = digit91 ? (1.-dorsal91)*smoothstep(2.08,2.55,phase91)
			*(1.-smoothstep(2.89,3.32,phase91)) : 6.*phase91*(1.-phase91);
	shift91 *= max(0.,envelope91)*(1.-x91*x91);
	x91 += 2.*shift91.x/mm91.x;
	y91 += shift91.y;
	float t91 = clamp((y91+.2*mm91.y)/(height91+.2*mm91.y),0.,1.);
	vec2 span91 = vec2(digit91 ? 223. : 735.,991.);
	vec2 offset91 = vec2(digit91 ? 768.+256.*float(id91-1) : 0.,0.);
	vec2 top91 = (offset91+16.5+vec2(.5+.5*x91,1.-t91)*span91)/2048.;
	vec2 back91 = top91+vec2(0.,.5);
	// Clamp the footprint to the replicated gutter, even at grazing angles.
	vec2 gx91 = clamp(dFdx(top91),vec2(-.004),vec2(.004));
	vec2 gy91 = clamp(dFdy(top91),vec2(-.004),vec2(.004));
	vec3 pigment91 = mix(textureGrad(hand_color91,top91,gx91,gy91).rgb,
			textureGrad(hand_color91,back91,gx91,gy91).rgb,dorsal91);
	vec3 arm91 = mix(textureGrad(hand_material91,top91,gx91,gy91).rgb,
			textureGrad(hand_material91,back91,gx91,gy91).rgb,dorsal91);
	vec2 slope91 = mix(textureGrad(hand_normal91,top91,gx91,gy91).rg,
			textureGrad(hand_normal91,back91,gx91,gy91).rg,dorsal91)*2.-1.;
	float old91 = clamp(age91,0.,1.);
	float wear91 = arm91.b*(1.-nail91);
	float seam91 = smoothstep(.0,.049,t91)*(1.-smoothstep(.946,1.,t91));
	float strength91 = seam91*(.64+.29*old91)*mix(.87,1.,abs(uv91.y));
	// Normalize the reference dermis (185,134,109 in sRGB). Keep the
	// supplied complexion, contact response, and the original nail silhouette.
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		vec3 reference91 = vec3(185.,134.,109.)/255.;
	#else
		vec3 reference91 = vec3(.48515,.23840,.15293);
	#endif
	vec3 tint91 = clamp(pigment91/reference91,vec3(.48),vec3(1.48));
	float density91 = mix(1.,.51+old91,wear91);
	albedo91 *= mix(vec3(1.),tint91,strength91*density91);
	albedo91 *= 1.-strength91*((1.-arm91.r)*(.24+.54*old91)+wear91*.082*old91);
	float dry91 = arm91.g - mix(.631,.352,nail91);
	rough91 = clamp(rough91+strength91*(dry91+.071*old91*wear91),.18,.98);

	// Derivatives follow the deformed surface on either mirrored hand. No
	// static tangent frame is needed on blend shapes or skinned meshes.
	vec2 local91 = vec2(x91*.5*mm91.x,y91);
	vec3 dx91 = dFdx(point91)*1000.;
	vec3 dy91 = dFdy(point91)*1000.;
	// Tension changes direction around each knuckle. Preserve whorls,
	// nails, wrist seam and contact-driven colour in the original maps.
	float px101 = max(length(dx91),length(dy91));
	if (px101<.49 && nail91<1.) {
		vec2 axis101 = normalize(vec2(1.,.45*x91+.22*cos(phase91*3.14)));
		vec3 grain101 = relief101(local91+key91*vec2(1.7,-.9),axis101,old91,px101);
		grain101 *= (.41+.59*dorsal91)*(1.-nail91);
		slope91 += grain101.xy;
		rough91 = clamp(rough91+.062*strength91*grain101.z,.18,.98);
	}
	vec3 rx91 = cross(dy91,normal91);
	vec3 ry91 = cross(normal91,dx91);
	float det91 = dot(dx91,rx91);
	vec3 gradient91 = rx91*dot(dFdx(local91),slope91)+ry91*dot(dFdy(local91),slope91);
	gradient91 *= sign(det91)/max(1.e-6,abs(det91));
	float detail91 = 1.-smoothstep(.6,3.,max(length(dx91),length(dy91)));
	normal91 = normalize(normal91+strength91*detail91*clamp(gradient91,vec3(-.31),vec3(.31)));
}
