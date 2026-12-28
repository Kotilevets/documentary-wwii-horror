extends RefCounted
## Keep a single skinned surface, the same bind poses and the same material
## as the coat. Each portrait is carved once. No MeshInstances per feature.
const Figure := preload("res://src/rendering/figure_mesh.gd")
const Portrait := preload("res://src/rendering/portrait.gd")
static var _heads: Dictionary = {}

# Rest-space UV is in millimetres. Alpha below .65 tags the face and
# interpolates the front mask. Green identifies skin, hair and the cornea.
# Blue stores globe travel on eyes and signed rest depth elsewhere.
const MOTION := """
#include "res://src/rendering/shaders/skin83.gdshaderinc"
#include "res://src/rendering/shaders/drape85.gdshaderinc"
#include "res://src/rendering/shaders/sleeve104.gdshaderinc"
#include "res://src/rendering/shaders/arms105.gdshaderinc"
uniform vec4 lower_l105=vec4(0.);
uniform vec4 lower_r105=vec4(0.);
uniform vec4 palm_l105=vec4(0.);
uniform vec4 palm_r105=vec4(0.);
uniform vec4 cap_l104=vec4(0.);
uniform vec4 cap_r104=vec4(0.);
#include "res://src/rendering/shaders/body103.gdshaderinc"
#include "res://src/rendering/shaders/scapula103.gdshaderinc"
uniform vec3 ribs103=vec3(0.,0.,1.);
#include "res://src/rendering/shaders/street_hands91.gdshaderinc"
uniform vec4 gaze = vec4(0.);
uniform float speech = 0.;
uniform vec2 articulation = vec2(0.);
uniform vec3 head_up = vec3(0.,1.,0.);
uniform vec3 head_right = vec3(1.,0.,0.);
#include "res://src/rendering/shaders/digits105.gdshaderinc"
#include "res://src/rendering/shaders/finger_contact107.gdshaderinc"
#include "res://src/rendering/shaders/street_sweep108.gdshaderinc"
#include "res://src/rendering/shaders/street_touch109.gdshaderinc"
uniform vec3 curl_left = vec3(0.);
uniform vec3 curl_right = vec3(0.);
uniform vec3 spread_l87 = vec3(0.);
uniform vec3 spread_r87 = vec3(0.);
uniform vec3 open_l87 = vec3(0.);
uniform vec3 open_r87 = vec3(0.);
uniform vec3 braid_tip84 = vec3(0.);
#define STREET102
#include "res://src/rendering/shaders/locks85.gdshaderinc"
uniform vec3 left_mid85 = vec3(0.);
uniform vec3 right_mid85 = vec3(0.);
uniform vec3 right_tip85 = vec3(0.);
uniform vec3 lock85 = vec3(0.);
#include "res://src/rendering/shaders/contact103.gdshaderinc"
varying float cover103;
void vertex(){
	palm91=CUSTOM0;
	seat106=vec4(.0);
	touch107=vec2(.0);
	occlusion108=.0;
	bool bound108=(CUSTOM0.w<-.5 && UV2.x==.015625) || (CUSTOM0.w>.5 && CUSTOM0.z<-.15);
	blend108=bound108?1.:.0;
	if(CUSTOM0.w<-.5 && COLOR.a>.65 && COLOR.a<.68){
		// Fingers have their own hinge solve. A wrist strip carries the
		// continuation of the vessels, without adding mass at the seam.
		float side106=sign(abs(UV.y)>3.5?UV.y:UV.x);
		float load106=side106<.0?lower_l105.w:lower_r105.w;
		float free106=clamp((abs(UV.x)-.4)*2.,.00001,1.);
		vec3 drive106=vec3(.85*load106,load106,load106);
		if(abs(UV.x)>1.5 || abs(abs(UV.y)-4.)<.1) {
			vec3 curl106=side106<.0?curl_left:curl_right;
			drive106=vec3(.82,.98,.0)*clamp(.19+curl106.x/.018,.0,1.);
		}
		if(abs(UV.x)<.35)drive106=vec3(.0);
		seat106=vec4(drive106,free106*side106);
		float seat_height106=palm_mm106(CUSTOM0.xz*vec2(36.,104.),CUSTOM0.y,drive106,
			hand_seed91+.47*side106,complexion87.x,free106);
		if(!bound108)VERTEX+=NORMAL*(.001*seat_height106);
	}
	drape85(VERTEX,NORMAL,UV2,head_right,head_up);
	bool capS=UV2.x==0. && UV2.y< -2.;
	if(COLOR.a>.68 && (capS || UV2.x==4. || UV2.x==5.)){
		bool leftS=capS?UV2.y> -3.75:UV2.x==4.;
		vec3 topS=leftS?shoulder_l86:shoulder_r86;
		vec3 axisS=(leftS?left_elbow85:right_elbow85)-topS;
		if(dot(axisS,axisS)>.001){
			if(capS){
				vec3 baseS=waist85+grain85*(scale86*vec3(leftS?-.171:.171,.454,0.));
				cap104(VERTEX,NORMAL,topS,baseS,leftS?cap_l104:cap_r104,fract(-UV2.y));
				armhole104(VERTEX,NORMAL,topS,normalize(axisS),ribs103.z);
			}
			vec4 foreS=leftS?lower_l105:lower_r105;
			vec4 handS=leftS?palm_l105:palm_r105;
			float spanS=length(foreS.xyz);
			if(spanS>.05){
				vec3 upS=normalize(axisS);
				vec3 lowS=foreS.xyz/spanS;
				vec3 elbowS=topS+axisS;
				float bendS=clamp(.5-.5*dot(upS,lowS),0.,1.);
				float loadS=foreS.w;
				if(capS || UV2.y<.5){
					section105(VERTEX,NORMAL,topS,upS,lowS,length(axisS),
							.78*bendS+.35*loadS,.0,false);
				}else{
					section105(VERTEX,NORMAL,elbowS,lowS,-upS,spanS,
							.34*bendS+.77*loadS,handS.w,true);
					cuff105(VERTEX,NORMAL,elbowS,lowS,spanS,handS.xyz,loadS);
				}
				if(!capS && UV2.y>.001 && UV2.y<.999)
					elbow106(VERTEX,NORMAL,elbowS,upS,lowS,bendS,
							.062*clamp(ribs103.z,.78,1.14),loadS,leftS?-1.:1.);
			}
		}
	}
	if(COLOR.a>.68 && dot(grain85[0],grain85[0])>.5 &&
			((UV2.x==0. && UV2.y>2.) || floor(UV2.x+.5)==3.)){
		vec3 chest_p103=transpose(grain85)*(VERTEX-waist85);
		vec3 chest_n103=transpose(grain85)*NORMAL;
		chest103(chest_p103,chest_n103,ribs103.xy);
		vec3 armS=chest_p103.x<.0?left_elbow85-shoulder_l86:right_elbow85-shoulder_r86;
		armS=transpose(grain85)*armS;
		blade103(chest_p103,chest_n103,vec3(.0,.454,.0),.186*ribs103.z,
			-1.,-armS.z/.26,(armS.y+.29)/.28);
		if(UV2.x==0. && dot(armS,armS)>.001)
			pull104(chest_p103,chest_n103,.186*clamp(ribs103.z,.72,1.18),vec2(-armS.z/.26,(armS.y+.29)/.28));
		VERTEX=waist85+grain85*chest_p103;
		NORMAL=grain85*chest_n103;
		if(UV2.x==0. && dot(armS,armS)>.001)
			armhole104(VERTEX,NORMAL,chest_p103.x<.0?shoulder_l86:shoulder_r86,grain85*normalize(armS),ribs103.z);
	}
	if (COLOR.a < .65) {
		// Exact travel, including depth, is carried independently of the
		// eight-bit colour. Both sides of the eyelid seam use the same pose.
		bool globe87=COLOR.g>.64;
		vec2 rest87=globe87?UV+vec2(sign(COLOR.r-.5)*40.65,26.35):UV;
		float closed=closure100(gaze.z,target88(gaze.xy,gaze.z).y,0.);
		// In the eye zone CUSTOM0 stores rest Y and the common seam YZ
		// in millimetres. UV2 contains travel on the fitted face.
		bool lid100=CUSTOM0.z< -40.;
		if(lid100) rest87.y=mix(CUSTOM0.x,CUSTOM0.y,closed);
		float exposed=1.-smoothstep(.15,.6,COLOR.a);
		float x=abs(rest87.x);
		float line=rest87.y+42.+.035*rest87.x+.0025*x*x;
		float lip=(1.-smoothstep(13.,38.,x))*(1.-smoothstep(-2.,1.,line));
		float jaw=max(lip,1.-smoothstep(-91.,-61.,rest87.y));
		float brow=smoothstep(32.,43.,rest87.y)*(1.-smoothstep(49.,64.,rest87.y));
		float voice=clamp(speech,0.,1.)*(1.-.39*articulation.y)*(1.-mouth84.x);
		if(COLOR.g<.16){
			mat3 local90=mat3(head_right,head_up,cross(head_right,head_up));
			vec3 normal90=transpose(local90)*NORMAL;
			vec3 delta89=dental_pose89(vec3(rest87,UV2.y*1000.),COLOR.g,speech,excursion90,normal90);
			VERTEX+=local90*delta89;
			NORMAL=normalize(local90*normal90);
		}else{
			if(lid100 || (COLOR.g<=.58 && COLOR.b<.75)){
				mat3 frame92=mat3(head_right,head_up,cross(head_right,head_up));
				vec3 n92=transpose(frame92)*NORMAL;
				vec3 delta92=vec3(0.);
				float depth100=lid100?CUSTOM0.z-UV2.y*1000.*(1.-closed):(COLOR.b-.37)*(140./.37);
				contour92(delta92,n92,vec3(rest87,depth100),lid100?.25:COLOR.g);
				VERTEX+=frame92*delta92;
				NORMAL=normalize(frame92*n92);
			}
			float alarm=clamp(gaze.w,0.,1.);
			float inner=1.-smoothstep(18.,54.,x);
			float rise=brow*inner*(.0038*alarm+.0018*voice+.00057*gaze.y-.00093*gaze.z);
			vec2 travel100=glide100(UV2,closed);
			float mouth=(1.-smoothstep(6.,21.,abs(line)))*(1.-smoothstep(20.,39.,x));
			float roundness=2.2*voice*(1.-voice)+articulation.x*.84;
			float cheek=smoothstep(19.,48.,x)*(1.-smoothstep(48.,71.,x))*(1.-smoothstep(2.,33.,abs(rest87.y+8.)));
			float lift=.0019*mouth*smoothstep(-.4,2.,line)*voice-.0018*alarm*mouth*(1.-inner);
			float pull=-.000106*mouth*UV.x*roundness-.0015*alarm*sign(UV.x)*inner*brow;
			pull+=.000067*mouth*UV.x*articulation.y;
			lift+=.0018*mouth*articulation.y*(1.-smoothstep(-2.,.0,line));
			float push=.0021*jaw*voice-.0029*roundness*mouth-.0013*cheek*voice;
			VERTEX+=head_up*(travel100.x+exposed*(rise+lift-.0116*voice*jaw+cheek*.0016*voice));
			VERTEX+=exposed*head_right*pull+cross(head_right,head_up)*(exposed*push+travel100.y);
			vec3 delta84=muscles84(rest87,voice,closed,alarm)*exposed;
			VERTEX+=head_right*delta84.x+head_up*delta84.y+cross(head_right,head_up)*delta84.z;
			if(globe87) UV.y+=(CUSTOM0.y-CUSTOM0.x)*closed;
			else if(UV.y < -72.) throat103(VERTEX,NORMAL,vec3(UV,(COLOR.b-.37)*(140./.37)),
				mat3(head_right,head_up,cross(head_right,head_up)),vec3(voice,max(alarm,action84.y),complexion87.x));
		}
	} else if(COLOR.a>.65 && abs(UV.y)>=6. && abs(UV.y)<6.09 && UV2==vec2(0.)){
		// Seat the buried end of the wrist inside the grasp, even when
		// the forearm approaches the book obliquely from the outside.
		bool left105=UV.y<.0;
		float dist105=abs(UV.y)-6.;
		mat4 grip105=left105?ray_l105:ray_r105;
		vec3 arm105=left105?lower_l105.xyz:lower_r105.xyz;
		vec3 elbow105=left105?left_elbow85:right_elbow85;
		if(dot(arm105,arm105)>.01){
			vec3 centre=elbow105+arm105*((.227+dist105)/.31);
			vec3 inside=grip105[3].xyz-grip105[1].xyz*.019;
			float k=smoothstep(.011,.072,dist105);
			VERTEX+=k*(inside-centre);
			vec3 back=normalize(grip105[2].xyz);
			vec3 mid=mix(centre,inside,k);
			vec3 r=VERTEX-mid;
			float z=dot(r,back);
			VERTEX-=back*sign(z)*max(.0,abs(z)-.012)*smoothstep(.007,.041,dist105);
			vec3 local105=VERTEX-grip105[3].xyz;
			float bury=smoothstep(-.059,-.036,dot(local105,grip105[1].xyz));
			VERTEX-=back*max(.0,dot(local105,back)-.008)*bury;
			vec3 dir=normalize(mix(normalize(arm105),grip105[1].xyz,.44*k));
			NORMAL=normalize(NORMAL-.6*k*dir*dot(dir,NORMAL));
		}
		UV.y=dist105;
	} else if(COLOR.a>.65 && COLOR.a<.68 && abs(UV.y)>8.) {
		// Palm-local opening. A firm contact returns to the solved shape.
		float pad87=abs(UV.y)-9.;
		vec3 release88=UV.y<0.?open_l87:open_r87;
		// The index releases first, the thumb retains opposition. The
		// difference vanishes at both ends of a handoff.
		float phase105=clamp(length(release88)/.02433,0.,1.);
		float delay105=(2.6-CUSTOM0.w)*.22*(1.-phase105);
		if(CUSTOM0.w>.5) VERTEX+=(release88*pad87+(UV.y<0.?spread_l87:spread_r87)*UV.x)*(1.+delay105);
		// Silver street scenes use G for occlusion and B for recovery
		// along the skinned pad normal. Never drive this with frame time.
		float open88=length(release88);
		float unload88=smoothstep(.001,.018,open88);
		if(!bound108)VERTEX+=NORMAL*((COLOR.b*255.-128.)/44000.)*unload88;
		COLOR.r*=1.-COLOR.g*(1.-smoothstep(.001,.013,open88));
		COLOR.gb=COLOR.rr;
		UV.y=pad87*.066;
	} else if(abs(CUSTOM0.w)>.5 && abs(UV.y)==5.){
		occlusion108=clasp_skin109(VERTEX,NORMAL,UV.y<.0?ray_l105:ray_r105,sign(UV.y));
	} else if(abs(CUSTOM0.w)>.5 && abs(UV.y)==7.){
		occlusion108=hush109(VERTEX,NORMAL,-cross(head_right,head_up),head_up,speech,false);
	} else if(COLOR.a>.65 && COLOR.a<.68 && (abs(UV.x)>1.5 || abs(UV.y)>3.5)) {
		float tag105=abs(UV.y)>3.5?UV.y:UV.x;
		fingers105(VERTEX,NORMAL,bound108?vec4(.0):CUSTOM0,tag105,tag105<0.?curl_left:curl_right);
	} else if(COLOR.a>.881 && COLOR.a<.932){
		if(UV.y>.99){
			bool right85=UV.y>1.49;
			UV.y-=right85?1.5:1.;
			VERTEX+=plait85(UV.y,right85?right_mid85:left_mid85,right85?right_tip85:braid_tip84);
		}else{
			VERTEX+=strand102(UV2,COLOR.a,lock85);
		}
	} else if(COLOR.a>.98 && UV.y>3.9 && UV.y<5.2){
		bool right85=UV.y>4.5;
		UV.y-=right85?5.:4.;
		VERTEX+=right85?right_tip85:braid_tip84;
	}
	if(!bound108 && CUSTOM0.w>.5 && COLOR.a>.65 && COLOR.a<.68 && abs(UV2.x)>.02){
		float side107=sign(UV2.x);
		int form107=int(abs(UV2.x)*32.+.5)-1;
		bool left107=side107<.0;
		bool active107=form107==5 || form107==7;
		vec4 fore107=left107?lower_l105:lower_r105;
		float force107=clamp(fore107.w,.0,1.);
		float relax107=active107?smoothstep(.001,.023,length(left107?open_l87:open_r87)):.0;
		float bend107=clamp(.17+.85*force107-.16*relax107,.0,1.);
		float load107=active107?(1.-relax107)*(.55+.45*force107):force107;
		touch107=vec2(fingertip107(VERTEX,NORMAL,CUSTOM0,load107,UV2.y,bend107),bend107);
		// A planted grip must not leave the book to avoid the wearer's
		// cuff. Fade free-hand clearance out as both hands take weight.
		if(form107==0 || form107==4 || form107==8 || active107){
			vec3 free107=VERTEX;
			float width107=clamp(ribs103.z,.78,1.12);
			float cloth107=coat107(free107,grain85,waist85,scale86,width107);
			cloth107=max(cloth107,seam107(free107,left_elbow85,lower_l105.xyz,width107));
			cloth107=max(cloth107,seam107(free107,right_elbow85,lower_r105.xyz,width107));
			float move107=smoothstep(-.1,.62,CUSTOM0.z)*(active107?relax107:1.);
			VERTEX=mix(VERTEX,free107,move107);
			touch107.x=max(touch107.x,cloth107*move107);
		}
		if(form107==0 || form107==4 || active107){
			occlusion108=sweep108(VERTEX,NORMAL,CUSTOM0,left107);
		}
		if(active107){
			if(form107==5)occlusion108=max(occlusion108,exchange109(VERTEX,NORMAL,CUSTOM0.z));
			float fit107=shell107(VERTEX,left107?object_l107:object_r107,form107==5,side107);
			touch107.x=max(touch107.x,fit107);
		}
	}
	cover103=.0;
	if(COLOR.a<.65 && UV.y< -72. && COLOR.g>.20 && COLOR.g<.32){
		cover103=neck_contact103(VERTEX,collar_frame97,false);
		// The separate high neckband on the walkers rises 6–7 cm
		// above the buried binding. Follow its top in the chest frame.
		vec3 qS=transpose(grain85)*(VERTEX-waist85)-vec3(.0,.552,-.009);
		qS.x/=max(.72,ribs103.z);
		float bandS=length(vec2(length(qS.xz)-.061,qS.y));
		cover103=max(cover103,.41*(1.-smoothstep(.004,.046,bandS)));
	}else if(COLOR.a>.68 && UV2.x>=4. && UV2.x<=5. && UV2.y>.98){
		float cuffS=length(VERTEX-(UV2.x<4.5?left_elbow85:right_elbow85));
		cover103=.23*(1.-smoothstep(.006,.032,abs(cuffS-.224)));
	}else if(COLOR.a>.68 && dot(grain85[0],grain85[0])>.5 && UV2.x==0. && abs(UV2.y)>2.){
		vec3 pos103=transpose(grain85)*(VERTEX-waist85);
		vec3 norm103=transpose(grain85)*NORMAL;
		float width103=clamp(ribs103.z,.72,1.22);
		float side103=sign(pos103.x);
		if(UV2.y>2.){
			float edge103=facing103(pos103,norm103,vec3(0.,.492,-.006),.062*width103,-1.);
			vec3 top103=side103<.0?shoulder_l86:shoulder_r86;
			vec3 end103=side103<.0?left_elbow85:right_elbow85;
			float arm103=capsule103(VERTEX,NORMAL,top103,end103,.077*width103);
			cover103=max(edge103,arm103);
		}else{
			vec3 root103=vec3(.059*side103*width103,.391,.0);
			cover103=.76*capsule103(pos103,norm103,root103,root103-vec3(0.,.211,.0),.108*width103);
		}
	}
	if(COLOR.a<.65 && COLOR.g>.18 && COLOR.g<.39 && UV.y< -20. && UV.y> -82. && abs(UV.x)<42.){
		cover103=max(cover103,hush109(VERTEX,NORMAL,-cross(head_right,head_up),head_up,speech,true));
	}else if(COLOR.a>.68 && (UV2.x==4. || UV2.x==5. || (UV2.x==.0 && UV2.y>2.) || floor(UV2.x+.5)==3.)){
		if(UV2.x!=4.)cover103=max(cover103,weave109(VERTEX,NORMAL,true));
		if(UV2.x!=5.)cover103=max(cover103,weave109(VERTEX,NORMAL,false));
	}
}
vec3 portrait_skin(vec3 colour,vec4 paint,vec2 uv) {
	float line=uv.y+42.+.035*uv.x+.0025*uv.x*uv.x;
	return living_skin(colour,uv,1.-smoothstep(.2,.6,paint.a),paint.g,line,speech,gaze.z);
}
float portrait(vec4 paint,vec2 uv) {
	float exposed=1.-smoothstep(.15,.6,paint.a);
	if(paint.g>.64) {
		vec2 eye=uv-gaze.xy;
		float r=length(eye);
		// Dark limbus, fine radial striations and the upper lid's cast shadow.
		float striae=.91+.115*sin(atan(eye.y,eye.x+.0001)*29.+.61*r);
		float tint=.013+.103*striae*smoothstep(2.38,3.34,r)*(1.-smoothstep(5.23,6.,r));
		float glint=1.-smoothstep(.29,1.72,length(eye-vec2(2.,1.52)));
		float white=.37-.211*smoothstep(5.,16.,abs(uv.x));
		float ball=mix(tint,white,smoothstep(6.,6.73,r));
		ball*=1.-.52*smoothstep(1.67,6.,uv.y);
		return mix(ball+.48*glint,.046,smoothstep(.48,.92,gaze.z));
	}
	if(paint.g>.39) return paint.r;
	float x=abs(uv.x);
	float line=uv.y+42.+.035*uv.x+.0025*x*x;
	float open=(1.-smoothstep(14.,31.,x))*(1.-smoothstep(.66,1.84,abs(line)));
	float warm=smoothstep(24.,48.,x)*(1.-smoothstep(9.,26.,abs(uv.y+2.)));
	float socket=1.-smoothstep(4.,22.,length(vec2((x-42.)*.75,uv.y-24.)));
	float nares=1.-smoothstep(1.1,4.2,length(vec2((x-11.4)*.79,(uv.y+15.2)*1.57)));
	float eyelid=abs(uv.y-34.+.019*(x-41.)*(x-41.));
	float lash=(1.-smoothstep(.42,1.98,eyelid))*(1.-smoothstep(11.,18.,abs(x-41.)));
	float tint=paint.r*(1.-exposed*(.085*warm+.22*socket+.35*nares+.24*lash));
	return mix(tint,.021,exposed*open*(.54+.45*smoothstep(0.,.21,speech)));
}
vec2 local87(vec3 to_view87) {
	return vec2(dot(to_view87,head_right),dot(to_view87,head_up));
}
float silver_portrait(vec4 paint, vec2 uv, vec3 to_view87) {
	if(paint.g>.64) {
		vec3 eye87=living_eye(paint.rgb,uv,gaze.xy,gaze.z,sign(paint.r-.5),local87(to_view87),paint.g);
		return dot(eye87,vec3(.27,.61,.12));
	}
	float value=portrait(paint,uv);
	return dot(portrait_skin(vec3(value),paint,uv),vec3(.27,.61,.12));
}
"""


# Local artistic proportions, independent of shared adult/child topology.
# The two generic village roles carry their age in the costume profile.
static func _growth100(style: int, identity: String, tag: String) -> float:
	match tag:
		"Сашка": return .21
		"Митя": return .74
		"Вера": return .59
		"Дуня": return .42
		"Нюра": return .36
		"Девочка": return .12
	if identity.is_empty(): return .86 if style==0 else .19
	return .67 if identity=="boy" else .48


static func _child100(p: Vector3, form: Vector4, growth: float) -> Vector3:
	var x := absf(p.x)
	var y := p.y
	var facial := smoothstep(.038,.088,-p.z)
	var jaw := 1.-smoothstep(-.094,-.022,y)
	# Fill out the plane below the cheek instead of pushing the high
	# point farther out. Return to the unmodified shape at the neck.
	var side := smoothstep(.026,.057,x)
	var pad := exp(-pow(absf(y+.031)/.026,2.))*side*smoothstep(-.02,.051,-p.z)
	var arch := exp(-pow(absf(y+.002)/.021,2.))*side*facial
	var width := .91-(.062-.018*growth)*jaw+(.026-.007*growth)*pad+.001*arch
	var eye := y-.026
	var orbit := facial*(1.-smoothstep(.013,.047,absf(eye)))
	width *= form.x*lerpf(1.,form.z,orbit)
	# Limit the eyelid magnification and ease the transition to the
	# brow and upper cheek over the entire orbital rim.
	var height := y*.875-.012+.153*orbit*eye
	height += (.46-growth)*.003*smoothstep(-.105,-.077,y)*(1.-smoothstep(-.056,.027,y))
	var bridge := facial*(1.-smoothstep(.005,.024,x))*(1.-smoothstep(.005,.036,absf(y+.006)))
	var depth := p.z+.003*jaw+.00025*arch-(.00225-.00044*growth)*pad
	depth += bridge*(form.w+.0048-.002*growth)
	return Vector3(p.x*width,height*form.y,depth)


static func mount(batch: RefCounted, style: int, size: float, child: bool, shawl: bool, identity := "", detailed := false, tag := "") -> void:
	var whiskers := identity=="neighbour" and Portrait.identity(identity,tag) in [Portrait.Cast.NEIGHBOUR,Portrait.Cast.MILLER]
	var key := style+(5 if detailed else 0)+(10 if whiskers else 0)
	if not _heads.has(key):
		var carving := Portrait.Carving.new()
		_heads[key] = carving.build(Figure.SECTIONS.Head,style,not detailed,whiskers).surface_get_arrays(0)
	var data: Array = _heads[key]
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var tones: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var eye: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var travel: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
	var ids: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var first: int = batch.count
	# Width, vertical length, eye separation and projection of the nose.
	# Always deform skin and eyelids together, before skinning.
	var form := Vector4(1.,1.,1.,0.)
	match identity:
		"girl": form = Vector4(.977,.951,.954,.0016)
		"boy": form = Vector4(1.041,.962,.92,.0011)
		"mother": form = Vector4(.982,1.053,.935,-.0009)
		"teacher": form = Vector4(.946,1.029,.987,-.001)
		"grandma": form = Vector4(1.015,.973,.909,-.0048)
		"neighbour": form = Vector4(1.037,1.064,.881,-.002)
		"father": form = Vector4(1.024,.985,.942,.0007)
		"guard": form = Vector4(.977,1.029,.91,-.0015)
	var growth := _growth100(style,identity,tag) if child else .0
	# Reuse the XYZ of the existing RGBA_HALF hand chart on the face.
	# W stays zero so these vertices can never select a finger.
	var chart100: bool = batch.has_method("_clear_hand_chart91")
	var previous_lid := false
	for i in points.size():
		var p := points[i]
		var tone := tones[i]
		var front := smoothstep(.045,.087,-p.z)
		var luminance := .401 + (tone.r-tone.g)*(.241 if child or shawl else .29)
		var shape := p
		if child:
			shape = _child100(p,form,growth)
		else:
			var jaw := 1.-smoothstep(-.094,-.022,p.y)
			var lid := 1.-smoothstep(.005,.022,absf(p.y-.026))
			var cheek_y := p.y+travel[i].x
			var cheek := front*smoothstep(.018,.049,absf(p.x))*exp(-pow(absf(cheek_y+.006)/.031,2.))
			var taper := .092-.014*smoothstep(-.110,-.080,p.y) if shawl else .012
			shape.x *= .91-taper*jaw+.017*cheek
			shape.y = p.y*.949-.012
			shape.y += .134*lid*(p.y-.026)*front
			shape.z += .003*jaw-.0012*cheek
			if shawl:
				shape.z += .003*front*(1.-smoothstep(.006,.023,absf(p.x))) \
						*(1.-smoothstep(.005,.035,absf(p.y+.006)))
			var eyelid := front*(1.-smoothstep(.012,.036,absf(p.y-.026)))
			shape.x *= form.x*lerpf(1.,form.z,eyelid)
			shape.y *= form.y
			var nose := front*(1.-smoothstep(.003,.026,absf(p.x)))*(1.-smoothstep(.003,.028,absf(p.y+.006)))
			shape.z += nose*form.w
		if tone.b > .39 and tone.b < .65:
			luminance = .057 if style != 2 else .155 + .048*tone.r
		var uv := eye[i]*1000. if tone.b>.65 else Vector2(p.x,p.y)*1000.
		batch.lid_motion87 = Vector2.ZERO
		# Oral vertices have no lid travel. Preserve the original Z here
		# so the lower arch rotates rigidly about the jaw hinge.
		if tone.b<.16:
			batch.lid_motion87.y = p.z
		elif child and (travel[i]!=Vector2.ZERO or tone.b>.65):
			# The closure target is a point, not just a vertical offset.
			# UV2 transports Y and Z. All vertices on this meridian need
			# the same X, including the wet rim duplicated on the cornea.
			var target := p+Vector3(.0,travel[i].x,travel[i].y)
			var closed := _child100(target,form,growth)
			shape.x = closed.x
			batch.lid_motion87 = Vector2(closed.y-shape.y,closed.z-shape.z)*size
		elif travel[i]!=Vector2.ZERO:
			var closed := p.y+travel[i].x
			var arch := 1.-smoothstep(.005,.022,absf(closed-.026))
			var seam_y := closed*.949-.012
			seam_y += .134*arch*(closed-.026)*front
			batch.lid_motion87 = Vector2(seam_y*form.y-shape.y,travel[i].y)*size
		if tone.b>.65:
			luminance = .86 if p.x>.0 else .14
		# Disjoint charts have disjoint vertex ranges. Preserve UV2 for the
		# eyelid seam and dental hinge. The hand stream remains independent.
		var depth := .37+p.z*(.37/.14)
		if eye[i].x>.49:
			depth = .875+p.z*2.9
		elif tone.b>.64:
			depth = .50196+travel[i].x/.016
		var ink := Color(luminance,tone.b,depth,.6-.49*front)
		if chart100:
			var eyelid := tone.b>.64 or travel[i]!=Vector2.ZERO
			if eyelid:
				batch.surface.set_custom(0,Color(p.y*1000.,(p.y+travel[i].x)*1000.,(p.z+travel[i].y)*1000.,0.))
			elif previous_lid:
				batch.surface.set_custom(0,Color(0,0,0,0))
			previous_lid = eyelid
		batch.point(shape*size,normals[i],uv,ink)
	if chart100:
		batch.surface.set_custom(0,Color(0,0,0,0))
	batch.lid_motion87 = Vector2.ZERO
	for index in ids:
		batch.surface.add_index(first+index)
