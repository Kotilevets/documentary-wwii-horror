// Six physical rows. Periodic across the seam of a skirt or coat.
// Interpolate offsets so that texture coordinates, seams and embroidery
// stay in the rest cut. The same field drives both faces of a fold.
uniform vec3 shell86[72];
uniform vec3 sash86[30];
uniform vec3 end86[30];

vec3 skirt86(float angle86, float drop86){
	vec2 cell86=vec2(fract(angle86/6.28318530718)*12.,clamp(drop86,.0,1.)*5.);
	int low86=min(4,int(cell86.y))*12;
	int left86=low86+int(cell86.x)%12;
	int right86=low86+(int(cell86.x)+1)%12;
	float u86=fract(cell86.x);
	return mix(mix(shell86[left86],shell86[right86],u86),
			mix(shell86[left86+12],shell86[right86+12],u86),cell86.y-float(low86)/12.);
}

vec3 scarf86(vec2 coords86,bool second86){
	vec2 c86=clamp(coords86,vec2(.0),vec2(1.))*vec2(4.,5.);
	ivec2 base86=min(ivec2(c86),ivec2(3,4));
	int i86=base86.x+5*base86.y;
	vec2 w86=c86-vec2(base86);
	if(second86) return mix(mix(end86[i86],end86[i86+1],w86.x),
			mix(end86[i86+5],end86[i86+6],w86.x),w86.y);
	return mix(mix(sash86[i86],sash86[i86+1],w86.x),
			mix(sash86[i86+5],sash86[i86+6],w86.x),w86.y);
}

vec3 contact86(vec3 at86,vec3 a86,vec3 b86,float r86){
	vec3 axis86=b86-a86;
	vec3 d86=at86-a86;
	d86-=axis86*clamp(dot(d86,axis86)/max(dot(axis86,axis86),.000001),.0,1.);
	float len86=length(d86);
	return d86*(max(.0,r86-len86)/max(.00001,len86));
}

vec3 cloth_normal86(vec3 pos86,vec3 normal86,float weight86){
	vec3 n86=cross(dFdx(pos86),dFdy(pos86));
	float size86=dot(n86,n86);
	n86*=inversesqrt(max(1.e-18,size86))*sign(dot(n86,normal86));
	return normalize(mix(normal86,n86,weight86*step(1.e-18,size86)));
}
