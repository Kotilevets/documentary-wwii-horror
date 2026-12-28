// The arm and hand are separate draws. Construct the same view-space
// normal field on both sides of the moving wrist before adding skin relief.
instance uniform vec3 wrist_base106;
instance uniform vec3 wrist_axis106;
varying vec4 bridge106;

vec4 wrist106(vec3 p,mat3 view106){
	if(dot(wrist_axis106,wrist_axis106)<.0001)return vec4(.0);
	vec3 direction=normalize(view106*wrist_axis106);
	vec3 delta106=view106*(p-wrist_base106);
	float depth106=dot(delta106,direction);
	vec3 radial106=delta106-direction*depth106;
	float distance106=length(radial106);
	float blend106=(1.-smoothstep(.006,.061,abs(depth106)))*
		smoothstep(.006,.016,distance106)*(1.-smoothstep(.032,.055,distance106));
	return vec4(radial106/max(distance106,.00001),blend106);
}

vec3 wrist_normal106(vec3 original,vec4 section){
	if(section.w<=.0)return original;
	vec3 n=mix(original,section.xyz,section.w);
	return dot(n,n)>.001?normalize(n):original;
}
