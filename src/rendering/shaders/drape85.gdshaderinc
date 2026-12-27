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

void drape85(inout vec3 v85, inout vec3 n85, vec2 tag85, vec3 right85, vec3 up85) {
	float kind85=floor(tag85.x+.5);
	if(kind85==0.)return;
	float x85=tag85.x-kind85;
	float y85=tag85.y;
	if(kind85==1.){
		vec3 p85=transpose(grain85)*(v85-waist85);
		float drop85=clamp((.078-y85)*1.97,0.,1.);
		float front85=smoothstep(.03,.14,-p85.z);
		float back85=smoothstep(.03,.14,p85.z);
		vec3 row85=mix(weft85*smoothstep(.0,.48,drop85),hem85,smoothstep(.38,1.,drop85));
		// Blend contact separately at each knee. A leading foot carries
		// one side first. Retain the old load bind as a broad underlay.
		float lx85=smoothstep(-.115,.115,x85);
		vec3 left85=transpose(grain85)*(left_knee85-waist85);
		vec3 rightLeg85=transpose(grain85)*(right_knee85-waist85);
		float depth85=mix(left85.z,rightLeg85.z,lx85);
		float bend85=smoothstep(.12,.39,-y85);
		float fold85=sin(49.*x85+8.*drop85+26.*row85.x);
		float pull85=min(.012,length(row85)*.26)*fold85;
		row85.y+=pull85*.76+3.1*dot(row85.xz,row85.xz);
		row85.z+=pull85*(back85-front85);
		row85.z+=clamp(depth85*.19,-.036,.068)*(back85+.6*front85)*bend85;
		row85.z+=front85*bend85*clamp(depth85-.083-p85.z-row85.z,-.104,.0);
		row85.z+=back85*bend85*clamp(depth85+.081-p85.z-row85.z,.0,.112);
		v85+=grain85*row85;
		n85=normalize(n85-grain85*vec3(.39*cos(49.*x85+8.*drop85+26.*row85.x)*min(1.,length(row85)*20.),0.,0.));
	}else if(kind85==2.){
		float loose85=smoothstep(.14,.201,-y85);
		vec3 sway85=tie85;
		sway85.z=min(.002,sway85.z);
		sway85.y+=3.6*dot(sway85,sway85);
		v85+=loose85*(right85*sway85.x+up85*sway85.y+cross(right85,up85)*sway85.z);
	}else if(kind85==3.){
		float width85=smoothstep(.041,.211,abs(x85));
		float edge85=1.-smoothstep(.336,.482,y85);
		vec3 wave85=weft85+hem85*.13;
		v85+=grain85*(wave85*(.34+.42*width85)*edge85);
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
