// UV2 is a rest-space cloth tag, independent of printable UV.
// Untagged skin, carried objects and garment anchors have no displacement.
uniform vec3 weft85;
uniform vec3 hem85;
uniform vec3 tie85;
uniform vec3 waist85;
uniform mat3 grain85;
uniform vec3 left_elbow85;
uniform vec3 right_elbow85;
uniform vec3 left_knee85;
uniform vec3 right_knee85;
uniform vec4 left_arm85;
uniform vec4 right_arm85;
uniform vec4 left_leg85;
uniform vec4 right_leg85;

// Seven closed rings below the waist, then four for a shoulder wrap.
uniform vec3 field86[176];
uniform float rings86 = 0.;
uniform vec3 hip_l86;
uniform vec3 hip_r86;
uniform vec3 ankle_l86;
uniform vec3 ankle_r86;
uniform vec3 scale86 = vec3(1.);
uniform vec3 shoulder_l86;
uniform vec3 shoulder_r86;

// Last contact pass also projects the high resolution vertices between
// simulated samples. This preserves sharp folds clear of a rising knee.
void contact86(inout vec3 p86,inout vec3 normal86,vec3 a86,vec3 b86,float r86,vec3 out86) {
	vec3 axis86=b86-a86;
	float blend86=clamp(dot(p86-a86,axis86)/max(.000001,dot(axis86,axis86)),0.,1.);
	vec3 centre86=a86+blend86*axis86;
	vec3 ray86=p86-centre86;
	float h86=length(ray86);
	if(h86<r86) {
		vec3 away86=ray86/max(.000001,h86);
		if(dot(away86,out86)<-.15 || h86<.0001){
			vec3 axis_out86=out86-axis86*dot(out86,axis86)/max(.000001,dot(axis86,axis86));
			if(dot(axis_out86,axis_out86)>.01) away86=normalize(axis_out86);
		}
		p86=centre86+away86*r86;
		normal86=normalize(mix(normal86,away86,.56*smoothstep(0.,.014,r86-h86)));
	}
}

// Preserve the side of contact as the sleeve rises under a shoulder wrap.
// A nearest-surface projection alone can pull the top under the deltoid.
void shoulder86(inout vec3 p86,inout vec3 normal86,vec3 at86,vec3 elbow86,float weight86) {
	vec3 v86=transpose(grain85)*(p86-at86);
	vec3 axis86=transpose(grain85)*(elbow86-at86);
	float part86=clamp(dot(v86.xz,axis86.xz)/max(.00001,dot(axis86.xz,axis86.xz)),0.,.35);
	vec3 ray86=v86-part86*axis86;
	float offset86=dot(ray86.xz,ray86.xz);
	if(offset86<.011025){
		float roof86=sqrt(.011025-offset86);
		float up86=clamp(roof86-ray86.y,0.,.083)*weight86*(1.-smoothstep(.0064,.011025,offset86));
		p86+=grain85[1]*up86;
		normal86=normalize(mix(normal86,grain85*vec3(ray86.x,roof86,ray86.z)/.105,up86*7.));
	}
}

void drape85(inout vec3 v85, inout vec3 n85, vec2 tag85, vec3 right85, vec3 up85) {
	float kind85=floor(tag85.x+.5);
	if(kind85==0.)return;
	float x85=tag85.x-kind85;
	float y85=tag85.y;
	if(kind85==1. || kind85==3.) {
		bool wrap86=kind85==3.;
		bool apron86=!wrap86 && y85>.5;
		y85-=apron86?1.:0.;
		float angle86=x85*8.;
		vec3 outward86=grain85*vec3(sin(angle86),0.,-cos(angle86));
		vec3 tangent86=grain85*vec3(cos(angle86),0.,sin(angle86));
		if(rings86>.0) {
			float length86=wrap86?.207:rings86;
			float rows86=wrap86?3.:6.;
			float u86=mod(angle86*(16./6.283185307),16.);
			float t86=clamp(((wrap86?.519:.074)-y85)/length86,.0,1.);
			float v86=min(rows86-.0001,t86*rows86);
			int i86=clamp(int(floor(u86)),0,15);
			int j86=int(floor(v86))*16+(wrap86?112:0);
			int a86=j86+i86;
			int b86=j86+((i86+1)%16);
			vec3 ul86=field86[a86];
			vec3 ur86=field86[b86];
			vec3 dl86=field86[a86+16];
			vec3 dr86=field86[b86+16];
			float x86=fract(u86),y86=fract(v86);
			vec3 begin86=mix(ul86,ur86,x86);
			vec3 end86=mix(dl86,dr86,x86);
			v85+=grain85*(scale86*mix(begin86,end86,y86));
			// Transport the rest normal by the local change of tangents.
			vec3 du86=grain85*mix(ur86-ul86,dr86-dl86,y86)*12.7;
			vec3 dv86=grain85*(end86-begin86)*(rows86/length86);
			n85=normalize(n85-tangent86*dot(n85,du86)+grain85[1]*dot(n85,dv86));
			if(apron86) v85+=outward86*(.003*t86);
		} else {
			float t86=smoothstep(.0,.43,wrap86?.51-y85:.074-y85);
			v85+=grain85*mix(weft85,hem85,t86)*t86;
		}
		if(!wrap86){
			float radius86=mix(.099,.083,smoothstep(.04,.37,-y85))+(apron86?.008:0.);
			contact86(v85,n85,hip_l86,left_knee85,radius86,outward86);
			contact86(v85,n85,hip_r86,right_knee85,radius86,outward86);
			contact86(v85,n85,left_knee85,ankle_l86,.085,outward86);
			contact86(v85,n85,right_knee85,ankle_r86,.085,outward86);
			v85.y=max(.006,v85.y);
		} else {
			float on86=smoothstep(.38,.448,y85);
			shoulder86(v85,n85,shoulder_l86,left_elbow85,on86);
			shoulder86(v85,n85,shoulder_r86,right_elbow85,on86);
		}
	}else if(kind85==2.){
		float loose85=smoothstep(.14,.201,-y85);
		vec3 sway85=tie85;
		sway85.z=min(.002,sway85.z);
		sway85.y+=3.6*dot(sway85,sway85);
		v85+=loose85*(right85*sway85.x+up85*sway85.y+cross(right85,up85)*sway85.z);
		// The tied knot follows the head. Clip the two free ends
		// against the jacket collar even on a downward head turn.
		vec3 p86=transpose(grain85)*(v85-waist85);
		float reach86=max(.0,1.-abs(p86.x)/.17);
		float collar86=.092+.045*(1.-smoothstep(.46,.55,p86.y));
		float gap86=max(.0,collar86*sqrt(reach86)-abs(p86.z));
		v85+=grain85[2]*(sign(p86.z)*gap86*loose85);
	}else{
		vec3 hinge85=kind85==4.?left_elbow85:(kind85==5.?right_elbow85:(kind85==6.?left_knee85:right_knee85));
		vec4 axis85=kind85==4.?left_arm85:(kind85==5.?right_arm85:(kind85==6.?left_leg85:right_leg85));
		float loss85=4.*y85*(1.-y85)*clamp(axis85.w,.0,1.);
		vec3 out85=v85-hinge85;
		out85-=dot(out85,axis85.xyz)*axis85.xyz;
		// Radius after blending two rotations is sqrt(1 - loss).
		// A soft cap leaves a tuck on the inside of a tightly bent arm.
		float factor85=min(.87,inversesqrt(max(.18,1.-loss85))-1.);
		float swell85=min(factor85,.026/max(.001,length(out85)));
		v85+=out85*swell85;
		n85=normalize(n85+axis85.xyz*(dot(n85,axis85.xyz)*swell85));
	}
}
