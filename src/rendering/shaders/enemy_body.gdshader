// Enemy body, helmet, greatcoat: dark matte cloth with distortion.
shader_type spatial;

#include "res://src/rendering/shaders/enemy_distort.gdshaderinc"
#include "res://src/rendering/shaders/skin83.gdshaderinc"
#include "res://src/rendering/shaders/stage_hands91.gdshaderinc"
#include "res://src/rendering/shaders/body103.gdshaderinc"
#include "res://src/rendering/shaders/sleeve104.gdshaderinc"
#include "res://src/rendering/shaders/arms105.gdshaderinc"
#include "res://src/rendering/shaders/glove105.gdshaderinc"
#include "res://src/rendering/shaders/glove107.gdshaderinc"
#include "res://src/rendering/shaders/glove108.gdshaderinc"
#include "res://src/rendering/shaders/glove109.gdshaderinc"
#include "res://src/rendering/shaders/scapula103.gdshaderinc"

uniform vec3 albedo : source_color = vec3(0.16, 0.16, 0.15);
uniform float roughness_value : hint_range(0.0, 1.0) = 0.85;

// The same surface is used on the patrol, the interview and the peripheral
// silhouette. Only parts fitted by FigureMesh receive a nonzero fabric tag.
instance uniform float fabric = 0.0;
instance uniform vec4 joint = vec4(0.0);
instance uniform vec4 glove_basis = vec4(0.,0.,0.,1.);
instance uniform vec4 grasp = vec4(0.0);
instance uniform vec2 ankles = vec2(0.0);
instance uniform vec4 drape = vec4(0.0);
instance uniform bool issued = false;
instance uniform float patrol_wetness = 0.0;
instance uniform bool shepherd_hide = false;
instance uniform vec2 paw_pose = vec2(0.0, -1.0);
instance uniform vec4 canine_pose = vec4(0.0);
#include "res://src/rendering/shaders/expression.gdshaderinc"
#include "res://src/rendering/shaders/patrol_identity.gdshaderinc"
varying vec3 rest_position;
varying vec3 rest_normal;

vec2 pitch(vec2 yz, float a) {
	float s = sin(a);
	float c = cos(a);
	return mat2(vec2(c,s),vec2(-s,c)) * yz;
}

// Excess cloth on a compressed meridian of length 2h. Keep this
// analytic for patrols which share one immutable mesh at all distances.
void flex_cloth(inout vec3 p, inout vec3 n, vec2 hinge, float radius, float h, float angle) {
	float y = p.y - hinge.x;
	if (abs(y) < h && abs(angle) > 0.0001) {
		vec2 radial = p.xz - vec2(0.0, hinge.y);
		float length_r = length(radial);
		vec2 dir = radial / max(0.001, length_r);
		float pressure = clamp(-angle * dir.y * radius / (2.0*h), 0.0, 0.73);
		float slack = sqrt(pressure*(2.0-pressure));
		float zone = 1.0 - (y*y)/(h*h);
		float phase = 6.25*y/h + 1.24*dir.x;
		float rise = radius * (0.086*slack*sin(phase) - 0.103*pressure);
		float slope = (0.5375*radius*slack*cos(phase)*zone - 4.0*rise*y/h)*zone/h;
		p.xz += dir*rise*zone*zone;
		n = normalize(n - vec3(0.0, slope*dot(n.xz,dir), 0.0));
	}
}

varying float occlusion108;
varying float leather_contact88;
#include "res://src/rendering/shaders/contact103.gdshaderinc"
varying float cover103;
void vertex() {
	occlusion108=.0;
	leather_contact88=0.0;
	rest_position = VERTEX;
	rest_normal = NORMAL;
	if(fabric==7.0 && COLOR.g<.78)stage_palm106(VERTEX,NORMAL,UV,UV2);
	if (shepherd_hide && COLOR.a < 0.875) {
		// In the fitted meshes, alpha distinguishes four rigid or bending
		// sections. The head and ear pivots are in ShepherdPose.
		vec4 pose = canine_pose;
		if (COLOR.a < 0.375) {
			vec3 shift = vec3(0.0, -0.074 * pose.z - 0.021 * pose.w, -0.042 * pose.z + 0.012 * pose.w);
			if (COLOR.a < 0.125) {
				float shoulder = 1.0 - smoothstep(-0.34, 0.15, VERTEX.z);
				VERTEX += shift * shoulder;
				VERTEX.x *= 1.0 + 0.055 * pose.w * shoulder;
			} else {
				// Neck root at (0,0.56,-0.32) in the visual, relative to Torso.
				vec3 pivot = vec3(0.0, 0.01, -0.32);
				float reach = smoothstep(-0.045, 0.19, VERTEX.y);
				VERTEX -= pivot;
				VERTEX.yz = pitch(VERTEX.yz, pose.y);
				VERTEX.z -= 0.076 * pose.z * reach;
				VERTEX.xz = pitch(VERTEX.xz, -pose.x);
				VERTEX += pivot + shift;
				NORMAL.yz = pitch(NORMAL.yz, pose.y);
				NORMAL.xz = pitch(NORMAL.xz, -pose.x);
			}
		} else if (COLOR.a < 0.625) {
			vec2 hinge = vec2(-0.027, 0.099);
			VERTEX.yz = hinge + pitch(VERTEX.yz - hinge, pose.x);
			NORMAL.yz = pitch(NORMAL.yz, pose.x);
		} else {
			vec3 pivot = vec3(0.0, -0.014, -0.198);
			float bend = smoothstep(-0.185, 0.14, VERTEX.z);
			VERTEX -= pivot;
			VERTEX.yz = pitch(VERTEX.yz, pose.y * bend);
			VERTEX.xz = pitch(VERTEX.xz, -pose.x * bend);
			VERTEX += pivot;
			NORMAL.yz = pitch(NORMAL.yz, pose.y * bend);
			NORMAL.xz = pitch(NORMAL.xz, -pose.x * bend);
		}
	}
	if (shepherd_hide && paw_pose.y >= 0.0) {
		// Gait swings the leg about its shoulder. Keep its toe offset in
		// the walking direction, level the pad and reach the ground by
		// extending the lower leg. The opposite diagonal clears the soil.
		vec2 pad = vec2(-0.21, -0.018);
		float y = VERTEX.y;
		float level_pad = 1.0 - smoothstep(-0.17, -0.085, y);
		VERTEX.yz = pad + pitch(VERTEX.yz - pad, -paw_pose.x * level_pad);
		NORMAL.yz = pitch(NORMAL.yz, -paw_pose.x * level_pad);
		float centre = (MODEL_MATRIX * vec4(0.0, pad, 1.0)).y;
		float extend = feet_origin.y + paw_pose.y - centre;
		vec3 up = vec3(0.0, MODEL_MATRIX[1].y, MODEL_MATRIX[2].y);
		VERTEX += up * extend * (1.0 - smoothstep(-0.145, 0.21, y));
	}
	if (fabric == 1.0) {
		if (COLOR.b<.16) {
			VERTEX+=dental_pose89(rest_position*1000.,COLOR.b,joint.x,16.,NORMAL);
		} else {
			float closed100=effort.w>0.?closure100(eyes.z,eyes.y,.24*effort.x-.22*eyes.w):0.;
			eyelids100(VERTEX,UV,UV2,closed100);
			vec3 face100=VERTEX;
			contour92(VERTEX,NORMAL,face100*1000.,COLOR.b);
			if(VERTEX.z<-.128) VERTEX.z=-.128-.0019*(1.-exp((VERTEX.z+.128)/.0019));
			if (effort.w > 0.0) { expression_pose(VERTEX,NORMAL); }
			VERTEX+=smoothstep(.049,.091,-face100.z)*muscles84(face100.xy*1000.,joint.x,eyes.z,effort.x);
		}
		if (grooming.x > 0.0) { carve_person(VERTEX, NORMAL, rest_position); }
		if (rest_position.y<-.072 && COLOR.b>=.16)
			throat103(VERTEX,NORMAL,rest_position*1000.,mat3(1.),
					vec3(joint.x*(1.-mouth84.x),max(effort.x,action84.y),complexion87.x));
	} else if (fabric == 3.0) {
		// 125 mm ankle, 500 mm knee. Foot and thigh follow different
		// rotations, but each hinge has exactly one transformed centre.
		vec2 ankle = vec2(-0.125, 0.0);
		vec2 knee = vec2(0.25, 0.0);
		flex_cloth(VERTEX, NORMAL, knee, 0.088, 0.117, joint.x-joint.z);
		float boot = 1.0 - smoothstep(-0.15, -0.077, VERTEX.y);
		float thigh = smoothstep(0.16, 0.32, VERTEX.y);
		vec2 lower = pitch(VERTEX.yz - ankle, mix(joint.x, joint.y, boot));
		vec2 upper = pitch(knee - ankle, joint.x) + pitch(VERTEX.yz - knee, joint.z);
		VERTEX.yz = ankle + mix(lower, upper, thigh);
		NORMAL.yz = pitch(NORMAL.yz, mix(mix(joint.x, joint.y, boot), joint.z, thigh));
	} else if (fabric == 4.0) {
		float digit108=round(COLOR.b*12.5);
		if(rest_position.y<-.246 && COLOR.a>.75 && digit108>.5 && digit108<4.5){
			vec3 clean108=rest_position;
			occlusion108=lanes108(clean108,digit108,rest_position,.0,.0);
		}
		float flex105=clamp(.5-.5*cos(joint.x+.53),0.,1.);
		float effort105=abs(grasp.w);
		vec3 elbowS=vec3(0.,.012,.023);
		vec3 upperS=normalize(vec3(0.,-.247,.023));
		vec3 lowerS=normalize(vec3(0.,pitch(vec2(-.258,-.120),joint.x)));
		if(rest_position.y>.012)
			section105(VERTEX,NORMAL,vec3(.0,.259,.0),upperS,lowerS,.248,
					.76*flex105+.36*effort105,.0,false);
		vec2 pivot = vec2(0.012, 0.023);
		flex_cloth(VERTEX, NORMAL, pivot, 0.070, 0.102, joint.x);
		float hinge = joint.x * (1.0 - smoothstep(-0.054, 0.071, VERTEX.y));
		VERTEX.yz = pivot + pitch(VERTEX.yz - pivot, hinge);
		NORMAL.yz = pitch(NORMAL.yz, hinge);
		if(abs(rest_position.y-.012)<.132)
			elbow106(VERTEX,NORMAL,elbowS,upperS,lowerS,flex105,.069,effort105,grasp.x);
		float shaft105=.0;
		if(rest_position.y<.012 && rest_position.y>-.246){
			vec3 dorsal105=rotate104(vec3(1.,0.,0.),glove_basis);
			float roll105=dot(cross(vec3(1.,0.,0.),dorsal105),lowerS);
			float turn105=.65*asin(clamp(roll105,-.97,.97))*grasp.y;
			shaft105=turn105*smoothstep(.072,.734,dot(VERTEX-elbowS,lowerS)/.286);
			section105(VERTEX,NORMAL,elbowS,lowerS,-upperS,.286,
					.38*flex105+.69*effort105,turn105,true);
			cuff105(VERTEX,NORMAL,elbowS,lowerS,.286,
					rotate104(vec3(0.,-1.,0.),glove_basis)*grasp.y,effort105);
		}
		// Seat the existing palm and the five separate digits in the prop
		// frame. Blend only the very end of the sleeve across the wrist.
		float close_hand = grasp.y * (1.0 - smoothstep(-0.270, -0.191, rest_position.y));
		if (close_hand > 0.0) {
			float side = grasp.x;
			vec3 p = rest_position;
			float s = -p.y - 0.315;
			float finger = max(s, 0.0);
			// A shorter little finger wraps sooner. Share the rotation
			// between flexion at the palm and the two phalanx joints.
			float outer87 = smoothstep(-0.15, -0.10, p.z);
			float run87 = finger * (1.0 + outer87 * 0.19);
			float hinge87 = smoothstep(0.018, 0.046, run87);
			float tip87 = smoothstep(0.047, 0.071, run87);
			float bend = side * min(2.93, run87 * 27.1 + 0.39 * hinge87 + 0.31 * tip87);
			float r = 0.036 + p.x * side + 0.029 * smoothstep(0.035, 0.087, finger);
			// The finger closure limit must not flatten the inner cuff.
			float cuff104=smoothstep(-.272,-.247,p.y)*step(.75,COLOR.a);
			// Coat simulation never runs on a glove. Share its instance slot.
			vec4 stop107=drape;
			float shaft107=grasp.w<.0 && dot(stop107.xy,stop107.xy)<.5 && stop107.w>.0 ? stop107.w : .026;
			float tuck107=min(.009,max(.0,.026-shaft107))*hinge87;
			r = mix(max(r-tuck107,shaft107-.002+.002*hinge87),r,cuff104);
			vec3 curled = vec3(side * r * cos(bend), -side * r * sin(bend) - min(s, 0.0) - 0.012, p.z + 0.134);
			if (COLOR.a < 0.75) {
				// The thumb comes over the top, opposite the fingertips.
				// Alpha stores the thumb ring, independent of vertex height.
				float u = round(COLOR.a * 10.0) * 0.2;
				float thick = mix(0.019, 0.009, u);
				vec3 centre = vec3(side * (0.034 - 0.055*u), 0.022 + 0.011*sin(3.14*u), 0.012 - 0.032*u);
				curled = centre + rest_normal * thick;
				bend = 0.0;
			}
			// The prop frame runs along Z. Shorten the inward surface
			// and spread the compressed leather along the stock.
			float load88=close_hand*(1.0-grasp.z)*smoothstep(0.224,0.271,-p.y)*(1.-cuff104);
			// The outer metacarpals roll around the handle. Leather over
			// the hollow tightens as the heel compresses. Keep both ends
			// fixed and do the final handle / stock projection afterwards.
			float pad106=smoothstep(.248,.279,-p.y)*(1.-smoothstep(.288,.315,-p.y));
			float leather106=load88*pad106*(.43+.57*effort105);
			float across106=clamp((p.z+.134)/.043,-1.,1.);
			float valley106=1.-across106*across106;
			curled.x+=side*leather106*(.0022*valley106-.00135-.00032*across106);
			curled.z-=.00115*leather106*across106;
			leather109(curled,p,side,digit108,1.-step(.75,COLOR.a),load88);
			float radius88=length(curled.xy);
			float squeeze88=load88*(1.0-smoothstep(shaft107-.002,shaft107+.005,radius88));
			if(grasp.w==.0)curled.xy+=curled.xy/max(0.001,radius88)*clamp(0.026-radius88,0.0,0.003)*squeeze88;
			curled.z+=0.00094*rest_normal.z*squeeze88;
			leather_contact88=load88*(1.0-smoothstep(0.025,0.041,radius88));
			// The idle pose seats a relaxed glove by its palm, fingers out.
			vec3 open_hand = p + vec3(0.,0.300,0.120);
			open_hand.x += side * (0.017 - outer87 * 0.007) * smoothstep(0.044, 0.086, finger);
			if(grasp.w==.0 && grasp.z>.0 && dot(drape.xyw,drape.xyw)>.00001 && p.y<-.247){
				float load109=touch109(open_hand,drape.xyw,side,grasp.z);
				leather_contact88=max(leather_contact88,load109*close_hand);
			}
			curled = mix(curled, open_hand, grasp.z);
			if(p.y<-.246 && COLOR.a>.75 && digit108>.5 && digit108<4.5)
				occlusion108=mix(occlusion108,lanes108(curled,digit108,p,grasp.z,1.),close_hand);
			if(grasp.w<.0 && p.y<=-.246){
				float seal107=fit_glove107(curled,stop107,close_hand*(1.-cuff104),side);
				leather_contact88=seal107*(1.-grasp.z);
			}
			if(grasp.w>.0 && p.y<=-.246)
				leather_contact88=press105(curled,side,grasp.w*close_hand);
			bend *= 1.0 - grasp.z;
			vec4 q = glove_basis;
			vec3 goal = curled + 2.0 * cross(q.xyz, cross(q.xyz, curled) + q.w * curled);
			vec3 normal = rest_normal;
			normal.z+=side*normal.x*leather106*(.1023*across106+.00744);
			normal=normalize(normal);
			normal.xy = pitch(normal.xy, -bend);
			normal += 2.0 * cross(q.xyz, cross(q.xyz, normal) + q.w * normal);
			VERTEX = mix(VERTEX, joint.yzw + goal, close_hand);
			if (cuff104>.0) {
				float rz = mix(-0.093, -0.075, clamp((p.y+0.238)/0.047,0.0,1.0));
				vec3 ray = vec3(p.x,0.,p.z-rz);
				vec3 turned = ray + 2.0*cross(q.xyz,cross(q.xyz,ray)+q.w*ray);
				// Blend the two actual orientations. The proximal frame
				// already includes pronation around the solved forearm.
				vec3 twist105=lowerS*sin(.5*shaft105);
				float cos105=cos(.5*shaft105);
				vec3 hinge105=vec3(sin(.5*hinge),.0,.0);
				float h105=cos(.5*hinge);
				vec4 start105=vec4(twist105*h105+hinge105*cos105+cross(twist105,hinge105),
						cos105*h105-dot(twist105,hinge105));
				vec3 current=mix(rotate104(ray,start105),turned,close_hand);
				vec4 frame104=normalize(mix(start105,dot(start105,q)<.0?-q:q,close_hand));
				VERTEX += (rotate104(ray,frame104)-current)*cuff104;
				NORMAL=normalize(mix(mix(NORMAL,normal,close_hand),rotate104(rest_normal,frame104),cuff104));
			}else NORMAL=normalize(mix(NORMAL,normal,close_hand));
		}
		if(rest_position.y<-.218 && grasp.w>=.0 && abs(drape.z)>.00001 && close_hand<1.){
			float lag108=drape.z*(1.-grasp.y)*smoothstep(.218,.279,-rest_position.y);
			vec2 hinge108=pivot+pitch(vec2(-.246,-.097)-pivot,joint.x);
			VERTEX.yz=hinge108+pitch(VERTEX.yz-hinge108,lag108);
			NORMAL.yz=pitch(NORMAL.yz,lag108);
		}
	} else if (fabric == 2.0) {
		// Coat and sleeves are separate draws. Reuse the glove channels
		// on the coat only; the shared shader already has 16 instance slots.
		chest103(VERTEX,NORMAL,grasp.xy);
		vec2 load104=VERTEX.x<.0?glove_basis.xy:glove_basis.zw-vec2(.0,1.);
		blade103(VERTEX,NORMAL,vec3(.0,.452,.0),.209,-1.,load104.x,load104.y);
		pull104(VERTEX,NORMAL,.209,load104);
		// In the visual's vertical plane, drape the front over the nearer
		// knee. The rear clears the trailing calf even as its heel rises.
		float level = VERTEX.y + 0.975;
		vec2 w = 1.0 - smoothstep(joint.zw + 0.047, vec2(0.907), vec2(level));
		vec2 knee = joint.xy * w;
		float side = smoothstep(-0.19, 0.19, VERTEX.x);
		float near_z = min(min(knee.x, knee.y), 0.0);
		float far_z = max(max(knee.x, knee.y), 0.0);
		float spread = far_z - near_z;
		float edge = 1.0 - smoothstep(0.49, 0.83, level);
		float front = near_z + 0.14 * (mix(knee.x, knee.y, side) - near_z);
		float back = max(far_z, max(ankles.x, ankles.y) * edge);
		float depth = smoothstep(-0.091, 0.124, VERTEX.z);
		// The free edge hangs from a raised knee towards the calf.
		float highest = max(joint.z, joint.w);
		float tuck = 0.28 * smoothstep(0.54, 0.68, highest) * (1.0-smoothstep(0.45,0.65,level));
		VERTEX.z += mix((front - 0.18 * spread) * (1.0-tuck), back, depth);
		VERTEX.x *= 1.0 + 0.34 * spread;
		VERTEX.y += edge * (0.18 * abs(front) * (1.0-depth) + 0.04 * back);
		NORMAL.yz = pitch(NORMAL.yz, (1.0-depth) * near_z * 1.16);
		// The lowered edge already clears both knees. Let the folds travel
		// across it, with the waist held fast and the back lagging a turn.
		if (issued && rest_position.y < -0.035) {
			float loose = smoothstep(0.035, 0.514, -rest_position.y);
			float swing = loose * (drape.z + 0.6 * drape.w);
			vec2 radial = normalize(rest_position.xz + vec2(0.0001, -0.004));
			float arc = atan(radial.x, -radial.y);
			float fold = 6.0*arc + 4.7*rest_position.y + 0.87*swing;
			float bell = sin(fold) + 0.32*sin(2.0*fold + 0.67);
			VERTEX.xz += radial * (0.011 * swing * bell + 0.006 * abs(swing) + 0.009 * loose * cos(8.0 * arc));
			NORMAL.xz = pitch(NORMAL.xz, 0.32 * loose * sin(8.0 * arc));
			VERTEX.x += 0.026 * swing * (0.5 + 0.5 * depth);
			VERTEX.y += 0.012 * loose * abs(swing) * (1.0 + radial.x * sign(swing));
			NORMAL.xz = pitch(NORMAL.xz, -0.28 * swing * (cos(fold) + 0.64*cos(2.0*fold + 0.67)));
		}
		if (COLOR.a < 0.75) {
			// Each strap, including its slide, bows between the belt and
			// the shoulder. Keep contact at both attachment points.
			float u = clamp((rest_position.y - 0.078) / 0.39, 0.0, 1.0);
			float tension = mix(drape.x, drape.y, step(0.0, rest_position.x));
			float pull = 4.0 * u * (1.0 - u);
			VERTEX.x += pull * (0.020 * drape.w - 0.017 * tension);
			VERTEX.z += sign(rest_position.z) * pull * 0.060 * abs(tension);
			VERTEX.y += 0.028 * pull * tension;
		}
	}
	cover103=.0;
	if(fabric==1.0 && rest_position.y<-.072 && COLOR.b>.20 && COLOR.b<.32){
		cover103=neck_contact103(VERTEX,collar_frame97,false);
	}else if(fabric==2.0){
		cover103=facing103(VERTEX,NORMAL,vec3(.0,.514,.006),.065,-1.);
		float side103=sign(VERTEX.x);
		cover103=max(cover103,capsule103(VERTEX,NORMAL,
			vec3(side103*.213,.433,.0),vec3(side103*.24,.238,.0),.078));
	}else if(fabric==4.0 && rest_position.y<-.172){
		// Exposed heel of the hand next to the rolled cuff.
		cover103=.27*(1.-smoothstep(.004,.033,abs(rest_position.y+.235)));
	}
	VERTEX = dix_distort(VERTEX, MODEL_MATRIX, distortion_strength(), TIME);
}

float grain(vec3 p) {
	p = fract(p * vec3(0.1031, 0.103, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

// Bind the clumps and wicking pattern to the resting cloth. Both leg
// hinges and the fear distortion can move underneath the same pattern.
float fibres_at(vec2 point) {
	vec2 cell = floor(point);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(point));
	float a = grain(vec3(cell, 7.0));
	float b = grain(vec3(cell + vec2(1.0, 0.0), 7.0));
	float c = grain(vec3(cell + vec2(0.0, 1.0), 7.0));
	float d = grain(vec3(cell + vec2(1.0), 7.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float dew(vec2 p, float span) {
	vec2 cell = floor(p);
	float seed = grain(vec3(cell, 16.0));
	vec2 local = (fract(p) - vec2(0.28 + 0.44 * seed, 0.38 + 0.25 * grain(vec3(cell, 4.0))));
	float d = length(local * vec2(1.0, 0.74));
	float radius = 0.062 + 0.056 * seed;
	float aa = max(0.012, span * 32.0);
	float speck = 1.0 - smoothstep(radius - aa, radius + aa, d);
	return speck * smoothstep(0.69, 0.95, seed) * (1.0 - smoothstep(0.0015, 0.0045, span));
}

void fragment() {
	vec3 base = albedo * (1.0 + COLOR.r - COLOR.g);
	float finish = roughness_value;
	vec3 p = rest_position;
	float span = max(length(dFdx(p)), length(dFdy(p)));
	float detail = 1.0 - smoothstep(0.0014, 0.005, span);
	float fleck = grain(floor(516.0 * p)) - 0.5;
	float nap = grain(floor(197.0 * p)) - 0.5;
	if (fabric == 1.0) {
		// Eye UVs are in metres from the iris centre in rest space.
		if (COLOR.b > 0.665) {
			vec2 sight87=(VIEW*(mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX))).xy;
			vec3 irisTone87=living_eye(base,UV*1000.,eyes.xy,eyes.z,sign(p.x),sight87,COLOR.b);
			// Preserve the monochrome grade, including the patrol's distance fade.
			base=albedo*min(1.65,dot(irisTone87,vec3(.27,.61,.12))*1.68);
			float cornea89=.0;
			wet_response89(COLOR.b,finish,cornea89);
			SPECULAR=.72*cornea89;
			EMISSION=silver90(corneal90(UV*1000.,eyes.xy,eyes.z,COLOR.b,mat3(MODEL_MATRIX),mat3(INV_VIEW_MATRIX)*VIEW));
		} else {
			float beard = smoothstep(0.008, 0.056, -p.y) * smoothstep(0.018, 0.072, -p.z);
			vec2 cheek = vec2(abs(p.x), p.y) * 1000.0;
			float front = smoothstep(0.044, 0.086, -p.z);
			vec2 orbit = cheek - vec2(42.,26.);
			float bowl = front * (1.0 - smoothstep(5.0, 29.0, length(orbit*vec2(0.74,1.08))));
			float philtrum = front * (1.0 - smoothstep(4.0, 13.0, abs(cheek.y+36.0)))
					* (1.0 - smoothstep(25.0, 43.0, cheek.x));
			float pores = grain(floor(2480.0 * p)) - 0.5;
			float growth = max(beard * smoothstep(32.0, 54.0, -cheek.y), philtrum);
			float lip = 1.0 - smoothstep(0.74,1.06,length(vec2(cheek.x/35.,(cheek.y+42.8)/10.8)));
			growth *= 1.0 - lip;
			if (grooming.x > 0.0) { growth *= grooming.y * 1.45; }
			// A short, tapered mark per follicle. Fade before the individual
			// hairs become smaller than a pixel. The mouth stays clean.
			float fine = 1.0 - smoothstep(0.00026,0.0012,span);
			float hair = 0.0;
			if (fine * growth > 0.0) {
				vec2 stubble = vec2(p.x*0.84 + p.z*sign(p.x)*0.63 + p.y*0.12, p.y) * vec2(1090.,670.);
				vec2 cell = floor(stubble);
				float seed = grain(vec3(cell, 4.1));
				vec2 tip = fract(stubble) - vec2(0.31 + 0.38*seed, 0.37 + 0.26*grain(vec3(cell, 2.4)));
				tip.x += tip.y * (seed - 0.5);
				hair = (1.0 - smoothstep(0.04,0.175, length(tip*vec2(1.0,0.53)))) * seed;
			}
			base *= 0.88 - 0.34*bowl - 0.14*philtrum - 0.075*growth;
			base *= 1.0 + detail * (0.09*fleck + 0.16*pores) - 0.64*fine*growth*hair;
			// Soft transitions from lid margins to the socket, a deeper
			// crease between the brows on alert and a single dark lash line.
			float line = orbit.y + 8.7 - 0.009*orbit.x*orbit.x;
			float bag = (1.0 - smoothstep(0.25, 1.55, abs(line))) * bowl;
			float pinch = (1.0 - smoothstep(0.8, 3.2, abs(cheek.x - 6.0 - (cheek.y-44.0)*0.2)))
					* (1.0 - smoothstep(1.0, 15.0, abs(cheek.y-46.0))) * front;
			base *= 1.0 - 0.23*bag - 0.41*pinch*effort.x;
			if (bowl > 0.0 && abs(orbit.y) < 6.0 && COLOR.b > 0.26) {
				base = mix(base, 0.042*albedo, smoothstep(0.26, 0.56, COLOR.b));
			}
			if (COLOR.b > 0.42 && p.y > 0.033 && front > 0.75) {
				float strand = sin(6.7 * (cheek.y + (0.031*cheek.x-1.42)*cheek.x*0.28 + fleck*0.71));
				base += albedo * 0.036 * fine * (1.0 + strand);
			}
			// Retain individual scars, the plaster mask and panic distortion.
			// Only the underlying exposed skin receives the monochrome albedo.
			float gap83=cheek.y+42.+.035*p.x*1000.+.0026*cheek.x*cheek.x;
			if (cast_eyes.z>1. && front>.0) {
				vec3 tint83=living_skin(vec3(.29),p.xy*1000.,front,COLOR.b,gap83,joint.x,eyes.z);
				float grey83=dot(tint83,vec3(.27,.61,.12));
				base=mix(base,albedo*clamp(grey83*2.85,.034,1.58),.79*front);
			}
			if (grooming.x > 0.0) {
				base *= 1.0 - 0.26*growth;
				base = person_surface(base, p, detail, fleck, pores);
			}
			if (COLOR.b<.19) {
				vec3 oral=oral_colour89(p.xy*1000.,COLOR.b,joint.x);
				base=albedo*dot(oral,vec3(.27,.61,.12))*2.35;
			}
			finish = 0.75 + beard * 0.09;
			float oil87=.20;
			surface87(p.xy*1000.,front,COLOR.b,VERTEX,VIEW,NORMAL,finish,oil87);
			head_finish91(p*1000.,COLOR.b,step(.49,UV.x),albedo*2.85,VERTEX,base,NORMAL,finish,oil87);
			SPECULAR=oil87;
		}
	} else if (fabric > 1.5) {
		bool metal = COLOR.b > 0.88;
		bool leather = (fabric == 4.0 && p.y < -0.240) || (fabric == 3.0 && p.y < 0.11) || (fabric == 2.0 && p.y >= 0.043 && p.y <= 0.091);
		if (metal || fabric == 6.0) {
			base *= 1.0 + 0.22 * nap * detail;
			finish = metal ? 0.35 : 0.51;
		} else if (leather) {
			float crease = sin(p.y * 263.0 + sin(48.0*p.x) + 1.3*sin(p.z*52.0));
			base *= (1.28 + 0.13 * crease + 0.35 * nap * detail);
			finish = 0.49 + 0.1 * crease;
		} else if (fabric != 7.0 || COLOR.g > 0.78) {
			// Woven twill in local space, with the fine grain filtered out
			// before a thread becomes smaller than its pixel footprint.
			float u = p.x + 0.79 * p.z;
			float line = u + p.y * 0.67;
			float weave = sin(2370.0 * line) * (1.0 - smoothstep(0.0003, 0.0017, span));
			float fold = 0.062 * sin(89.0 * u + 2.65 * sin(8.5*p.y));
			fold += 0.068 * sin(76.0*p.y + 2.5 * sin(u*30.0)) * (1.0 - abs(rest_normal.y));
			float gain = 1.27 + 0.073*weave + detail*(0.30 * nap + 0.39 * fleck);
			base *= gain + fold;
			// Rest-space side seams stay with the wool during a reach or
			// a turn. Fade the stitches before they become subpixel.
			if (fabric == 2.0 || fabric == 4.0) {
				float sleeve = fabric == 4.0 ? 1.0 : 0.0;
				float bend = sin(17.0*p.y+.4)+.48*cos(28.0*p.y);
				float across = p.z + mix(-.008,.014,sleeve)+.006*bend;
				float hem = p.y + mix(.507,.215,sleeve);
				float seam = min(abs(hem),abs(across));
				float line_width = min(.005,span);
				float stitch = 1.0-smoothstep(.001,.002+line_width,seam);
				float lip = 1.0-smoothstep(.001,.002+line_width,abs(seam-.004));
				float point = .5+.5*cos((abs(hem)<abs(across)?u:p.y)*1280.0);
				float thread = point*(1.0-smoothstep(.001,.004,span));
				float tension = exp(-abs(p.y-mix(.144,.014,sleeve))*19.0);
				float ripple = sin(134.0*p.y+sin(28.0*u)+2.64*cos(15.0*p.x));
				base *= 1.0+.135*tension*ripple+
						(-.44*stitch+lip*(.16+.22*thread))*(1.0-smoothstep(.003,.018,span));
			}
			finish = 0.92;
		}
	}
	if (shepherd_hide || patrol_wetness > 0.0) {
		// Darken rough wool where it soaks through. Smooth leather,
		// buttons and the helmet shed water in small highlights.
		float wet = patrol_wetness;
		float top = smoothstep(-0.49, 0.86, rest_normal.y);
		float edge = 1.0 - clamp(abs(dot(VIEW, NORMAL)), 0.0, 1.0);
		float rim = edge * edge;
		vec2 cloth = vec2(p.x + p.z * 0.63, p.y - p.z * 0.51);
		vec2 back = vec2(p.z - p.x * 0.41, p.y + p.x * 0.62);
		float patchy = fibres_at(cloth * vec2(15.0, 8.0));
		float run = fibres_at(back * vec2(91.0, 18.0) + patchy);
		vec2 droplets = vec2(p.x + p.z * 0.51, p.y - p.z * 0.93);
		droplets += 0.013 * vec2(patchy, run);
		float bead = dew(droplets * 66.0 + vec2(31.3, 17.65), span);
		if (shepherd_hide) {
			// A coarser guard coat over short down. The small clusters
			// sweep back on the spine and down towards the haunches.
			float along = p.x + 0.72*p.y + 0.21*p.z;
			float locks = fibres_at(vec2(along * 238.0 + 1.7 * patchy, p.z * 42.0 + 0.75 * run));
			float tuft = (locks - 0.5) * (1.0 - smoothstep(0.002, 0.012, span));
			float soaked = wet * (0.57 + 0.29 * top + 0.23 * patchy);
			if (COLOR.b > 0.5) {
				// Wet nose, eyes and the tiny catchlight in each iris.
				finish = COLOR.b > 0.7 ? 0.22 : 0.53;
				SPECULAR = COLOR.b > 0.7 ? 0.38 : 0.24;
				if (COLOR.b > 0.95) { base = vec3(0.54); }
			} else {
				base *= 1.18 + 0.61 * tuft + 0.36 * nap * detail + 0.24 * (run - 0.5);
				base *= 1.0 - soaked * (0.43 + 0.29 * tuft);
				base += vec3(0.005 + 0.027 * rim + 0.046 * top * max(0.0, tuft) + 0.27 * bead) * soaked;
				finish = 0.91 - soaked * (0.29 + 0.21 * tuft + 0.23 * bead);
			}
		} else {
			bool hard = COLOR.b > 0.88 || fabric == 6.0;
			bool hide = (fabric == 4.0 && p.y < -0.240) || (fabric == 3.0 && p.y < 0.11) ||
					(fabric == 2.0 && p.y >= 0.043 && p.y <= 0.091);
			float front = 0.76 - 0.34 * top + 0.40 * (patchy - 0.5) + 0.16 * (run - 0.5);
			if (fabric == 2.0) { front -= 0.22 * smoothstep(0.28, 0.48, p.y); }
			if (fabric == 4.0) { front -= 0.16 * smoothstep(0.16, 0.29, p.y); }
			float soaked = mix(wet, smoothstep(max(0.0, front - 0.16), max(0.2, front + 0.16), wet), 0.69);
			float film = hard || hide ? smoothstep(0.0, 0.54, wet) : soaked;
			float gloss = hard ? 0.067 : (hide ? 0.044 : 0.022);
			float drops = bead * (0.35 + 0.65 * top) * (hard || hide ? 0.38 : 0.19);
			base *= 1.0 - film * (hard ? 0.13 : (hide ? 0.31 : 0.49));
			base += vec3(film * (drops + gloss * rim * (0.61 + 0.78 * run)));
			finish = mix(finish, (hard ? 0.19 : (hide ? 0.27 : 0.54)) + 0.1 * (run - 0.5), film);
			finish -= bead * film * 0.12;
			// Creased, waxed boot leather reflects a broad patch of sky.
			// An unbroken mirror stripe hides the heel and its stitching.
			if (fabric == 3.0 && hide) {
				finish = mix(finish, 0.44 + 0.14 * (run - 0.5) - 0.09 * bead, film);
				SPECULAR = 0.5 - 0.21 * film;
			}
		}
	}
	if (issued && fabric == 2.0) {
		// Follow the sewn-in folds and darken the valleys as they close.
		// The separate belt and braces carry worn leather, not bright metal.
		if (p.y < -0.045) {
			float loose = smoothstep(0.045, 0.45, -p.y);
			float arc = atan(p.x + 0.0001, -p.z);
			float bias = loose * (drape.z + 0.6*drape.w);
			float trench = 8.0*arc + 0.48*sin(6.7*p.y + arc) + 0.57*bias;
			float fold = 0.5 + 0.5*cos(trench);
			float ripple = sin(6.0*arc + 4.7*p.y + 0.87*bias);
			base *= 1.0 + loose*(0.39*fold - 0.48*pow(1.0-fold, 3.0) + 0.13*bias*ripple);
		}
		if (COLOR.b < 0.75 && (COLOR.a < 0.75 || (p.y >= 0.04 && p.y <= 0.094))) {
			float rub = sin(183.0*p.y + 3.1*sin(p.x*101.0) + 0.92*sin(66.0*p.z));
			base *= 1.25 + 0.095*rub + 0.2*fleck*detail;
			finish = 0.67 + 0.045*rub - 0.14*patrol_wetness;
			SPECULAR = 0.20;
		}
	}
	if (fabric == 4.0 && grasp.x != 0.0 && p.y < -0.240) {
		// Dull, scuffed leather at the heel and knuckles.
		float u107=-p.y+.0016*sin(251.*p.z);
		float crease107=min(abs(u107-.349),abs(u107-.377));
		float pleat107=(1.-smoothstep(.0006,.0033,crease107))*detail*grasp.y*(1.-grasp.z);
		float crown109=1.-smoothstep(.002,.019,abs(u107-.316));
		float burnish109=crown109*smoothstep(.0,.009,p.x*grasp.x)*detail*grasp.y*(1.-grasp.z);
		base *= 1.0 - 0.44 * leather_contact88 - .112*pleat107 + .07*burnish109;
		float sheen = 0.065 * nap * detail + 0.041 * sin(245.0 * p.y + p.z * 41.0);
		finish = 0.64 + sheen - 0.15 * patrol_wetness;
		SPECULAR = 0.30;
	}
	float close89=footprint89(VERTEX);
	vec2 incoming102=vec2(1.,0.);
	vec3 transport89=vec3(0.,0.,.012);
	if (fabric == 1.0) {
		float exposed89=grooming.x>.0 ? 1.-smoothstep(-3.,.0,hairline(p*1000.)) : 1.;
		if(COLOR.b>.204 && COLOR.b<.32){
			float response102=SPECULAR;
			incoming102=face_light102(p.xy*1000.,COLOR.b,smoothstep(.044,.086,-p.z),
				complexion87.x,close89*exposed89,eyes.z,finish,response102);
			SPECULAR=response102;
		}
		transport89=face_transport89(p.xy*1000.,COLOR.b,smoothstep(.044,.086,-p.z),complexion87.x,close89*exposed89);
	}
	if (fabric == 7.0 && COLOR.g < .78 && abs(UV2.y) > .5) {
		// Bare crossed hands in the interview only. Preserve the grade of
		// the uniform, and the per-vertex shading below the nails.
		vec3 response91=vec3(1.);
		float nail91=stage_hand91(UV,UV2,VERTEX,NORMAL,response91,finish);
		base*=dot(response91,vec3(.27,.61,.12));
		SPECULAR=.21;
		transport89=hand_transport89(smoothstep(1.89,2.77,UV2.x),nail91,.13,close89);
	}
	base*=1.-.153*occlusion108;
	AO=incoming102.x*visibility103(cover103,VERTEX)*(1.-.53*occlusion108);
	AO_LIGHT_AFFECT=.32+.27*smoothstep(.0,.32,cover103);
	BACKLIGHT=vec3(.044)*incoming102.y;
	SSS_STRENGTH=transport89.x;
	SSS_TRANSMITTANCE_COLOR=vec4(.38,.38,.38,transport89.y);
	SSS_TRANSMITTANCE_DEPTH=transport89.z;
	ALBEDO = base;
	ROUGHNESS = finish;
}
