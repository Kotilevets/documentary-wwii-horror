#include "res://src/rendering/shaders/hand_maps91.gdshaderinc"
#include "res://src/rendering/shaders/palm106.gdshaderinc"
#include "res://src/rendering/shaders/nail107.gdshaderinc"

// Signed half-floats. 0 elsewhere, -1 palm or wrist, +1..5 fingers.
// This leaves the two UV sets, blend weights and pressure channels intact.
varying vec4 palm91;
varying vec4 seat106;
// x: pad compression after fitting, y: joint recruitment.
varying vec2 touch107;
varying float occlusion108;
varying float blend108;

vec3 street_hand91(vec4 ink, float age, vec3 point, inout vec3 normal, inout float finish) {
	vec4 plateShape107=plate107(palm91.xy,palm91.zw,hand_seed91,false);
	float nail=palm91.w>.5?cover107(plateShape107,palm91.y):.0;
	finish = mix(.70,.37,nail);
	vec3 tint = ink.rgb;
	vec3 base108=normal;
	hand_maps91(palm91.xy,palm91.zw,age,nail,point,normal,tint,finish);
	if(palm91.w<-.5){
		palm_surface106(palm91.xz*vec2(36.,104.),palm91.y,seat106.xyz,
			hand_seed91+.47*sign(seat106.w),age,abs(seat106.w),point,normal,tint,finish);
	}
	if(palm91.w>.5){
		digit_surface107(palm91.xy,palm91.zw,plateShape107,nail,touch107,age,hand_seed91,
				.38,point,normal,tint,finish);
	}
	// Match the two atlas islands at the join, then recover the
	// independent palm and phalanx microstructure one ring away.
	float seam108=smoothstep(.04,1.,blend108);
	normal=normalize(mix(normal,base108,seam108));
	finish=mix(finish,.67,seam108);
	tint=mix(tint,ink.rgb,seam108);
	// Preserve a little transmitted red in the narrow contact penumbra.
	tint*=1.-vec3(.87,1.,1.04)*occlusion108;
	finish=clamp(finish+.074*occlusion108,.16,.94);
	return tint;
}

float silver_hand91(vec4 ink, float age, vec3 point, inout vec3 normal, inout float finish) {
	vec3 tint = street_hand91(vec4(ink.rrr,ink.a),age,point,normal,finish);
	return dot(tint,vec3(.27,.61,.12));
}
