// Calibrated to the undeformed portrait in mm. Sample only skin. The
// curved corneas, tear ducts, pupils and aperture remain independent.
uniform sampler2D cast_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 cast_eyes = vec4(0.);
uniform vec4 cast_lips = vec4(0.);
#include "res://src/rendering/shaders/likeness94.gdshaderinc"
#include "res://src/rendering/shaders/face_chart95.gdshaderinc"
#include "res://src/rendering/shaders/facial84.gdshaderinc"
#include "res://src/rendering/shaders/contour92.gdshaderinc"

#include "res://src/rendering/shaders/dermis87.gdshaderinc"

// Shadow of the upper lip and underside of the nose, brow shelf, eyelid
// folds and the rolling cheek. Width changes with compression and opening.
float contact88(vec2 p,float seam,float voice,float blink,float width) {
	float x=abs(p.x), y=p.y;
	float mouth=1.-smoothstep(17.,31.,x);
	float pressure=mouth84.x+.48*follow88.x;
	float smile=max(.0,action84.x);
	float stress=action84.y;
	float aperture=voice*(1.-mouth84.x);
	float occlusion=(.27+.11*pressure)*mouth*roll88(seam,.75+.32*pressure+.34*width);
	occlusion+=mouth*(.134+.18*max(.0,mouth84.y)+.07*pressure)*roll88(seam+9.4+1.37*aperture,2.4);
	float orbit=x-41.;
	float lid=roll88(orbit,16.)*roll88(y-35.3+.012*orbit*orbit,4.35);
	// The tarsal crease disappears as the upper lid unfolds. Use the
	// undeformed coordinates so the contact shadow follows the tissue.
	float arch93=max(0.,1.-orbit*orbit/275.);
	float fold93=roll88(y-30.2-6.22*arch93,1.05+.43*width)*arch93;
	float under93=roll88(y-16.5-.015*orbit*orbit,2.4+.22*width);
	float shelf93=under93*roll88(orbit,15.)*(.041+.078*complexion87.x);
	occlusion+=lid*(.177+.088*stress-.095*blink)+fold93*(.11+.073*stress)*(1.-blink)+shelf93;
	float ridge=roll88(x-12.,5.73)*roll88(y+17.6,2.72);
	occlusion+=.28*ridge+.15*roll88(x,12.)*roll88(y+20.,4.7);
	float crease=x-17.+.51*(y+15.)+3.1*smile;
	occlusion+=(.08+.22*smile+.091*stress)*roll88(crease,2.4)*roll88(y+27.,15.);
	occlusion+=.21*groom88.y*roll88(y+32.1+.009*x*x,5.7)*(1.-smoothstep(29.,37.,x));
	return clamp(1.-occlusion*(1.-.73*smoothstep(1.2,4.2,width)),.43,1.);
}

// Short hair is sampled on the original skin. A finite, tapered fibre
// inside each jittered follicle cell fades into a continuous beard tone.
vec3 nap88(vec3 skin,vec2 p,float seam,float width) {
	if(groom88.x<.01 || p.y>9. || p.y< -101.) return skin;
	float x=abs(p.x);
	float jaw=smoothstep(7.,38.,-p.y+max(0.,x-45.)*.78)*smoothstep(-96.,-75.,p.y);
	float lip=1.-vermilion93(p,seam,width).x;
	float upper=smoothstep(2.,11.,x)*roll88(p.y+28.+x*x*.008,6.6);
	float chin=smoothstep(45.,63.,-p.y);
	float coverage=max(.95*upper,.3+.44*chin+.36*smoothstep(26.,49.,x));
	float amount=jaw*lip*coverage*groom88.x;
	amount*=1.-.83*roll88(x,21.)*roll88(p.y+15.,8.);
	if(amount<.005) return skin;
	vec3 tint=skin*mix(vec3(1.),vec3(.75,.789,.822),amount);
	// A soft underlayer under the free strands keeps light skin from
	// showing between the roots, particularly when a lock is subpixel.
	if(groom88.y>.55 && p.y> -55. && p.y< -14. && x<43.) {
		float along=p.y+28.6+.0088*x*x;
		float fringe=variation87(vec2(x+.48*along,along*.21)+complexion87.y)*2.1;
		float bed=1.-smoothstep(2.1,7.6+width,abs(along+.58*fringe));
		bed*=smoothstep(.0,4.7,x)*(1.-smoothstep(26.,38.,x))*smoothstep(1.7,6.,seam);
		vec3 roots=mix(vec3(.051,.031,.023),vec3(.132,.109,.089),groom88.z);
		tint=mix(tint,roots*(1.+.21*fringe),.91*bed);
	}
	float close=1.-smoothstep(.21,.89,width);
	if(close<.005) return tint;
	vec2 pos=p*vec2(.887,.717)+complexion87.y*7.31;
	vec2 box=floor(pos);
	float q=seed87(box);
	float r=seed87(box+vec2(2.6,.37));
	vec2 local=fract(pos)-vec2(.33+.34*q,.34+.32*r);
	float fan=sign(p.x)*(.13+.21*upper+.36*chin-.48*smoothstep(32.,55.,x));
	vec2 axis=normalize(vec2(fan+.49*(q-.5),-1.));
	float length88=.129+.226*r;
	float u=clamp(dot(local,axis)/length88,-1.,1.);
	float dist=length(local-axis*length88*u);
	float shaft=1.-smoothstep(.014,.093+.25*width,dist+.027*u);
	float silver=step(1.-.54*groom88.z,seed87(box+vec2(.31,16.9)));
	vec3 hair=mix(vec3(.026,.015,.013),vec3(.289,.246,.197),silver);
	return mix(tint,hair,clamp(amount*close*shaft*(.43+.58*q),0.,.86));
}

vec3 filaments88(vec3 base,vec2 p,float zone,float width){
	bool brow=zone<.531;
	float shade=clamp((zone-(brow?.510:.534))/.018,.0,1.);
	float grey=smoothstep(.79-.78*groom88.z,.93,shade);
	vec3 strand=mix(vec3(.076,.047,.034)*(.84+1.28*shade),vec3(.339,.293,.255),grey);
	vec3 avg=mix(vec3(.051,.031,.023),vec3(.205,.182,.164),groom88.z);
	if(brow){
		strand=mix(strand,vec3(.127,.081,.049),1.-groom88.w);
		avg=mix(avg,vec3(.122,.073,.042),1.-groom88.w);
	}
	float variation=.5+.5*sin(p.x*3.13+p.y*1.72+3.46*shade);
	strand*=.96+.34*variation;
	return mix(strand,avg,smoothstep(.32,1.33,width));
}

vec3 living_skin(vec3 base, vec2 mm, float front, float zone, float seam, float voice, float blink) {
	if(zone<.177) return oral_colour89(mm,zone,voice);
	if (front < .001 || zone > .6) return base;
	if (zone>.56) return mix(vec3(.021,.012,.008),base,.12);
	float pixels87=length(fwidth(mm));
	if(zone>.505) return filaments88(base,mm,zone,pixels87);
	if (cast_eyes.z<1.) return inner_roll94(mix(base,flush87(base,mm,seam,pixels87,zone,blink),front),mm,zone,voice);
	float x=abs(mm.x);
	float y=mm.y;
	float mouth=1.-smoothstep(20.,46.,x);
	float perioral=mouth*(1.-smoothstep(6.,25.,abs(seam)));
	float bridge=(1.-smoothstep(12.,35.,x))*(1.-smoothstep(7.,28.,abs(y+12.)));
	float arch=1.-smoothstep(9.,24.,abs(x-41.));
	float lash=y-26.4;
	float eyelids=(1.-smoothstep(14.,21.,abs(x-41.)))*(1.-smoothstep(5.,15.,abs(lash)));
	// Skip the photographed eye even at the extremes of lid travel. A
	// closed lid uses skin from above the lashes, never a painted pupil.
	float side93=lash<0.?-1.:1.;
	float sample_y=mix(y,26.4+side93*(7.8+.49*abs(lash)),eyelids);
	float sx=cast_eyes.z/42.+.26*smoothstep(42.,85.,x);
	sx=mix(sx,cast_lips.z/29.,perioral);
	sx=mix(sx,1.79,bridge);
	float py=cast_eyes.y+(26.4-sample_y)*(cast_eyes.w-cast_eyes.y)/42.;
	if (sample_y>26.4) py=cast_eyes.y-(sample_y-26.4)*1.94;
	if (y < -15.6) {
		float low=mix(y+42.,seam,perioral);
		py=cast_lips.x-low*(low>0.?(cast_lips.x-cast_eyes.w)/26.4:(cast_lips.y-cast_lips.x)/46.);
	}
	vec2 cell=vec2(mod(cast_lips.w,3.),floor(cast_lips.w/3.))*418.;
	vec2 at=clamp(vec2(cast_eyes.x-mm.x*sx,py)-cell,vec2(12.),vec2(406.));
	// Avoid thin dark borders leaking from neighbouring portraits at a distance.
	float level93=clamp(log2(max(.01,1.5*length(fwidth(mm)))),0.,3.8);
	vec3 tint=textureLod(cast_atlas,(cell+at)/1254.,level93).rgb;
	// At either canthus, interpolate clean samples taken from both sides
	// of the photographed eye. A single sign-based offset would leave a
	// horizontal step in colour at the midline, especially on closed lids.
	float cross93=.5*(1.-smoothstep(.0,4.23,abs(lash)))*step(.0001,eyelids);
	vec2 other93=at;
	if(cross93>.001) {
		float offset93=mix(-lash,side93*(7.8+.49*abs(lash)),eyelids);
		float source93=cast_eyes.y+offset93*(offset93<0.?1.94:(cast_eyes.w-cast_eyes.y)/42.);
		other93.y=clamp(source93-cell.y,12.,406.);
		tint=mix(tint,textureLod(cast_atlas,(cell+other93)/1254.,level93).rgb,cross93);
	}
	float blend=front*smoothstep(-96.,-73.,y)*(1.-smoothstep(78.,96.,y));
	blend*=1.-smoothstep(63.,90.,x);
	float brow=smoothstep(32.,38.,y)*(1.-smoothstep(49.,59.,y))*(1.-smoothstep(23.,31.,abs(x-41.)));
	blend*=1.-smoothstep(.325,.49,zone)*(1.-brow);
	// A second, very small scale of skin grain breaks the too smooth
	// highlights over the bridge of the nose. Tone stays in linear light.
	float noise=variation87(mm*1.41);
	float near_detail=1.-smoothstep(.32,1.6,length(fwidth(mm)));
	tint*=vec3(1.045,.978,.862)*(.995+.057*noise*near_detail);
	// The bridge and forehead retain directional detail without baking
	// the atlas' original studio light onto a moving face.
	vec3 soft87=textureLod(cast_atlas,(cell+at)/1254.,2.65).rgb;
	if(cross93>.001) soft87=mix(soft87,textureLod(cast_atlas,(cell+other93)/1254.,2.65).rgb,cross93);
	vec3 fine87=clamp(tint-soft87*vec3(1.045,.978,.862),vec3(-.097),vec3(.097));
	tint+=fine87*(.34*near_detail)*(1.-eyelids);
	tint=pigment95(tint,soft87*vec3(1.045,.978,.862),mm,seam,pixels87,zone);
	tint=flush87(tint,mm,seam,pixels87,zone,blink);
	float ridge87=smoothstep(.35,.47,zone)*brow;
	// A soft bed for the sparse individual brow fibres, including LODs
	// where the narrowest filaments no longer resolve.
	float root93=(x-17.)/51.;
	float flow93=y-46.+21.95*(root93-.45)*(root93-.45);
	float bed93=roll88(flow93,2.1+1.1*(1.-root93));
	float fibre93=variation87(vec2(x*.48,flow93*1.72)+complexion87.y);
	tint*=1.-ridge87*(.046+.136*bed93)*(.68+.32*groom88.w+.22*fibre93);
	float upper87=smoothstep(26.,31.,y);
	tint*=1.-eyelids*upper87*.045;
	tint*=1.-.085*eyelids*(1.-upper87)*smoothstep(9.,17.,abs(x-41.));
	tint*=1.-eyelids*(.044+.087*(1.-blink));
	float slit=1.-smoothstep(.46,1.55,abs(seam));
	float width=1.-smoothstep(14.,29.,x);
	float parted=slit*width*smoothstep(.04,.31,voice)*(1.-mouth84.x);
	tint=mix(tint,vec3(.068,.015,.012),parted);
	tint=tissue84(tint,mm);
	if(face_layout95.x<1.) tint=cheek_colour94(tint,mm,pixels87);
	tint=lip_tone93(tint,soft87*vec3(1.045,.978,.862),mm,seam,pixels87,zone);
	if(zone>.186){
		tint=nap88(tint,mm,seam,pixels87);
		tint*=contact88(mm,seam,voice,blink,pixels87);
	}
	return inner_roll94(mix(base,tint,blend*mix(.86,1.,brow)),mm,zone,voice);
}

#include "res://src/rendering/shaders/scatter89.gdshaderinc"
#include "res://src/rendering/shaders/head_maps91.gdshaderinc"
